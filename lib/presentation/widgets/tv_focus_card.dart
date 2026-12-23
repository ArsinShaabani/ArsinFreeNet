import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_theme.dart';

/// Accessible card that works seamlessly with touch, mouse hover,
/// and Android TV D-Pad remote focus (glowing outline + Enter/Select trigger).
class TvFocusCard extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final BorderRadius borderRadius;
  final bool selected;
  final Color? selectedBorderColor;
  final bool autofocus;

  const TvFocusCard({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.padding = const EdgeInsets.all(14),
    this.color,
    this.borderRadius = const BorderRadius.all(Radius.circular(18)),
    this.selected = false,
    this.selectedBorderColor,
    this.autofocus = false,
  });

  @override
  State<TvFocusCard> createState() => _TvFocusCardState();
}

class _TvFocusCardState extends State<TvFocusCard> {
  bool _focused = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cardColor = widget.color ?? theme.cardTheme.color ?? theme.colorScheme.surface;
    final accent = widget.selectedBorderColor ?? AppTheme.primaryIndigo;

    Color borderColor;
    double borderWidth = 1.0;
    if (_focused) {
      borderColor = AppTheme.accentCyan;
      borderWidth = 2.4;
    } else if (widget.selected) {
      borderColor = accent;
      borderWidth = 1.6;
    } else if (_hovered) {
      borderColor = Colors.white.withValues(alpha: 0.22);
    } else {
      borderColor = theme.brightness == Brightness.dark
          ? Colors.white.withValues(alpha: 0.08)
          : Colors.black.withValues(alpha: 0.08);
    }

    return FocusableActionDetector(
      enabled: widget.onTap != null,
      autofocus: widget.autofocus,
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.select): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.gameButtonA): ActivateIntent(),
      },
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onTap?.call();
            return null;
          },
        ),
      },
      onShowFocusHighlight: (v) => setState(() => _focused = v),
      onShowHoverHighlight: (v) => setState(() => _hovered = v),
      child: AnimatedScale(
        scale: _focused ? 1.015 : 1.0,
        duration: const Duration(milliseconds: 140),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: widget.borderRadius,
            border: Border.all(color: borderColor, width: borderWidth),
            boxShadow: _focused
                ? [
                    BoxShadow(
                      color: AppTheme.accentCyan.withValues(alpha: 0.28),
                      blurRadius: 16,
                      spreadRadius: 1,
                    ),
                  ]
                : null,
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: widget.borderRadius,
            child: InkWell(
              onTap: widget.onTap,
              onLongPress: widget.onLongPress,
              borderRadius: widget.borderRadius,
              child: Padding(
                padding: widget.padding,
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
