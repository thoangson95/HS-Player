import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/constants/app_colors.dart';

class TvSidebar extends StatefulWidget {
  final int currentIndex;
  final Function(int) onSelected;
  final FocusNode focusNode;

  const TvSidebar({
    super.key,
    required this.currentIndex,
    required this.onSelected,
    required this.focusNode,
  });

  @override
  State<TvSidebar> createState() => _TvSidebarState();
}

class _TvSidebarState extends State<TvSidebar> {
  bool _isExpanded = false;
  
  final FocusNode _homeFocus = FocusNode();
  final FocusNode _searchFocus = FocusNode();
  final FocusNode _accountFocus = FocusNode();
  final FocusNode _settingsFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _setupFocusRouting(_homeFocus, null, _searchFocus);
    _setupFocusRouting(_searchFocus, _homeFocus, _accountFocus);
    _setupFocusRouting(_accountFocus, _searchFocus, _settingsFocus);
    _setupFocusRouting(_settingsFocus, _accountFocus, null);
  }

  void _setupFocusRouting(FocusNode node, FocusNode? up, FocusNode? down) {
    node.onKeyEvent = (FocusNode n, KeyEvent event) {
      if (event is KeyDownEvent || event.runtimeType.toString().contains('RawKeyDownEvent')) {
        if (event.logicalKey == LogicalKeyboardKey.arrowUp && up != null) {
          up.requestFocus();
          return KeyEventResult.handled;
        }
        if (event.logicalKey == LogicalKeyboardKey.arrowDown && down != null) {
          down.requestFocus();
          return KeyEventResult.handled;
        }
      }
      return KeyEventResult.ignored;
    };
  }

  @override
  void dispose() {
    _homeFocus.dispose();
    _searchFocus.dispose();
    _accountFocus.dispose();
    _settingsFocus.dispose();
    super.dispose();
  }

  void _onFocusChange(bool hasFocus) {
    setState(() {
      _isExpanded = hasFocus;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: _isExpanded ? 250 : 61,
      decoration: BoxDecoration(
        color: AppColors.background.withOpacity(_isExpanded ? 0.95 : 0.8),
        border: const Border(right: BorderSide(color: AppColors.surfaceHighlight, width: 1)),
      ),
      child: Focus(
        focusNode: widget.focusNode,
        onFocusChange: _onFocusChange,
        child: Column(
            children: [
              const SizedBox(height: 32),
              _SidebarItem(
                focusNode: _homeFocus,
                icon: Icons.home_filled,
                label: 'Trang chủ',
                isSelected: widget.currentIndex == 0,
                isExpanded: _isExpanded,
                onTap: () => widget.onSelected(0),
              ),
              _SidebarItem(
                focusNode: _searchFocus,
                icon: Icons.search,
                label: 'Tìm kiếm',
                isSelected: widget.currentIndex == 1,
                isExpanded: _isExpanded,
                onTap: () => widget.onSelected(1),
              ),
              _SidebarItem(
                focusNode: _accountFocus,
                icon: Icons.account_circle_outlined,
                label: 'Tài khoản',
                isSelected: widget.currentIndex == 2,
                isExpanded: _isExpanded,
                onTap: () => widget.onSelected(2),
              ),
              const Spacer(),
              _SidebarItem(
                focusNode: _settingsFocus,
                icon: Icons.settings,
                label: 'Cài đặt',
                isSelected: widget.currentIndex == 3,
                isExpanded: _isExpanded,
                onTap: () => widget.onSelected(3),
              ),
              const SizedBox(height: 32),
            ],
          ),
      ),
    );
  }
}

class _SidebarItem extends StatefulWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final bool isExpanded;
  final VoidCallback onTap;
  final bool autofocus;
  final FocusNode? focusNode;

  const _SidebarItem({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.isExpanded,
    required this.onTap,
    this.autofocus = false,
    this.focusNode,
  });

  @override
  State<_SidebarItem> createState() => _SidebarItemState();
}

class _SidebarItemState extends State<_SidebarItem> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final color = widget.isSelected ? AppColors.accent : AppColors.textSecondary;
    final bgColor = _isHovered 
        ? Colors.white.withOpacity(0.2) // Increased from 0.1 to 0.2 for better visibility
        : (widget.isSelected ? Colors.white.withOpacity(0.05) : Colors.transparent);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        onTap: widget.onTap,
        onHover: (value) => setState(() => _isHovered = value),
        onFocusChange: (value) => setState(() => _isHovered = value),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 18),
          decoration: BoxDecoration(
            color: bgColor,
            border: _isHovered 
                ? Border.all(color: Colors.white, width: 2)
                : Border.all(color: Colors.transparent, width: 2),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Icon(widget.icon, color: _isHovered ? Colors.white : color, size: 24),
              if (widget.isExpanded) ...[
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    widget.label,
                    style: TextStyle(
                      color: _isHovered ? Colors.white : color,
                      fontSize: 16,
                      fontWeight: widget.isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ),
              ]
            ],
          ),
        ),
      ),
    );
  }
}
