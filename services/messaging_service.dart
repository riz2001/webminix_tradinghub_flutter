import 'package:firebase_messaging/firebase_messaging.dart';

Future<void> setupFirebaseMessaging() async {
  FirebaseMessaging messaging = FirebaseMessaging.instance;

  // Ask user permission
  await messaging.requestPermission();

  // Get token
  String? token = await messaging.getToken();
  print("🔐 FCM Token: $token");

  // Listen for messages when app is in foreground
  FirebaseMessaging.onMessage.listen((message) {
    if (message.notification != null) {
      print('🔔 Foreground: ${message.notification!.title}');
    }
  });

  // Handle background messages
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
}

Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  print('🔥 Background message received: ${message.notification?.title}');
}
