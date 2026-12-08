import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_colors.dart';

class AppActivityLogScreen extends StatefulWidget {
  const AppActivityLogScreen({super.key});

  @override
  State<AppActivityLogScreen> createState() => _AppActivityLogScreenState();
}

class _AppActivityLogScreenState extends State<AppActivityLogScreen> {
  static const _deviceChannel =
      MethodChannel('com.doremi.doremi_flutter/device');

  bool _hasPermission = false;
  bool _loading = true;
  List<Map<String, dynamic>> _logs = [];
  String _filter = 'All'; // All, Opened, Background

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final has =
          await _deviceChannel.invokeMethod<bool>('hasUsageStatsPermission') ??
              false;
      List<Map<String, dynamic>> logs = [];
      if (has) {
        final raw =
            await _deviceChannel.invokeListMethod<dynamic>('getAppUsageLogs');
        if (raw != null) {
          logs = raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        }
      }
      if (mounted) {
        setState(() {
          _hasPermission = has;
          _logs = logs;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openUsageSettings() async {
    await _deviceChannel
        .invokeMethod('openSystemPanel', {'panel': 'usage_stats'});
  }

  String _fmtTime(int ms) {
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '${dt.day}/${dt.month} $h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filter == 'All'
        ? _logs
        : _logs.where((l) => l['type'] == _filter).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('App & Background Activity Logs'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : !_hasPermission
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.history_toggle_off,
                            size: 64, color: AppColors.gwenCyan),
                        const SizedBox(height: 12),
                        const Text(
                          'Grant "Usage Access" permission to see which apps opened or ran in the background with exact timestamps.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white70),
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: _openUsageSettings,
                          icon: const Icon(Icons.settings),
                          label: const Text('Enable Usage Access'),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                      child: Row(
                        children: ['All', 'Opened', 'Background']
                            .map((f) => Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    label: Text(f),
                                    selected: _filter == f,
                                    onSelected: (_) =>
                                        setState(() => _filter = f),
                                  ),
                                ))
                            .toList(),
                      ),
                    ),
                    Expanded(
                      child: filtered.isEmpty
                          ? const Center(child: Text('No activity logs found in last 24h.'))
                          : ListView.builder(
                              itemCount: filtered.length,
                              itemBuilder: (context, idx) {
                                final item = filtered[idx];
                                final isOpened = item['type'] == 'Opened';
                                return ListTile(
                                  leading: Icon(
                                    isOpened
                                        ? Icons.launch
                                        : Icons.layers_outlined,
                                    color: isOpened
                                        ? AppColors.gwenEmerald
                                        : Colors.amber,
                                  ),
                                  title: Text(item['app'] as String? ?? ''),
                                  subtitle: Text(
                                    item['package'] as String? ?? '',
                                    style: const TextStyle(fontSize: 11),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  trailing: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        item['type'] as String? ?? '',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: isOpened
                                              ? AppColors.gwenEmerald
                                              : Colors.amber,
                                        ),
                                      ),
                                      Text(
                                        _fmtTime((item['timeMs'] as num).toInt()),
                                        style: const TextStyle(
                                            fontSize: 11,
                                            color: Colors.white60),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
    );
  }
}

