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

/// The clip with play, pause, and a seek bar. Starts paused and loops once
/// playing. Shows the thumbnail until the clip loads, and the placeholder when
/// there is no clip or it fails to load.
class MovementVisualView extends StatefulWidget {
  const MovementVisualView({super.key, required this.visual});

  final MovementVisual visual;

  @override
  State<MovementVisualView> createState() => _MovementVisualViewState();
}

class _MovementVisualViewState extends State<MovementVisualView> {
  VideoPlayerController? _controller;
  var _ready = false;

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
      if (!mounted || _controller != controller) return;
      setState(() => _ready = true);
    } catch (_) {
      // A missing file stays on the still or the placeholder.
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
    controller.value.isPlaying ? controller.pause() : controller.play();
  }

  @override
  Widget build(BuildContext context) {
    final visual = widget.visual;
    final controller = _controller;
    final playable = _ready && controller != null;
    final Widget picture;
    if (playable) {
      picture = _Clip(controller: controller, onToggle: _toggle);
    } else if (visual.localThumbnail != null || visual.thumbnail != null) {
      picture = _Still(visual: visual);
    } else {
      picture = const _Placeholder();
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xFFE7ECF5),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.mending.ink, width: 2),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AspectRatio(aspectRatio: 1, child: picture),
                if (playable)
                  _Controls(controller: controller, onToggle: _toggle),
              ],
            ),
          ),
        ),
      ),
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
  const _Clip({required this.controller, required this.onToggle});

  final VideoPlayerController controller;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onToggle,
      child: Stack(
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
                      color: Colors.white,
                      shadows: [Shadow(blurRadius: 12, color: Colors.black38)],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({required this.controller, required this.onToggle});

  final VideoPlayerController controller;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.mending.surface,
        border: Border(top: BorderSide(color: context.mending.ink, width: 2)),
      ),
      child: ValueListenableBuilder<VideoPlayerValue>(
        valueListenable: controller,
        builder: (context, value, _) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 16, 2),
          child: Row(
            children: [
              IconButton(
                key: const Key('play-pause'),
                tooltip: value.isPlaying ? 'Pause' : 'Play',
                onPressed: onToggle,
                icon: Icon(
                  value.isPlaying
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  color: context.mending.ink,
                ),
              ),
              Expanded(
                child: VideoProgressIndicator(
                  controller,
                  allowScrubbing: true,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  colors: VideoProgressColors(
                    playedColor: context.mending.blue,
                    bufferedColor: Color(0xFFC9D3E6),
                    backgroundColor: Color(0xFFE7ECF5),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${_clock(value.position)} / ${_clock(value.duration)}',
                style: TextStyle(
                  color: context.mending.ink,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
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
    final fallback = ColoredBox(
      color: const Color(0xFFE7ECF5),
      child: Center(
        child: Icon(
          Icons.accessibility_new_rounded,
          color: context.mending.ink,
        ),
      ),
    );
    return SizedBox.square(
      dimension: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: local != null
            ? buildLocalStill(local, fallback)
            : thumbnail == null
            ? fallback
            : Image.asset(
                assetFor(thumbnail),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
  }
}
