class ChatMessage {
  final String id;
  final String role; // 'user', 'assistant', 'system'
  final String text;
  final DateTime timestamp;
  final String? animation;

  ChatMessage({
    required this.id,
    required this.role,
    required this.text,
    required this.timestamp,
    this.animation,
  });

  bool get isUser => role == 'user';
  bool get isAssistant => role == 'assistant';
  bool get isSystem => role == 'system';

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id'] ?? DateTime.now().millisecondsSinceEpoch.toString(),
      role: json['role'] ?? 'assistant',
      text: json['text'] ?? '',
      timestamp: json['timestamp'] != null
          ? DateTime.fromMillisecondsSinceEpoch((json['timestamp'] * 1000).toInt())
          : DateTime.now(),
      animation: json['animation'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'role': role,
      'text': text,
      'timestamp': timestamp.millisecondsSinceEpoch ~/ 1000,
      'animation': animation,
    };
  }
}
