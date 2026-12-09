import 'package:flutter/material.dart';

import '../../models/schedule.dart';
import '../../theme/app_theme.dart';
import '../../utils/date_ru.dart';
import '../widgets/glass_card.dart';

/// Токен расписания из Notion или простого списка — для импорта.
class ScheduleImport {
  const ScheduleImport._();

  /// Достаёт ссылку на Notion из любого текста.
  static String? notionUrl(String text) {
    final match = RegExp(
      r'https?://(?:www\.)?(?:notion\.site|notion\.so)/[^\s]+',
      caseSensitive: false,
    ).firstMatch(text);
    return match?.group(0);
  }

  /// Разбирает расписание вида:
  ///
  /// Понедельник
  /// 1. Математика — УК204 — Иванов
  /// 2. Физика
  static List<Lesson> parseDay(String text, {int weekday = 1}) {
    final lessons = <Lesson>[];
    var slot = 1;
    final lines = text.split(RegExp(r'[\r\n]+'));
    for (final raw in lines) {
      final line = raw.trim();
      if (line.isEmpty) continue;
      final pair = RegExp(r'^(\d{1,2})[.)\s]').firstMatch(line);
      final number = pair == null ? null : int.tryParse(pair.group(1)!);
      if (number != null) slot = number;
      var body = line;
      if (pair != null) {
        body = line.substring(pair.end).trim();
      }
      if (body.isEmpty) {
        slot++;
        continue;
      }
      final parts = body
          .split(RegExp(r'\s+[—–-]\s+|,|;'))
          .map((part) => part.trim())
          .where((part) => part.isNotEmpty)
          .toList();
      if (parts.isEmpty) continue;
      final subject = parts.first;
      String room = '';
      String teacher = '';
      for (final part in parts.skip(1)) {
        final lower = part.toLowerCase();
        if (lower.startsWith('ауд') || RegExp(r'^[А-ЯA-Z]\w*\d').hasMatch(part)) {
          if (room.isEmpty) room = part.replaceFirst(RegExp(r'^ауд\.?\s*'), '');
        } else {
          teacher = part;
        }
      }
      lessons.add(
        Lesson(
          id: 'import-${weekday}-${DateTime.now().microsecondsSinceEpoch}-$slot',
          subject: subject,
          slot: slot,
          room: room,
          teacher: teacher,
          week: Lesson.everyWeek,
        ),
      );
      slot++;
    }
    return lessons;
  }
}

/// Импорт из Notion или списка, с предпросмотром найденных пар.
class NotionImportSheet extends StatefulWidget {
  const NotionImportSheet({super.key});

  @override
  State<NotionImportSheet> createState() => _NotionImportSheetState();
}

class _NotionImportSheetState extends State<NotionImportSheet> {
  final TextEditingController _text = TextEditingController();
  int _weekday = DateTime.now().weekday;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final lessons = ScheduleImport.parseDay(_text.text, weekday: _weekday);
    final notion = ScheduleImport.notionUrl(_text.text);

    return Padding(
      padding: EdgeInsets.only(
        left: 12,
        right: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom + 12,
      ),
      child: GlassCard(
        radius: 28,
        strong: true,
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Импорт из Notion',
                    style: inter(size: 18, weight: FontWeight.w600),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            Text(
              notion == null
                  ? 'Вставь список пар или ссылку на страницу Notion. '
                        'Строки вида «1. Математика — УК204 — Иванов».'
                  : 'Ссылка найдена: ${Uri.tryParse(notion)?.host ?? notion}. '
                        'Скопируй сюда текст страницы — пары разберутся сами.',
              style: inter(size: 11.5, height: 1.5, color: kTextMuted),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _text,
              maxLines: 6,
              minLines: 4,
              decoration: const InputDecoration(
                hintText: '1. Математика — УК204 — Маркина\n'
                    '2. Физика — УК208 — Мукалляпова',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var day = 1; day <= 7; day++)
                  GestureDetector(
                    onTap: () => setState(() => _weekday = day),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: _weekday == day
                            ? accent.withValues(alpha: 0.18)
                            : Colors.white.withValues(alpha: 0.04),
                        border: Border.all(
                          color: _weekday == day
                              ? accent.withValues(alpha: 0.45)
                              : Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      child: Text(
                        kWeekdaysShort[day - 1],
                        style: inter(
                          size: 11.5,
                          weight: FontWeight.w500,
                          color: _weekday == day ? accent : kTextSecondary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              lessons.isEmpty
                  ? 'Пока не найдено ни одной пары'
                  : 'Найдено пар: ${lessons.length}',
              style: inter(
                size: 11.5,
                weight: FontWeight.w500,
                color: lessons.isEmpty ? kTextMuted : accent,
              ),
            ),
            if (lessons.isNotEmpty) ...[
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 140),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: lessons.length,
                  itemBuilder: (context, index) {
                    final lesson = lessons[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 22,
                            child: Text(
                              '${lesson.slot}',
                              style: inter(size: 11, color: kTextMuted),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              lesson.subject,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: inter(size: 12),
                            ),
                          ),
                          if (lesson.room.isNotEmpty)
                            Text(
                              'ауд. ${lesson.room}',
                              style: inter(size: 10.5, color: kTextMuted),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: lessons.isEmpty
                    ? null
                    : () => Navigator.of(context).pop(lessons),
                child: const Text('Добавить в расписание'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
