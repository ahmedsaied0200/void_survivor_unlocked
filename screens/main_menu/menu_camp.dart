part of 'main_menu_screen.dart';

/// The camp scene: buildings that open each part of the game and upgrade
/// with scrap.
extension _CampView on _MainMenuScreenState {
  Widget _camp() {
    return ClipRect(
      child: Container(
        decoration: BoxDecoration(border: Border.all(color: Palette.panelBorder)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(child: CustomPaint(painter: CampGroundPainter(_loop))),
            LayoutBuilder(
              builder: (context, box) {
                const cols = 3;
                final rows = (BuildingId.values.length / cols).ceil();
                final top = box.maxHeight * 0.16;
                final tileW = box.maxWidth / cols;
                final tileH = (box.maxHeight - top) / rows;
                return Stack(
                  children: [
                    for (var i = 0; i < BuildingId.values.length; i++)
                      Positioned(
                        left: (i % cols) * tileW,
                        top: top + (i ~/ cols) * tileH,
                        width: tileW,
                        height: tileH * 0.94,
                        child: _building(BaseConfig.buildings[i]),
                      ),
                  ],
                );
              },
            ),
            Positioned(
              left: 8,
              top: 6,
              child: Text('CAMP', style: AppTheme.label.copyWith(color: Palette.accent, letterSpacing: 4)),
            ),
          ],
        ),
      ),
    );
  }

  /// One-line status under a building's name.
  (String, bool) _status(BuildingId id) {
    final p = s.profile;
    final now = DateTime.now();
    switch (id) {
      case BuildingId.armory:
        return ('SHOP', false);
      case BuildingId.barracks:
        return ('${ClassConfig.of(p.playerClass).name} • ${WeaponConfig.defs[p.equippedWeapon]!.name}', false);
      case BuildingId.quarters:
        return ('LOCKER', false);
      case BuildingId.kennel:
        return (p.dogOwned ? (p.dogEnabled ? 'K9 READY' : 'K9 RESTING') : 'ADOPT A K9', false);
      case BuildingId.command:
        final next = StoryConfig.stages.where((st) => (p.storyStars[st.id] ?? 0) == 0).firstOrNull;
        return ('STORY ★${p.totalStoryStars}', next != null && p.storyUnlocked(next.id));
      case BuildingId.radio:
        final day = s.dungeon.today(now);
        final dungeonReady = s.dungeon.canPlay(p, day);
        return (dungeonReady ? 'DUNGEON READY' : 'OPERATIONS', dungeonReady);
    }
  }

  void _openBuilding(BuildingId id) {
    switch (id) {
      case BuildingId.armory:
        _open(ShopScreen(services: s));
      case BuildingId.barracks:
        _open(LoadoutScreen(services: s));
      case BuildingId.quarters:
        _open(LockerScreen(services: s));
      case BuildingId.kennel:
        _open(ShopScreen(services: s, initialTab: 3));
      case BuildingId.command:
        _open(StoryScreen(services: s));
      case BuildingId.radio:
        _open(OperationsScreen(services: s));
    }
  }

  Widget _building(BuildingDef b) {
    final p = s.profile;
    final lv = p.buildingLevel(b.id);
    final maxed = lv >= BaseConfig.maxLevel;
    final canUpgrade = !maxed && p.scrap >= BaseConfig.upgradeCosts[lv];
    final (status, alert) = _status(b.id);
    return GestureDetector(
      key: ValueKey('building-${b.id.name}'),
      behavior: HitTestBehavior.opaque,
      onTap: () => _openBuilding(b.id),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Column(
          children: [
            Expanded(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: BuildingPainter(b.id, level: lv, t: b.id == BuildingId.radio ? _loop : null),
                    ),
                  ),

                ],
              ),
            ),
            const SizedBox(height: 2),
            // Name plate.
            Container(
              padding: const EdgeInsets.fromLTRB(6, 2, 2, 2),
              decoration: BoxDecoration(
                color: const Color(0xE6151718),
                border: Border(left: BorderSide(color: b.color, width: 3)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          b.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: b.color, fontWeight: FontWeight.w900, fontSize: 11, letterSpacing: 1.5),
                        ),
                        Text(
                          status,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          // Something new to do there: highlighted in red.
                          style: TextStyle(
                              color: alert ? Palette.red : Palette.textDim,
                              fontWeight: alert ? FontWeight.w900 : FontWeight.w400,
                              fontSize: 8.5,
                              letterSpacing: 0.5),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  // Level + upgrade.
                  GestureDetector(
                    key: ValueKey('upgrade-${b.id.name}'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _upgradeSheet(b),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                      decoration: BoxDecoration(
                        color: canUpgrade ? Palette.steel.withValues(alpha: 0.25) : Colors.transparent,
                        border: Border.all(color: canUpgrade ? Palette.white : Palette.panelBorder),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(maxed ? Icons.star : Icons.construction, size: 11, color: canUpgrade ? Palette.white : Palette.textDim),
                          const SizedBox(width: 2),
                          Text(
                            '$lv',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              color: canUpgrade ? Palette.white : Palette.textDim,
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
      ),
    );
  }

  Future<void> _upgradeSheet(BuildingDef b) async {
    s.audio.click();
    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) {
          final p = s.profile;
          final lv = p.buildingLevel(b.id);
          final maxed = lv >= BaseConfig.maxLevel;
          final cost = maxed ? 0 : BaseConfig.upgradeCosts[lv];
          final afford = p.scrap >= cost;
          return Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: NeonPanel(
                color: b.color,
                glow: true,
                padding: const EdgeInsets.all(16),
                child: SingleChildScrollView(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 90,
                        height: 80,
                        child: CustomPaint(painter: BuildingPainter(b.id, level: lv)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              b.name,
                              style: TextStyle(color: b.color, fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: 3),
                            ),
                            Text('OPENS ${b.opens}', style: AppTheme.label.copyWith(fontSize: 9)),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                for (var i = 0; i < BaseConfig.maxLevel; i++)
                                  Expanded(
                                    child: Container(
                                      height: 5,
                                      margin: const EdgeInsets.only(right: 3),
                                      color: i < lv ? b.color : Palette.void2,
                                    ),
                                  ),
                                Text(' LV $lv/${BaseConfig.maxLevel}', style: const TextStyle(color: Palette.textDim, fontSize: 10)),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(lv == 0 ? 'No bonus yet' : 'Now: ${b.describe(lv)}', style: const TextStyle(fontSize: 12)),
                            if (!maxed)
                              Text(
                                'Next: ${b.describe(lv + 1)}',
                                style: TextStyle(fontSize: 12, color: b.color, fontWeight: FontWeight.w800),
                              ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                const Text('YOU HAVE ', style: TextStyle(color: Palette.textDim, fontSize: 10)),
                                ScrapLabel(p.scrap, size: 12),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                if (!maxed)
                                  NeonButton(
                                    key: const ValueKey('confirm-upgrade'),
                                    label: 'UPGRADE • $cost SCRAP',
                                    dense: true,
                                    icon: Icons.construction,
                                    color: afford ? b.color : Palette.textDim,
                                    enabled: afford,
                                    onTap: () {
                                      if (s.economy.upgradeBuilding(p, b.id) == PurchaseResult.ok) {
                                        s.audio.purchase();
                                        s.commit();
                                        setLocal(() {});
                                      }
                                    },
                                  ),
                                NeonButton(
                                  label: 'OPEN',
                                  dense: true,
                                  color: Palette.steel,
                                  onTap: () {
                                    Navigator.of(context).pop();
                                    _openBuilding(b.id);
                                  },
                                ),
                              ],
                            ),
                            if (!maxed && !afford)
                              const Padding(
                                padding: EdgeInsets.only(top: 6),
                                child: Text(
                                  'Scrap drops from kills, waves, the daily dungeon and weekly missions.',
                                  style: TextStyle(color: Palette.textDim, fontSize: 10),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
