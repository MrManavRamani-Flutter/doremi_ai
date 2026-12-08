import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppIssueItem {
  final String id;
  final String source;
  final String message;
  final String stack;
  final DateTime timestamp;
  bool fixed;

  AppIssueItem({
    required this.id,
    required this.source,
    required this.message,
    required this.stack,
    required this.timestamp,
    this.fixed = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'source': source,
        'message': message,
        'stack': stack,
        'timestamp': timestamp.toIso8601String(),
        'fixed': fixed,
      };

  factory AppIssueItem.fromJson(Map<String, dynamic> json) => AppIssueItem(
        id: json['id'] as String,
        source: json['source'] as String? ?? 'Runtime',
        message: json['message'] as String? ?? '',
        stack: json['stack'] as String? ?? '',
        timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ??
            DateTime.now(),
        fixed: json['fixed'] as bool? ?? false,
      );
}

class IssueLogger extends ChangeNotifier {
  static final IssueLogger _instance = IssueLogger._internal();
  factory IssueLogger() => _instance;
  IssueLogger._internal();

  List<AppIssueItem> issues = [];

  Future<void> initialize() async {
    await _load();
    FlutterError.onError = (details) {
      FlutterError.presentError(details);
      logIssue(
        source: 'Flutter UI',
        message: details.exceptionAsString(),
        stack: details.stack?.toString() ?? '',
      );
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      logIssue(
        source: 'Async / Platform',
        message: error.toString(),
        stack: stack.toString(),
      );
      return true;
    };
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('app_issue_queue_v1');
      if (raw != null) {
        issues = (jsonDecode(raw) as List<dynamic>)
            .map((e) => AppIssueItem.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = jsonEncode(issues.map((e) => e.toJson()).toList());
      await prefs.setString('app_issue_queue_v1', jsonStr);
      // Also mirror to app documents file so ADB pre-build scanner can inspect it
      final dir = await getApplicationDocumentsDirectory();
      final f = File('${dir.path}/app_issues_log.json');
      await f.writeAsString(jsonStr);
    } catch (_) {}
  }

  Future<void> logIssue({
    required String source,
    required String message,
    String stack = '',
  }) async {
    final truncatedStack =
        stack.length > 600 ? stack.substring(0, 600) : stack;
    issues.insert(
      0,
      AppIssueItem(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        source: source,
        message: message,
        stack: truncatedStack,
        timestamp: DateTime.now(),
      ),
    );
    if (issues.length > 100) issues.removeLast();
    await _save();
    notifyListeners();
  }

  Future<void> toggleFixed(String id) async {
    final idx = issues.indexWhere((e) => e.id == id);
    if (idx != -1) {
      issues[idx].fixed = !issues[idx].fixed;
      await _save();
      notifyListeners();
    }
  }

  Future<void> clearAll() async {
    issues.clear();
    await _save();
    notifyListeners();
  }
}

