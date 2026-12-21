import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../media/media_item.dart';
import '../media/media_item_types.dart';
import '../media/media_server_client.dart';
import '../utils/media_image_helper.dart';
import '../utils/media_navigation_helper.dart';
import '../widgets/app_icon.dart';
import '../widgets/clickable_cursor.dart';
import '../widgets/optimized_media_image.dart';
import '../utils/video_player_navigation.dart';
import 'jellylab_spot.dart';

/// JellyLab colours, the same as the JellyLab web theme.
abstract final class JellyLabColors {
  static const crimson = Color(0xFFE5233B);
  static const crimsonText = Color(0xFFEF2D45);
  static const panel = Color(0xFF121216);
  static const muted = Color(0xFF9898A4);
}

typedef JellyLabClientFor = MediaServerClient? Function(MediaItem item);

/// Small uppercase crimson label with a bar, the JellyLab section heading.
class JellyLabHeading extends StatelessWidget {
  const JellyLabHeading(this.eyebrow, this.title, {super.key, this.padding = const EdgeInsets.fromLTRB(24, 8, 24, 12)});

  final String eyebrow;
  final String title;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).colorScheme.onSurface;
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 4,
            height: 22,
            decoration: BoxDecoration(
              color: JellyLabColors.crimson,
              borderRadius: BorderRadius.circular(2),
              boxShadow: [BoxShadow(color: JellyLabColors.crimson.withValues(alpha: 0.6), blurRadius: 10)],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            eyebrow.toUpperCase(),
            style: const TextStyle(
              color: JellyLabColors.crimsonText,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.6,
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: text, fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.3),
            ),
          ),
        ],
      ),
    );
  }
}

/// The JellyLab Spotlight, as on the web theme: the newest additions on a 3D
/// wheel. The centre card faces you with a crimson glow; its neighbours turn
/// toward you behind it, dimmed. Drag it (flick to spin), use the arrows or
/// the arrow keys, or let it turn on its own every 8 seconds.
class JellyLabSpotlight extends StatefulWidget {
  const JellyLabSpotlight({super.key, required this.spots, required this.clientFor});

  final List<JellyLabSpot> spots;
  final JellyLabClientFor clientFor;

  @override
  State<JellyLabSpotlight> createState() => _JellyLabSpotlightState();
}

/// Where a card sits |d| places from the centre, from the web theme:
/// x (card widths), scale, turn (degrees), depth (px), brightness, opacity.
const _wheel = [
  [0.0, 1.0, 0.0, 0.0, 1.0, 1.0],
  [0.66, 0.8, 24.0, -120.0, 0.55, 1.0],
  [1.06, 0.66, 32.0, -260.0, 0.32, 1.0],
  [1.3, 0.5, 36.0, -400.0, 0.2, 0.0],
];
const _wheelNarrow = [
  [0.0, 1.0, 0.0, 0.0, 1.0, 1.0],
  [0.78, 0.8, 24.0, -120.0, 0.55, 1.0],
  [1.3, 0.66, 32.0, -260.0, 0.32, 1.0],
  [1.6, 0.5, 36.0, -400.0, 0.2, 0.0],
];

List<double> _wheelAt(double a, bool narrow) {
  final t = narrow ? _wheelNarrow : _wheel;
  final i = math.min(a.floor(), t.length - 2);
  final f = math.min(1.0, a - i);
  return [for (var k = 0; k < 6; k++) t[i][k] + (t[i + 1][k] - t[i][k]) * f];
}

class _JellyLabSpotlightState extends State<JellyLabSpotlight> with TickerProviderStateMixin {
  static const _turnEvery = Duration(seconds: 8);
  static const _ease = Cubic(0.2, 0.8, 0.2, 1);

  /// Position on the wheel; whole numbers are titles, unbounded both ways.
  late final AnimationController _pos = AnimationController.unbounded(vsync: this)..addListener(_onMove);
  late final AnimationController _progress = AnimationController(vsync: this, duration: _turnEvery)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) _go(_target + 1);
    });
  final _focus = FocusNode(debugLabel: 'jellylab_spotlight');
  int _target = 0;
  bool _hover = false;
  bool _dragging = false;
  double _dragUnit = 1;
  final Map<String, bool> _fav = {};
  double _wheelAcc = 0;
  DateTime _wheelLock = DateTime(0);

  int get _n => widget.spots.length;
  int _wrap(int i) => ((i % _n) + _n) % _n;
  int get _current => _wrap(_pos.value.round());

  /// The title in front, for tests.
  @visibleForTesting
  int get currentIndex => _current;

  @override
  void initState() {
    super.initState();
    _progress.forward();
  }

  @override
  void didUpdateWidget(JellyLabSpotlight old) {
    super.didUpdateWidget(old);
    if (old.spots.length != widget.spots.length) {
      _pos.value = 0;
      _target = 0;
      _restartProgress();
    }
  }

  @override
  void dispose() {
    _pos.dispose();
    _progress.dispose();
    _focus.dispose();
    super.dispose();
  }

  int _lastCurrent = -1;
  void _onMove() {
    // Rebuild every frame of a turn; the info panel follows the centre card.
    final c = _current;
    if (c != _lastCurrent) _lastCurrent = c;
    setState(() {});
  }

  void _restartProgress() {
    _progress.value = 0;
    if (!_hover && !_dragging) _progress.forward();
  }

  void _go(int to) {
    if (_n == 0) return;
    _target = to;
    _pos.animateTo(to.toDouble(), duration: const Duration(milliseconds: 700), curve: _ease);
    _restartProgress();
  }

  /// Go to title [index] the short way round.
  void _goToIndex(int index) {
    var d = ((index - _current) % _n + _n) % _n;
    if (d > _n / 2) d -= _n;
    _go(_pos.value.round() + d);
  }

  void _setHover(bool v) {
    _hover = v;
    if (v) {
      _progress.stop();
    } else if (!_dragging) {
      _progress.forward();
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
      _go(_target + 1);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      _go(_target - 1);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.enter || event.logicalKey == LogicalKeyboardKey.select) {
      _open(widget.spots[_current].item);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _open(MediaItem item) => navigateToMediaItem(context, item);

  /// Movies play; a series plays its next episode (details if there is none).
  Future<void> _play(MediaItem item) async {
    if (item.isMovie) {
      await navigateToMediaItem(context, item, playDirectly: true);
      return;
    }
    final client = widget.clientFor(item);
    MediaItem? next;
    try {
      next = (await client?.fetchItemWithOnDeck(item.id))?.onDeckEpisode;
    } catch (_) {}
    if (!mounted) return;
    if (next != null) {
      await navigateToVideoPlayer(context, metadata: next);
    } else {
      await navigateToMediaItem(context, item);
    }
  }

  bool _isFav(MediaItem item) => _fav[item.id] ?? item.isFavorite ?? false;

  Future<void> _toggleFav(MediaItem item) async {
    final next = !_isFav(item);
    setState(() => _fav[item.id] = next);
    try {
      await widget.clientFor(item)?.setFavorite(item, next);
    } catch (_) {
      if (mounted) setState(() => _fav[item.id] = !next);
    }
  }

  void _onSignal(PointerSignalEvent e) {
    if (e is! PointerScrollEvent) return;
    final dx = e.scrollDelta.dx.abs() > e.scrollDelta.dy.abs()
        ? e.scrollDelta.dx
        : (HardwareKeyboard.instance.isShiftPressed ? e.scrollDelta.dy : 0.0);
    if (dx == 0) return;
    GestureBinding.instance.pointerSignalResolver.register(e, (_) {
      if (DateTime.now().isBefore(_wheelLock)) return;
      _wheelAcc += dx;
      if (_wheelAcc.abs() > 40) {
        _go(_target + _wheelAcc.sign.toInt());
        _wheelAcc = 0;
        _wheelLock = DateTime.now().add(const Duration(milliseconds: 260));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final spots = widget.spots;
    if (spots.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        final narrow = width <= 800;
        final w = narrow ? width * 0.86 : math.min(width * 0.56, 880.0);
        final h = w * (narrow ? 0.62 : 0.56);
        final pos = _pos.value;
        final cards = <(double, Widget)>[];
        // Each title once, at its nearest place to the centre.
        for (var i = 0; i < spots.length; i++) {
          var d = (i - pos) % _n;
          if (d > _n / 2) d -= _n;
          final a = d.abs();
          if (a >= 3) continue;
          final s = d.sign;
          final v = _wheelAt(a, narrow);
          final m = Matrix4.identity()
            ..setEntry(3, 2, 1 / 1500)
            ..translateByDouble(s * v[0] * w, 0, -v[3], 1)
            ..rotateY(s * v[2] * math.pi / 180)
            ..scaleByDouble(v[1], v[1], 1, 1);
          final centre = a < 0.5;
          cards.add((
            a,
            Positioned(
              key: ValueKey(spots[i].item.id),
              left: (width - w) / 2,
              top: 22,
              width: w,
              height: h,
              // The turn goes outside everything that hit-tests against its own
              // box: taps must be checked where the card is drawn, not where it
              // would sit unturned (behind the centre card).
              child: Transform(
                alignment: Alignment.center,
                transform: m,
                child: IgnorePointer(
                  ignoring: a > 2.5,
                  child: Opacity(
                    opacity: v[5].clamp(0.0, 1.0),
                    child: _WheelCard(
                      spot: spots[i],
                      client: widget.clientFor(spots[i].item),
                      centre: centre,
                      settled: a < 0.02 && !_dragging,
                      dim: 1 - v[4],
                      narrow: narrow,
                      height: h,
                      progress: _progress,
                      favorite: _isFav(spots[i].item),
                      onTap: () => centre ? _open(spots[i].item) : _goToIndex(i),
                      onPlay: () => _play(spots[i].item),
                      onFav: () => _toggleFav(spots[i].item),
                      onInfo: () => _open(spots[i].item),
                    ),
                  ),
                ),
              ),
            ),
          ));
        }
        cards.sort((x, y) => y.$1.compareTo(x.$1));
        final current = spots[_current];
        return Focus(
          focusNode: _focus,
          onKeyEvent: _onKey,
          child: MouseRegion(
            onEnter: (_) => _setHover(true),
            onExit: (_) => _setHover(false),
            child: Listener(
              onPointerSignal: _onSignal,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                // Count the drag from where the finger went down, so the wheel
                // tracks it exactly (no lost slop at the start).
                dragStartBehavior: DragStartBehavior.down,
                onHorizontalDragStart: (_) {
                  _dragging = true;
                  _pos.stop();
                  _progress.stop();
                  _dragUnit = w * (narrow ? 0.78 : 0.66);
                  setState(() {});
                },
                onHorizontalDragUpdate: (e) {
                  _pos.value -= e.delta.dx / _dragUnit;
                },
                onHorizontalDragEnd: (e) {
                  _dragging = false;
                  final v = e.velocity.pixelsPerSecond.dx;
                  final fling = (-v * 0.22 / _dragUnit).clamp(-4.0, 4.0);
                  _go((_pos.value + fling).round());
                },
                onHorizontalDragCancel: () {
                  _dragging = false;
                  _go(_pos.value.round());
                },
                child: SizedBox(
                  height: 22 + h + 24 + 23,
                  child: Stack(
                    clipBehavior: Clip.hardEdge,
                    children: [
                      Positioned.fill(
                        child: _Ambient(item: current.item, client: widget.clientFor(current.item)),
                      ),
                      for (final c in cards) c.$2,
                      if (!narrow) ...[
                        Positioned(
                          left: 14,
                          top: 22 + h / 2 - 20,
                          child: _Arrow(icon: Symbols.chevron_left_rounded, onTap: () => _go(_target - 1)),
                        ),
                        Positioned(
                          right: 14,
                          top: 22 + h / 2 - 20,
                          child: _Arrow(icon: Symbols.chevron_right_rounded, onTap: () => _go(_target + 1)),
                        ),
                      ],
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 22 + h + 24,
                        child: _Dots(count: _n, index: _current, onTap: _goToIndex),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Ambient extends StatelessWidget {
  const _Ambient({required this.item, required this.client});

  final MediaItem item;
  final MediaServerClient? client;

  @override
  Widget build(BuildContext context) {
    final path = item.heroArtCandidates(containerAspectRatio: 16 / 9).firstOrNull;
    final bg = Theme.of(context).scaffoldBackgroundColor;
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (path != null)
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 900),
              child: ImageFiltered(
                key: ValueKey(path),
                imageFilter: ImageFilter.blur(sigmaX: 70, sigmaY: 70, tileMode: TileMode.decal),
                child: Opacity(
                  opacity: 0.3,
                  child: OptimizedMediaImage(
                    client: client,
                    imagePath: path,
                    imageType: ImageType.art,
                    width: 480,
                    height: 270,
                  ),
                ),
              ),
            ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [bg.withValues(alpha: 0), bg.withValues(alpha: 0.4), bg],
                stops: const [0, 0.75, 1],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _ago(DateTime when) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(when.year, when.month, when.day);
  final days = today.difference(day).inDays;
  if (days <= 0) return 'Today';
  if (days == 1) return 'Yesterday';
  if (days < 7) return '$days days ago';
  if (days < 14) return 'Last week';
  if (days < 60) return '${days ~/ 7} weeks ago';
  return '${days ~/ 30} months ago';
}

class _WheelCard extends StatelessWidget {
  const _WheelCard({
    required this.spot,
    required this.client,
    required this.centre,
    required this.settled,
    required this.dim,
    required this.narrow,
    required this.height,
    required this.progress,
    required this.favorite,
    required this.onTap,
    required this.onPlay,
    required this.onFav,
    required this.onInfo,
  });

  final JellyLabSpot spot;
  final MediaServerClient? client;
  final bool centre;
  final bool settled;
  final double dim;
  final bool narrow;
  final double height;
  final Animation<double> progress;
  final bool favorite;
  final VoidCallback onTap;
  final VoidCallback onPlay;
  final VoidCallback onFav;
  final VoidCallback onInfo;

  @override
  Widget build(BuildContext context) {
    final item = spot.item;
    final art = item.heroArtCandidates(containerAspectRatio: 16 / 9).firstOrNull;
    const radius = BorderRadius.all(Radius.circular(16));
    return ClickableCursor(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 700),
          decoration: BoxDecoration(
            borderRadius: radius,
            color: const Color(0xFF111111),
            border: Border.all(
              color: centre ? JellyLabColors.crimson : Colors.white.withValues(alpha: 0.1),
              width: centre ? 2 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.9),
                blurRadius: 70,
                spreadRadius: -24,
                offset: const Offset(0, 30),
              ),
              if (centre) ...[
                BoxShadow(color: JellyLabColors.crimson.withValues(alpha: 0.55), blurRadius: 60, spreadRadius: -6),
                BoxShadow(color: JellyLabColors.crimson.withValues(alpha: 0.4), blurRadius: 140, spreadRadius: -30),
              ],
            ],
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (art != null)
                  AnimatedScale(
                    duration: Duration(milliseconds: centre ? 8000 : 700),
                    curve: Curves.easeOut,
                    scale: centre ? 1.06 : 1,
                    child: OptimizedMediaImage(
                      client: client,
                      imagePath: art,
                      imageType: ImageType.art,
                      alignment: const Alignment(0, -0.5),
                    ),
                  ),
                // Side cards: dark from the bottom. Centre card: dark from the
                // left, where the info sits.
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 600),
                  opacity: settled ? 0 : 1,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x00060608), Color(0xD9060608)],
                        stops: [0.45, 1],
                      ),
                    ),
                  ),
                ),
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 600),
                  opacity: settled ? 1 : 0,
                  child: const Stack(
                    fit: StackFit.expand,
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0xF0060608), Color(0xB8060608), Color(0x1A060608), Color(0x00060608)],
                            stops: [0, 0.34, 0.66, 0.8],
                          ),
                        ),
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            colors: [Color(0x8C060608), Color(0x00060608)],
                            stops: [0, 0.4],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Neighbours show the title, centred at the bottom.
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 500),
                  opacity: settled ? 0 : 1,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(height * 0.14, 0, height * 0.14, height * 0.09),
                      child: _Logo(item: item, client: client, maxHeight: height * 0.3, centred: true),
                    ),
                  ),
                ),
                // Centre: the info panel.
                IgnorePointer(
                  ignoring: !settled,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 500),
                    opacity: settled ? 1 : 0,
                    child: AnimatedSlide(
                      duration: const Duration(milliseconds: 500),
                      offset: settled ? Offset.zero : const Offset(-0.03, 0),
                      child: _Info(
                        spot: spot,
                        client: client,
                        narrow: narrow,
                        height: height,
                        favorite: favorite,
                        onPlay: onPlay,
                        onFav: onFav,
                        onInfo: onInfo,
                      ),
                    ),
                  ),
                ),
                if (dim > 0.01)
                  IgnorePointer(
                    child: ColoredBox(color: Colors.black.withValues(alpha: dim)),
                  ),
                if (centre)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: AnimatedBuilder(
                      animation: progress,
                      builder: (context, _) => Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: settled ? progress.value : 0,
                          child: Container(
                            height: 3,
                            decoration: const BoxDecoration(
                              color: JellyLabColors.crimson,
                              boxShadow: [BoxShadow(color: JellyLabColors.crimson, blurRadius: 10)],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo({required this.item, required this.client, required this.maxHeight, this.centred = false});

  final MediaItem item;
  final MediaServerClient? client;
  final double maxHeight;
  final bool centred;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final maxW = box.maxWidth * (centred ? 0.7 : 0.92);
        return ClearLogoImage(
          client: client,
          logoPath: item.clearLogoPath,
          width: maxW,
          height: maxHeight,
          fallbackWidth: box.maxWidth,
          alignment: centred ? Alignment.bottomCenter : Alignment.centerLeft,
          fallbackBuilder: (context) => Align(
            alignment: centred ? Alignment.bottomCenter : Alignment.bottomLeft,
            child: Text(
              item.displayTitle.toUpperCase(),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: centred ? TextAlign.center : TextAlign.left,
              style: TextStyle(
                color: Colors.white,
                fontSize: maxHeight * (centred ? 0.34 : 0.42),
                height: 0.98,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.4,
                shadows: const [Shadow(color: Color(0xCC000000), blurRadius: 24, offset: Offset(0, 4))],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({
    required this.spot,
    required this.client,
    required this.narrow,
    required this.height,
    required this.favorite,
    required this.onPlay,
    required this.onFav,
    required this.onInfo,
  });

  final JellyLabSpot spot;
  final MediaServerClient? client;
  final bool narrow;
  final double height;
  final bool favorite;
  final VoidCallback onPlay;
  final VoidCallback onFav;
  final VoidCallback onInfo;

  @override
  Widget build(BuildContext context) {
    final item = spot.item;
    final kind = item.isMovie ? 'Film' : 'Series';
    final badge = spot.added == null
        ? 'New · $kind'
        : '${spot.newEpisodes ? 'New episodes' : 'Just added'} · ${_ago(spot.added!)} · $kind';
    final chips = <Widget>[
      if (item.year != null) _Chip('${item.year}', plain: true),
      if (item.contentRating != null) _Chip(item.contentRating!),
      if (item.isMovie && (item.durationMs ?? 0) > 0)
        _Chip(_runtime(item.durationMs!), plain: true)
      else if (!item.isMovie && (item.childCount ?? 0) > 0)
        _Chip('${item.childCount} ${item.childCount == 1 ? 'Season' : 'Seasons'}', plain: true),
      if (item.genres?.isNotEmpty ?? false) _Chip(item.genres!.take(2).join(' • ')),
      if (item.rating != null) _Chip(item.rating!.toStringAsFixed(1), star: true),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        final infoW = narrow ? box.maxWidth * 0.78 : math.min(box.maxWidth * 0.56, 470.0);
        return Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: EdgeInsets.only(left: box.maxWidth * (narrow ? 0.05 : 0.055)),
            child: SizedBox(
              width: infoW,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                    decoration: BoxDecoration(
                      color: JellyLabColors.crimson,
                      borderRadius: BorderRadius.circular(4),
                      boxShadow: [BoxShadow(color: JellyLabColors.crimson.withValues(alpha: 0.55), blurRadius: 18)],
                    ),
                    child: Text(
                      badge.toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.3,
                        height: 1.1,
                      ),
                    ),
                  ),
                  SizedBox(height: narrow ? 8 : 12),
                  SizedBox(
                    width: infoW,
                    height: height * (narrow ? 0.22 : 0.26),
                    child: _Logo(item: item, client: client, maxHeight: height * (narrow ? 0.22 : 0.26)),
                  ),
                  SizedBox(height: narrow ? 8 : 12),
                  Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: chips),
                  if (!narrow && (item.summary?.isNotEmpty ?? false)) ...[
                    const SizedBox(height: 12),
                    Text(
                      item.summary!,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Color(0xFFC9C9D2), fontSize: 13.8, height: 1.5),
                    ),
                  ],
                  SizedBox(height: narrow ? 10 : 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _WheelButton(
                        icon: Symbols.play_arrow_rounded,
                        label: 'Watch now',
                        primary: true,
                        narrow: narrow,
                        onTap: onPlay,
                      ),
                      _WheelButton(
                        icon: favorite ? Symbols.check_rounded : Symbols.add_rounded,
                        label: 'Favorite',
                        iconColor: favorite ? const Color(0xFFFF4A60) : null,
                        narrow: narrow,
                        onTap: onFav,
                      ),
                      if (!narrow)
                        _WheelButton(icon: Symbols.info_rounded, label: 'More info', narrow: narrow, onTap: onInfo),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  static String _runtime(int ms) {
    final m = (ms / 60000).round();
    return m >= 60 ? '${m ~/ 60}h ${m % 60}m' : '${m}m';
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.text, {this.plain = false, this.star = false});

  final String text;
  final bool plain;
  final bool star;

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(color: Color(0xFFD6D6DE), fontSize: 12.2, fontWeight: FontWeight.w600, height: 1.2);
    if (star) {
      return Text.rich(
        TextSpan(
          children: [
            const TextSpan(
              text: '★ ',
              style: TextStyle(color: Color(0xFFFFC53D)),
            ),
            TextSpan(
              text: text,
              style: style.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        style: style,
      );
    }
    return Container(
      padding: plain
          ? const EdgeInsets.symmetric(horizontal: 2)
          : const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: plain
          ? null
          : BoxDecoration(
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
            ),
      child: Text(text, style: style),
    );
  }
}

/// The web theme's square-ish uppercase button: crimson, or dark glass.
class _WheelButton extends StatefulWidget {
  const _WheelButton({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.narrow,
    this.primary = false,
    this.iconColor,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool narrow;
  final bool primary;
  final Color? iconColor;

  @override
  State<_WheelButton> createState() => _WheelButtonState();
}

class _WheelButtonState extends State<_WheelButton> {
  bool _hot = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.primary;
    return ClickableCursor(
      child: MouseRegion(
        onEnter: (_) => setState(() => _hot = true),
        onExit: (_) => setState(() => _hot = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: widget.narrow ? 34 : 38,
            padding: EdgeInsets.symmetric(horizontal: widget.narrow ? 11 : 15),
            decoration: BoxDecoration(
              color: p
                  ? (_hot ? const Color(0xFFFF3B52) : JellyLabColors.crimson)
                  : (_hot ? Colors.white.withValues(alpha: 0.14) : const Color(0x8C101014)),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: p
                    ? (_hot ? const Color(0xFFFF3B52) : JellyLabColors.crimson)
                    : Colors.white.withValues(alpha: _hot ? 0.5 : 0.28),
              ),
              boxShadow: p
                  ? [
                      BoxShadow(
                        color: JellyLabColors.crimson.withValues(alpha: 0.55),
                        blurRadius: 24,
                        spreadRadius: -6,
                        offset: const Offset(0, 8),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIcon(widget.icon, fill: 1, size: 16, color: widget.iconColor ?? Colors.white),
                const SizedBox(width: 7),
                Text(
                  widget.label.toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.8,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.95,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Arrow extends StatefulWidget {
  const _Arrow({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  State<_Arrow> createState() => _ArrowState();
}

class _ArrowState extends State<_Arrow> {
  bool _hot = false;

  @override
  Widget build(BuildContext context) {
    return ClickableCursor(
      child: MouseRegion(
        onEnter: (_) => setState(() => _hot = true),
        onExit: (_) => setState(() => _hot = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _hot ? JellyLabColors.crimson : const Color(0xBF101014),
              border: Border.all(color: _hot ? JellyLabColors.crimson : Colors.white.withValues(alpha: 0.14)),
            ),
            child: AppIcon(widget.icon, size: 20, color: Colors.white),
          ),
        ),
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index, required this.onTap});

  final int count;
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          ClickableCursor(
            child: GestureDetector(
              onTap: () => onTap(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 350),
                margin: const EdgeInsets.symmetric(horizontal: 3.5),
                width: i == index ? 22 : 7,
                height: 7,
                decoration: BoxDecoration(
                  color: i == index ? JellyLabColors.crimson : Colors.white.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The JellyLab Top 10: the best-rated titles as posters with a large
/// outlined rank number behind each one.
class JellyLabTop10 extends StatelessWidget {
  const JellyLabTop10({super.key, required this.items, required this.clientFor});

  final List<MediaItem> items;
  final JellyLabClientFor clientFor;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final w = MediaQuery.sizeOf(context).width;
    final posterW = w < 600 ? 108.0 : 148.0;
    final posterH = posterW * 1.5;
    final numberW = posterW * 0.62;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        JellyLabHeading('Top ${math.min(10, items.length)}', 'Best rated on your server'),
        SizedBox(
          height: posterH + 8,
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(dragDevices: PointerDeviceKind.values.toSet()),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 24),
              itemCount: math.min(10, items.length),
              separatorBuilder: (_, _) => const SizedBox(width: 14),
              itemBuilder: (context, i) => _TopCard(
                rank: i + 1,
                item: items[i],
                client: clientFor(items[i]),
                posterW: posterW,
                posterH: posterH,
                numberW: numberW,
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}

class _TopCard extends StatefulWidget {
  const _TopCard({
    required this.rank,
    required this.item,
    required this.client,
    required this.posterW,
    required this.posterH,
    required this.numberW,
  });

  final int rank;
  final MediaItem item;
  final MediaServerClient? client;
  final double posterW;
  final double posterH;
  final double numberW;

  @override
  State<_TopCard> createState() => _TopCardState();
}

class _TopCardState extends State<_TopCard> {
  bool _hot = false;

  @override
  Widget build(BuildContext context) {
    final fontSize = widget.posterH * 0.78;
    final number = '${widget.rank}';
    // Two-digit ranks need more room for the numeral.
    final numW = widget.numberW * (number.length > 1 ? 1.45 : 1);
    return ClickableCursor(
      child: MouseRegion(
        onEnter: (_) => setState(() => _hot = true),
        onExit: (_) => setState(() => _hot = false),
        child: GestureDetector(
          onTap: () => navigateToMediaItem(context, widget.item),
          child: SizedBox(
            width: numW + widget.posterW * 0.82,
            height: widget.posterH,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 0,
                  bottom: -widget.posterH * 0.1,
                  child: Text(
                    number,
                    style: TextStyle(
                      fontSize: fontSize,
                      height: 1,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -fontSize * 0.08,
                      foreground: Paint()
                        ..style = PaintingStyle.stroke
                        ..strokeWidth = 3
                        ..color = _hot ? JellyLabColors.crimson : Colors.white.withValues(alpha: 0.55),
                    ),
                  ),
                ),
                Positioned(
                  right: 0,
                  top: 0,
                  child: AnimatedScale(
                    duration: const Duration(milliseconds: 180),
                    scale: _hot ? 1.04 : 1,
                    child: Container(
                      width: widget.posterW,
                      height: widget.posterH,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        color: JellyLabColors.panel,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.7),
                            blurRadius: 18,
                            offset: const Offset(-6, 8),
                          ),
                          if (_hot) BoxShadow(color: JellyLabColors.crimson.withValues(alpha: 0.35), blurRadius: 24),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: OptimizedMediaImage.poster(
                        client: widget.client,
                        imagePath: widget.item.posterThumb(),
                        width: widget.posterW,
                        height: widget.posterH,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
