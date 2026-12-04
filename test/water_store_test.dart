import 'package:flutter_test/flutter_test.dart';
import 'package:hydrate_me/services/water_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late DateTime now;
  Future<WaterStore> open() => WaterStore.open(clock: () => now);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2026, 12, 3, 10);
  });

  test('midnight rollover starts a fresh day while the app stays open', () async {
    final store = await open();
    await store.addWater(1500);
    expect(store.todayIntake, 1500);

    now = DateTime(2026, 12, 4, 0, 5);
    expect(store.todayIntake, 0);
    await store.addWater(200);
    expect(store.todayIntake, 200);

    final days = store.lastSevenDays();
    expect(days[5].value.intake, 1500); // yesterday kept
    expect(days[6].value.intake, 200);
  });

  test('goal is clamped to 500..5000', () async {
    final store = await open();
    await store.setGoal(10);
    expect(store.dailyGoal, 500);
    await store.setGoal(99999);
    expect(store.dailyGoal, 5000);
  });

  test('streak counts consecutive met days and survives an unfinished today', () async {
    final store = await open();
    await store.setGoal(1000);
    for (var d = 1; d <= 3; d++) {
      now = DateTime(2026, 12, d, 12);
      await store.addWater(1000);
    }
    now = DateTime(2026, 12, 4, 9);
    expect(store.streak(), 3); // today not reached yet
    await store.addWater(1000);
    expect(store.streak(), 4);

    now = DateTime(2026, 12, 6, 9); // skipped the 5th
    expect(store.streak(), 0);
  });

  test('history is pruned to 60 days and persisted', () async {
    final store = await open();
    await store.addWater(300);
    now = now.add(const Duration(days: 61));
    await store.addWater(100);

    final reopened = await open();
    final keys = (await SharedPreferences.getInstance()).getString('history')!;
    expect(keys.contains('2026-12-03'), isFalse);
    expect(reopened.todayIntake, 100);
  });

  test('migrates 1.0.0 intake for today', () async {
    SharedPreferences.setMockInitialValues({
      'currentIntake': 750,
      'lastDate': '2026-12-03',
    });
    final store = await open();
    expect(store.todayIntake, 750);
  });
}
