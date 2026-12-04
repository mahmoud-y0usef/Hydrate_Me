import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../services/water_store.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  WaterStore? _store;
  String? _shownDay;
  Timer? _dayTimer;

  int get _dailyGoal => _store?.dailyGoal ?? WaterStore.defaultGoal;
  int get _currentIntake => _store?.todayIntake ?? 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadData();
    // Repaint once the date changes while the screen stays open.
    _dayTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (_store != null && _store!.today != _shownDay) _refresh();
    });
  }

  @override
  void dispose() {
    _dayTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _loadData() async {
    final store = await WaterStore.open();
    if (!mounted) return;
    _store = store;
    _refresh();
  }

  void _refresh() {
    if (!mounted || _store == null) return;
    setState(() => _shownDay = _store!.today);
  }

  Future<void> _addWater(int amount) async {
    await _store?.addWater(amount);
    _refresh();
  }

  void _resetIntake() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset Daily Intake?'),
        content: const Text('This will set your progress for today back to zero.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await _store?.resetToday();
              _refresh();
            },
            child: const Text('Reset', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    double progress = (_currentIntake / _dailyGoal).clamp(0.0, 1.0);
    double percentage = progress * 100;

    return Scaffold(
      backgroundColor: Colors.blue.shade50,
      appBar: AppBar(
        title: const Text('HydrateMe 💧'),
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.settings, color: Colors.blue),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const SettingsScreen()),
              );
              _refresh(); // Goal may have changed in settings
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            const SizedBox(height: 40),
            // Progress Section
            Center(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 250,
                    height: 250,
                    child: CircularProgressIndicator(
                      value: progress,
                      strokeWidth: 15,
                      backgroundColor: Colors.blue.shade100,
                      valueColor: const AlwaysStoppedAnimation<Color>(Colors.blue),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${percentage.toInt()}%',
                        style: const TextStyle(
                          fontSize: 48,
                          fontWeight: FontWeight.bold,
                          color: Colors.blue,
                        ),
                      ),
                      Text(
                        '$_currentIntake / $_dailyGoal ml',
                        style: TextStyle(
                          fontSize: 18,
                          color: Colors.blue.shade700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 50),
            // Quick Add Buttons
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _QuickAddButton(amount: 200, icon: Icons.local_drink, onPressed: () => _addWater(200)),
                      _QuickAddButton(amount: 300, icon: Icons.local_drink, onPressed: () => _addWater(300)),
                      _QuickAddButton(amount: 500, icon: Icons.water_drop, onPressed: () => _addWater(500)),
                    ],
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    onPressed: () => _showManualInputDialog(),
                    icon: const Icon(Icons.add),
                    label: const Text('Custom Intake'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 12),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),
            if (_store != null)
              _HistoryCard(
                days: _store!.lastSevenDays(),
                streak: _store!.streak(),
              ),
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: _resetIntake,
              icon: const Icon(Icons.refresh, color: Colors.grey),
              label: const Text('Reset Today', style: TextStyle(color: Colors.grey)),
            ),
          ],
        ),
      ),
    );
  }

  void _showManualInputDialog() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Enter amount (ml)'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          maxLength: 4,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'e.g., 250'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              final amount = int.tryParse(controller.text.trim());
              if (amount != null && amount > 0 && amount <= 5000) {
                _addWater(amount);
              }
              Navigator.pop(context);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }
}

class _QuickAddButton extends StatelessWidget {
  final int amount;
  final IconData icon;
  final VoidCallback onPressed;

  const _QuickAddButton({
    required this.amount,
    required this.icon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(50),
          child: Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.blue.withAlpha(51),
                  blurRadius: 10,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Icon(icon, color: Colors.blue, size: 30),
          ),
        ),
        const SizedBox(height: 8),
        Text('$amount ml', style: const TextStyle(fontWeight: FontWeight.w500)),
      ],
    );
  }
}

class _HistoryCard extends StatelessWidget {
  final List<MapEntry<DateTime, DayRecord>> days;
  final int streak;

  const _HistoryCard({required this.days, required this.streak});

  @override
  Widget build(BuildContext context) {
    const barMaxHeight = 80.0;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('Last 7 days',
                  style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blue)),
              const Spacer(),
              const Icon(Icons.local_fire_department, color: Colors.orange, size: 20),
              const SizedBox(width: 4),
              Text(
                streak == 1 ? '1 day streak' : '$streak day streak',
                style: TextStyle(color: Colors.grey.shade800),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: days.map((e) {
              final rec = e.value;
              final ratio = rec.goal > 0 ? (rec.intake / rec.goal).clamp(0.0, 1.0) : 0.0;
              return Expanded(
                child: Column(
                  children: [
                    Container(
                      height: barMaxHeight,
                      alignment: Alignment.bottomCenter,
                      child: FractionallySizedBox(
                        heightFactor: ratio == 0 ? 0.03 : ratio,
                        widthFactor: 0.55,
                        child: Container(
                          decoration: BoxDecoration(
                            color: rec.goalMet ? Colors.blue : Colors.blue.shade200,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      DateFormat.E().format(e.key),
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
