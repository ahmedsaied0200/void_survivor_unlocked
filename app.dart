import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'screens/splash/splash_screen.dart';
import 'services/game_services.dart';

class VoidSurvivorApp extends StatefulWidget {
  const VoidSurvivorApp({super.key, required this.servicesFuture});

  /// Loading of the save file + audio; the splash screen waits for it.
  final Future<GameServices> servicesFuture;

  @override
  State<VoidSurvivorApp> createState() => _VoidSurvivorAppState();
}

class _VoidSurvivorAppState extends State<VoidSurvivorApp> with WidgetsBindingObserver {
  GameServices? _services;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final s = _services;
    if (s == null) return;
    // Never lose progression when the app is backgrounded or killed.
    if (state == AppLifecycleState.paused || state == AppLifecycleState.detached) {
      s.storage.save(s.profile);
    }
    if (state == AppLifecycleState.resumed) s.refreshDaily();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'VOID SURVIVOR',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(),
      home: SplashScreen(
        servicesFuture: widget.servicesFuture,
        onReady: (s) => _services = s,
      ),
    );
  }
}
