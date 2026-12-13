import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';

import '../services/storage_service.dart';
import 'tokens.dart';

/// خيارات المظهر في الإعدادات.
enum AppThemeMode { dark, light, system }

/// يحفظ اختيار المظهر ويُبلّغ التطبيق عند تغييره.
/// القيمة الافتراضية «داكن» كي يبقى شكل التطبيق الحالي كما هو لمن لا يغيّر شيئاً.
class ThemeController {
  ThemeController._();

  static final ValueNotifier<AppThemeMode> mode =
      ValueNotifier<AppThemeMode>(AppThemeMode.dark);

  static AppThemeMode parse(String? s) {
    switch (s) {
      case 'light':
        return AppThemeMode.light;
      case 'system':
        return AppThemeMode.system;
      default:
        return AppThemeMode.dark;
    }
  }

  static String nameOf(AppThemeMode m) {
    switch (m) {
      case AppThemeMode.light:
        return 'light';
      case AppThemeMode.system:
        return 'system';
      case AppThemeMode.dark:
        return 'dark';
    }
  }

  static String labelOf(AppThemeMode m) {
    switch (m) {
      case AppThemeMode.light:
        return 'فاتح';
      case AppThemeMode.system:
        return 'حسب النظام';
      case AppThemeMode.dark:
        return 'داكن';
    }
  }

  /// السطوع الفعلي حسب الاختيار وسطوع النظام.
  static Brightness resolve([Brightness? platform]) {
    switch (mode.value) {
      case AppThemeMode.dark:
        return Brightness.dark;
      case AppThemeMode.light:
        return Brightness.light;
      case AppThemeMode.system:
        return platform ?? PlatformDispatcher.instance.platformBrightness;
    }
  }

  /// يُستدعى مرة واحدة في main() قبل runApp حتى لا يظهر وميض بالمظهر الخطأ.
  static Future<void> load() async {
    try {
      final s = await StorageService.instance.getThemeMode();
      mode.value = parse(s);
    } catch (_) {
      mode.value = AppThemeMode.dark;
    }
    AppTheme.apply(resolve());
  }

  /// يحفظ الاختيار ويُشعر التطبيق (FakeCallApp يستمع ويعيد البناء).
  static Future<void> setMode(AppThemeMode m) async {
    mode.value = m;
    try {
      await StorageService.instance.setThemeMode(nameOf(m));
    } catch (_) {}
  }
}
