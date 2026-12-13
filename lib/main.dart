import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'screens/home_page.dart';
import 'screens/incoming_call_screen.dart';
import 'quick_call.dart';
import 'security/app_lock.dart';
import 'services/notification_service.dart';
import 'services/storage_service.dart';
import 'theme.dart';

const _delegates = <LocalizationsDelegate<dynamic>>[
  GlobalMaterialLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
  GlobalCupertinoLocalizations.delegate,
];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ar');
  await NotificationService.instance.init();
  // مزامنة خيار سجل المكالمات المحفوظ في Flutter إلى الجانب الأصلي
  try {
    final on = await StorageService.instance.getCallLogEnabled();
    await NotificationService.instance.setCallLogEnabled(on);
  } catch (_) {}
  // بيانات المكالمة السريعة (اختصارات/ويدجت/هز) تُحدَّث عند كل تشغيل
  QuickCallPrefs.sync();
  // المظهر المحفوظ (داكن/فاتح/حسب النظام) قبل أول إطار حتى لا يظهر وميض
  await ThemeController.load();
  runApp(const FakeCallApp());
}

/// نقطة دخول Dart الخاصة بـ CallActivity (شاشة المكالمة فوق القفل).
/// يستدعيها الكود الأصلي بالاسم "callMain" — لا تغيّر الاسم.
@pragma('vm:entry-point')
Future<void> callMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const CallApp());
}

class FakeCallApp extends StatefulWidget {
  const FakeCallApp({super.key});

  @override
  State<FakeCallApp> createState() => _FakeCallAppState();
}

class _FakeCallAppState extends State<FakeCallApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ThemeController.mode.addListener(_onThemeChanged);
  }

  @override
  void dispose() {
    ThemeController.mode.removeListener(_onThemeChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // المستخدم بدّل المظهر من الإعدادات
  void _onThemeChanged() => _syncBrightness();

  // النظام بدّل بين الداكن والفاتح (يهمّ خيار «حسب النظام» فقط)
  @override
  void didChangePlatformBrightness() {
    if (ThemeController.mode.value == AppThemeMode.system) _syncBrightness();
  }

  void _syncBrightness() {
    final next = ThemeController.resolve();
    final changed = next != (AppTheme.isDark ? Brightness.dark : Brightness.light);
    AppTheme.apply(next);
    if (!mounted) return;
    setState(() {});
    // ألوان التطبيق تُقرأ من اللوحة الحالية، لذلك نجبر كل العناصر على إعادة
    // البناء (بما فيها الـ const) ليظهر المظهر الجديد فوراً وفي كل الشاشات.
    if (changed) _rebuildAll();
  }

  void _rebuildAll() {
    void visit(Element e) {
      e.markNeedsBuild();
      e.visitChildren(visit);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(visit);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: kAppTitle,
      theme: buildTheme(),
      // بدون انتقال لوني بطيء: ألوان التطبيق تتبدّل فوراً
      themeAnimationDuration: Duration.zero,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: _delegates,
      // نحدّ تكبير خط النظام حتى لا ينكسر التصميم عند الخطوط الكبيرة جداً
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(
            textScaler: mq.textScaler
                .clamp(minScaleFactor: 0.9, maxScaleFactor: 1.2),
          ),
          // قفل التطبيق (كلمة سر + بصمة) يغطي كل الشاشات والحوارات
          child: LockGate(child: child!),
        );
      },
      home: const HomePage(),
    );
  }
}

class CallApp extends StatelessWidget {
  const CallApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'مكالمة واردة',
      // ثيم محايد عن قصد: شاشة المكالمة لا تحمل هوية التطبيق
      theme: buildCallTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: _delegates,
      home: const IncomingCallScreen(),
    );
  }
}
