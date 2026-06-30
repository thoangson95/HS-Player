import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../data/models/channel.dart';
import '../../providers/providers.dart';
import '../../core/constants/app_colors.dart';
import 'player_screen.dart';

class EpisodeGroup {
  final String baseName;
  final List<Channel> servers;
  EpisodeGroup(this.baseName, this.servers);
}

class MovieDetailScreen extends ConsumerStatefulWidget {
  final String title;
  final List<Channel> episodes;
  final String? preferredServerKeyword;

  const MovieDetailScreen({super.key, required this.title, required this.episodes, this.preferredServerKeyword});

  @override
  ConsumerState<MovieDetailScreen> createState() => _MovieDetailScreenState();
}

class _MovieDetailScreenState extends ConsumerState<MovieDetailScreen> {
  String? _selectedTab;
  bool _isAscending = true;
  int _chunkIndex = 0;
  static const int _chunkSize = 20;

  static final RegExp _groupRegex = RegExp(r'^(.*?)(?:\s*(?:\((.*?(?:vietsub|thuyết minh|lồng tiếng|phụ đề|sub).*?)\)|\[(.*?(?:vietsub|thuyết minh|lồng tiếng|phụ đề|sub).*?)\]))?$', caseSensitive: false);
  static final RegExp _nameRegex = RegExp(r'^(.*?)(?:\s*(?:\((.*)\)|\[(.*)\]))?$');

  void _onEpisodeSelect(BuildContext context, EpisodeGroup group, List<Channel> tabEpisodes) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PlayerScreen(
          channelId: group.servers.first.id,
          streamUrl: group.servers.first.streamUrl,
          relatedServers: group.servers,
          allEpisodes: tabEpisodes,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.episodes.isEmpty) return const Scaffold(body: Center(child: Text('Không có dữ liệu')));

    String poster = '';
    for (var ep in widget.episodes) {
      if (ep.logo.isNotEmpty) {
        poster = ep.logo;
        break;
      } else if (ep.groupLogo.isNotEmpty) {
        poster = ep.groupLogo;
        break;
      }
    }

    // Group by Tab Name
    final Map<String, List<Channel>> tabGroups = {};
    
    for (var ep in widget.episodes) {
      final match = _groupRegex.firstMatch(ep.groupTitle);
      final t1 = match?.group(2)?.trim();
      final t2 = match?.group(3)?.trim();
      String tabName = (t1 != null && t1.isNotEmpty) ? t1 : ((t2 != null && t2.isNotEmpty) ? t2 : 'Mặc định');
      if (!tabGroups.containsKey(tabName)) {
        tabGroups[tabName] = [];
      }
      tabGroups[tabName]!.add(ep);
    }

    final tabs = tabGroups.keys.toList();
    if (_selectedTab == null) {
      if (widget.preferredServerKeyword != null) {
        _selectedTab = tabs.firstWhere(
          (t) => t.toLowerCase().contains(widget.preferredServerKeyword!.toLowerCase()),
          orElse: () => tabs.first,
        );
      } else {
        _selectedTab = tabs.first;
      }
    } else if (!tabs.contains(_selectedTab)) {
      _selectedTab = tabs.first;
    }

    final currentTabEpisodes = tabGroups[_selectedTab!]!;

    // Group episodes by name for the selected tab
    final Map<String, List<Channel>> groupedEpisodes = {};
    for (var ep in currentTabEpisodes) {
      String rawName = ep.name;
      if (rawName.toLowerCase().startsWith(widget.title.toLowerCase())) {
        rawName = rawName.substring(widget.title.length).trim();
        if (rawName.startsWith('-')) {
          rawName = rawName.substring(1).trim();
        }
      }
      final match = _nameRegex.firstMatch(rawName);
      String baseName = rawName;
      if (match != null) {
        baseName = match.group(1)?.trim() ?? rawName;
      }
      if (!groupedEpisodes.containsKey(baseName)) {
        groupedEpisodes[baseName] = [];
      }
      groupedEpisodes[baseName]!.add(ep);
    }
    
    var groups = groupedEpisodes.entries.map((e) => EpisodeGroup(e.key, e.value)).toList();
    if (!_isAscending) {
      groups = groups.reversed.toList();
    }

    final totalChunks = (groups.length / _chunkSize).ceil();
    if (_chunkIndex >= totalChunks && totalChunks > 0) _chunkIndex = totalChunks - 1;

    final startIndex = _chunkIndex * _chunkSize;
    final endIndex = min(startIndex + _chunkSize, groups.length);
    final displayedGroups = groups.sublist(startIndex, endIndex);

    final chunkDropdownItems = List.generate(totalChunks, (index) {
      final s = index * _chunkSize + 1;
      final e = min((index + 1) * _chunkSize, groups.length);
      return DropdownMenuItem(
        value: index,
        child: Text('$s-$e', style: const TextStyle(color: Colors.white, fontSize: 14)),
      );
    });

    return Scaffold(
      backgroundColor: AppColors.background,
      body: CustomScrollView(
        slivers: [
          const SliverAppBar(
            pinned: true,
            backgroundColor: Colors.transparent,
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.title,
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  const SizedBox(height: 24),
                  
                  // Controls Row
                  Row(
                    children: [
                      // Server Dropdown
                      if (tabs.length > 1)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: Colors.white10,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _selectedTab,
                              dropdownColor: AppColors.surface,
                              items: tabs.map((t) => DropdownMenuItem(
                                value: t,
                                child: Text(t, style: const TextStyle(color: Colors.white, fontSize: 14)),
                              )).toList(),
                              onChanged: (val) {
                                if (val != null) setState(() { _selectedTab = val; _chunkIndex = 0; });
                              },
                            ),
                          ),
                        ),
                      if (tabs.length > 1) const SizedBox(width: 8),
                      
                      // Chunk Dropdown
                      if (totalChunks > 1)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: Colors.white10,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<int>(
                              value: _chunkIndex,
                              dropdownColor: AppColors.surface,
                              items: chunkDropdownItems,
                              onChanged: (val) {
                                if (val != null) setState(() => _chunkIndex = val);
                              },
                            ),
                          ),
                        ),
                      if (totalChunks > 1) const SizedBox(width: 8),
                      
                      // Sort Button
                      InkWell(
                        onTap: () => setState(() => _isAscending = !_isAscending),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                          decoration: BoxDecoration(
                            color: Colors.white10,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            "Tập ${_isAscending ? '↑' : '↓'}",
                            style: const TextStyle(color: Colors.white, fontSize: 14),
                          ),
                        ),
                      ),
                      
                      const Spacer(),
                      Text('${groups.length} Tập', style: const TextStyle(color: Colors.white70)),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
          
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final group = displayedGroups[index];
                return ListTile(
                  leading: const Icon(Icons.play_arrow, color: Colors.white),
                  title: Text(group.baseName, style: const TextStyle(color: Colors.white)),
                  onTap: () => _onEpisodeSelect(context, group, currentTabEpisodes),
                );
              },
              childCount: displayedGroups.length,
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 80)), // For FAB
        ],
      ),
    );
  }
}
