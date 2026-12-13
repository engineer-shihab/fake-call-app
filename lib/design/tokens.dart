import 'package:flutter/material.dart';

/// ─────────────────────────────────────────────────────────────
///  هوية «أوبسيديان وذهب» — رموز التصميم (Design Tokens)
///  كل لون/حجم/زمن حركة في التطبيق يُؤخذ من هنا فقط.
///
///  المرحلة 3 (الثيم الفاتح): الألوان لم تعد const. صارت تُقرأ من
///  «لوحة ألوان» حالية (AppPalette) تتبدّل بين الداكن والفاتح.
///  أسماء AppColors/AppGradients/AppShadows/AppText بقيت كما هي،
///  فلا يتغيّر أي استدعاء في الشاشات (إلا حيث كانت كلمة const).
/// ─────────────────────────────────────────────────────────────

/// لوحة ألوان كاملة (داكنة أو فاتحة). قيم الداكن = القيم الأصلية حرفياً.
class AppPalette {
  final bool isDark;

  // الخلفيات والأسطح
  final Color bg;
  final Color surface1;
  final Color surface2;
  final Color surface3;

  // الذهب
  final Color goldLight;
  final Color gold;
  final Color goldDeep;
  final Color onGold;

  // النصوص
  final Color text;
  final Color textSoft;
  final Color textMuted;
  final Color textFaint;

  // الحالات
  final Color success;
  final Color warning;
  final Color danger;

  // خطوط رفيعة وطبقات شفافة
  final Color hairline;
  final Color hairlineStrong;
  final Color goldBorder;
  final Color goldWash;
  final Color goldWashSoft;

  // تدرّجات وظلال
  final Color cardTop;
  final Color cardBottom;
  final Color backdropGlow;
  final Color tabIndicatorTop;
  final Color tabIndicatorBottom;
  final Color goldGlowShadow;
  final Color softShadow;

  // ألوان ثيم المواد (ColorScheme وغيره)
  final Color primaryContainer;
  final Color secondaryContainer;
  final Color outlineVariant;
  final Color onError;
  final Color splash;
  final Color highlight;

  const AppPalette({
    required this.isDark,
    required this.bg,
    required this.surface1,
    required this.surface2,
    required this.surface3,
    required this.goldLight,
    required this.gold,
    required this.goldDeep,
    required this.onGold,
    required this.text,
    required this.textSoft,
    required this.textMuted,
    required this.textFaint,
    required this.success,
    required this.warning,
    required this.danger,
    required this.hairline,
    required this.hairlineStrong,
    required this.goldBorder,
    required this.goldWash,
    required this.goldWashSoft,
    required this.cardTop,
    required this.cardBottom,
    required this.backdropGlow,
    required this.tabIndicatorTop,
    required this.tabIndicatorBottom,
    required this.goldGlowShadow,
    required this.softShadow,
    required this.primaryContainer,
    required this.secondaryContainer,
    required this.outlineVariant,
    required this.onError,
    required this.splash,
    required this.highlight,
  });

  /// الداكن: القيم الأصلية للتطبيق بلا أي تغيير (بكسل ببكسل).
  static const AppPalette dark = AppPalette(
    isDark: true,
    bg: Color(0xFF0B0B0F),
    surface1: Color(0xFF121217),
    surface2: Color(0xFF17171E),
    surface3: Color(0xFF1F1F28),
    goldLight: Color(0xFFEAD08F),
    gold: Color(0xFFD4AF6A),
    goldDeep: Color(0xFFB8893F),
    onGold: Color(0xFF1A1305),
    text: Color(0xFFF4EFE6),
    textSoft: Color(0xFFC9C4B9),
    textMuted: Color(0xFF9C978C),
    textFaint: Color(0xFF6B675F),
    success: Color(0xFF5FBF8F),
    warning: Color(0xFFE9B75E),
    danger: Color(0xFFE5645A),
    hairline: Color(0x14FFFFFF),
    hairlineStrong: Color(0x29FFFFFF),
    goldBorder: Color(0x47D4AF6A),
    goldWash: Color(0x1FD4AF6A),
    goldWashSoft: Color(0x0FD4AF6A),
    cardTop: Color(0xFF1B1B23),
    cardBottom: Color(0xFF15151B),
    backdropGlow: Color(0xFF1C1810),
    tabIndicatorTop: Color(0x2ED4AF6A),
    tabIndicatorBottom: Color(0x14D4AF6A),
    goldGlowShadow: Color(0x40D4AF6A),
    softShadow: Color(0x66000000),
    primaryContainer: Color(0xFF3A2E14),
    secondaryContainer: Color(0xFF2A2416),
    outlineVariant: Color(0xFF2A2A32),
    onError: Color(0xFF1A0A08),
    splash: Color(0x1FD4AF6A),
    highlight: Color(0x0AD4AF6A),
  );

  /// الفاتح: عاج دافئ + ذهب أعمق (نحاسي) كي تبقى النصوص والأيقونات الذهبية
  /// مقروءة على الخلفية الفاتحة. الأزرار الذهبية الرئيسية تبقى كما هي.
  static const AppPalette light = AppPalette(
    isDark: false,
    bg: Color(0xFFF6F2E9),
    surface1: Color(0xFFFFFDF8),
    surface2: Color(0xFFFFFFFF),
    surface3: Color(0xFFF1EBDD),
    goldLight: Color(0xFF86601A),
    gold: Color(0xFFA97A2C),
    goldDeep: Color(0xFF8F6420),
    onGold: Color(0xFF1A1305),
    text: Color(0xFF1E1A12),
    textSoft: Color(0xFF4A443A),
    textMuted: Color(0xFF6B6558),
    textFaint: Color(0xFF8F8878),
    success: Color(0xFF2E8B5F),
    warning: Color(0xFFA8690A),
    danger: Color(0xFFC5392F),
    hairline: Color(0x14000000),
    hairlineStrong: Color(0x29000000),
    goldBorder: Color(0x66A97A2C),
    goldWash: Color(0x24B8893F),
    goldWashSoft: Color(0x14B8893F),
    cardTop: Color(0xFFFFFFFF),
    cardBottom: Color(0xFFFBF8F1),
    backdropGlow: Color(0xFFFBF1D6),
    tabIndicatorTop: Color(0x38B8893F),
    tabIndicatorBottom: Color(0x1AB8893F),
    goldGlowShadow: Color(0x33B8893F),
    softShadow: Color(0x1F000000),
    primaryContainer: Color(0xFFF3E3BC),
    secondaryContainer: Color(0xFFF0E6CD),
    outlineVariant: Color(0xFFE3DCCB),
    onError: Color(0xFFFFFFFF),
    splash: Color(0x1FB8893F),
    highlight: Color(0x0AB8893F),
  );
}

/// حامل اللوحة الحالية. يغيّرها main.dart فقط (عند تغيير المظهر).
class AppTheme {
  AppTheme._();

  static AppPalette _palette = AppPalette.dark;
  static AppPalette get palette => _palette;
  static bool get isDark => _palette.isDark;

  static void apply(Brightness brightness) {
    _palette =
        brightness == Brightness.dark ? AppPalette.dark : AppPalette.light;
  }
}

class AppColors {
  AppColors._();

  // الخلفيات والأسطح (من الأغمق إلى الأفتح في الداكن)
  static Color get bg => AppTheme.palette.bg;
  static Color get surface1 => AppTheme.palette.surface1;
  static Color get surface2 => AppTheme.palette.surface2;
  static Color get surface3 => AppTheme.palette.surface3;

  // الذهب
  static Color get goldLight => AppTheme.palette.goldLight;
  static Color get gold => AppTheme.palette.gold;
  static Color get goldDeep => AppTheme.palette.goldDeep;
  static Color get onGold => AppTheme.palette.onGold;

  // النصوص
  static Color get text => AppTheme.palette.text;
  static Color get textSoft => AppTheme.palette.textSoft; // نصوص القراءة الطويلة
  static Color get textMuted => AppTheme.palette.textMuted;
  static Color get textFaint => AppTheme.palette.textFaint;

  // الحالات
  static Color get success => AppTheme.palette.success;
  static Color get warning => AppTheme.palette.warning;
  static Color get danger => AppTheme.palette.danger;

  // خطوط رفيعة وطبقات شفافة
  static Color get hairline => AppTheme.palette.hairline;
  static Color get hairlineStrong => AppTheme.palette.hairlineStrong;
  static Color get goldBorder => AppTheme.palette.goldBorder;
  static Color get goldWash => AppTheme.palette.goldWash;
  static Color get goldWashSoft => AppTheme.palette.goldWashSoft;
}

class AppGradients {
  AppGradients._();

  /// التدرّج الذهبي (الأزرار الرئيسية والشعار): نفسه في الداكن والفاتح
  /// كي يبقى زر المكالمة الذهبي وشعار التطبيق ثابتين في الهوية.
  static LinearGradient get gold => const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFEAD08F), Color(0xFFD4AF6A), Color(0xFFB8893F)],
        stops: [0.0, 0.5, 1.0],
      );

  /// سطح البطاقات: انتقال لوني خفيف جداً من الأعلى للأسفل
  static LinearGradient get card => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [AppTheme.palette.cardTop, AppTheme.palette.cardBottom],
      );

  /// وهج دافئ ثابت أعلى الشاشة (ثابت وليس متحركاً → لا كلفة أداء)
  static RadialGradient get backdrop => RadialGradient(
        center: const Alignment(0.0, -1.15),
        radius: 1.0,
        colors: [AppTheme.palette.backdropGlow, AppTheme.palette.bg],
      );

  /// مؤشر التبويب المحدد
  static LinearGradient get tabIndicator => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          AppTheme.palette.tabIndicatorTop,
          AppTheme.palette.tabIndicatorBottom,
        ],
      );
}

class AppShadows {
  AppShadows._();

  /// توهّج ذهبي للزر الرئيسي والشعار
  static List<BoxShadow> get goldGlow => [
        BoxShadow(
          color: AppTheme.palette.goldGlowShadow,
          blurRadius: 24,
          offset: const Offset(0, 8),
        ),
      ];

  /// ظل عميق ناعم للعناصر العائمة
  static List<BoxShadow> get soft => [
        BoxShadow(
          color: AppTheme.palette.softShadow,
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
      ];
}

class AppSpacing {
  AppSpacing._();
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double huge = 32;
}

class AppRadii {
  AppRadii._();
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 28;
}

class AppMotion {
  AppMotion._();
  static const Duration fast = Duration(milliseconds: 120);
  static const Duration normal = Duration(milliseconds: 220);
  static const Duration slow = Duration(milliseconds: 380);
  static const Curve curve = Curves.easeOutCubic;
}

/// سلّم الخطوط. ملاحظة عربية مهمة: لا نستخدم letterSpacing أبداً
/// لأنه يفكّ اتصال الحروف العربية. ارتفاع السطر (height) سخيّ لحماية التشكيل.
/// الأحجام ثابتة؛ اللون فقط يتبع المظهر الحالي.
class AppText {
  AppText._();

  /// اسم العائلة كما يُعرَّف في pubspec.yaml (قسم fonts).
  /// إن لم تُضف ملفات الخط يرجع Flutter تلقائياً لخط النظام دون أخطاء.
  static const String family = 'IBMPlexSansArabic';

  static TextStyle get display => TextStyle(
        fontFamily: family,
        fontSize: 28,
        fontWeight: FontWeight.w700,
        height: 1.35,
        color: AppColors.text,
      );

  static TextStyle get title => TextStyle(
        fontFamily: family,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        height: 1.4,
        color: AppColors.text,
      );

  static TextStyle get titleSmall => TextStyle(
        fontFamily: family,
        fontSize: 17,
        fontWeight: FontWeight.w600,
        height: 1.45,
        color: AppColors.text,
      );

  static TextStyle get body => TextStyle(
        fontFamily: family,
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.6,
        color: AppColors.text,
      );

  static TextStyle get bodyStrong => TextStyle(
        fontFamily: family,
        fontSize: 15,
        fontWeight: FontWeight.w600,
        height: 1.6,
        color: AppColors.text,
      );

  static TextStyle get caption => TextStyle(
        fontFamily: family,
        fontSize: 13,
        fontWeight: FontWeight.w400,
        height: 1.55,
        color: AppColors.textMuted,
      );

  static TextStyle get label => TextStyle(
        fontFamily: family,
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        height: 1.4,
        color: AppColors.text,
      );

  static TextStyle get button => TextStyle(
        fontFamily: family,
        fontSize: 17,
        fontWeight: FontWeight.w700,
        height: 1.3,
        color: AppColors.onGold,
      );

  /// أرقام الهاتف في الحقول: حجم هادئ، أرقام متساوية العرض (tabular)
  /// وتباعد خفيف جداً. التباعد آمن هنا لأن النص أرقام لاتينية فقط (LTR).
  static TextStyle get numeric => TextStyle(
        fontFamily: family,
        fontSize: 17,
        fontWeight: FontWeight.w500,
        height: 1.4,
        letterSpacing: 0.6,
        fontFeatures: const [FontFeature.tabularFigures()],
        color: AppColors.text,
      );
}
