import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'design/tokens.dart';

// بقية الشاشات تستورد theme.dart فقط، فنعيد تصدير نظام التصميم من هنا.
export 'design/app_widgets.dart';
export 'design/brand.dart';
export 'design/theme_controller.dart';
export 'design/tokens.dart';

/// شريط الحالة وشريط التنقل: شفاف، وأيقونات تتبع المظهر الحالي
/// (فاتحة على الداكن، داكنة على الفاتح). في الداكن مطابق للأصل حرفياً.
SystemUiOverlayStyle get kSystemOverlay {
  final dark = AppTheme.isDark;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    statusBarBrightness: dark ? Brightness.dark : Brightness.light,
    systemNavigationBarColor: AppColors.bg,
    systemNavigationBarIconBrightness:
        dark ? Brightness.light : Brightness.dark,
  );
}

/// انتقال الصفحات: تلاشي + ارتفاع خفيف (خفيف على المعالج).
class _AppPageTransitions extends PageTransitionsBuilder {
  const _AppPageTransitions();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final fade = animation.drive(CurveTween(curve: Curves.easeOut));
    final slide = animation.drive(
      Tween<Offset>(begin: const Offset(0, 0.035), end: Offset.zero)
          .chain(CurveTween(curve: AppMotion.curve)),
    );
    return FadeTransition(
      opacity: fade,
      child: SlideTransition(position: slide, child: child),
    );
  }
}

/// الثيم الرئيسي للتطبيق (ذهب على أوبسيديان).
ThemeData buildTheme() {
  final p = AppTheme.palette;
  final scheme = p.isDark
      ? ColorScheme.dark(
        primary: AppColors.gold,
        onPrimary: AppColors.onGold,
        primaryContainer: p.primaryContainer,
        onPrimaryContainer: AppColors.goldLight,
        secondary: AppColors.goldDeep,
        onSecondary: AppColors.onGold,
        secondaryContainer: p.secondaryContainer,
        onSecondaryContainer: AppColors.goldLight,
        tertiary: AppColors.goldLight,
        onTertiary: AppColors.onGold,
        error: AppColors.danger,
        onError: p.onError,
        surface: AppColors.surface2,
        onSurface: AppColors.text,
        onSurfaceVariant: AppColors.textMuted,
        surfaceContainerLowest: AppColors.bg,
        surfaceContainerLow: AppColors.surface1,
        surfaceContainer: AppColors.surface2,
        surfaceContainerHigh: AppColors.surface3,
        surfaceContainerHighest: AppColors.surface3,
        outline: AppColors.textFaint,
        outlineVariant: p.outlineVariant,
        surfaceTint: Colors.transparent,
        )
      : ColorScheme.light(
        primary: AppColors.gold,
        onPrimary: AppColors.onGold,
        primaryContainer: p.primaryContainer,
        onPrimaryContainer: AppColors.goldLight,
        secondary: AppColors.goldDeep,
        onSecondary: AppColors.onGold,
        secondaryContainer: p.secondaryContainer,
        onSecondaryContainer: AppColors.goldLight,
        tertiary: AppColors.goldLight,
        onTertiary: AppColors.onGold,
        error: AppColors.danger,
        onError: p.onError,
        surface: AppColors.surface2,
        onSurface: AppColors.text,
        onSurfaceVariant: AppColors.textMuted,
        surfaceContainerLowest: AppColors.bg,
        surfaceContainerLow: AppColors.surface1,
        surfaceContainer: AppColors.surface2,
        surfaceContainerHigh: AppColors.surface3,
        surfaceContainerHighest: AppColors.surface3,
        outline: AppColors.textFaint,
        outlineVariant: p.outlineVariant,
        surfaceTint: Colors.transparent,
        );

  final textTheme = TextTheme(
    displaySmall: AppText.display,
    headlineMedium: AppText.display,
    headlineSmall: AppText.title,
    titleLarge: AppText.title,
    titleMedium: AppText.titleSmall,
    titleSmall: AppText.bodyStrong,
    bodyLarge: AppText.body,
    bodyMedium: AppText.body,
    bodySmall: AppText.caption,
    labelLarge: AppText.bodyStrong,
    labelMedium: AppText.label,
    labelSmall: AppText.caption,
  );

  final cardShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(AppRadii.lg),
    side: BorderSide(color: AppColors.hairline),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: p.isDark ? Brightness.dark : Brightness.light,
    fontFamily: AppText.family,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.bg,
    canvasColor: AppColors.surface3,
    textTheme: textTheme,
    iconTheme: IconThemeData(color: AppColors.gold, size: 22),
    splashFactory: InkRipple.splashFactory,
    splashColor: p.splash,
    highlightColor: p.highlight,
    dividerColor: AppColors.hairline,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: _AppPageTransitions(),
      },
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      foregroundColor: AppColors.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: AppText.title,
      iconTheme: IconThemeData(color: AppColors.gold),
      systemOverlayStyle: kSystemOverlay,
    ),
    dividerTheme: DividerThemeData(
      color: AppColors.hairline,
      thickness: 1,
      space: 1,
    ),
    listTileTheme: ListTileThemeData(
      iconColor: AppColors.gold,
      textColor: AppColors.text,
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      subtitleTextStyle: AppText.caption,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected)
              ? AppColors.onGold
              : AppColors.textMuted),
      trackColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected)
              ? AppColors.gold
              : AppColors.surface3),
      trackOutlineColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected)
              ? Colors.transparent
              : AppColors.hairlineStrong),
      overlayColor: WidgetStatePropertyAll(AppColors.goldWash),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected)
              ? AppColors.gold
              : AppColors.textMuted),
      overlayColor: WidgetStatePropertyAll(AppColors.goldWash),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected)
              ? AppColors.gold
              : Colors.transparent),
      checkColor: WidgetStatePropertyAll(AppColors.onGold),
      side: BorderSide(color: AppColors.textMuted, width: 1.5),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: AppColors.gold,
      selectionColor: AppColors.gold.withValues(alpha: 0.30),
      selectionHandleColor: AppColors.gold,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.gold,
        foregroundColor: AppColors.onGold,
        elevation: 0,
        minimumSize: const Size(64, 52),
        textStyle: AppText.button.copyWith(fontSize: 16),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.md)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.gold,
        foregroundColor: AppColors.onGold,
        minimumSize: const Size(64, 52),
        textStyle: AppText.button.copyWith(fontSize: 16),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.md)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.gold,
        minimumSize: const Size(64, 52),
        side: BorderSide(color: AppColors.goldBorder),
        textStyle: AppText.bodyStrong,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.md)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.gold,
        textStyle: AppText.bodyStrong,
        padding:
            const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 10),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.sm)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface2,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.xl - 4),
        side: BorderSide(color: AppColors.goldBorder),
      ),
      titleTextStyle: AppText.title,
      contentTextStyle: AppText.body.copyWith(color: AppColors.textMuted),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: AppColors.surface2,
      modalBackgroundColor: AppColors.surface2,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: AppColors.hairlineStrong,
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(AppRadii.xl)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.surface3,
      elevation: 0,
      contentTextStyle: AppText.body,
      actionTextColor: AppColors.gold,
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.md),
        side: BorderSide(color: AppColors.goldBorder),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: AppColors.surface3,
      surfaceTintColor: Colors.transparent,
      textStyle: AppText.body,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.md),
        side: BorderSide(color: AppColors.hairline),
      ),
    ),
    cardTheme: CardThemeData(
      color: AppColors.surface2,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: cardShape,
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: AppColors.goldLight,
      unselectedLabelColor: AppColors.textMuted,
      indicatorColor: AppColors.gold,
      dividerColor: Colors.transparent,
      labelStyle: AppText.label,
      unselectedLabelStyle: AppText.label,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: AppColors.gold,
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: AppColors.surface2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.xl - 4),
      ),
    ),
    timePickerTheme: TimePickerThemeData(
      backgroundColor: AppColors.surface2,
      dialBackgroundColor: AppColors.surface3,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.xl - 4),
      ),
    ),
  );
}

/// ثيم شاشة المكالمة الواردة: محايد عن قصد (بلا هوية التطبيق)
/// لأن الشاشة يجب أن تبدو كمكالمة حقيقية: خط النظام (بلا fontFamily)،
/// خلفية #111111 مطابقة لثيم CallActivity الأصلي (res/values/call_styles.xml)،
/// بلا تموّج ولمعان لمس (الأزرار ترسم حركتها بنفسها).
ThemeData buildCallTheme() {
  const bg = Color(0xFF111111);
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: bg,
    canvasColor: bg,
    colorScheme: const ColorScheme.dark(
      primary: Colors.white,
      onPrimary: bg,
      secondary: Colors.white,
      surface: bg,
      onSurface: Colors.white,
      surfaceTint: Colors.transparent,
    ),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    splashColor: Colors.transparent,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
      },
    ),
  );
}
