import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'services/api_service.dart';
import 'screens/login_screen.dart';
import 'theme/tesla_theme.dart';
import 'theme/theme_controller.dart';

Future<void> _registerPushToken() async {
  try {
    final messaging = FirebaseMessaging.instance;
    await messaging.requestPermission(alert: true, badge: true, sound: true);
    final token = await messaging.getToken();
    final email = FirebaseAuth.instance.currentUser?.email;
    if (token == null || email == null || email.isEmpty) return;

    final users = await FirebaseFirestore.instance
        .collection('users')
        .where('email', isEqualTo: email)
        .limit(1)
        .get();
    for (final doc in users.docs) {
      await doc.reference.update({'fcm_token': token});
      return;
    }
  } catch (e) {
    debugPrint('Push notification setup failed: $e');
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load custom backend URL from shared preferences
  try {
    final prefs = await SharedPreferences.getInstance();
    final customUrl = prefs.getString('custom_backend_url');
    if (customUrl != null && customUrl.isNotEmpty) {
      ApiService.setCustomBaseUrl(customUrl);
    }
  } catch (e) {
    debugPrint('Failed to load custom backend URL: $e');
  }

  try {
    await Firebase.initializeApp();
  } catch (e) {
    debugPrint('Firebase initialization failed: $e');
  }

  await _registerPushToken();

  final themeController = await ThemeController.load();
  runApp(FaceRecognitionApp(themeController: themeController));
}

class FaceRecognitionApp extends StatefulWidget {
  final ThemeController? themeController;

  const FaceRecognitionApp({super.key, this.themeController});

  @override
  State<FaceRecognitionApp> createState() => _FaceRecognitionAppState();
}

class _FaceRecognitionAppState extends State<FaceRecognitionApp> {
  late final ThemeController _themeController =
      widget.themeController ?? ThemeController.system();

  @override
  Widget build(BuildContext context) {
    return ThemeScope(
      controller: _themeController,
      child: AnimatedBuilder(
        animation: _themeController,
        builder: (context, child) {
          return MaterialApp(
            title: 'Gurukul School Attendance',
            theme: TeslaTheme.light(),
            darkTheme: TeslaTheme.dark(),
            themeMode: _themeController.mode,
            home: const LoginScreen(),
            debugShowCheckedModeBanner: false,
          );
        },
      ),
    );
  }
}