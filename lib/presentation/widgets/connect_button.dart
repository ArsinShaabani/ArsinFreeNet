import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_theme.dart';
import '../../models/traffic_stats.dart';

class ConnectButton extends StatefulWidget {
  final VpnConnectionState state;
  final VoidCallback onPressed;
  final double size;
  final bool reduceAnimations;

  const ConnectButton({
    super.key,
    required this.state,
    required this.onPressed,
    this.size = 168,
    this.reduceAnimations = false,
  });

  @override
  State<ConnectButton> createState() => _ConnectButtonState();
}

class _ConnectButtonState extends State<ConnectButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    _syncPulse();
  }

  @override
  void didUpdateWidget(covariant ConnectButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncPulse();
  }

  void _syncPulse() {
    final shouldPulse = !widget.reduceAnimations &&
        (widget.state == VpnConnectionState.connected ||
            widget.state == VpnConnectionState.connecting ||
            widget.state == VpnConnectionState.disconnecting);
    if (shouldPulse) {
      if (!_pulseController.isAnimating) {
        _pulseController.repeat();
      }
    } else {
      if (_pulseController.isAnimating) {
        _pulseController.stop();
        _pulseController.reset();
      }
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isConnected = widget.state == VpnConnectionState.connected;
    final isBusy = widget.state == VpnConnectionState.connecting ||
        widget.state == VpnConnectionState.disconnecting;
    final isError = widget.state == VpnConnectionState.error;

    final List<Color> gradientColors;
    final Color glowColor;
    if (isConnected) {
      gradientColors = const [Color(0xFF059669), AppTheme.connectedEmerald];
      glowColor = AppTheme.connectedEmerald;
    } else if (isBusy) {
      gradientColors = const [Color(0xFFD97706), AppTheme.warningAmber];
      glowColor = AppTheme.warningAmber;
    } else if (isError) {
      gradientColors = const [Color(0xFFB91C1C), AppTheme.dangerRose];
      glowColor = AppTheme.dangerRose;
    } else {
      gradientColors = const [Color(0xFF3F4FE0), AppTheme.primaryIndigo];
      glowColor = AppTheme.primaryIndigo;
    }

    return FocusableActionDetector(
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.select): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
      },
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onPressed();
            return null;
          },
        ),
      },
      onShowFocusHighlight: (v) => setState(() => _focused = v),
      child: GestureDetector(
        onTap: widget.onPressed,
        child: SizedBox(
          width: widget.size + 44,
          height: widget.size + 44,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if ((isBusy || isConnected) && !widget.reduceAnimations)
                AnimatedBuilder(
                  animation: _pulseController,
                  builder: (context, _) {
                    final t = _pulseController.value;
                    final scale = 0.92 + (t * 0.34);
                    final alpha = (1.0 - t) * (isBusy ? 0.45 : 0.25);
                    return Transform.scale(
                      scale: scale,
                      child: Container(
                        width: widget.size,
                        height: widget.size,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: glowColor.withValues(alpha: alpha),
                            width: 3,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: gradientColors,
                  ),
                  border: Border.all(
                    color: _focused
                        ? AppTheme.accentCyan
                        : Colors.white.withValues(alpha: 0.2),
                    width: _focused ? 4.0 : 2.0,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: glowColor.withValues(alpha: isConnected ? 0.5 : 0.35),
                      blurRadius: isConnected ? 34 : 24,
                      spreadRadius: isConnected ? 4 : 1,
                    ),
                  ],
                ),
                child: Center(
                  child: isBusy
                      ? SizedBox(
                          width: widget.size * 0.34,
                          height: widget.size * 0.34,
                          child: const CircularProgressIndicator(
                            strokeWidth: 4,
                            color: Colors.white,
                          ),
                        )
                      : Icon(
                          isConnected
                              ? Icons.shield_rounded
                              : Icons.power_settings_new_rounded,
                          size: widget.size * 0.42,
                          color: Colors.white,
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
