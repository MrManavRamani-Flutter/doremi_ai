import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../theme/app_colors.dart';

class ContactsDialerScreen extends StatefulWidget {
  const ContactsDialerScreen({super.key});

  @override
  State<ContactsDialerScreen> createState() => _ContactsDialerScreenState();
}

class _ContactsDialerScreenState extends State<ContactsDialerScreen>
    with SingleTickerProviderStateMixin {
  static const _deviceChannel =
      MethodChannel('com.doremi.doremi_flutter/device');

  late final TabController _tabController;
  List<Contact> _contacts = [];
  List<Contact> _filtered = [];
  List<Map<String, dynamic>> _callLogs = [];
  bool _loading = false;
  bool _loadingLogs = false;
  String? _error;
  String _dialNumber = '';
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadContacts();
    _loadCallLogs();
  }

  Future<void> _loadCallLogs() async {
    setState(() => _loadingLogs = true);
    await Permission.phone.request();
    final prefs = await SharedPreferences.getInstance();
    final archivedRaw = prefs.getString('archived_call_logs_v1');
    final Map<String, Map<String, dynamic>> merged = {};

    if (archivedRaw != null) {
      for (final e in jsonDecode(archivedRaw) as List<dynamic>) {
        final m = Map<String, dynamic>.from(e as Map);
        m['archived'] = true;
        final key = '${m['number']}_${m['dateMs']}';
        merged[key] = m;
      }
    }

    try {
      final raw = await _deviceChannel.invokeListMethod<dynamic>('getCallLogs');
      if (raw != null) {
        for (final e in raw) {
          final m = Map<String, dynamic>.from(e as Map);
          m['archived'] = false;
          final key = '${m['number']}_${m['dateMs']}';
          merged[key] = m;
        }
      }
    } catch (_) {}

    final sorted = merged.values.toList()
      ..sort((a, b) =>
          ((b['dateMs'] as num?) ?? 0).compareTo((a['dateMs'] as num?) ?? 0));
    if (sorted.length > 500) sorted.removeRange(500, sorted.length);
    await prefs.setString('archived_call_logs_v1', jsonEncode(sorted));

    if (mounted) {
      setState(() {
        _callLogs = sorted;
        _loadingLogs = false;
      });
    }
  }

  String _normNum(String n) => n.replaceAll(RegExp(r'[^0-9+]'), '');

  void _openContactTimeline(String title, String number) {
    final norm = _normNum(number);
    final matches = _callLogs.where((c) {
      final cn = _normNum(c['number'] as String? ?? '');
      if (norm.length >= 7 && cn.length >= 7) {
        return cn.endsWith(norm.substring(norm.length - 7)) ||
            norm.endsWith(cn.substring(cn.length - 7));
      }
      return cn == norm && norm.isNotEmpty;
    }).toList();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        builder: (_, scrollCtrl) => Column(
          children: [
            ListTile(
              title: Text(title,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
              subtitle: Text('$number • ${matches.length} total calls (Live + Archived)'),
              trailing: IconButton(
                icon: const Icon(Icons.call, color: AppColors.gwenEmerald),
                onPressed: () => _callNumber(number),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: matches.isEmpty
                  ? const Center(child: Text('No call records found for this number.'))
                  : ListView.builder(
                      controller: scrollCtrl,
                      itemCount: matches.length,
                      itemBuilder: (_, i) {
                        final m = matches[i];
                        final startMs = (m['dateMs'] as num?)?.toInt() ?? 0;
                        final durSec = (m['durationSec'] as num?)?.toInt() ?? 0;
                        final start = DateTime.fromMillisecondsSinceEpoch(startMs);
                        final end = DateTime.fromMillisecondsSinceEpoch(
                            startMs + durSec * 1000);
                        final isArchived = m['archived'] == true;
                        final type = m['type'] as String? ?? 'Other';

                        String fmtT(DateTime d) =>
                            '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}:${d.second.toString().padLeft(2, '0')}';

                        return ListTile(
                          leading: Icon(
                            type == 'Incoming'
                                ? Icons.call_received
                                : type == 'Outgoing'
                                    ? Icons.call_made
                                    : Icons.call_missed,
                            color: type == 'Missed' || type == 'Rejected'
                                ? Colors.redAccent
                                : AppColors.gwenCyan,
                          ),
                          title: Text(
                            '$type • ${start.day.toString().padLeft(2, '0')}/${start.month.toString().padLeft(2, '0')}/${start.year}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            'Start: ${fmtT(start)}  →  End: ${fmtT(end)}\nDuration: ${durSec ~/ 60}m ${durSec % 60}s',
                          ),
                          isThreeLine: true,
                          trailing: isArchived
                              ? const Chip(
                                  label: Text('Archived',
                                      style: TextStyle(fontSize: 10)),
                                )
                              : null,
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _loadContacts() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final status = await Permission.contacts.request();
    if (!status.isGranted) {
      setState(() {
        _loading = false;
        _error = 'Contacts permission required to show phone contacts.';
      });
      return;
    }
    try {
      final list = await FlutterContacts.getAll(
        properties: {ContactProperty.name, ContactProperty.phone},
      );
      setState(() {
        _contacts = list;
        _filtered = list;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _loading = false;
        _error = 'Failed to load contacts: $e';
      });
    }
  }

  void _filter(String q) {
    final lower = q.toLowerCase();
    setState(() {
      _filtered = _contacts.where((c) {
        final name = (c.displayName ?? '').toLowerCase();
        final phones = c.phones.map((p) => p.number).join(' ');
        return name.contains(lower) || phones.contains(lower);
      }).toList();
    });
  }

  Future<void> _callNumber(String number) async {
    final cleaned = number.trim();
    if (cleaned.isEmpty) return;
    final uri = Uri(scheme: 'tel', path: cleaned);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        title: const Text('Contacts & Dialer'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.dialpad), text: 'Dialer'),
            Tab(icon: Icon(Icons.contacts), text: 'Contacts'),
            Tab(icon: Icon(Icons.history), text: 'History'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildDialerTab(),
          _buildContactsTab(),
          _buildCallHistoryTab(),
        ],
      ),
    );
  }

  Widget _buildDialerTab() {
    const pad = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['*', '0', '#'],
    ];
    return Column(
      children: [
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                _dialNumber.isEmpty ? 'Enter Number' : _dialNumber,
                style: TextStyle(
                  fontSize: _dialNumber.isEmpty ? 22 : 34,
                  fontWeight: FontWeight.bold,
                  color: _dialNumber.isEmpty ? Colors.white38 : Colors.white,
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            children: pad
                .map(
                  (row) => Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: row
                        .map(
                          (d) => Padding(
                            padding: const EdgeInsets.all(6),
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.surface,
                                foregroundColor: Colors.white,
                                shape: const CircleBorder(),
                                minimumSize: const Size(70, 70),
                              ),
                              onPressed: () =>
                                  setState(() => _dialNumber += d),
                              child: Text(d,
                                  style: const TextStyle(fontSize: 24)),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                )
                .toList(),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.gwenEmerald,
                padding:
                    const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
              ),
              onPressed: () => _callNumber(_dialNumber),
              icon: const Icon(Icons.call),
              label: const Text('Call'),
            ),
            const SizedBox(width: 16),
            IconButton(
              icon: const Icon(Icons.backspace_outlined),
              onPressed: () {
                if (_dialNumber.isNotEmpty) {
                  setState(() => _dialNumber =
                      _dialNumber.substring(0, _dialNumber.length - 1));
                }
              },
            ),
          ],
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildContactsTab() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _loadContacts,
                child: const Text('Grant & Retry'),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: _searchController,
            onChanged: _filter,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search contacts...',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: _filtered.length,
            itemBuilder: (context, idx) {
              final c = _filtered[idx];
              final phone =
                  c.phones.isNotEmpty ? c.phones.first.number : 'No number';
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.gwenPink.withValues(alpha: 0.25),
                  child: Text(
                    (c.displayName?.isNotEmpty == true)
                        ? c.displayName![0].toUpperCase()
                        : '?',
                  ),
                ),
                title: Text(c.displayName ?? 'Unnamed'),
                subtitle: Text(phone),
                onTap: c.phones.isNotEmpty
                    ? () => _openContactTimeline(
                        c.displayName ?? phone, phone)
                    : null,
                trailing: c.phones.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.call,
                            color: AppColors.gwenEmerald),
                        onPressed: () => _callNumber(phone),
                      )
                    : null,
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildCallHistoryTab() {
    if (_loadingLogs) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_callLogs.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('No call history found (Grant Phone permission).',
                style: TextStyle(color: Colors.white60)),
            const SizedBox(height: 10),
            FilledButton(onPressed: _loadCallLogs, child: const Text('Refresh')),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadCallLogs,
      child: ListView.builder(
        itemCount: _callLogs.length,
        itemBuilder: (context, idx) {
          final c = _callLogs[idx];
          final name = (c['name'] as String? ?? '').isNotEmpty
              ? c['name'] as String
              : (c['number'] as String? ?? 'Unknown');
          final number = c['number'] as String? ?? '';
          final type = c['type'] as String? ?? 'Other';
          final durSec = (c['durationSec'] as num?)?.toInt() ?? 0;
          final dt = DateTime.fromMillisecondsSinceEpoch(
              (c['dateMs'] as num?)?.toInt() ?? 0);
          final timeStr =
              '${dt.day}/${dt.month} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

          final icon = type == 'Incoming'
              ? Icons.call_received
              : type == 'Outgoing'
                  ? Icons.call_made
                  : Icons.call_missed;
          final color = type == 'Missed' || type == 'Rejected'
              ? Colors.redAccent
              : type == 'Incoming'
                  ? AppColors.gwenEmerald
                  : AppColors.gwenCyan;

          final isArchived = c['archived'] == true;
          return ListTile(
            leading: Icon(icon, color: color),
            title: Text(name),
            subtitle: Text('$type • $timeStr • ${durSec}s${isArchived ? " (Archived)" : ""}'),
            onTap: () => _openContactTimeline(name, number),
            trailing: IconButton(
              icon: const Icon(Icons.call, color: AppColors.gwenEmerald),
              onPressed: () => _callNumber(number),
            ),
          );
        },
      ),
    );
  }
}

