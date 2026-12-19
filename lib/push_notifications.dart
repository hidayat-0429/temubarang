import 'dart:async';
import 'dart:io';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const claimNotificationChannelId = 'claim_notifications';
const notificationIcon = 'ic_stat_temubarang';

final pendingPushReportId = ValueNotifier<String?>(null);

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {}

class PushNotifications {
  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  static Future<void> initialize() async {
    if (kIsWeb) return;
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    await _localNotifications.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings(notificationIcon),
      ),
      onDidReceiveNotificationResponse: (response) {
        final reportId = response.payload;
        if (reportId != null && reportId.isNotEmpty) {
          pendingPushReportId.value = reportId;
        }
      },
    );

    if (Platform.isAndroid) {
      await _localNotifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(
            const AndroidNotificationChannel(
              claimNotificationChannelId,
              'Notifikasi klaim',
              description: 'Notifikasi saat laporanmu diklaim.',
              importance: Importance.max,
            ),
          );
    }

    FirebaseMessaging.onMessage.listen((message) {
      unawaited(_showForegroundNotification(message));
    });
    FirebaseMessaging.onMessageOpenedApp.listen(_openMessage);
    _messaging.onTokenRefresh.listen((token) {
      unawaited(_registerToken(token));
    });

    final initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) _openMessage(initialMessage);
  }

  static Future<void> syncForUser() async {
    if (kIsWeb) return;
    if (Platform.isAndroid) {
      await _localNotifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
    }
    final token = await _messaging.getToken();
    if (token != null) await _registerToken(token);
  }

  static Future<void> unregister() async {
    if (kIsWeb) return;
    try {
      final token = await _messaging.getToken();
      if (token != null &&
          Supabase.instance.client.auth.currentSession != null) {
        await Supabase.instance.client.rpc(
          'unregister_push_token',
          params: {'p_token': token},
        );
      }
    } on Exception {
      // Logout tetap boleh berjalan saat koneksi bermasalah.
    }
    try {
      await _messaging.deleteToken();
    } on Exception {
      // Token akan diganti saat pengguna masuk berikutnya.
    }
  }

  static Future<void> _registerToken(String token) async {
    final session = Supabase.instance.client.auth.currentSession;
    if (session == null) return;
    try {
      await Supabase.instance.client.rpc(
        'register_push_token',
        params: {'p_token': token, 'p_platform': 'android'},
      );
    } on Exception {
      // Notifikasi in-app tetap berjalan jika pendaftaran perangkat gagal.
    }
  }

  static Future<void> _showForegroundNotification(RemoteMessage message) async {
    if (!Platform.isAndroid) return;
    final title = message.notification?.title ?? message.data['title'];
    final body = message.notification?.body ?? message.data['body'];
    if (title == null && body == null) return;

    await _localNotifications.show(
      message.messageId?.hashCode ??
          DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title ?? 'TemuBarang',
      body ?? '',
      NotificationDetails(
        android: AndroidNotificationDetails(
          claimNotificationChannelId,
          'Notifikasi klaim',
          channelDescription: 'Notifikasi saat laporanmu diklaim.',
          icon: notificationIcon,
          importance: Importance.max,
          priority: Priority.high,
          color: const Color(0xFF789681),
        ),
      ),
      payload: message.data['report_id'],
    );
  }

  static void _openMessage(RemoteMessage message) {
    final reportId = message.data['report_id'];
    if (reportId != null && reportId.isNotEmpty) {
      pendingPushReportId.value = reportId;
    }
  }
}
