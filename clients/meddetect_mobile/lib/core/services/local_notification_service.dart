import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../constants/api_endpoints.dart';
import '../network/api_client.dart';

/// Servicio real de notificaciones y recordatorios del sistema operativo (Android / iOS).
/// Sincroniza alertas y avisos no leídos desde PostgreSQL (`/api/v1/notifications`)
/// y dispara notificaciones reales en la barra del teléfono cuando corresponde.
class LocalNotificationService {
  static final LocalNotificationService instance = LocalNotificationService._internal();
  LocalNotificationService._internal();

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  final Set<String> _deliveredIds = {};
  bool _initialized = false;
  Timer? _syncTimer;

  static const AndroidNotificationChannel _clinicalChannel = AndroidNotificationChannel(
    'meddetect_clinical_alerts',
    'Alertas y Recordatorios MedDetect',
    description: 'Notificaciones clínicas, resultados disponibles y recordatorios de citas.',
    importance: Importance.high,
  );

  Future<void> initialize() async {
    if (_initialized || kIsWeb) return;
    try {
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const iosInit = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );
      await _plugin.initialize(
        const InitializationSettings(android: androidInit, iOS: iosInit),
      );

      if (Platform.isAndroid) {
        final androidImpl = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        await androidImpl?.createNotificationChannel(_clinicalChannel);
        await androidImpl?.requestNotificationsPermission();
      }
      _initialized = true;
    } catch (_) {}
  }

  Future<void> showNotification({
    required String idKey,
    required String title,
    required String body,
  }) async {
    if (kIsWeb) return;
    await initialize();
    if (!_initialized) return;

    try {
      final numericId = idKey.hashCode & 0x7FFFFFFF;
      await _plugin.show(
        numericId,
        title,
        body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            _clinicalChannel.id,
            _clinicalChannel.name,
            channelDescription: _clinicalChannel.description,
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: const DarwinNotificationDetails(),
        ),
      );
    } catch (_) {}
  }

  /// Inicia sincronización periódica con `/api/v1/notifications?unread_only=true`
  /// para mostrar notificaciones reales cuando llegan alertas o cambios desde la Web.
  void startRealtimeSync() {
    _syncTimer?.cancel();
    syncAndDeliverUnread();
    _syncTimer = Timer.periodic(const Duration(seconds: 45), (_) {
      syncAndDeliverUnread();
    });
  }

  void stopRealtimeSync() {
    _syncTimer?.cancel();
    _syncTimer = null;
  }

  Future<void> syncAndDeliverUnread() async {
    if (kIsWeb) return;
    final token = ApiClient.instance.jwtToken;
    if (token == null || token.isEmpty) return;

    try {
      final res = await ApiClient.instance.get(
        ApiEndpoints.notifications,
        queryParameters: {'unread_only': 'true'},
      );
      if (res is List) {
        for (final item in res.whereType<Map<String, dynamic>>()) {
          final id = item['id']?.toString() ?? '';
          if (id.isEmpty || _deliveredIds.contains(id)) continue;
          _deliveredIds.add(id);
          await showNotification(
            idKey: id,
            title: item['title']?.toString() ?? 'MedDetect',
            body: item['message']?.toString() ?? 'Tienes una nueva actualización clínica.',
          );
        }
      }
    } catch (_) {}
  }
}
