import 'package:flame/flame.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'core/utils/frame_log.dart';
import 'services/game_services.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) {
    // Landscape, immersive full-screen gameplay on phones/tablets.
    await Flame.device.setLandscape();
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  FrameLog.start();

  // Start loading immediately; the animated splash waits for it.
  runApp(VoidSurvivorApp(servicesFuture: GameServices.bootstrap()));
}
