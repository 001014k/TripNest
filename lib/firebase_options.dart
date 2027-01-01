// FlutterFire CLI로 생성된 파일입니다.
// ignore_for_file: type=lint
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Firebase 앱에서 사용할 기본 [FirebaseOptions] 설정입니다.
///
/// 사용 예시:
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
      throw UnsupportedError(
        'DefaultFirebaseOptions have not been configured for web - '
        'you can reconfigure this by running the FlutterFire CLI again.',
      );
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for macos - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.windows:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for windows - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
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

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBAZnyNZcsGRo_w0Oz5WWFJphkdpdeYBV4',
    appId: '1:825087758680:android:fd6e9e1b0e741c7b45952d',
    messagingSenderId: '825087758680',
    projectId: 'gen-lang-client-0959563244',
    storageBucket: 'gen-lang-client-0959563244.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyAXjwMXU5qLSJVCcb2wnqLxSpknOO_FgkQ',
    appId: '1:825087758680:ios:bbfd9c004dc5e48a45952d',
    messagingSenderId: '825087758680',
    projectId: 'gen-lang-client-0959563244',
    storageBucket: 'gen-lang-client-0959563244.firebasestorage.app',
    iosBundleId: 'com.kimmyungjong.fluttertrip',
  );
}
