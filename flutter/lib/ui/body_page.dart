import 'package:flutter/material.dart';

import '../domain/body_area.dart';
import 'area_movements.dart';
import 'body_figure.dart';
import 'exercise_list_page.dart';
import 'figure_layout.dart';
import 'note.dart';
import 'theme.dart';

const _wideBreakpoint = 720.0;

const _wideMargin = 0.0125;
const _wideTop = 0.01;

const _phoneMargin = 0.04;
const _phoneTop = 0.01;

class BodyPage extends StatefulWidget {
  const BodyPage({super.key});

  @override
  State<BodyPage> createState() => _BodyPageState();
}

class _BodyPageState extends State<BodyPage> {
  FigureSide side = FigureSide.front;
  BodyArea? hovered;

  /// A list route is already up, so a second tap does not stack another one.
  var _listOpen = false;

  void _hover(BodyArea? area) {
    if (hovered == area) return;
    setState(() => hovered = area);
  }

  void _openList({Set<BodyArea> areas = const {}, bool focusSearch = false}) {
    if (_listOpen) return;
    _listOpen = true;
    showNote(
      context,
      areas.isEmpty
          ? 'Showing every exercise.'
          : 'Showing ${areas.first.label}.',
    );
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) =>
                ExerciseListPage(initialAreas: areas, focusSearch: focusSearch),
          ),
        )
        .whenComplete(() {
          if (mounted) _listOpen = false;
        });
  }

  void _select(BodyArea area) => _openList(areas: {area});

  void _setSide(FigureSide value) {
    setState(() {
      side = value;
      hovered = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= _wideBreakpoint;
        return wide ? _wide(constraints.biggest) : _narrow(constraints.biggest);
      },
    );
  }

  Widget _wide(Size page) {
    final margin = page.width * _wideMargin;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        margin,
        page.height * _wideTop,
        margin,
        margin,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 5,
            child: Column(
              children: [
                Expanded(child: _figure()),
                SizedBox(height: page.height * 0.015),
                _bottomAccess(),
              ],
            ),
          ),
          SizedBox(width: margin),
          Expanded(
            flex: 4,
            child: AreaMovementsPanel(area: hovered, active: false),
          ),
        ],
      ),
    );
  }

  Widget _narrow(Size page) {
    final margin = page.width * _phoneMargin;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        margin,
        page.height * _phoneTop,
        margin,
        margin,
      ),
      child: Column(
        children: [
          Expanded(child: _figure()),
          const SizedBox(height: 8),
          _bottomAccess(),
        ],
      ),
    );
  }

  Widget _bottomAccess() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _searchButton(),
        const SizedBox(height: 8),
        SizedBox(
          height: 52,
          child: Stack(
            alignment: Alignment.center,
            children: [
              _allButton(),
              Align(alignment: Alignment.centerRight, child: _handle()),
            ],
          ),
        ),
      ],
    );
  }

  Widget _searchButton() {
    final ink = context.mending.ink;
    return Material(
      color: context.mending.paper,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        key: const Key('body-search'),
        onTap: () => _openList(focusSearch: true),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 44,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: ink.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Icon(Icons.search, size: 20, color: ink),
              ),
              Text('Search', style: TextStyle(color: ink, fontSize: 16)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _handle() {
    return GestureDetector(
      key: const Key('exercise-handle'),
      behavior: HitTestBehavior.opaque,
      onTap: _openList,
      onVerticalDragEnd: (details) {
        if ((details.primaryVelocity ?? 0) < -200) _openList();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        child: Container(
          width: 36,
          height: 4,
          decoration: BoxDecoration(
            color: context.mending.ink.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    );
  }

  Widget _allButton() {
    return AreaControl(
      label: 'All',
      selected: false,
      fontSize: 20,
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
      onHover: (_) {},
      onTap: _openList,
    );
  }

  Widget _sideToggle() {
    return SegmentedButton<FigureSide>(
      direction: Axis.vertical,
      showSelectedIcon: false,
      style: SegmentedButton.styleFrom(
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
      ),
      segments: const [
        ButtonSegment(value: FigureSide.front, label: Text('Front')),
        ButtonSegment(value: FigureSide.back, label: Text('Back')),
      ],
      selected: {side},
      onSelectionChanged: (value) => _setSide(value.first),
    );
  }

  Widget _figure() {
    return BodyFigure(
      side: side,
      hovered: hovered,
      selected: null,
      onHover: _hover,
      onSelected: _select,
      besideHeadLeft: _control(BodyArea.wholeBody),
      besideHeadRight: _control(BodyArea.other),
      besideFeet: _sideToggle(),
    );
  }

  Widget _control(BodyArea area) {
    return AreaControl(
      label: area.label,
      selected: false,
      onHover: (on) => _hover(on ? area : null),
      onTap: () => _select(area),
    );
  }
}
