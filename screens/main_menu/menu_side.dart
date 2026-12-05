part of 'main_menu_screen.dart';

/// Side column: start button, supply crates, daily challenges and operations.
extension _SidePanels on _MainMenuScreenState {
  Widget _side(bool short) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _startBlock(short),
      SizedBox(height: short ? 8 : 10),
      _crates(),
      const SizedBox(height: 8),
      _today(),
      const SizedBox(height: 8),
      _operations(),
    ],
  );

  Widget _startBlock(bool compact) {
    final setup = RunSetup.fromProfile(s.profile);
    final mode = ModeConfig.of(setup.mode);
    final map = MapConfig.of(setup.map);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StartButton(onTap: _start, compact: compact, label: 'START ${mode.name}'),
        const SizedBox(height: 6),
        GestureDetector(
          key: const ValueKey('deploy-line'),
          behavior: HitTestBehavior.opaque,
          onTap: () => _open(DeployScreen(services: s)),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xAA151718),
              border: Border.all(color: const Color(0x33A39C88)),
            ),
            child: Row(
              children: [
                Icon(Icons.map, size: 14, color: mode.color),
                const SizedBox(width: 6),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: mode.name,
                            style: TextStyle(color: mode.color, fontWeight: FontWeight.w900),
                          ),
                          const TextSpan(
                            text: '  ON  ',
                            style: TextStyle(color: Palette.textDim),
                          ),
                          TextSpan(
                            text: map.name,
                            style: const TextStyle(color: Palette.white, fontWeight: FontWeight.w900),
                          ),
                        ],
                      ),
                      style: const TextStyle(fontSize: 11, letterSpacing: 1.5),
                    ),
                  ),
                ),
                const Text(
                  '  CHANGE',
                  style: TextStyle(color: Palette.accent, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 1.5),
                ),
                const Icon(Icons.chevron_right, size: 14, color: Palette.accent),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _today() {
    final p = s.profile;
    return NeonPanel(
      color: Palette.toxin,
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.today, size: 13, color: Palette.toxin),
              const SizedBox(width: 6),
              const Text('DAILY CHALLENGES', style: AppTheme.label),
              const Spacer(),
              Text(
                '${p.daily.challenges.where((c) => c.completed).length}/${p.daily.challenges.length}',
                style: const TextStyle(color: Palette.toxin, fontWeight: FontWeight.w800, fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final c in p.daily.challenges)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Icon(
                    c.completed ? Icons.check_circle : Icons.circle_outlined,
                    size: 12,
                    color: c.completed ? Palette.toxin : Palette.textDim,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ChallengeConfig.describe(c),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: c.completed ? Palette.textDim : Palette.white,
                            decoration: c.completed ? TextDecoration.lineThrough : null,
                          ),
                        ),
                        const SizedBox(height: 3),
                        NeonBar(value: c.fraction, color: Palette.toxin, height: 3),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '+${c.coins}',
                    style: const TextStyle(color: Palette.coin, fontSize: 10, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// Supply crates waiting to be opened with keys.
  Widget _crates() {
    final keys = s.profile.keys;
    return GestureDetector(
      key: const ValueKey('crates-panel'),
      onTap: () => _open(CrateScreen(services: s)),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: keys > 0 ? Palette.coin.withValues(alpha: 0.12) : const Color(0xAA151718),
          border: Border.all(color: keys > 0 ? Palette.coin : const Color(0x33A39C88)),
        ),
        child: Row(children: [
          Icon(Icons.inventory_2, size: 16, color: keys > 0 ? Palette.coin : Palette.textDim),
          const SizedBox(width: 8),
          const Expanded(child: Text('SUPPLY CRATES', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.5))),
          const Icon(Icons.vpn_key, size: 13, color: Palette.coin),
          const SizedBox(width: 3),
          Text('$keys', style: const TextStyle(color: Palette.coin, fontWeight: FontWeight.w900, fontSize: 12)),
          const Icon(Icons.chevron_right, size: 14, color: Palette.coin),
        ]),
      ),
    );
  }

  /// Dungeon status and the current weekly mission; opens the radio tower.
  Widget _operations() {
    final p = s.profile;
    final day = s.dungeon.today(DateTime.now());
    final unlocked = s.dungeon.unlocked(p);
    final cleared = s.dungeon.cleared(p, day);
    final tries = s.dungeon.triesLeft(p, day);
    final m = p.missions.current;
    const color = Color(0xFF7FC8E8);
    return GestureDetector(
      key: const ValueKey('ops-panel'),
      onTap: () => _open(OperationsScreen(services: s)),
      child: NeonPanel(
        color: color,
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.radar, size: 13, color: color),
                const SizedBox(width: 6),
                const Text('OPERATIONS', style: AppTheme.label),
                const Spacer(),
                const Icon(Icons.chevron_right, size: 14, color: color),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.door_back_door, size: 12, color: Color(0xFFB0485A)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    !unlocked
                        ? 'Daily dungeon: reach wave 6'
                        : cleared
                        ? 'Daily dungeon cleared'
                        : 'Daily dungeon • $tries tries left',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Row(
              children: [
                const Icon(Icons.flag, size: 12, color: color),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    m == null
                        ? 'Weekly chain complete'
                        : 'Mission ${p.missions.step + 1}/${MissionConfig.chainLength}: ${ChallengeConfig.describe(m)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            if (m != null) ...[const SizedBox(height: 3), NeonBar(value: m.fraction, color: color, height: 3)],
          ],
        ),
      ),
    );
  }
}
