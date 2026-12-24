import 'package:flutter/material.dart';

import 'screens/party_home_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PerudoApp());
}

class PerudoApp extends StatelessWidget {
  const PerudoApp({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorSchemeSeed: const Color(0xFF6C4CE0),
      scaffoldBackgroundColor: const Color(0xFF12101A),
    );
    return MaterialApp(
      title: 'PerUgo · giochi da tavolo',
      debugShowCheckedModeBanner: false,
      theme: dark,
      home: const PartyHomeScreen(),
    );
  }
}
