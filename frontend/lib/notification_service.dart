
import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'api_service.dart';
import 'firebase_options.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(
  RemoteMessage message,
) async {
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
}

class NotificationService {
  NotificationService._();

  static final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();

  static bool _localReady = false;
  static bool _firebaseReady = false;

  static StreamSubscription<RemoteMessage>? _messageSubscription;
  static StreamSubscription<String>? _tokenSubscription;

  static const String _webVapidKey = String.fromEnvironment(
    'FCM_WEB_VAPID_KEY',
    defaultValue: '',
  );

  static Future<void> initialize() async {
    if (kIsWeb || Platform.isAndroid) {
      try {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );

        _firebaseReady = true;
        debugPrint('Firebase initialized successfully');
      } catch (error) {
        debugPrint('Firebase initialization failed: $error');
      }
    }

    if (!kIsWeb) {
      try {
        const android = AndroidInitializationSettings(
          '@mipmap/ic_launcher',
        );

        const windows = WindowsInitializationSettings(
          appName: 'Smart Court Tracker',
          appUserModelId: 'com.smartcourt.tracker',
          guid: '4b7d2e20-2d4f-4f8e-9a63-91a3b2a7d201',
        );

        await _local.initialize(
          const InitializationSettings(
            android: android,
            windows: windows,
          ),
        );

        _localReady = true;
      } catch (error) {
        debugPrint('Local notification initialization failed: $error');
      }
    }

    if (!_firebaseReady) return;

    if (!kIsWeb && Platform.isAndroid) {
      FirebaseMessaging.onBackgroundMessage(
        firebaseMessagingBackgroundHandler,
      );
    }

    _messageSubscription ??=
        FirebaseMessaging.onMessage.listen((message) {
      final notification = message.notification;

      final title = notification?.title ??
          message.data['title']?.toString() ??
          'Court update';

      final body = notification?.body ??
          message.data['body']?.toString() ??
          'You have a case update.';

      if (kIsWeb) {
        debugPrint(
          'Foreground web notification: $title - $body',
        );
      } else {
        show(title, body);
      }
    });
  }

  static Future<void> registerSignedInDevice() async {
    if (!_firebaseReady ||
        ApiService.instance.currentProfile == null) {
      return;
    }

    if (!kIsWeb && !Platform.isAndroid) return;

    try {
      final settings =
          await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if (settings.authorizationStatus ==
          AuthorizationStatus.denied) {
        debugPrint('Notification permission denied');
        return;
      }

      if (kIsWeb && _webVapidKey.isEmpty) {
        debugPrint(
          'Web FCM token unavailable: missing VAPID key',
        );
        return;
      }

      final token =
          await FirebaseMessaging.instance.getToken(
        vapidKey: kIsWeb ? _webVapidKey : null,
      );

      if (token != null && token.isNotEmpty) {
        await ApiService.instance.registerDeviceToken(
          token,
          kIsWeb ? 'web' : 'android',
        );

        debugPrint('FCM device token registered');
      }

      _tokenSubscription ??=
          FirebaseMessaging.instance.onTokenRefresh.listen(
        (newToken) async {
          if (ApiService.instance.currentProfile == null) {
            return;
          }

          try {
            await ApiService.instance.registerDeviceToken(
              newToken,
              kIsWeb ? 'web' : 'android',
            );
          } catch (error) {
            debugPrint(
              'Token refresh registration failed: $error',
            );
          }
        },
      );
    } catch (error) {
      debugPrint('FCM registration failed: $error');
    }
  }

  /// Unregister this account's browser/device before ending its session.
  static Future<void> unregisterSignedInDevice() async {
    if (!_firebaseReady || ApiService.instance.currentProfile == null) return;
    if (!kIsWeb && !Platform.isAndroid) return;
    try {
      final token = await FirebaseMessaging.instance.getToken(
        vapidKey: kIsWeb ? _webVapidKey : null,
      );
      if (token != null && token.isNotEmpty) {
        await ApiService.instance.unregisterDeviceToken(token);
      }
    } catch (error) {
      debugPrint('FCM token unregister failed: $error');
    }
  }

  static Future<void> show(
    String title,
    String body,
  ) async {
    if (kIsWeb || !_localReady) return;

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'court_updates',
        'Court updates',
        channelDescription: 'Case and hearing alerts',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
      macOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
      windows: WindowsNotificationDetails(),
    );

    try {
      await _local.show(
        DateTime.now()
            .millisecondsSinceEpoch
            .remainder(2147483647),
        title,
        body,
        details,
      );
    } catch (error) {
      debugPrint(
        'Could not display local notification: $error',
      );
    }
  }
}
