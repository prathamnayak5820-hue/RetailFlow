import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Shared visual design tokens and subtle SaaS helpers for RetailFlow.
abstract final class AppTokens {
  // Core brand palette (deep navy + indigo)
  static const Color navyDeep = Color(0xFF0F1A3D);
  static const Color navy = Color(0xFF172554);
  static const Color navyLight = Color(0xFF233876);
  static const Color indigo = Color(0xFF4F46E5);
  static const Color indigoMuted = Color(0xFF6366F1);
  static const Color indigoSoft = Color(0xFFEEF0FF);
  static const Color indigoTint = Color(0xFFE6E9FF);
  static const Color indigoBorder = Color(0xFFD5DBFA);

  // Neutral surfaces & lines
  static const Color background = Color(0xFFF6F8FC);
  static const Color surface = Colors.white;
  static const Color surfaceSubtle = Color(0xFFF8FAFD);
  static const Color surfaceMuted = Color(0xFFF1F4F9);
  static const Color border = Color(0xFFE4E9F2);
  static const Color divider = Color(0xFFEFF2F7);

  // Ink / typography colors (WCAG AA on white & background)
  static const Color inkPrimary = Color(0xFF141E33);
  static const Color inkSecondary = Color(0xFF465268);
  static const Color inkMuted = Color(0xFF5B667A);
  static const Color inkSubtle = Color(0xFF68758B);

  // Semantic accents
  static const Color success = Color(0xFF16865A);
  static const Color successSoft = Color(0xFFECFDF3);
  static const Color successChip = Color(0xFFDDF6E8);
  static const Color warning = Color(0xFFB45309);
  static const Color warningSoft = Color(0xFFFFF7E8);
  static const Color warningBorder = Color(0xFFF5D59B);
  static const Color error = Color(0xFFB42318);
  static const Color errorSoft = Color(0xFFFFF1F0);
  static const Color errorChip = Color(0xFFFFE4E1);
  static const Color info = Color(0xFF2563EB);
  static const Color infoSoft = Color(0xFFEFF6FF);

  // Corner radii
  static const double radiusSm = 10;
  static const double radiusMd = 14;
  static const double radiusLg = 18;
  static const double radiusXl = 20;

  // Consistent horizontal page padding
  static const double pagePadding = 16;

  // Subtle shadows
  static List<BoxShadow> get cardShadow => [
    BoxShadow(
      color: navyDeep.withValues(alpha: 0.035),
      blurRadius: 12,
      offset: const Offset(0, 3),
    ),
  ];

  static List<BoxShadow> get heroShadow => [
    BoxShadow(
      color: navyDeep.withValues(alpha: 0.18),
      blurRadius: 22,
      offset: const Offset(0, 10),
    ),
  ];

  static List<BoxShadow> get barShadow => [
    BoxShadow(
      color: navyDeep.withValues(alpha: 0.06),
      blurRadius: 14,
      offset: const Offset(0, -3),
    ),
  ];

  // Signature deep navy -> indigo gradient for hero panels
  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [navyDeep, navy, Color(0xFF2A2E7A)],
    stops: [0.0, 0.55, 1.0],
  );

  // Standard bordered white surface card decoration
  static BoxDecoration surfaceCard({
    double radius = radiusLg,
    Color color = surface,
    Color borderColor = border,
    bool elevated = true,
  }) => BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: borderColor),
    boxShadow: elevated ? cardShadow : null,
  );

  // Hero card decoration
  static BoxDecoration heroCard({double radius = radiusXl}) => BoxDecoration(
    gradient: heroGradient,
    borderRadius: BorderRadius.circular(radius),
    boxShadow: heroShadow,
  );

  // Tabular figures helper for crisp numerical alignment
  static const List<FontFeature> tabularFigures = [
    FontFeature.tabularFigures(),
  ];
}

/// Compact section header with optional trailing label or action.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: AppTokens.inkPrimary,
                  letterSpacing: -0.2,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTokens.inkMuted,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ],
    );
  }
}

/// Compact subtle pill badge used for status, counts, and scopes.
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    this.icon,
    this.foreground = AppTokens.navy,
    this.background = AppTokens.indigoSoft,
    this.borderColor,
  });

  final String label;
  final IconData? icon;
  final Color foreground;
  final Color background;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(99),
        border: borderColor == null ? null : Border.all(color: borderColor!),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12.5, color: foreground),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: foreground,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shared subtle motion constants respecting reduced-motion preferences.
abstract final class AppMotion {
  static const Duration fast = Duration(milliseconds: 140);
  static const Duration normal = Duration(milliseconds: 210);
  static const Duration chart = Duration(milliseconds: 360);
  static const Curve curve = Curves.easeOutCubic;

  static Duration resolve(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
}

/// Consistent, non-blocking tactile and snackbar feedback helpers.
abstract final class AppFeedback {
  static void tap() => HapticFeedback.selectionClick();
  static void confirm() => HapticFeedback.lightImpact();

  static void showSuccess(
    BuildContext context,
    String message, {
    SnackBarAction? action,
  }) => _show(
    context,
    message: message,
    icon: Icons.check_circle_rounded,
    background: AppTokens.success,
    action: action,
  );

  static void showError(BuildContext context, String message) => _show(
    context,
    message: message,
    icon: Icons.error_outline_rounded,
    background: AppTokens.error,
  );

  static void _show(
    BuildContext context, {
    required String message,
    required IconData icon,
    required Color background,
    SnackBarAction? action,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        backgroundColor: background,
        behavior: SnackBarBehavior.floating,
        action: action,
        content: Row(
          children: [
            Icon(icon, size: 18, color: Colors.white),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                message,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Subtle fade + slide route transition honoring reduced-motion settings.
Route<T> buildSmoothRoute<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  if (MediaQuery.disableAnimationsOf(context)) {
    return MaterialPageRoute<T>(builder: builder);
  }
  return PageRouteBuilder<T>(
    transitionDuration: AppMotion.normal,
    reverseTransitionDuration: AppMotion.fast,
    pageBuilder: (routeContext, _, _) => builder(routeContext),
    transitionsBuilder: (_, animation, _, child) {
      final curved = CurvedAnimation(parent: animation, curve: AppMotion.curve);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.03),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// Subtle scale + fade dialog transition honoring reduced-motion settings.
Future<T?> showSmoothDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  if (MediaQuery.disableAnimationsOf(context)) {
    return showDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      builder: builder,
    );
  }
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black54,
    transitionDuration: AppMotion.normal,
    pageBuilder: (dialogContext, _, _) => builder(dialogContext),
    transitionBuilder: (_, animation, _, child) {
      final curved = CurvedAnimation(parent: animation, curve: AppMotion.curve);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.95, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}
