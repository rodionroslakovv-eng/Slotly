// Local emulator configuration. Replace via flutterfire configure for cloud use.
import 'package:firebase_core/firebase_core.dart';

class DefaultFirebaseOptions {
  static const currentPlatform = FirebaseOptions(
    apiKey: 'demo-slotly-local-only',
    appId: '1:123456789012:web:1234567890abcdef123456',
    messagingSenderId: '123456789012',
    projectId: 'demo-slotly',
    authDomain: 'demo-slotly.firebaseapp.com',
  );
}
