import 'package:material_ui/material_ui.dart';

import 'navigation/main_navigation.dart';
import 'theme/app_tokens.dart';

void main() => runApp(const RetailFlowApp());

class RetailFlowApp extends StatelessWidget {
  const RetailFlowApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'RetailFlow',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme:
            ColorScheme.fromSeed(
              seedColor: AppTokens.indigo,
              brightness: Brightness.light,
            ).copyWith(
              primary: AppTokens.navy,
              onPrimary: Colors.white,
              secondary: AppTokens.indigo,
              onSecondary: Colors.white,
              surface: AppTokens.surface,
              error: AppTokens.error,
            ),
        scaffoldBackgroundColor: AppTokens.background,
        visualDensity: VisualDensity.adaptivePlatformDensity,
        textTheme: const TextTheme(
          headlineSmall: TextStyle(
            color: AppTokens.inkPrimary,
            fontSize: 22,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            height: 1.2,
          ),
          titleLarge: TextStyle(
            color: AppTokens.inkPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.2,
            height: 1.25,
          ),
          titleMedium: TextStyle(
            color: AppTokens.inkPrimary,
            fontSize: 15,
            fontWeight: FontWeight.w700,
            height: 1.3,
          ),
          bodyMedium: TextStyle(
            color: AppTokens.inkSecondary,
            fontSize: 13.5,
            height: 1.45,
          ),
          bodySmall: TextStyle(
            color: AppTokens.inkMuted,
            fontSize: 12,
            height: 1.4,
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: AppTokens.surface,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 14,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            borderSide: const BorderSide(color: AppTokens.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            borderSide: const BorderSide(color: AppTokens.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            borderSide: const BorderSide(color: AppTokens.indigo, width: 1.5),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            borderSide: const BorderSide(color: AppTokens.error),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            borderSide: const BorderSide(color: AppTokens.error, width: 1.5),
          ),
          labelStyle: const TextStyle(color: AppTokens.inkSecondary),
          hintStyle: const TextStyle(color: AppTokens.inkSubtle),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: AppTokens.background,
          foregroundColor: AppTokens.navy,
          elevation: 0,
          centerTitle: false,
          scrolledUnderElevation: 0,
          titleTextStyle: TextStyle(
            color: AppTokens.inkPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.25,
          ),
        ),
        cardTheme: CardThemeData(
          color: AppTokens.surface,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTokens.radiusLg),
            side: const BorderSide(color: AppTokens.border),
          ),
        ),
        dividerTheme: const DividerThemeData(
          color: AppTokens.divider,
          thickness: 1,
          space: 1,
        ),
        chipTheme: ChipThemeData(
          backgroundColor: AppTokens.surfaceMuted,
          selectedColor: AppTokens.indigoSoft,
          side: const BorderSide(color: AppTokens.border),
          checkmarkColor: AppTokens.indigo,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(99),
          ),
          labelStyle: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppTokens.inkSecondary,
          ),
          secondaryLabelStyle: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AppTokens.navy,
          ),
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: AppTokens.surface,
          surfaceTintColor: Colors.transparent,
          elevation: 6,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTokens.radiusXl),
            side: const BorderSide(color: AppTokens.border),
          ),
          titleTextStyle: const TextStyle(
            color: AppTokens.inkPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        popupMenuTheme: PopupMenuThemeData(
          color: AppTokens.surface,
          surfaceTintColor: Colors.transparent,
          elevation: 4,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            side: const BorderSide(color: AppTokens.border),
          ),
        ),
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppTokens.navyDeep,
          contentTextStyle: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        floatingActionButtonTheme: FloatingActionButtonThemeData(
          backgroundColor: AppTokens.navy,
          foregroundColor: Colors.white,
          elevation: 3,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          extendedTextStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 13.5,
            letterSpacing: 0.1,
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: AppTokens.navy,
            foregroundColor: Colors.white,
            minimumSize: const Size(48, 46),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            ),
            textStyle: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTokens.navy,
            foregroundColor: Colors.white,
            elevation: 0,
            minimumSize: const Size(48, 46),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            ),
            textStyle: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        segmentedButtonTheme: SegmentedButtonThemeData(
          style: ButtonStyle(
            backgroundColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.selected)) {
                return AppTokens.navy;
              }
              return AppTokens.surface;
            }),
            foregroundColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.selected)) {
                return Colors.white;
              }
              return AppTokens.inkSecondary;
            }),
            side: const WidgetStatePropertyAll(
              BorderSide(color: AppTokens.border),
            ),
            shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            textStyle: const WidgetStatePropertyAll(
              TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: AppTokens.surface,
          surfaceTintColor: Colors.transparent,
          indicatorColor: AppTokens.indigoTint,
          height: 68,
          iconTheme: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return IconThemeData(
              color: selected ? AppTokens.navy : AppTokens.inkSubtle,
              size: 21,
            );
          }),
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return TextStyle(
              color: selected ? AppTokens.navy : AppTokens.inkMuted,
              fontSize: 11,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            );
          }),
        ),
      ),
      home: const MainNavigation(),
    );
  }
}
