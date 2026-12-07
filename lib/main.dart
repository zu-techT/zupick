import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const ZupickApp());
}

class ZupickApp extends StatelessWidget {
  const ZupickApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'zupick',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF00C853),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  static const _channel = MethodChannel('com.zu.pick/accessibility');

  bool _serviceEnabled = false;
  bool _masterEnabled = false;
  bool _porterEnabled = true;
  bool _rapidoEnabled = true;

  final _minFareCtrl = TextEditingController(text: '0');
  final _maxPickupCtrl = TextEditingController(text: '10');
  final _maxDropCtrl = TextEditingController(text: '30');
  final _includeKeywordsCtrl = TextEditingController();
  final _excludeKeywordsCtrl = TextEditingController();

  List<String> _logs = [];
  Timer? _logTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadSettings();
    _checkServiceStatus();
    _fetchLogs();
    _logTimer = Timer.periodic(const Duration(seconds: 3), (_) => _fetchLogs());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _logTimer?.cancel();
    _minFareCtrl.dispose();
    _maxPickupCtrl.dispose();
    _maxDropCtrl.dispose();
    _includeKeywordsCtrl.dispose();
    _excludeKeywordsCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkServiceStatus();
      _fetchLogs();
    }
  }

  Future<void> _checkServiceStatus() async {
    try {
      final enabled = await _channel.invokeMethod<bool>('isServiceEnabled') ?? false;
      if (mounted) {
        setState(() => _serviceEnabled = enabled);
      }
    } catch (_) {}
  }

  Future<void> _openAccessibilitySettings() async {
    try {
      await _channel.invokeMethod('openAccessibilitySettings');
    } catch (_) {}
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _masterEnabled = prefs.getBool('master_enabled') ?? false;
      _porterEnabled = prefs.getBool('porter_enabled') ?? true;
      _rapidoEnabled = prefs.getBool('rapido_enabled') ?? true;
      _minFareCtrl.text = (prefs.getDouble('min_fare') ?? 0).toStringAsFixed(0);
      _maxPickupCtrl.text = (prefs.getDouble('max_pickup_km') ?? 10).toStringAsFixed(1);
      _maxDropCtrl.text = (prefs.getDouble('max_drop_km') ?? 30).toStringAsFixed(1);
      _includeKeywordsCtrl.text = prefs.getString('include_keywords') ?? '';
      _excludeKeywordsCtrl.text = prefs.getString('exclude_keywords') ?? '';
    });
    await _syncToNative();
  }

  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final minFare = double.tryParse(_minFareCtrl.text.trim()) ?? 0.0;
    final maxPickup = double.tryParse(_maxPickupCtrl.text.trim()) ?? 10.0;
    final maxDrop = double.tryParse(_maxDropCtrl.text.trim()) ?? 30.0;

    await prefs.setBool('master_enabled', _masterEnabled);
    await prefs.setBool('porter_enabled', _porterEnabled);
    await prefs.setBool('rapido_enabled', _rapidoEnabled);
    await prefs.setDouble('min_fare', minFare);
    await prefs.setDouble('max_pickup_km', maxPickup);
    await prefs.setDouble('max_drop_km', maxDrop);
    await prefs.setString('include_keywords', _includeKeywordsCtrl.text.trim());
    await prefs.setString('exclude_keywords', _excludeKeywordsCtrl.text.trim());

    await _syncToNative();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Filters saved & synced!'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _syncToNative() async {
    try {
      await _channel.invokeMethod('updateConfig', {
        'master_enabled': _masterEnabled,
        'porter_enabled': _porterEnabled,
        'rapido_enabled': _rapidoEnabled,
        'min_fare': double.tryParse(_minFareCtrl.text.trim()) ?? 0.0,
        'max_pickup_km': double.tryParse(_maxPickupCtrl.text.trim()) ?? 10.0,
        'max_drop_km': double.tryParse(_maxDropCtrl.text.trim()) ?? 30.0,
        'include_keywords': _includeKeywordsCtrl.text.trim(),
        'exclude_keywords': _excludeKeywordsCtrl.text.trim(),
      });
    } catch (_) {}
  }

  Future<void> _fetchLogs() async {
    try {
      final result = await _channel.invokeMethod<List<dynamic>>('getLogs');
      if (result != null && mounted) {
        setState(() {
          _logs = result.map((e) => e.toString()).toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _clearLogs() async {
    try {
      await _channel.invokeMethod('clearLogs');
      setState(() => _logs = []);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.bolt, color: Color(0xFF00E676)),
            SizedBox(width: 8),
            Text('zupick', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh status',
            onPressed: () {
              _checkServiceStatus();
              _fetchLogs();
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Accessibility Service Status Card
          Card(
            color: _serviceEnabled
                ? cs.primaryContainer.withValues(alpha: 0.35)
                : cs.errorContainer.withValues(alpha: 0.45),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(
                    _serviceEnabled ? Icons.check_circle : Icons.warning_amber_rounded,
                    color: _serviceEnabled ? const Color(0xFF00E676) : cs.error,
                    size: 32,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _serviceEnabled
                              ? 'Accessibility Service Active'
                              : 'Accessibility Service Required',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _serviceEnabled
                              ? 'zupick is ready to auto-accept matching orders.'
                              : 'Enable zupick in Android Accessibility Settings to allow Swipe & Tap.',
                          style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  if (!_serviceEnabled)
                    FilledButton(
                      onPressed: _openAccessibilitySettings,
                      child: const Text('Enable'),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Master & App Toggles
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text(
                    'Master Auto-Accept',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: const Text('Turn ON to start auto-accepting orders'),
                  value: _masterEnabled,
                  onChanged: (v) {
                    setState(() => _masterEnabled = v);
                    _saveSettings();
                  },
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Porter Partner'),
                  subtitle: const Text('Accept mode: Swipe Left → Right'),
                  secondary: const Icon(Icons.swipe_right),
                  value: _porterEnabled,
                  onChanged: (v) {
                    setState(() => _porterEnabled = v);
                    _saveSettings();
                  },
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Rapido Captain'),
                  subtitle: const Text('Accept mode: Auto Tap'),
                  secondary: const Icon(Icons.touch_app),
                  value: _rapidoEnabled,
                  onChanged: (v) {
                    setState(() => _rapidoEnabled = v);
                    _saveSettings();
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Filter Settings
          Text(
            'Order Filters',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _minFareCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Min Fare (₹)',
                            border: OutlineInputBorder(),
                            prefixText: '₹ ',
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _maxPickupCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Max Pickup (km)',
                            border: OutlineInputBorder(),
                            suffixText: 'km',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _maxDropCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Max Drop Distance (km)',
                      border: OutlineInputBorder(),
                      suffixText: 'km',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _includeKeywordsCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Include Areas / Keywords (comma separated)',
                      hintText: 'e.g. Andheri, Bandra, Airport',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _excludeKeywordsCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Exclude Areas / Keywords (comma separated)',
                      hintText: 'e.g. Virar, Kalyan',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _saveSettings,
                      icon: const Icon(Icons.save),
                      label: const Text('Save Filters'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Activity Logs
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Activity Log',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              TextButton.icon(
                onPressed: _clearLogs,
                icon: const Icon(Icons.delete_outline, size: 18),
                label: const Text('Clear'),
              ),
            ],
          ),
          Card(
            child: _logs.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(
                      child: Text(
                        'No order activity yet.',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _logs.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      return ListTile(
                        dense: true,
                        leading: const Icon(Icons.history, size: 18),
                        title: Text(
                          _logs[index],
                          style: const TextStyle(fontSize: 12),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
