import 'package:flutter/material.dart';

import 'data/mail_service.dart';
import 'theme.dart';
import 'ui/inbox_page.dart';
import 'ui/login_page.dart';

void main() => runApp(const AubadeApp());

class AubadeApp extends StatelessWidget {
  const AubadeApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Aubade Mail',
        theme: aubadeTheme(Brightness.light),
        darkTheme: aubadeTheme(Brightness.dark),
        home: FutureBuilder<bool>(
          future: MailService.instance.restore(),
          builder: (c, s) => s.connectionState != ConnectionState.done
              ? const Scaffold(body: Center(child: CircularProgressIndicator()))
              : (s.data == true ? const InboxPage() : const LoginPage()),
        ),
      );
}
