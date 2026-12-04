import 'package:flutter/foundation.dart';
import 'speech_service.dart';

final SpeechServiceStub _singletonStub = SpeechServiceStub();
SpeechService getSpeechService() => _singletonStub;

class SpeechServiceStub implements SpeechService {
  bool _speaking = false;
  bool _listening = false;

  @override
  bool get isSpeaking => _speaking;

  @override
  bool get isListening => _listening;

  @override
  bool get isRecognitionSupported => false;

  @override
  void speak(String text, {double rate = 1.0, VoidCallback? onDone}) {
    _speaking = true;
    Future.delayed(const Duration(milliseconds: 500), () {
      _speaking = false;
      onDone?.call();
    });
  }

  @override
  void speakAvatar(String text, {double rate = 1.03, VoidCallback? onDone}) {
    _speaking = true;
    Future.delayed(const Duration(milliseconds: 500), () {
      _speaking = false;
      onDone?.call();
    });
  }

  @override
  void stop() {
    _speaking = false;
  }

  @override
  void startListening({
    required void Function(String transcript, bool isFinal) onResult,
    VoidCallback? onDone,
    void Function(String error)? onError,
    bool forceRestart = false,
  }) {
    _listening = true;
    Future.delayed(const Duration(seconds: 2), () {
      if (_listening) {
        _listening = false;
        onResult(
          'Paciente presenta tos productiva de 5 días de evolución, disnea de medianos esfuerzos, SatO2 89%, temperatura 38.2 °C y crepitaciones en base pulmonar derecha.',
          true,
        );
        onDone?.call();
      }
    });
  }

  @override
  void markCurrentResultConsumed() {}

  @override
  void stopListening() {
    _listening = false;
  }
}
