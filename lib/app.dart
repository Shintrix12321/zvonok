import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'models/schedule.dart';
import 'state/app_state.dart';
import 'theme/app_theme.dart';
import 'ui/screens/overview_screen.dart';
import 'ui/screens/road_screen.dart';
import 'ui/screens/schedule_screen.dart';
import 'ui/screens/settings_screen.dart';
import 'ui/screens/widget_settings_screen.dart';
import 'ui/widgets/aurora_background.dart';
import 'ui/widgets/chrome.dart';
import 'ui/widgets/glass_card.dart';

class ZvonokApp extends StatelessWidget {
  const ZvonokApp({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      notifier: state,
      child: ValueListenableBuilder<AppearanceSettings>(
        valueListenable: state.appearanceNotifier,
        builder: (context, appearance, _) {
          final accent = AppTheme.accentFor(appearance);
          return LookScope(
            appearance: appearance,
            child: MaterialApp(
              title: 'Звонок',
              debugShowCheckedModeBanner: false,
              theme: AppTheme.build(accent: accent),
              builder: (context, child) {
                return MediaQuery.withClampedTextScaling(
                  minScaleFactor: 0.9,
                  maxScaleFactor: 1.1,
                  child: AnnotatedRegion<SystemUiOverlayStyle>(
                    value: const SystemUiOverlayStyle(
                      statusBarColor: Colors.transparent,
                      statusBarIconBrightness: Brightness.light,
                      statusBarBrightness: Brightness.dark,
                      systemNavigationBarColor: Colors.transparent,
                      systemNavigationBarIconBrightness: Brightness.light,
                    ),
                    child: child ?? const SizedBox.shrink(),
                  ),
                );
              },
              home: const AppShell(),
            ),
          );
        },
      ),
    );
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({
    super.key,
    required AppState notifier,
    required super.child,
  }) : super(notifier: notifier);

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope не найден в дереве виджетов');
    return scope!.notifier!;
  }
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  int _index = _initialIndex();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(AppScope.of(context).refreshSchedule());
    }
  }

  static int _initialIndex() {
    final raw = Uri.base.queryParameters['tab'];
    final parsed = int.tryParse(raw ?? '');
    return (parsed ?? 0).clamp(0, 4);
  }

  void _goTo(int index) {
    if (_index == index) return;
    setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final palette = AppTheme.paletteFor(state.appearance);
    return AuroraBackground(
      palette: palette,
      animate: state.appearance.animations,
      snow: state.appearance.snow,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: true,
        body: SafeArea(
          bottom: false,
          minimum: EdgeInsets.only(top: kIsWeb ? 56 : 6),
          child: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: FadeIndexedStack(
              index: _index,
              animate: state.appearance.animations,
              children: [
                ScheduleScreen(onOpenWidget: () => _goTo(4)),
                OverviewScreen(onAddLesson: () => _goTo(3)),
                const RoadScreen(),
                SettingsScreen(onOpenWidget: () => _goTo(4)),
                const WidgetSettingsScreen(embedded: true),
              ],
            ),
          ),
        ),
        bottomNavigationBar: NavDock(index: _index, onSelect: _goTo),
      ),
    );
  }
}

/// Аналог [IndexedStack], но с плавным затуханием при переключении вкладок.
///
/// Все экраны остаются живыми (сохраняется прокрутка и введённый текст),
/// а невидимые не рисуются и не тикают — это важно для слабых телефонов.
class FadeIndexedStack extends StatelessWidget {
  const FadeIndexedStack({
    super.key,
    required this.index,
    required this.children,
    this.animate = true,
  });

  final int index;
  final List<Widget> children;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final duration = animate
        ? const Duration(milliseconds: 260)
        : Duration.zero;
    return Stack(
      fit: StackFit.expand,
      children: [
        for (var item = 0; item < children.length; item++)
          IgnorePointer(
            ignoring: item != index,
            child: ExcludeSemantics(
              excluding: item != index,
              child: AnimatedOpacity(
                opacity: item == index ? 1 : 0,
                duration: duration,
                curve: Curves.easeOutCubic,
                child: TickerMode(
                  enabled: item == index,
                  child: RepaintBoundary(child: children[item]),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Каркас для вложенных страниц: тот же фон, кнопка «назад» и заголовок.
class SubPage extends StatelessWidget {
  const SubPage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final palette = AppTheme.paletteFor(state.appearance);
    return AuroraBackground(
      palette: palette,
      animate: state.appearance.animations,
      snow: state.appearance.snow,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          minimum: EdgeInsets.only(top: kIsWeb ? 56 : 6),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
                child: Row(
                  children: [
                    HeaderButton(
                      icon: Icons.arrow_back_ios_new_rounded,
                      onTap: () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: inter(
                              size: 22,
                              weight: FontWeight.w600,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: inter(size: 11.5, color: kTextMuted),
                          ),
                        ],
                      ),
                    ),
                    if (trailing != null) trailing!,
                  ],
                ),
              ),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }
}

/// Полупрозрачная плашка с настройкой и переключателем.
class ToggleTile extends StatelessWidget {
  const ToggleTile({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
    this.leading,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return GlassCard(
      radius: 20,
      padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
      child: Row(
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 12)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: inter(size: 14, weight: FontWeight.w500),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    style: inter(size: 11.5, height: 1.35, color: kTextMuted),
                  ),
                ],
              ],
            ),
          ),
          Switch.adaptive(
            value: value,
            onChanged: onChanged,
            activeTrackColor: accent.withValues(alpha: 0.55),
            activeThumbColor: Colors.white,
            inactiveTrackColor: Colors.white.withValues(alpha: 0.10),
            inactiveThumbColor: const Color(0xFF9AB0BB),
          ),
        ],
      ),
    );
  }
}

/// Строка-ссылка для экрана настроек.
class LinkTile extends StatelessWidget {
  const LinkTile({
    super.key,
    required this.title,
    required this.subtitle,
    this.leading,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final Widget? leading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      radius: 20,
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 12)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: inter(size: 14.5, weight: FontWeight.w500),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: inter(size: 11.5, height: 1.35, color: kTextMuted),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: kTextMuted,
            ),
          ],
        ),
      ),
    );
  }
}
