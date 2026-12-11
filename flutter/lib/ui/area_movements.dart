import 'package:flutter/material.dart';

import '../domain/body_area.dart';
import '../domain/effective.dart';
import '../domain/exercise_order.dart';
import '../domain/movement_type.dart';
import '../state/app_model.dart';
import '../state/mending_scope.dart';
import 'movement_page.dart';
import 'movement_visual_view.dart';
import 'note.dart';
import 'theme.dart';

/// [movements] with starred ones first, then the original order.
List<MovementType> _starredFirst(AppModel model, List<MovementType> movements) {
  final starred = [
    for (final movement in movements)
      if (model.findExercise(movement.id)?.starred ?? false) movement,
  ];
  return [
    ...starred,
    for (final movement in movements)
      if (!starred.contains(movement)) movement,
  ];
}

bool _isHidden(AppModel model, String id) =>
    model.findExercise(id)?.hidden ?? false;

/// Movements for [area], starred first, then catalog order. Hidden rows are
/// last. [area] is the body part in use, including a person's override.
List<MovementType> sortedForArea(AppModel model, BodyArea area) {
  final movements = [
    for (final movement in model.catalog.movements)
      if (effectiveArea(movement, model.findExercise(movement.id)) == area)
        movement,
  ];
  return withHiddenLast(
    _starredFirst(model, movements),
    (id) => _isHidden(model, id),
  );
}

/// Every movement, starred first, then catalog order. Hidden rows are last.
List<MovementType> _sortedAll(AppModel model) {
  return withHiddenLast(
    _starredFirst(model, model.catalog.movements),
    (id) => _isHidden(model, id),
  );
}

/// Case-insensitive match on the movement name. A blank query keeps the list.
List<MovementType> _matchingNames(List<MovementType> movements, String query) {
  final needle = query.trim().toLowerCase();
  if (needle.isEmpty) return movements;
  return [
    for (final movement in movements)
      if (movement.name.toLowerCase().contains(needle)) movement,
  ];
}

List<Widget> _groupedTiles(
  BuildContext context,
  List<MovementType> movements, {
  required bool active,
  VoidCallback? onTap,
}) {
  final model = MendingScope.of(context);
  final starred = <MovementType>[];
  final rest = <MovementType>[];
  for (final movement in movements) {
    final exercise = model.findExercise(movement.id);
    final hidden = exercise?.hidden ?? false;
    if ((exercise?.starred ?? false) && !hidden) {
      starred.add(movement);
    } else {
      rest.add(movement);
    }
  }
  final tiles = <Widget>[];
  void addGroup(String title, List<MovementType> rows) {
    if (rows.isEmpty) return;
    if (tiles.isNotEmpty) tiles.add(const SizedBox(height: 16));
    tiles.add(_ListHeading(title));
    for (var i = 0; i < rows.length; i++) {
      if (i > 0) tiles.add(const Divider(height: 1));
      tiles.add(MovementTile(movement: rows[i], active: active, onTap: onTap));
    }
  }

  addGroup('Starred Exercises', starred);
  addGroup('Exercises', rest);
  return tiles;
}

List<Widget> _movementSlivers(
  BuildContext context,
  List<MovementType> movements, {
  required String empty,
  VoidCallback? onTap,
}) {
  return [
    if (movements.isEmpty)
      SliverToBoxAdapter(child: _EmptyCopy(empty))
    else
      SliverList(
        delegate: SliverChildListDelegate(
          _groupedTiles(context, movements, active: true, onTap: onTap),
        ),
      ),
    const SliverPadding(padding: EdgeInsets.only(bottom: 16)),
  ];
}

class _ListHeading extends StatelessWidget {
  const _ListHeading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
      child: Text(
        text,
        style: TextStyle(
          color: context.mending.ink,
          fontSize: 16,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _EmptyCopy extends StatelessWidget {
  const _EmptyCopy(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(color: context.mending.ink, fontSize: 16),
      ),
    );
  }
}

/// A movement list for one body area, or for every movement.
///
/// On a wide screen it is a side panel. With [area] null and [showingAll]
/// false it shows a hint. With [active] false the list is a greyed preview
/// that does not take taps.
///
/// [showingAll] lists every movement and pins a name search under the title.
///
/// On a phone it is a pull-up sheet: pass the sheet's [scrollController] and
/// the pinned header's height. While [peeking], a tap on the title or a row
/// calls [onExpand] instead of opening the movement. [searchHeight] is the
/// pinned search row under that header.
class AreaMovementsPanel extends StatelessWidget {
  const AreaMovementsPanel({
    super.key,
    required this.area,
    required this.active,
    this.showingAll = false,
    this.onClose,
    this.scrollController,
    this.headerHeight,
    this.searchHeight = 0,
    this.peeking = false,
    this.onExpand,
  }) : assert(scrollController == null || headerHeight != null);

  final BodyArea? area;
  final bool active;
  final bool showingAll;
  final VoidCallback? onClose;
  final ScrollController? scrollController;
  final double? headerHeight;
  final double searchHeight;
  final bool peeking;
  final VoidCallback? onExpand;

  @override
  Widget build(BuildContext context) {
    final area = this.area;
    final controller = scrollController;
    final border = BorderSide(
      color: active
          ? context.mending.blue
          : context.mending.ink.withValues(alpha: 0.18),
      width: 2,
    );
    final Widget child;
    if (showingAll) {
      child = _AllMovements(
        active: active,
        onClose: onClose,
        scrollController: controller,
        headerHeight: headerHeight,
        searchHeight: searchHeight,
        peeking: peeking,
        onExpand: onExpand,
      );
    } else if (controller != null) {
      child = area == null
          ? const SizedBox.shrink()
          : _SheetList(
              area: area,
              controller: controller,
              headerHeight: headerHeight!,
              peeking: peeking,
              onExpand: onExpand,
              onClose: onClose,
            );
    } else {
      child = area == null
          ? const _Hint()
          : _AreaList(area: area, active: active, onClose: onClose);
    }
    if (controller != null) {
      return Material(
        color: context.mending.surface,
        clipBehavior: Clip.antiAlias,
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          side: border,
        ),
        child: child,
      );
    }
    return Material(
      color: context.mending.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: border,
      ),
      child: child,
    );
  }
}

class _AllMovements extends StatefulWidget {
  const _AllMovements({
    required this.active,
    this.onClose,
    this.scrollController,
    this.headerHeight,
    this.searchHeight = 0,
    this.peeking = false,
    this.onExpand,
  });

  final bool active;
  final VoidCallback? onClose;
  final ScrollController? scrollController;
  final double? headerHeight;
  final double searchHeight;
  final bool peeking;
  final VoidCallback? onExpand;

  @override
  State<_AllMovements> createState() => _AllMovementsState();
}

class _AllMovementsState extends State<_AllMovements> {
  final _query = TextEditingController();

  @override
  void initState() {
    super.initState();
    _query.addListener(_changed);
  }

  @override
  void dispose() {
    _query.removeListener(_changed);
    _query.dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final movements = _matchingNames(_sortedAll(model), _query.text);
    final controller = widget.scrollController;
    if (controller != null) {
      return CustomScrollView(
        controller: controller,
        slivers: [
          SliverPersistentHeader(
            pinned: true,
            delegate: _SheetHeader(
              height: widget.headerHeight!,
              label: 'All',
              onTap: widget.peeking ? widget.onExpand : null,
              onClose: widget.onClose,
              search: _NameSearch(controller: _query, dense: true),
              searchHeight: widget.searchHeight,
              filter: _query.text,
            ),
          ),
          ..._movementSlivers(
            context,
            movements,
            empty: _query.text.trim().isEmpty
                ? 'No movements yet.'
                : 'No movements match.',
            onTap: widget.peeking ? widget.onExpand : null,
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'All',
                  style: TextStyle(
                    color: widget.active
                        ? context.mending.blue
                        : context.mending.ink,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (widget.active && widget.onClose != null)
                IconButton(
                  tooltip: 'Close',
                  onPressed: widget.onClose,
                  icon: const Icon(Icons.close_rounded),
                ),
            ],
          ),
        ),
        _NameSearch(controller: _query),
        Expanded(
          child: movements.isEmpty
              ? _EmptyCopy(
                  _query.text.trim().isEmpty
                      ? 'No movements yet.'
                      : 'No movements match.',
                )
              : ListView(
                  padding: const EdgeInsets.only(bottom: 8),
                  children: _groupedTiles(
                    context,
                    movements,
                    active: widget.active,
                  ),
                ),
        ),
      ],
    );
  }
}

class _NameSearch extends StatelessWidget {
  const _NameSearch({required this.controller, this.dense = false});

  final TextEditingController controller;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final ink = context.mending.ink;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        dense ? 16 : 20,
        0,
        dense ? 16 : 20,
        dense ? 4 : 8,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.mending.paper,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: ink.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Icon(Icons.search, size: dense ? 18 : 20, color: ink),
            ),
            Expanded(
              child: TextField(
                key: const Key('movement-search'),
                controller: controller,
                textInputAction: TextInputAction.search,
                style: TextStyle(color: ink, fontSize: dense ? 15 : 16),
                decoration: InputDecoration(
                  isCollapsed: true,
                  border: InputBorder.none,
                  hintText: 'Search',
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(
                    vertical: dense ? 6 : 10,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetList extends StatelessWidget {
  const _SheetList({
    required this.area,
    required this.controller,
    required this.headerHeight,
    required this.peeking,
    this.onExpand,
    this.onClose,
  });

  final BodyArea area;
  final ScrollController controller;
  final double headerHeight;
  final bool peeking;
  final VoidCallback? onExpand;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final movements = sortedForArea(model, area);
    return CustomScrollView(
      controller: controller,
      slivers: [
        SliverPersistentHeader(
          pinned: true,
          delegate: _SheetHeader(
            height: headerHeight,
            label: area.label,
            onTap: peeking ? onExpand : null,
            onClose: onClose,
          ),
        ),
        ..._movementSlivers(
          context,
          movements,
          empty: 'No movements for ${area.label} yet.',
          onTap: peeking ? onExpand : null,
        ),
      ],
    );
  }
}

class _SheetHeader extends SliverPersistentHeaderDelegate {
  const _SheetHeader({
    required this.height,
    required this.label,
    this.onTap,
    this.onClose,
    this.search,
    this.searchHeight = 0,
    this.filter = '',
  });

  /// Title block. Everything in it is sized from this, so it scales with the page.
  final double height;
  final String label;
  final VoidCallback? onTap;
  final VoidCallback? onClose;
  final Widget? search;
  final double searchHeight;

  /// Included so the pinned search rebuilds as the query changes.
  final String filter;

  @override
  double get minExtent => height + searchHeight;

  @override
  double get maxExtent => height + searchHeight;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final handleGap = height * 0.14;
    final handleHeight = height * 0.09;
    final button = height * 0.72;
    return ColoredBox(
      color: context.mending.surface,
      child: Column(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: SizedBox(
              height: height,
              child: Column(
                children: [
                  SizedBox(height: handleGap),
                  Container(
                    width: height * 0.8,
                    height: handleHeight,
                    decoration: BoxDecoration(
                      color: context.mending.ink.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(handleHeight / 2),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        left: height * 0.45,
                        right: height * 0.1,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.mending.blue,
                                fontSize: height * 0.36,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (onClose != null)
                            IconButton(
                              tooltip: 'Close',
                              onPressed: onClose,
                              iconSize: button * 0.6,
                              padding: EdgeInsets.zero,
                              constraints: BoxConstraints.tightFor(
                                width: button,
                                height: button,
                              ),
                              icon: const Icon(Icons.close_rounded),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (search != null) SizedBox(height: searchHeight, child: search),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(_SheetHeader oldDelegate) {
    return oldDelegate.height != height ||
        oldDelegate.label != label ||
        oldDelegate.onTap != onTap ||
        oldDelegate.onClose != onClose ||
        oldDelegate.searchHeight != searchHeight ||
        oldDelegate.filter != filter;
  }
}

class _Hint extends StatelessWidget {
  const _Hint();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          'Point at a body part to see its movements.',
          textAlign: TextAlign.center,
          style: TextStyle(color: context.mending.ink.withValues(alpha: 0.6)),
        ),
      ),
    );
  }
}

class _AreaList extends StatelessWidget {
  const _AreaList({required this.area, required this.active, this.onClose});

  final BodyArea area;
  final bool active;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final movements = sortedForArea(model, area);
    final list = movements.isEmpty
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'No movements for ${area.label} yet.',
                textAlign: TextAlign.center,
                style: TextStyle(color: context.mending.ink, fontSize: 16),
              ),
            ),
          )
        : ListView(
            padding: const EdgeInsets.only(bottom: 8),
            children: _groupedTiles(context, movements, active: active),
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  area.label,
                  style: TextStyle(
                    color: active ? context.mending.blue : context.mending.ink,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (active && onClose != null)
                IconButton(
                  tooltip: 'Close',
                  onPressed: onClose,
                  icon: const Icon(Icons.close_rounded),
                ),
            ],
          ),
        ),
        if (!active)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
            child: Text(
              'Click to choose',
              style: TextStyle(
                color: context.mending.ink.withValues(alpha: 0.55),
              ),
            ),
          ),
        Expanded(
          child: active
              ? list
              : IgnorePointer(child: Opacity(opacity: 0.45, child: list)),
        ),
      ],
    );
  }
}

/// Grey for a passed or hidden exercise, otherwise the list surface.
Color? movementMarkColor(
  BuildContext context, {
  required bool passed,
  bool hidden = false,
}) {
  final dark = context.mending.isDark;
  if (hidden || passed) {
    return dark ? const Color(0xFF3A3E46) : const Color(0xFFE6E8EE);
  }
  return null;
}

class MovementTile extends StatelessWidget {
  const MovementTile({
    super.key,
    required this.movement,
    required this.active,
    this.onTap,
    this.showActions,
    this.showPass = true,
    this.onChecked,
  });

  final MovementType movement;
  final bool active;

  /// Replaces opening the movement while set.
  final VoidCallback? onTap;

  /// Star and pass stay tappable. Defaults to on when [onTap] is unset, so a
  /// preview that only substitutes the tap does not change the marks.
  final bool? showActions;

  /// The exercises list hides the pass mark. Other lists keep it.
  final bool showPass;

  /// When set, the row toggles a checkbox instead of opening the movement.
  final VoidCallback? onChecked;

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final exercise = model.findExercise(movement.id);
    final starred = exercise?.starred ?? false;
    final passed = exercise?.passed ?? false;
    final hidden = exercise?.hidden ?? false;
    final muted = passed || hidden;
    final area = effectiveArea(movement, exercise);
    final ink = muted
        ? context.mending.ink.withValues(alpha: 0.45)
        : context.mending.ink;
    final starIcon = Icon(
      starred ? Icons.star_rounded : Icons.star_border_rounded,
      color: starred ? context.mending.blue : ink,
    );
    final passIcon = Icon(Icons.block_rounded, color: ink);
    final buttons = active && (showActions ?? onTap == null);
    return ListTile(
      titleAlignment: ListTileTitleAlignment.center,
      tileColor: movementMarkColor(context, passed: passed, hidden: hidden),
      leading: MovementThumbnail(visual: model.catalog.visualFor(movement.id)),
      title: Text(
        movement.name,
        style: TextStyle(color: ink, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        area.label,
        style: TextStyle(color: ink.withValues(alpha: 0.72)),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showPass)
            buttons
                ? IconButton(
                    tooltip: passed ? 'Clear pass' : 'Pass',
                    onPressed: () {
                      final next = !passed;
                      model.setPassed(movement, next);
                      showPassNote(context, next);
                    },
                    icon: passIcon,
                  )
                : Padding(padding: const EdgeInsets.all(8), child: passIcon),
          buttons
              ? IconButton(
                  tooltip: starred ? 'Unstar' : 'Star',
                  onPressed: () {
                    final next = !starred;
                    model.setStarred(movement, next);
                    showStarNote(context, next);
                  },
                  icon: starIcon,
                )
              : Padding(padding: const EdgeInsets.all(8), child: starIcon),
        ],
      ),
      onTap:
          onChecked ??
          onTap ??
          (active
              ? () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => MovementPage(movement: movement),
                  ),
                )
              : null),
    );
  }
}
