import 'dart:convert';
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
  // Each entry: {'app': ..., 'user': ..., 'pass': ..., 'phone': ..., 'email': ..., 'question': ..., 'answer': ..., 'category': ...}
  List<Map<String, String>> _entries = [];
  List<Map<String, String>> _deletedEntries = [];

  // User's pre-defined Phone Numbers & Emails for 1-tap quick filling
  List<String> _savedPhones = [];
  List<String> _savedEmails = [];

  bool _obscureAll = true;
  String _searchQuery = '';
  String _selectedCategory = 'All';

  static const _categories = ['All', 'Social', 'Bank', 'Email', 'Work', 'Other'];
  static const _quickApps = [
    'Gmail', 'WhatsApp', 'Instagram', 'HDFC Bank', 'SBI', 'Amazon', 'GitHub', 'OPPO ID',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('accounts_vault_v2');
    final delRaw = prefs.getString('accounts_vault_trash_v2');
    final phones = prefs.getStringList('vault_quick_phones') ?? [];
    final emails = prefs.getStringList('vault_quick_emails') ?? [];

    if (mounted) {
      setState(() {
        _savedPhones = phones;
        _savedEmails = emails;
        if (raw != null) {
          _entries = (jsonDecode(raw) as List<dynamic>)
              .map((e) => Map<String, String>.from(e as Map))
              .toList();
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
    await prefs.setStringList('vault_quick_phones', _savedPhones);
    await prefs.setStringList('vault_quick_emails', _savedEmails);
  }

  Future<void> _manageProfilesDialog() async {
    final phoneCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('My Phones & Emails (Quick-Fill)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Phone Numbers',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(hintText: '+91 98...'),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add_circle, color: AppColors.gwenEmerald),
                      onPressed: () async {
                        final p = phoneCtrl.text.trim();
                        if (p.isNotEmpty && !_savedPhones.contains(p)) {
                          _savedPhones.add(p);
                          phoneCtrl.clear();
                          await _save();
                          setDlg(() {});
                          if (mounted) setState(() {});
                        }
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: _savedPhones
                      .map((p) => Chip(
                            label: Text(p, style: const TextStyle(fontSize: 12)),
                            onDeleted: () async {
                              _savedPhones.remove(p);
                              await _save();
                              setDlg(() {});
                              if (mounted) setState(() {});
                            },
                          ))
                      .toList(),
                ),
                const Divider(height: 20),
                const Text('Email Addresses',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(hintText: 'name@gmail.com'),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add_circle, color: AppColors.gwenCyan),
                      onPressed: () async {
                        final em = emailCtrl.text.trim();
                        if (em.isNotEmpty && !_savedEmails.contains(em)) {
                          _savedEmails.add(em);
                          emailCtrl.clear();
                          await _save();
                          setDlg(() {});
                          if (mounted) setState(() {});
                        }
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: _savedEmails
                      .map((em) => Chip(
                            label: Text(em, style: const TextStyle(fontSize: 12)),
                            onDeleted: () async {
                              _savedEmails.remove(em);
                              await _save();
                              setDlg(() {});
                              if (mounted) setState(() {});
                            },
                          ))
                      .toList(),
                ),
              ],
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addOrEdit({int? editIndex}) async {
    final existing = editIndex != null ? _entries[editIndex] : null;
    final appCtrl = TextEditingController(text: existing?['app'] ?? '');
    final userCtrl = TextEditingController(text: existing?['user'] ?? '');
    final passCtrl = TextEditingController(text: existing?['pass'] ?? '');
    final phoneCtrl = TextEditingController(text: existing?['phone'] ?? '');
    final emailCtrl = TextEditingController(text: existing?['email'] ?? '');
    final qCtrl = TextEditingController(text: existing?['question'] ?? '');
    final aCtrl = TextEditingController(text: existing?['answer'] ?? '');
    String cat = existing?['category'] ?? 'Other';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(existing == null ? 'Quick Add Account' : 'Edit Account'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (existing == null) ...[
                  const Text('1-Tap App Select:',
                      style: TextStyle(fontSize: 11, color: Colors.white60)),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: _quickApps
                        .map((a) => ActionChip(
                              label: Text(a, style: const TextStyle(fontSize: 11)),
                              onPressed: () => appCtrl.text = a,
                            ))
                        .toList(),
                  ),
                  const SizedBox(height: 8),
                ],
                TextField(
                    controller: appCtrl,
                    decoration: const InputDecoration(labelText: 'App / Website')),
                const SizedBox(height: 8),
                TextField(
                    controller: userCtrl,
                    decoration: const InputDecoration(labelText: 'Username')),
                const SizedBox(height: 8),
                TextField(
                    controller: passCtrl,
                    decoration: const InputDecoration(labelText: 'Password / PIN')),
                const SizedBox(height: 8),
                if (_savedPhones.isNotEmpty) ...[
                  const Text('Tap Linked Phone:',
                      style: TextStyle(fontSize: 11, color: Colors.white60)),
                  Wrap(
                    spacing: 6,
                    children: _savedPhones
                        .map((p) => ActionChip(
                              label: Text(p, style: const TextStyle(fontSize: 11)),
                              onPressed: () => phoneCtrl.text = p,
                            ))
                        .toList(),
                  ),
                ],
                TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Linked Phone Number')),
                const SizedBox(height: 8),
                if (_savedEmails.isNotEmpty) ...[
                  const Text('Tap Linked Email:',
                      style: TextStyle(fontSize: 11, color: Colors.white60)),
                  Wrap(
                    spacing: 6,
                    children: _savedEmails
                        .map((em) => ActionChip(
                              label: Text(em, style: const TextStyle(fontSize: 11)),
                              onPressed: () => emailCtrl.text = em,
                            ))
                        .toList(),
                  ),
                ],
                TextField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Linked Email')),
                const SizedBox(height: 8),
                TextField(
                    controller: qCtrl,
                    decoration: const InputDecoration(labelText: 'Security Question (Optional)')),
                const SizedBox(height: 8),
                TextField(
                    controller: aCtrl,
                    decoration: const InputDecoration(labelText: 'Security Answer (Optional)')),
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
                    if (v != null) setDlg(() => cat = v);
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
                    'phone': phoneCtrl.text.trim(),
                    'email': emailCtrl.text.trim(),
                    'question': qCtrl.text.trim(),
                    'answer': aCtrl.text.trim(),
                    'category': cat,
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
          (item['phone'] ?? '').toLowerCase().contains(q) ||
          (item['email'] ?? '').toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Accounts & Linked Info'),
        actions: [
          IconButton(
            tooltip: 'My Saved Phones & Emails',
            icon: const Icon(Icons.contact_mail_outlined, color: AppColors.gwenCyan),
            onPressed: _manageProfilesDialog,
          ),
          IconButton(
            tooltip: _obscureAll ? 'Show Passwords' : 'Hide Passwords',
            icon: Icon(_obscureAll ? Icons.visibility : Icons.visibility_off),
            onPressed: () => setState(() => _obscureAll = !_obscureAll),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addOrEdit(),
        icon: const Icon(Icons.add),
        label: const Text('Quick Add'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: Card(
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.flash_on, color: Colors.amber),
                title: Text(
                  'Quick-Fill Profiles: ${_savedPhones.length} Phones • ${_savedEmails.length} Emails',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text('Tap Setup to pre-save your phones & emails',
                    style: TextStyle(fontSize: 11)),
                trailing: TextButton(
                  onPressed: _manageProfilesDialog,
                  child: const Text('Setup'),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
            child: TextField(
              onChanged: (v) => setState(() => _searchQuery = v),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search by App, Username, Phone, or Email...',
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
            child: _entries.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Tap "Setup" above to pre-save your Phone Numbers & Emails, then tap "Quick Add" to save any app login with 1 tap!',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white70),
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: filtered.length,
                    itemBuilder: (context, idx) {
                      final item = filtered[idx];
                      final realIdx = _entries.indexOf(item);
                      final appName = item['app'] ?? '';
                      final user = item['user'] ?? '';
                      final pass = item['pass'] ?? '';
                      final phone = item['phone'] ?? '';
                      final email = item['email'] ?? '';

                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          onTap: () => _addOrEdit(editIndex: realIdx),
                          leading: CircleAvatar(
                            child: Text(appName.isNotEmpty ? appName[0].toUpperCase() : '?'),
                          ),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(appName,
                                    style: const TextStyle(fontWeight: FontWeight.bold)),
                              ),
                              Text(item['category'] ?? 'Other',
                                  style: const TextStyle(
                                      fontSize: 11, color: AppColors.gwenCyan)),
                            ],
                          ),
                          subtitle: Text(
                            '${user.isNotEmpty ? "User: $user\n" : ""}'
                            'Pass: ${_obscureAll ? "••••••••" : pass}'
                            '${phone.isNotEmpty ? "\nPhone: $phone" : ""}'
                            '${email.isNotEmpty ? "\nEmail: $email" : ""}'
                            '${(item['question'] ?? '').isNotEmpty ? "\nQ: ${item['question']} → ${_obscureAll ? "•••" : (item['answer'] ?? "")}" : ""}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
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
                                    _deletedEntries.insert(0, _entries.removeAt(realIdx));
                                  });
                                  await _save();
                                  if (context.mounted) {
                                    AppUi.showSnack(context, 'Moved to Trash');
                                  }
                                },
                              ),
                            ],
                          ),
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
