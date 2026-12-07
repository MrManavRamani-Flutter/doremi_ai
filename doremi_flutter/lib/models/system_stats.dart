class SystemStats {
  final String name;
  final String version;
  final String state; // 'idle', 'listening', 'thinking', 'speaking'
  final String activeVoice;
  final String activeLanguage;
  final double cpuPercent;
  final double ramPercent;
  final int batteryPercent;
  final bool isCharging;
  final bool hasInternet;
  final bool hasLlmKey;
  final int activeClients;
  final bool isConnected;

  SystemStats({
    this.name = "Doremi AI",
    this.version = "2.5.0",
    this.state = "idle",
    this.activeVoice = "smart_lady",
    this.activeLanguage = "hi",
    this.cpuPercent = 0.0,
    this.ramPercent = 0.0,
    this.batteryPercent = 100,
    this.isCharging = true,
    this.hasInternet = true,
    this.hasLlmKey = true,
    this.activeClients = 0,
    this.isConnected = false,
  });

  factory SystemStats.fromJson(Map<String, dynamic> json, {bool connected = true}) {
    return SystemStats(
      name: json['name'] ?? "Doremi AI",
      version: json['version'] ?? "2.5.0",
      state: json['state'] ?? "idle",
      activeVoice: json['active_voice'] ?? "smart_lady",
      activeLanguage: json['active_language'] ?? "hi",
      cpuPercent: (json['cpu_percent'] as num?)?.toDouble() ?? 0.0,
      ramPercent: (json['ram_percent'] as num?)?.toDouble() ?? 0.0,
      batteryPercent: (json['battery_percent'] as num?)?.toInt() ?? 100,
      isCharging: json['is_charging'] ?? true,
      hasInternet: json['has_internet'] ?? true,
      hasLlmKey: json['has_llm_key'] ?? true,
      activeClients: (json['active_clients'] as num?)?.toInt() ?? 1,
      isConnected: connected,
    );
  }

  SystemStats copyWith({
    String? state,
    bool? isConnected,
    String? activeVoice,
    String? activeLanguage,
  }) {
    return SystemStats(
      name: name,
      version: version,
      state: state ?? this.state,
      activeVoice: activeVoice ?? this.activeVoice,
      activeLanguage: activeLanguage ?? this.activeLanguage,
      cpuPercent: cpuPercent,
      ramPercent: ramPercent,
      batteryPercent: batteryPercent,
      isCharging: isCharging,
      hasInternet: hasInternet,
      hasLlmKey: hasLlmKey,
      activeClients: activeClients,
      isConnected: isConnected ?? this.isConnected,
    );
  }
}
