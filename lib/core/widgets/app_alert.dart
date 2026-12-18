import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Konteks alert untuk menentukan warna & ikon.
enum AppAlertType {
  success,
  warning,
  error,
  info,
}

/// Alert modern terpusat dengan ikon warna konteks, border radius 16-20,
/// animasi scale+fade, dan hierarki tipografi tegas.
class AppAlert extends StatefulWidget {
  final AppAlertType type;
  final String title;
  final String? message;
  final String? confirmLabel;
  final String? cancelLabel;
  final VoidCallback? onConfirm;
  final VoidCallback? onCancel;
  final bool showActions;

  const AppAlert({
    super.key,
    required this.type,
    required this.title,
    this.message,
    this.confirmLabel,
    this.cancelLabel,
    this.onConfirm,
    this.onCancel,
    this.showActions = true,
  });

  /// Tampilkan alert dan return true/result sesuai aksi.
  static Future<bool?> show({
    required BuildContext context,
    required AppAlertType type,
    required String title,
    String? message,
    String? confirmLabel = 'Mengerti',
    String? cancelLabel,
    bool showActions = true,
  }) {
    return showGeneralDialog<bool>(
      context: context,
      barrierDismissible: !showActions,
      barrierLabel: 'Alert Dialog',
      barrierColor: const Color(0xFF0F172A).withValues(alpha: 0.5),
      transitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (ctx, _, _) => AppAlert(
        type: type,
        title: title,
        message: message,
        confirmLabel: confirmLabel ?? 'Mengerti',
        cancelLabel: cancelLabel,
        showActions: showActions,
      ),
      transitionBuilder: (ctx, anim, _, child) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.88, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  @override
  State<AppAlert> createState() => _AppAlertState();
}

class _AppAlertState extends State<AppAlert> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scaleAnim;
  late final Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _scaleAnim = Tween<double>(begin: 0.88, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic),
    );
    _fadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeOut),
    );
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Color get _accentColor {
    switch (widget.type) {
      case AppAlertType.success:
        return AppTheme.success;
      case AppAlertType.warning:
        return AppTheme.accent;
      case AppAlertType.error:
        return AppTheme.danger;
      case AppAlertType.info:
        return AppTheme.primary;
    }
  }

  IconData get _icon {
    switch (widget.type) {
      case AppAlertType.success:
        return Icons.check_circle_rounded;
      case AppAlertType.warning:
        return Icons.warning_amber_rounded;
      case AppAlertType.error:
        return Icons.error_rounded;
      case AppAlertType.info:
        return Icons.info_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ScaleTransition(
          scale: _scaleAnim,
          child: FadeTransition(
            opacity: _fadeAnim,
            child: Material(
              color: Colors.transparent,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.14),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Ikon konteks
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: _accentColor.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(_icon, color: _accentColor, size: 32),
                      ),
                      const SizedBox(height: 16),

                      // Judul
                      Text(
                        widget.title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      if (widget.message != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          widget.message!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: AppTheme.textSecondary,
                            height: 1.4,
                          ),
                        ),
                      ],
                      if (widget.showActions) ...[
                        const SizedBox(height: 22),
                        Row(
                          children: [
                            if (widget.cancelLabel != null) ...[
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () {
                                    if (widget.onCancel != null) {
                                      widget.onCancel!();
                                    } else {
                                      Navigator.pop(context, false);
                                    }
                                  },
                                  child: Text(widget.cancelLabel!),
                                ),
                              ),
                              const SizedBox(width: 12),
                            ],
                            if (widget.confirmLabel != null)
                              Expanded(
                                flex: widget.cancelLabel == null ? 1 : 1,
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: _accentColor,
                                    foregroundColor: Colors.white,
                                  ),
                                  onPressed: () {
                                    if (widget.onConfirm != null) {
                                      widget.onConfirm!();
                                    } else {
                                      Navigator.pop(context, true);
                                    }
                                  },
                                  child: Text(widget.confirmLabel!),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
