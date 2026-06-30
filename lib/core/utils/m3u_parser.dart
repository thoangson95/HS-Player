import '../../data/models/channel.dart';

class M3uParser {
  // Biên dịch RegExp một lần duy nhất để tối ưu tốc độ x10
  static final _tvgIdRegex = RegExp(r'tvg-id="([^"]*)"');
  static final _tvgNameRegex = RegExp(r'tvg-name="([^"]*)"');
  static final _groupTitleRegex = RegExp(r'group-title="([^"]*)"');
  static final _logoRegex = RegExp(r'tvg-logo="([^"]*)"');
  static final _groupLogoRegex = RegExp(r'group-logo="([^"]*)"');

  static List<Channel> parse(String m3uContent, String playlistId) {
    final List<Channel> channels = [];
    final lines = m3uContent.split('\n');
    
    String currentExtInf = '';
    int sortOrder = 0;

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      
      if (line.isEmpty) continue;
      
      if (line.startsWith('#EXTINF:')) {
        currentExtInf = line;
      } else if (line.startsWith('http') && currentExtInf.isNotEmpty) {
        
        final tvgIdMatch = _tvgIdRegex.firstMatch(currentExtInf);
        final tvgId = tvgIdMatch != null && tvgIdMatch.groupCount >= 1 ? tvgIdMatch.group(1) ?? '' : '';

        final tvgNameMatch = _tvgNameRegex.firstMatch(currentExtInf);
        final tvgName = tvgNameMatch != null && tvgNameMatch.groupCount >= 1 ? tvgNameMatch.group(1) ?? '' : '';

        final groupTitleMatch = _groupTitleRegex.firstMatch(currentExtInf);
        final groupTitle = groupTitleMatch != null && groupTitleMatch.groupCount >= 1 ? groupTitleMatch.group(1) ?? '' : '';

        final logoMatch = _logoRegex.firstMatch(currentExtInf);
        final logo = logoMatch != null && logoMatch.groupCount >= 1 ? logoMatch.group(1) ?? '' : '';

        final groupLogoMatch = _groupLogoRegex.firstMatch(currentExtInf);
        final groupLogo = groupLogoMatch != null && groupLogoMatch.groupCount >= 1 ? groupLogoMatch.group(1) ?? '' : '';
        
        // Extract fallback name (after the comma)
        String fallbackName = 'Unknown Channel';
        final commaIndex = currentExtInf.indexOf(',');
        if (commaIndex != -1 && commaIndex + 1 < currentExtInf.length) {
          fallbackName = currentExtInf.substring(commaIndex + 1).trim();
        }

        final channel = Channel(
          id: tvgId.isNotEmpty ? tvgId : '${playlistId}_$sortOrder', // Bỏ Uuid().v4() tốn CPU
          name: tvgName.isNotEmpty ? tvgName : fallbackName,
          groupTitle: groupTitle.isNotEmpty ? groupTitle : 'Khác',
          logo: logo,
          groupLogo: groupLogo,
          streamUrl: line,
          playlistId: playlistId,
          sortOrder: sortOrder++,
        );
        
        channels.add(channel);
        currentExtInf = '';
      }
    }
    
    return channels;
  }
}
