import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fake_call_app/models.dart';
import 'package:fake_call_app/services/storage_service.dart';
import 'package:fake_call_app/theme.dart';

void _resetTheme() {
  ThemeController.mode.value = AppThemeMode.dark;
  AppTheme.apply(Brightness.dark);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _resetTheme();
  });
  tearDown(_resetTheme);

  group('ScheduledItem', () {
    test('الترميز وفك الترميز يحفظان كل الحقول', () {
      final item = ScheduledItem(
        id: 7,
        type: ItemType.sms,
        name: 'أحمد',
        number: '777123456',
        message: 'مرحباً',
        inbox: false,
        time: DateTime(2026, 12, 4, 9, 30),
        vibrate: false,
        device: 'Samsung',
        repeatDays: 7,
      );
      final back =
          ScheduledItem.decodeList(ScheduledItem.encodeList([item])).single;
      expect(back.id, 7);
      expect(back.type, ItemType.sms);
      expect(back.name, 'أحمد');
      expect(back.message, 'مرحباً');
      expect(back.inbox, false);
      expect(back.time, DateTime(2026, 12, 4, 9, 30));
      expect(back.repeatDays, 7);
    });
  });

  group('المظهر', () {
    test('parse و nameOf متقابلان والقيمة المجهولة تعطي داكن', () {
      for (final m in AppThemeMode.values) {
        expect(ThemeController.parse(ThemeController.nameOf(m)), m);
      }
      expect(ThemeController.parse(null), AppThemeMode.dark);
      expect(ThemeController.parse('xyz'), AppThemeMode.dark);
    });

    test('اللوحة الداكنة تحمل الألوان الأصلية والفاتحة تختلف', () {
      AppTheme.apply(Brightness.dark);
      expect(AppColors.bg, const Color(0xFF0B0B0F));
      expect(AppColors.gold, const Color(0xFFD4AF6A));
      AppTheme.apply(Brightness.light);
      expect(AppTheme.isDark, false);
      expect(AppColors.bg, isNot(const Color(0xFF0B0B0F)));
    });

    test('الاختيار يُحفظ ويُستعاد', () async {
      await ThemeController.setMode(AppThemeMode.light);
      expect(await StorageService.instance.getThemeMode(), 'light');
      ThemeController.mode.value = AppThemeMode.dark;
      await ThemeController.load();
      expect(ThemeController.mode.value, AppThemeMode.light);
      expect(AppTheme.isDark, false);
    });

    test('الافتراضي داكن عند عدم وجود حفظ', () async {
      await ThemeController.load();
      expect(ThemeController.mode.value, AppThemeMode.dark);
      expect(AppTheme.isDark, true);
    });
  });

  group('الودجت', () {
    for (final b in [Brightness.dark, Brightness.light]) {
      testWidgets('زر الذهب والبطاقة يعملان في المظهر $b', (tester) async {
        AppTheme.apply(b);
        var pressed = 0;
        await tester.pumpWidget(
          MaterialApp(
            theme: buildTheme(),
            home: Scaffold(
              body: Column(
                children: [
                  const Panel(child: Text('بطاقة')),
                  GoldButton(label: 'ابدأ', onPressed: () => pressed++),
                ],
              ),
            ),
          ),
        );
        expect(find.text('بطاقة'), findsOneWidget);
        await tester.tap(find.text('ابدأ'));
        await tester.pump();
        expect(pressed, 1);
      });
    }
  });
}
