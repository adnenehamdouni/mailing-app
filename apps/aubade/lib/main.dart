import 'package:flutter/material.dart';

import 'app_services.dart';
import 'theme.dart';
import 'ui/inbox_page.dart';
import 'ui/login_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppServices.init();
  runApp(const AubadeApp());
}

class AubadeApp extends StatelessWidget {
  const AubadeApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Aubade Mail',
        theme: aubadeTheme(Brightness.light),
        darkTheme: aubadeTheme(Brightness.dark),
        home: FutureBuilder<bool>(
          future: AppServices.mail.restore(),
          builder: (c, s) => s.connectionState != ConnectionState.done
              ? const Scaffold(body: Center(child: CircularProgressIndicator()))
              : (s.data == true ? const InboxPage() : const LoginPage()),
        ),
      );
}
