import 'package:flutter/material.dart';
import '../widgets/main_navigation.dart';
import 'home_screen.dart';
import 'search_screen.dart';
import 'settings_screen.dart';
import 'auth_screen.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = 0;

  final List<Widget> _screens = [
    const HomeScreen(),
    const SearchScreen(),
    const AuthScreen(),
    const SettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return MainNavigation(
      currentIndex: _currentIndex,
      onTabSelected: (index) {
        setState(() {
          _currentIndex = index;
        });
      },
      child: IndexedStack(
        index: _currentIndex,
        children: _screens.asMap().entries.map((entry) {
          return ExcludeFocus(
            excluding: _currentIndex != entry.key,
            child: entry.value,
          );
        }).toList(),
      ),
    );
  }
}
