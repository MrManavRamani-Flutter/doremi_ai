part of "contacts_dialer_screen.dart";

extension _ContactsTabsExt on _ContactsDialerScreenState {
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
                                  _refresh(() => _dialNumber += d),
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
                  _refresh(() => _dialNumber =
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

  Widget _buildRecorderBanner() {
    final elapsedSec = _bgRecActive && _bgRecStartMs > 0
        ? ((DateTime.now().millisecondsSinceEpoch - _bgRecStartMs) / 1000)
            .clamp(0, 99999)
            .round()
        : 0;
    final elapsedStr =
        '${(elapsedSec ~/ 60).toString().padLeft(2, '0')}:${(elapsedSec % 60).toString().padLeft(2, '0')}';

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  _bgRecActive ? Icons.fiber_manual_record : Icons.mic_none,
                  color: _bgRecActive ? Colors.redAccent : AppColors.gwenCyan,
                  size: 22,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _bgRecActive
                            ? '${_bgRecPaused ? 'Paused' : 'Background Recording'}: $elapsedStr ($_bgRecTag)'
                            : 'Persistent Background Audio Recorder',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      const Text(
                        'Foreground service stays active even when app closes + auto-imports phone call recordings.',
                        style: TextStyle(fontSize: 11, color: Colors.white60),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                if (!_bgRecActive)
                  Expanded(
                    child: FilledButton.icon(
                      icon: const Icon(Icons.mic, size: 16),
                      label: const Text('Start Background Recording'),
                      onPressed: () => _startBackgroundRecording(),
                    ),
                  )
                else ...[
                  Expanded(
                    child: FilledButton.tonalIcon(
                      icon: Icon(_bgRecPaused ? Icons.play_arrow : Icons.pause,
                          size: 16),
                      label: Text(_bgRecPaused ? 'Resume' : 'Pause'),
                      onPressed: _togglePauseBackgroundRecording,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                          backgroundColor: Colors.redAccent),
                      icon: const Icon(Icons.stop, size: 16),
                      label: const Text('Stop & Save'),
                      onPressed: _stopBackgroundRecording,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCallHistoryTab() {
    final recordedCallsCount = _callLogs.where((c) {
      final name = c['name'] as String? ?? '';
      final number = c['number'] as String? ?? '';
      final dateMs = (c['dateMs'] as num?)?.toInt() ?? 0;
      final dur = (c['durationSec'] as num?)?.toInt() ?? 0;
      return _recordingsForCall(name, number, dateMs, dur).isNotEmpty;
    }).length;

    return Column(
      children: [
        _buildRecorderBanner(),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              ChoiceChip(
                label: Text('All Calls (${_callLogs.length})'),
                selected: _historyFilter == 'all',
                onSelected: (_) => _refresh(() => _historyFilter = 'all'),
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: Text('Recorded Calls ($recordedCallsCount)'),
                selected: _historyFilter == 'recorded',
                onSelected: (_) => _refresh(() => _historyFilter = 'recorded'),
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: Text('All Recordings (${_recordings.length})'),
                selected: _historyFilter == 'files',
                onSelected: (_) => _refresh(() => _historyFilter = 'files'),
              ),
            ],
          ),
        ),
        Expanded(
          child: _historyFilter == 'files'
              ? _loadingRecordings
                  ? const Center(child: CircularProgressIndicator())
                  : _recordings.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'No stored call recordings found yet.',
                                style: TextStyle(color: Colors.white60),
                              ),
                              const SizedBox(height: 8),
                              FilledButton.icon(
                                onPressed: _loadCallRecordings,
                                icon: const Icon(Icons.refresh),
                                label: const Text('Rescan Recordings'),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _loadCallRecordings,
                          child: ListView.builder(
                            itemCount: _recordings.length,
                            itemBuilder: (_, idx) =>
                                _buildRecordingTile(_recordings[idx]),
                          ),
                        )
              : _loadingLogs
                  ? const Center(child: CircularProgressIndicator())
                  : _callLogs.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'No call history found (Grant Phone permission).',
                                style: TextStyle(color: Colors.white60),
                              ),
                              const SizedBox(height: 10),
                              FilledButton(
                                onPressed: _loadCallLogs,
                                child: const Text('Refresh'),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: () async {
                            await _loadCallLogs();
                            await _loadCallRecordings();
                          },
                          child: Builder(
                            builder: (context) {
                              final visibleLogs = _historyFilter == 'recorded'
                                  ? _callLogs.where((c) {
                                      return _recordingsForCall(
                                        c['name'] as String? ?? '',
                                        c['number'] as String? ?? '',
                                        (c['dateMs'] as num?)?.toInt() ?? 0,
                                        (c['durationSec'] as num?)?.toInt() ?? 0,
                                      ).isNotEmpty;
                                    }).toList()
                                  : _callLogs;

                              if (visibleLogs.isEmpty) {
                                return const Center(
                                  child: Text('No matching recorded calls.',
                                      style: TextStyle(color: Colors.white60)),
                                );
                              }

                              return ListView.builder(
                                itemCount: visibleLogs.length,
                                itemBuilder: (context, idx) {
                                  final c = visibleLogs[idx];
                                  final name = (c['name'] as String? ?? '').isNotEmpty
                                      ? c['name'] as String
                                      : (c['number'] as String? ?? 'Unknown');
                                  final number = c['number'] as String? ?? '';
                                  final type = c['type'] as String? ?? 'Other';
                                  final durSec =
                                      (c['durationSec'] as num?)?.toInt() ?? 0;
                                  final dateMs =
                                      (c['dateMs'] as num?)?.toInt() ?? 0;
                                  final dt =
                                      DateTime.fromMillisecondsSinceEpoch(dateMs);
                                  final timeStr =
                                      '${dt.day}/${dt.month} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

                                  final icon = type == 'Incoming'
                                      ? Icons.call_received
                                      : type == 'Outgoing'
                                          ? Icons.call_made
                                          : Icons.call_missed;
                                  final color =
                                      type == 'Missed' || type == 'Rejected'
                                          ? Colors.redAccent
                                          : type == 'Incoming'
                                              ? AppColors.gwenEmerald
                                              : AppColors.gwenCyan;

                                  final isArchived = c['archived'] == true;
                                  final linked = _recordingsForCall(
                                      name, number, dateMs, durSec);

                                  return Card(
                                    margin: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 3),
                                    child: Column(
                                      children: [
                                        ListTile(
                                          leading: Icon(icon, color: color),
                                          title: Row(
                                            children: [
                                              Expanded(
                                                child: Text(name,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis),
                                              ),
                                              if (linked.isNotEmpty)
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 6,
                                                      vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: AppColors.gwenPink
                                                        .withValues(alpha: 0.2),
                                                    borderRadius:
                                                        BorderRadius.circular(6),
                                                  ),
                                                  child: Text(
                                                    'Rec (${linked.length})',
                                                    style: const TextStyle(
                                                        fontSize: 10,
                                                        color:
                                                            AppColors.gwenPink,
                                                        fontWeight:
                                                            FontWeight.bold),
                                                  ),
                                                ),
                                            ],
                                          ),
                                          subtitle: Text(
                                            '$type • $timeStr • ${durSec}s${isArchived ? " (Archived)" : ""}',
                                          ),
                                          onTap: () =>
                                              _openContactTimeline(name, number),
                                          trailing: IconButton(
                                            icon: const Icon(Icons.call,
                                                color: AppColors.gwenEmerald),
                                            onPressed: () => _callNumber(number),
                                          ),
                                        ),
                                        if (linked.isNotEmpty)
                                          ...linked
                                              .take(2)
                                              .map((r) => _buildRecordingTile(r)),
                                      ],
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                        ),
        ),
      ],
    );
  }
}
