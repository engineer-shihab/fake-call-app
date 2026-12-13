import 'dart:convert';

import 'services/notification_service.dart';
import 'services/storage_service.dart';
import 'templates.dart';

/// بيانات "المكالمة السريعة" (الاختصارات، الويدجت، الهز).
///
/// الجانب الأصلي (Kotlin) هو من يبدأ المكالمة والتطبيق مغلق، لذلك لا يقرأ من Flutter؛
/// بل ندفع إليه عبر [sync] نسخة جاهزة من بيانات المتصل كلما تغيّر شيء.
class QuickCallPrefs {
  QuickCallPrefs._();

  static const _kMode = 'quick_mode'; // 'last' أو 'tpl'
  static const _kTpl = 'quick_tpl'; // عنوان القالب المختار
  static const _kLast = 'quick_last'; // آخر مكالمة مرسلة (JSON)

  // نفس مفاتيح call_tab.dart للنغمة وصوت المتصل (لا تغيّرها هناك دون تغييرها هنا)
  static const _kRingtone = 'ringtone_value';
  static const _kVoice = 'voice_value';

  static const String defaultDevice = 'Samsung Galaxy S6';

  /// خيارات التأخير (بالثواني).
  static const Map<String, int> delays = {
    '5 ثوانٍ': 5,
    '10 ثوانٍ': 10,
    '30 ثانية': 30,
    'دقيقة': 60,
    '5 دقائق': 300,
  };

  static String delayLabel(int sec) {
    for (final e in delays.entries) {
      if (e.value == sec) return e.key;
    }
    return '$sec ثانية';
  }

  /// نص يصف المصدر الحالي لبيانات المكالمة السريعة.
  static Future<String> describeSource() async {
    final st = StorageService.instance;
    if ((await st.getString(_kMode)) == 'tpl') {
      final t = await _findTemplate(await st.getString(_kTpl));
      if (t != null) return 'القالب: ${t.title}';
    }
    return 'آخر مكالمة أرسلتها';
  }

  /// يختار المصدر: آخر مكالمة (title فارغ) أو قالب محفوظ بعنوانه.
  static Future<void> setSource({String? templateTitle}) async {
    final st = StorageService.instance;
    if (templateTitle == null || templateTitle.isEmpty) {
      await st.setString(_kMode, 'last');
      await st.setString(_kTpl, '');
    } else {
      await st.setString(_kMode, 'tpl');
      await st.setString(_kTpl, templateTitle);
    }
    await sync();
  }

  /// يُستدعى بعد جدولة مكالمة واردة من تبويب المكالمة.
  static Future<void> saveLast({
    required String name,
    required String number,
    required String device,
    required bool vibrate,
  }) async {
    await StorageService.instance.setString(
      _kLast,
      jsonEncode({
        'name': name,
        'number': number,
        'device': device,
        'vibrate': vibrate,
      }),
    );
    await sync();
  }

  static Future<FakeTemplate?> _findTemplate(String title) async {
    if (title.isEmpty) return null;
    for (final t in await TemplateStore.load('call')) {
      if (t.title == title) return t;
    }
    return null;
  }

  /// يبني بيانات المتصل الحالية ويدفعها إلى الجانب الأصلي. آمن: لا يرمي أخطاء.
  static Future<void> sync() async {
    try {
      final st = StorageService.instance;

      Map<String, dynamic> last = {};
      final raw = await st.getString(_kLast);
      if (raw.isNotEmpty) {
        try {
          last = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        } catch (_) {}
      }

      String name = (last['name'] ?? '') as String;
      String number = (last['number'] ?? '') as String;
      String device = (last['device'] ?? '') as String;
      final vibrate = (last['vibrate'] ?? true) as bool;

      if ((await st.getString(_kMode)) == 'tpl') {
        final t = await _findTemplate(await st.getString(_kTpl));
        if (t != null) {
          name = t.name;
          number = t.number;
          if (t.device.isNotEmpty) device = t.device;
        }
      }

      await NotificationService.instance.setQuickConfig({
        'name': name,
        'number': number,
        'device': device.isEmpty ? defaultDevice : device,
        'vibrate': vibrate,
        'ringtone': await st.getString(_kRingtone),
        'voice': await st.getString(_kVoice),
      });
    } catch (_) {}
  }
}
