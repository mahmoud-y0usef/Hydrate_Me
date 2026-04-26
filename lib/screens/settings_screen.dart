import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/notification_service.dart';
import 'package:permission_handler/permission_handler.dart';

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
      _dailyGoal = _prefs.getInt('dailyGoal') ?? 2000;
      _notificationsEnabled = _prefs.getBool('notificationsEnabled') ?? true;
      _startHour = _prefs.getInt('startHour') ?? 8;
      _endHour = _prefs.getInt('endHour') ?? 22;
      _interval = _prefs.getInt('interval') ?? 1;
    });
  }

  Future<void> _saveSettings() async {
    await _prefs.setInt('dailyGoal', _dailyGoal);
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
            leading: const Icon(Icons.privacy_tip_outlined),
            onTap: _showPrivacyPolicy,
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
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Daily Goal'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(suffixText: 'ml'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              setState(() {
                _dailyGoal = int.tryParse(controller.text) ?? 2000;
              });
              Navigator.pop(context);
            },
            child: const Text('Set'),
          ),
        ],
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

  void _showPrivacyPolicy() {
    showAboutDialog(
      context: context,
      applicationName: 'HydrateMe',
      applicationVersion: '1.0.0',
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 15),
          child: Text(
            'HydrateMe is committed to your privacy. We do not collect, share, or store any of your personal data on external servers. All data, including your daily goal and water intake progress, is stored locally on your device using shared preferences.',
          ),
        ),
      ],
    );
  }
}
