import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// One day of history: how much was drunk and what the goal was that day.
class DayRecord {
  final int intake;
  final int goal;

  const DayRecord(this.intake, this.goal);

  bool get goalMet => goal > 0 && intake >= goal;

  List<int> toJson() => [intake, goal];

  static DayRecord fromJson(dynamic v) {
    final list = v as List;
    return DayRecord((list[0] as num).toInt(), (list[1] as num).toInt());
  }
}

/// Local-only storage for intake, goal and up to [historyDays] days of history.
///
/// Every read and write goes through [today], so a day that changes while the
/// app is open (midnight rollover) starts a fresh total instead of adding to
/// yesterday's.
class WaterStore {
  static const int minGoal = 500;
  static const int maxGoal = 5000;
  static const int defaultGoal = 2000;
  static const int historyDays = 60;

  static const _kGoal = 'dailyGoal';
  static const _kHistory = 'history';
  // Keys used by version 1.0.0, migrated on first load.
  static const _kLegacyIntake = 'currentIntake';
  static const _kLegacyDate = 'lastDate';

  final SharedPreferences _prefs;
  final DateTime Function() _clock;
  final Map<String, DayRecord> _history = {};

  WaterStore._(this._prefs, this._clock) {
    _load();
  }

  static Future<WaterStore> open({DateTime Function()? clock}) async {
    final prefs = await SharedPreferences.getInstance();
    return WaterStore._(prefs, clock ?? DateTime.now);
  }

  static String dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  static int clampGoal(int goal) => goal.clamp(minGoal, maxGoal);

  int get dailyGoal => clampGoal(_prefs.getInt(_kGoal) ?? defaultGoal);

  String get today => dayKey(_clock());

  int get todayIntake => _history[today]?.intake ?? 0;

  Future<void> setGoal(int goal) async {
    final g = clampGoal(goal);
    await _prefs.setInt(_kGoal, g);
    // Today's record follows the new goal; past days keep theirs.
    _history[today] = DayRecord(todayIntake, g);
    await _save();
  }

  Future<void> addWater(int ml) async {
    if (ml <= 0) return;
    _history[today] = DayRecord(todayIntake + ml, dailyGoal);
    await _save();
  }

  Future<void> resetToday() async {
    _history[today] = DayRecord(0, dailyGoal);
    await _save();
  }

  /// The last 7 days, oldest first, ending with today. Missing days are 0.
  List<MapEntry<DateTime, DayRecord>> lastSevenDays() {
    final now = _clock();
    final base = DateTime(now.year, now.month, now.day);
    return List.generate(7, (i) {
      final d = DateTime(base.year, base.month, base.day - (6 - i));
      final key = dayKey(d);
      final isToday = i == 6;
      final rec = _history[key] ??
          DayRecord(0, isToday ? dailyGoal : 0);
      return MapEntry(d, isToday ? DayRecord(rec.intake, dailyGoal) : rec);
    });
  }

  /// Consecutive days the goal was met, ending today, or yesterday if today's
  /// goal is not reached yet (so the streak does not drop to 0 each morning).
  int streak() {
    final now = _clock();
    var d = DateTime(now.year, now.month, now.day);
    if (!(_history[dayKey(d)]?.goalMet ?? false)) {
      d = DateTime(d.year, d.month, d.day - 1);
    }
    var count = 0;
    while (_history[dayKey(d)]?.goalMet ?? false) {
      count++;
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return count;
  }

  void _load() {
    final raw = _prefs.getString(_kHistory);
    if (raw != null) {
      try {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        map.forEach((k, v) => _history[k] = DayRecord.fromJson(v));
      } catch (_) {
        // Corrupt history: start fresh rather than crash.
        _history.clear();
      }
    } else {
      // Migrate 1.0.0 data: it only kept today's total.
      final lastDate = _prefs.getString(_kLegacyDate);
      final intake = _prefs.getInt(_kLegacyIntake) ?? 0;
      if (lastDate != null && intake > 0) {
        _history[lastDate] = DayRecord(intake, dailyGoal);
      }
    }
  }

  Future<void> _save() async {
    final now = _clock();
    final cutoff = dayKey(DateTime(now.year, now.month, now.day - (historyDays - 1)));
    _history.removeWhere((k, _) => k.compareTo(cutoff) < 0);
    await _prefs.setString(
      _kHistory,
      jsonEncode(_history.map((k, v) => MapEntry(k, v.toJson()))),
    );
  }
}
