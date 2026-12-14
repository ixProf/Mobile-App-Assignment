import 'package:flutter/material.dart';

import 'screens/home_screen.dart';

void main() => runApp(const PerformanceLabApp());

class PerformanceLabApp extends StatelessWidget {
  const PerformanceLabApp({super.key});

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xFF006B60);
    return MaterialApp(
      title: 'Performance Lab',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: accent),
        scaffoldBackgroundColor: const Color(0xFFF5F7F5),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
        ),
      ),
      home: const HomeScreen(),
    );
  }
}
