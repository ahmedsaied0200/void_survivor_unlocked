import 'package:flutter/material.dart';

import '../../services/game_services.dart';
import '../../widgets/neon.dart';
import '../../widgets/void_background.dart';
import 'settings_panel.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.services});
  final GameServices services;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: VoidBackground(
        child: SafeArea(
          child: Column(
            children: [
              const ScreenHeader(title: 'SETTINGS'),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: NeonPanel(child: SettingsPanel(services: services)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
