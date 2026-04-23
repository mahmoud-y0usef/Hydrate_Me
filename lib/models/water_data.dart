class WaterData {
  int dailyGoal;
  int currentIntake;
  DateTime lastResetDate;

  WaterData({
    required this.dailyGoal,
    required this.currentIntake,
    required this.lastResetDate,
  });

  factory WaterData.defaultValues() {
    return WaterData(
      dailyGoal: 2000,
      currentIntake: 0,
      lastResetDate: DateTime.now(),
    );
  }
}
