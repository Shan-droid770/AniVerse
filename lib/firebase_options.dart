// Placeholder. Run `flutterfire configure` to replace this file with the
// options of your own Firebase project; until then the app runs without
// Firebase (see lib/config/firebase_config.dart).
// ignore_for_file: type=lint
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Default [FirebaseOptions] for use with your Firebase apps.
///
/// Example:
/// ```dart
/// import 'firebase_options.dart';
/// // ...
/// await Firebase.initializeApp(
///   options: DefaultFirebaseOptions.currentPlatform,
/// );
/// ```
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        return macos;
      case TargetPlatform.windows:
        return windows;
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'not-configured',
    appId: 'not-configured',
    messagingSenderId: 'not-configured',
    projectId: 'not-configured',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'not-configured',
    appId: 'not-configured',
    messagingSenderId: 'not-configured',
    projectId: 'not-configured',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'not-configured',
    appId: 'not-configured',
    messagingSenderId: 'not-configured',
    projectId: 'not-configured',
    iosBundleId: 'com.sahanofc.aniverse',
  );

  static const FirebaseOptions macos = FirebaseOptions(
    apiKey: 'not-configured',
    appId: 'not-configured',
    messagingSenderId: 'not-configured',
    projectId: 'not-configured',
    iosBundleId: 'com.sahanofc.aniverse',
  );

  static const FirebaseOptions windows = FirebaseOptions(
    apiKey: 'not-configured',
    appId: 'not-configured',
    messagingSenderId: 'not-configured',
    projectId: 'not-configured',
  );
}
