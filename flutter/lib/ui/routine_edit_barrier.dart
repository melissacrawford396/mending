part of 'routine_edit_page.dart';

class _ClearCard extends SingleChildRenderObjectWidget {
  const _ClearCard({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderClearCard();
}

class _RenderClearCard extends RenderProxyBox {
  static final Set<_RenderClearCard> active = <_RenderClearCard>{};

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    active.add(this);
    _RenderEditBarrier.markDirty();
  }

  @override
  void detach() {
    active.remove(this);
    _RenderEditBarrier.markDirty();
    super.detach();
  }
}

/// Grey over the page while several rows are edited. Card bounds stay clear.
class _EditBarrier extends StatelessWidget {
  const _EditBarrier({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.deferToChild,
      child: const _BarrierFill(),
    );
  }
}

class _BarrierFill extends LeafRenderObjectWidget {
  const _BarrierFill();

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderEditBarrier();
}

class _RenderEditBarrier extends RenderBox {
  static final Set<_RenderEditBarrier> _active = <_RenderEditBarrier>{};

  static void markDirty() {
    for (final barrier in _active) {
      if (barrier.attached) barrier.markNeedsPaint();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _active.add(this);
  }

  @override
  void detach() {
    _active.remove(this);
    super.detach();
  }

  @override
  void performLayout() {
    size = constraints.biggest;
  }

  Rect? _cardRect(_RenderClearCard card) {
    if (!card.attached || !card.hasSize || card.size.isEmpty) return null;
    final rect = card.localToGlobal(Offset.zero) & card.size;
    final hole = globalToLocal(rect.topLeft) & rect.size;
    if (!hole.overlaps(Offset.zero & size)) return null;
    return hole;
  }

  bool _covers(Offset position) {
    for (final card in _RenderClearCard.active) {
      final rect = _cardRect(card);
      if (rect == null) continue;
      final hole = RRect.fromRectAndRadius(rect, _cardRadius);
      if (hole.contains(position)) return false;
    }
    return true;
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position) || !_covers(position)) return false;
    result.add(BoxHitTestEntry(this, position));
    return true;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final path = Path()..addRect(offset & size);
    for (final card in _RenderClearCard.active) {
      final rect = _cardRect(card);
      if (rect == null) continue;
      path.addRRect(RRect.fromRectAndRadius(rect.shift(offset), _cardRadius));
    }
    path.fillType = PathFillType.evenOdd;
    context.canvas.drawPath(path, Paint()..color = const Color(0x42000000));
  }
}

