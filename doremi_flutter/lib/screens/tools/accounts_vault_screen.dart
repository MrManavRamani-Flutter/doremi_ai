import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common_ui.dart';

class AccountsVaultScreen extends StatefulWidget {
  const AccountsVaultScreen({super.key});

  @override
  State<AccountsVaultScreen> createState() => _AccountsVaultScreenState();
}

class _AccountsVaultScreenState extends State<AccountsVaultScreen> {
  static const _deviceChannel =
      MethodChannel('com.doremi.doremi_flutter/device');

  // Each item: {'app': ..., 'user': ..., 'pass': ..., 'category': ..., 'source': ...}
  List<Map<String, String>> _entries = [];
  List<Map<String, String>> _deletedEntries = [];
  bool _obscureAll = true;
  bool _scanning = false;
  String _searchQuery = '';
  String _selectedCategory = 'All';

  static const _categories = ['All', 'Social', 'Bank', 'Email', 'Wi-Fi', 'Other'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('accounts_vault_v2') ?? prefs.getString('password_vault');
    final delRaw = prefs.getString('accounts_vault_trash_v2');
    if (mounted) {
      setState(() {
        if (raw != null) {
          _entries = (jsonDecode(raw) as List<dynamic>).map((e) {
            final m = Map<String, String>.from(e as Map);
            return {
              'app': m['app'] ?? m['site'] ?? 'Unknown App',
              'user': m['user'] ?? '',
              'pass': m['pass'] ?? '',
              'category': m['category'] ?? 'Other',
              'source': m['source'] ?? 'Manual Entry',
            };
          }).toList();
        }
        if (delRaw != null) {
          _deletedEntries = (jsonDecode(delRaw) as List<dynamic>)
              .map((e) => Map<String, String>.from(e as Map))
              .toList();
        }
      });
    }
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('accounts_vault_v2', jsonEncode(_entries));
    await prefs.setString('accounts_vault_trash_v2', jsonEncode(_deletedEntries));
  }

  String _guessCategory(String appName) {
    final a = appName.toLowerCase();
    if (a.contains('insta') || a.contains('face') || a.contains('snap') || a.contains('whats') || a.contains('tele')) {
      return 'Social';
    }
    if (a.contains('bank') || a.contains('hdfc') || a.contains('sbi') || a.contains('icici') || a.contains('pay') || a.contains('upi')) {
      return 'Bank';
    }
    if (a.contains('mail') || a.contains('google') || a.contains('apple') || a.contains('github')) {
      return 'Email';
    }
    if (a.contains('wifi') || a.contains('router')) {
      return 'Wi-Fi';
    }
    return 'Other';
  }

  Future<void> _scanPhoneForPasswordFiles() async {
    setState(() => _scanning = true);
    int foundCount = 0;
    try {
      final res = await _deviceChannel.invokeListMethod<dynamic>(
        'scanPhoneFiles',
        {'extensions': ['csv', 'txt', 'json']},
      );
      if (res != null) {
        final existingKeys =
            _entries.map((e) => '${e['app']}|${e['user']}|${e['pass']}').toSet();

        for (final item in res) {
          final m = Map<String, dynamic>.from(item as Map);
          final path = m['path'] as String? ?? '';
          final name = (m['name'] as String? ?? '').toLowerCase();
          final size = (m['size'] as num?)?.toInt() ?? 0;
          if (size <= 0 || size > 512 * 1024) continue; // skip >512KB files

          // Scan files likely containing exported credentials or notes
          if (!name.contains('pass') &&
              !name.contains('account') &&
              !name.contains('login') &&
              !name.contains('cred') &&
              !name.contains('vault') &&
              !name.endsWith('.csv')) {
            continue;
          }

          try {
            final content = await File(path).readAsString();
            final lines = const LineSplitter().convert(content);
            for (final line in lines) {
              final trimmed = line.trim();
              if (trimmed.isEmpty ||
                  trimmed.toLowerCase().startsWith('name,url') ||
                  trimmed.toLowerCase().startsWith('url,username')) {
                continue;
              }
              final parts = trimmed.split(RegExp(r'[,;\t|]'));
              if (parts.length >= 3) {
                final app = parts[0].trim();
                final user = parts[1].trim();
                final pass = parts.last.trim();
                if (app.isEmpty || pass.isEmpty) continue;
                final key = '$app|$user|$pass';
                if (existingKeys.add(key)) {
                  _entries.add({
                    'app': app,
                    'user': user,
                    'pass': pass,
                    'category': _guessCategory(app),
                    'source': path,
                  });
                  foundCount++;
                }
              }
            }
          } catch (_) {}
        }
        await _save();
      }
    } catch (e) {
      if (mounted) AppUi.showSnack(context, 'Scan error: $e', isError: true);
    }
    if (mounted) {
      setState(() => _scanning = false);
      AppUi.showSnack(
        context,
        foundCount > 0
            ? 'Found $foundCount new accounts from phone files!'
            : 'Scan complete. Use Import File for custom files.',
      );
    }
  }

  Future<void> _addOrEdit({int? editIndex}) async {
    final existing = editIndex != null ? _entries[editIndex] : null;
    final appCtrl = TextEditingController(text: existing?['app'] ?? '');
    final userCtrl = TextEditingController(text: existing?['user'] ?? '');
    final passCtrl = TextEditingController(text: existing?['pass'] ?? '');
    final qCtrl = TextEditingController(text: existing?['question'] ?? '');
    final aCtrl = TextEditingController(text: existing?['answer'] ?? '');
    String cat = existing?['category'] ?? 'Other';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: Text(existing == null ? 'Save Account & Security Q&A' : 'Edit Account'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                    controller: appCtrl,
                    decoration: const InputDecoration(
                        labelText: 'App / Website (Where Used)')),
                const SizedBox(height: 8),
                TextField(
                    controller: userCtrl,
                    decoration: const InputDecoration(
                        labelText: 'Username / Email / Phone')),
                const SizedBox(height: 8),
                TextField(
                    controller: passCtrl,
                    decoration: const InputDecoration(labelText: 'Password / PIN')),
                const SizedBox(height: 8),
                TextField(
                    controller: qCtrl,
                    decoration: const InputDecoration(
                        labelText: 'Security Question (Optional)')),
                const SizedBox(height: 8),
                TextField(
                    controller: aCtrl,
                    decoration: const InputDecoration(
                        labelText: 'Security Answer / Recovery Key')),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _categories.contains(cat) ? cat : 'Other',
                  dropdownColor: AppColors.surface,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: _categories
                      .where((c) => c != 'All')
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialog(() => cat = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                if (appCtrl.text.trim().isNotEmpty &&
                    passCtrl.text.trim().isNotEmpty) {
                  final entry = {
                    'app': appCtrl.text.trim(),
                    'user': userCtrl.text.trim(),
                    'pass': passCtrl.text.trim(),
                    'question': qCtrl.text.trim(),
                    'answer': aCtrl.text.trim(),
                    'category': cat,
                    'source': existing?['source'] ?? 'Manual Entry',
                  };
                  setState(() {
                    if (editIndex != null) {
                      _entries[editIndex] = entry;
                    } else {
                      _entries.insert(0, entry);
                    }
                  });
                  await _save();
                  if (mounted) AppUi.showSnack(context, 'Account saved!');
                }
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _importPasswordFile() async {
    final files = await FilePicker.pickFiles(type: FileType.any);
    if (files.isEmpty || files.first.path == null) return;
    final path = files.first.path!;
    final content = await File(path).readAsString();
    final lines = const LineSplitter().convert(content);
    int added = 0;
    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.toLowerCase().startsWith('name,url')) {
        continue;
      }
      final parts = trimmed.split(RegExp(r'[,;\t|]'));
      if (parts.length >= 2) {
        final app = parts[0].trim();
        _entries.add({
          'app': app,
          'user': parts.length >= 3 ? parts[1].trim() : '',
          'pass': parts.last.trim(),
          'category': _guessCategory(app),
          'source': path,
        });
        added++;
      }
    }
    await _save();
    if (!mounted) return;
    setState(() {});
    AppUi.showSnack(context, 'Imported $added accounts!');
  }

  Future<void> _findZipPassword() async {
    final files = await FilePicker.pickFiles(type: FileType.any);
    if (files.isEmpty || files.first.path == null) return;
    final path = files.first.path!;
    if (!path.toLowerCase().endsWith('.zip')) {
      if (mounted) {
        AppUi.showSnack(context, 'Please select a .zip file', isError: true);
      }
      return;
    }

    final bytes = await File(path).readAsBytes();
    final candidates = <String>{
      ..._entries.map((e) => e['pass'] ?? '').where((p) => p.isNotEmpty),
      '1234', '0000', '123456', '12345678', 'password', 'admin', 'doremi',
    };

    String? matched;
    for (final p in candidates) {
      try {
        final arc = ZipDecoder().decodeBytes(bytes, password: p);
        if (arc.files.isNotEmpty) {
          matched = p;
          break;
        }
      } catch (_) {}
    }

    if (!mounted) return;
    if (matched != null) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('ZIP Password Found!'),
          content: SelectableText('Matched password: $matched'),
          actions: [
            FilledButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: matched!));
                Navigator.pop(ctx);
                AppUi.showSnack(context, 'Password copied!');
              },
              child: const Text('Copy & Close'),
            ),
          ],
        ),
      );
    } else {
      AppUi.showSnack(
        context,
        'No saved password matched (${candidates.length} tested).',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _entries.where((item) {
      final matchesCat =
          _selectedCategory == 'All' || item['category'] == _selectedCategory;
      if (!matchesCat) return false;
      if (_searchQuery.isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      return (item['app'] ?? '').toLowerCase().contains(q) ||
          (item['user'] ?? '').toLowerCase().contains(q) ||
          (item['source'] ?? '').toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Accounts & Password Finder'),
        actions: [
          IconButton(
            tooltip: 'Scan Phone Files',
            icon: _scanning
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.radar),
            onPressed: _scanning ? null : _scanPhoneForPasswordFiles,
          ),
          IconButton(
            tooltip: 'Find Locked ZIP Password',
            icon: const Icon(Icons.key),
            onPressed: _findZipPassword,
          ),
          IconButton(
            tooltip: _obscureAll ? 'Show Passwords' : 'Hide Passwords',
            icon: Icon(_obscureAll ? Icons.visibility : Icons.visibility_off),
            onPressed: () => setState(() => _obscureAll = !_obscureAll),
          ),
          IconButton(
            tooltip: 'Import CSV/TXT File',
            icon: const Icon(Icons.file_upload_outlined),
            onPressed: _importPasswordFile,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addOrEdit(),
        icon: const Icon(Icons.add),
        label: const Text('Add Account'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
            child: TextField(
              onChanged: (v) => setState(() => _searchQuery = v),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search by App, Username, or Source File...',
              ),
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: _categories
                  .map(
                    (c) => Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(c),
                        selected: _selectedCategory == c,
                        onSelected: (_) => setState(() => _selectedCategory = c),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          Expanded(
            child: _entries.isEmpty && _deletedEntries.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.manage_accounts_outlined,
                              size: 56, color: AppColors.gwenPink),
                          const SizedBox(height: 12),
                          const Text(
                            'Scan phone files for saved accounts, usernames & passwords, or add them manually by App name.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white70),
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              FilledButton.icon(
                                onPressed: _scanPhoneForPasswordFiles,
                                icon: const Icon(Icons.radar),
                                label: const Text('Scan Phone Files'),
                              ),
                              OutlinedButton.icon(
                                onPressed: _importPasswordFile,
                                icon: const Icon(Icons.folder_open),
                                label: const Text('Import CSV/TXT'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.all(12),
                    children: [
                      ...filtered.map((item) {
                        final realIdx = _entries.indexOf(item);
                        final appName = item['app'] ?? '';
                        final user = item['user'] ?? '';
                        final pass = item['pass'] ?? '';
                        final cat = item['category'] ?? 'Other';
                        final src = item['source'] ?? 'Manual Entry';

                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            onTap: () => _addOrEdit(editIndex: realIdx),
                            leading: CircleAvatar(
                              backgroundColor:
                                  AppColors.gwenPink.withValues(alpha: 0.2),
                              child: Text(
                                appName.isNotEmpty
                                    ? appName[0].toUpperCase()
                                    : '?',
                                style: const TextStyle(
                                    color: AppColors.gwenPink,
                                    fontWeight: FontWeight.bold),
                              ),
                            ),
                            title: Row(
                              children: [
                                Expanded(
                                  child: Text(appName,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold)),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: AppColors.gwenCyan
                                        .withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(cat,
                                      style: const TextStyle(
                                          fontSize: 10,
                                          color: AppColors.gwenCyan)),
                                ),
                              ],
                            ),
                            subtitle: Text(
                              'User: ${user.isEmpty ? "(none)" : user}\n'
                              'Pass: ${_obscureAll ? "••••••••" : pass}'
                              '${(item['question'] ?? '').isNotEmpty ? "\nQ: ${item['question']} → A: ${_obscureAll ? "•••" : (item['answer'] ?? "")}" : ""}'
                              '\nSource: $src',
                              style: const TextStyle(fontSize: 12),
                            ),
                            isThreeLine: true,
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'Copy Password',
                                  icon: const Icon(Icons.copy, size: 20),
                                  onPressed: () {
                                    Clipboard.setData(ClipboardData(text: pass));
                                    AppUi.showSnack(context, 'Password copied!');
                                  },
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline,
                                      color: Colors.redAccent, size: 20),
                                  onPressed: () async {
                                    final ok = await AppUi.confirmDialog(
                                      context,
                                      title: 'Delete Account?',
                                      message: 'Move "$appName" to Trash?',
                                      confirmText: 'Delete',
                                      isDestructive: true,
                                    );
                                    if (!ok || !mounted) return;
                                    setState(() {
                                      final removed = _entries.removeAt(realIdx);
                                      _deletedEntries.insert(0, removed);
                                    });
                                    await _save();
                                    if (!mounted) return;
                                    AppUi.showSnack(
                                      context,
                                      'Account deleted',
                                      actionLabel: 'Restore',
                                      onAction: () async {
                                        if (_deletedEntries.isNotEmpty) {
                                          setState(() {
                                            _entries.insert(
                                                0, _deletedEntries.removeAt(0));
                                          });
                                          await _save();
                                        }
                                      },
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                      if (_deletedEntries.isNotEmpty)
                        ExpansionTile(
                          title: Text(
                            'Recently Deleted (${_deletedEntries.length})',
                            style: const TextStyle(
                                fontSize: 13, color: Colors.white70),
                          ),
                          children: _deletedEntries
                              .asMap()
                              .entries
                              .map(
                                (e) => ListTile(
                                  dense: true,
                                  title: Text(e.value['app'] ?? ''),
                                  subtitle: Text(e.value['user'] ?? ''),
                                  trailing: TextButton(
                                    onPressed: () async {
                                      setState(() {
                                        _entries.insert(
                                            0, _deletedEntries.removeAt(e.key));
                                      });
                                      await _save();
                                      if (mounted) {
                                        AppUi.showSnack(
                                            context, 'Account restored!');
                                      }
                                    },
                                    child: const Text('Restore'),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

