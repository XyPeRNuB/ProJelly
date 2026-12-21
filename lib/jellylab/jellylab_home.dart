import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../media/media_item.dart';
import '../media/media_item_types.dart';
import '../media/media_server_client.dart';
import '../utils/formatters.dart';
import '../utils/media_image_helper.dart';
import '../utils/media_navigation_helper.dart';
import '../widgets/app_icon.dart';
import '../widgets/clickable_cursor.dart';
import '../widgets/optimized_media_image.dart';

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

/// The JellyLab Spotlight: the newest additions as wide cards on a wheel. The
/// centre card faces you, its neighbours turn away in 3D and dim. Swipe or
/// drag it (flick to spin), use the arrow keys, or let it turn on its own.
class JellyLabSpotlight extends StatefulWidget {
  const JellyLabSpotlight({super.key, required this.items, required this.clientFor});

  final List<MediaItem> items;
  final JellyLabClientFor clientFor;

  @override
  State<JellyLabSpotlight> createState() => _JellyLabSpotlightState();
}

class _JellyLabSpotlightState extends State<JellyLabSpotlight> {
  static const _turnEvery = Duration(seconds: 7);

  PageController? _controller;
  double _fraction = 0;

  /// Page on the endless wheel; the title shown is [_page] modulo the count.
  /// Starts far from zero so there are cards to the left of the first one.
  int _page = -1;

  int get _count => widget.items.length;
  bool get _loops => _count > 1;
  int get _index => _count == 0 ? 0 : _page % _count;
  Timer? _timer;
  bool _hovering = false;
  final _focus = FocusNode(debugLabel: 'jellylab_spotlight');

  @override
  void initState() {
    super.initState();
    _restartTimer();
  }

  @override
  void didUpdateWidget(JellyLabSpotlight old) {
    super.didUpdateWidget(old);
    if (old.items.length != widget.items.length) {
      _page = -1;
      final old = _controller;
      _controller = null;
      if (old != null) WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller?.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _restartTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(_turnEvery, (_) {
      final c = _controller;
      if (!mounted || _hovering || c == null || !c.hasClients || widget.items.length < 2) return;
      _step(1);
    });
  }

  void _step(int by) {
    final c = _controller;
    if (c == null || !c.hasClients || !_loops) return;
    c.animateToPage(_page + by, duration: const Duration(milliseconds: 650), curve: Curves.easeOutCubic);
  }

  void _go(int to) {
    final c = _controller;
    if (c == null || !c.hasClients || widget.items.isEmpty) return;
    final n = _count;
    // The shortest way round the wheel to title [to].
    var d = ((to - _index) % n + n) % n;
    if (d > n / 2) d -= n;
    if (d == 0) return;
    if (d.abs() > 2) {
      c.jumpToPage(_page + d);
    } else {
      c.animateToPage(_page + d, duration: const Duration(milliseconds: 650), curve: Curves.easeOutCubic);
    }
  }

  PageController _controllerFor(double fraction) {
    if (_controller == null || (fraction - _fraction).abs() > 0.001) {
      final old = _controller;
      if (_page < 0) _page = _loops ? _count * 1000 : 0;
      _controller = PageController(viewportFraction: fraction, initialPage: _page);
      _fraction = fraction;
      if (old != null) WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
    return _controller!;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
      _step(1);
      _restartTimer();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      _step(-1);
      _restartTimer();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.enter || event.logicalKey == LogicalKeyboardKey.select) {
      _open(widget.items[_index]);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _open(MediaItem item) => navigateToMediaItem(context, item);

  void _play(MediaItem item) => navigateToMediaItem(context, item, playDirectly: item.isMovie);

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    if (items.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        final narrow = w < 700;
        // Card width follows the window only, like the web theme: a phone
        // sees one card and a sliver of each neighbour, a wide window two
        // turned cards on each side.
        final fraction = narrow ? 0.84 : (w < 1200 ? 0.62 : 0.52);
        final controller = _controllerFor(fraction);
        final viewH = MediaQuery.sizeOf(context).height;
        final cardH = math.min(viewH * 0.62, (w * fraction - 16) * 9 / 16);
        final height = cardH + 56;
        return Focus(
          focusNode: _focus,
          onKeyEvent: _onKey,
          child: MouseRegion(
            onEnter: (_) => _hovering = true,
            onExit: (_) => _hovering = false,
            child: SizedBox(
              height: height,
              child: Stack(
                children: [
                  // Ambient light: the centre card's art, blurred, glowing
                  // behind the wheel.
                  Positioned.fill(
                    child: _Ambient(item: items[_index], client: widget.clientFor(items[_index])),
                  ),
                  Positioned.fill(
                    top: 8,
                    bottom: 40,
                    child: ScrollConfiguration(
                      // Mouse and trackpad drag the wheel too.
                      behavior: ScrollConfiguration.of(context).copyWith(dragDevices: PointerDeviceKind.values.toSet()),
                      child: PageView.builder(
                        controller: controller,
                        itemCount: _loops ? null : items.length,
                        clipBehavior: Clip.none,
                        onPageChanged: (i) {
                          setState(() => _page = i);
                          _restartTimer();
                        },
                        itemBuilder: (context, i) => AnimatedBuilder(
                          animation: controller,
                          builder: (context, child) {
                            double page = _page.toDouble();
                            if (controller.hasClients && controller.position.haveDimensions) {
                              page = controller.page ?? page;
                            }
                            final d = (i - page).clamp(-2.0, 2.0);
                            final a = d.abs();
                            final m = Matrix4.identity()
                              ..setEntry(3, 2, 0.0011)
                              ..rotateY(-d * 0.42)
                              ..scaleByDouble(1 - 0.1 * a, 1 - 0.1 * a, 1, 1);
                            return Transform(
                              alignment: d > 0 ? Alignment.centerLeft : Alignment.centerRight,
                              transform: m,
                              child: Opacity(opacity: (1 - 0.28 * a).clamp(0.0, 1.0), child: child),
                            );
                          },
                          child: Center(
                            child: SizedBox(
                              height: cardH,
                              child: _SpotlightCard(
                                item: items[i % items.length],
                                client: widget.clientFor(items[i % items.length]),
                                active: i == _page,
                                compact: narrow,
                                onOpen: () => i == _page
                                    ? _open(items[i % items.length])
                                    : controller.animateToPage(
                                        i,
                                        duration: const Duration(milliseconds: 650),
                                        curve: Curves.easeOutCubic,
                                      ),
                                onPlay: () => _play(items[i % items.length]),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 12,
                    child: _Dots(count: items.length, index: _index, onTap: _go),
                  ),
                ],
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
                imageFilter: ImageFilter.blur(sigmaX: 60, sigmaY: 60, tileMode: TileMode.decal),
                child: Opacity(
                  opacity: 0.55,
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
                colors: [bg.withValues(alpha: 0.35), bg.withValues(alpha: 0.55), bg],
                stops: const [0, 0.7, 1],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpotlightCard extends StatelessWidget {
  const _SpotlightCard({
    required this.item,
    required this.client,
    required this.active,
    required this.compact,
    required this.onOpen,
    required this.onPlay,
  });

  final MediaItem item;
  final MediaServerClient? client;
  final bool active;
  final bool compact;
  final VoidCallback onOpen;
  final VoidCallback onPlay;

  bool get _isNew {
    final added = item.addedAt;
    if (added == null) return false;
    final age = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(added * 1000));
    return age.inDays < 14;
  }

  @override
  Widget build(BuildContext context) {
    final art = item.heroArtCandidates(containerAspectRatio: 16 / 9).firstOrNull;
    final meta = [
      if (item.isMovie) 'Movie' else 'Series',
      if (item.year != null) '${item.year}',
      if (item.rating != null) '★ ${formatRating(item.rating!)}',
      if (item.contentRating != null) item.contentRating!,
    ].join('  ·  ');
    final radius = BorderRadius.circular(compact ? 14 : 18);
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: ClickableCursor(
        child: GestureDetector(
          onTap: onOpen,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 350),
            decoration: BoxDecoration(
              borderRadius: radius,
              color: JellyLabColors.panel,
              border: Border.all(
                color: active ? JellyLabColors.crimson.withValues(alpha: 0.55) : Colors.white.withValues(alpha: 0.06),
              ),
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: 0.6), blurRadius: 30, offset: const Offset(0, 18)),
                if (active) BoxShadow(color: JellyLabColors.crimson.withValues(alpha: 0.28), blurRadius: 40),
              ],
            ),
            child: ClipRRect(
              borderRadius: radius,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (art != null) OptimizedMediaImage(client: client, imagePath: art, imageType: ImageType.art),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomLeft,
                        end: Alignment.topRight,
                        colors: [Color(0xF208080A), Color(0x8008080A), Color(0x0008080A)],
                        stops: [0, 0.45, 0.85],
                      ),
                    ),
                  ),
                  if (_isNew)
                    Positioned(
                      top: compact ? 10 : 16,
                      left: compact ? 10 : 16,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: JellyLabColors.crimson,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'NEW',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    left: compact ? 14 : 26,
                    right: compact ? 14 : 26,
                    bottom: compact ? 12 : 22,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 300),
                      opacity: active ? 1 : 0,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            height: compact ? 44 : 72,
                            child: ClearLogoImage(
                              client: client,
                              logoPath: item.clearLogoPath,
                              width: compact ? 180 : 300,
                              height: compact ? 44 : 72,
                              fallbackWidth: compact ? 260 : 460,
                              alignment: Alignment.bottomLeft,
                              fallbackBuilder: (context) => Align(
                                alignment: Alignment.bottomLeft,
                                child: Text(
                                  item.displayTitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: compact ? 20 : 30,
                                    height: 1.05,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: -0.5,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(height: compact ? 6 : 10),
                          Text(
                            meta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.82),
                              fontSize: compact ? 12 : 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (!compact && (item.summary?.isNotEmpty ?? false)) ...[
                            const SizedBox(height: 8),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 560),
                              child: Text(
                                item.summary!,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.7),
                                  fontSize: 13.5,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                          SizedBox(height: compact ? 10 : 16),
                          Row(
                            children: [
                              JellyLabButton(
                                icon: Symbols.play_arrow_rounded,
                                label: item.isMovie ? 'Play' : 'Watch',
                                primary: true,
                                compact: compact,
                                onTap: onPlay,
                              ),
                              const SizedBox(width: 10),
                              JellyLabButton(
                                icon: Symbols.info_rounded,
                                label: 'More info',
                                compact: compact,
                                onTap: onOpen,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// JellyLab pill button: crimson with a glow, or frosted glass.
class JellyLabButton extends StatefulWidget {
  const JellyLabButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.primary = false,
    this.compact = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool primary;
  final bool compact;

  @override
  State<JellyLabButton> createState() => _JellyLabButtonState();
}

class _JellyLabButtonState extends State<JellyLabButton> {
  bool _hot = false;

  @override
  Widget build(BuildContext context) {
    final primary = widget.primary;
    final bg = primary
        ? (_hot ? const Color(0xFFF23A52) : JellyLabColors.crimson)
        : Colors.white.withValues(alpha: _hot ? 0.24 : 0.14);
    return ClickableCursor(
      child: MouseRegion(
        onEnter: (_) => setState(() => _hot = true),
        onExit: (_) => setState(() => _hot = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: EdgeInsets.symmetric(horizontal: widget.compact ? 14 : 20, vertical: widget.compact ? 8 : 11),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(100),
              border: primary ? null : Border.all(color: Colors.white.withValues(alpha: 0.18)),
              boxShadow: primary
                  ? [
                      BoxShadow(
                        color: JellyLabColors.crimson.withValues(alpha: _hot ? 0.7 : 0.45),
                        blurRadius: _hot ? 26 : 18,
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIcon(widget.icon, fill: 1, size: widget.compact ? 18 : 20, color: Colors.white),
                const SizedBox(width: 6),
                Text(
                  widget.label,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: widget.compact ? 13 : 14,
                    fontWeight: FontWeight.w700,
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
                duration: const Duration(milliseconds: 300),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == index ? 22 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: i == index ? JellyLabColors.crimson : Colors.white.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(3),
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
        const JellyLabHeading('Top 10', 'Best rated on your server'),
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
