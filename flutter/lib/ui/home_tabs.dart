import 'package:flutter/material.dart';

import '../domain/home_tab.dart';
import '../state/mending_scope.dart';
import 'confirm_delete.dart';
import 'outline_controls.dart';
import 'theme.dart';

/// Asks for a tab name. Empty or cancel returns null.
Future<String?> askHomeTabName(
  BuildContext context, {
  required String title,
  String initial = '',
  required String confirm,
}) async {
  final name = await showDialog<String>(
    context: context,
    builder: (dialogContext) => _HomeTabNameDialog(
      title: title,
      initial: initial,
      confirm: confirm,
    ),
  );
  final trimmed = name?.trim() ?? '';
  if (trimmed.isEmpty) return null;
  return trimmed;
}

/// Owns the name field so the controller lives until the dialog route is gone.
class _HomeTabNameDialog extends StatefulWidget {
  const _HomeTabNameDialog({
    required this.title,
    required this.initial,
    required this.confirm,
  });

  final String title;
  final String initial;
  final String confirm;

  @override
  State<_HomeTabNameDialog> createState() => _HomeTabNameDialogState();
}

class _HomeTabNameDialogState extends State<_HomeTabNameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ink = context.mending.ink;
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        key: const Key('home-tab-name'),
        controller: _controller,
        autofocus: true,
        textInputAction: TextInputAction.done,
        decoration: const InputDecoration(hintText: 'Name'),
        onSubmitted: (value) => Navigator.of(context).pop(value),
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        OutlinedButton(
          key: const Key('home-tab-name-cancel'),
          onPressed: () => Navigator.of(context).pop(),
          style: stadiumOutline(ink),
          child: const Text('Cancel'),
        ),
        OutlinedButton(
          key: const Key('home-tab-name-save'),
          onPressed: () => Navigator.of(context).pop(_controller.text),
          style: stadiumOutline(ink),
          child: Text(widget.confirm),
        ),
      ],
    );
  }
}

/// Rename, reorder, and delete the open profile's Home tabs.
Future<void> showHomeTabEditor(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.mending.paper,
    builder: (sheetContext) => const _HomeTabEditor(),
  );
}

/// Named tabs, a + tab, and a gear. [onHoverTab] fires while a routine drag
/// sits on a tab. [onDropOnTab] fires when that drag is released on a tab.
class HomeTabStrip extends StatelessWidget {
  const HomeTabStrip({
    super.key,
    required this.tabs,
    required this.selectedId,
    required this.onSelect,
    required this.onAdd,
    required this.onEdit,
    this.dragging = false,
    this.onHoverTab,
    this.onDropOnTab,
  });

  final List<HomeTab> tabs;
  final String selectedId;
  final ValueChanged<String> onSelect;
  final VoidCallback onAdd;
  final VoidCallback onEdit;
  final bool dragging;
  final ValueChanged<String>? onHoverTab;
  final ValueChanged<String>? onDropOnTab;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            key: const Key('home-tab-strip'),
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final tab in tabs) ...[
                  _TabChip(
                    tab: tab,
                    selected: tab.id == selectedId,
                    dragging: dragging,
                    onSelect: () => onSelect(tab.id),
                    onHover: onHoverTab,
                    onDrop: onDropOnTab,
                  ),
                  const SizedBox(width: 8),
                ],
                _AddTabChip(onAdd: onAdd),
              ],
            ),
          ),
        ),
        const SizedBox(width: 4),
        CircleIconButton(
          buttonKey: const Key('home-tab-edit'),
          tooltip: 'Edit tabs',
          icon: Icons.settings,
          onPressed: onEdit,
        ),
      ],
    );
  }
}

class _TabChip extends StatelessWidget {
  const _TabChip({
    required this.tab,
    required this.selected,
    required this.dragging,
    required this.onSelect,
    this.onHover,
    this.onDrop,
  });

  final HomeTab tab;
  final bool selected;
  final bool dragging;
  final VoidCallback onSelect;
  final ValueChanged<String>? onHover;
  final ValueChanged<String>? onDrop;

  @override
  Widget build(BuildContext context) {
    final chip = _TabLook(
      key: Key('home-tab-${tab.id}'),
      label: tab.name,
      selected: selected,
      onTap: onSelect,
    );
    if (!dragging) return chip;
    return DragTarget<String>(
      onMove: (_) => onHover?.call(tab.id),
      onAcceptWithDetails: (details) => onDrop?.call(tab.id),
      builder: (context, candidate, _) {
        return _TabLook(
          key: Key('home-tab-${tab.id}'),
          label: tab.name,
          selected: selected || candidate.isNotEmpty,
          onTap: onSelect,
        );
      },
    );
  }
}

class _AddTabChip extends StatelessWidget {
  const _AddTabChip({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return _TabLook(
      key: const Key('home-tab-add'),
      label: '+',
      selected: false,
      onTap: onAdd,
    );
  }
}

class _TabLook extends StatelessWidget {
  const _TabLook({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = context.mending.ink;
    final blue = context.mending.blue;
    return Material(
      color: selected
          ? blue.withValues(alpha: paletteQuiet)
          : context.mending.surface,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? blue : ink.withValues(alpha: paletteAlpha45),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? blue : ink,
              fontSize: 14,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeTabEditor extends StatefulWidget {
  const _HomeTabEditor();

  @override
  State<_HomeTabEditor> createState() => _HomeTabEditorState();
}

class _HomeTabEditorState extends State<_HomeTabEditor> {
  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final tabs = model.ownHomeTabs;
    final ink = context.mending.ink;
    final height = MediaQuery.sizeOf(context).height * 0.55;
    return SafeArea(
      child: SizedBox(
        height: height,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Edit tabs',
                style: TextStyle(
                  color: ink,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ReorderableListView(
                  buildDefaultDragHandles: false,
                  onReorderItem: (from, to) {
                    final next = List.of(tabs);
                    final tab = next.removeAt(from);
                    next.insert(to, tab);
                    model.reorderHomeTabs(next);
                  },
                  children: [
                    for (var i = 0; i < tabs.length; i++)
                      _EditorRow(
                        key: ValueKey(tabs[i].id),
                        tab: tabs[i],
                        index: i,
                        canDelete: tabs.length > 1,
                        onRename: () => _rename(tabs[i]),
                        onDelete: () => _delete(tabs[i], tabs),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton(
                  key: const Key('home-tab-edit-done'),
                  onPressed: () => Navigator.of(context).pop(),
                  style: stadiumOutline(ink),
                  child: const Text('Done'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _rename(HomeTab tab) async {
    final name = await askHomeTabName(
      context,
      title: 'Rename tab',
      initial: tab.name,
      confirm: 'Save',
    );
    if (name == null || !mounted) return;
    await MendingScope.of(context).renameHomeTab(tab.id, name);
  }

  Future<void> _delete(HomeTab tab, List<HomeTab> tabs) async {
    final model = MendingScope.of(context);
    final count = [
      for (final routine in model.ownRoutines)
        if (routine.kind == tab.id) routine,
    ].length;
    if (count == 0) {
      final yes = await confirmDelete(
        context,
        title: 'Delete tab',
        message: 'Delete ${tab.name}?',
        cancelKey: const Key('home-tab-delete-cancel'),
        confirmKey: const Key('home-tab-delete-confirm'),
        centerActions: true,
      );
      if (!yes || !mounted) return;
      final fallback = [
        for (final other in tabs)
          if (other.id != tab.id) other,
      ].first;
      await model.deleteHomeTab(tab.id, moveTo: fallback.id);
      return;
    }
    final moveTo = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        final ink = dialogContext.mending.ink;
        return AlertDialog(
          title: Text('Delete ${tab.name}?'),
          content: const Text('Move its routines to'),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            for (final other in tabs)
              if (other.id != tab.id)
                OutlinedButton(
                  key: Key('home-tab-move-${other.id}'),
                  onPressed: () => Navigator.of(dialogContext).pop(other.id),
                  style: stadiumOutline(ink),
                  child: Text(other.name),
                ),
            OutlinedButton(
              key: const Key('home-tab-delete-cancel'),
              onPressed: () => Navigator.of(dialogContext).pop(),
              style: stadiumOutline(ink),
              child: const Text('Cancel'),
            ),
          ],
        );
      },
    );
    if (moveTo == null || !mounted) return;
    await model.deleteHomeTab(tab.id, moveTo: moveTo);
  }
}

class _EditorRow extends StatelessWidget {
  const _EditorRow({
    super.key,
    required this.tab,
    required this.index,
    required this.canDelete,
    required this.onRename,
    required this.onDelete,
  });

  final HomeTab tab;
  final int index;
  final bool canDelete;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final ink = context.mending.ink;
    return ListTile(
      key: Key('home-tab-row-${tab.id}'),
      contentPadding: EdgeInsets.zero,
      leading: ReorderableDragStartListener(
        index: index,
        child: Icon(Icons.drag_handle, color: ink),
      ),
      title: Text(
        tab.name,
        style: TextStyle(color: ink, fontSize: 16, fontWeight: FontWeight.w700),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleIconButton(
            buttonKey: Key('home-tab-rename-${tab.id}'),
            tooltip: 'Rename',
            icon: Icons.edit,
            compact: true,
            onPressed: onRename,
          ),
          if (canDelete) ...[
            const SizedBox(width: 4),
            CircleIconButton(
              buttonKey: Key('home-tab-delete-${tab.id}'),
              tooltip: 'Delete',
              icon: Icons.delete_outline,
              compact: true,
              onPressed: onDelete,
            ),
          ],
        ],
      ),
    );
  }
}
