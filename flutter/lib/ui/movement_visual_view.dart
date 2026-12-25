import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../domain/movement_visual.dart';
import 'theme.dart';

String assetFor(String repoPath) => 'assets/$repoPath';

/// Builds the still for a file on the device. Tests replace this so they do
/// not have to decode the file.
typedef LocalStillBuilder = Widget Function(String path, Widget fallback);

Widget defaultLocalStill(String path, Widget fallback) {
  return Image.file(
    File(path),
    fit: BoxFit.cover,
    errorBuilder: (_, _, _) => fallback,
  );
}

LocalStillBuilder buildLocalStill = defaultLocalStill;

/// Builds the first frame of a clip. Tests replace this so they do not have
/// to decode the file.
typedef VideoFrameBuilder = Widget Function(String path, Widget fallback);

Widget defaultVideoFirstFrame(String path, Widget fallback) {
  return VideoFirstFrame(path: path, fallback: fallback);
}

VideoFrameBuilder buildVideoFirstFrame = defaultVideoFirstFrame;

/// The first frame of a local clip, paused. Used when a video has no still.
class VideoFirstFrame extends StatefulWidget {
  const VideoFirstFrame({
    super.key,
    required this.path,
    required this.fallback,
  });

  final String path;
  final Widget fallback;

  @override
  State<VideoFirstFrame> createState() => _VideoFirstFrameState();
}

class _VideoFirstFrameState extends State<VideoFirstFrame> {
  VideoPlayerController? _controller;
  var _ready = false;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(VideoFirstFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path == widget.path) return;
    _controller?.dispose();
    _controller = null;
    _ready = false;
    _failed = false;
    _load();
  }

  Future<void> _load() async {
    final controller = VideoPlayerController.file(File(widget.path));
    _controller = controller;
    try {
      await controller.initialize();
      await controller.setVolume(0);
      await controller.pause();
      if (!mounted || _controller != controller) return;
      setState(() => _ready = true);
    } catch (_) {
      if (!mounted || _controller != controller) return;
      setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (_failed || controller == null) return widget.fallback;
    if (!_ready) return widget.fallback;
    return FittedBox(
      fit: BoxFit.cover,
      child: SizedBox(
        width: controller.value.size.width,
        height: controller.value.size.height,
        child: VideoPlayer(controller),
      ),
    );
  }
}

/// The clip with play, pause, and a seek bar. Starts paused and loops once
/// playing. The first frame shown is the start of the clip. A thumbnail is a
/// cropped later frame, so it is only the stand-in when the clip cannot load.
/// With no clip, the placeholder stays.
class MovementVisualView extends StatefulWidget {
  const MovementVisualView({
    super.key,
    required this.visual,
    this.side,
    this.sessionClip = false,
    this.aspectRatio = 1,
    this.maxWidth = 480,
    this.showControls = false,
    this.onPictureTap,
    this.corner,
  });

  final MovementVisual visual;

  /// "Left side" or "Right side", drawn on that corner of the picture.
  final String? side;

  /// Plays and loops immediately. A tap stops or plays, and reveals the seek bar.
  final bool sessionClip;

  /// Width divided by height. The movement page stays square.
  final double aspectRatio;

  final double maxWidth;

  /// Shows the seek bar on a session clip before the picture has been tapped.
  final bool showControls;

  /// When set, a tap on the picture calls this instead of play or stop.
  final VoidCallback? onPictureTap;

  /// Drawn on the upper right of the picture, above the picture's own taps.
  final Widget? corner;

  @override
  State<MovementVisualView> createState() => _MovementVisualViewState();
}

class _MovementVisualViewState extends State<MovementVisualView> {
  VideoPlayerController? _controller;
  var _ready = false;
  var _failed = false;
  var _showSeek = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(MovementVisualView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visual.representation != widget.visual.representation ||
        oldWidget.visual.localRepresentation !=
            widget.visual.localRepresentation) {
      _controller?.dispose();
      _controller = null;
      _ready = false;
      _failed = false;
      _showSeek = false;
      _load();
    }
  }

  Future<void> _load() async {
    final local = widget.visual.localRepresentation;
    final path = widget.visual.representation;
    if (local == null && path == null) return;
    final controller = local != null
        ? VideoPlayerController.file(File(local))
        : VideoPlayerController.asset(assetFor(path!));
    _controller = controller;
    try {
      await controller.initialize();
      await controller.setLooping(true);
      await controller.setVolume(0);
      if (widget.sessionClip) await controller.play();
      if (!mounted || _controller != controller) return;
      setState(() => _ready = true);
    } catch (_) {
      if (!mounted || _controller != controller) return;
      setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _toggle() {
    final controller = _controller;
    if (controller == null || !_ready) return;
    if (widget.sessionClip && !_showSeek) setState(() => _showSeek = true);
    controller.value.isPlaying ? controller.pause() : controller.play();
  }

  @override
  Widget build(BuildContext context) {
    final visual = widget.visual;
    final controller = _controller;
    final playable = _ready && controller != null;
    final hasClip =
        visual.localRepresentation != null || visual.representation != null;
    final Widget picture;
    if (playable) {
      picture = _Clip(controller: controller);
    } else if (hasClip && !_failed) {
      picture = const ColoredBox(color: paletteClipGround);
    } else if (visual.localThumbnail != null || visual.thumbnail != null) {
      picture = _Still(visual: visual);
    } else {
      picture = const _Placeholder();
    }

    final showBar = !widget.sessionClip || _showSeek || widget.showControls;
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: widget.maxWidth),
        child: AspectRatio(
          aspectRatio: widget.aspectRatio,
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: paletteClipGround,
              borderRadius: BorderRadius.circular(16),
            ),
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.mending.ink, width: 2),
            ),
            child: Column(
              children: [
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap:
                            widget.onPictureTap ?? (playable ? _toggle : null),
                        child: _Picture(picture: picture, side: widget.side),
                      ),
                      if (widget.corner != null)
                        Align(
                          alignment: Alignment.topRight,
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: widget.corner,
                          ),
                        ),
                    ],
                  ),
                ),
                if (showBar)
                  _Controls(
                    controller: playable ? controller : null,
                    onToggle: _toggle,
                    grey: !hasClip || _failed,
                    useStop: widget.sessionClip,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Picture extends StatelessWidget {
  const _Picture({required this.picture, required this.side});

  final Widget picture;
  final String? side;

  @override
  Widget build(BuildContext context) {
    final label = side;
    return Stack(
      fit: StackFit.expand,
      children: [
        picture,
        if (label != null)
          Align(
            alignment: label.startsWith('Right')
                ? Alignment.bottomRight
                : Alignment.bottomLeft,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Text(
                label,
                style: TextStyle(
                  color: context.mending.ink,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Still extends StatelessWidget {
  const _Still({required this.visual});

  final MovementVisual visual;

  @override
  Widget build(BuildContext context) {
    final local = visual.localThumbnail;
    if (local != null) {
      return buildLocalStill(local, const _Placeholder());
    }
    return Image.asset(
      assetFor(visual.thumbnail!),
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => const _Placeholder(),
    );
  }
}

class _Clip extends StatelessWidget {
  const _Clip({required this.controller});

  final VideoPlayerController controller;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: controller.value.size.width,
            height: controller.value.size.height,
            child: VideoPlayer(controller),
          ),
        ),
        ValueListenableBuilder<VideoPlayerValue>(
          valueListenable: controller,
          builder: (context, value, _) => value.isPlaying
              ? const SizedBox.shrink()
              : const Center(
                  child: Icon(
                    Icons.play_circle_fill_rounded,
                    size: 72,
                    color: paletteWhite,
                    shadows: [Shadow(blurRadius: 12, color: paletteBlack38)],
                  ),
                ),
        ),
      ],
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({
    required this.controller,
    required this.onToggle,
    required this.grey,
    required this.useStop,
  });

  final VideoPlayerController? controller;
  final VoidCallback onToggle;
  final bool grey;
  final bool useStop;

  @override
  Widget build(BuildContext context) {
    final controller = this.controller;
    if (controller == null) {
      return _bar(
        context,
        playing: false,
        label: '0:00 / 0:00',
        enabled: false,
        useStop: useStop,
        progress: _Track(value: 0, grey: grey),
      );
    }
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: controller,
      builder: (context, value, _) => _bar(
        context,
        playing: value.isPlaying,
        label: '${_clock(value.position)} / ${_clock(value.duration)}',
        enabled: true,
        useStop: useStop,
        progress: VideoProgressIndicator(
          controller,
          allowScrubbing: true,
          padding: const EdgeInsets.symmetric(vertical: 14),
          colors: VideoProgressColors(
            playedColor: context.mending.blue,
            bufferedColor: paletteBuffered,
            backgroundColor: paletteClipGround,
          ),
        ),
      ),
    );
  }

  Widget _bar(
    BuildContext context, {
    required bool playing,
    required String label,
    required bool enabled,
    required bool useStop,
    required Widget progress,
  }) {
    final ink = grey
        ? context.mending.ink.withValues(alpha: paletteFaintLine)
        : context.mending.ink;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.mending.surface,
        border: Border(top: BorderSide(color: context.mending.ink, width: 2)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 2, 16, 2),
        child: Row(
          children: [
            IconButton(
              key: enabled ? const Key('play-pause') : null,
              tooltip: enabled
                  ? (playing ? (useStop ? 'Stop' : 'Pause') : 'Play')
                  : null,
              onPressed: enabled ? onToggle : null,
              icon: Icon(
                playing
                    ? (useStop ? Icons.stop_rounded : Icons.pause_rounded)
                    : Icons.play_arrow_rounded,
                color: ink,
              ),
            ),
            Expanded(child: progress),
            const SizedBox(width: 12),
            Text(
              label,
              style: TextStyle(
                color: ink,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Track extends StatelessWidget {
  const _Track({required this.value, required this.grey});

  final double value;
  final bool grey;

  @override
  Widget build(BuildContext context) {
    final ink = context.mending.ink;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: LinearProgressIndicator(
        value: value,
        minHeight: 2,
        color: grey
            ? ink.withValues(alpha: paletteFaintLine)
            : context.mending.blue,
        backgroundColor: grey
            ? ink.withValues(alpha: paletteWash)
            : paletteClipGround,
      ),
    );
  }
}

String _clock(Duration time) {
  final seconds = time.inSeconds;
  return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
}

class _Placeholder extends StatelessWidget {
  const _Placeholder();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.accessibility_new_rounded,
          size: 48,
          color: context.mending.ink,
        ),
        const SizedBox(height: 8),
        Text(
          'Visual later',
          style: TextStyle(
            color: context.mending.ink,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

/// A small still of the movement for lists.
class MovementThumbnail extends StatelessWidget {
  const MovementThumbnail({super.key, required this.visual, this.size = 56});

  final MovementVisual visual;
  final double size;

  @override
  Widget build(BuildContext context) {
    final thumbnail = visual.thumbnail;
    final local = visual.localThumbnail;
    final colors = context.mending;
    final fallback = DecoratedBox(
      decoration: BoxDecoration(
        color: colors.isDark ? colors.surface : paletteClipGround,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: colors.ink.withValues(alpha: paletteAlpha45),
          strokeAlign: BorderSide.strokeAlignInside,
        ),
      ),
      child: Center(
        child: Icon(Icons.accessibility_new_rounded, color: colors.ink),
      ),
    );
    final clip = visual.localRepresentation;
    return SizedBox.square(
      dimension: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: local != null
            ? buildLocalStill(local, fallback)
            : thumbnail != null
            ? Image.asset(
                assetFor(thumbnail),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
              )
            : clip != null
            ? buildVideoFirstFrame(clip, fallback)
            : fallback,
      ),
    );
  }
}
