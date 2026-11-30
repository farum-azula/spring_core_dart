import 'package:material_ui/material_ui.dart';

/// Opens the settings sheet (the page's end drawer).
class SettingsButton extends StatelessWidget {
  /// The button.
  const SettingsButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Settings',
    onPressed: Scaffold.of(context).openEndDrawer,
    icon: const Icon(Icons.tune),
  );
}
