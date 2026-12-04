import 'package:flutter/foundation.dart';
import 'speech_service_stub.dart'
    if (dart.library.html) 'speech_service_web.dart';

abstract class SpeechService {
  static final SpeechService instance = getSpeechService();

  /// Síntesis de voz estándar (Médico / Consultas)
  void speak(String text, {double rate = 1.0, VoidCallback? onDone});

  /// Síntesis de voz cálida y natural exclusiva para el Avatar Pulmi
  void speakAvatar(String text, {double rate = 1.03, VoidCallback? onDone});

  void stop();
  bool get isSpeaking;

  /// Reconocimiento de voz en tiempo real (Speech-to-Text)
  bool get isListening;
  bool get isRecognitionSupported;
  void startListening({
    required void Function(String transcript, bool isFinal) onResult,
    VoidCallback? onDone,
    void Function(String error)? onError,
    bool forceRestart = false,
  });
  void markCurrentResultConsumed();
  void stopListening();
}
