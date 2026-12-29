class NoteItem {
  final String id;
  final String text;
  final DateTime? reminderTime;
  bool isDone;
  bool reminderTriggered;

  NoteItem({
    required this.id,
    required this.text,
    this.reminderTime,
    this.isDone = false,
    this.reminderTriggered = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'reminderTime': reminderTime?.toIso8601String(),
        'isDone': isDone,
        'reminderTriggered': reminderTriggered,
      };

  factory NoteItem.fromJson(Map<String, dynamic> json) => NoteItem(
        id: json['id'] as String,
        text: json['text'] as String,
        reminderTime: json['reminderTime'] != null
            ? DateTime.tryParse(json['reminderTime'] as String)
            : null,
        isDone: json['isDone'] as bool? ?? false,
        reminderTriggered: json['reminderTriggered'] as bool? ?? false,
      );
}

class AlarmItem {
  final String id;
  final int hour;
  final int minute;
  final String label;
  bool enabled;

  AlarmItem({
    required this.id,
    required this.hour,
    required this.minute,
    required this.label,
    this.enabled = true,
  });

  String get formattedTime {
    final h = hour.toString().padLeft(2, '0');
    final m = minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'hour': hour,
        'minute': minute,
        'label': label,
        'enabled': enabled,
      };

  factory AlarmItem.fromJson(Map<String, dynamic> json) => AlarmItem(
        id: json['id'] as String,
        hour: json['hour'] as int,
        minute: json['minute'] as int,
        label: json['label'] as String? ?? 'Wake up!',
        enabled: json['enabled'] as bool? ?? true,
      );
}

class PendingCommand {
  final String id;
  final String rawText;
  final String actionType;
  final String summary;
  final Map<String, dynamic> payload;
  String status; // 'pending', 'executed', 'rejected'
  final DateTime timestamp;

  PendingCommand({
    required this.id,
    required this.rawText,
    required this.actionType,
    required this.summary,
    this.payload = const {},
    this.status = 'pending',
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();
}

class DiagnosticResult {
  final String name;
  final bool passed;
  final String detail;

  DiagnosticResult({
    required this.name,
    required this.passed,
    required this.detail,
  });
}

