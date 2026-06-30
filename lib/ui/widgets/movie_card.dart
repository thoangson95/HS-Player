import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../data/models/channel.dart';
import '../../core/constants/app_colors.dart';
import 'common/focusable_card.dart';

class MovieCard extends StatelessWidget {
  static final RegExp _groupTitleRegex = RegExp(r'^(.*?)(?:\s*(?:\((.*?(?:vietsub|thuyết minh|lồng tiếng|phụ đề|sub).*?)\)|\[(.*?(?:vietsub|thuyết minh|lồng tiếng|phụ đề|sub).*?)\]))?$', caseSensitive: false);
  static final RegExp _nameRegex = RegExp(r'^(.*?)(?:\s*(?:\((.*)\)|\[(.*)\]))?$');

  final List<Channel> episodes;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool isCompact;
  final String? title;
  final String? badgeText;
  final double? progress; // e.g. 0.0 to 1.0
  final bool autofocus;

  const MovieCard({
    super.key,
    required this.episodes,
    required this.onTap,
    this.onLongPress,
    this.isCompact = false,
    this.title,
    this.badgeText,
    this.progress,
    this.autofocus = false,
  });

  @override
  Widget build(BuildContext context) {
    if (episodes.isEmpty) return const SizedBox.shrink();
    final firstChannel = episodes.first;
    
    // Analyze episodes for badges
    bool hasVietsub = false;
    bool hasThuyetMinh = false;
    bool hasLongTieng = false;
    final Set<String> uniqueEpisodes = {};
    
    for (var ep in episodes) {
      final t = ep.groupTitle.toLowerCase();
      if (!hasVietsub && (t.contains('vietsub') || t.contains('phụ đề') || t.contains('sub'))) hasVietsub = true;
      if (!hasThuyetMinh && t.contains('thuyết minh')) hasThuyetMinh = true;
      if (!hasLongTieng && t.contains('lồng tiếng')) hasLongTieng = true;
      
      String rawName = ep.name;
      final gtMatch = _groupTitleRegex.firstMatch(ep.groupTitle);
      String movieTitle = gtMatch?.group(1)?.trim() ?? ep.groupTitle;
      
      if (rawName.toLowerCase().startsWith(movieTitle.toLowerCase())) {
        rawName = rawName.substring(movieTitle.length).trim();
        if (rawName.startsWith('-')) rawName = rawName.substring(1).trim();
      }

      final match = _nameRegex.firstMatch(rawName);
      final baseName = match != null ? match.group(1)?.trim() : rawName;
      uniqueEpisodes.add(baseName ?? rawName);
    }

    return FocusableCard(
      autofocus: autofocus,
      onTap: onTap,
      onLongPress: onLongPress,
      width: double.infinity,
      height: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                  ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: CachedNetworkImage(
                    imageUrl: firstChannel.logo,
                    fit: BoxFit.cover,
                    memCacheHeight: 400, // Optimize memory for fast scrolling on TV
                    errorWidget: (context, url, error) => Container(
                      color: AppColors.surfaceHighlight,
                      child: const Icon(Icons.movie, size: 50, color: AppColors.textSecondary),
                    ),
                  ),
                ),
                Positioned(
                  top: 8,
                  left: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.9),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      badgeText ?? '${uniqueEpisodes.length} Tập',
                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                  ),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (hasLongTieng) _badge('Lồng tiếng', Colors.green),
                      if (hasThuyetMinh) _badge('Thuyết minh', Colors.orange),
                      if (hasVietsub) _badge('Vietsub', Colors.blue),
                    ],
                  ),
                ),
                if (progress != null)
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: LinearProgressIndicator(
                      value: progress,
                      backgroundColor: Colors.white24,
                      valueColor: const AlwaysStoppedAnimation<Color>(AppColors.accent),
                      minHeight: 4,
                    ),
                  ),
              ],
            ),
          ),
          if (isCompact) ...[
            const SizedBox(height: 8),
            Text(
              title ?? firstChannel.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
          ] else ...[
            Container(
              padding: const EdgeInsets.all(8),
              alignment: Alignment.center,
              child: Text(
                title ?? firstChannel.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                textAlign: TextAlign.center,
              ),
            ),
          ]
        ],
      ),
    );
  }

  Widget _badge(String text, Color color) {
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.9),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white),
      ),
    );
  }
}
