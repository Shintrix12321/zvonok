import 'dart:async';

import 'package:flutter/material.dart';

import '../../app.dart';
import '../../services/college_api.dart';
import '../../theme/app_theme.dart';
import '../widgets/chrome.dart';
import '../widgets/glass_card.dart';
import 'teacher_schedule_screen.dart';

class GroupPickerScreen extends StatefulWidget {
  const GroupPickerScreen({super.key, this.showTeachers = false});

  /// Открыть сразу на списке преподавателей.
  final bool showTeachers;

  @override
  State<GroupPickerScreen> createState() => _GroupPickerScreenState();
}

class _GroupPickerScreenState extends State<GroupPickerScreen> {
  final TextEditingController _search = TextEditingController();
  Future<List<CollegeGroup>>? _groupsFuture;
  Future<List<CollegeTeacher>>? _teachersFuture;
  late bool _showTeachers = widget.showTeachers;
  String _query = '';
  int? _course;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _load() {
    setState(() {
      _groupsFuture = CollegeApi.fetchGroups();
      _teachersFuture = _showTeachers ? CollegeApi.fetchTeachers() : null;
    });
  }

  /// Подгружает расписание всех групп, показывая прогресс.
  Future<List<CollegeTeacher>> _loadTeachers() async {
    final completer = Completer<List<CollegeTeacher>>();
    setState(() {
      _teachersFuture = completer.future;
    });
    CollegeApi.fetchTeachers(
      onProgress: (done, total) {
        if (!mounted) return;
        setState(() => _teacherProgress = total == 0 ? 0 : done / total);
      },
    ).then((value) {
      if (!completer.isCompleted) completer.complete(value);
    }).catchError((Object error) {
      if (!completer.isCompleted) completer.completeError(error);
    });
    return completer.future;
  }

  double _teacherProgress = 0;

  void _toggleTeachers() {
    setState(() {
      _showTeachers = !_showTeachers;
      if (_showTeachers && _teachersFuture == null) {
        unawaited(_loadTeachers());
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final state = AppScope.of(context);
    final currentId = state.schedule.groupId;

    return SubPage(
      title: _showTeachers ? 'Преподаватели' : 'Моя группа',
      subtitle: _showTeachers
          ? 'Кто где ведёт пары — кабинеты и дни'
          : 'Расписание с сайта ishnk.ru',
      trailing: HeaderButton(
        icon: Icons.refresh_rounded,
        tooltip: 'Обновить',
        onTap: _load,
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
            child: Row(
              children: [
                _SwitchTab(
                  label: 'Группы',
                  icon: Icons.groups_2_rounded,
                  active: !_showTeachers,
                  accent: accent,
                  onTap: _showTeachers
                      ? () {
                          setState(() => _showTeachers = false);
                        }
                      : null,
                ),
                const SizedBox(width: 8),
                _SwitchTab(
                  label: 'Преподаватели',
                  icon: Icons.person_search_rounded,
                  active: _showTeachers,
                  accent: accent,
                  onTap: _showTeachers ? null : _toggleTeachers,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: TextField(
              controller: _search,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                hintText: _showTeachers
                    ? 'Фамилия преподавателя'
                    : 'Найти группу, например ОМ-26',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          _search.clear();
                          setState(() => _query = '');
                        },
                      ),
              ),
              onChanged: (value) =>
                  setState(() => _query = value.trim().toLowerCase()),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: _showTeachers
                ? _buildTeachers(accent)
                : _buildGroups(accent, currentId),
          ),
        ],
      ),
    );
  }

  Widget _buildGroups(Color accent, int? currentId) {
    return FutureBuilder<List<CollegeGroup>>(
      future: _groupsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _Loading(message: 'Получаю список групп…');
        }
        if (snapshot.hasError) {
          return _ErrorState(
            message: snapshot.error.toString(),
            onRetry: _load,
          );
        }
        final groups = snapshot.data ?? const <CollegeGroup>[];
        final courses = groups.map((group) => group.course).toSet().toList()
          ..sort();
        final filtered = groups.where((group) {
          if (_course != null && group.course != _course) return false;
          if (_query.isEmpty) return true;
          return group.name.toLowerCase().contains(_query);
        }).toList();

        return Column(
          children: [
            SizedBox(
              height: 38,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                children: [
                  _CourseChip(
                    label: 'Все',
                    active: _course == null,
                    accent: accent,
                    onTap: () => setState(() => _course = null),
                  ),
                  for (final course in courses)
                    Padding(
                      padding: const EdgeInsets.only(left: 7),
                      child: _CourseChip(
                        label: '$course курс',
                        active: _course == course,
                        accent: accent,
                        onTap: () => setState(() => _course = course),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 30),
                itemCount: filtered.length,
                itemBuilder: (context, index) {
                  final group = filtered[index];
                  final showHeader =
                      index == 0 ||
                      filtered[index - 1].course != group.course;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (showHeader)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(6, 14, 6, 10),
                          child: Text(
                            '${group.course} КУРС',
                            style: inter(
                              size: 10.5,
                              weight: FontWeight.w600,
                              letterSpacing: 1.7,
                              color: kTextMuted,
                            ),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 7),
                        child: _GroupTile(
                          group: group,
                          selected: group.id == currentId,
                          accent: accent,
                          onTap: group.hasSchedule
                              ? () async {
                                  await AppScope.of(
                                    context,
                                  ).selectGroup(group);
                                  if (!context.mounted) return;
                                  Navigator.of(context).pop(group);
                                }
                              : () {
                                  ScaffoldMessenger.of(
                                    context,
                                  ).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'У этой группы пока нет '
                                        'опубликованного расписания',
                                      ),
                                    ),
                                  );
                                },
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTeachers(Color accent) {
    return FutureBuilder<List<CollegeTeacher>>(
      future: _teachersFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _Loading(
            message: 'Собираю расписание преподавателей…',
            progress: _teacherProgress == 0 ? null : _teacherProgress,
          );
        }
        if (snapshot.hasError) {
          return _ErrorState(
            message: snapshot.error.toString(),
            onRetry: _load,
          );
        }
        final teachers = snapshot.data ?? const <CollegeTeacher>[];
        final filtered = teachers.where((teacher) {
          if (_query.isEmpty) return true;
          return teacher.name.toLowerCase().contains(_query);
        }).toList();

        if (filtered.isEmpty) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(24, 40, 24, 30),
            children: [
              Center(
                child: SoftIcon(
                  Icons.person_off_rounded,
                  color: kTextMuted,
                  size: 56,
                  iconSize: 26,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Никого не нашли',
                textAlign: TextAlign.center,
                style: inter(size: 16, weight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Text(
                'Попробуй другую фамилию или обнови список.',
                textAlign: TextAlign.center,
                style: inter(size: 11.5, height: 1.5, color: kTextMuted),
              ),
            ],
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 30),
          itemCount: filtered.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(4, 2, 4, 10),
                child: Text(
                  'ВСЕГО ${filtered.length} ПРЕПОДАВАТЕЛЕЙ · '
                  'НАЖМИ, ЧТОБЫ УВИДЕТЬ ДНИ И КАБИНЕТЫ',
                  style: inter(
                    size: 9.5,
                    weight: FontWeight.w600,
                    letterSpacing: 1.2,
                    color: kTextMuted,
                  ),
                ),
              );
            }
            final teacher = filtered[index - 1];
            return Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: _TeacherTile(teacher: teacher, accent: accent),
            );
          },
        );
      },
    );
  }
}

class _SwitchTab extends StatelessWidget {
  const _SwitchTab({
    required this.label,
    required this.icon,
    required this.active,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool active;
  final Color accent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 42,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: active
                ? accent.withValues(alpha: 0.15)
                : Colors.white.withValues(alpha: 0.04),
            border: Border.all(
              color: active
                  ? accent.withValues(alpha: 0.32)
                  : Colors.white.withValues(alpha: 0.07),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: active ? accent : kTextMuted,
              ),
              const SizedBox(width: 7),
              Text(
                label,
                style: inter(
                  size: 12,
                  weight: active ? FontWeight.w600 : FontWeight.w500,
                  color: active ? accent : kTextSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TeacherTile extends StatelessWidget {
  const _TeacherTile({required this.teacher, required this.accent});

  final CollegeTeacher teacher;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final initials = teacher.shortName;
    return GlassCard(
      radius: 19,
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      onTap: () => Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => TeacherScheduleScreen(teacher: teacher),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: accent.withValues(alpha: 0.14),
              border: Border.all(color: accent.withValues(alpha: 0.26)),
            ),
            child: Text(
              initials,
              style: inter(
                size: 11.5,
                weight: FontWeight.w600,
                color: accent,
              ),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  teacher.name,
                  style: inter(size: 14, weight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  teacher.shortNameText.isEmpty
                      ? 'нажми, чтобы увидеть пары'
                      : teacher.shortNameText,
                  style: inter(size: 11, color: kTextMuted),
                ),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: kTextMuted.withValues(alpha: 0.7),
          ),
        ],
      ),
    );
  }
}

class _GroupTile extends StatelessWidget {
  const _GroupTile({
    required this.group,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final CollegeGroup group;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      radius: 19,
      padding: const EdgeInsets.fromLTRB(16, 13, 14, 13),
      onTap: onTap,
      tint: selected ? accent : null,
      child: Row(
        children: [
          SoftIcon(
            Icons.groups_2_rounded,
            color: group.hasSchedule ? accent : kTextMuted,
            size: 38,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  group.displayName,
                  style: inter(
                    size: 15,
                    weight: FontWeight.w600,
                    color: group.hasSchedule ? kTextPrimary : kTextMuted,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  [
                    '${group.course} курс',
                    if (group.study.isNotEmpty) group.study.toLowerCase(),
                    if (!group.hasSchedule) 'нет расписания',
                  ].join(' · '),
                  style: inter(size: 11, color: kTextMuted),
                ),
              ],
            ),
          ),
          if (selected)
            Icon(Icons.check_circle_rounded, size: 21, color: accent)
          else
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: kTextMuted.withValues(alpha: 0.7),
            ),
        ],
      ),
    );
  }
}

class _CourseChip extends StatelessWidget {
  const _CourseChip({
    required this.label,
    required this.active,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool active;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(13),
          color: active
              ? accent.withValues(alpha: 0.14)
              : Colors.white.withValues(alpha: 0.035),
          border: Border.all(
            color: active
                ? accent.withValues(alpha: 0.3)
                : Colors.white.withValues(alpha: 0.07),
          ),
        ),
        child: Text(
          label,
          style: inter(
            size: 11.5,
            weight: active ? FontWeight.w600 : FontWeight.w500,
            color: active ? accent : kTextSecondary,
          ),
        ),
      ),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading({required this.message, this.progress});

  final String message;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 30,
            height: 30,
            child: CircularProgressIndicator(
              value: progress,
              strokeWidth: 2.4,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(height: 16),
          Text(message, style: inter(size: 12.5, color: kTextMuted)),
          if (progress != null) ...[
            const SizedBox(height: 6),
            Text(
              '${(progress! * 100).round()}%',
              style: inter(size: 10.5, color: kTextMuted),
            ),
          ],
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 40, 24, 30),
      children: [
        const Center(
          child: SoftIcon(
            Icons.cloud_off_rounded,
            color: Color(0xFFF0A36B),
            size: 56,
            iconSize: 26,
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Сайт колледжа недоступен',
          textAlign: TextAlign.center,
          style: inter(size: 18, weight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: inter(size: 12, height: 1.5, color: kTextMuted),
        ),
        const SizedBox(height: 22),
        FilledButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: const Text('Попробовать снова'),
        ),
      ],
    );
  }
}
