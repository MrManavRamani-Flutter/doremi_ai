part of "../omni_os_shell.dart";

extension _ScheduleTabExt on _OmniOsShellState {
  Widget _buildScheduleTab() {
    final activeAlarms = _service.alarms.where((a) => a.enabled).length;
    final doneNotes = _service.notes.where((n) => n.isDone).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _showAddAlarmDialog,
                icon: const Icon(Icons.add_alarm, size: 18),
                label: const Text('Add Alarm'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: _showAddNoteDialog,
                icon: const Icon(Icons.note_add, size: 18),
                label: const Text('Add Note'),
              ),
            ),
          ],
        ),
        _sectionLabel('ALARMS ($activeAlarms/${_service.alarms.length} ACTIVE)'),
        if (_service.alarms.isEmpty)
          Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: AppColors.gwenCyan.withValues(alpha: 0.14),
                child: const Icon(Icons.alarm_off, color: AppColors.gwenCyan),
              ),
              title: const Text('No alarms set',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: const Text('Tap "Add Alarm" to schedule a wake-up alert.',
                  style: TextStyle(fontSize: 12)),
            ),
          )
        else
          ..._service.alarms.map((a) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(a.formattedTime,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: a.enabled ? Colors.white : Colors.white54,
                      )),
                  subtitle: Text(a.label),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Switch(
                          value: a.enabled,
                          onChanged: (_) => _service.toggleAlarm(a.id)),
                      IconButton(
                        icon: const Icon(Icons.delete_outline,
                            color: Colors.redAccent),
                        onPressed: () async {
                          final ok = await AppUi.confirmDialog(
                            context,
                            title: 'Delete Alarm?',
                            message: 'Delete ${a.formattedTime}?',
                            confirmText: 'Delete',
                            isDestructive: true,
                          );
                          if (!ok || !mounted) return;
                          await _service.deleteAlarm(a.id);
                          if (!mounted) return;
                          AppUi.showSnack(context, 'Alarm deleted',
                              actionLabel: 'Restore',
                              onAction: () => _service.restoreAlarm(a.id));
                        },
                      ),
                    ],
                  ),
                ),
              )),
        _sectionLabel('NOTES & REMINDERS ($doneNotes/${_service.notes.length} DONE)'),
        if (_service.notes.isEmpty)
          Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: AppColors.gwenPink.withValues(alpha: 0.14),
                child: const Icon(Icons.sticky_note_2_outlined,
                    color: AppColors.gwenPink),
              ),
              title: const Text('No notes saved',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: const Text('Tap "Add Note" to jot down quick reminders.',
                  style: TextStyle(fontSize: 12)),
            ),
          )
        else
          ..._service.notes.map((n) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Checkbox(
                    value: n.isDone,
                    onChanged: (_) => _service.toggleNoteDone(n.id),
                  ),
                  title: Text(n.text,
                      style: TextStyle(
                          decoration:
                              n.isDone ? TextDecoration.lineThrough : null,
                          color: n.isDone ? Colors.white54 : Colors.white)),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline,
                        color: Colors.redAccent),
                    onPressed: () async {
                      final ok = await AppUi.confirmDialog(
                        context,
                        title: 'Delete Note?',
                        message: 'Move note to Trash?',
                        confirmText: 'Delete',
                        isDestructive: true,
                      );
                      if (!ok || !mounted) return;
                      await _service.deleteNote(n.id);
                      if (!mounted) return;
                      AppUi.showSnack(context, 'Note deleted',
                          actionLabel: 'Restore',
                          onAction: () => _service.restoreNote(n.id));
                    },
                  ),
                ),
              )),
      ],
    );
  }

  Future<void> _showAddAlarmDialog() async {
    final picked =
        await showTimePicker(context: context, initialTime: TimeOfDay.now());
    if (picked == null || !mounted) return;
    final ctrl = TextEditingController(text: 'Alarm');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Alarm'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(labelText: 'Label'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save')),
        ],
      ),
    );
    if (ok == true) {
      await _service.addAlarm(picked.hour, picked.minute, ctrl.text.trim());
    }
  }

  Future<void> _showAddNoteDialog() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Note'),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: const InputDecoration(hintText: 'Write note...'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save')),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      await _service.addNote(ctrl.text.trim());
    }
  }
}
