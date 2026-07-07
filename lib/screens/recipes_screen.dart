import 'package:flutter/material.dart';

import '../main.dart';
import '../models/recipes.dart';
import '../theme.dart';

class RecipesScreen extends StatelessWidget {
  const RecipesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/lava_river_background_asset.webp',
              fit: BoxFit.cover),
          Container(color: const Color(0xCC0B0511)),
          SafeArea(
            child: Column(
              children: [
                _Header(title: 'RECIPE CODEX'),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 20),
                    itemCount: kRecipes.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, i) {
                      final r = kRecipes[i];
                      final locked = r.unlockLevel > gameState.level;
                      return _RecipeTile(recipe: r, locked: locked);
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final String title;
  const _Header({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 6, 14, 6),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_ios_new_rounded,
                color: VDColors.textBone),
          ),
          Text(title, style: VDText.title(size: 22, color: Colors.white)),
        ],
      ),
    );
  }
}

class _RecipeTile extends StatelessWidget {
  final Recipe recipe;
  final bool locked;
  const _RecipeTile({required this.recipe, required this.locked});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xCC1B0F1E),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: locked
              ? Colors.white.withValues(alpha: 0.1)
              : VDColors.emberOrange.withValues(alpha: 0.55),
          width: 1.2,
        ),
      ),
      child: Row(
        children: [
          Opacity(
            opacity: locked ? 0.25 : 1,
            child: SizedBox(
              width: 56,
              height: 56,
              child: Image.asset(recipe.resultAsset, fit: BoxFit.contain),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  locked ? '??? (Level ${recipe.unlockLevel})' : recipe.name,
                  style: VDText.title(
                      size: 18,
                      color: locked ? VDColors.textMuted : Colors.white),
                ),
                const SizedBox(height: 4),
                if (!locked)
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final m in recipe.ingredients)
                        _Ingredient(mat: materialById(m)),
                      _TempPill(target: recipe.targetTemp),
                    ],
                  )
                else
                  Text('Reach Level ${recipe.unlockLevel} to unlock',
                      style: VDText.body(
                          size: 12, color: VDColors.textMuted)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('+${recipe.reward}',
                  style: VDText.mono(size: 14, color: VDColors.goldGlow)),
              const Icon(Icons.monetization_on_rounded,
                  color: VDColors.goldGlow, size: 16),
            ],
          ),
        ],
      ),
    );
  }
}

class _Ingredient extends StatelessWidget {
  final OreMaterial mat;
  const _Ingredient({required this.mat});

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
              width: 16,
              height: 16,
              child: Image.asset(mat.asset, fit: BoxFit.contain)),
          const SizedBox(width: 4),
          Text(mat.name,
              style: VDText.body(size: 11, w: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _TempPill extends StatelessWidget {
  final double target;
  const _TempPill({required this.target});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: VDColors.hotOrange.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: VDColors.hotOrange.withValues(alpha: 0.7)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.thermostat_rounded,
              color: VDColors.hotOrange, size: 12),
          const SizedBox(width: 3),
          Text('${(target * 1200).toInt()}°C',
              style: VDText.body(
                  size: 11,
                  color: VDColors.hotOrange,
                  w: FontWeight.w800)),
        ],
      ),
    );
  }
}
