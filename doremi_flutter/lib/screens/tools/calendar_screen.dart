import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';

class GujaratiEnglishCalendarScreen extends StatefulWidget {
  const GujaratiEnglishCalendarScreen({super.key});

  @override
  State<GujaratiEnglishCalendarScreen> createState() =>
      _GujaratiEnglishCalendarScreenState();
}

class _GujaratiEnglishCalendarScreenState
    extends State<GujaratiEnglishCalendarScreen> {
  DateTime _focusedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selectedDate = DateTime.now();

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

  /// Computes approximate Gujarati Vikram Samvat date from Gregorian DateTime offline.
  Map<String, String> _toGujaratiDate(DateTime date) {
    // Reference New Moon: 2024-11-01 (Kartak Sud 1, Vikram Samvat 2081)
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
    final samvatYear = 2081 + (lunarMonthIdx >= 0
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

  @override
  Widget build(BuildContext context) {
    final daysInMonth =
        DateUtils.getDaysInMonth(_focusedMonth.year, _focusedMonth.month);
    final firstWeekday =
        DateTime(_focusedMonth.year, _focusedMonth.month, 1).weekday; // 1=Mon
    final leadingBlanks = firstWeekday % 7; // Sunday = 0

    final guInfo = _toGujaratiDate(_selectedDate);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        title: const Text('Gujarati + English Calendar'),
        actions: [
          TextButton.icon(
            onPressed: () {
              final now = DateTime.now();
              setState(() {
                _focusedMonth = DateTime(now.year, now.month);
                _selectedDate = now;
              });
            },
            icon: const Icon(Icons.today, size: 18),
            label: const Text('Today'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: AppColors.surface,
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
                      fontSize: 16,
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
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: () {
                  setState(() {
                    _focusedMonth = DateTime(
                        _focusedMonth.year, _focusedMonth.month - 1);
                  });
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
                    _focusedMonth = DateTime(
                        _focusedMonth.year, _focusedMonth.month + 1);
                  });
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: const ['રવિ', 'સોમ', 'મંગળ', 'બુધ', 'ગુરુ', 'શુક્ર', 'શનિ']
                .map((d) => Expanded(
                      child: Center(
                        child: Text(
                          d,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.white60,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ))
                .toList(),
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              childAspectRatio: 0.9,
            ),
            itemCount: leadingBlanks + daysInMonth,
            itemBuilder: (context, index) {
              if (index < leadingBlanks) return const SizedBox.shrink();
              final day = index - leadingBlanks + 1;
              final date =
                  DateTime(_focusedMonth.year, _focusedMonth.month, day);
              final gu = _toGujaratiDate(date);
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
                            fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      Text(
                        gu['tithi']!.split(' ').first,
                        style: const TextStyle(
                            fontSize: 8, color: Colors.white70),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

