/// Ayah BLoC
/// ==========
/// Business Logic Component for managing Ayah recognition state.
///
/// This BLoC coordinates:
/// - Audio recording lifecycle
/// - WebSocket communication
/// - State transitions based on recognition results

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../models/ayah_model.dart';
import '../services/audio_service.dart';
import '../services/websocket_service.dart';
import 'ayah_event.dart';
import 'ayah_state.dart';

class AyahBloc extends Bloc<AyahEvent, AyahState> {
  final AudioService _audioService;
  final WebSocketService _webSocketService;

  StreamSubscription<Uint8List>? _audioSubscription;
  StreamSubscription<Map<String, dynamic>>? _wsSubscription;

  /// Current Ayah for maintaining display during state transitions
  AyahModel? _currentAyah;

  AyahBloc({
    required AudioService audioService,
    required WebSocketService webSocketService,
  })  : _audioService = audioService,
        _webSocketService = webSocketService,
        super(const AyahInitial()) {
    // Register event handlers
    on<StartListening>(_onStartListening);
    on<StopListening>(_onStopListening);
    on<AudioDataReady>(_onAudioDataReady);
    on<AyahReceived>(_onAyahReceived);
    on<AyahError>(_onAyahError);
    on<ResetMatcher>(_onResetMatcher);
    on<ConnectionStatusChanged>(_onConnectionStatusChanged);
    on<UpdateServerAddress>(_onUpdateServerAddress);

    // Listen to WebSocket messages
    _setupWebSocketListener();
  }

  /// Set up listener for WebSocket messages
  void _setupWebSocketListener() {
    _wsSubscription = _webSocketService.messages.listen(
      (data) {
        _handleWebSocketMessage(data);
      },
      onError: (error) {
        add(AyahError(error.toString()));
      },
    );

    // Listen to connection status
    _webSocketService.connectionStatus.listen((isConnected) {
      add(ConnectionStatusChanged(isConnected));
    });
  }

  /// Handle incoming WebSocket messages
  void _handleWebSocketMessage(Map<String, dynamic> data) {
    // Check if this is an Ayah match
    if (data.containsKey('arabic_text')) {
      final ayah = AyahModel.fromJson(data);
      add(AyahReceived(ayah));
    }
    // Check for status messages
    else if (data.containsKey('status')) {
      final status = data['status'] as String;
      if (status == 'listening') {
        // Server is processing, update transcription if available
        final transcription = data['transcription'] as String?;
        if (state is AyahListening) {
          emit(AyahListening(lastTranscription: transcription));
        }
      }
    }
    // Check for errors
    else if (data.containsKey('error')) {
      add(AyahError(data['error'] as String));
    }
  }

  /// Handle StartListening event
  Future<void> _onStartListening(
    StartListening event,
    Emitter<AyahState> emit,
  ) async {
    try {
      // Connect to WebSocket if not connected
      if (!_webSocketService.isConnected) {
        emit(const AyahConnecting());
        await _webSocketService.connect();
      }

      // Request microphone permission and start recording
      final hasPermission = await _audioService.requestPermission();
      if (!hasPermission) {
        emit(const AyahErrorState(
          message: 'Microphone permission denied',
        ));
        return;
      }

      // Start audio recording
      await _audioService.startRecording();

      // Listen to audio data stream
      _audioSubscription = _audioService.audioStream.listen(
        (audioData) {
          add(AudioDataReady(audioData.toList()));
        },
        onError: (error) {
          add(AyahError('Audio error: $error'));
        },
      );

      emit(const AyahListening());
    } catch (e) {
      emit(AyahErrorState(
        message: 'Failed to start listening: $e',
        previousAyah: _currentAyah,
      ));
    }
  }

  /// Handle StopListening event
  Future<void> _onStopListening(
    StopListening event,
    Emitter<AyahState> emit,
  ) async {
    // Cancel audio subscription
    await _audioSubscription?.cancel();
    _audioSubscription = null;

    // Stop recording
    await _audioService.stopRecording();

    // Emit appropriate state
    if (_currentAyah != null) {
      emit(AyahLoaded(ayah: _currentAyah!, isListening: false));
    } else {
      emit(const AyahInitial());
    }
  }

  /// Handle AudioDataReady event
  Future<void> _onAudioDataReady(
    AudioDataReady event,
    Emitter<AyahState> emit,
  ) async {
    // Send audio data to server via WebSocket
    if (_webSocketService.isConnected) {
      _webSocketService.sendAudio(Uint8List.fromList(event.audioData));
    }
  }

  /// Handle AyahReceived event
  void _onAyahReceived(
    AyahReceived event,
    Emitter<AyahState> emit,
  ) {
    _currentAyah = event.ayah;
    emit(AyahLoaded(ayah: event.ayah, isListening: true));
  }

  /// Handle AyahError event
  void _onAyahError(
    AyahError event,
    Emitter<AyahState> emit,
  ) {
    emit(AyahErrorState(
      message: event.message,
      previousAyah: _currentAyah,
    ));
  }

  /// Handle ResetMatcher event
  Future<void> _onResetMatcher(
    ResetMatcher event,
    Emitter<AyahState> emit,
  ) async {
    // Send reset command to server
    _webSocketService.sendText('reset');
    _currentAyah = null;

    // Keep listening if we were listening
    if (state is AyahListening || state is AyahLoaded) {
      emit(const AyahListening());
    } else {
      emit(const AyahInitial());
    }
  }

  /// Handle ConnectionStatusChanged event
  void _onConnectionStatusChanged(
    ConnectionStatusChanged event,
    Emitter<AyahState> emit,
  ) {
    if (!event.isConnected) {
      // Stop listening if disconnected
      _audioSubscription?.cancel();
      _audioSubscription = null;
      _audioService.stopRecording();

      emit(AyahDisconnected(
        reason: 'Lost connection to server',
      ));
    }
  }

  /// Handle UpdateServerAddress event
  Future<void> _onUpdateServerAddress(
    UpdateServerAddress event,
    Emitter<AyahState> emit,
  ) async {
    // Disconnect from current server
    await _webSocketService.disconnect();

    // Update address
    _webSocketService.updateServerAddress(event.address);

    emit(const AyahInitial());
  }

  @override
  Future<void> close() async {
    // Clean up subscriptions
    await _audioSubscription?.cancel();
    await _wsSubscription?.cancel();

    // Stop services
    await _audioService.stopRecording();
    await _webSocketService.disconnect();

    return super.close();
  }
}
