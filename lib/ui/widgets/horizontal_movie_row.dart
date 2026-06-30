import 'package:flutter/material.dart';
import '../../data/models/channel.dart';
import '../../core/constants/app_colors.dart';
import 'movie_card.dart';

class HorizontalMovieRow extends StatelessWidget {
  final String title;
  final List<MapEntry<String, List<Channel>>>? entries;
  final List<Channel>? movies;
  final Function(MapEntry<String, List<Channel>>)? onEntryTap;
  final Function(Channel)? onMovieTap;
  final Function(MapEntry<String, List<Channel>>)? onEntryLongPress;
  final Function(Channel)? onMovieLongPress;
  final VoidCallback? onViewAll;
  final bool autofocus;

  const HorizontalMovieRow({
    super.key,
    required this.title,
    this.entries,
    this.movies,
    this.onEntryTap,
    this.onMovieTap,
    this.onEntryLongPress,
    this.onMovieLongPress,
    this.onViewAll,
    this.autofocus = false,
  }) : assert(entries != null || movies != null, 'Must provide either entries or movies');

  @override
  Widget build(BuildContext context) {
    final int itemCount = entries?.length ?? movies?.length ?? 0;
    if (itemCount == 0) return const SizedBox.shrink();

    final isTv = MediaQuery.of(context).size.width > 600;
    // Tỉ lệ kích thước giống CloudStream (Poster dọc 2:3)
    final double cardWidth = isTv ? 140 : 110;
    final double cardHeight = cardWidth * 1.5;
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (onViewAll != null)
                TextButton(
                  onPressed: onViewAll,
                  style: Theme.of(context).textButtonTheme.style?.copyWith(
                    padding: MaterialStateProperty.all(const EdgeInsets.symmetric(horizontal: 8, vertical: 4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(color: AppColors.textPrimary, fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(width: 8),
                      const Icon(Icons.arrow_forward_ios, size: 16, color: AppColors.textSecondary),
                    ],
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Text(
                    title,
                    style: const TextStyle(color: AppColors.textPrimary, fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(
          height: cardHeight + 40, // +40 for title text below poster
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12.0),
            itemExtent: cardWidth + 8.0, // Tối ưu hoá cuộn mượt cho danh sách
            itemCount: itemCount,
            itemBuilder: (context, index) {
              final isEntry = entries != null;
              String? customTitle;
              String? badgeText;
              if (!isEntry) {
                final channel = movies![index];
                badgeText = channel.name; // e.g. "Tập 180"
                final match = RegExp(r'^(.*?)(?:\s*(?:\((.*?(?:vietsub|thuyết minh|lồng tiếng|phụ đề|sub).*?)\)|\[(.*?(?:vietsub|thuyết minh|lồng tiếng|phụ đề|sub).*?)\]))?$', caseSensitive: false).firstMatch(channel.groupTitle);
                customTitle = match?.group(1)?.trim() ?? channel.groupTitle;
              }

              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4.0),
                child: SizedBox(
                  width: cardWidth,
                  child: MovieCard(
                    autofocus: index == 0 && autofocus,
                    episodes: isEntry ? entries![index].value : [movies![index]],
                    title: isEntry ? entries![index].key : customTitle,
                    badgeText: badgeText,
                    progress: !isEntry ? movies![index].progress : null,
                    isCompact: true,
                    onTap: () {
                      if (isEntry && onEntryTap != null) {
                        onEntryTap!(entries![index]);
                      } else if (!isEntry && onMovieTap != null) {
                        onMovieTap!(movies![index]);
                      }
                    },
                    onLongPress: () {
                      if (isEntry && onEntryLongPress != null) {
                        onEntryLongPress!(entries![index]);
                      } else if (!isEntry && onMovieLongPress != null) {
                        onMovieLongPress!(movies![index]);
                      }
                    },
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
