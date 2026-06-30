import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import 'tv_sidebar.dart';
import 'bottom_nav_bar.dart';

class MainNavigation extends StatefulWidget {
  final Widget child;
  final int currentIndex;
  final Function(int) onTabSelected;

  const MainNavigation({
    super.key,
    required this.child,
    required this.currentIndex,
    required this.onTabSelected,
  });

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  final FocusNode _sidebarFocusNode = FocusNode();

  @override
  void dispose() {
    _sidebarFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isTv = MediaQuery.of(context).size.width > 600;

    if (isTv) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: Row(
          children: [
            TvSidebar(
              currentIndex: widget.currentIndex,
              onSelected: widget.onTabSelected,
              focusNode: _sidebarFocusNode,
            ),
            Expanded(
              child: widget.child,
            ),
          ],
        ),
      );
    } else {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: widget.child,
        bottomNavigationBar: BottomNavBar(
          currentIndex: widget.currentIndex,
          onSelected: widget.onTabSelected,
        ),
      );
    }
  }
}
