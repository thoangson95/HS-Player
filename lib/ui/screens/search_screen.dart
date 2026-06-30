import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/channel.dart';
import '../../providers/providers.dart';
import '../widgets/search_bar_widget.dart';
import '../widgets/movie_card.dart';
import 'movie_detail_screen.dart';

class SearchScreen extends ConsumerWidget {
  const SearchScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = ref.watch(searchQueryProvider);
    final searchAll = ref.watch(searchAllSourcesProvider);
    final results = ref.watch(searchResultsProvider);
    final playlists = ref.watch(playlistsProvider);

    // Build UI based on searchAll state
    Widget content;
    if (results.isEmpty) {
      content = const Center(child: Text('Không tìm thấy kết quả.'));
    } else if (!searchAll) {
      // Normal grid view for current source
      content = GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: MediaQuery.of(context).size.width > 600 ? 5 : 3, // Changed to 3 for mobile to look better
          childAspectRatio: 0.65,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
        ),
        itemCount: results.length,
        itemBuilder: (context, index) {
          final title = results.keys.elementAt(index);
          final episodes = results[title]!;
          return _buildMovieCard(context, title, episodes);
        },
      );
    } else {
      // Group by Playlist for all sources
      final Map<String, Map<String, List<Channel>>> groupedByPlaylist = {};
      
      for (final entry in results.entries) {
        final title = entry.key;
        final episodes = entry.value;
        if (episodes.isNotEmpty) {
          final pId = episodes.first.playlistId;
          final pName = playlists.firstWhere((p) => p.id == pId, orElse: () => playlists.first).name;
          
          if (!groupedByPlaylist.containsKey(pName)) {
            groupedByPlaylist[pName] = {};
          }
          groupedByPlaylist[pName]![title] = episodes;
        }
      }

      content = ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: groupedByPlaylist.length,
        itemBuilder: (context, index) {
          final pName = groupedByPlaylist.keys.elementAt(index);
          final playlistResults = groupedByPlaylist[pName]!;
          
          return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    pName,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.orange),
                  ),
                ),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: MediaQuery.of(context).size.width > 600 ? 5 : 3,
                    childAspectRatio: 0.65,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                  ),
                  itemCount: playlistResults.length,
                  itemBuilder: (context, gridIndex) {
                    final title = playlistResults.keys.elementAt(gridIndex);
                    final episodes = playlistResults[title]!;
                    return _buildMovieCard(context, title, episodes);
                  },
                ),
                const SizedBox(height: 24),
              ],
            );
        },
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Tìm kiếm')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: SearchBarWidget(
              query: query,
              onSubmitted: (val) => ref.read(searchQueryProvider.notifier).state = val,
              searchAll: searchAll,
              onToggleSearchAll: (val) => ref.read(searchAllSourcesProvider.notifier).state = val,
            ),
          ),
          Expanded(child: content),
        ],
      ),
    );
  }

  Widget _buildMovieCard(BuildContext context, String title, List<Channel> episodes) {
    return MovieCard(
      episodes: episodes,
      title: title,
      onTap: () {
        Navigator.push(context, MaterialPageRoute(builder: (_) => MovieDetailScreen(title: title, episodes: episodes)));
      },
    );
  }
}
