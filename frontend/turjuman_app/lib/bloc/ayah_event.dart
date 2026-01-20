/// Ayah BLoC Events
/// =================
/// Events that can be dispatched to the AyahBloc.

import 'package:equatable/equatable.dart';
import '../models/ayah_model.dart';

/// Base class for all Ayah events
abstract class AyahEvent extends Equatable {
  const AyahEvent();

  @override
  List<Object?> get props => [];
}

/// Event to start listening for recitation
class StartListening extends AyahEvent {
  const StartListening();
}

/// Event to stop listening
class StopListening extends AyahEvent {
  const StopListening();
}

/// Event when audio data is ready to send
class AudioDataReady extends AyahEvent {
  final List<int> audioData;

  const AudioDataReady(this.audioData);

  @override
  List<Object?> get props => [audioData.length];
}

/// Event when a new Ayah match is received from the server
class AyahReceived extends AyahEvent {
  final AyahModel ayah;

  const AyahReceived(this.ayah);

  @override
  List<Object?> get props => [ayah];
}

/// Event when an error occurs
class AyahError extends AyahEvent {
  final String message;

  const AyahError(this.message);

  @override
  List<Object?> get props => [message];
}

/// Event to reset the matcher state
class ResetMatcher extends AyahEvent {
  const ResetMatcher();
}

/// Event when WebSocket connection status changes
class ConnectionStatusChanged extends AyahEvent {
  final bool isConnected;

  const ConnectionStatusChanged(this.isConnected);

  @override
  List<Object?> get props => [isConnected];
}

/// Event to update server address
class UpdateServerAddress extends AyahEvent {
  final String address;

  const UpdateServerAddress(this.address);

  @override
  List<Object?> get props => [address];
}
