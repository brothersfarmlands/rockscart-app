import 'dart:async';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../models.dart';
import '../router.dart';
import '../theme.dart';
import 'common.dart';

({Color wrap, Color labelBg, Color labelFg, Color text}) _tone(BuildContext context, String tone) {
  final c = context.rc;
  return switch (tone) {
    'brand' => (wrap: RcColors.light.primary, labelBg: c.sun, labelFg: c.onSun, text: RcColors.bannerOnBrand),
    'sun' => (wrap: c.sun, labelBg: RcColors.light.primary, labelFg: RcColors.bannerOnBrand, text: c.onSun),
    _ => (wrap: RcColors.light.leafSoft, labelBg: RcColors.light.primary, labelFg: RcColors.bannerOnBrand, text: RcColors.bannerOnLight),
  };
}

class PromoBannerCard extends StatelessWidget {
  const PromoBannerCard({super.key, required this.banner});
  final PromoBanner banner;

  @override
  Widget build(BuildContext context) {
    final t = _tone(context, banner.tone);
    return GestureDetector(
      onTap: () => context.go('/category/${banner.category}'),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: ColoredBox(
          color: t.wrap,
          child: Stack(children: [
            Positioned.fill(child: RcImage(banner.image, alignment: Alignment.centerRight, cacheWidth: 1000)),
            Positioned.fill(
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: 0.62,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(color: t.labelBg, borderRadius: BorderRadius.circular(6)),
                      child: Text(banner.label, maxLines: 1, style: sans(10, weight: FontWeight.w800, color: t.labelFg, spacing: 0.6)),
                    ),
                    const SizedBox(height: 8),
                    Flexible(child: Text(banner.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: display(20, color: t.text, height: 1.15))),
                    const SizedBox(height: 6),
                    Text(banner.subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: sans(12, weight: FontWeight.w600, color: t.text.withValues(alpha: 0.85))),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(color: t.labelBg, borderRadius: BorderRadius.circular(99)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(banner.cta, style: sans(12, weight: FontWeight.w800, color: t.labelFg)),
                        const SizedBox(width: 4),
                        Icon(Icons.arrow_forward_rounded, size: 14, color: t.labelFg),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Full-width video slide: plays muted while it is the visible slide, then hands back to the slider.
class VideoBannerCard extends StatefulWidget {
  const VideoBannerCard({super.key, required this.banner, required this.selected, required this.onEnded});
  final PromoBanner banner;
  final bool selected;
  final VoidCallback onEnded;

  @override
  State<VideoBannerCard> createState() => _VideoBannerCardState();
}

class _VideoBannerCardState extends State<VideoBannerCard> {
  VideoPlayerController? _controller;
  bool _ready = false;
  bool _muted = true;
  bool _ended = false;
  Timer? _fallback;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final src = widget.banner.video!;
    final controller =
        src.startsWith('http') ? VideoPlayerController.networkUrl(Uri.parse(src)) : VideoPlayerController.asset(src);
    try {
      await controller.initialize();
      await controller.setVolume(0);
    } catch (_) {
      // Video cannot play here: the still picture stays and the slider moves on by its timer.
      await controller.dispose();
      if (mounted) {
        _fallback = Timer(const Duration(seconds: 5), () {
          if (mounted && widget.selected) widget.onEnded();
        });
      }
      return;
    }
    if (!mounted) {
      await controller.dispose();
      return;
    }
    controller.addListener(_onTick);
    setState(() {
      _controller = controller;
      _ready = true;
    });
    _sync();
  }

  void _onTick() {
    final v = _controller?.value;
    if (v == null || !v.isInitialized || v.duration == Duration.zero) return;
    final ended = v.position >= v.duration - const Duration(milliseconds: 150) && !v.isPlaying;
    if (ended && !_ended && widget.selected) {
      _ended = true;
      widget.onEnded();
    }
  }

  void _sync() {
    final controller = _controller;
    if (controller == null) return;
    if (widget.selected) {
      _ended = false;
      controller.seekTo(Duration.zero).then((_) => controller.play());
    } else {
      controller.pause();
    }
  }

  @override
  void didUpdateWidget(VideoBannerCard old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected) _sync();
  }

  @override
  void dispose() {
    _fallback?.cancel();
    _controller?.removeListener(_onTick);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Stack(children: [
        Positioned.fill(child: RcImage(widget.banner.image, cacheWidth: 1000)),
        if (_ready && controller != null)
          Positioned.fill(
            child: Semantics(
              label: widget.banner.title,
              child: FittedBox(
                fit: BoxFit.cover,
                clipBehavior: Clip.hardEdge,
                child: SizedBox(width: controller.value.size.width, height: controller.value.size.height, child: VideoPlayer(controller)),
              ),
            ),
          ),
        if (_ready)
          Positioned(
            right: 12,
            bottom: 12,
            child: CircleIconButton(
              icon: _muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
              label: _muted ? 'Turn video sound on' : 'Turn video sound off',
              size: 36,
              background: Colors.black.withValues(alpha: 0.55),
              color: Colors.white,
              onTap: () {
                setState(() => _muted = !_muted);
                controller?.setVolume(_muted ? 0 : 1);
              },
            ),
          ),
      ]),
    );
  }
}

/// Promotional slider. Picture slides advance on a timer; a video slide advances when the video ends.
/// There is deliberately no play/pause button.
class BannerCarousel extends StatefulWidget {
  const BannerCarousel({super.key, required this.banners, this.interval = const Duration(milliseconds: 4500)});
  final List<PromoBanner> banners;
  final Duration interval;

  @override
  State<BannerCarousel> createState() => _BannerCarouselState();
}

class _BannerCarouselState extends State<BannerCarousel> {
  static const _loopStart = 1000;
  late PageController _pages;
  double _fraction = 1;
  int _page = 0;

  /// One banner across a phone, two side by side on a tablet or laptop, so photos keep their shape.
  static double _fractionFor(double width) => width >= 700 ? 0.5 : 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final f = _fractionFor(MediaQuery.sizeOf(context).width);
    if (f != _fraction) {
      _fraction = f;
      final old = _pages;
      _pages = PageController(initialPage: _page, viewportFraction: f);
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
  }
  Timer? _timer;

  int get _count => widget.banners.length;
  int get _index => _count == 0 ? 0 : _page % _count;

  @override
  void initState() {
    super.initState();
    _page = _count == 0 ? 0 : _loopStart * _count;
    _pages = PageController(initialPage: _page);
    _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    if (_count < 2 || widget.banners[_index].video != null) return;
    _timer = Timer(widget.interval, _next);
  }

  void _next() {
    if (!mounted || !_pages.hasClients) return;
    // Respect the phone's "reduce motion" setting: no automatic sliding.
    if (MediaQuery.disableAnimationsOf(context)) return;
    _pages.nextPage(duration: const Duration(milliseconds: 450), curve: Curves.easeOut);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    if (_count == 0) return const SizedBox.shrink();
    return Column(mainAxisSize: MainAxisSize.min, children: [
      SizedBox(
        // Banner photos are wide (about 2.2 : 1); keep that shape at any width.
        height: ((MediaQuery.sizeOf(context).width * _fraction - 32) / 2.2).clamp(170.0, 260.0),
        child: PageView.builder(
          padEnds: _fraction == 1,
          controller: _pages,
          onPageChanged: (p) {
            setState(() => _page = p);
            _schedule();
          },
          itemBuilder: (_, p) {
            final i = p % _count;
            final banner = widget.banners[i];
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: banner.video != null
                  ? VideoBannerCard(key: ValueKey('video-$p'), banner: banner, selected: p == _page, onEnded: _next)
                  : PromoBannerCard(banner: banner),
            );
          },
        ),
      ),
      const SizedBox(height: 12),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (var i = 0; i < _count; i++)
          Semantics(
            button: true,
            label: 'Show banner ${i + 1}',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _pages.animateToPage(_page - _index + i, duration: const Duration(milliseconds: 350), curve: Curves.easeOut),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  width: i == _index ? 24 : 6,
                  height: 6,
                  decoration: BoxDecoration(color: i == _index ? c.primary : c.primary.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(6)),
                ),
              ),
            ),
          ),
      ]),
    ]);
  }
}
