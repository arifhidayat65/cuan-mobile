import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../api/cuan_api.dart';
import 'push_preferences.dart';

/// Background message handler — must be a top-level function.
/// The OS shows the system-tray notification for messages that carry a
/// notification payload; this just ensures Firebase is initialized.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

/// Push notification service (FCM).
///
/// Resilient by design: if Firebase isn't configured yet (no
/// `google-services.json`), [init] silently no-ops and the app runs normally.
class NotificationService {
  static const _channelId = 'cuan_channel';
  static const _channelName = 'Cuan notifications';
  static const _channelDesc =
      'Budget reminders, transactions, and Cuan updates.';

  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();

  bool _firebaseOk = false;
  bool get configured => _firebaseOk;
  bool get registered => _registered && _canSync;
  bool _registered = false;
  Future<void>? _initialization;
  bool _signedIn = false;
  StreamSubscription<String>? _refresh;
  bool get _canSync => _firebaseOk && _signedIn && _pushEnabled && _pushActive;

  Future<void> startSession() async {
    _signedIn = true;
    await init();
    await syncToken();
  }

  /// Whether push is currently enabled per the settings toggle.
  /// Read from persisted preferences on [init]; updated by [setPushEnabled].
  bool _pushEnabled = true;
  bool _pushActive = false;

  /// Persisted toggle state — the settings switch reads/writes through here.
  Future<bool> isPushEnabled() => PushPreferences().isEnabled();

  /// Initialize Firebase, request permission, show foreground heads-up
  /// notifications, and sync the device token to the backend.
  ///
  /// Respects the persisted push toggle: when disabled, Firebase still
  /// initializes (harmless) but no permission is requested and no token is
  /// synced, so the device receives nothing.
  Future<void> init() => _initialization ??= _initialize();

  Future<void> _initialize() async {
    try {
      _pushEnabled = await PushPreferences().isEnabled();
      await Firebase.initializeApp();
      _firebaseOk = true;
      if (_pushEnabled) await _activatePush();
    } catch (_) {
      // Optional service. A later login or toggle can retry initialization.
      _initialization = null;
    }
  }

  /// Wire up permission, channel, listeners and token sync.
  /// Idempotent — safe to call when re-enabling from settings.
  Future<void> _activatePush() async {
    if (_pushActive) return;

    final messaging = FirebaseMessaging.instance;

    // Android 13+ runtime permission.
    final permission = await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    if (permission.authorizationStatus == AuthorizationStatus.denied ||
        permission.authorizationStatus == AuthorizationStatus.notDetermined) {
      _initialization = null;
      return;
    }

    // Foreground heads-up display via local notifications.
    const channel = AndroidNotificationChannel(
      _channelId,
      _channelName,
      description: _channelDesc,
      importance: Importance.high,
    );
    await _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(channel);

    final initialized = await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );

    if (initialized != true) {
      _initialization = null;
      return;
    }
    FirebaseMessaging.onMessage.listen(_showForeground);
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    _pushActive = true;
  }

  Future<void> setPushEnabled(bool enabled) async {
    await PushPreferences().setEnabled(enabled);
    _pushEnabled = enabled;
    _registered = false;
    if (enabled) {
      if (!_pushActive) _initialization = null;
      await init();
      await syncToken();
    } else {
      await _unregister();
    }
  }

  Future<void> syncToken() async {
    if (!_canSync) return;
    _refresh ??= FirebaseMessaging.instance.onTokenRefresh.listen(
      _sendTokenToBackend,
      onError: (Object _) {},
    );

    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) {
        await _sendTokenToBackend(token);
      }
    } catch (_) {
      // Non-fatal: will retry on next app start / login.
    }
  }

  /// Unregister the device token before logout (needs an active session,
  /// so call this BEFORE api.signOut()).
  Future<void> onLogout() async {
    _signedIn = false;
    _registered = false;
    await _unregister();
  }

  Future<void> _unregister() async {
    final generation = api.sessionGeneration;
    final previous = _refresh;
    _refresh = null;
    await previous?.cancel();
    if (!_firebaseOk) return;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && generation == api.sessionGeneration && !_canSync) {
        await api.unregisterFcmToken(token);
      }
    } catch (_) {
      // Best effort. The backend also needs to revoke session bindings.
    }
  }

  Future<void> _sendTokenToBackend(String token) async {
    if (!_canSync) return;
    try {
      final generation = api.sessionGeneration;
      await api.registerFcmToken(token);
      if (generation == api.sessionGeneration && _canSync) _registered = true;
      if (!_canSync && generation == api.sessionGeneration)
        await api.unregisterFcmToken(token);
    } catch (_) {
      // Not logged in yet or offline — syncToken() retries after login.
    }
  }

  Future<void> _showForeground(RemoteMessage message) async {
    if (!_canSync) return;
    final notification = message.notification;
    if (notification == null) return;
    await _local.show(
      id: notification.hashCode,
      title: notification.title,
      body: notification.body,
      notificationDetails: const NotificationDetails(
        iOS: DarwinNotificationDetails(),
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDesc,
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      payload: message.data['route'],
    );
  }
}

final notifications = NotificationService();
