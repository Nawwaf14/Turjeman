/// Audio Service
/// ==============
/// Handles audio recording and streaming for real-time processing.
///
/// Uses the 'record' package to capture audio from the microphone
/// and stream it in chunks suitable for Whisper transcription.

import 'dart:async';
import 'dart:typed_data';

import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

/// Audio configuration optimized for Whisper speech recognition
class AudioConfig {
  /// Sample rate: Whisper expects 16kHz
  static const int sampleRate = 16000;

  /// Mono audio channel
  static const int numChannels = 1;

  /// Bit depth: 16-bit PCM
  static const int bitDepth = 16;

  /// Chunk duration in milliseconds (125ms = 2000 samples at 16kHz)
  static const int chunkDurationMs = 125;

  /// Bytes per chunk: (sampleRate * (chunkDurationMs/1000) * (bitDepth/8) * numChannels)
  static const int bytesPerChunk = 4000;
}

class AudioService {
  /// The audio recorder instance
  final AudioRecorder _recorder = AudioRecorder();

  /// Stream controller for audio data
  final StreamController<Uint8List> _audioStreamController =
      StreamController<Uint8List>.broadcast();

  /// Stream subscription for the recording stream
  StreamSubscription<Uint8List>? _recordingSubscription;

  /// Whether currently recording
  bool _isRecording = false;

  /// Audio data buffer for accumulating chunks
  final List<int> _audioBuffer = [];

  /// Get the audio data stream
  Stream<Uint8List> get audioStream => _audioStreamController.stream;

  /// Check if currently recording
  bool get isRecording => _isRecording;

  /// Request microphone permission
  Future<bool> requestPermission() async {
    final status = await Permission.microphone.request();

    if (status == PermissionStatus.granted) {
      return true;
    } else if (status == PermissionStatus.permanentlyDenied) {
      // Open app settings
      await openAppSettings();
      return false;
    }

    return false;
  }

  /// Check if microphone permission is granted
  Future<bool> hasPermission() async {
    return await Permission.microphone.isGranted;
  }

  /// Start recording audio
  Future<void> startRecording() async {
    if (_isRecording) {
      return;
    }

    // Check if recorder is available
    if (!await _recorder.hasPermission()) {
      throw Exception('Microphone permission not granted');
    }

    // Configure the recording
    const config = RecordConfig(
      encoder: AudioEncoder.pcm16bits,
      sampleRate: AudioConfig.sampleRate,
      numChannels: AudioConfig.numChannels,
      bitRate: AudioConfig.sampleRate * AudioConfig.bitDepth,
    );

    // Start streaming
    final stream = await _recorder.startStream(config);

    _isRecording = true;
    _audioBuffer.clear();

    // Listen to the recording stream
    _recordingSubscription = stream.listen(
      (data) {
        _processAudioChunk(data);
      },
      onError: (error) {
        _audioStreamController.addError(error);
      },
      onDone: () {
        _isRecording = false;
      },
    );
  }

  /// Process an audio chunk
  void _processAudioChunk(Uint8List data) {
    // Add data to buffer
    _audioBuffer.addAll(data);

    // When buffer has enough data, emit a chunk
    while (_audioBuffer.length >= AudioConfig.bytesPerChunk) {
      // Extract a chunk
      final chunk = Uint8List.fromList(
        _audioBuffer.sublist(0, AudioConfig.bytesPerChunk),
      );

      // Remove the extracted data from buffer
      _audioBuffer.removeRange(0, AudioConfig.bytesPerChunk);

      // Emit the chunk
      _audioStreamController.add(chunk);
    }
  }

  /// Stop recording audio
  Future<void> stopRecording() async {
    if (!_isRecording) {
      return;
    }

    _isRecording = false;

    // Cancel the subscription
    await _recordingSubscription?.cancel();
    _recordingSubscription = null;

    // Stop the recorder
    await _recorder.stop();

    // If there's remaining data in buffer, emit it
    if (_audioBuffer.isNotEmpty) {
      _audioStreamController.add(Uint8List.fromList(_audioBuffer));
      _audioBuffer.clear();
    }
  }

  /// Pause recording
  Future<void> pauseRecording() async {
    if (_isRecording) {
      await _recorder.pause();
    }
  }

  /// Resume recording
  Future<void> resumeRecording() async {
    await _recorder.resume();
  }

  /// Get the current amplitude (for visualizations)
  Future<double> getAmplitude() async {
    if (!_isRecording) {
      return 0.0;
    }

    final amplitude = await _recorder.getAmplitude();
    // Normalize to 0-1 range
    // dBFS typically ranges from -160 to 0
    final normalized = (amplitude.current + 160) / 160;
    return normalized.clamp(0.0, 1.0);
  }

  /// Dispose of resources
  Future<void> dispose() async {
    await stopRecording();
    await _audioStreamController.close();
    _recorder.dispose();
  }
}
