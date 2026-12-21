import '../media/media_item.dart';

/// One title in the JellyLab Spotlight: the item, when it last got something
/// new, and whether that was new episodes of a series added earlier.
class JellyLabSpot {
  const JellyLabSpot({required this.item, this.added, this.newEpisodes = false});

  final MediaItem item;
  final DateTime? added;
  final bool newEpisodes;
}
