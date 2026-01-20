/// Ayah BLoC States
/// =================
/// States that represent the current state of Ayah recognition.

import 'package:equatable/equatable.dart';
import '../models/ayah_model.dart';

/// Base class for all Ayah states
abstract class AyahState extends Equatable {
  const AyahState();

  @override
  List<Object?> get props => [];
}

/// Initial state when the app starts
/// User can start listening from this state
class AyahInitial extends AyahState {
  const AyahInitial();
}

/// State when the microphone is active and listening for recitation
class AyahListening extends AyahState {
  /// The last transcribed text (for debugging/display)
  final String? lastTranscription;

  const AyahListening({this.lastTranscription});

  @override
  List<Object?> get props => [lastTranscription];
}

/// State when audio is being processed/sent to server
class AyahProcessing extends AyahState {
  /// Optional message about what's happening
  final String? message;

  const AyahProcessing({this.message});

  @override
  List<Object?> get props => [message];
}

/// State when an Ayah has been successfully matched
class AyahLoaded extends AyahState {
  /// The matched Ayah data
  final AyahModel ayah;

  /// Whether currently listening for the next Ayah
  final bool isListening;

  const AyahLoaded({
    required this.ayah,
    this.isListening = true,
  });

  @override
  List<Object?> get props => [ayah, isListening];

  /// Create a copy with updated listening status
  AyahLoaded copyWith({
    AyahModel? ayah,
    bool? isListening,
  }) {
    return AyahLoaded(
      ayah: ayah ?? this.ayah,
      isListening: isListening ?? this.isListening,
    );
  }
}

/// State when an error has occurred
class AyahErrorState extends AyahState {
  /// Error message
  final String message;

  /// The previous Ayah (if any) to maintain display
  final AyahModel? previousAyah;

  const AyahErrorState({
    required this.message,
    this.previousAyah,
  });

  @override
  List<Object?> get props => [message, previousAyah];
}

/// State when connecting to the server
class AyahConnecting extends AyahState {
  const AyahConnecting();
}

/// State when disconnected from server
class AyahDisconnected extends AyahState {
  final String? reason;

  const AyahDisconnected({this.reason});

  @override
  List<Object?> get props => [reason];
}
