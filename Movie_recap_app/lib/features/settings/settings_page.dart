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
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          l10n.settings,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 22),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _Section(
            title: l10n.language,
            child: Row(
              children: [
                _LangChip(
                  label: 'ENG',
                  selected: state.lang == 'en',
                  onTap: () => state.setLang('en'),
                ),
                const SizedBox(width: 8),
                _LangChip(
                  label: 'မြန်မာ',
                  selected: state.lang == 'my',
                  onTap: () => state.setLang('my'),
                ),
                const SizedBox(width: 8),
                _LangChip(
                  label: '中文',
                  selected: state.lang == 'zh',
                  onTap: () => state.setLang('zh'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _Section(
            title: l10n.darkMode,
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Dark Mode'),
              value: state.dark,
              onChanged: (v) => state.setDark(v),
            ),
          ),
          const SizedBox(height: 16),
          _Section(
            title: 'Video Chunk Size (for long videos)',
            child: Row(
              children: [
                for (final m in [2, 5, 10, 15])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: GestureDetector(
                        onTap: () => state.setChunkMinutes(m),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: state.chunkMinutes == m
                                ? cs.primary
                                : cs.primary.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '${m}m',
                            style: TextStyle(
                              color: state.chunkMinutes == m
                                  ? Colors.white
                                  : cs.primary,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _Section(
            title: l10n.geminiApiKey,
            child: Column(
              children: [
                TextField(
                  controller: _apiCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    hintText: 'AIza...',
                    filled: true,
                    fillColor: cs.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    icon: _testing
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.wifi_tethering_rounded),
                    label: Text(_testing ? 'Testing...' : l10n.testConnection),
                    onPressed: _test,
                  ),
                ),
                if (_result != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: (_result!.startsWith('OK')
                                ? Colors.green
                                : Colors.red)
                            .withOpacity(0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _result!.startsWith('OK')
                                ? Icons.check_circle_rounded
                                : Icons.error_rounded,
                            color: _result!.startsWith('OK')
                                ? Colors.green
                                : Colors.red,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _result!,
                              style: TextStyle(
                                color: _result!.startsWith('OK')
                                    ? Colors.green
                                    : Colors.red,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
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

class _Section extends StatelessWidget {
  final String title;
  final Widget child;
  const _Section({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _LangChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _LangChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected ? primary : primary.withOpacity(0.08),
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
