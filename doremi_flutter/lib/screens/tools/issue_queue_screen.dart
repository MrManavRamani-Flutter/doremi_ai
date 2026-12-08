import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/issue_logger.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common_ui.dart';

class IssueQueueScreen extends StatefulWidget {
  const IssueQueueScreen({super.key});

  @override
  State<IssueQueueScreen> createState() => _IssueQueueScreenState();
}

class _IssueQueueScreenState extends State<IssueQueueScreen> {
  final IssueLogger _logger = IssueLogger();

  @override
  void initState() {
    super.initState();
    _logger.addListener(_onUpdate);
  }

  @override
  void dispose() {
    _logger.removeListener(_onUpdate);
    super.dispose();
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  void _copyAllReport() {
    final buf = StringBuffer();
    for (final i in _logger.issues) {
      buf.writeln('[${i.fixed ? "FIXED" : "OPEN"}] (${i.source}) ${i.timestamp}');
      buf.writeln(i.message);
      if (i.stack.isNotEmpty) buf.writeln(i.stack);
      buf.writeln('---');
    }
    Clipboard.setData(ClipboardData(text: buf.toString()));
    AppUi.showSnack(context, 'Issue report copied!');
  }

  @override
  Widget build(BuildContext context) {
    final openCount = _logger.issues.where((e) => !e.fixed).length;

    return Scaffold(
      appBar: AppBar(
        title: Text('Auto Issue Queue ($openCount Open)'),
        actions: [
          if (_logger.issues.isNotEmpty)
            IconButton(
              tooltip: 'Copy Report',
              icon: const Icon(Icons.copy),
              onPressed: _copyAllReport,
            ),
          if (_logger.issues.isNotEmpty)
            IconButton(
              tooltip: 'Clear Queue',
              icon: const Icon(Icons.delete_sweep, color: Colors.redAccent),
              onPressed: () async {
                final ok = await AppUi.confirmDialog(
                  context,
                  title: 'Clear Issue Queue?',
                  message: 'Clear all logged runtime issues?',
                  confirmText: 'Clear',
                  isDestructive: true,
                );
                if (ok) {
                  await _logger.clearAll();
                  if (!context.mounted) return;
                  AppUi.showSnack(context, 'Issue queue cleared');
                }
              },
            ),
        ],
      ),
      body: _logger.issues.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.verified_outlined,
                        size: 64, color: AppColors.gwenEmerald),
                    SizedBox(height: 12),
                    Text(
                      'No runtime crashes or issues detected!\nAny error automatically queues here for the next version.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _logger.issues.length,
              itemBuilder: (context, idx) {
                final item = _logger.issues[idx];
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: Checkbox(
                      value: item.fixed,
                      onChanged: (_) => _logger.toggleFixed(item.id),
                    ),
                    title: Text(
                      item.message,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        decoration:
                            item.fixed ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    subtitle: Text(
                      '${item.source} • ${item.timestamp.hour.toString().padLeft(2, '0')}:${item.timestamp.minute.toString().padLeft(2, '0')}',
                      style: const TextStyle(fontSize: 11),
                    ),
                    onTap: () {
                      showDialog(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: Text(item.source),
                          content: SingleChildScrollView(
                            child: SelectableText(
                              '${item.message}\n\n${item.stack}',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: const Text('Close'),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                );
              },
            ),
    );
  }
}

