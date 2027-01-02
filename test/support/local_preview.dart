// Local-only preview with sample data. No Firebase and no live client data:
//   flutter run -d web-server --web-port 8104 -t test/support/local_preview.dart
import 'package:clicksone_client_dashboard/client/client_app.dart';
import 'package:flutter/material.dart';

import 'demo_data.dart';

void main() {
  final repository = DemoClientRepository();
  runApp(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Banner(
        message: 'DEMO',
        location: BannerLocation.bottomEnd,
        child: ClientApp(
          auth: DemoClientAuth(loggedIn: true),
          repositoryFor: (_) => repository,
        ),
      ),
    ),
  );
}
