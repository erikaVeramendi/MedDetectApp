import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;
import 'speech_service.dart';

final SpeechServiceWeb _singletonWeb = SpeechServiceWeb();
SpeechService getSpeechService() => _singletonWeb;

class SpeechServiceWeb implements SpeechService {
  SpeechServiceWeb() {
    // Pre-cargar catálogo de voces neuronales del navegador (Edge / Chrome)
    try {
      _synth.getVoices();
    } catch (_) {}
  }

  web.SpeechSynthesis get _synth => web.window.speechSynthesis;
  bool _speaking = false;
  bool _listening = false;
  int _utteranceId = 0;
  int _listenSessionId = 0;
  int _consumedResultIndex = 0;
  int _lastSeenResultsLength = 0;
  String _lastRawTranscript = '';
  String _consumedInterimText = '';
  Timer? _ttsWatchdogTimer;
  Timer? _restartDelayTimer;
  JSObject? _recognition;

  void Function(String transcript, bool isFinal)? _onResultCallback;
  VoidCallback? _onDoneCallback;
  void Function(String error)? _onErrorCallback;

  @override
  bool get isSpeaking => _speaking;

  @override
  bool get isListening => _listening;

  @override
  bool get isRecognitionSupported {
    final win = web.window as JSObject;
    return win.has('SpeechRecognition') || win.has('webkitSpeechRecognition');
  }

  void _startTtsWatchdog(int myId, VoidCallback? onDone) {
    _ttsWatchdogTimer?.cancel();
    int ticks = 0;
    _ttsWatchdogTimer = Timer.periodic(const Duration(milliseconds: 250), (timer) {
      if (myId != _utteranceId) {
        timer.cancel();
        return;
      }
      ticks++;
      // Esperar al menos 750ms para que el sintetizador inicie la reproducción
      if (ticks >= 3) {
        bool synthActive = false;
        try {
          synthActive = _synth.speaking || _synth.pending;
        } catch (_) {
          synthActive = false;
        }
        // Si el navegador ya terminó de hablar pero no disparó onend, liberamos el estado
        if (!synthActive || ticks > 240) {
          timer.cancel();
          if (_speaking && myId == _utteranceId) {
            _speaking = false;
            onDone?.call();
          }
        }
      }
    });
  }

  @override
  void speak(String text, {double rate = 1.0, VoidCallback? onDone}) {
    final myId = ++_utteranceId;
    _ttsWatchdogTimer?.cancel();
    try {
      _synth.cancel();
      final utterance = web.SpeechSynthesisUtterance(text);
      utterance.lang = 'es-ES';
      utterance.rate = rate;
      utterance.pitch = 1.0;

      _speaking = true;

      utterance.onend = ((web.Event _) {
        if (myId != _utteranceId) return;
        _ttsWatchdogTimer?.cancel();
        if (_speaking) {
          _speaking = false;
          onDone?.call();
        }
      }).toJS;

      utterance.onerror = ((web.Event _) {
        if (myId != _utteranceId) return;
        _ttsWatchdogTimer?.cancel();
        if (_speaking) {
          _speaking = false;
          onDone?.call();
        }
      }).toJS;

      _synth.speak(utterance);
      _startTtsWatchdog(myId, onDone);
    } catch (_) {
      if (myId == _utteranceId) {
        _speaking = false;
        onDone?.call();
      }
    }
  }

  /// Selecciona la voz neuronal en español más cálida, melodiosa y natural EXCLUSIVAMENTE para el Avatar Pulmi
  web.SpeechSynthesisVoice? _selectPrettiestAvatarVoice() {
    try {
      final voicesJs = _synth.getVoices();
      final length = voicesJs.length;
      if (length == 0) return null;

      final spanishVoices = <web.SpeechSynthesisVoice>[];
      for (int i = 0; i < length; i++) {
        final v = voicesJs[i];
        final lang = v.lang.toLowerCase();
        final name = v.name.toLowerCase();
        if (lang.startsWith('es') || name.contains('spanish') || name.contains('español')) {
          spanishVoices.add(v);
        }
      }
      if (spanishVoices.isEmpty) return null;

      int scoreVoice(web.SpeechSynthesisVoice v) {
        final name = v.name.toLowerCase();
        final lang = v.lang.toLowerCase();
        int score = 0;

        // Prioridad máxima: Voces Neuronales Naturales (Microsoft Edge Online Natural / Google Neural)
        if (name.contains('natural') || name.contains('online') || name.contains('neural')) {
          score += 500;
        }

        // Voces femeninas dulces, cálidas y expresivas en español
        const preferredAvatarNames = [
          'dalia',
          'salome',
          'salomé',
          'camila',
          'paloma',
          'elena',
          'elvira',
          'ximena',
          'valeria',
          'paola',
          'alia',
          'tania',
          'andrea',
          'sabina',
          'paulina',
          'monica',
          'mónica',
          'helena',
          'laura',
          'google español',
        ];
        for (int idx = 0; idx < preferredAvatarNames.length; idx++) {
          if (name.contains(preferredAvatarNames[idx])) {
            score += 300 - (idx * 8);
            break;
          }
        }

        // Penalizar voces masculinas graves para que Pulmi tenga siempre un timbre cálido y amigable
        const maleVoices = [
          'jorge',
          'alvaro',
          'álvaro',
          'tomas',
          'tomás',
          'alonso',
          'gonzalo',
          'lorenzo',
          'pablo',
          'raul',
          'raúl',
          'diego',
          'carlos',
          'emilio',
          'federico',
        ];
        for (final m in maleVoices) {
          if (name.contains(m)) {
            score -= 250;
            break;
          }
        }

        if (lang == 'es-mx' || lang == 'es-co' || lang == 'es-cl' || lang == 'es-ar' || lang == 'es-es') {
          score += 25;
        }
        return score;
      }

      spanishVoices.sort((a, b) => scoreVoice(b).compareTo(scoreVoice(a)));
      return spanishVoices.first;
    } catch (_) {
      return null;
    }
  }

  String _cleanTextForAvatarSpeech(String raw) {
    return raw
        .replaceAll('**', '')
        .replaceAll('*', '')
        .replaceAll('•', ',')
        .replaceAll('⚠️', '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  @override
  void speakAvatar(String text, {double rate = 1.03, VoidCallback? onDone}) {
    final myId = ++_utteranceId;
    _ttsWatchdogTimer?.cancel();
    try {
      _synth.cancel();
      final cleaned = _cleanTextForAvatarSpeech(text);
      if (cleaned.isEmpty) {
        _speaking = false;
        onDone?.call();
        return;
      }

      final utterance = web.SpeechSynthesisUtterance(cleaned);
      final bestVoice = _selectPrettiestAvatarVoice();
      if (bestVoice != null) {
        utterance.voice = bestVoice;
        utterance.lang = bestVoice.lang.isNotEmpty ? bestVoice.lang : 'es-MX';
      } else {
        utterance.lang = 'es-MX';
      }

      // Timbre más dulce, expresivo y fluido exclusivamente para el avatar Pulmi
      utterance.rate = rate.clamp(0.85, 1.25);
      utterance.pitch = 1.14;

      _speaking = true;

      utterance.onend = ((web.Event _) {
        if (myId != _utteranceId) return;
        _ttsWatchdogTimer?.cancel();
        if (_speaking) {
          _speaking = false;
          onDone?.call();
        }
      }).toJS;

      utterance.onerror = ((web.Event _) {
        if (myId != _utteranceId) return;
        _ttsWatchdogTimer?.cancel();
        if (_speaking) {
          _speaking = false;
          onDone?.call();
        }
      }).toJS;

      _synth.speak(utterance);
      _startTtsWatchdog(myId, onDone);
    } catch (_) {
      if (myId == _utteranceId) {
        _speaking = false;
        onDone?.call();
      }
    }
  }

  @override
  void stop() {
    _utteranceId++;
    _ttsWatchdogTimer?.cancel();
    try {
      _synth.cancel();
    } catch (_) {}
    _speaking = false;
  }

  @override
  void markCurrentResultConsumed() {
    if (_lastRawTranscript.isNotEmpty) {
      _consumedInterimText = _lastRawTranscript;
    }
  }

  @override
  void startListening({
    required void Function(String transcript, bool isFinal) onResult,
    VoidCallback? onDone,
    void Function(String error)? onError,
    bool forceRestart = false,
  }) {
    _onResultCallback = onResult;
    _onDoneCallback = onDone;
    _onErrorCallback = onError;

    // Si ya hay un reinicio programado en curso y no es forzado, dejar que complete
    if (!forceRestart && (_restartDelayTimer?.isActive ?? false)) {
      return;
    }

    // Si ya hay una sesión activa de reconocimiento de voz y no se pide reinicio forzado, reutilizarla
    if (!forceRestart && _listening && _recognition != null) {
      return;
    }

    _restartDelayTimer?.cancel();
    stopListening(keepCallbacks: true);

    final mySessionId = ++_listenSessionId;
    _listening = true;
    _consumedResultIndex = 0;
    _lastSeenResultsLength = 0;
    _lastRawTranscript = '';
    _consumedInterimText = '';

    // Dar margen de 150ms tras cancelar TTS / abortar sesión previa para que el navegador libere el micrófono limpio
    final delayMs = forceRestart ? 150 : 30;
    _restartDelayTimer = Timer(Duration(milliseconds: delayMs), () {
      if (mySessionId != _listenSessionId || !_listening) return;
      _launchBrowserRecognition(mySessionId);
    });
  }

  void _launchBrowserRecognition(int mySessionId) {
    final win = web.window as JSObject;
    JSFunction? ctor;
    if (win.has('SpeechRecognition')) {
      ctor = win.getProperty<JSFunction>('SpeechRecognition'.toJS);
    } else if (win.has('webkitSpeechRecognition')) {
      ctor = win.getProperty<JSFunction>('webkitSpeechRecognition'.toJS);
    }

    if (ctor == null) {
      _listening = false;
      _onErrorCallback?.call('El navegador no soporta reconocimiento de voz nativo.');
      _onDoneCallback?.call();
      return;
    }

    try {
      final rec = ctor.callAsConstructor<JSObject>();
      _recognition = rec;
      _listening = true;
      _consumedResultIndex = 0;
      _lastSeenResultsLength = 0;
      _lastRawTranscript = '';
      _consumedInterimText = '';

      String preferredLang = 'es-ES';
      try {
        final navLang = web.window.navigator.language;
        if (navLang.toLowerCase().startsWith('es')) {
          preferredLang = navLang;
        }
      } catch (_) {}

      rec.setProperty('lang'.toJS, preferredLang.toJS);
      rec.setProperty('continuous'.toJS, true.toJS);
      rec.setProperty('interimResults'.toJS, true.toJS);
      rec.setProperty('maxAlternatives'.toJS, 1.toJS);

      rec.setProperty(
        'onresult'.toJS,
        ((JSObject event) {
          if (mySessionId != _listenSessionId) return;
          try {
            final results = event.getProperty<JSObject>('results'.toJS);
            final length = results.getProperty<JSNumber>('length'.toJS).toDartInt;
            _lastSeenResultsLength = length;
            if (length <= 0) return;

            int startIdx = _consumedResultIndex;
            if (event.has('resultIndex')) {
              final evIdx = event.getProperty<JSNumber>('resultIndex'.toJS).toDartInt;
              if (evIdx > startIdx) {
                startIdx = evIdx;
              }
            }
            if (startIdx >= length) {
              return;
            }
            if (startIdx < 0) startIdx = 0;

            final buffer = StringBuffer();
            bool hasFinalInBatch = false;
            int newestFinalIdx = -1;

            for (int i = startIdx; i < length; i++) {
              JSObject item;
              try {
                item = results.getProperty<JSObject>(i.toJS);
              } catch (_) {
                item = results.callMethod<JSObject>('item'.toJS, i.toJS);
              }
              final itemFinal = item.getProperty<JSBoolean>('isFinal'.toJS).toDart;
              if (itemFinal) {
                hasFinalInBatch = true;
                newestFinalIdx = i;
              }
              JSObject alt;
              try {
                alt = item.getProperty<JSObject>(0.toJS);
              } catch (_) {
                alt = item.callMethod<JSObject>('item'.toJS, 0.toJS);
              }
              final transcript = alt.getProperty<JSString>('transcript'.toJS).toDart;
              buffer.write(transcript);
              buffer.write(' ');
            }

            String fullText = buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
            _lastRawTranscript = fullText;
            if (_consumedInterimText.isNotEmpty &&
                fullText.toLowerCase().startsWith(_consumedInterimText.toLowerCase())) {
              fullText = fullText.substring(_consumedInterimText.length).trim();
            }

            if (hasFinalInBatch) {
              if (newestFinalIdx >= _consumedResultIndex) {
                _consumedResultIndex = newestFinalIdx + 1;
              }
              _consumedInterimText = '';
            }

            if (fullText.isNotEmpty) {
              _onResultCallback?.call(fullText, hasFinalInBatch);
            }
          } catch (_) {}
        }).toJS,
      );

      rec.setProperty(
        'onerror'.toJS,
        ((JSObject event) {
          if (mySessionId != _listenSessionId) return;
          try {
            final errStr = event.getProperty<JSString?>('error'.toJS)?.toDart ?? 'unknown';
            if (errStr == 'no-speech') {
              return;
            }
            _listening = false;
            _recognition = null;
            _onErrorCallback?.call(errStr);
          } catch (_) {
            _listening = false;
            _recognition = null;
            _onErrorCallback?.call('error');
          }
        }).toJS,
      );

      rec.setProperty(
        'onend'.toJS,
        ((JSObject _) {
          if (mySessionId != _listenSessionId) return;
          _listening = false;
          _recognition = null;
          _onDoneCallback?.call();
        }).toJS,
      );

      rec.callMethod('start'.toJS);
    } catch (e) {
      if (mySessionId == _listenSessionId) {
        _listening = false;
        _recognition = null;
        _onErrorCallback?.call(e.toString());
        _onDoneCallback?.call();
      }
    }
  }

  @override
  void stopListening({bool keepCallbacks = false}) {
    _restartDelayTimer?.cancel();
    _restartDelayTimer = null;
    _listenSessionId++;
    final rec = _recognition;
    _recognition = null;
    _listening = false;
    if (!keepCallbacks) {
      _onResultCallback = null;
      _onDoneCallback = null;
      _onErrorCallback = null;
    }
    if (rec != null) {
      try {
        rec.setProperty('onresult'.toJS, null);
        rec.setProperty('onerror'.toJS, null);
        rec.setProperty('onend'.toJS, null);
        rec.callMethod('abort'.toJS);
      } catch (_) {
        try {
          rec.callMethod('stop'.toJS);
        } catch (_) {}
      }
    }
  }
}
