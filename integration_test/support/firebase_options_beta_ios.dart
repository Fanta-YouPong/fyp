import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

const core002BetaProjectId = 'fanta-youpong-beta';
const core002IosBundleId = 'com.mav.fyp';

const _apiKey = String.fromEnvironment('FYP_CORE_002_FIREBASE_API_KEY');
const _appId = String.fromEnvironment('FYP_CORE_002_FIREBASE_APP_ID');
const _messagingSenderId = String.fromEnvironment(
  'FYP_CORE_002_FIREBASE_MESSAGING_SENDER_ID',
);
const _storageBucket = String.fromEnvironment(
  'FYP_CORE_002_FIREBASE_STORAGE_BUCKET',
);

FirebaseOptions core002BetaIosFirebaseOptions() {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) {
    throw UnsupportedError('CORE-002 Firebase options support only iOS.');
  }
  if (_apiKey.trim().isEmpty ||
      _appId.trim().isEmpty ||
      _messagingSenderId.trim().isEmpty) {
    throw StateError('Required CORE-002 Firebase public options are missing.');
  }

  return FirebaseOptions(
    apiKey: _apiKey,
    appId: _appId,
    messagingSenderId: _messagingSenderId,
    projectId: core002BetaProjectId,
    storageBucket: _storageBucket.trim().isEmpty ? null : _storageBucket,
    iosBundleId: core002IosBundleId,
  );
}
