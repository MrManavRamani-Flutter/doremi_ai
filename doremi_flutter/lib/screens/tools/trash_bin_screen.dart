import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/mobile_assistant_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common_ui.dart';

class TrashBinScreen extends StatefulWidget {
  final MobileAssistantService service;
  const TrashBinScreen({super.key, required this.service});

  @override
  State<TrashBinScreen> createState() => _TrashBinScreenState();
}

class _TrashBinScreenState extends State<TrashBinScreen> {
  List<Map<String, String>> _deletedAccounts = [];
  List<Map<String, dynamic>> _deletedMedia = []; // {'type': 'photo'|'audio'|'video', 'name':..., 'path':..., 'hidden':...}
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadTrash();
  }

  Future<void> _loadTrash() async {
    final prefs = await SharedPreferences.getInstance();
    final accRaw = prefs.getString('accounts_vault_trash_v2');
    final mediaRaw = prefs.getString('deleted_media_v2');
    if (mounted) {
      setState(() {
        _deletedAccounts = accRaw == null
            ? []
            : (jsonDecode(accRaw) as List<dynamic>)
                .map((e) => Map<String, String>.from(e as Map))
                .toList();
        _deletedMedia = mediaRaw == null
            ? []
            : (jsonDecode(mediaRaw) as List<dynamic>)
                .map((e) => Map<String, dynamic>.from(e as Map))
                .toList();
        _loading = false;
      });
    }
  }

  Future<void> _restoreAccount(int idx) async {
    final prefs = await SharedPreferences.getInstance();
    final item = _deletedAccounts.removeAt(idx);
    final activeRaw = prefs.getString('accounts_vault_v2');
    final active = activeRaw == null
        ? <Map<String, String>>[]
        : (jsonDecode(activeRaw) as List<dynamic>)
            .map((e) => Map<String, String>.from(e as Map))
            .toList();
    active.insert(0, item);
    await prefs.setString('accounts_vault_v2', jsonEncode(active));
    await prefs.setString('accounts_vault_trash_v2', jsonEncode(_deletedAccounts));
    if (mounted) {
      setState(() {});
      AppUi.showSnack(context, 'Account restored!');
    }
  }

  Future<void> _restoreMedia(int idx) async {
    final prefs = await SharedPreferences.getInstance();
    final item = _deletedMedia.removeAt(idx);
    final type = item['type'] as String? ?? 'photo';

    if (type == 'photo') {
      final raw = prefs.getString('saved_photos_v2');
      final list = raw == null
          ? <Map<String, dynamic>>[]
          : (jsonDecode(raw) as List<dynamic>)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
      list.insert(0, {'path': item['path'], 'hidden': item['hidden'] == true});
      await prefs.setString('saved_photos_v2', jsonEncode(list));
    } else if (type == 'audio') {
      final raw = prefs.getString('saved_tracks_v2');
      final list = raw == null
          ? <Map<String, String>>[]
          : (jsonDecode(raw) as List<dynamic>)
              .map((e) => Map<String, String>.from(e as Map))
              .toList();
      list.insert(0, {'name': item['name'] as String, 'path': item['path'] as String});
      await prefs.setString('saved_tracks_v2', jsonEncode(list));
    } else if (type == 'video') {
      final raw = prefs.getString('saved_videos_v2');
      final list = raw == null
          ? <Map<String, String>>[]
          : (jsonDecode(raw) as List<dynamic>)
              .map((e) => Map<String, String>.from(e as Map))
              .toList();
      list.insert(0, {'name': item['name'] as String, 'path': item['path'] as String});
      await prefs.setString('saved_videos_v2', jsonEncode(list));
    }

    await prefs.setString('deleted_media_v2', jsonEncode(_deletedMedia));
    if (mounted) {
      setState(() {});
      AppUi.showSnack(context, 'Restored ${item['name'] ?? type}!');
    }
  }

  Future<void> _emptyAllTrash() async {
    final ok = await AppUi.confirmDialog(
      context,
      title: 'Empty Entire Trash?',
      message: 'All deleted Alarms, Notes, Accounts & Media items will be permanently removed from Trash.',
      confirmText: 'Empty Trash',
      isDestructive: true,
    );
    if (!ok || !mounted) return;
    await widget.service.emptyAlarmsAndNotesTrash();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('accounts_vault_trash_v2');
    await prefs.remove('deleted_media_v2');
    if (mounted) {
      setState(() {
        _deletedAccounts.clear();
        _deletedMedia.clear();
      });
      AppUi.showSnack(context, 'Trash emptied!');
    }
  }

  @override
  Widget build(BuildContext context) {
    final alarms = widget.service.deletedAlarms;
    final notes = widget.service.deletedNotes;
    final totalCount =
        alarms.length + notes.length + _deletedAccounts.length + _deletedMedia.length;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Trash / Recycle Bin ($totalCount)'),
        actions: [
          if (totalCount > 0)
            IconButton(
              tooltip: 'Empty All Trash',
              icon: const Icon(Icons.delete_forever, color: Colors.redAccent),
              onPressed: _emptyAllTrash,
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : totalCount == 0
              ? const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.delete_outline, size: 64, color: Colors.white30),
                      SizedBox(height: 12),
                      Text(
                        'Trash is empty.\nDeleted Alarms, Notes, Accounts, Photos, Audio & Videos appear here for Restore.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white60),
                      ),
                    ],
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
                    if (alarms.isNotEmpty) ...[
                      _sectionHeader('Deleted Alarms (${alarms.length})'),
                      ...alarms.map((a) => Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: const Icon(Icons.alarm_off, color: AppColors.gwenPink),
                              title: Text('${a.formattedTime} — ${a.label}'),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  TextButton(
                                    onPressed: () {
                                      widget.service.restoreAlarm(a.id);
                                      setState(() {});
                                      AppUi.showSnack(context, 'Alarm restored!');
                                    },
                                    child: const Text('Restore'),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.close, color: Colors.redAccent),
                                    onPressed: () async {
                                      await widget.service.permanentDeleteAlarm(a.id);
                                      if (mounted) setState(() {});
                                    },
                                  ),
                                ],
                              ),
                            ),
                          )),
                    ],
                    if (notes.isNotEmpty) ...[
                      _sectionHeader('Deleted Notes (${notes.length})'),
                      ...notes.map((n) => Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: const Icon(Icons.note_alt, color: AppColors.gwenCyan),
                              title: Text(n.text, maxLines: 2, overflow: TextOverflow.ellipsis),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  TextButton(
                                    onPressed: () {
                                      widget.service.restoreNote(n.id);
                                      setState(() {});
                                      AppUi.showSnack(context, 'Note restored!');
                                    },
                                    child: const Text('Restore'),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.close, color: Colors.redAccent),
                                    onPressed: () async {
                                      await widget.service.permanentDeleteNote(n.id);
                                      if (mounted) setState(() {});
                                    },
                                  ),
                                ],
                              ),
                            ),
                          )),
                    ],
                    if (_deletedAccounts.isNotEmpty) ...[
                      _sectionHeader('Deleted Accounts (${_deletedAccounts.length})'),
                      ..._deletedAccounts.asMap().entries.map((e) => Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: const Icon(Icons.key_off, color: Colors.amber),
                              title: Text(e.value['app'] ?? ''),
                              subtitle: Text(e.value['user'] ?? ''),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  TextButton(
                                    onPressed: () => _restoreAccount(e.key),
                                    child: const Text('Restore'),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.close, color: Colors.redAccent),
                                    onPressed: () async {
                                      setState(() => _deletedAccounts.removeAt(e.key));
                                      final prefs = await SharedPreferences.getInstance();
                                      await prefs.setString('accounts_vault_trash_v2',
                                          jsonEncode(_deletedAccounts));
                                    },
                                  ),
                                ],
                              ),
                            ),
                          )),
                    ],
                    if (_deletedMedia.isNotEmpty) ...[
                      _sectionHeader('Deleted Media (${_deletedMedia.length})'),
                      ..._deletedMedia.asMap().entries.map((e) {
                        final m = e.value;
                        final t = m['type'] as String? ?? 'media';
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: Icon(
                              t == 'photo'
                                  ? Icons.image
                                  : t == 'audio'
                                      ? Icons.music_note
                                      : Icons.videocam,
                              color: AppColors.gwenEmerald,
                            ),
                            title: Text(m['name'] as String? ?? m['path'] as String? ?? ''),
                            subtitle: Text(t.toUpperCase(), style: const TextStyle(fontSize: 11)),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TextButton(
                                  onPressed: () => _restoreMedia(e.key),
                                  child: const Text('Restore'),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.close, color: Colors.redAccent),
                                  onPressed: () async {
                                    setState(() => _deletedMedia.removeAt(e.key));
                                    final prefs = await SharedPreferences.getInstance();
                                    await prefs.setString(
                                        'deleted_media_v2', jsonEncode(_deletedMedia));
                                  },
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                  ],
                ),
    );
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 6),
      child: Text(
        title,
        style: const TextStyle(
            fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.gwenCyan),
      ),
    );
  }
}

