import 'dart:io';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

@pragma('vm:entry-point')
class NotificationService {
  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  static final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();
  static final GlobalKey<ScaffoldMessengerState> messengerKey = GlobalKey<ScaffoldMessengerState>();

  static Future<void> initialize() async {
    // طلب الأذونات
    NotificationSettings settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      if (kDebugMode) print('User granted permission');
    }

    // إعداد الإشعارات الأمامية
    await _messaging.setForegroundNotificationPresentationOptions(
      alert: true, // تغييرها لـ true لإظهار الإشعار أثناء فتح التطبيق
      badge: true,
      sound: true,
    );

    // التعامل مع الرسائل المستلمة والتطبيق مفتوح
    FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
      if (kDebugMode) print('Got a message whilst in the foreground!');
      await saveNotificationToFirestore(message);
      _showLocalNotification(message);
    });

    // التعامل مع النقر على الإشعار والتطبيق في الخلفية
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) async {
      await saveNotificationToFirestore(message);
    });

    // التعامل مع الرسالة التي فتحت التطبيق من الإغلاق التام
    RemoteMessage? initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      await saveNotificationToFirestore(initialMessage);
    }

    // استماع لتغيير التوكن
    _messaging.onTokenRefresh.listen((newToken) {
      updateTokenInFirestore();
    });

    await updateTokenInFirestore();
  }

  static Future<void> _showLocalNotification(RemoteMessage message) async {
    const AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails(
      'high_importance_channel',
      'High Importance Notifications',
      importance: Importance.max,
      priority: Priority.high,
      showWhen: true,
    );
    const NotificationDetails platformChannelSpecifics =
        NotificationDetails(android: androidPlatformChannelSpecifics);
    
    await _localNotifications.show(
      message.hashCode,
      message.notification?.title ?? message.data['title'] ?? 'إشعار جديد',
      message.notification?.body ?? message.data['body'] ?? '',
      platformChannelSpecifics,
    );
  }

  @pragma('vm:entry-point')
  static Future<void> saveNotificationToFirestore(RemoteMessage message) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      if (message.messageId != null) {
        final existing = await FirebaseFirestore.instance
            .collection('notifications')
            .where('target', isEqualTo: user.uid)
            .where('messageId', isEqualTo: message.messageId)
            .get();
        if (existing.docs.isNotEmpty) return;
      }

      final notification = message.notification;
      
      await FirebaseFirestore.instance.collection('notifications').add({
        'target': user.uid,
        'messageId': message.messageId,
        'title': notification?.title ?? message.data['title'] ?? 'إشعار جديد',
        'body': notification?.body ?? message.data['body'] ?? '',
        'createdAt': FieldValue.serverTimestamp(),
        'sentAt': FieldValue.serverTimestamp(),
        'status': 'delivered',
        'isRead': false,
        'type': message.data['type'] ?? 'general',
        'orderId': message.data['orderId'],
      });
    } catch (e) {
      if (kDebugMode) print('Error saving notification: $e');
    }
  }

  static Future<void> updateTokenInFirestore() async {
    try {
      final User? user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      
      String? token = await _messaging.getToken();
      if (token != null) {
        await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
          'fcmToken': token,
          'lastTokenUpdate': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        if (kDebugMode) print('FCM Token updated successfully');
      }
    } catch (e) {
      if (kDebugMode) print('Error updating token: $e');
    }
  }
}
