import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/splash_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const StrawRunApp());
}

class StrawRunApp extends StatelessWidget {
  const StrawRunApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Straw Run',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFFF6A821),
        fontFamily: 'Roboto',
        scaffoldBackgroundColor: const Color(0xFF8FD14F),
      ),
      home: const SplashScreen(),
    );
  }
}

/// Locks the whole game (everything after the splash) to portrait only.
Future<void> lockPortrait() {
  return SystemChrome.setPreferredOrientations(<DeviceOrientation>[
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
}

/// Allows both orientations. Used only on the loading screen.
Future<void> allowAllOrientations() {
  return SystemChrome.setPreferredOrientations(<DeviceOrientation>[
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
}
