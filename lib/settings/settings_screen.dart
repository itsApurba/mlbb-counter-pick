import 'package:material_ui/material_ui.dart';

import '../gemini/gemini_client.dart';
import 'settings_store.dart';

/// Settings: Gemini key, model picker and a "Test key" button.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.store, required this.gemini});

  final SettingsStore store;
  final GeminiClient gemini;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _keyController = TextEditingController();
  final _modelController = TextEditingController();

  bool _loading = true;
  String? _savedKey;
  String? _storageError;

  bool _loadingModels = false;
  List<GeminiModel> _models = const [];
  String? _modelsError;

  bool _testing = false;
  String? _testResult;
  bool _testOk = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _keyController.dispose();
    _modelController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    String? key;
    String? model;
    String? error;
    try {
      key = await widget.store.readApiKey();
    } catch (e) {
      error =
          'Could not read the saved key ($e). Paste it again to replace it.';
    }
    try {
      model = await widget.store.readModel();
    } catch (e) {
      error ??= 'Could not read the saved model ($e).';
    }
    if (!mounted) return;
    setState(() {
      _savedKey = key;
      _modelController.text = model ?? '';
      _storageError = error;
      _loading = false;
    });
    if (key != null) await _loadModels();
  }

  /// Runs a storage action and shows a message instead of crashing if the
  /// phone's storage fails. Returns true on success.
  Future<bool> _guard(Future<void> Function() action) async {
    try {
      await action();
      return true;
    } catch (e) {
      if (mounted) _snack('Could not save: $e');
      return false;
    }
  }

  Future<void> _saveKey() async {
    final key = _keyController.text.trim();
    if (key.isEmpty) {
      _snack('Paste your Gemini API key first.');
      return;
    }
    if (!await _guard(() => widget.store.saveApiKey(key))) return;
    if (!mounted) return;
    _keyController.clear();
    setState(() {
      _savedKey = key;
      _storageError = null;
      _testResult = null;
    });
    _snack('Key saved.');
    await _loadModels();
  }

  Future<void> _removeKey() async {
    if (!await _guard(widget.store.removeApiKey)) return;
    if (!mounted) return;
    setState(() {
      _savedKey = null;
      _models = const [];
      _modelsError = null;
      _testResult = null;
    });
    _snack('Key removed.');
  }

  Future<void> _loadModels() async {
    final key = _savedKey;
    if (key == null) return;
    setState(() {
      _loadingModels = true;
      _modelsError = null;
    });
    try {
      final models = await widget.gemini.listModels(key);
      if (!mounted) return;
      setState(() => _models = models);
    } on GeminiException catch (e) {
      if (!mounted) return;
      setState(() => _modelsError = e.toString());
    } finally {
      if (mounted) setState(() => _loadingModels = false);
    }
  }

  Future<void> _saveModel(String model) async {
    final id = normalizeModelId(model);
    if (!await _guard(() => widget.store.saveModel(id))) return;
    if (!mounted) return;
    setState(() {
      _modelController.text = id;
      _testResult = null;
    });
  }

  Future<void> _testKey() async {
    final key = _savedKey;
    final model = normalizeModelId(_modelController.text);
    if (key == null || model.isEmpty) {
      _snack('Save a key and choose a model first.');
      return;
    }
    if (!await _guard(() => widget.store.saveModel(model))) return;
    if (!mounted) return;
    setState(() {
      _testing = true;
      _testResult = null;
    });
    final watch = Stopwatch()..start();
    try {
      final reply = await widget.gemini.testModel(key, model);
      watch.stop();
      if (!mounted) return;
      setState(() {
        _testOk = true;
        _testResult =
            'Works. $model replied "$reply" in ${watch.elapsedMilliseconds} ms.';
      });
    } on GeminiException catch (e) {
      if (!mounted) return;
      setState(() {
        _testOk = false;
        _testResult = 'Failed: $e';
      });
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Counter Pick · Settings')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_storageError != null) ...[
                  Text(
                    _storageError!,
                    key: const Key('storageError'),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                _section(context, 'Gemini API key'),
                if (_savedKey == null) ..._keyInput() else ..._savedKeyRow(),
                const SizedBox(height: 24),
                _section(context, 'Model'),
                ..._modelPicker(),
                const SizedBox(height: 24),
                FilledButton.icon(
                  key: const Key('testKeyButton'),
                  onPressed: _testing || _savedKey == null ? null : _testKey,
                  icon: _testing
                      ? const SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.bolt),
                  label: const Text('Test key'),
                ),
                if (_testResult != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _testResult!,
                    key: const Key('testResult'),
                    style: TextStyle(
                      color: _testOk
                          ? Colors.green.shade700
                          : Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _section(BuildContext context, String title) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(title, style: Theme.of(context).textTheme.titleMedium),
  );

  List<Widget> _keyInput() => [
    TextField(
      key: const Key('apiKeyField'),
      controller: _keyController,
      obscureText: true,
      autocorrect: false,
      enableSuggestions: false,
      decoration: const InputDecoration(
        border: OutlineInputBorder(),
        labelText: 'Paste your key',
        helperText: 'Stored only on this phone, in encrypted storage.',
      ),
      onSubmitted: (_) => _saveKey(),
    ),
    const SizedBox(height: 8),
    Align(
      alignment: Alignment.centerLeft,
      child: FilledButton(
        key: const Key('saveKeyButton'),
        onPressed: _saveKey,
        child: const Text('Save key'),
      ),
    ),
  ];

  List<Widget> _savedKeyRow() => [
    Row(
      children: [
        const Icon(Icons.key),
        const SizedBox(width: 8),
        Expanded(
          child: Text(maskApiKey(_savedKey!), key: const Key('maskedKey')),
        ),
        TextButton(
          key: const Key('removeKeyButton'),
          onPressed: _removeKey,
          child: const Text('Remove key'),
        ),
      ],
    ),
  ];

  List<Widget> _modelPicker() {
    final current = normalizeModelId(_modelController.text);
    final inList = _models.any((m) => m.id == current);
    return [
      if (_savedKey == null)
        const Text('Save a key to load the list of models.')
      else if (_loadingModels)
        const LinearProgressIndicator()
      else if (_modelsError != null)
        Row(
          children: [
            Expanded(
              child: Text(
                'Could not load models: $_modelsError',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
            TextButton(onPressed: _loadModels, child: const Text('Retry')),
          ],
        )
      else
        DropdownButtonFormField<String>(
          key: ValueKey('modelDropdown:$current'),
          initialValue: inList ? current : null,
          isExpanded: true,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            labelText: 'Choose a model',
          ),
          items: [
            for (final m in _models)
              DropdownMenuItem(
                value: m.id,
                child: Text(
                  '${m.displayName} (${m.id})',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (value) {
            if (value != null) _saveModel(value);
          },
        ),
      const SizedBox(height: 12),
      TextField(
        key: const Key('modelField'),
        controller: _modelController,
        autocorrect: false,
        decoration: InputDecoration(
          border: const OutlineInputBorder(),
          labelText: 'Or type a model name',
          hintText: 'gemini-2.5-flash',
          suffixIcon: IconButton(
            tooltip: 'Save model',
            icon: const Icon(Icons.check),
            onPressed: () => _saveModel(_modelController.text),
          ),
        ),
        onSubmitted: _saveModel,
      ),
    ];
  }
}
