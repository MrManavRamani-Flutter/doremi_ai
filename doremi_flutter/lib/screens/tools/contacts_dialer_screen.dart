import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../theme/app_colors.dart';

class ContactsDialerScreen extends StatefulWidget {
  const ContactsDialerScreen({super.key});

  @override
  State<ContactsDialerScreen> createState() => _ContactsDialerScreenState();
}

class _ContactsDialerScreenState extends State<ContactsDialerScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  List<Contact> _contacts = [];
  List<Contact> _filtered = [];
  bool _loading = false;
  String? _error;
  String _dialNumber = '';
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadContacts();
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
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildDialerTab(),
          _buildContactsTab(),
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
}

