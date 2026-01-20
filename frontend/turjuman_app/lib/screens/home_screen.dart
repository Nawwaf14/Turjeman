/// Home Screen
/// ============
/// Main screen of Turjuman Al-Quran with karaoke-style split layout.
///
/// Layout:
/// ┌─────────────────────────────────┐
/// │         Arabic Ayah             │  (Expanded - 2 flex)
/// ├─────────────────────────────────┤
/// │         Translation             │  (Expanded - 1 flex)
/// ├─────────────────────────────────┤
/// │           Tafsir                │  (Expanded - 1 flex)
/// ├─────────────────────────────────┤
/// │      Control Button             │
/// └─────────────────────────────────┘

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';

import '../bloc/ayah_bloc.dart';
import '../bloc/ayah_event.dart';
import '../bloc/ayah_state.dart';
import '../models/ayah_model.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();

    // Pulsing animation for listening indicator
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.15).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Theme.of(context).colorScheme.primary.withOpacity(0.1),
              Theme.of(context).colorScheme.surface,
            ],
          ),
        ),
        child: SafeArea(
          child: BlocBuilder<AyahBloc, AyahState>(
            builder: (context, state) {
              return Column(
                children: [
                  // Header
                  _buildHeader(context, state),

                  // Main Content Area
                  Expanded(
                    child: _buildMainContent(context, state),
                  ),

                  // Control Button
                  _buildControlButton(context, state),

                  const SizedBox(height: 24),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// Build the header with app title and status
  Widget _buildHeader(BuildContext context, AyahState state) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          // App Icon
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.auto_stories,
              color: Theme.of(context).colorScheme.primary,
              size: 28,
            ),
          ),
          const SizedBox(width: 12),

          // Title
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Turjuman Al-Quran',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                Text(
                  _getStatusText(state),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: _getStatusColor(context, state),
                      ),
                ),
              ],
            ),
          ),

          // Settings Button
          IconButton(
            onPressed: () => _showSettingsDialog(context),
            icon: const Icon(Icons.settings),
          ),
        ],
      ),
    );
  }

  /// Get status text based on current state
  String _getStatusText(AyahState state) {
    if (state is AyahListening) return 'Listening...';
    if (state is AyahProcessing) return 'Processing...';
    if (state is AyahLoaded) return 'Ayah Detected';
    if (state is AyahConnecting) return 'Connecting...';
    if (state is AyahDisconnected) return 'Disconnected';
    if (state is AyahErrorState) return 'Error';
    return 'Ready';
  }

  /// Get status color based on current state
  Color _getStatusColor(BuildContext context, AyahState state) {
    if (state is AyahListening) return Colors.green;
    if (state is AyahLoaded) return Colors.blue;
    if (state is AyahErrorState || state is AyahDisconnected) return Colors.red;
    return Theme.of(context).colorScheme.onSurfaceVariant;
  }

  /// Build the main content area with 3 sections
  Widget _buildMainContent(BuildContext context, AyahState state) {
    AyahModel? ayah;

    if (state is AyahLoaded) {
      ayah = state.ayah;
    } else if (state is AyahErrorState) {
      ayah = state.previousAyah;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          // Arabic Ayah Section (2 flex)
          Expanded(
            flex: 2,
            child: _buildArabicSection(context, ayah, state),
          ),

          const SizedBox(height: 8),

          // Translation Section (1 flex)
          Expanded(
            flex: 1,
            child: _buildTranslationSection(context, ayah),
          ),

          const SizedBox(height: 8),

          // Tafsir Section (1 flex)
          Expanded(
            flex: 1,
            child: _buildTafsirSection(context, ayah),
          ),
        ],
      ),
    );
  }

  /// Build the Arabic Ayah section
  Widget _buildArabicSection(
      BuildContext context, AyahModel? ayah, AyahState state) {
    final bool isListening =
        state is AyahListening || (state is AyahLoaded && state.isListening);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer.withOpacity(0.3),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Theme.of(context).colorScheme.primary.withOpacity(0.2),
          width: 1,
        ),
      ),
      child: Column(
        children: [
          // Surah/Ayah Reference
          if (ayah != null && !ayah.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '${ayah.surahName} - آية ${ayah.ayahNumber}',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),

          const SizedBox(height: 16),

          // Arabic Text
          Expanded(
            child: Center(
              child: ayah != null && !ayah.isEmpty
                  ? SingleChildScrollView(
                      child: Text(
                        ayah.arabicText,
                        style: GoogleFonts.amiri(
                          fontSize: 32,
                          height: 1.8,
                          fontWeight: FontWeight.w400,
                        ),
                        textAlign: TextAlign.center,
                        textDirection: TextDirection.rtl,
                      ),
                    )
                  : _buildPlaceholder(context, isListening),
            ),
          ),

          // Confidence indicator
          if (ayah != null && ayah.confidence != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.verified,
                    size: 16,
                    color: _getConfidenceColor(ayah.confidence!),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${ayah.confidence!.toStringAsFixed(0)}% match',
                    style: TextStyle(
                      fontSize: 12,
                      color: _getConfidenceColor(ayah.confidence!),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// Get color based on confidence level
  Color _getConfidenceColor(double confidence) {
    if (confidence >= 90) return Colors.green;
    if (confidence >= 75) return Colors.orange;
    return Colors.red;
  }

  /// Build placeholder for when no Ayah is detected
  Widget _buildPlaceholder(BuildContext context, bool isListening) {
    if (isListening) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ScaleTransition(
            scale: _pulseAnimation,
            child: Icon(
              Icons.mic,
              size: 48,
              color: Theme.of(context).colorScheme.primary.withOpacity(0.5),
            ),
          ),
          const SizedBox(height: 16),
          SpinKitWave(
            color: Theme.of(context).colorScheme.primary.withOpacity(0.5),
            size: 30,
          ),
          const SizedBox(height: 16),
          Text(
            'Waiting for recitation...',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 16,
            ),
          ),
        ],
      );
    }

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.auto_stories,
          size: 64,
          color: Theme.of(context).colorScheme.primary.withOpacity(0.3),
        ),
        const SizedBox(height: 16),
        Text(
          'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
          style: GoogleFonts.amiri(
            fontSize: 24,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          textDirection: TextDirection.rtl,
        ),
        const SizedBox(height: 8),
        Text(
          'Tap the button below to start',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  /// Build the Translation section
  Widget _buildTranslationSection(BuildContext context, AyahModel? ayah) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.secondaryContainer.withOpacity(0.3),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Label
          Row(
            children: [
              Icon(
                Icons.translate,
                size: 18,
                color: Theme.of(context).colorScheme.secondary,
              ),
              const SizedBox(width: 8),
              Text(
                'Translation',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.secondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Translation Text
          Expanded(
            child: SingleChildScrollView(
              child: Text(
                ayah != null && !ayah.isEmpty
                    ? ayah.translation
                    : 'Translation will appear here...',
                style: TextStyle(
                  fontSize: 16,
                  height: 1.5,
                  color: ayah != null && !ayah.isEmpty
                      ? Theme.of(context).colorScheme.onSurface
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Build the Tafsir section
  Widget _buildTafsirSection(BuildContext context, AyahModel? ayah) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.tertiaryContainer.withOpacity(0.3),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Label
          Row(
            children: [
              Icon(
                Icons.menu_book,
                size: 18,
                color: Theme.of(context).colorScheme.tertiary,
              ),
              const SizedBox(width: 8),
              Text(
                'Tafsir',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.tertiary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Tafsir Text
          Expanded(
            child: SingleChildScrollView(
              child: Text(
                ayah != null && !ayah.isEmpty
                    ? ayah.tafsir
                    : 'Tafsir (exegesis) will appear here...',
                style: TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  color: ayah != null && !ayah.isEmpty
                      ? Theme.of(context).colorScheme.onSurface
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Build the main control button
  Widget _buildControlButton(BuildContext context, AyahState state) {
    final bool isListening =
        state is AyahListening || (state is AyahLoaded && state.isListening);
    final bool isConnecting = state is AyahConnecting;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          // Reset Button (only show when we have an Ayah)
          if (state is AyahLoaded)
            IconButton.filled(
              onPressed: () {
                context.read<AyahBloc>().add(const ResetMatcher());
              },
              icon: const Icon(Icons.refresh),
              tooltip: 'Reset',
            ),

          const SizedBox(width: 16),

          // Main Listen Button
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              height: 56,
              child: FilledButton.icon(
                onPressed: isConnecting
                    ? null
                    : () {
                        if (isListening) {
                          context.read<AyahBloc>().add(const StopListening());
                        } else {
                          context.read<AyahBloc>().add(const StartListening());
                        }
                      },
                icon: isConnecting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Icon(isListening ? Icons.stop : Icons.mic),
                label: Text(
                  isConnecting
                      ? 'Connecting...'
                      : isListening
                          ? 'Stop Listening'
                          : 'Start Listening',
                  style: const TextStyle(fontSize: 16),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: isListening
                      ? Colors.red
                      : Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Show settings dialog
  void _showSettingsDialog(BuildContext context) {
    final TextEditingController serverController = TextEditingController(
      text: 'ws://localhost:8000/ws/audio',
    );

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Settings'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: serverController,
              decoration: const InputDecoration(
                labelText: 'Server Address',
                hintText: 'ws://192.168.1.100:8000/ws/audio',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Enter your server\'s local IP address to connect from a mobile device.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              context.read<AyahBloc>().add(
                    UpdateServerAddress(serverController.text),
                  );
              Navigator.pop(context);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}
