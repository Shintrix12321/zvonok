import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app.dart';
import '../../models/schedule.dart';
import '../../theme/app_theme.dart';
import '../../utils/date_ru.dart';
import '../../utils/schedule_math.dart';
import '../widgets/chrome.dart';
import '../widgets/glass_card.dart';

class RoadScreen extends StatefulWidget {
  const RoadScreen({super.key});

  @override
  State<RoadScreen> createState() => _RoadScreenState();
}

class _RoadScreenState extends State<RoadScreen> {
  late final TextEditingController _wait;
  late final TextEditingController _ride;
  late final TextEditingController _walkStop;
  late final TextEditingController _other;
  late final TextEditingController _distance;
  late bool _auto;
  late bool _walkHomeEnabled;
  late int _speed;
  bool _loaded = false;
  bool _dirty = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    final road = AppScope.of(context).road;
    _wait = TextEditingController(
      text: road.busWait == 0 ? '' : '${road.busWait}',
    );
    _ride = TextEditingController(
      text: road.busRide == 0 ? '' : '${road.busRide}',
    );
    _walkStop = TextEditingController(
      text: road.walkStop == 0 ? '' : '${road.walkStop}',
    );
    _other = TextEditingController(
      text: road.otherTransport == 0 ? '' : '${road.otherTransport}',
    );
    _distance = TextEditingController(
      text: road.walkCollege == 0 ? '' : '${road.walkCollege}',
    );
    _auto = road.autoShow;
    _walkHomeEnabled = road.walkHomeEnabled;
    _speed = road.walkSpeed;
    _loaded = true;
  }

  @override
  void dispose() {
    if (_loaded) {
      _wait.dispose();
      _ride.dispose();
      _walkStop.dispose();
      _other.dispose();
      _distance.dispose();
    }
    super.dispose();
  }

  int _value(TextEditingController controller) {
    final parsed = int.tryParse(controller.text.trim());
    if (parsed == null || parsed < 0) return 0;
    return parsed.clamp(0, 999);
  }

  int get _total =>
      _value(_wait) +
      _value(_ride) +
      _value(_walkStop) +
      _value(_other) +
      (_walkHomeEnabled ? _value(_distance) : 0);

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final accent = Theme.of(context).colorScheme.primary;
    final schedule = state.schedule;
    final now = state.now;

    DateTime? day;
    DateTime? lastEnd;
    final todayEnd = ScheduleMath.lastLessonEnd(now, schedule);
    if (todayEnd != null && todayEnd.isAfter(now)) {
      day = now;
      lastEnd = todayEnd;
    } else {
      final startFrom = todayEnd == null
          ? now
          : now.add(const Duration(days: 1));
      day = ScheduleMath.nextStudyDay(startFrom, schedule);
      if (day != null) lastEnd = ScheduleMath.lastLessonEnd(day, schedule);
    }

    final homeTime = lastEnd?.add(Duration(minutes: _total));
    final timeLabel = homeTime == null
        ? '—'
        : '${homeTime.hour.toString().padLeft(2, '0')}:'
            '${homeTime.minute.toString().padLeft(2, '0')}';
    final dayLabel = day == null
        ? ''
        : sameDay(day, now)
        ? 'сегодня'
        : sameDay(day, now.add(const Duration(days: 1)))
        ? 'завтра'
        : kWeekdaysShort[day.weekday - 1].toLowerCase();

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 130),
      children: [
        Entrance(
          index: 0,
          child: ScreenHeader(
            title: 'Дорога',
            subtitle: 'Сколько времени занимает путь домой',
            trailing: HeaderButton(
              icon: Icons.check_rounded,
              tooltip: 'Сохранить маршрут',
              onTap: _save,
            ),
          ),
        ),
        const SizedBox(height: 18),
        Entrance(
          index: 1,
          child: GlassCard(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
            glow: accent,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SoftIcon(
                      Icons.home_rounded,
                      color: accent,
                      size: 38,
                      iconSize: 18,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ДОМА БУДЕШЬ ПРИМЕРНО В',
                            style: inter(
                              size: 9,
                              weight: FontWeight.w600,
                              letterSpacing: 1.5,
                              color: kTextMuted,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                timeLabel,
                                style: inter(
                                  size: 34,
                                  weight: FontWeight.w600,
                                  height: 1,
                                  letterSpacing: -0.8,
                                  color: accent,
                                ).copyWith(
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(
                                  _total == 0
                                      ? 'заполни маршрут'
                                      : '$dayLabel · $_total мин',
                                  style: inter(
                                    size: 10.5,
                                    color: kTextMuted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _RouteLine(total: _total, accent: accent),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const SectionLabel('Пешком'),
        Entrance(
          index: 2,
          child: _MinuteTile(
            label: 'От дома до остановки',
            hint: 'Например, 5',
            icon: Icons.directions_walk_rounded,
            controller: _walkStop,
            onChanged: _onChanged,
          ),
        ),
        const SizedBox(height: 8),
        Entrance(
          index: 3,
          child: ToggleTile(
            title: 'Домой пешком',
            subtitle: 'Рассчитать по расстоянию и темпу шага',
            value: _walkHomeEnabled,
            onChanged: (value) => setState(() {
              _walkHomeEnabled = value;
              _dirty = true;
            }),
          ),
        ),
        if (_walkHomeEnabled) ...[
          const SizedBox(height: 8),
          Entrance(
            index: 4,
            child: GlassCard(
              radius: 18,
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.straighten_rounded,
                        size: 18,
                        color: accent.withValues(alpha: 0.8),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Text(
                          'Расстояние пешком',
                          style: inter(size: 12.5, weight: FontWeight.w500),
                        ),
                      ),
                      SizedBox(
                        width: 54,
                        child: TextField(
                          controller: _distance,
                          keyboardType: TextInputType.number,
                          textAlign: TextAlign.right,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          onChanged: _onChanged,
                          style: inter(
                            size: 16,
                            weight: FontWeight.w600,
                            color: accent,
                          ),
                          decoration: InputDecoration(
                            hintText: '15',
                            hintStyle: inter(size: 12, color: kTextMuted),
                            filled: false,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 10,
                            ),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                          ),
                        ),
                      ),
                      const SizedBox(width: 3),
                      Text('мин', style: inter(size: 10, color: kTextMuted)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'ТЕМП ШАГА',
                    style: inter(
                      size: 9,
                      weight: FontWeight.w600,
                      letterSpacing: 1.4,
                      color: kTextMuted,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      for (final option in const [
                        (0, 'Медленно', '4.8 км/ч'),
                        (1, 'Обычно', '5 км/ч'),
                        (2, 'Быстро', '6 км/ч'),
                      ])
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(
                              right: option.$1 == 2 ? 0 : 6,
                            ),
                            child: GestureDetector(
                              onTap: () => setState(() {
                                _speed = option.$1;
                                _dirty = true;
                              }),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  color: _speed == option.$1
                                      ? accent.withValues(alpha: 0.16)
                                      : Colors.white.withValues(alpha: 0.04),
                                  border: Border.all(
                                    color: _speed == option.$1
                                        ? accent.withValues(alpha: 0.4)
                                        : Colors.white.withValues(alpha: 0.08),
                                  ),
                                ),
                                child: Column(
                                  children: [
                                    Text(
                                      option.$2,
                                      style: inter(
                                        size: 11,
                                        weight: FontWeight.w500,
                                        color: _speed == option.$1
                                            ? accent
                                            : kTextSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      option.$3,
                                      style: inter(
                                        size: 9,
                                        color: kTextMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 18),
        SectionLabel(
          'НА ТРАНСПОРТЕ',
          trailing: _total == 0
              ? null
              : Text(
                  'всего $_total мин',
                  style: inter(size: 10.5, color: accent),
                ),
        ),
        Entrance(
          index: 5,
          child: _MinuteTile(
            label: 'Ожидание автобуса',
            hint: 'Например, 7',
            icon: Icons.schedule_rounded,
            controller: _wait,
            onChanged: _onChanged,
          ),
        ),
        const SizedBox(height: 8),
        Entrance(
          index: 6,
          child: _MinuteTile(
            label: 'Поездка на автобусе',
            hint: 'Например, 18',
            icon: Icons.directions_bus_rounded,
            controller: _ride,
            onChanged: _onChanged,
          ),
        ),
        const SizedBox(height: 8),
        Entrance(
          index: 7,
          child: _MinuteTile(
            label: 'Другой транспорт',
            hint: 'Например, 12',
            icon: Icons.alt_route_rounded,
            controller: _other,
            onChanged: _onChanged,
          ),
        ),
        const SizedBox(height: 14),
        Entrance(
          index: 8,
          child: ToggleTile(
            title: 'Показывать дорогу после последней пары',
            subtitle: 'Виджет сам переключится на обратный путь',
            value: _auto,
            onChanged: (value) => setState(() {
              _auto = value;
              _dirty = true;
            }),
          ),
        ),
        const SizedBox(height: 18),
        Entrance(
          index: 9,
          child: FilledButton.icon(
            onPressed: _total == 0 && !_dirty ? null : _save,
            icon: const Icon(Icons.check_rounded, size: 20),
            label: Text(
              _dirty
                  ? 'Сохранить маршрут'
                  : _total == 0
                  ? 'Заполни время в пути'
                  : 'Маршрут сохранён · $_total мин',
            ),
          ),
        ),
        const SizedBox(height: 18),
        Entrance(
          index: 10,
          child: GlassCard(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SoftIcon(
                  Icons.info_outline_rounded,
                  color: kTextSecondary,
                  size: 32,
                  iconSize: 16,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Время в пути указывается вручную: приложение не '
                    'считает пробки и движение транспорта в реальном '
                    'времени. Всё, что ты сохранил, остаётся в приложении '
                    'до следующего изменения.',
                    style: inter(
                      size: 11.5,
                      height: 1.55,
                      color: kTextMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _onChanged(String _) {
    setState(() => _dirty = true);
  }

  Future<void> _save() async {
    final state = AppScope.of(context);
    final walk = _walkHomeEnabled ? _value(_distance) : 0;
    await state.setRoad(
      RoadSettings(
        busWait: _value(_wait),
        busRide: _value(_ride),
        walkStop: _value(_walkStop),
        otherTransport: _value(_other),
        walkHomeEnabled: _walkHomeEnabled,
        walkCollege: walk,
        autoShow: _auto,
        walkSpeed: _speed,
        walkMinutes: state.road.walkMinutes,
      ),
    );
    if (!mounted) return;
    setState(() => _dirty = false);
    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _total == 0
              ? 'Маршрут очищен'
              : 'Маршрут сохранён · $_total мин в пути',
        ),
      ),
    );
  }
}

class _MinuteTile extends StatelessWidget {
  const _MinuteTile({
    required this.label,
    required this.hint,
    required this.icon,
    required this.controller,
    required this.onChanged,
  });

  final String label;
  final String hint;
  final IconData icon;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return GlassCard(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: accent.withValues(alpha: 0.8)),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              label,
              style: inter(size: 12.5, weight: FontWeight.w500),
            ),
          ),
          SizedBox(
            width: 66,
            child: TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.right,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: onChanged,
              style: inter(
                size: 16,
                weight: FontWeight.w600,
                color: accent,
              ).copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: inter(size: 12, color: kTextMuted),
                filled: false,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
            ),
          ),
          const SizedBox(width: 3),
          Text(
            'мин',
            style: inter(size: 10, color: kTextMuted),
          ),
        ],
      ),
    );
  }
}

class _RouteLine extends StatelessWidget {
  const _RouteLine({required this.total, required this.accent});

  final int total;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final steps = [
      (Icons.directions_walk_rounded, 'Дом'),
      (Icons.directions_bus_rounded, 'Автобус'),
      (Icons.home_rounded, 'Дом'),
    ];
    return Row(
      children: [
        for (var index = 0; index < steps.length; index++) ...[
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.06),
              border: Border.all(
                color: accent.withValues(alpha: index == 1 ? 0.4 : 0.18),
              ),
            ),
            child: Icon(
              steps[index].$1,
              size: 14,
              color: index == 1 ? accent : kTextMuted,
            ),
          ),
          if (index != steps.length - 1) ...[
            const SizedBox(width: 6),
            Expanded(
              child: Container(
                height: 1,
                color: Colors.white.withValues(alpha: 0.12),
              ),
            ),
            const SizedBox(width: 6),
          ],
        ],
      ],
    );
  }
}

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
