import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../main.dart';
import '../theme.dart';
import 'game_screen.dart';
import 'recipes_screen.dart';
import 'web_page_screen.dart';

class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
    ]);
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
    gameState.addListener(_onGs);
  }

  void _onGs() => setState(() {});

  @override
  void dispose() {
    gameState.removeListener(_onGs);
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/volcanic_forge_background_asset.webp',
            fit: BoxFit.cover,
          ),
          Container(color: const Color(0x66000000)),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
              child: Column(
                children: [
                  _TopBar(),
                  const Spacer(),
                  ScaleTransition(
                    scale: Tween(begin: 0.98, end: 1.02).animate(
                      CurvedAnimation(parent: _pulse, curve: Curves.easeInOut),
                    ),
                    child: Image.asset(
                      'assets/Volcano_Dash_logo_asset.webp',
                      width: MediaQuery.of(context).size.width * 0.86,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const Spacer(flex: 2),
                  _PlayButton(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const GameScreen()),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _SecondaryButton(
                    icon: Icons.menu_book_rounded,
                    label: 'Recipes',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const RecipesScreen(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _SecondaryButton(
                          icon: Icons.shield_moon_rounded,
                          label: 'Privacy Policy',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const WebPageScreen(
                                title: 'Privacy Policy',
                                url:
                                    'https://volcanodaash.com/privacy-policy.html',
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _SecondaryButton(
                          icon: Icons.support_agent_rounded,
                          label: 'Support',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const WebPageScreen(
                                title: 'Support',
                                url:
                                    'https://volcanodaash.com/support.html',
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xB30B0511),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: VDColors.goldGlow.withValues(alpha: 0.35),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          _stat(
            icon: Icons.workspace_premium_rounded,
            color: VDColors.goldGlow,
            label: 'LVL ${gameState.level}',
          ),
          const SizedBox(width: 12),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: gameState.xp / gameState.xpPerLevel,
                backgroundColor: const Color(0xFF2A1424),
                valueColor: const AlwaysStoppedAnimation(VDColors.emberOrange),
                minHeight: 8,
              ),
            ),
          ),
          const SizedBox(width: 12),
          _stat(
            icon: Icons.monetization_on_rounded,
            color: VDColors.goldGlow,
            label: '${gameState.coins}',
          ),
        ],
      ),
    );
  }

  Widget _stat({required IconData icon, required Color color, required String label}) {
    return Row(
      children: [
        Icon(icon, color: color, size: 18),
        const SizedBox(width: 5),
        Text(label, style: VDText.mono(size: 13)),
      ],
    );
  }
}

class _PlayButton extends StatelessWidget {
  final VoidCallback onTap;
  const _PlayButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 72,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(
            colors: [Color(0xFFFFC24A), Color(0xFFFF4A00), Color(0xFFB4180F)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          boxShadow: [
            BoxShadow(
              color: VDColors.hotOrange.withValues(alpha: 0.7),
              blurRadius: 28,
              spreadRadius: -2,
            ),
          ],
          border: Border.all(
            color: VDColors.goldGlow.withValues(alpha: 0.9),
            width: 2,
          ),
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.local_fire_department_rounded,
                color: Colors.white, size: 28),
            const SizedBox(width: 10),
            Text(
              'FIRE UP THE FORGE',
              style: VDText.title(size: 22, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}

class _SecondaryButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _SecondaryButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 56,
        decoration: BoxDecoration(
          color: const Color(0xCC1B0F1E),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: VDColors.emberOrange.withValues(alpha: 0.6),
            width: 1.4,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: VDColors.emberOrange, size: 22),
            const SizedBox(width: 8),
            Text(label,
                style: VDText.body(
                    size: 15,
                    color: VDColors.textBone,
                    w: FontWeight.w800)),
          ],
        ),
      ),
    );
  }
}
