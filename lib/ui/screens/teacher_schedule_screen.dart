import 'package:flutter/material.dart';

import '../../app.dart';
import '../../services/college_api.dart';
import '../../theme/app_theme.dart';
import '../../utils/date_ru.dart';
import '../widgets/chrome.dart';
import '../widgets/glass_card.dart';

/// Расписание преподавателя на день: кабинет, группа и предмет для 1–8 пары.
class TeacherScheduleScreen extends StatefulWidget {
  const TeacherScheduleScreen({super.key, required this.teacher});

  final CollegeTeacher teacher;

  @override
  State<TeacherScheduleScreen> createState() => _TeacherScheduleScreenState();
}

class _TeacherScheduleScreenState extends State<TeacherScheduleScreen> {
  late DateTime _date;
  Future<TeacherDay>? _future;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final weekday = now.weekday;
    final offset = weekday > 6 ? 0 : weekday - 1;
    _date = now.subtract(Duration(days: offset));
    _load();
  }

  void _load() {
    final id = widget.teacher.id;
    if (id == null) return;
    setState(() {
      _future = CollegeApi.fetchTeacherDay(id, _date);
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(_date.year, 9, 1),
      lastDate: DateTime(_date.year + 1, 7, 31),
      locale: const Locale('ru', 'RU'),
    );
    if (picked == null) return;
    setState(() {
      _date = picked;
      _load();
    });
  }

  List<DateTime> get _week {
    final offset = _date.weekday - 1;
    final weekMonday = DateTime(
      _date.year,
      _date.month,
      _date.day,
    ).subtract(Duration(days: offset));
    return List.generate(
      6,
      (index) => weekMonday.add(Duration(days: index)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final state = AppScope.of(context);
    final bells = state.schedule.bells;

    return SubPage(
      title: widget.teacher.name,
      subtitle: [
        if (widget.teacher.shortNameText.isNotEmpty)
          widget.teacher.shortNameText,
        'кабинеты и пары по дням',
      ].join(' · '),
      trailing: HeaderButton(
        icon: Icons.calendar_month_rounded,
        tooltip: 'Выбрать дату',
        onTap: _pickDate,
      ),
      child: RefreshIndicator(
        color: accent,
        backgroundColor: const Color(0xFF12202B),
        onRefresh: () async => _load(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 30),
          children: [
            SizedBox(
              height: 64,
              child: Row(
                children: [
                  for (final day in _week)
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: day == _week.last ? 0 : 5,
                        ),
                        child: _DayButton(
                          date: day,
                          selected: day == _date,
                          accent: accent,
                          onTap: () => setState(() {
                            _date = day;
                            _load();
                          }),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            FutureBuilder<TeacherDay>(
              future: _future,
              builder: (context, snapshot) {
                if (widget.teacher.id == null) {
                  return const _Hint(
                    text: 'У этого преподавателя нет страницы на сайте.',
                  );
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.only(top: 40),
                    child: Center(
                      child: SizedBox(
                        width: 26,
                        height: 26,
                        child: CircularProgressIndicator(strokeWidth: 2.4),
                      ),
                    ),
                  );
                }
                if (snapshot.hasError) {
                  return _Hint(
                    text: 'Не удалось загрузить: ${snapshot.error}',
                  );
                }
                final day = snapshot.data;
                if (day == null) return const SizedBox.shrink();
                final weekday = _date.weekday;
                final rowLessons = [
                  for (var slot = 1; slot <= 8; slot++)
                    (
                      slot,
                      day.slots.where((item) => item.slot == slot).toList(),
                    ),
                ];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionLabel(
                      '${kWeekdaysFull[weekday - 1]} · ${_shortDate(_date)}'
                          .toUpperCase(),
                    ),
                    if (day.slots.isEmpty)
                      const _Hint(
                        text: 'В этот день пар нет или расписание закрыто.',
                      )
                    else
                      for (final row in rowLessons)
                        if (row.$2.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: GlassCard(
                              radius: 18,
                              padding: const EdgeInsets.fromLTRB(
                                14,
                                11,
                                14,
                                11,
                              ),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 52,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${row.$1} пара',
                                          style: inter(
                                            size: 10,
                                            weight: FontWeight.w600,
                                            color: kTextMuted,
                                          ),
                                        ),
                                        if (row.$1 <= bells.length) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            '${bells[row.$1 - 1].startLabel}'
                                            '\n${bells[row.$1 - 1].endLabel}',
                                            style: inter(
                                              size: 10.5,
                                              height: 1.25,
                                              color: kTextSecondary,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  Container(
                                    width: 2.5,
                                    height: 38,
                                    margin: const EdgeInsets.only(right: 10),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(3),
                                      color: accent.withValues(alpha: 0.7),
                                    ),
                                  ),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        for (final item in row.$2)
                                          Row(
                                            children: [
                                              Container(
                                                width: 44,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      vertical: 3,
                                                    ),
                                                alignment:
                                                    Alignment.center,
                                                decoration: BoxDecoration(
                                                  borderRadius:
                                                      BorderRadius.circular(7),
                                                  color: accent.withValues(
                                                    alpha: 0.14,
                                                  ),
                                                  border: Border.all(
                                                    color: accent.withValues(
                                                      alpha: 0.28,
                                                    ),
                                                  ),
                                                ),
                                                child: Text(
                                                  item.room.isEmpty
                                                      ? '—'
                                                      : item.room,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: inter(
                                                    size: 10,
                                                    weight: FontWeight.w600,
                                                    color: accent,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      item.subject,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: inter(
                                                        size: 13,
                                                        weight:
                                                            FontWeight.w500,
                                                      ),
                                                    ),
                                                    if (item.group.isNotEmpty)
                                                      Text(
                                                        'гр. ${item.group}',
                                                        style: inter(
                                                          size: 10,
                                                          color: kTextMuted,
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  static String _shortDate(DateTime date) {
    const months = [
      'января',
      'февраля',
      'марта',
      'апреля',
      'мая',
      'июня',
      'июля',
      'августа',
      'сентября',
      'октября',
      'ноября',
      'декабря',
    ];
    return '${date.day} ${months[date.month - 1]}';
  }
}

class _DayButton extends StatelessWidget {
  const _DayButton({
    required this.date,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final DateTime date;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: selected
              ? accent.withValues(alpha: 0.18)
              : Colors.white.withValues(alpha: 0.04),
          border: Border.all(
            color: selected
                ? accent.withValues(alpha: 0.42)
                : Colors.white.withValues(alpha: 0.07),
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              kWeekdaysShort[date.weekday - 1].toUpperCase(),
              style: inter(
                size: 8,
                weight: FontWeight.w600,
                letterSpacing: 0.3,
                color: selected ? accent : kTextMuted,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              '${date.day}',
              style: inter(
                size: 15,
                weight: FontWeight.w600,
                color: selected ? accent : kTextSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: inter(size: 12, height: 1.5, color: kTextMuted),
      ),
    );
  }
}
