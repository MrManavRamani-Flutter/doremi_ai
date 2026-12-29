part of "../omni_os_shell.dart";

extension _SettingsTabExt on _OmniOsShellState {
  Widget _buildSystemTab() {
    final activePreset = _themeMgr.current;
    final viewMode = MediaViewMode.values[_themeMgr.mediaViewIndex.clamp(0, 6)];
    final showAll = _settingsCat == 'All';
    final showVaults = showAll || _settingsCat == 'Vaults';
    final showUi = showAll || _settingsCat == 'UI';
    final showRec = showAll || _settingsCat == 'Recorder';
    final showPerms = showAll || _settingsCat == 'Perms';
    final showSys = showAll || _settingsCat == 'System';

    final settingsCats = [
      ('All', Icons.dashboard_customize),
      ('Vaults', Icons.shield_outlined),
      ('UI', Icons.palette_outlined),
      ('Recorder', Icons.mic),
      ('Perms', Icons.verified_user_outlined),
      ('System', Icons.tune),
    ];

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        // 1. Flagship Settings Header Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius:
                BorderRadius.circular((_themeMgr.cardRadius + 4).clamp(6.0, 28.0)),
            gradient: LinearGradient(
              colors: [
                activePreset.surface,
                activePreset.primary.withValues(alpha: 0.16),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(
              color: activePreset.primary.withValues(alpha: 0.35),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: activePreset.primary.withValues(alpha: 0.2),
                    child: Icon(Icons.settings_suggest,
                        color: activePreset.primary, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${_themeMgr.appName} Control Center',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 16)),
                        Text(
                          '${activePreset.name} • ${viewMode.label} • ${(_themeMgr.fontScale * 100).round()}% Font',
                          style: const TextStyle(
                              fontSize: 11.5, color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: activePreset.accent.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text('v2.6.0',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: activePreset.accent)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: settingsCats.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (_, idx) {
                    final (label, icon) = settingsCats[idx];
                    final selected = _settingsCat == label;
                    return ChoiceChip(
                      avatar: Icon(icon, size: 14),
                      label: Text(label, style: const TextStyle(fontSize: 11.5)),
                      selected: selected,
                      onSelected: (_) => _refresh(() => _settingsCat = label),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 1b. Vaults & Auto-Backup Control Card
        if (showVaults) ...[
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 6),
            child: Text('VAULTS & AUTO-BACKUP',
                style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.bold,
                    color: activePreset.secondary)),
          ),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const WhatsAppIcon(size: 28),
                  title: const Text('WhatsApp Auto-Sync',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                  subtitle: Text(
                    '${_waVault.items.length} saved • ${WhatsAppVaultService.formatBytes(_waVault.totalBytes)}',
                    style: const TextStyle(fontSize: 11),
                  ),
                  value: _waVault.autoSyncEnabled,
                  onChanged: _waVault.setAutoSyncEnabled,
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const TelegramIcon(size: 26),
                  title: const Text('Telegram Auto-Sync',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                  subtitle: Text(
                    '${_socialVault.items.where((i) => i.isTelegram).length} saved • ${SocialVaultService.formatBytes(_socialVault.items.where((i) => i.isTelegram).fold<int>(0, (s, e) => s + e.size))}',
                    style: const TextStyle(fontSize: 11),
                  ),
                  value: _socialVault.tgAutoSyncEnabled,
                  onChanged: (v) => _socialVault.setAutoSyncFor('telegram', v),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const SnapchatIcon(size: 26),
                  title: const Text('Snapchat Auto-Sync',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                  subtitle: Text(
                    '${_socialVault.items.where((i) => i.isSnapchat).length} saved • ${SocialVaultService.formatBytes(_socialVault.items.where((i) => i.isSnapchat).fold<int>(0, (s, e) => s + e.size))}',
                    style: const TextStyle(fontSize: 11),
                  ),
                  value: _socialVault.snapAutoSyncEnabled,
                  onChanged: (v) => _socialVault.setAutoSyncFor('snapchat', v),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      icon: (_waVault.isSyncing || _socialVault.isSyncing)
                          ? const SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.sync, size: 17),
                      label: Text((_waVault.isSyncing || _socialVault.isSyncing)
                          ? 'Syncing Vaults...'
                          : 'Sync All Vaults Now'),
                      onPressed: (_waVault.isSyncing || _socialVault.isSyncing)
                          ? null
                          : () {
                              _waVault.startSync();
                              _socialVault.startSync();
                              AppUi.showSnack(context,
                                  'Syncing WhatsApp, Telegram & Snapchat...');
                            },
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // 2. UI Mode, Quick Themes & Default 7-Format View Mode
        if (showUi) ...[
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 6),
            child: Text('APPEARANCE & 7-MODE UI STYLE',
                style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.bold,
                    color: activePreset.secondary)),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Quick Theme Palette (20 Presets)',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 13.5)),
                      ),
                      TextButton.icon(
                        icon: const Icon(Icons.open_in_new, size: 15),
                        label: const Text('Full Studio'),
                        onPressed: () => _push(const ThemeStudioScreen()),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 38,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: ThemeManager.presets.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, idx) {
                        final p = ThemeManager.presets[idx];
                        final sel = _themeMgr.themeIndex == idx;
                        return InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () => _themeMgr.setThemeIndex(idx),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: p.surface,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: sel ? p.primary : Colors.white24,
                                width: sel ? 2 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                    radius: 7, backgroundColor: p.primary),
                                const SizedBox(width: 6),
                                Text(p.name,
                                    style: const TextStyle(fontSize: 11.5)),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text('UI Card Style & Dashboard Mode',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ChoiceChip(
                        label: const Text('Sharp (6px)',
                            style: TextStyle(fontSize: 11)),
                        selected: _themeMgr.cardRadius <= 8,
                        onSelected: (_) => _themeMgr.setCardRadius(6.0),
                      ),
                      ChoiceChip(
                        label: const Text('Rounded (14px)',
                            style: TextStyle(fontSize: 11)),
                        selected: _themeMgr.cardRadius > 8 &&
                            _themeMgr.cardRadius < 20,
                        onSelected: (_) => _themeMgr.setCardRadius(14.0),
                      ),
                      ChoiceChip(
                        label: const Text('Pill (24px)',
                            style: TextStyle(fontSize: 11)),
                        selected: _themeMgr.cardRadius >= 20,
                        onSelected: (_) => _themeMgr.setCardRadius(24.0),
                      ),
                      ChoiceChip(
                        avatar: const Icon(Icons.grid_view, size: 14),
                        label: const Text('Grid Home',
                            style: TextStyle(fontSize: 11)),
                        selected: !_themeMgr.useListLayout,
                        onSelected: (_) => _themeMgr.setUseListLayout(false),
                      ),
                      ChoiceChip(
                        avatar: const Icon(Icons.view_list, size: 14),
                        label: const Text('List Home',
                            style: TextStyle(fontSize: 11)),
                        selected: _themeMgr.useListLayout,
                        onSelected: (_) => _themeMgr.setUseListLayout(true),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text('Default Media & File View Style (7 Modes)',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: MediaViewMode.values
                        .map(
                          (m) => ChoiceChip(
                            avatar: Icon(m.icon, size: 14),
                            label: Text(m.label,
                                style: const TextStyle(fontSize: 11)),
                            selected: _themeMgr.mediaViewIndex == m.index,
                            onSelected: (_) =>
                                _themeMgr.setMediaViewIndex(m.index),
                          ),
                        )
                        .toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],

        // 3. Background Audio / Call Recording & Widget Control
        if (showRec) ...[
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 6),
            child: Text('BACKGROUND RECORDER & CALL HISTORY',
                style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.bold,
                    color: activePreset.secondary)),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        _bgRecActive
                            ? Icons.fiber_manual_record
                            : Icons.mic_none,
                        color:
                            _bgRecActive ? Colors.redAccent : AppColors.gwenCyan,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _bgRecActive
                                  ? 'Background Recording Active'
                                  : 'Persistent Audio Recorder (Foreground Service)',
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 13.5),
                            ),
                            const Text(
                              'Runs with notification even after closing the app; auto-links recordings in Call History.',
                              style:
                                  TextStyle(fontSize: 11, color: Colors.white60),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          style: _bgRecActive
                              ? FilledButton.styleFrom(
                                  backgroundColor: Colors.redAccent)
                              : null,
                          icon: Icon(_bgRecActive ? Icons.stop : Icons.mic,
                              size: 16),
                          label: Text(_bgRecActive
                              ? 'Stop & Save'
                              : 'Start Bg Rec'),
                          onPressed: () async {
                            if (_bgRecActive) {
                              await _OmniOsShellState._deviceChannel
                                  .invokeMethod('stopBackgroundRecording');
                            } else {
                              await [
                                Permission.microphone,
                                Permission.notification
                              ].request();
                              await _OmniOsShellState._deviceChannel.invokeMethod(
                                  'startBackgroundRecording',
                                  {'tag': 'BgAudio'});
                            }
                            await _syncBgRecorderState();
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.history, size: 16),
                          label: const Text('Call History'),
                          onPressed: () =>
                              _push(const ContactsDialerScreen()),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],

        if (showPerms) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Permissions Audit',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 15)),
                      ),
                      FilledButton(
                        onPressed: _grantAllPermissions,
                        child: const Text('Grant All'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ..._permStatus.entries.map((e) => Chip(
                            avatar: Icon(
                              e.value ? Icons.check_circle : Icons.cancel,
                              size: 16,
                              color: e.value
                                  ? AppColors.gwenEmerald
                                  : Colors.redAccent,
                            ),
                            label: Text(e.key,
                                style: const TextStyle(fontSize: 12)),
                          )),
                      Chip(
                        avatar: Icon(
                          _hasAllFiles ? Icons.check_circle : Icons.cancel,
                          size: 16,
                          color: _hasAllFiles
                              ? AppColors.gwenEmerald
                              : Colors.redAccent,
                        ),
                        label: const Text('All Files',
                            style: TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],

        if (showSys) ...[
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 6),
            child: Text('WIDGET & QUICK ACCESS',
                style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.bold,
                    color: activePreset.secondary)),
          ),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.widgets_outlined, color: AppColors.gwenPink),
                title: const Text('Pin OmniOS Home Widget'),
                subtitle: const Text('Battery, Check, Stop & Voice on desktop'),
                trailing: FilledButton(
                  onPressed: () async {
                    final ok =
                        await _OmniOsShellState._widgetChannel.invokeMethod<bool>('pinWidget') ??
                            false;
                    if (mounted) {
                      AppUi.showSnack(
                          context,
                          ok
                              ? 'Confirm widget on Home Screen!'
                              : 'Long press Home Screen -> Widgets -> OmniOS.');
                    }
                  },
                  child: const Text('Pin'),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.refresh, color: AppColors.gwenCyan),
                title: const Text('Refresh Live Widget Now'),
                trailing: TextButton(
                  onPressed: () async {
                    await _service.refreshHomeWidget();
                    if (mounted) AppUi.showSnack(context, 'Widget refreshed!');
                  },
                  child: const Text('Refresh'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 6),
          child: Text('VOICE & COMMAND ENGINE',
              style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.bold,
                  color: activePreset.secondary)),
        ),
        Card(
          child: Column(
            children: [
              SwitchListTile(
                title: const Text('Require Command Confirmation'),
                subtitle: const Text('Ask Confirm / Reject before executing'),
                value: _service.requireCommandConfirmation,
                onChanged: _service.setRequireConfirmation,
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: const Text('Mute All Voices'),
                subtitle: const Text('Silence alarms, reminders & alerts'),
                value: _service.isMuted,
                onChanged: (_) => _service.toggleMute(),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.record_voice_over, color: AppColors.gwenPink),
                title: const Text('Test Neural Female Voice'),
                trailing: TextButton(
                  onPressed: () =>
                      _service.playVoiceClip('voices/doremi_check_done.mp3'),
                  child: const Text('Play'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 6),
          child: Text('BATTERY & CHARGING ALERTS',
              style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.bold,
                  color: activePreset.secondary)),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.battery_charging_full,
                      color: AppColors.gwenEmerald),
                  title: Text(
                      'Battery: ${_service.batteryLevel}% (${_service.batteryState.name})'),
                  trailing: TextButton(
                    onPressed: _service.announceBatteryNow,
                    child: const Text('Announce'),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Low Battery Voice Alert'),
                  value: _service.lowBatteryAlertEnabled,
                  onChanged: (v) =>
                      _service.updateBatterySettings(lowAlert: v),
                ),
                Text(
                  'Low Battery Threshold: ${_service.lowBatteryThreshold}%',
                  style: const TextStyle(fontSize: 13),
                ),
                Slider(
                  value: _service.lowBatteryThreshold.toDouble(),
                  min: 10,
                  max: 40,
                  divisions: 6,
                  label: '${_service.lowBatteryThreshold}%',
                  onChanged: (v) =>
                      _service.updateBatterySettings(threshold: v.round()),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Periodic Battery Update'),
                  value: _service.periodicBatteryEnabled,
                  onChanged: (v) =>
                      _service.updateBatterySettings(periodicAlert: v),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [15, 30, 60]
                      .map((mins) => ChoiceChip(
                            label: Text('$mins min'),
                            selected: _service.periodicBatteryMinutes == mins,
                            onSelected: (_) => _service.updateBatterySettings(
                                intervalMinutes: mins),
                          ))
                      .toList(),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 6),
          child: Text('RECOVERY & LOGS',
              style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.bold,
                  color: activePreset.secondary)),
        ),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.delete_sweep_outlined, color: Colors.amber),
                title: const Text('Trash / Recycle Bin'),
                subtitle: const Text('Restore deleted Alarms, Notes, Accounts & Media'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _push(TrashBinScreen(service: _service)),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.history_toggle_off, color: AppColors.gwenCyan),
                title: const Text('App & Background Activity Logs'),
                subtitle: const Text('View which app opened & when'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _push(const AppActivityLogScreen()),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.bug_report_outlined, color: AppColors.gwenPink),
                title: const Text('Auto Issue Queue & Crash Logs'),
                subtitle: const Text('Runtime errors auto-queued for next update'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _push(const IssueQueueScreen()),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        ],
        Center(
          child: Text('${_themeMgr.appName} v2.6.0 (Build 34)',
              style: const TextStyle(color: Colors.white54, fontSize: 12)),
        ),
      ],
    );
  }

}
