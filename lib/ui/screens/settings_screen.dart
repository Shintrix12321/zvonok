import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app.dart';
import '../../models/schedule.dart';
import '../../services/college_api.dart';
import '../../services/notification_service.dart';
import '../../services/update_service.dart';
import '../../theme/app_theme.dart';
import '../../version.g.dart';
import '../widgets/chrome.dart';
import '../widgets/glass_card.dart';
import '../widgets/notion_import.dart';
import 'appearance_screen.dart';
import 'group_picker_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.onOpenWidget});

  final VoidCallback onOpenWidget;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final accent = Theme.of(context).colorScheme.primary;
    final bells = state.schedule.bells;
    final groupDays = state.schedule.lessons.values
        .where((list) => list.isNotEmpty)
        .length;
    final lastSync = state.schedule.updatedAt;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 130),
      children: [
        Entrance(
          index: 0,
          child: ScreenHeader(
            title: 'Настройки',
            subtitle: 'Всё управление в одном месте',
            trailing: AccentPill(
              text: 'v$kAppVersion',
              icon: Icons.auto_awesome_rounded,
            ),
          ),
        ),
        const SizedBox(height: 20),
        const SectionLabel('Учёба'),
        Entrance(
          index: 1,
          child: LinkTile(
            title: state.hasGroup ? 'Моя группа' : 'Подключить группу',
            subtitle: state.hasGroup
                ? 'гр. ${state.schedule.groupName} · '
                      '$groupDays учебных дней'
                : 'Расписание с сайта ishnk.ru',
            leading: SoftIcon(
              Icons.school_rounded,
              color: state.hasGroup ? accent : const Color(0xFFE8B45A),
              size: 38,
            ),
            onTap: () => _openGroupPicker(context),
          ),
        ),
        if (state.hasGroup) ...[
          const SizedBox(height: 8),
          Entrance(
            index: 2,
            child: LinkTile(
              title: state.syncing
                  ? 'Загружаю расписание…'
                  : 'Обновить с сайта',
              subtitle: state.syncing
                  ? 'Несколько секунд — сайт отдаёт всю неделю'
                  : state.syncError ??
                        (lastSync == null
                            ? 'Ещё ни разу не обновляли'
                            : 'Обновлено ${_syncTime(lastSync)} · '
                                  'автообновление раз в минуту'),
              leading: SoftIcon(
                state.syncing
                    ? Icons.cloud_sync_rounded
                    : Icons.cloud_download_rounded,
                color: const Color(0xFF8FB9FF),
                size: 38,
              ),
              onTap: state.syncing ? null : () => _syncNow(context),
            ),
          ),
          const SizedBox(height: 8),
          Entrance(
            index: 3,
            child: LinkTile(
              title: 'Уведомления о расписании',
              subtitle:
                  'Напомним, когда появятся пары или изменится '
                  'время',
              leading: const SoftIcon(
                Icons.notifications_active_outlined,
                color: Color(0xFFB8A4FF),
                size: 38,
              ),
              onTap: () => _enableNotifications(context),
            ),
          ),
          const SizedBox(height: 8),
          Entrance(
            index: 4,
            child: LinkTile(
              title: 'Проверить расписание сейчас',
              subtitle: 'Покажет уведомление, если появились новые пары',
              leading: const SoftIcon(
                Icons.notifications_none_rounded,
                color: Color(0xFF8AD9C0),
                size: 38,
              ),
              onTap: () => _checkScheduleNow(context),
            ),
          ),
        ],
        const SizedBox(height: 8),
        Entrance(
          index: 3,
          child: LinkTile(
            title: 'Расписание звонков',
            subtitle:
                '${bells.length} пар · ${bells.first.startLabel} — '
                '${bells.last.endLabel}',
            leading: const SoftIcon(
              Icons.alarm_rounded,
              color: Color(0xFF8FB9FF),
              size: 38,
            ),
            onTap: () => _editBells(context),
          ),
        ),
        const SizedBox(height: 22),
        const SectionLabel('Внешний вид'),
        Entrance(
          index: 3,
          child: LinkTile(
            title: 'Оформление приложения',
            subtitle: 'Цвета, прозрачность, фон и анимации',
            leading: SoftIcon(Icons.palette_outlined, color: accent, size: 38),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AppearanceScreen()),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Entrance(
          index: 4,
          child: LinkTile(
            title: 'Настройка виджета',
            subtitle: 'Цвет, стекло и размер текста',
            leading: const SoftIcon(
              Icons.widgets_outlined,
              color: Color(0xFFE8B45A),
              size: 38,
            ),
            onTap: onOpenWidget,
          ),
        ),
        const SizedBox(height: 8),
        Entrance(
          index: 5,
          child: ToggleTile(
            title: 'Снег на фоне',
            subtitle: 'Выключи, если снежинки мешают',
            value: state.appearance.snow,
            onChanged: (value) =>
                state.setAppearance(state.appearance.copyWith(snow: value)),
            leading: const SoftIcon(
              Icons.ac_unit_rounded,
              color: Color(0xFF6FE3D2),
              size: 38,
            ),
          ),
        ),
        const SizedBox(height: 22),
        const SectionLabel('Связь'),
        Entrance(
          index: 8,
          child: LinkTile(
            title: 'Написать админу',
            subtitle: 'Telegram · @Shintrix1221',
            leading: const SoftIcon(
              Icons.send_rounded,
              color: Color(0xFF8FB9FF),
              size: 38,
            ),
            onTap: () => _openTelegram(context),
          ),
        ),
        const SizedBox(height: 22),
        const SectionLabel('Приложение'),
        Entrance(index: 8, child: const _UpdateTile()),
        const SizedBox(height: 8),
        Entrance(
          index: 9,
          child: LinkTile(
            title: 'Пройти знакомство заново',
            subtitle:
                'Шесть шагов: знакомство, VPN, тема, группа и уведомления',
            leading: const SoftIcon(
              Icons.tips_and_updates_rounded,
              color: Color(0xFF8AD9C0),
              size: 38,
            ),
            onTap: () => _restartOnboarding(context),
          ),
        ),
        const SizedBox(height: 8),
        Entrance(
          index: 9,
          child: LinkTile(
            title: 'О приложении',
            subtitle: 'Звонок · расписание колледжа и виджет',
            leading: const SoftIcon(
              Icons.ac_unit_rounded,
              color: Color(0xFF6FE3D2),
              size: 38,
            ),
            onTap: () => _about(context),
          ),
        ),
        const SizedBox(height: 26),
        Text(
          'Сделано для колледжа · 2026',
          textAlign: TextAlign.center,
          style: inter(size: 10, color: kTextMuted),
        ),
      ],
    );
  }

  Future<void> _openGroupPicker(BuildContext context) async {
    final picked = await Navigator.of(context).push<CollegeGroup>(
      MaterialPageRoute<CollegeGroup>(
        builder: (_) => const GroupPickerScreen(),
      ),
    );
    if (picked == null || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Гр. ${picked.name} выбрана — загружаю расписание с сайта',
        ),
      ),
    );
  }

  Future<void> _syncNow(BuildContext context) async {
    final state = AppScope.of(context);
    final ok = await state.refreshSchedule();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Расписание обновлено с сайта колледжа'
              : state.syncError ?? 'Не удалось обновить расписание',
        ),
      ),
    );
  }

  Future<void> _importFromNotion(BuildContext context) async {
    final state = AppScope.of(context);
    final lessons = await showModalBottomSheet<List<Lesson>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const NotionImportSheet(),
    );
    if (lessons == null || lessons.isEmpty || !context.mounted) return;
    final weekday = state.selectedWeekday;
    for (final lesson in lessons) {
      await state.addLesson(weekday, lesson);
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Добавлено пар: ${lessons.length}')));
  }

  Future<void> _checkScheduleNow(BuildContext context) async {
    final state = AppScope.of(context);
    final ok = await state.refreshSchedule(notifyChange: true);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Расписание проверено. Изменения придут уведомлением'
              : state.syncError ?? 'Не удалось проверить расписание',
        ),
      ),
    );
  }

  Future<void> _enableNotifications(BuildContext context) async {
    await NotificationService.requestPermission();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Уведомления включены: сообщим, когда появится расписание',
        ),
      ),
    );
  }

  Future<void> _restartOnboarding(BuildContext context) async {
    await AppScope.of(context).restartOnboarding();
  }

  void _about(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Звонок'),
        content: Text(
          'Расписание колледжа, домашний виджет и дорога домой. '
          'Пары приходят с сайта ishnk.ru и обновляются автоматически. '
          'Связь с автором: @Shintrix1221.',
          style: inter(size: 13, height: 1.5, color: kTextSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Понятно'),
          ),
        ],
      ),
    );
  }

  Future<void> _openTelegram(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    const handle = '@Shintrix1221';
    final app = Uri.parse('tg://resolve?domain=Shintrix1221');
    final web = Uri.parse('https://t.me/Shintrix1221');
    var opened = false;
    try {
      opened = await launchUrl(app, mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
    if (!opened) {
      try {
        opened = await launchUrl(web, mode: LaunchMode.externalApplication);
      } catch (_) {
        opened = false;
      }
    }
    if (!opened) {
      await Clipboard.setData(const ClipboardData(text: 'Shintrix1221'));
      messenger.showSnackBar(
        SnackBar(content: Text('Telegram не открылся. Скопирован: $handle')),
      );
    }
  }

  static String _syncTime(DateTime date) {
    final now = DateTime.now();
    final time =
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
    if (now.year == date.year &&
        now.month == date.month &&
        now.day == date.day) {
      return 'сегодня в $time';
    }
    return '${date.day.toString().padLeft(2, '0')}.'
        '${date.month.toString().padLeft(2, '0')} в $time';
  }

  Future<void> _editBells(BuildContext context) async {
    final state = AppScope.of(context);
    final updated = await showModalBottomSheet<List<Bell>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _BellEditor(bells: state.schedule.bells),
    );
    if (updated == null || !context.mounted) return;
    for (var index = 0; index < updated.length; index++) {
      await state.updateBell(index, updated[index]);
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Расписание звонков обновлено')),
    );
  }

  Future<void> _export(BuildContext context) async {
    final state = AppScope.of(context);
    await state.copyExportToClipboard();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('JSON скопирован в буфер обмена'),
        duration: Duration(seconds: 3),
      ),
    );
  }

  Future<void> _import(BuildContext context) async {
    final state = AppScope.of(context);
    final controller = TextEditingController();
    String? error;
    final imported = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Импорт из JSON'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Вставь резервную копию, созданную в этом приложении.',
                  style: inter(size: 12, color: kTextMuted),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  maxLines: 6,
                  minLines: 4,
                  style: inter(size: 11, height: 1.4),
                  decoration: InputDecoration(
                    hintText: '{ "app": "zvonok", ... }',
                    errorText: error,
                  ),
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () async {
                    final data = await Clipboard.getData('text/plain');
                    if (data?.text != null) {
                      controller.text = data!.text!;
                      setDialogState(() => error = null);
                    }
                  },
                  icon: const Icon(Icons.content_paste_rounded, size: 16),
                  label: const Text('Вставить из буфера'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () async {
                final message = await state.importJson(controller.text);
                if (message != null) {
                  setDialogState(() => error = message);
                  return;
                }
                if (context.mounted) Navigator.of(context).pop(true);
              },
              child: const Text('Импортировать'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (imported == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Расписание и настройки загружены')),
      );
    }
  }
}

class _BellEditor extends StatefulWidget {
  const _BellEditor({required this.bells});

  final List<Bell> bells;

  @override
  State<_BellEditor> createState() => _BellEditorState();
}

class _BellEditorState extends State<_BellEditor> {
  late List<Bell> _draft = List<Bell>.of(widget.bells);

  Future<void> _pick(int index, bool isStart) async {
    final bell = _draft[index];
    final current = _timeOf(bell.start);
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? current : _timeOf(bell.end),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          timePickerTheme: TimePickerThemeData(
            backgroundColor: const Color(0xFF0F1B25),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(26),
            ),
          ),
        ),
        child: child!,
      ),
    );
    if (picked == null) return;
    final minute = picked.hour * 60 + picked.minute;
    setState(() {
      _draft[index] = isStart
          ? Bell(start: minute, end: bell.end)
          : Bell(start: bell.start, end: minute);
    });
  }

  TimeOfDay _timeOf(int minutes) =>
      TimeOfDay(hour: (minutes ~/ 60) % 24, minute: minutes % 60);

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF0D1A24),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Расписание звонков',
                      style: inter(size: 21, weight: FontWeight.w600),
                    ),
                  ),
                  HeaderButton(
                    icon: Icons.close_rounded,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Нажми на время, чтобы изменить',
                  style: inter(size: 11.5, color: kTextMuted),
                ),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _draft.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 7),
                  itemBuilder: (context, index) {
                    final bell = _draft[index];
                    return Row(
                      children: [
                        SizedBox(
                          width: 54,
                          child: Text(
                            '${index + 1} пара',
                            style: inter(size: 10.5, color: kTextMuted),
                          ),
                        ),
                        Expanded(
                          child: _TimeButton(
                            label: beanLabel(bell.start),
                            onTap: () => _pick(index, true),
                            accent: accent,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 7),
                          child: Icon(
                            Icons.arrow_right_alt_rounded,
                            size: 16,
                            color: kTextMuted,
                          ),
                        ),
                        Expanded(
                          child: _TimeButton(
                            label: beanLabel(bell.end),
                            onTap: () => _pick(index, false),
                            accent: accent,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    for (var index = 0; index < _draft.length; index++) {
                      if (_draft[index].end <= _draft[index].start) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Пара ${index + 1}: конец должен быть позже начала',
                            ),
                          ),
                        );
                        return;
                      }
                    }
                    Navigator.of(context).pop(_draft);
                  },
                  child: const Text('Сохранить звонки'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String beanLabel(int minutes) {
    final hours = (minutes ~/ 60) % 24;
    return '${hours.toString().padLeft(2, '0')}:'
        '${(minutes % 60).toString().padLeft(2, '0')}';
  }
}

class _TimeButton extends StatelessWidget {
  const _TimeButton({
    required this.label,
    required this.onTap,
    required this.accent,
  });

  final String label;
  final VoidCallback onTap;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(13),
      child: Container(
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(13),
          color: Colors.white.withValues(alpha: 0.045),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Text(
          label,
          style: inter(size: 13, weight: FontWeight.w600, color: accent),
        ),
      ),
    );
  }
}

/// Пункт «Проверить обновления»: сверяется с последним релизом на GitHub.
class _UpdateTile extends StatefulWidget {
  const _UpdateTile();

  @override
  State<_UpdateTile> createState() => _UpdateTileState();
}

class _UpdateTileState extends State<_UpdateTile> {
  bool _checking = false;

  Future<void> _check() async {
    if (_checking) return;
    setState(() => _checking = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final release = await UpdateService.fetchLatest();
      if (!mounted) return;
      if (!UpdateService.isNewer(release.version, kAppVersion)) {
        messenger.showSnackBar(
          SnackBar(content: Text('У вас последняя версия $kAppVersion')),
        );
        return;
      }
      await _showUpdateDialog(release);
    } catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Не удалось проверить обновления. Проверьте интернет и повторите',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _showUpdateDialog(AppRelease release) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Доступно обновление ${release.tag}'),
        content: Text(
          'У вас установлена версия $kAppVersion. '
          'Скачайте новую версию с GitHub — установка займёт минуту.',
          style: inter(size: 13, height: 1.5, color: kTextSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Позже'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _open(release.pageUrl);
            },
            child: const Text('Открыть на GitHub'),
          ),
          if (release.apkUrl != null)
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _open(release.apkUrl!);
              },
              child: const Text('Скачать APK'),
            ),
        ],
      ),
    );
  }

  Future<void> _open(String url) async {
    final messenger = ScaffoldMessenger.of(context);
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      opened = false;
    }
    if (!opened && mounted) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Не удалось открыть ссылку')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return LinkTile(
      title: 'Проверить обновления',
      subtitle: _checking
          ? 'Проверяю GitHub…'
          : 'Установлена версия $kAppVersion',
      leading: const SoftIcon(
        Icons.system_update_alt_rounded,
        color: Color(0xFFB8A4FF),
        size: 38,
      ),
      onTap: _checking ? null : _check,
    );
  }
}
