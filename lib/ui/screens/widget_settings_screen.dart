import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app.dart';
import '../../models/schedule.dart';
import '../../services/widget_service.dart';
import '../../theme/app_theme.dart';
import '../widgets/chrome.dart';
import '../widgets/glass_card.dart';
import '../widgets/widget_preview.dart';

class WidgetSettingsScreen extends StatefulWidget {
  const WidgetSettingsScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  State<WidgetSettingsScreen> createState() => _WidgetSettingsScreenState();
}

class _WidgetSettingsScreenState extends State<WidgetSettingsScreen> {
  late WidgetSettings _draft;
  late TextEditingController _hex;
  bool _loaded = false;
  bool _pinBusy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _draft = AppScope.of(context).widgetSettings;
    _hex = TextEditingController(text: Color(_draft.accent).hex);
    _loaded = true;
  }

  @override
  void dispose() {
    if (_loaded) _hex.dispose();
    super.dispose();
  }

  void _update(WidgetSettings value) {
    setState(() {
      _draft = value;
      _hex.text = Color(value.accent).hex;
    });
  }

  Future<void> _save() async {
    await AppScope.of(context).setWidgetSettings(_draft);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Виджет сохранён и обновлён на главном экране'),
      ),
    );
  }

  Future<void> _pin() async {
    setState(() => _pinBusy = true);
    final result = await WidgetService.requestPin();
    if (!mounted) return;
    setState(() => _pinBusy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result
              ? 'Выбери «Добавить» в системном окне'
              : 'Удерживай пустое место на главном экране → Виджеты → '
                    'Звонок',
        ),
      ),
    );
  }

  /// На iPhone готового APK нет, поэтому кнопка открывает PDF-инструкцию.
  static const String _iosGuideUrl =
      'https://drive.google.com/file/d/1M7_EZOMKs5X6yKzZNI6MV-CRNFLImwCu/'
      'view?usp=drivesdk';

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  bool get _isIOS => defaultTargetPlatform == TargetPlatform.iOS;

  Future<void> _addToHome() async {
    if (_isAndroid) {
      await _pin();
      return;
    }
    if (_isIOS) {
      await _openIosGuide();
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Виджет добавляется в приложении на Android или iPhone'),
      ),
    );
  }

  Future<void> _openIosGuide() async {
    final messenger = ScaffoldMessenger.of(context);
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse(_iosGuideUrl),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      opened = false;
    }
    if (!opened) {
      await Clipboard.setData(const ClipboardData(text: _iosGuideUrl));
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Не удалось открыть PDF. Ссылка скопирована'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final accent = Theme.of(context).colorScheme.primary;

    final content = ListView(
      padding: EdgeInsets.fromLTRB(18, 16, 18, widget.embedded ? 130 : 30),
      children: [
        if (widget.embedded)
          Entrance(
            index: 0,
            child: ScreenHeader(
              title: 'Виджет',
              subtitle: 'Что показывать на главном экране',
              trailing: FlakeHint(),
            ),
          )
        else
          const SizedBox.shrink(),
        if (widget.embedded) const SizedBox(height: 18),
        Entrance(
          index: 1,
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'ПРЕДПРОСМОТР',
                      style: inter(
                        size: 9.5,
                        weight: FontWeight.w600,
                        letterSpacing: 1.6,
                        color: kTextMuted,
                      ),
                    ),
                  ),
                  AccentPill(
                    text: 'обновляется',
                    icon: Icons.bolt_rounded,
                    color: accent,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              WidgetPreview(
                schedule: state.schedule,
                settings: _draft,
                now: state.now,
                appearance: state.appearance,
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        const SectionLabel('Цвет виджета'),
        Entrance(
          index: 2,
          child: GlassCard(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final preset in const [
                      Color(0xFFD49A35),
                      Color(0xFF6EA8E8),
                      Color(0xFF9B87E0),
                      Color(0xFF5FBFAD),
                      Color(0xFF8E9BA6),
                      Color(0xFFD888A6),
                    ])
                      GestureDetector(
                        onTap: () =>
                            _update(_draft.copyWith(accent: preset.toARGB32())),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: preset,
                            border: Border.all(
                              color: _draft.accent == preset.toARGB32()
                                  ? Colors.white
                                  : Colors.white.withValues(alpha: 0.15),
                              width: _draft.accent == preset.toARGB32() ? 2 : 1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: preset.withValues(alpha: 0.35),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Center(
                  child: _HueWheel(
                    color: Color(_draft.accent),
                    onChanged: (color) =>
                        _update(_draft.copyWith(accent: color.toARGB32())),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _hex,
                        textCapitalization: TextCapitalization.characters,
                        style: inter(size: 14, weight: FontWeight.w600),
                        decoration: const InputDecoration(
                          labelText: 'HEX',
                          hintText: '#D49A35',
                          isDense: true,
                        ),
                        onSubmitted: _applyHex,
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 52,
                      child: FilledButton(
                        onPressed: () => _applyHex(_hex.text),
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.10),
                          foregroundColor: kTextPrimary,
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: const Text('Применить'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        const SectionLabel('Эффект фона'),
        ToggleTile(
          title: 'Жидкое стекло',
          subtitle: 'Полупрозрачная панель «Сейчас / Дальше»',
          value: _draft.liquidGlass,
          onChanged: (value) => _update(_draft.copyWith(liquidGlass: value)),
          leading: const SoftIcon(
            Icons.blur_on_rounded,
            color: Color(0xFF8FB9FF),
          ),
        ),
        const SizedBox(height: 20),
        const SectionLabel('Элементы виджета'),
        ToggleTile(
          title: 'Блок «Сейчас / Дальше»',
          subtitle: 'Статус пары и следующее занятие',
          value: _draft.showNowNext,
          onChanged: (value) => _update(_draft.copyWith(showNowNext: value)),
        ),
        const SizedBox(height: 8),
        ToggleTile(
          title: 'Дата и день недели',
          subtitle: 'Строка «Ср · 9 дек.» под заголовком',
          value: _draft.showDate,
          onChanged: (value) => _update(_draft.copyWith(showDate: value)),
        ),
        const SizedBox(height: 8),
        ToggleTile(
          title: 'Точки недели',
          subtitle: 'Семь отметок внизу панели',
          value: _draft.showWeekDots,
          onChanged: (value) => _update(_draft.copyWith(showWeekDots: value)),
        ),
        const SizedBox(height: 20),
        const SectionLabel('Размер текста'),
        GlassCard(
          padding: const EdgeInsets.all(6),
          radius: 20,
          child: Row(
            children: [
              for (var size = 0; size < 3; size++)
                Expanded(
                  child: GestureDetector(
                    onTap: () => _update(_draft.copyWith(textSize: size)),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(15),
                        color: _draft.textSize == size
                            ? accent.withValues(alpha: 0.16)
                            : Colors.transparent,
                        border: Border.all(
                          color: _draft.textSize == size
                              ? accent.withValues(alpha: 0.35)
                              : Colors.transparent,
                        ),
                      ),
                      child: Text(
                        const ['Маленький', 'Обычный', 'Крупный'][size],
                        style: inter(
                          size: 11.5,
                          weight: _draft.textSize == size
                              ? FontWeight.w600
                              : FontWeight.w400,
                          color: _draft.textSize == size
                              ? accent
                              : kTextSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Entrance(
          index: 3,
          child: GlassCard(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const SoftIcon(
                      Icons.touch_app_rounded,
                      color: Color(0xFFE8B45A),
                      size: 32,
                      iconSize: 16,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'ДОБАВИТЬ ВИДЖЕТ',
                      style: inter(
                        size: 9.5,
                        weight: FontWeight.w600,
                        letterSpacing: 1.5,
                        color: kTextMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_isAndroid)
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _pinBusy ? null : _addToHome,
                      icon: const Icon(
                        Icons.add_to_home_screen_rounded,
                        size: 18,
                      ),
                      label: const Text('Добавить на главный экран'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 46),
                        backgroundColor: Colors.white.withValues(alpha: 0.10),
                        foregroundColor: kTextPrimary,
                      ),
                    ),
                  )
                else if (_isIOS) ...[
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _addToHome,
                      icon: const Icon(
                        Icons.add_to_home_screen_rounded,
                        size: 18,
                      ),
                      label: const Text('Добавить на главный экран'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 46),
                        backgroundColor: Colors.white.withValues(alpha: 0.10),
                        foregroundColor: kTextPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'На iPhone откроется PDF-инструкция по установке виджета.',
                    style: inter(size: 11, height: 1.45, color: kTextMuted),
                  ),
                ] else
                  Text(
                    'Виджет добавляется в приложении на Android или iPhone.',
                    style: inter(size: 11.5, height: 1.5, color: kTextMuted),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            TextButton(
              onPressed: () {
                final defaults = const WidgetSettings();
                _update(defaults);
              },
              child: const Text('Сбросить'),
            ),
            const Spacer(),
            TextButton(
              onPressed: () => _update(state.widgetSettings),
              child: const Text('Отмена'),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _save,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 46),
                padding: const EdgeInsets.symmetric(horizontal: 22),
              ),
              child: const Text('Сохранить'),
            ),
          ],
        ),
      ],
    );

    if (!widget.embedded) {
      return SubPage(
        title: 'Настройка виджета',
        subtitle: 'Цвет, стекло и размер текста',
        child: content,
      );
    }
    return content;
  }

  void _applyHex(String raw) {
    final parsed = colorFromHex(raw, fallback: Color(_draft.accent));
    _update(_draft.copyWith(accent: parsed.toARGB32()));
    FocusScope.of(context).unfocus();
  }
}

class _HueWheel extends StatefulWidget {
  const _HueWheel({required this.color, required this.onChanged});

  final Color color;
  final ValueChanged<Color> onChanged;

  @override
  State<_HueWheel> createState() => _HueWheelState();
}

class _HueWheelState extends State<_HueWheel> {
  void _handle(Offset local, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final delta = local - center;
    if (delta.distance < 26) return;
    var hue = math.atan2(delta.dy, delta.dx) * 180 / math.pi;
    if (hue < 0) hue += 360;
    final hsv = HSVColor.fromColor(widget.color);
    widget.onChanged(
      hsv
          .withHue(hue)
          .withSaturation(hsv.saturation < 0.35 ? 0.62 : hsv.saturation)
          .withValue(hsv.value < 0.45 ? 0.78 : hsv.value)
          .toColor(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const size = 178.0;
        return GestureDetector(
          onPanDown: (details) =>
              _handle(details.localPosition, const Size(size, size)),
          onPanUpdate: (details) =>
              _handle(details.localPosition, const Size(size, size)),
          child: SizedBox(
            width: size,
            height: size,
            child: CustomPaint(painter: _HueWheelPainter(widget.color)),
          ),
        );
      },
    );
  }
}

class _HueWheelPainter extends CustomPainter {
  _HueWheelPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outer = size.width / 2 - 8;
    final ringWidth = 20.0;

    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = ringWidth
      ..shader = SweepGradient(
        colors: const [
          Color(0xFFFF3B30),
          Color(0xFFFFCC00),
          Color(0xFF34C759),
          Color(0xFF32ADE6),
          Color(0xFF007AFF),
          Color(0xFFAF52DE),
          Color(0xFFFF2D55),
          Color(0xFFFF3B30),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: outer));
    canvas.drawCircle(center, outer, ring);

    canvas.drawCircle(
      center,
      outer - ringWidth / 2 - 2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.16),
    );

    final inner = outer - ringWidth - 8;
    canvas.drawCircle(
      center,
      inner,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Color.lerp(color, Colors.white, 0.25)!,
            color,
            Color.lerp(color, Colors.black, 0.35)!,
          ],
          stops: const [0, 0.55, 1],
        ).createShader(Rect.fromCircle(center: center, radius: inner)),
    );
    canvas.drawCircle(
      center,
      inner,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.black.withValues(alpha: 0.32),
    );

    final hue = HSVColor.fromColor(color).hue;
    final angle = hue * math.pi / 180;
    final thumb =
        center +
        Offset(math.cos(angle), math.sin(angle)) * (outer - ringWidth / 2);
    canvas.drawCircle(
      thumb,
      11,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Colors.white,
    );
    canvas.drawCircle(thumb, 11, Paint()..color = color);
    canvas.drawCircle(
      thumb,
      13.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.black.withValues(alpha: 0.28),
    );
  }

  @override
  bool shouldRepaint(covariant _HueWheelPainter oldDelegate) =>
      oldDelegate.color != color;
}
