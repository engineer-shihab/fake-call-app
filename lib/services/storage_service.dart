import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';

class StorageService {
  StorageService._();
  static final StorageService instance = StorageService._();

  static const _kItems = 'scheduled_items';
  static const _kCallLog = 'insert_call_log';
  static const _kTheme = 'theme_mode'; // dark | light | system

  Future<List<ScheduledItem>> loadItems() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_kItems);
    if (raw == null || raw.isEmpty) return [];
    final items = ScheduledItem.decodeList(raw);
    items.sort((a, b) => b.time.compareTo(a.time));
    return items;
  }

  Future<void> _save(List<ScheduledItem> items) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kItems, ScheduledItem.encodeList(items));
  }

  Future<void> addItem(ScheduledItem item) async {
    final items = await loadItems();
    items.add(item);
    await _save(items);
  }

  Future<void> removeItem(int id) async {
    final items = await loadItems();
    items.removeWhere((e) => e.id == id);
    await _save(items);
  }

  Future<void> clearItems() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_kItems);
  }

  Future<String> getString(String key) async {
    final p = await SharedPreferences.getInstance();
    return p.getString(key) ?? '';
  }

  Future<void> setString(String key, String value) async {
    final p = await SharedPreferences.getInstance();
    if (value.isEmpty) {
      await p.remove(key);
    } else {
      await p.setString(key, value);
    }
  }

  Future<bool> getCallLogEnabled() async {
    final p = await SharedPreferences.getInstance();
    return p.getBool(_kCallLog) ?? false;
  }

  Future<void> setCallLogEnabled(bool v) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kCallLog, v);
  }

  Future<String> getThemeMode() async {
    final p = await SharedPreferences.getInstance();
    return p.getString(_kTheme) ?? 'dark';
  }

  Future<void> setThemeMode(String v) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kTheme, v);
  }
}
