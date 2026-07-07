import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../main.dart';
import '../models/recipes.dart';
import '../theme.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with TickerProviderStateMixin {
  final _rng = math.Random();

  late Recipe _order;
  final List<MaterialId> _thrown = [];
  double _temperature = 0.5;
  bool _smelting = false;
  bool _showResult = false;
  bool _perfect = false;
  bool _fail = false;
  int _reward = 0;
  int _combo = 0;

  late final AnimationController _bubble;
  late final AnimationController _smoke;
  late final AnimationController _flame;
  late final AnimationController _smelt;
  late final AnimationController _shake;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
    ]);
    _bubble = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
    _smoke = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    )..repeat();
    _flame = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _smelt = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    _shake = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    gameState.addListener(_onGs);
    _newOrder();
  }

  void _onGs() => setState(() {});

  @override
  void dispose() {
    gameState.removeListener(_onGs);
    _bubble.dispose();
    _smoke.dispose();
    _flame.dispose();
    _smelt.dispose();
    _shake.dispose();
    super.dispose();
  }

  String? _lastOrderName;
  void _newOrder() {
    final available =
        kRecipes.where((r) => r.unlockLevel <= gameState.level).toList();
    Recipe next;
    do {
      next = available[_rng.nextInt(available.length)];
    } while (available.length > 1 && next.name == _lastOrderName);
    _lastOrderName = next.name;
    setState(() {
      _order = next;
      _thrown.clear();
      _showResult = false;
      _fail = false;
      _perfect = false;
      _reward = 0;
      _temperature = 0.35 + _rng.nextDouble() * 0.3;
      _smelting = false;
      _smelt.reset();
    });
  }

  List<OreMaterial> get _availableMaterials => kMaterials
      .where((m) => m.unlockLevel <= gameState.level)
      .toList(growable: false);

  bool _requiredMatches() {
    if (_thrown.length != _order.ingredients.length) return false;
    final need = List<MaterialId>.from(_order.ingredients);
    for (final m in _thrown) {
      final i = need.indexOf(m);
      if (i == -1) return false;
      need.removeAt(i);
    }
    return need.isEmpty;
  }

  double get _tempDelta => (_temperature - _order.targetTemp).abs();
  bool get _tempPerfect => _tempDelta <= _order.tolerance * 0.35;
  bool get _tempGood => _tempDelta <= _order.tolerance;

  void _throw(MaterialId id) {
    if (_smelting || _showResult) return;
    if (_thrown.length >= 5) return;
    setState(() => _thrown.add(id));
  }

  void _removeThrown(int i) {
    if (_smelting || _showResult) return;
    setState(() => _thrown.removeAt(i));
  }

  Future<void> _smeltNow() async {
    if (_smelting || _thrown.isEmpty) return;
    setState(() => _smelting = true);
    _smelt.reset();
    await _smelt.forward();
    if (!mounted) return;
    final matches = _requiredMatches();
    if (!matches || !_tempGood) {
      _shake.forward(from: 0);
      gameState.penalty();
      setState(() {
        _fail = true;
        _showResult = true;
        _smelting = false;
        _combo = 0;
      });
      return;
    }
    _perfect = _tempPerfect;
    _reward = _order.reward + (_perfect ? (_order.reward * 0.5).round() : 0);
    _combo = _perfect ? _combo + 1 : 0;
    final xp = 40 + _order.ingredients.length * 15 + (_perfect ? 30 : 0);
    gameState.grant(reward: _reward, gainedXp: xp, perfect: _perfect);
    setState(() {
      _showResult = true;
      _smelting = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/lava_canyon_background_asset.webp',
            fit: BoxFit.cover,
          ),
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xCC0B0511),
                  Color(0x660B0511),
                  Color(0xEE0B0511),
                ],
                stops: [0.0, 0.35, 1.0],
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                _HudBar(
                  onBack: () => Navigator.of(context).maybePop(),
                  combo: _combo,
                ),
                _OrderCard(order: _order),
                const SizedBox(height: 6),
                Expanded(
                  child: _ForgeArea(
                    thrown: _thrown,
                    onRemove: _removeThrown,
                    bubble: _bubble,
                    smoke: _smoke,
                    flame: _flame,
                    smelt: _smelt,
                    shake: _shake,
                    temperature: _temperature,
                    smelting: _smelting,
                  ),
                ),
                _TemperatureBar(
                  value: _temperature,
                  target: _order.targetTemp,
                  tolerance: _order.tolerance,
                  onChanged: _smelting || _showResult
                      ? null
                      : (v) => setState(() => _temperature = v),
                ),
                const SizedBox(height: 6),
                _MaterialsTray(
                  materials: _availableMaterials,
                  onTap: _throw,
                ),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 14),
                  child: _SmeltButton(
                    enabled: !_smelting && !_showResult && _thrown.isNotEmpty,
                    onTap: _smeltNow,
                  ),
                ),
              ],
            ),
          ),
          if (_showResult)
            _ResultOverlay(
              order: _order,
              perfect: _perfect,
              fail: _fail,
              reward: _reward,
              onCollect: _newOrder,
            ),
        ],
      ),
    );
  }
}

class _HudBar extends StatelessWidget {
  final VoidCallback onBack;
  final int combo;
  const _HudBar({required this.onBack, required this.combo});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 14, 6),
      child: Row(
        children: [
          IconButton(
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back_ios_new_rounded,
                color: VDColors.textBone),
          ),
          const Spacer(),
          if (combo >= 2)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                color: VDColors.hotOrange.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(20),
                boxShadow: const [
                  BoxShadow(color: Color(0xAAFF7A18), blurRadius: 16),
                ],
              ),
              child: Text('$combo× COMBO',
                  style: VDText.body(
                      size: 12, color: Colors.white, w: FontWeight.w900)),
            ),
          _hudChip(
            icon: Icons.workspace_premium_rounded,
            color: VDColors.goldGlow,
            text: 'LVL ${gameState.level}',
          ),
          const SizedBox(width: 8),
          _hudChip(
            icon: Icons.monetization_on_rounded,
            color: VDColors.goldGlow,
            text: '${gameState.coins}',
          ),
        ],
      ),
    );
  }

  Widget _hudChip({
    required IconData icon,
    required Color color,
    required String text,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xCC0B0511),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: color.withValues(alpha: 0.55),
          width: 1,
        ),
      ),
      child: Row(children: [
        Icon(icon, color: color, size: 16),
        const SizedBox(width: 4),
        Text(text, style: VDText.mono(size: 12)),
      ]),
    );
  }
}

class _OrderCard extends StatelessWidget {
  final Recipe order;
  const _OrderCard({required this.order});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        color: const Color(0xCC0B0511),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: VDColors.emberOrange.withValues(alpha: 0.7),
          width: 1.4,
        ),
        boxShadow: const [
          BoxShadow(color: Color(0x66FF7A18), blurRadius: 20, spreadRadius: -4),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFF1B0F1E),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: VDColors.goldGlow.withValues(alpha: 0.4),
              ),
            ),
            child: Image.asset(order.resultAsset, fit: BoxFit.contain),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const Icon(Icons.assignment_rounded,
                      color: VDColors.goldGlow, size: 14),
                  const SizedBox(width: 4),
                  Text('ORDER',
                      style: VDText.body(
                          size: 11,
                          color: VDColors.goldGlow,
                          w: FontWeight.w900)),
                ]),
                const SizedBox(height: 2),
                Text(order.name,
                    style: VDText.title(size: 20, color: Colors.white)),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final m in order.ingredients)
                      _MiniIngredient(mat: materialById(m)),
                  ],
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('+${order.reward}',
                  style: VDText.mono(size: 16, color: VDColors.goldGlow)),
              const Icon(Icons.monetization_on_rounded,
                  color: VDColors.goldGlow, size: 18),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniIngredient extends StatelessWidget {
  final OreMaterial mat;
  const _MiniIngredient({required this.mat});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: mat.glow.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: mat.glow.withValues(alpha: 0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: Image.asset(mat.asset, fit: BoxFit.contain),
          ),
          const SizedBox(width: 4),
          Text(mat.name,
              style: VDText.body(size: 11, w: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _ForgeArea extends StatelessWidget {
  final List<MaterialId> thrown;
  final void Function(int) onRemove;
  final AnimationController bubble;
  final AnimationController smoke;
  final AnimationController flame;
  final AnimationController smelt;
  final AnimationController shake;
  final double temperature;
  final bool smelting;

  const _ForgeArea({
    required this.thrown,
    required this.onRemove,
    required this.bubble,
    required this.smoke,
    required this.flame,
    required this.smelt,
    required this.shake,
    required this.temperature,
    required this.smelting,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: shake,
      builder: (_, child) {
        final dx = math.sin(shake.value * math.pi * 6) *
            (1.0 - shake.value) *
            10;
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: LayoutBuilder(
        builder: (context, c) {
          final smelterSize = c.maxWidth * 0.72;
          return Stack(
            alignment: Alignment.center,
            children: [
              // Rising smoke
              _RisingSmoke(controller: smoke, size: c.biggest),
              // Volcanic Smelter
              Align(
                alignment: const Alignment(0, 0.30),
                child: SizedBox(
                  width: smelterSize,
                  height: smelterSize,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      _FlameGlow(
                        controller: flame,
                        temperature: temperature,
                        size: smelterSize,
                      ),
                      Image.asset(
                        'assets/volcanic_smelter_asset.webp',
                        fit: BoxFit.contain,
                      ),
                      // Materials floating inside molten pool
                      _MoltenPool(
                        controller: bubble,
                        thrown: thrown,
                        onRemove: onRemove,
                        smelting: smelting,
                        smelt: smelt,
                        size: smelterSize,
                      ),
                    ],
                  ),
                ),
              ),
              if (smelting)
                Positioned(
                  bottom: 12,
                  left: 22,
                  right: 22,
                  child: _SmeltProgress(smelt: smelt),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _RisingSmoke extends StatelessWidget {
  final Animation<double> controller;
  final Size size;
  const _RisingSmoke({required this.controller, required this.size});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (_, __) {
        return Stack(
          children: List.generate(3, (i) {
            final t = ((controller.value + i / 3) % 1.0);
            final y = size.height * (0.55 - 0.55 * t);
            final x = size.width * (0.35 + 0.3 * math.sin(t * math.pi * 2 + i));
            return Positioned(
              left: x - 60,
              top: y,
              child: Opacity(
                opacity: (1 - t) * 0.35,
                child: Image.asset(
                  'assets/smoke_cloud_asset.webp',
                  width: 120,
                  height: 120,
                  fit: BoxFit.contain,
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

class _FlameGlow extends StatelessWidget {
  final Animation<double> controller;
  final double temperature;
  final double size;
  const _FlameGlow({
    required this.controller,
    required this.temperature,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (_, __) {
        final base = 0.25 + 0.55 * temperature;
        final pulse = base + 0.08 * controller.value;
        final color = Color.lerp(
          VDColors.coolBlue,
          VDColors.hotOrange,
          temperature,
        )!;
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: pulse.clamp(0.0, 1.0)),
                blurRadius: 90 + 30 * temperature,
                spreadRadius: -20,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MoltenPool extends StatelessWidget {
  final Animation<double> controller;
  final List<MaterialId> thrown;
  final void Function(int) onRemove;
  final bool smelting;
  final Animation<double> smelt;
  final double size;
  const _MoltenPool({
    required this.controller,
    required this.thrown,
    required this.onRemove,
    required this.smelting,
    required this.smelt,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([controller, smelt]),
      builder: (_, __) {
        final poolRadius = size * 0.18;
        return SizedBox(
          width: size,
          height: size,
          child: Stack(
            children: [
              for (int i = 0; i < thrown.length; i++)
                _floatingMat(i, poolRadius),
            ],
          ),
        );
      },
    );
  }

  Widget _floatingMat(int i, double poolRadius) {
    final mat = materialById(thrown[i]);
    final angle = (i / math.max(1, thrown.length)) * math.pi * 2 +
        controller.value * math.pi * 2;
    final r = poolRadius * (0.55 + 0.15 * math.sin(controller.value * math.pi * 2 + i));
    final dx = r * math.cos(angle);
    final dy = r * math.sin(angle) * 0.55; // ellipse
    // Melt: shrink as smelt progresses.
    final s = 1.0 - (smelting ? Curves.easeIn.transform(smelt.value) : 0.0);
    if (s <= 0.02) return const SizedBox.shrink();
    return Align(
      alignment: const Alignment(0, 0.18),
      child: Transform.translate(
        offset: Offset(dx, dy),
        child: GestureDetector(
          onTap: smelting ? null : () => onRemove(i),
          child: Transform.scale(
            scale: s * 0.9,
            child: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: mat.glow.withValues(alpha: 0.75),
                    blurRadius: 22,
                    spreadRadius: -2,
                  ),
                ],
              ),
              child: Image.asset(mat.asset, fit: BoxFit.contain),
            ),
          ),
        ),
      ),
    );
  }
}

class _SmeltProgress extends StatelessWidget {
  final Animation<double> smelt;
  const _SmeltProgress({required this.smelt});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: smelt,
      builder: (_, __) => Column(
        children: [
          Text('SMELTING…',
              style: VDText.body(
                  size: 12,
                  color: VDColors.goldGlow,
                  w: FontWeight.w900)),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Container(
              height: 12,
              decoration: BoxDecoration(
                color: const Color(0xAA000000),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: VDColors.goldGlow),
              ),
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: smelt.value,
                child: Container(
                  decoration: const BoxDecoration(gradient: VDColors.hotBar),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultOverlay extends StatelessWidget {
  final Recipe order;
  final bool perfect;
  final bool fail;
  final int reward;
  final VoidCallback onCollect;
  const _ResultOverlay({
    required this.order,
    required this.perfect,
    required this.fail,
    required this.reward,
    required this.onCollect,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: GestureDetector(
        onTap: onCollect,
        child: Container(
          color: const Color(0xCC000000),
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!fail)
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: (perfect
                                ? VDColors.goldGlow
                                : VDColors.hotOrange)
                            .withValues(alpha: 0.7),
                        blurRadius: 60,
                        spreadRadius: 4,
                      ),
                    ],
                  ),
                  child: Image.asset(order.resultAsset,
                      width: 140, height: 140, fit: BoxFit.contain),
                )
              else
                Icon(Icons.report_gmailerrorred_rounded,
                    size: 100, color: VDColors.lavaRed.withValues(alpha: 0.9)),
              const SizedBox(height: 12),
              Text(
                fail
                    ? 'RECIPE FAILED'
                    : perfect
                        ? 'PERFECT!'
                        : 'SUCCESS',
                style: VDText.title(
                    size: 30,
                    color: fail
                        ? VDColors.lavaRed
                        : (perfect ? VDColors.goldGlow : Colors.white)),
              ),
              const SizedBox(height: 6),
              if (!fail)
                Text('${order.name}   +$reward coins',
                    style: VDText.mono(size: 16))
              else
                Text('Wrong materials or bad temperature',
                    style: VDText.body(
                        size: 13, color: VDColors.textMuted)),
              const SizedBox(height: 22),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 22, vertical: 12),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFF7A18), Color(0xFFB4180F)],
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: VDColors.goldGlow, width: 1.5),
                ),
                child: Text('TAP TO CONTINUE',
                    style: VDText.body(
                        size: 14,
                        color: Colors.white,
                        w: FontWeight.w900)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TemperatureBar extends StatelessWidget {
  final double value;
  final double target;
  final double tolerance;
  final ValueChanged<double>? onChanged;
  const _TemperatureBar({
    required this.value,
    required this.target,
    required this.tolerance,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        decoration: BoxDecoration(
          color: const Color(0xCC0B0511),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: VDColors.hotOrange.withValues(alpha: 0.55), width: 1.2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.thermostat_rounded,
                    color: VDColors.hotOrange, size: 18),
                const SizedBox(width: 4),
                Text('TEMPERATURE',
                    style: VDText.body(
                        size: 12,
                        color: VDColors.hotOrange,
                        w: FontWeight.w900)),
                const Spacer(),
                Text('${(value * 1200).toInt()}°C',
                    style: VDText.mono(size: 13)),
              ],
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 26,
              child: LayoutBuilder(
                builder: (context, c) {
                  final w = c.maxWidth;
                  final targetX = w * target;
                  final tolW = w * tolerance * 2;
                  return Stack(
                    children: [
                      Positioned.fill(
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 9),
                          decoration: BoxDecoration(
                            gradient: VDColors.hotBar,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ),
                      Positioned(
                        left: targetX - tolW / 2,
                        top: 4,
                        bottom: 4,
                        width: tolW,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.32),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.9),
                              width: 1.4,
                            ),
                          ),
                        ),
                      ),
                      SliderTheme(
                        data: SliderThemeData(
                          trackHeight: 0,
                          activeTrackColor: Colors.transparent,
                          inactiveTrackColor: Colors.transparent,
                          thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 12,
                              elevation: 4),
                          thumbColor: Colors.white,
                          overlayShape: SliderComponentShape.noOverlay,
                        ),
                        child: Slider(
                          value: value.clamp(0.0, 1.0),
                          onChanged: onChanged,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MaterialsTray extends StatelessWidget {
  final List<OreMaterial> materials;
  final void Function(MaterialId) onTap;
  const _MaterialsTray({required this.materials, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 82,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        scrollDirection: Axis.horizontal,
        itemCount: materials.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final m = materials[i];
          return GestureDetector(
            onTap: () => onTap(m.id),
            child: Container(
              width: 66,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xCC1B0F1E),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: m.glow.withValues(alpha: 0.7),
                  width: 1.4,
                ),
                boxShadow: [
                  BoxShadow(
                    color: m.glow.withValues(alpha: 0.35),
                    blurRadius: 12,
                    spreadRadius: -2,
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Image.asset(m.asset, fit: BoxFit.contain),
                  ),
                  Text(m.name.toUpperCase(),
                      overflow: TextOverflow.ellipsis,
                      style: VDText.body(size: 9, w: FontWeight.w900)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SmeltButton extends StatelessWidget {
  final bool enabled;
  final VoidCallback onTap;
  const _SmeltButton({required this.enabled, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: Container(
          height: 58,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(
              colors: [Color(0xFFFFC24A), Color(0xFFFF4A00), Color(0xFF7B0F0A)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            border: Border.all(color: VDColors.goldGlow, width: 2),
            boxShadow: enabled
                ? const [
                    BoxShadow(color: Color(0xAAFF4A00), blurRadius: 22),
                  ]
                : [],
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.local_fire_department_rounded,
                  color: Colors.white),
              const SizedBox(width: 8),
              Text('SMELT',
                  style: VDText.title(size: 22, color: Colors.white)),
            ],
          ),
        ),
      ),
    );
  }
}
