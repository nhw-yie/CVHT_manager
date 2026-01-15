import 'package:firebase_messaging/firebase_messaging.dart';

Future<void> getFcmToken() async {
  String? token = await FirebaseMessaging.instance.getToken();
  print('FCM TOKEN: $token');
}
