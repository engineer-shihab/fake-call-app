import 'dart:convert';

enum ItemType { call, sms }

class ScheduledItem {
  final int id;
  final ItemType type;
  final String name;
  final String number;
  final String message; // للرسائل فقط
  final bool inbox; // للرسائل: وارد أو مرسلة
  final DateTime time;
  final bool vibrate;
  final String device; // للمكالمات
  final int repeatDays; // 0 = بدون، 1 = يومياً، 7 = أسبوعياً

  // تفاصيل إضافية تلزم لإعادة الجدولة عند الاسترجاع من السلة
  final String ringtone;
  final String voice; // للمكالمات
  final String callKind; // 'incoming' أو 'outgoing'
  final int outSeconds; // مدة المكالمة الصادرة

  ScheduledItem({
    required this.id,
    required this.type,
    required this.name,
    required this.number,
    this.message = '',
    this.inbox = true,
    required this.time,
    this.vibrate = true,
    this.device = '',
    this.repeatDays = 0,
    this.ringtone = '',
    this.voice = '',
    this.callKind = 'incoming',
    this.outSeconds = 0,
  });

  ScheduledItem copyWith({DateTime? time}) => ScheduledItem(
        id: id,
        type: type,
        name: name,
        number: number,
        message: message,
        inbox: inbox,
        time: time ?? this.time,
        vibrate: vibrate,
        device: device,
        repeatDays: repeatDays,
        ringtone: ringtone,
        voice: voice,
        callKind: callKind,
        outSeconds: outSeconds,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'type': type.name,
        'name': name,
        'number': number,
        'message': message,
        'inbox': inbox,
        'time': time.toIso8601String(),
        'vibrate': vibrate,
        'device': device,
        'repeatDays': repeatDays,
        'ringtone': ringtone,
        'voice': voice,
        'callKind': callKind,
        'outSeconds': outSeconds,
      };

  factory ScheduledItem.fromMap(Map<String, dynamic> m) => ScheduledItem(
        id: m['id'] as int,
        type: ItemType.values.firstWhere((e) => e.name == m['type']),
        name: m['name'] as String,
        number: m['number'] as String,
        message: (m['message'] ?? '') as String,
        inbox: (m['inbox'] ?? true) as bool,
        time: DateTime.parse(m['time'] as String),
        vibrate: (m['vibrate'] ?? true) as bool,
        device: (m['device'] ?? '') as String,
        repeatDays: (m['repeatDays'] ?? 0) as int,
        ringtone: (m['ringtone'] ?? '') as String,
        voice: (m['voice'] ?? '') as String,
        callKind: (m['callKind'] ?? 'incoming') as String,
        outSeconds: (m['outSeconds'] ?? 0) as int,
      );

  static String encodeList(List<ScheduledItem> items) =>
      jsonEncode(items.map((e) => e.toMap()).toList());

  static List<ScheduledItem> decodeList(String s) =>
      (jsonDecode(s) as List)
          .map((e) => ScheduledItem.fromMap(e as Map<String, dynamic>))
          .toList();
}
