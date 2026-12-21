part of '../../jellyfin_client.dart';

/// JellyLab home rows, the same queries the JellyLab web theme uses
/// (github.com/XyPeRNuB/JellyLab, theme/jellylab.js), so the app and the
/// browser show the same Spotlight and Top 10.
mixin _JellyLabMethods on _JellyfinClientInternals {
  Map<String, dynamic> _jellyLabQuery(Map<String, dynamic> extra) => {
    'userId': connection.userId,
    'Recursive': 'true',
    'Fields': _hubRowFields,
    'EnableTotalRecordCount': 'false',
    ...jellyfinImageQueryParameters,
    ...extra,
  };

  /// The 12 newest additions: series by when they last got new episodes,
  /// movies by when they were added, merged newest first. Only titles with
  /// backdrop art, since the Spotlight is built from it.
  Future<List<MediaItem>> fetchJellyLabSpotlight({int limit = 12}) async {
    final rows = await Future.wait([
      _safeFetchItemsArray(
        '/Items',
        _jellyLabQuery({
          'IncludeItemTypes': 'Series',
          'SortBy': 'DateLastContentAdded,DateCreated',
          'SortOrder': 'Descending',
          'Limit': '$limit',
          'HasBackdrop': 'true',
          'Fields': '$_hubRowFields,DateLastContentAdded',
        }),
      ),
      _safeFetchItemsArray(
        '/Items',
        _jellyLabQuery({
          'IncludeItemTypes': 'Movie',
          'SortBy': 'DateCreated',
          'SortOrder': 'Descending',
          'Limit': '$limit',
          'HasBackdrop': 'true',
        }),
      ),
    ]);
    DateTime stamp(Map<String, dynamic> j) =>
        DateTime.tryParse('${j['DateLastContentAdded'] ?? j['DateCreated'] ?? ''}') ?? DateTime(1970);
    final merged = [...rows[0], ...rows[1]]..sort((a, b) => stamp(b).compareTo(stamp(a)));
    return _mapItems(merged.take(limit)).toList(growable: false);
  }

  /// The ten best-rated series and movies on the server.
  Future<List<MediaItem>> fetchJellyLabTop10() async {
    final rows = await _safeFetchItemsArray(
      '/Items',
      _jellyLabQuery({
        'IncludeItemTypes': 'Series,Movie',
        'SortBy': 'CommunityRating,SortName',
        'SortOrder': 'Descending',
        'Limit': '10',
        'HasCommunityRating': 'true',
      }),
    );
    return _mapItems(rows).toList(growable: false);
  }
}
