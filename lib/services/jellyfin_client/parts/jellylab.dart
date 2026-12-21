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
  Future<List<JellyLabSpot>> fetchJellyLabSpotlight({int limit = 12}) async {
    final fields = '$_hubRowFields,DateLastContentAdded,Genres,ChildCount';
    final rows = await Future.wait([
      _safeFetchItemsArray(
        '/Items',
        _jellyLabQuery({
          'IncludeItemTypes': 'Series',
          'SortBy': 'DateLastContentAdded,DateCreated',
          'SortOrder': 'Descending',
          'Limit': '$limit',
          'HasBackdrop': 'true',
          'Fields': fields,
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
          'Fields': fields,
        }),
      ),
    ]);
    DateTime? date(Object? v) => v is String ? DateTime.tryParse(v) : null;
    final spots = <JellyLabSpot>[];
    for (final json in [...rows[0], ...rows[1]]) {
      final item = _mapItem(json);
      if (item == null) continue;
      final created = date(json['DateCreated']);
      final added = date(json['DateLastContentAdded']) ?? created;
      final newEpisodes =
          json['Type'] == 'Series' && created != null && added != null && added.difference(created).inHours > 24;
      spots.add(JellyLabSpot(item: item, added: added, newEpisodes: newEpisodes));
    }
    final epoch = DateTime(1970);
    spots.sort((a, b) => (b.added ?? epoch).compareTo(a.added ?? epoch));
    return spots.take(limit).toList(growable: false);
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
        'Fields': '$_hubRowFields,Genres,ChildCount',
      }),
    );
    return _mapItems(rows).toList(growable: false);
  }
}
