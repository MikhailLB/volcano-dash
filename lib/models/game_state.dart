import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class GameState extends ChangeNotifier {
  int coins = 0;
  int level = 1;
  int xp = 0;
  int perfectStreak = 0;

  int get xpPerLevel => 200 + level * 60;

  static const _kCoins = 'vd_coins';
  static const _kLevel = 'vd_level';
  static const _kXp = 'vd_xp';

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    coins = p.getInt(_kCoins) ?? 0;
    level = p.getInt(_kLevel) ?? 1;
    xp = p.getInt(_kXp) ?? 0;
    notifyListeners();
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setInt(_kCoins, coins);
    await p.setInt(_kLevel, level);
    await p.setInt(_kXp, xp);
  }

  void grant({required int reward, required int gainedXp, required bool perfect}) {
    coins += reward;
    xp += gainedXp;
    perfectStreak = perfect ? perfectStreak + 1 : 0;
    while (xp >= xpPerLevel) {
      xp -= xpPerLevel;
      level += 1;
    }
    _save();
    notifyListeners();
  }

  void penalty() {
    perfectStreak = 0;
    coins = (coins - 5).clamp(0, 999999);
    _save();
    notifyListeners();
  }
}
