import 'dart:convert';

import 'package:flutter/services.dart';

/// صوت مختار (نغمة النظام أو ملف منسوخ داخل التطبيق)
class PickedSound {
  final String value; // URI جاهز للتشغيل
  final String title; // الاسم المعروض
  const PickedSound(this.value, this.title);
}

/// جهة اتصال مختارة من منتقي النظام
class PickedContact {
  final String name;
  final String number;
  const PickedContact(this.name, this.number);
}

/// جسر Dart ⇄ Kotlin. الجدولة والإشعارات والمكالمة الحقيقية كلها تتم في الكود الأصلي
/// (AlarmManager + خدمة مقدّمة) حتى تعمل والتطبيق مغلق وبعد إعادة التشغيل.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const MethodChannel _ch = MethodChannel('fakecall/native');

  Future<void> init() async {
    try {
      await _ch.invokeMethod('requestNotifications');
    } catch (_) {}
  }

  /// جدولة مكالمة. إن كان الوقت الآن أو ماضياً تبدأ فوراً.
  Future<void> scheduleCall({
    required int id,
    required String name,
    required String number,
    required String device,
    required DateTime when,
    required bool vibrate,
    String ringtone = '',
    String voice = '',
    String callKind = 'incoming', // 'incoming' (ترنّ) أو 'outgoing' (سجل فقط)
    int outSeconds = 0,
    int repeatDays = 0,
  }) async {
    await _ch.invokeMethod('schedule', {
      'id': id,
      'type': 'call',
      'name': name,
      'number': number,
      'device': device,
      'time': when.millisecondsSinceEpoch,
      'vibrate': vibrate,
      'ringtone': ringtone,
      'voice': voice,
      'callKind': callKind,
      'outSeconds': outSeconds,
      'repeatDays': repeatDays,
    });
  }

  /// جدولة إشعار رسالة (نفس التوقيع القديم حتى لا تتغير شاشة الرسائل).
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime when,
    required bool call,
    required bool vibrate,
    String? payload,
    String number = '',
    bool inbox = true,
    int repeatDays = 0,
    String ringtone = '',
  }) async {
    await _ch.invokeMethod('schedule', {
      'id': id,
      'type': call ? 'call' : 'sms',
      'name': title,
      'number': number,
      'message': body,
      'inbox': inbox,
      'time': when.millisecondsSinceEpoch,
      'vibrate': vibrate,
      'repeatDays': repeatDays,
      'ringtone': ringtone,
    });
  }

  /// يفتح منتقي جهات الاتصال. يُرجع null إن أُلغي.
  Future<PickedContact?> pickContact() async {
    final r = await _ch.invokeMethod('pickContact');
    if (r == null) return null;
    final m = Map<String, dynamic>.from(r as Map);
    return PickedContact(
        (m['name'] ?? '') as String, (m['number'] ?? '') as String);
  }

  /// مزامنة خيار "أدخل سجل مكالمات" إلى الجانب الأصلي (يُستخدم والتطبيق مغلق).
  Future<void> setCallLogEnabled(bool v) => _ch.invokeMethod('setCallLog', v);

  /// يطلب إذن WRITE_CALL_LOG. true = ممنوح.
  Future<bool> requestCallLogPermission() async =>
      (await _ch.invokeMethod<bool>('requestCallLogPermission')) ?? false;

  /// يطلب جعل التطبيق تطبيق الرسائل الافتراضي. true = أصبح افتراضياً.
  Future<bool> requestDefaultSms() async =>
      (await _ch.invokeMethod<bool>('requestDefaultSms')) ?? false;

  /// mode: 'change' (أندرويد 9 فأقل) أو 'app' (فتح تطبيق الرسائل السابق) أو 'settings'.
  Future<bool> restoreSms(String mode) async =>
      (await _ch.invokeMethod<bool>('restoreSms', mode)) ?? false;

  /// يُدرج الرسائل التي كانت بانتظار الإدخال إن كان التطبيق افتراضياً. يُرجع عددها.
  Future<int> flushSms() async =>
      (await _ch.invokeMethod<int>('flushSms')) ?? 0;

  /// يلغي عنصراً واحداً مجدولاً (الإنذار والسجل الأصلي).
  Future<void> cancelItem(int id) => _ch.invokeMethod('cancel', id);

  Future<void> cancelAll() async {
    await _ch.invokeMethod('cancelAll');
  }

  Future<Map<String, dynamic>> status() async {
    final r = await _ch.invokeMethod('status');
    return Map<String, dynamic>.from(r as Map);
  }

  Future<void> openSettings(String target) =>
      _ch.invokeMethod('openSettings', target);

  /// نافذة مشاركة نص (بريد/واتساب/...) — تُستخدم لتقرير المشكلة.
  Future<void> shareText({
    required String title,
    required String subject,
    required String text,
  }) =>
      _ch.invokeMethod('shareText', {
        'title': title,
        'subject': subject,
        'text': text,
      });

  /// يفتح رابطاً خارجياً (واتساب/تيليجرام/متصفح/بريد) بالتطبيق المناسب في الهاتف.
  /// يعيد false إن لم يوجد تطبيق يفتحه. (التطبيق نفسه لا يتصل بالإنترنت.)
  Future<bool> openUrl(String url) async =>
      (await _ch.invokeMethod('openUrl', url)) == true;

  Future<void> setClockMode(bool v) => _ch.invokeMethod('setClockMode', v);

  // ───────── التشغيل السريع (اختصارات / ويدجت / هز) ─────────

  /// يدفع بيانات المتصل الجاهزة للمكالمة السريعة إلى الجانب الأصلي.
  Future<void> setQuickConfig(Map<String, dynamic> cfg) =>
      _ch.invokeMethod('setQuickConfig', jsonEncode(cfg));

  /// يحفظ الخيارات المُمرَّرة فقط: التأخير بالثواني، الهز والشاشة مطفأة، الحساسية (1-3).
  Future<void> setQuickOptions({
    int? delay,
    bool? shakeScreenOff,
    int? shakeSens,
  }) {
    final m = <String, dynamic>{};
    if (delay != null) m['delay'] = delay;
    if (shakeScreenOff != null) m['shakeScreenOff'] = shakeScreenOff;
    if (shakeSens != null) m['shakeSens'] = shakeSens;
    return _ch.invokeMethod('setQuickOptions', m);
  }

  /// يشغّل/يوقف خدمة الهز. يرمي استثناء إن تعذّر بدء الخدمة.
  Future<bool> setShake(bool on) async =>
      (await _ch.invokeMethod<bool>('setShake', on)) ?? false;

  /// يبدأ المكالمة السريعة الآن بالإعدادات المحفوظة. يُرجع التأخير بالثواني أو -1 إن أُهمل.
  Future<int> quickTrigger() async =>
      (await _ch.invokeMethod<int>('quickTrigger')) ?? -1;

  Future<PickedSound?> pickRingtone(String current) async {
    final r = await _ch.invokeMethod('pickRingtone', current);
    return _toSound(r);
  }

  /// منتقي أصوات الإشعارات في النظام (لصوت الرسائل).
  Future<PickedSound?> pickNotificationSound(String current) async {
    final r = await _ch.invokeMethod('pickNotificationSound', current);
    return _toSound(r);
  }

  /// kind: 'ringtone' أو 'voice' أو 'sms'
  Future<PickedSound?> pickAudioFile(String kind) async {
    final r = await _ch.invokeMethod('pickAudioFile', kind);
    return _toSound(r);
  }

  PickedSound? _toSound(dynamic r) {
    if (r == null) return null;
    final m = Map<String, dynamic>.from(r as Map);
    return PickedSound(m['value'] as String, m['title'] as String);
  }
}
