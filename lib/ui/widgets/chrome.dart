import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'glass_card.dart';

class ScreenHeader extends StatelessWidget {
  const ScreenHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.showFlake = false,
  });

  final String title;
  final String subtitle;
  final Widget? trailing;
  final bool showFlake;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: inter(
                  size: 26,
                  weight: FontWeight.w600,
                  height: 1.1,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                subtitle,
                style: inter(
                  size: 12.5,
                  height: 1.4,
                  color: kTextMuted,
                ),
              ),
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ],
    );
  }
}

class NavDock extends StatelessWidget {
  const NavDock({
    super.key,
    required this.index,
    required this.onSelect,
  });

  final int index;
  final ValueChanged<int> onSelect;

  static const _items = [
    (Icons.grid_view_rounded, 'Пары'),
    (Icons.auto_graph_rounded, 'Обзор'),
    (Icons.route_rounded, 'Дорога'),
    (Icons.tune_rounded, 'Настройки'),
    (Icons.widgets_rounded, 'Виджет'),
  ];

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Container(
      padding: EdgeInsets.only(bottom: bottomInset + 6),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            const Color(0xFF040A11).withValues(alpha: 0.82),
          ],
          stops: const [0, 0.55],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: GlassCard(
          radius: 24,
          blur: 20,
          backdrop: true,
          strong: true,
          borderOpacity: 0.12,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Row(
            children: [
              for (var item = 0; item < _items.length; item++)
                Expanded(
                  child: _DockItem(
                    icon: _items[item].$1,
                    label: _items[item].$2,
                    active: item == index,
                    accent: accent,
                    onTap: () => onSelect(item),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DockItem extends StatelessWidget {
  const _DockItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: active,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: active
                ? accent.withValues(alpha: 0.13)
                : Colors.transparent,
            border: Border.all(
              color: active
                  ? accent.withValues(alpha: 0.18)
                  : Colors.transparent,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 22,
                color: active ? accent : kTextMuted,
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
                style: inter(
                  size: 8.7,
                  weight: active ? FontWeight.w600 : FontWeight.w500,
                  letterSpacing: 0.1,
                  color: active ? accent : kTextMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Небольшая стеклянная кнопка-иконка в шапке.
class HeaderButton extends StatelessWidget {
  const HeaderButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final button = GlassCard(
      radius: 15,
      padding: const EdgeInsets.all(11),
      blur: 12,
      onTap: onTap,
      child: Icon(icon, size: 19, color: kTextSecondary),
    );
    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}

class AccentPill extends StatelessWidget {
  const AccentPill({
    super.key,
    required this.text,
    this.icon,
    this.color,
  });

  final String text;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tone = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: tone.withValues(alpha: 0.12),
        border: Border.all(color: tone.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: tone),
            const SizedBox(width: 5),
          ],
          Text(
            text,
            style: inter(
              size: 10.5,
              weight: FontWeight.w600,
              color: tone,
            ),
          ),
        ],
      ),
    );
  }
}

/// Выводит снежинку-акцент в правом верхнем углу контента.
class FlakeHint extends StatelessWidget {
  const FlakeHint({super.key, this.size = 26});

  final double size;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Icon(
      Icons.ac_unit_rounded,
      size: size,
      color: accent.withValues(alpha: 0.38),
    );
  }
}
