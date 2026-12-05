import 'package:flutter/foundation.dart';

import '../models/player_profile.dart';
import 'achievement_service.dart';
import 'audio_service.dart';
import 'challenge_service.dart';
import 'dev_unlock.dart';
import 'dungeon_service.dart';
import 'mission_service.dart';
import 'crate_service.dart';
import 'economy_service.dart';
import 'haptics_service.dart';
import 'meta_services.dart';
import 'progression_service.dart';
import 'storage_service.dart';

/// App-wide service container + the single in-memory profile.
///
/// UI listens to this notifier; call [commit] after mutating the profile
/// to persist (debounced) and refresh listeners.
class GameServices extends ChangeNotifier {
  GameServices({
    required this.storage,
    required this.audio,
    required this.profile,
  })  : progression = const ProgressionService(),
        achievements = const AchievementService(ProgressionService()),
        challenges = const ChallengeService(ProgressionService()),
        economy = const EconomyService(ProgressionService()),
        dailyReward = const DailyRewardService(ProgressionService()),
        weekly = const WeeklyService(),
        cosmetics = const CosmeticsService(ProgressionService()),
        dungeon = const DungeonService(ProgressionService()),
        missions = const MissionService(ProgressionService()),
        crates = const CrateService(ProgressionService()),
        haptics = HapticsService(enabled: audio.enabled)..settings = profile.settings;

  final StorageService storage;
  final AudioService audio;
  final ProgressionService progression;
  final AchievementService achievements;
  final ChallengeService challenges;
  final EconomyService economy;
  final HapticsService haptics;
  final DailyRewardService dailyReward;
  final WeeklyService weekly;
  final CosmeticsService cosmetics;
  final DungeonService dungeon;
  final MissionService missions;
  final CrateService crates;
  PlayerProfile profile;

  static Future<GameServices> bootstrap({StorageService? storage, AudioService? audio}) async {
    final s = storage ?? StorageService();
    final profile = await s.load();
    // Unlocked edition: everything open, a fortune to spend.
    DevUnlock.apply(profile);
    await s.save(profile);
    final a = audio ?? AudioService();
    await a.init(profile.settings);
    final services = GameServices(storage: s, audio: a, profile: profile);
    services.refreshDaily();
    return services;
  }

  /// Ensures today's daily challenges exist (local calendar day).
  void refreshDaily() {
    final now = DateTime.now();
    final daily = challenges.ensureToday(profile, now);
    final week = weekly.ensureWeek(profile, now);
    final chain = missions.ensureWeek(profile, now);
    if (daily || week || chain) commit();
  }

  /// Refresh UI listeners without saving.
  void notify() => notifyListeners();

  /// Persist (debounced) and notify UI.
  void commit({bool immediate = false}) {
    if (immediate) {
      storage.save(profile);
    } else {
      storage.scheduleSave(profile);
    }
    notifyListeners();
  }
}
