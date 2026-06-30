import 'package:flutter/material.dart';
import '../../data/models/channel.dart';
import '../widgets/movie_card.dart';
import 'movie_detail_screen.dart';

class CategoryScreen extends StatelessWidget {
  final String title;
  final List<MapEntry<String, List<Channel>>> entries;
  final String? preferredServerKeyword;

  const CategoryScreen({
    super.key,
    required this.title,
    required this.entries,
    this.preferredServerKeyword,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
      ),
      body: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: MediaQuery.of(context).size.width > 600 ? 5 : 3,
          childAspectRatio: 0.65,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
        ),
        itemCount: entries.length,
        itemBuilder: (context, index) {
          final entry = entries[index];
          return MovieCard(
            episodes: entry.value,
            title: entry.key,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => MovieDetailScreen(
                    title: entry.key,
                    episodes: entry.value,
                    preferredServerKeyword: preferredServerKeyword,
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
