import 'dart:convert';

import '../models.dart';
import 'notification_service.dart';
import 'storage_service.dart';

/// عنصر في سلة المحذوفات.
class TrashEntry {
  final ScheduledItem item;
  final DateTime deletedAt;
  const TrashEntry(this.item, this.deletedAt);
}

/// سلة المحذوفات: الحذف من الجدول الزمني ينقل العنصر هنا (مع إلغاء إنذاره)،
/// ويمكن استرجاعه أو حذفه نهائياً. يُمسح تلقائياً بعد [keepDays] يوماً.
class TrashService {
  TrashService._();

  static const _key = 'trash_items';
  static const int keepDays = 30;

  static Future<List<TrashEntry>> load() async {
    final raw = await StorageService.instance.getString(_key);
    if (raw.isEmpty) return [];
    try {
      final all = (jsonDecode(raw) as List).map((e) {
        final m = Map<String, dynamic>.from(e as Map);
        return TrashEntry(
          ScheduledItem.fromMap(Map<String, dynamic>.from(m['item'] as Map)),
          DateTime.parse(m['deletedAt'] as String),
        );
      }).toList();
      final cutoff = DateTime.now().subtract(const Duration(days: keepDays));
      final kept = all.where((e) => e.deletedAt.isAfter(cutoff)).toList();
      if (kept.length != all.length) await _save(kept);
      kept.sort((a, b) => b.deletedAt.compareTo(a.deletedAt));
      return kept;
    } catch (_) {
      return [];
    }
  }

  static Future<void> _save(List<TrashEntry> list) =>
      StorageService.instance.setString(
        _key,
        list.isEmpty
            ? ''
            : jsonEncode([
                for (final e in list)
                  {
                    'item': e.item.toMap(),
                    'deletedAt': e.deletedAt.toIso8601String(),
                  }
              ]),
      );

  static Future<int> count() async => (await load()).length;

  static Future<void> add(ScheduledItem item) async {
    final list = await load();
    list.removeWhere((e) => e.item.id == item.id);
    list.insert(0, TrashEntry(item, DateTime.now()));
    await _save(list);
  }

  static Future<void> deleteForever(int id) async {
    final list = await load();
    list.removeWhere((e) => e.item.id == id);
    await _save(list);
  }

  static Future<void> empty() => _save(const []);

  /// يسترجع العنصر إلى الجدول الزمني. يُرجع true إن أُعيدت جدولته (وقته آتٍ
  /// أو متكرر)، وfalse إن كان وقته قد مضى فيعود للقائمة كسجل فقط.
  static Future<bool> restore(int id) async {
    final list = await load();
    final i = list.indexWhere((e) => e.item.id == id);
    if (i < 0) return false;
    var item = list[i].item;
    list.removeAt(i);
    await _save(list);

    final now = DateTime.now();
    var reschedule = true;
    if (!item.time.isAfter(now)) {
      if (item.repeatDays > 0) {
        var t = item.time;
        while (!t.isAfter(now)) {
          t = t.add(Duration(days: item.repeatDays));
        }
        item = item.copyWith(time: t);
      } else {
        reschedule = false;
      }
    }

    await StorageService.instance.addItem(item);
    if (!reschedule) return false;

    final svc = NotificationService.instance;
    try {
      if (item.type == ItemType.call) {
        await svc.scheduleCall(
          id: item.id,
          name: item.name,
          number: item.number,
          device: item.device,
          when: item.time,
          vibrate: item.vibrate,
          ringtone: item.ringtone,
          voice: item.voice,
          callKind: item.callKind,
          outSeconds: item.outSeconds,
          repeatDays: item.repeatDays,
        );
      } else {
        await svc.schedule(
          id: item.id,
          title: item.name,
          body: item.message,
          when: item.time,
          call: false,
          vibrate: item.vibrate,
          number: item.number,
          inbox: item.inbox,
          repeatDays: item.repeatDays,
          ringtone: item.ringtone,
        );
      }
    } catch (_) {
      return false;
    }
    return true;
  }
}
