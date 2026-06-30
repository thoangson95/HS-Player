import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';

import 'data/models/playlist.dart';
import 'data/models/channel.dart';
import 'data/models/watch_history.dart';
import 'data/models/app_settings.dart';
import 'data/models/movie_skip_settings.dart';
import 'ui/screens/main_screen.dart';
import 'core/constants/app_colors.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Set preferred orientations
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Khởi tạo Firebase (sẽ không crash nếu chưa có google-services.json nếu chạy trên web/macos, nhưng Android sẽ cần)
  try {
    await Firebase.initializeApp();
  } catch (e) {
    print("Firebase init failed (maybe missing config): $e");
  }

  // Initialize Hive
  await Hive.initFlutter();
  
  // Register Adapters
  Hive.registerAdapter(PlaylistAdapter());
  Hive.registerAdapter(ChannelAdapter());
  Hive.registerAdapter(WatchHistoryAdapter());
  Hive.registerAdapter(AppSettingsAdapter());
  Hive.registerAdapter(MovieSkipSettingsAdapter());
  
  // Open Boxes
  if (!Hive.isBoxOpen('playlists')) await Hive.openBox<Playlist>('playlists');
  if (!Hive.isBoxOpen('channels')) await Hive.openBox<Channel>('channels');
  if (!Hive.isBoxOpen('watch_history')) await Hive.openBox<WatchHistory>('watch_history');
  if (!Hive.isBoxOpen('app_settings')) await Hive.openBox<AppSettings>('app_settings');
  if (!Hive.isBoxOpen('skip_settings')) await Hive.openBox<MovieSkipSettings>('skip_settings');
  if (!Hive.isBoxOpen('auth')) await Hive.openBox('auth');

  runApp(
    const ProviderScope(
      child: MyApp(),
    ),
  );
}

final GlobalKey<ScaffoldMessengerState> rootScaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'IPTV Stream',
      scaffoldMessengerKey: rootScaffoldMessengerKey,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        primaryColor: AppColors.primary,
        scaffoldBackgroundColor: AppColors.background,
        colorScheme: const ColorScheme.dark(
          primary: AppColors.primary,
          surface: AppColors.surface,
          secondary: AppColors.accent,
        ),
        focusColor: Colors.white.withOpacity(0.25),
        hoverColor: Colors.white.withOpacity(0.1),
        highlightColor: Colors.white.withOpacity(0.25),
        textButtonTheme: TextButtonThemeData(
          style: ButtonStyle(
            overlayColor: MaterialStateProperty.resolveWith<Color?>(
              (Set<MaterialState> states) {
                if (states.contains(MaterialState.focused)) return Colors.white.withOpacity(0.25);
                return null;
              },
            ),
            shape: MaterialStateProperty.resolveWith<OutlinedBorder?>(
              (Set<MaterialState> states) {
                if (states.contains(MaterialState.focused)) {
                  return RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: const BorderSide(color: Colors.white, width: 2),
                  );
                }
                return RoundedRectangleBorder(borderRadius: BorderRadius.circular(8));
              },
            ),
          ),
        ),
        iconButtonTheme: IconButtonThemeData(
          style: ButtonStyle(
            overlayColor: MaterialStateProperty.resolveWith<Color?>(
              (Set<MaterialState> states) {
                if (states.contains(MaterialState.focused)) return Colors.white.withOpacity(0.25);
                return null;
              },
            ),
            shape: MaterialStateProperty.resolveWith<OutlinedBorder?>(
              (Set<MaterialState> states) {
                if (states.contains(MaterialState.focused)) {
                  return RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: const BorderSide(color: Colors.white, width: 2),
                  );
                }
                return const CircleBorder();
              },
            ),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ButtonStyle(
            overlayColor: MaterialStateProperty.resolveWith<Color?>(
              (Set<MaterialState> states) {
                if (states.contains(MaterialState.focused)) return Colors.white.withOpacity(0.25);
                return null;
              },
            ),
            shape: MaterialStateProperty.resolveWith<OutlinedBorder?>(
              (Set<MaterialState> states) {
                if (states.contains(MaterialState.focused)) {
                  return RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: const BorderSide(color: Colors.white, width: 3),
                  );
                }
                return RoundedRectangleBorder(borderRadius: BorderRadius.circular(8));
              },
            ),
          ),
        ),
        useMaterial3: true,
        fontFamily: 'Roboto', // Phù hợp với UI sạch sẽ
      ),
      home: const MainScreen(),
    );
  }
}
