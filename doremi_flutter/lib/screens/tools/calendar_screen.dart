import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common_ui.dart';

class GujaratiEnglishCalendarScreen extends StatefulWidget {
  const GujaratiEnglishCalendarScreen({super.key});

  @override
  State<GujaratiEnglishCalendarScreen> createState() =>
      _GujaratiEnglishCalendarScreenState();
}

class _GujaratiEnglishCalendarScreenState
    extends State<GujaratiEnglishCalendarScreen> {
  static const _deviceChannel =
      MethodChannel('com.doremi.doremi_flutter/device');

  DateTime _focusedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selectedDate = DateTime.now();
  List<Map<String, dynamic>> _monthEvents = [];
  bool _hasCalendarPerm = false;
  bool _loadingEvents = false;
  String? _calendarError;

  static const _enMonths = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  static const _guWeekdays = [
    'સોમવાર', 'મંગળવાર', 'બુધવાર', 'ગુરુવાર', 'શુક્રવાર', 'શનિવાર', 'રવિવાર',
  ];

  static const _guMonths = [
    'કારતક', 'માગશર', 'પોષ', 'મહા', 'ફાગણ', 'ચૈત્ર',
    'વૈશાખ', 'જેઠ', 'અષાઢ', 'શ્રાવણ', 'ભાદરવો', 'આસો',
  ];

  static const _tithiNames = [
    'એકમ', 'બીજ', 'ત્રીજ', 'ચોથ', 'પાંચમ',
    'છઠ્ઠ', 'સાતમ', 'આઠમ', 'નોમ', 'દશમ',
    'અગિયારસ', 'બારસ', 'તેરસ', 'ચૌદશ', 'પૂનમ / અમાસ',
  ];

  @override
  void initState() {
    super.initState();
    _loadCalendarEvents();
  }

  Future<void> _loadCalendarEvents({bool promptIfDenied = false}) async {
    setState(() {
      _loadingEvents = true;
      _calendarError = null;
    });
    var status = await Permission.calendarFullAccess.status;
    if (!status.isGranted && promptIfDenied && mounted) {
      if (status.isPermanentlyDenied) {
        final open = await AppUi.confirmDialog(
          context,
          title: 'Calendar Permission Blocked',
          message:
              'Calendar access was permanently denied. Open App Settings -> Permissions -> Calendar -> Allow to sync Google Calendar & Birthdays.',
          confirmText: 'Open Settings',
        );
        if (open) await openAppSettings();
        status = await Permission.calendarFullAccess.status;
      } else {
        final proceed = await AppUi.confirmDialog(
          context,
          title: 'Allow Google Calendar Access?',
          message:
              'RoyalPixel 36 needs Calendar permission to read your synced Google Calendar events and Birthdays.',
          confirmText: 'Continue',
        );
        if (proceed) {
          status = await Permission.calendarFullAccess.request();
        }
      }
    } else if (!status.isGranted && !status.isPermanentlyDenied) {
      status = await Permission.calendarFullAccess.request();
    }

    final granted = status.isGranted;
    List<Map<String, dynamic>> events = [];
    String? err;
    if (granted) {
      try {
        final raw = await _deviceChannel.invokeListMethod<dynamic>(
          'getCalendarEventsForMonth',
          {'year': _focusedMonth.year, 'month': _focusedMonth.month},
        );
        if (raw != null) {
          events =
              raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        }
      } catch (e) {
        err = 'Calendar query error: $e';
      }
    } else if (promptIfDenied) {
      err = 'Calendar permission status: ${status.name}. Please allow access in Settings.';
    }

    if (mounted) {
      setState(() {
        _hasCalendarPerm = granted;
        _monthEvents = events;
        _loadingEvents = false;
        _calendarError = err;
      });
    }
  }

  List<Map<String, dynamic>> _eventsForDate(DateTime day) {
    return _monthEvents.where((e) {
      final begin = DateTime.fromMillisecondsSinceEpoch(
          (e['beginMs'] as num?)?.toInt() ?? 0);
      return DateUtils.isSameDay(begin, day);
    }).toList();
  }

  Map<String, String> _toGujaratiDate(DateTime date) {
    final ref = DateTime.utc(2024, 11, 1);
    final cur = DateTime.utc(date.year, date.month, date.day);
    final diffDays = cur.difference(ref).inDays;
    const synodicMonth = 29.53058867;

    final lunarMonthsFloat = diffDays / synodicMonth;
    final lunarMonthIdx = lunarMonthsFloat.floor();
    final dayInLunarMonth =
        ((diffDays - lunarMonthIdx * synodicMonth).floor()).clamp(0, 29);

    final isSud = dayInLunarMonth < 15;
    final paksha = isSud ? 'સુદ (શુક્લ)' : 'વદ (કૃષ્ણ)';
    final tithiIdx = isSud ? dayInLunarMonth : (dayInLunarMonth - 15);
    final tithiName = tithiIdx == 14
        ? (isSud ? 'પૂનમ' : 'અમાસ')
        : _tithiNames[tithiIdx.clamp(0, 14)];

    final monthIndex = ((lunarMonthIdx % 12) + 12) % 12;
    final samvatYear = 2081 +
        (lunarMonthIdx >= 0
            ? (lunarMonthIdx ~/ 12)
            : ((lunarMonthIdx - 11) ~/ 12));

    return {
      'samvat': 'વિ.સં. $samvatYear',
      'month': _guMonths[monthIndex],
      'paksha': paksha,
      'tithi': tithiName,
      'weekday': _guWeekdays[(date.weekday - 1) % 7],
    };
  }

  String _fmtEventTime(Map<String, dynamic> e) {
    if (e['allDay'] == true) return 'All Day';
    final b = DateTime.fromMillisecondsSinceEpoch((e['beginMs'] as num).toInt());
    return '${b.hour.toString().padLeft(2, '0')}:${b.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final daysInMonth =
        DateUtils.getDaysInMonth(_focusedMonth.year, _focusedMonth.month);
    final firstWeekday =
        DateTime(_focusedMonth.year, _focusedMonth.month, 1).weekday;
    final leadingBlanks = firstWeekday % 7;

    final guInfo = _toGujaratiDate(_selectedDate);
    final selectedEvents = _eventsForDate(_selectedDate);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        title: const Text('Gujarati + Google Calendar'),
        actions: [
          IconButton(
            tooltip: 'Pick Any Date',
            icon: const Icon(Icons.date_range),
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _selectedDate,
                firstDate: DateTime(1950),
                lastDate: DateTime(2100),
              );
              if (picked != null && mounted) {
                final monthChanged = picked.year != _focusedMonth.year ||
                    picked.month != _focusedMonth.month;
                setState(() {
                  _selectedDate = picked;
                  _focusedMonth = DateTime(picked.year, picked.month);
                });
                if (monthChanged) _loadCalendarEvents();
              }
            },
          ),
          IconButton(
            tooltip: 'Sync Google Calendar',
            icon: _loadingEvents
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync),
            onPressed: _loadCalendarEvents,
          ),
          TextButton.icon(
            onPressed: () {
              final now = DateTime.now();
              setState(() {
                _focusedMonth = DateTime(now.year, now.month);
                _selectedDate = now;
              });
              _loadCalendarEvents();
            },
            icon: const Icon(Icons.today, size: 18),
            label: const Text('Today'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          if (_calendarError != null)
            Card(
              color: Colors.redAccent.withValues(alpha: 0.18),
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                leading: const Icon(Icons.error_outline, color: Colors.redAccent),
                title: const Text('Calendar Error',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                subtitle: Text(_calendarError!, style: const TextStyle(fontSize: 12)),
                trailing: TextButton(
                  onPressed: openAppSettings,
                  child: const Text('Settings'),
                ),
              ),
            ),
          if (!_hasCalendarPerm)
            Card(
              color: Colors.amber.withValues(alpha: 0.14),
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                leading: const Icon(Icons.cake_outlined, color: Colors.amber),
                title: const Text('Sync Google Calendar & Birthdays',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                subtitle: const Text(
                    'Grant Calendar permission to show Birthdays & Events',
                    style: TextStyle(fontSize: 11)),
                trailing: FilledButton(
                  onPressed: () => _loadCalendarEvents(promptIfDenied: true),
                  child: const Text('Allow'),
                ),
              ),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: () {
                  setState(() {
                    _focusedMonth =
                        DateTime(_focusedMonth.year, _focusedMonth.month - 1);
                  });
                  _loadCalendarEvents();
                },
              ),
              Text(
                '${_enMonths[_focusedMonth.month - 1]} ${_focusedMonth.year}',
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: () {
                  setState(() {
                    _focusedMonth =
                        DateTime(_focusedMonth.year, _focusedMonth.month + 1);
                  });
                  _loadCalendarEvents();
                },
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Row(
            children: [
              Expanded(child: Center(child: Text('રવિ', style: TextStyle(fontSize: 12, color: Colors.white60)))),
              Expanded(child: Center(child: Text('સોમ', style: TextStyle(fontSize: 12, color: Colors.white60)))),
              Expanded(child: Center(child: Text('મંગળ', style: TextStyle(fontSize: 12, color: Colors.white60)))),
              Expanded(child: Center(child: Text('બુધ', style: TextStyle(fontSize: 12, color: Colors.white60)))),
              Expanded(child: Center(child: Text('ગુરુ', style: TextStyle(fontSize: 12, color: Colors.white60)))),
              Expanded(child: Center(child: Text('શુક્ર', style: TextStyle(fontSize: 12, color: Colors.white60)))),
              Expanded(child: Center(child: Text('શનિ', style: TextStyle(fontSize: 12, color: Colors.white60)))),
            ],
          ),
          const SizedBox(height: 6),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              childAspectRatio: 0.85,
            ),
            itemCount: leadingBlanks + daysInMonth,
            itemBuilder: (context, index) {
              if (index < leadingBlanks) return const SizedBox.shrink();
              final day = index - leadingBlanks + 1;
              final date =
                  DateTime(_focusedMonth.year, _focusedMonth.month, day);
              final gu = _toGujaratiDate(date);
              final dayEvents = _eventsForDate(date);
              final isSelected = DateUtils.isSameDay(date, _selectedDate);
              final isToday = DateUtils.isSameDay(date, DateTime.now());

              return GestureDetector(
                onTap: () => setState(() => _selectedDate = date),
                child: Container(
                  margin: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.gwenPink.withValues(alpha: 0.35)
                        : isToday
                            ? AppColors.gwenCyan.withValues(alpha: 0.2)
                            : AppColors.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: isSelected
                        ? Border.all(color: AppColors.gwenPink)
                        : null,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$day',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      Text(
                        gu['tithi']!.split(' ').first,
                        style: const TextStyle(
                            fontSize: 8, color: Colors.white70),
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (dayEvents.isNotEmpty)
                        Container(
                          margin: const EdgeInsets.only(top: 2),
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: Colors.amber,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_selectedDate.day} ${_enMonths[_selectedDate.month - 1]} ${_selectedDate.year}',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppColors.gwenCyan,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${guInfo['samvat']} • ${guInfo['month']} ${guInfo['paksha']} ${guInfo['tithi']}',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.gwenPink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'વાર: ${guInfo['weekday']}'
                    '${guInfo['tithi'] == 'પૂનમ' ? '  •  🌕 પૂનમ (Poonam)' : guInfo['tithi'] == 'અમાસ' ? '  •  🌑 અમાસ (Amas)' : guInfo['tithi'] == 'અગિયારસ' ? '  •  ✨ એકાદશી (Ekadashi)' : ''}',
                    style: const TextStyle(color: Colors.white70),
                  ),
                  const Divider(height: 22),
                  Text(
                    'Google Calendar & Birthdays (${selectedEvents.length})',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  if (selectedEvents.isEmpty)
                    const Text(
                      'No events or birthdays on this date.',
                      style: TextStyle(color: Colors.white54, fontSize: 13),
                    )
                  else
                    ...selectedEvents.map((ev) {
                      final title = ev['title'] as String? ?? '';
                      final desc = ev['description'] as String? ?? '';
                      final loc = ev['location'] as String? ?? '';
                      final cal = ev['calendar'] as String? ?? '';
                      final isBday = title.toLowerCase().contains('birth') ||
                          title.toLowerCase().contains('bday') ||
                          cal.toLowerCase().contains('birth');
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isBday
                                ? Colors.amber.withValues(alpha: 0.5)
                                : AppColors.gwenCyan.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  isBday ? Icons.cake : Icons.event,
                                  size: 18,
                                  color: isBday ? Colors.amber : AppColors.gwenCyan,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    title,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14),
                                  ),
                                ),
                                Text(
                                  _fmtEventTime(ev),
                                  style: const TextStyle(
                                      fontSize: 11, color: Colors.white60),
                                ),
                              ],
                            ),
                            if (cal.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text('Calendar: $cal',
                                    style: const TextStyle(
                                        fontSize: 11, color: Colors.white60)),
                              ),
                            if (loc.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text('Location: $loc',
                                    style: const TextStyle(
                                        fontSize: 12, color: Colors.white70)),
                              ),
                            if (desc.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(desc,
                                    style: const TextStyle(
                                        fontSize: 12, color: Colors.white70)),
                              ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
