import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../constants/api_endpoints.dart';
import 'speech_service.dart';

final SpeechServiceMobile _singletonMobile = SpeechServiceMobile();
SpeechService getSpeechService() => _singletonMobile;

/// Implementación móvil nativa real (Android / iOS) para reconocimiento de voz (STT)
/// y síntesis de voz hablada (TTS) en español:
/// 1. STT Primario en dispositivo: `speech_to_text` con detección automática de locale `es_*`
///    y soporte de reconocimiento local cuando está disponible en el teléfono.
/// 2. STT Respaldo clínico: `record` transitorio enviado a `:8002/api/v1/voice/transcribe` (Whisper)
///    si el dispositivo carece de motor STT nativo, eliminando el archivo temporal inmediatamente.
/// 3. TTS Español: `flutter_tts` con voces naturales en español, control de velocidad e interrupción.
class SpeechServiceMobile implements SpeechService {
  late final SpeechToText _stt = SpeechToText();
  late final FlutterTts _tts = FlutterTts();
  late final AudioRecorder _audioRecorder = AudioRecorder();

  bool _sttInitialized = false;
  bool _sttNativeAvailable = false;
  bool _ttsInitialized = false;
  bool _speaking = false;
  bool _listening = false;
  bool _usingWhisperRecorderFallback = false;

  String _selectedSpanishLocale = 'es_ES';
  String? _tempRecordingPath;
  int _utteranceId = 0;
  int _listenSessionId = 0;
  Timer? _ttsWatchdog;
  Timer? _whisperMaxDurationTimer;

  void Function(String transcript, bool isFinal)? _onResult;
  VoidCallback? _onDone;
  void Function(String error)? _onError;

  SpeechServiceMobile();

  @override
  bool get isSpeaking => _speaking;

  @override
  bool get isListening => _listening;

  @override
  bool get isRecognitionSupported => true;

  Future<void> _initTts() async {
    if (_ttsInitialized) return;
    try {
      await _tts.awaitSpeakCompletion(true);
      final languages = await _tts.getLanguages;
      String chosenLang = 'es-ES';
      if (languages is List) {
        final strLangs = languages.map((e) => e.toString()).toList();
        const preferred = ['es-MX', 'es-ES', 'es-US', 'es-BO', 'es-CL', 'es-CO', 'es-AR'];
        for (final pref in preferred) {
          final match = strLangs.where((l) => l.toLowerCase() == pref.toLowerCase()).firstOrNull;
          if (match != null) {
            chosenLang = match;
            break;
          }
        }
      }
      await _tts.setLanguage(chosenLang);
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);
      _ttsInitialized = true;
    } catch (_) {}
  }

  Future<bool> _ensureSttInitialized() async {
    if (_sttInitialized) return _sttNativeAvailable;
    try {
      _sttNativeAvailable = await _stt.initialize(
        onError: _handleNativeSttError,
        onStatus: _handleNativeSttStatus,
      );
      _sttInitialized = true;
      if (_sttNativeAvailable) {
        final locales = await _stt.locales();
        const preferredIds = ['es_BO', 'es_MX', 'es_CL', 'es_ES', 'es_CO', 'es_AR', 'es_US'];
        for (final pref in preferredIds) {
          final found = locales.where((l) => l.localeId.replaceAll('-', '_').toLowerCase() == pref.toLowerCase()).firstOrNull;
          if (found != null) {
            _selectedSpanishLocale = found.localeId;
            break;
          }
        }
        if (_selectedSpanishLocale == 'es_ES') {
          final anyEs = locales.where((l) => l.localeId.toLowerCase().startsWith('es')).firstOrNull;
          if (anyEs != null) {
            _selectedSpanishLocale = anyEs.localeId;
          }
        }
      }
    } catch (_) {
      _sttInitialized = true;
      _sttNativeAvailable = false;
    }
    return _sttNativeAvailable;
  }

  void _handleNativeSttError(SpeechRecognitionError error) {
    if (!_listening) return;
    _listening = false;
    _onError?.call(error.errorMsg);
    _onDone?.call();
  }

  void _handleNativeSttStatus(String status) {
    if ((status == 'done' || status == 'notListening') && _listening && !_usingWhisperRecorderFallback) {
      _listening = false;
      _onDone?.call();
    }
  }

  String _cleanTextForSpeech(String raw) {
    return raw
        .replaceAll('**', '')
        .replaceAll('*', '')
        .replaceAll('•', ',')
        .replaceAll('⚠️', '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  @override
  void speak(String text, {double rate = 1.0, VoidCallback? onDone}) {
    _speakInternal(text, rate: rate, pitch: 1.0, onDone: onDone);
  }

  @override
  void speakAvatar(String text, {double rate = 1.03, VoidCallback? onDone}) {
    _speakInternal(text, rate: rate, pitch: 1.08, onDone: onDone);
  }

  Future<void> _speakInternal(
    String text, {
    required double rate,
    required double pitch,
    VoidCallback? onDone,
  }) async {
    final myId = ++_utteranceId;
    _ttsWatchdog?.cancel();
    final cleaned = _cleanTextForSpeech(text);
    if (cleaned.isEmpty) {
      _speaking = false;
      onDone?.call();
      return;
    }

    await _initTts();
    try {
      await _tts.stop();
    } catch (_) {}

    _speaking = true;
    // En flutter_tts Android/iOS, speechRate ~0.5 equivale a velocidad natural 1.0x
    final mappedRate = (rate * 0.5).clamp(0.35, 0.72);

    _ttsWatchdog = Timer(Duration(seconds: (cleaned.length ~/ 9).clamp(5, 45)), () {
      if (myId == _utteranceId && _speaking) {
        _speaking = false;
        onDone?.call();
      }
    });

    try {
      await _tts.setSpeechRate(mappedRate);
      await _tts.setPitch(pitch);
      await _tts.speak(cleaned);
    } catch (_) {}

    if (myId == _utteranceId) {
      _ttsWatchdog?.cancel();
      if (_speaking) {
        _speaking = false;
        onDone?.call();
      }
    }
  }

  @override
  void stop() {
    _utteranceId++;
    _ttsWatchdog?.cancel();
    _speaking = false;
    try {
      _tts.stop();
    } catch (_) {}
  }

  @override
  void startListening({
    required void Function(String transcript, bool isFinal) onResult,
    VoidCallback? onDone,
    void Function(String error)? onError,
    bool forceRestart = false,
  }) {
    _onResult = onResult;
    _onDone = onDone;
    _onError = onError;

    if (_speaking) {
      stop();
    }
    if (_listening && !forceRestart) {
      return;
    }

    final sessionId = ++_listenSessionId;
    _listening = true;
    _startListeningAsync(sessionId);
  }

  Future<void> _startListeningAsync(int sessionId) async {
    final hasNative = await _ensureSttInitialized();
    if (sessionId != _listenSessionId || !_listening) return;

    if (hasNative) {
      _usingWhisperRecorderFallback = false;
      try {
        // ignore: deprecated_member_use
        await _stt.listen(
          // ignore: deprecated_member_use
          localeId: _selectedSpanishLocale,
          // ignore: deprecated_member_use
          listenFor: const Duration(seconds: 35),
          // ignore: deprecated_member_use
          pauseFor: const Duration(seconds: 3),
          listenOptions: SpeechListenOptions(
            partialResults: true,
            cancelOnError: false,
            listenMode: ListenMode.dictation,
          ),
          onResult: (SpeechRecognitionResult result) {
            if (sessionId != _listenSessionId || !_listening) return;
            final words = result.recognizedWords.trim();
            if (words.isNotEmpty) {
              _onResult?.call(words, result.finalResult);
            }
            if (result.finalResult) {
              _listening = false;
              _onDone?.call();
            }
          },
        );
        return;
      } catch (_) {
        // Si falla el motor nativo en tiempo de ejecución, caer suavemente a grabación + Whisper
      }
    }

    // Respaldo: Grabación transitoria con permiso explícito -> Whisper (:8002)
    await _startWhisperFallbackRecording(sessionId);
  }

  Future<void> _startWhisperFallbackRecording(int sessionId) async {
    try {
      final hasPerm = await _audioRecorder.hasPermission();
      if (!hasPerm) {
        _listening = false;
        _onError?.call('Permiso de micrófono denegado por el usuario.');
        _onDone?.call();
        return;
      }
      final tempDir = await getTemporaryDirectory();
      final path = '${tempDir.path}/meddetect_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
      _tempRecordingPath = path;
      _usingWhisperRecorderFallback = true;

      await _audioRecorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 64000, sampleRate: 16000),
        path: path,
      );

      // Límite de seguridad de captura por turno (12s) para no mantener nunca grabación indefinida
      _whisperMaxDurationTimer?.cancel();
      _whisperMaxDurationTimer = Timer(const Duration(seconds: 12), () {
        if (sessionId == _listenSessionId && _listening && _usingWhisperRecorderFallback) {
          stopListening();
        }
      });
    } catch (e) {
      _listening = false;
      _usingWhisperRecorderFallback = false;
      _onError?.call('No se pudo iniciar el micrófono: $e');
      _onDone?.call();
    }
  }

  @override
  void markCurrentResultConsumed() {}

  @override
  void stopListening() {
    _listenSessionId++;
    _whisperMaxDurationTimer?.cancel();
    final wasListening = _listening;
    _listening = false;

    if (_usingWhisperRecorderFallback && wasListening) {
      _usingWhisperRecorderFallback = false;
      _finishAndTranscribeWhisperAudio();
      return;
    }

    try {
      _stt.stop();
    } catch (_) {}
  }

  Future<void> _finishAndTranscribeWhisperAudio() async {
    final resultCb = _onResult;
    final doneCb = _onDone;
    final errCb = _onError;
    String? recordedPath;
    try {
      recordedPath = await _audioRecorder.stop();
    } catch (_) {
      recordedPath = _tempRecordingPath;
    }
    _tempRecordingPath = null;

    if (recordedPath == null || !File(recordedPath).existsSync()) {
      doneCb?.call();
      return;
    }

    final file = File(recordedPath);
    try {
      final req = http.MultipartRequest('POST', Uri.parse(ApiEndpoints.transcribeVoice));
      req.files.add(await http.MultipartFile.fromPath('file', file.path));
      final streamed = await req.send().timeout(const Duration(seconds: 10));
      final resp = await http.Response.fromStream(streamed);
      if (resp.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
        final transcript = (decoded['transcription'] ?? '').toString().trim();
        if (transcript.isNotEmpty) {
          resultCb?.call(transcript, true);
        } else {
          errCb?.call('El servidor de voz no detectó palabras o requiere STT del teléfono.');
        }
      } else {
        errCb?.call('Servicio de transcripción no disponible (HTTP ${resp.statusCode}).');
      }
    } catch (e) {
      errCb?.call('No se pudo transcribir el audio con el servidor de voz.');
    } finally {
      // Privacidad: eliminar siempre la grabación temporal inmediatamente después de transcribir
      try {
        if (file.existsSync()) {
          await file.delete();
        }
      } catch (_) {}
      doneCb?.call();
    }
  }
}
