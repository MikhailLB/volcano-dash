import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'models/game_state.dart';
import 'screens/loading_screen.dart';
import 'screens/menu_screen.dart';
import 'theme.dart';

final GameState gameState = GameState();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF0B0511),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  await gameState.load();
  runApp(const VolcanoDashApp());
}

class VolcanoDashApp extends StatelessWidget {
  const VolcanoDashApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Volcano Dash',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: VDColors.deepBlack,
        colorScheme: ColorScheme.fromSeed(
          seedColor: VDColors.hotOrange,
          brightness: Brightness.dark,
          surface: VDColors.obsidian,
        ),
        fontFamily: 'Roboto',
      ),
      home: const LoadingScreen(
        next: MenuScreen(),
      ),
    );
  }
}
