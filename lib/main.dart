import 'package:material_ui/material_ui.dart';

import 'gemini/gemini_client.dart';
import 'settings/settings_screen.dart';
import 'settings/settings_store.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    CounterPickApp(
      store: SettingsStore(keyStorage: SecureKeyStorage()),
      gemini: GeminiClient(),
    ),
  );
}

class CounterPickApp extends StatelessWidget {
  const CounterPickApp({super.key, required this.store, required this.gemini});

  final SettingsStore store;
  final GeminiClient gemini;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Counter Pick',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.indigo,
          brightness: Brightness.dark,
        ),
      ),
      home: SettingsScreen(store: store, gemini: gemini),
    );
  }
}
