/// WebSocket Service
/// ==================
/// Handles WebSocket communication with the backend server.
///
/// Manages:
/// - Connection lifecycle
/// - Audio data streaming
/// - JSON message parsing
/// - Automatic reconnection

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:web_socket_channel/status.dart' as status;

class WebSocketService {
  /// Default server address (change to your server's IP)
  static const String defaultServerAddress = 'ws://localhost:8000/ws/audio';

  /// Current server address
  String _serverAddress;

  /// WebSocket channel
  WebSocketChannel? _channel;

  /// Stream controller for parsed messages
  final StreamController<Map<String, dynamic>> _messageController =
      StreamController<Map<String, dynamic>>.broadcast();

  /// Stream controller for connection status
  final StreamController<bool> _connectionStatusController =
      StreamController<bool>.broadcast();

  /// Stream subscription for WebSocket messages
  StreamSubscription? _subscription;

  /// Whether currently connected
  bool _isConnected = false;

  /// Reconnection attempts
  int _reconnectAttempts = 0;
  static const int maxReconnectAttempts = 5;
  static const Duration reconnectDelay = Duration(seconds: 2);

  /// Timer for reconnection
  Timer? _reconnectTimer;

  WebSocketService({String? serverAddress})
      : _serverAddress = serverAddress ?? defaultServerAddress;

  /// Get the message stream
  Stream<Map<String, dynamic>> get messages => _messageController.stream;

  /// Get the connection status stream
  Stream<bool> get connectionStatus => _connectionStatusController.stream;

  /// Check if connected
  bool get isConnected => _isConnected;

  /// Get current server address
  String get serverAddress => _serverAddress;

  /// Update server address
  void updateServerAddress(String address) {
    _serverAddress = address;
  }

  /// Connect to the WebSocket server
  Future<void> connect() async {
    if (_isConnected) {
      return;
    }

    try {
      // Create WebSocket channel
      _channel = WebSocketChannel.connect(Uri.parse(_serverAddress));

      // Wait for connection to be ready
      await _channel!.ready;

      _isConnected = true;
      _reconnectAttempts = 0;
      _connectionStatusController.add(true);

      // Listen to messages
      _subscription = _channel!.stream.listen(
        _handleMessage,
        onError: _handleError,
        onDone: _handleDone,
      );
    } catch (e) {
      _isConnected = false;
      _connectionStatusController.add(false);
      _messageController.addError('Connection failed: $e');
      _scheduleReconnect();
    }
  }

  /// Handle incoming WebSocket message
  void _handleMessage(dynamic message) {
    try {
      if (message is String) {
        // Parse JSON message
        final data = jsonDecode(message) as Map<String, dynamic>;
        _messageController.add(data);
      } else if (message is List<int>) {
        // Binary message (not expected from server, but handle it)
        final text = utf8.decode(message);
        final data = jsonDecode(text) as Map<String, dynamic>;
        _messageController.add(data);
      }
    } catch (e) {
      _messageController.addError('Failed to parse message: $e');
    }
  }

  /// Handle WebSocket error
  void _handleError(dynamic error) {
    _messageController.addError('WebSocket error: $error');
    _isConnected = false;
    _connectionStatusController.add(false);
    _scheduleReconnect();
  }

  /// Handle WebSocket connection closed
  void _handleDone() {
    _isConnected = false;
    _connectionStatusController.add(false);
    _scheduleReconnect();
  }

  /// Schedule a reconnection attempt
  void _scheduleReconnect() {
    if (_reconnectAttempts >= maxReconnectAttempts) {
      _messageController.addError(
        'Max reconnection attempts reached. Please check your connection.',
      );
      return;
    }

    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(reconnectDelay, () {
      _reconnectAttempts++;
      connect();
    });
  }

  /// Send audio data to the server
  void sendAudio(Uint8List audioData) {
    if (_isConnected && _channel != null) {
      _channel!.sink.add(audioData);
    }
  }

  /// Send a text command to the server
  void sendText(String text) {
    if (_isConnected && _channel != null) {
      _channel!.sink.add(text);
    }
  }

  /// Send a JSON message to the server
  void sendJson(Map<String, dynamic> data) {
    sendText(jsonEncode(data));
  }

  /// Disconnect from the server
  Future<void> disconnect() async {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;

    _subscription?.cancel();
    _subscription = null;

    await _channel?.sink.close(status.normalClosure);
    _channel = null;

    _isConnected = false;
    _connectionStatusController.add(false);
  }

  /// Dispose of resources
  Future<void> dispose() async {
    await disconnect();
    await _messageController.close();
    await _connectionStatusController.close();
  }
}
