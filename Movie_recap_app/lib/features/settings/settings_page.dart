import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/l10n/generated/app_localizations.dart';
import '../../data/services/app_state.dart';
import '../../data/services/gemini_service.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _apiCtrl = TextEditingController();
  bool _testing = false;
  String? _result;

  @override
  void dispose() {
    _apiCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ListTile(
            title: Text(l10n.language),
            trailing: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'en', label: Text('ENG')),
                ButtonSegment(value: 'my', label: Text('မြန်မာ')),
                ButtonSegment(value: 'zh', label: Text('中文')),
              ],
              selected: {state.lang},
              onSelectionChanged: (s) => state.setLang(s.first),
            ),
          ),
          SwitchListTile(
            title: Text(l10n.darkMode),
            value: state.dark,
            onChanged: (v) => state.setDark(v),
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              l10n.geminiApiKey,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          TextField(
            controller: _apiCtrl,
            obscureText: true,
            decoration: const InputDecoration(
              hintText: 'AIza...',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            icon: _testing
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.wifi_tethering),
            label: Text(_testing ? 'Testing...' : l10n.testConnection),
            onPressed: _test,
          ),
          if (_result != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                _result!,
                style: TextStyle(
                  color: _result!.startsWith('OK')
                      ? Colors.green
                      : Colors.red,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _test() async {
    setState(() {
      _testing = true;
      _result = null;
    });
    try {
      final ok = await GeminiService(key: _apiCtrl.text).ping();
      if (ok) {
        await context.read<AppState>().saveGeminiKey(_apiCtrl.text);
        if (mounted) setState(() => _result = 'OK · Connected');
      } else {
        if (mounted) setState(() => _result = 'Failed: invalid response');
      }
    } catch (e) {
      if (mounted) setState(() => _result = 'Failed: $e');
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }
}