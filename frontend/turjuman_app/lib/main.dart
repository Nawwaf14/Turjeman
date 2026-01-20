/// Turjuman Al-Quran - Main Entry Point
/// =====================================
/// A real-time Quran recitation recognizer that displays
/// Ayah text, translation, and Tafsir as you recite.

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_fonts/google_fonts.dart';

import 'bloc/ayah_bloc.dart';
import 'screens/home_screen.dart';
import 'services/audio_service.dart';
import 'services/websocket_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TurjumanApp());
}

class TurjumanApp extends StatelessWidget {
  const TurjumanApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        // Provide services as repositories
        RepositoryProvider<AudioService>(
          create: (_) => AudioService(),
          lazy: false,
        ),
        RepositoryProvider<WebSocketService>(
          create: (_) => WebSocketService(
            // Default to localhost for development
            // Update this to your server's IP for testing on device
            serverAddress: 'ws://localhost:8000/ws/audio',
          ),
        ),
      ],
      child: BlocProvider(
        create: (context) => AyahBloc(
          audioService: context.read<AudioService>(),
          webSocketService: context.read<WebSocketService>(),
        ),
        child: MaterialApp(
          title: 'Turjuman Al-Quran',
          debugShowCheckedModeBanner: false,

          // Theme Configuration
          theme: _buildLightTheme(),
          darkTheme: _buildDarkTheme(),
          themeMode: ThemeMode.system,

          // Localization
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [
            Locale('en'), // English
            Locale('ar'), // Arabic
          ],

          // Home Screen
          home: const HomeScreen(),
        ),
      ),
    );
  }

  /// Build the light theme
  ThemeData _buildLightTheme() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF1B5E20), // Islamic green
      brightness: Brightness.light,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      textTheme: GoogleFonts.notoSansArabicTextTheme(
        ThemeData.light().textTheme,
      ).copyWith(
        // Ensure display styles work well with Arabic
        displayLarge: GoogleFonts.amiri(fontSize: 36),
        displayMedium: GoogleFonts.amiri(fontSize: 32),
        displaySmall: GoogleFonts.amiri(fontSize: 28),
      ),
      appBarTheme: AppBarTheme(
        centerTitle: true,
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
      ),
      cardTheme: CardTheme(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  /// Build the dark theme
  ThemeData _buildDarkTheme() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF4CAF50), // Lighter green for dark mode
      brightness: Brightness.dark,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      textTheme: GoogleFonts.notoSansArabicTextTheme(
        ThemeData.dark().textTheme,
      ).copyWith(
        displayLarge: GoogleFonts.amiri(fontSize: 36, color: Colors.white),
        displayMedium: GoogleFonts.amiri(fontSize: 32, color: Colors.white),
        displaySmall: GoogleFonts.amiri(fontSize: 28, color: Colors.white),
      ),
      appBarTheme: AppBarTheme(
        centerTitle: true,
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
      ),
      cardTheme: CardTheme(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }
}
