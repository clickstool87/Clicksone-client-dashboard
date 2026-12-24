import 'package:flutter/material.dart';

/// Shown when the dashboard was built without its Firebase settings
/// (client_web.json): it never runs without the live data.
class ConfigErrorApp extends StatelessWidget {
  const ConfigErrorApp({super.key});

  @override
  Widget build(BuildContext context) => const MaterialApp(
    title: 'Clicksone',
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(28),
          child: Text(
            'The dashboard was built without its Firebase settings.\n'
            'Build it again with --dart-define-from-file=client_web.json.',
            key: ValueKey('csr-config-error'),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    ),
  );
}
