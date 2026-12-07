import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../models/chat_message.dart';
import '../models/system_stats.dart';
import 'native_bridge.dart';

class BackendService {
  static final BackendService _instance = BackendService._internal();
  factory BackendService() => _instance;
  BackendService._internal();

  static const String wsUrl = 'ws://127.0.0.1:8765/ws';

  WebSocketChannel? _channel;
  Timer? _reconnectTimer;
  bool _isConnecting = false;

  // Reactive state notifiers for high-performance Flutter UI
  final ValueNotifier<SystemStats> statsNotifier = ValueNotifier<SystemStats>(SystemStats());
  final ValueNotifier<List<ChatMessage>> messagesNotifier = ValueNotifier<List<ChatMessage>>([
    ChatMessage(
      id: "init_1",
      role: "assistant",
      text: "नमस्ते Sir! 🎀 मैं हूँ Doremi AI! आपकी क्या मदद करूँ?",
      timestamp: DateTime.now(),
    )
  ]);
  final ValueNotifier<String> statusMessageNotifier = ValueNotifier<String>("तैयार हूँ Sir (Ready)");
  final ValueNotifier<String> avatarPoseNotifier = ValueNotifier<String>("idle");
  // Multi-Outfit Wardrobe & Full 3D Directional Control
  final ValueNotifier<String> outfitNotifier = ValueNotifier<String>("collegiate"); // 'collegiate', 'cyber', 'casual', 'celestial'
  final ValueNotifier<double> avatarYawNotifier = ValueNotifier<double>(0.0); // -1.0 to 1.0 (continuous 3D rotation)
  final ValueNotifier<bool> avatarFlippedNotifier = ValueNotifier<bool>(false);

  void setOutfit(String outfit) {
    outfitNotifier.value = outfit;
  }

  void setAvatarYaw(double yaw) {
    avatarYawNotifier.value = yaw;
  }

  void toggleFlip() {
    avatarFlippedNotifier.value = !avatarFlippedNotifier.value;
  }

  void resetRotation() {
    avatarYawNotifier.value = 0.0;
    avatarFlippedNotifier.value = false;
  }

  void connect() {
    if (_isConnecting || (statsNotifier.value.isConnected && _channel != null)) {
      return;
    }
    _isConnecting = true;

    try {
      final uri = Uri.parse(wsUrl);
      _channel = WebSocketChannel.connect(uri);

      _channel!.stream.listen(
        (data) {
          _isConnecting = false;
          _onDataReceived(data);
        },
        onDone: () {
          _isConnecting = false;
          _onDisconnected();
        },
        onError: (error) {
          _isConnecting = false;
          _onDisconnected();
        },
      );

      // Connected successfully
      statsNotifier.value = statsNotifier.value.copyWith(isConnected: true);
      _reconnectTimer?.cancel();
    } catch (e) {
      _isConnecting = false;
      _onDisconnected();
    }
  }

  void _onDataReceived(dynamic rawData) {
    try {
      final map = jsonDecode(rawData as String) as Map<String, dynamic>;
      final event = map['event'] as String?;

      if (event == 'system_stats') {
        final data = map['data'] as Map<String, dynamic>?;
        if (data != null) {
          statsNotifier.value = SystemStats.fromJson(data, connected: true);
        }
      } else if (event == 'state_change') {
        final state = map['state'] as String? ?? 'idle';
        final message = map['message'] as String? ?? '';
        statsNotifier.value = statsNotifier.value.copyWith(state: state, isConnected: true);
        statusMessageNotifier.value = message;

        if (state == 'speaking') {
          avatarPoseNotifier.value = 'speaking';
        } else if (state == 'listening') {
          avatarPoseNotifier.value = 'listening';
        } else if (state == 'thinking') {
          avatarPoseNotifier.value = 'thinking';
        } else {
          avatarPoseNotifier.value = 'idle';
        }
      } else if (event == 'message') {
        final msg = ChatMessage.fromJson(map);
        final current = List<ChatMessage>.from(messagesNotifier.value);
        current.add(msg);
        messagesNotifier.value = current;

        if (msg.animation != null && msg.animation!.isNotEmpty) {
          _triggerAvatarAnimation(msg.animation!);
        }
      } else if (event == 'animation_trigger') {
        final anim = map['animation'] as String? ?? 'idle';
        _triggerAvatarAnimation(anim);
      } else if (event == 'chat_cleared') {
        messagesNotifier.value = [];
      } else if (event == 'voice_changed') {
        final voice = map['voice'] as String? ?? 'smart_lady';
        statsNotifier.value = statsNotifier.value.copyWith(activeVoice: voice);
        if (map['message'] != null) {
          statusMessageNotifier.value = map['message'] as String;
        }
      } else if (event == 'language_changed') {
        final lang = map['lang'] as String? ?? 'hi';
        statsNotifier.value = statsNotifier.value.copyWith(activeLanguage: lang);
        if (map['message'] != null) {
          statusMessageNotifier.value = map['message'] as String;
        }
      } else if (event == 'window_mode') {
        final mode = map['mode'] as String?;
        if (mode == 'studio') {
          NativeBridge.expandToStudio();
        } else if (mode == 'pet') {
          NativeBridge.popOutAvatar();
        }
      }
    } catch (e) {
      debugPrint('Error parsing WebSocket message: $e');
    }
  }

  void _triggerAvatarAnimation(String anim) {
    if (anim == 'walk') {
      avatarPoseNotifier.value = 'walking';
    } else if (anim == 'clap') {
      avatarPoseNotifier.value = 'clapping';
    } else if (anim == 'gadget') {
      avatarPoseNotifier.value = 'gadget';
    } else if (anim == 'waving') {
      avatarPoseNotifier.value = 'waving';
    } else if (anim == 'speaking') {
      avatarPoseNotifier.value = 'speaking';
    }

    // Auto-return to idle after 3.5 seconds if it's a momentary gadget/clap/walk/waving animation
    if (['walking', 'clapping', 'gadget', 'waving'].contains(avatarPoseNotifier.value)) {
      Timer(const Duration(milliseconds: 3500), () {
        if (statsNotifier.value.state != 'speaking') {
          avatarPoseNotifier.value = 'idle';
        }
      });
    }
  }

  void _onDisconnected() {
    statsNotifier.value = statsNotifier.value.copyWith(isConnected: false);
    statusMessageNotifier.value = "⚠️ री-कनेक्टिंग... (Backend Offline)";
    _channel = null;

    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 3), () {
      connect();
    });
  }

  void _send(Map<String, dynamic> data) {
    if (_channel != null && statsNotifier.value.isConnected) {
      try {
        _channel!.sink.add(jsonEncode(data));
      } catch (e) {
        debugPrint('Error sending WebSocket data: $e');
      }
    } else {
      // Connect and queue
      connect();
    }
  }

  void sendAction(Map<String, dynamic> data) {
    _send(data);
  }

  void sendMessage(String text) {
    if (text.trim().isEmpty) return;
    _send({
      'action': 'send_message',
      'text': text.trim(),
    });
  }

  void toggleMic() {
    _send({'action': 'toggle_mic'});
  }

  void setVoice(String voicePreset) {
    _send({
      'action': 'set_voice',
      'voice': voicePreset,
    });
  }

  void setLanguage(String lang) {
    _send({
      'action': 'set_language',
      'lang': lang,
    });
  }

  void analyzeScreen() {
    _send({'action': 'screen_analyze'});
  }

  void triggerGadget() {
    _send({'action': 'gadget_action'});
  }

  void triggerClap() {
    _send({'action': 'clap_action'});
  }

  void clearChat() {
    _send({'action': 'clear_chat'});
  }

  void systemAction(String command) {
    _send({
      'action': 'system_action',
      'command': command,
    });
  }

  void dispose() {
    _reconnectTimer?.cancel();
    _channel?.sink.close();
  }
}
