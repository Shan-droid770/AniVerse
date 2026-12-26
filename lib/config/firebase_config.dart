import 'package:anymex/firebase_options.dart';

/// Whether `flutterfire configure` has been run for this app. While
/// firebase_options.dart still holds its placeholders, Firebase is skipped and
/// push notifications are off.
bool get isFirebaseConfigured {
  try {
    return DefaultFirebaseOptions.currentPlatform.projectId !=
        'not-configured';
  } catch (_) {
    return false;
  }
}
