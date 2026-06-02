import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notifications = FlutterLocalNotificationsPlugin();
  static String? _fcmToken;

  static Future<void> init() async {
    try {
      const AndroidInitializationSettings androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      await _notifications.initialize(
        const InitializationSettings(android: androidInit),
        onDidReceiveNotificationResponse: _onNotificationTap,
      );

      try {
        _fcmToken = await FirebaseMessaging.instance.getToken();
        debugPrint('FCM Token: $_fcmToken');
      } catch (e) {
        debugPrint('FCM token error (non-fatal): $e');
      }

      FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
      FirebaseMessaging.onMessageOpenedApp.listen(_handleMessageOpenedApp);
    } catch (e) {
      debugPrint('NotificationService init error: $e');
    }
  }

  static void _onNotificationTap(NotificationResponse response) {
    final payload = response.payload;
    if (payload != null) {
      debugPrint('Notification tapped: $payload');
    }
  }

  static void _handleForegroundMessage(RemoteMessage message) {
    debugPrint('Foreground message: ${message.notification?.title}');
  }

  static void _handleMessageOpenedApp(RemoteMessage message) {
    debugPrint('Message opened app: ${message.notification?.title}');
  }

  static Future<void> requestPermission() async {
    final settings = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      announcement: false,
      badge: true,
      carPlay: false,
      criticalAlert: true,
      provisional: false,
      sound: true,
    );
    debugPrint('Permission status: ${settings.authorizationStatus}');
  }

  static Future<void> showLocalAlert(String title, String body) async {
    const AndroidNotificationDetails details = AndroidNotificationDetails(
      'crime_channel',
      'Crime Alerts',
      importance: Importance.max,
      priority: Priority.high,
    );
    const NotificationDetails notDetails = NotificationDetails(android: details);
    await _notifications.show(0, title, body, notDetails);
  }

  static Future<void> showDangerAlert({
    required String title,
    required String body,
    double? latitude,
    double? longitude,
  }) async {
    const AndroidNotificationDetails details = AndroidNotificationDetails(
      'danger_zone_channel',
      'Danger Zone Alerts',
      importance: Importance.max,
      priority: Priority.high,
    );
    final NotificationDetails notDetails = NotificationDetails(android: details);

    final locationInfo = latitude != null && longitude != null
        ? '\nLocation: ${latitude.toStringAsFixed(4)}, ${longitude.toStringAsFixed(4)}'
        : '';

    await _notifications.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title,
      body + locationInfo,
      notDetails,
    );
  }

  static Future<void> showNewCrimeAlert({
    required String crimeType,
    required String location,
    required double distance,
  }) async {
    await showLocalAlert(
      'New Crime Nearby',
      '$crimeType reported $distance m away near $location',
    );
  }

  static String? get token => _fcmToken;

  static Future<String?> refreshToken() async {
    _fcmToken = await FirebaseMessaging.instance.getToken();
    return _fcmToken;
  }

  static Future<void> subscribeToTopic(String topic) async {
    await FirebaseMessaging.instance.subscribeToTopic(topic);
  }

  static Future<void> unsubscribeFromTopic(String topic) async {
    await FirebaseMessaging.instance.unsubscribeFromTopic(topic);
  }
}
