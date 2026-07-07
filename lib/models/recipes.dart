import 'package:flutter/material.dart';
import '../theme.dart';

enum MaterialId {
  stone,
  coal,
  silver,
  gold,
  blueCrystal,
  lavaCrystal,
  iceCrystal,
  darkCrystal,
}

class OreMaterial {
  final MaterialId id;
  final String name;
  final String asset;
  final int unlockLevel;
  final Color glow;

  const OreMaterial({
    required this.id,
    required this.name,
    required this.asset,
    required this.unlockLevel,
    required this.glow,
  });
}

const List<OreMaterial> kMaterials = [
  OreMaterial(
    id: MaterialId.stone,
    name: 'Stone',
    asset: 'assets/stone_ore_asset.webp',
    unlockLevel: 1,
    glow: Color(0xFF9AA0A6),
  ),
  OreMaterial(
    id: MaterialId.coal,
    name: 'Coal',
    asset: 'assets/coal_ore_asset.webp',
    unlockLevel: 1,
    glow: Color(0xFF5C5C66),
  ),
  OreMaterial(
    id: MaterialId.silver,
    name: 'Silver',
    asset: 'assets/silver_ore_asset.webp',
    unlockLevel: 2,
    glow: Color(0xFFDDE8F5),
  ),
  OreMaterial(
    id: MaterialId.gold,
    name: 'Gold',
    asset: 'assets/gold_ore_asset.webp',
    unlockLevel: 3,
    glow: VDColors.goldGlow,
  ),
  OreMaterial(
    id: MaterialId.blueCrystal,
    name: 'Azure Crystal',
    asset: 'assets/blue_crystal_cluster_asset.webp',
    unlockLevel: 4,
    glow: VDColors.coolBlue,
  ),
  OreMaterial(
    id: MaterialId.lavaCrystal,
    name: 'Ember Crystal',
    asset: 'assets/lava_crystal_cluster_asset.webp',
    unlockLevel: 5,
    glow: VDColors.hotOrange,
  ),
  OreMaterial(
    id: MaterialId.iceCrystal,
    name: 'Frost Prism',
    asset: 'assets/ice_magic_crystal_asset.webp',
    unlockLevel: 6,
    glow: Color(0xFFA9F0FF),
  ),
  OreMaterial(
    id: MaterialId.darkCrystal,
    name: 'Void Shard',
    asset: 'assets/dark_magic_crystal_asset.webp',
    unlockLevel: 7,
    glow: VDColors.magicPurple,
  ),
];

OreMaterial materialById(MaterialId id) =>
    kMaterials.firstWhere((m) => m.id == id);

class Recipe {
  final String name;
  final String resultAsset;
  final List<MaterialId> ingredients;
  /// 0..1 ideal temperature
  final double targetTemp;
  /// half-width tolerance (±)
  final double tolerance;
  final int reward;
  final int unlockLevel;

  const Recipe({
    required this.name,
    required this.resultAsset,
    required this.ingredients,
    required this.targetTemp,
    required this.tolerance,
    required this.reward,
    required this.unlockLevel,
  });
}

const List<Recipe> kRecipes = [
  Recipe(
    name: 'Stone Brick',
    resultAsset: 'assets/stone_ore_asset.webp',
    ingredients: [MaterialId.stone, MaterialId.stone],
    targetTemp: 0.28,
    tolerance: 0.15,
    reward: 25,
    unlockLevel: 1,
  ),
  Recipe(
    name: 'Coal Ember',
    resultAsset: 'assets/coal_ore_asset.webp',
    ingredients: [MaterialId.coal, MaterialId.coal],
    targetTemp: 0.52,
    tolerance: 0.14,
    reward: 40,
    unlockLevel: 1,
  ),
  Recipe(
    name: 'Silver Ingot',
    resultAsset: 'assets/metal_ingot_asset.webp',
    ingredients: [MaterialId.silver, MaterialId.coal],
    targetTemp: 0.60,
    tolerance: 0.12,
    reward: 80,
    unlockLevel: 2,
  ),
  Recipe(
    name: 'Gold Ingot',
    resultAsset: 'assets/metal_ingot_asset.webp',
    ingredients: [MaterialId.gold, MaterialId.coal],
    targetTemp: 0.70,
    tolerance: 0.12,
    reward: 130,
    unlockLevel: 3,
  ),
  Recipe(
    name: 'Frost Ingot',
    resultAsset: 'assets/metal_ingot_asset.webp',
    ingredients: [MaterialId.silver, MaterialId.iceCrystal],
    targetTemp: 0.35,
    tolerance: 0.10,
    reward: 210,
    unlockLevel: 6,
  ),
  Recipe(
    name: 'Mithril Ingot',
    resultAsset: 'assets/metal_ingot_asset.webp',
    ingredients: [
      MaterialId.silver,
      MaterialId.gold,
      MaterialId.blueCrystal,
    ],
    targetTemp: 0.78,
    tolerance: 0.10,
    reward: 320,
    unlockLevel: 4,
  ),
  Recipe(
    name: 'Obsidian Shard',
    resultAsset: 'assets/dark_magic_crystal_asset.webp',
    ingredients: [
      MaterialId.stone,
      MaterialId.coal,
      MaterialId.lavaCrystal,
    ],
    targetTemp: 0.88,
    tolerance: 0.10,
    reward: 260,
    unlockLevel: 5,
  ),
  Recipe(
    name: 'Molten Orb',
    resultAsset: 'assets/molten_lava_orb_asset.webp',
    ingredients: [MaterialId.lavaCrystal, MaterialId.lavaCrystal],
    targetTemp: 0.94,
    tolerance: 0.08,
    reward: 380,
    unlockLevel: 5,
  ),
  Recipe(
    name: 'Void Ingot',
    resultAsset: 'assets/metal_ingot_asset.webp',
    ingredients: [
      MaterialId.gold,
      MaterialId.darkCrystal,
      MaterialId.coal,
    ],
    targetTemp: 0.85,
    tolerance: 0.09,
    reward: 500,
    unlockLevel: 7,
  ),
];
