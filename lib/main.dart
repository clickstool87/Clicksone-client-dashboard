import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'client/client_app.dart';
import 'client/data/client_auth.dart';
import 'client/data/client_repository.dart';
import 'client/screens/config_error_app.dart';

/// The Clicksone client dashboard (web):
///
///   flutter run -d chrome --dart-define-from-file=client_web.json
///   flutter build web --release --dart-define-from-file=client_web.json
///
/// client_web.json holds the Firebase web app's settings (see README.md).
/// Without them the dashboard shows an error page: it only works on the
/// live data.
const _apiKey = String.fromEnvironment('CLIENT_FIREBASE_API_KEY');
const _appId = String.fromEnvironment('CLIENT_FIREBASE_APP_ID');
const _senderId = String.fromEnvironment('CLIENT_FIREBASE_SENDER_ID');
const _projectId = String.fromEnvironment(
  'CLIENT_FIREBASE_PROJECT_ID',
  defaultValue: 'clicksone',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (_apiKey.isEmpty || _appId.isEmpty) {
    runApp(const ConfigErrorApp());
    return;
  }
  await Firebase.initializeApp(
    options: const FirebaseOptions(
      apiKey: _apiKey,
      appId: _appId,
      messagingSenderId: _senderId,
      projectId: _projectId,
      authDomain: '$_projectId.firebaseapp.com',
      storageBucket: '$_projectId.firebasestorage.app',
    ),
  );
  final db = FirebaseFirestore.instance;
  runApp(
    ClientApp(
      auth: FirebaseClientAuth(FirebaseAuth.instance, db),
      repositoryFor: (user) => FirestoreClientRepository(db, user.uid),
    ),
  );
}
