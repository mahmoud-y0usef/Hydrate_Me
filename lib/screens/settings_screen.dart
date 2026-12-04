import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/notification_service.dart';
import '../services/water_store.dart';
import 'package:permission_handler/permission_handler.dart';

const privacyPolicyUrl = 'https://mahmoud-y0usef.github.io/Hydrate_Me/privacy/';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final NotificationService _notificationService = NotificationService();
  late SharedPreferences _prefs;
  
  int _dailyGoal = 2000;
  bool _notificationsEnabled = true;
  int _startHour = 8;
  int _endHour = 22;
  int _interval = 1;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    _prefs = await SharedPreferences.getInstance();
    setState(() {
      _dailyGoal = WaterStore.clampGoal(
          _prefs.getInt('dailyGoal') ?? WaterStore.defaultGoal);
      _notificationsEnabled = _prefs.getBool('notificationsEnabled') ?? true;
      _startHour = _prefs.getInt('startHour') ?? 8;
      _endHour = _prefs.getInt('endHour') ?? 22;
      _interval = _prefs.getInt('interval') ?? 1;
    });
  }

  Future<void> _saveSettings() async {
    final store = await WaterStore.open();
    await store.setGoal(_dailyGoal);
    await _prefs.setBool('notificationsEnabled', _notificationsEnabled);
    await _prefs.setInt('startHour', _startHour);
    await _prefs.setInt('endHour', _endHour);
    await _prefs.setInt('interval', _interval);

    if (_notificationsEnabled) {
      // Request permission again just in case
      var status = await Permission.notification.status;
      if (status.isDenied) {
        await Permission.notification.request();
      }
      
      await _notificationService.scheduleDailyReminders(
        startHour: _startHour,
        endHour: _endHour,
        intervalHours: _interval,
      );
    } else {
      await _notificationService.cancelAllNotifications();
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Settings saved successfully!')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.blue,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildSectionHeader('Daily Goal'),
          ListTile(
            title: const Text('Target Intake (ml)'),
            subtitle: Text('Current goal: $_dailyGoal ml'),
            trailing: const Icon(Icons.edit),
            onTap: _showGoalDialog,
          ),
          const Divider(),
          _buildSectionHeader('Notifications'),
          SwitchListTile(
            title: const Text('Enable Reminders'),
            subtitle: const Text('Receive notifications to drink water'),
            value: _notificationsEnabled,
            activeColor: Colors.blue,
            onChanged: (value) {
              setState(() => _notificationsEnabled = value);
            },
          ),
          if (_notificationsEnabled) ...[
            ListTile(
              title: const Text('Start Time'),
              subtitle: Text('Current: $_startHour:00'),
              trailing: const Icon(Icons.access_time),
              onTap: () => _showTimePickerDialog(true),
            ),
            ListTile(
              title: const Text('End Time'),
              subtitle: Text('Current: $_endHour:00'),
              trailing: const Icon(Icons.access_time),
              onTap: () => _showTimePickerDialog(false),
            ),
            ListTile(
              title: const Text('Interval'),
              subtitle: Text('Every $_interval hour(s)'),
              trailing: const Icon(Icons.repeat),
              onTap: _showIntervalDialog,
            ),
          ],
          const Divider(),
          _buildSectionHeader('Privacy & App'),
          ListTile(
            title: const Text('Privacy Policy'),
            subtitle: const Text('Opens in your browser'),
            leading: const Icon(Icons.privacy_tip_outlined),
            trailing: const Icon(Icons.open_in_new),
            onTap: _openPrivacyPolicy,
          ),
          const SizedBox(height: 30),
          ElevatedButton(
            onPressed: _saveSettings,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 15),
            ),
            child: const Text('Save & Apply Changes'),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Text(
        title,
        style: const TextStyle(
          color: Colors.blue,
          fontWeight: FontWeight.bold,
          fontSize: 16,
        ),
      ),
    );
  }

  void _showGoalDialog() {
    final controller = TextEditingController(text: _dailyGoal.toString());
    String? error;
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Daily Goal'),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            maxLength: 4,
            autofocus: true,
            decoration: InputDecoration(
              suffixText: 'ml',
              helperText: '${WaterStore.minGoal}–${WaterStore.maxGoal} ml',
              errorText: error,
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            TextButton(
              onPressed: () {
                final value = int.tryParse(controller.text.trim());
                if (value == null ||
                    value < WaterStore.minGoal ||
                    value > WaterStore.maxGoal) {
                  setDialogState(() => error =
                      'Enter a number from ${WaterStore.minGoal} to ${WaterStore.maxGoal}');
                  return;
                }
                setState(() => _dailyGoal = value);
                Navigator.pop(context);
              },
              child: const Text('Set'),
            ),
          ],
        ),
      ),
    );
  }

  void _showIntervalDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reminder Interval'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [1, 2, 3, 4].map((hour) {
              return RadioListTile<int>(
                title: Text('Every $hour hour(s)'),
                value: hour,
                groupValue: _interval,
                onChanged: (val) {
                  if (val != null) {
                    setState(() => _interval = val);
                    Navigator.pop(context);
                  }
                },
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  void _showTimePickerDialog(bool isStartTime) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isStartTime ? 'Start Hour' : 'End Hour'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: 24,
            itemBuilder: (context, index) {
              return ListTile(
                title: Text('$index:00'),
                onTap: () {
                  setState(() {
                    if (isStartTime) {
                      _startHour = index;
                    } else {
                      _endHour = index;
                    }
                  });
                  Navigator.pop(context);
                },
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _openPrivacyPolicy() async {
    bool ok;
    try {
      ok = await launchUrl(
        Uri.parse(privacyPolicyUrl),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      ok = false;
    }
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open: $privacyPolicyUrl')),
      );
    }
  }
}
