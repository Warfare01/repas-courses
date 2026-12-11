import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../main.dart' show confirm, showMessage;
import '../models.dart';
import '../shopping.dart';
import '../store.dart';
import '../theme.dart';

class ShoppingScreen extends StatelessWidget {
  const ShoppingScreen({super.key, required this.store});

  final AppStore store;

  Future<void> _addExtra(BuildContext context) async {
    final ExtraItem? item = await showDialog<ExtraItem>(
      context: context,
      builder: (BuildContext context) => const _ExtraDialog(),
    );
    if (item != null) {
      store.addExtra(store.weekStart, item);
    }
  }

  Future<void> _share(BuildContext context) async {
    final String text = shoppingListAsText(store.data, store.weekStart);
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      showMessage(context, 'Liste copiée. Tu peux la coller dans un message.');
    }
  }

  Future<void> _clearBought(BuildContext context) async {
    store.clearBought(store.weekStart);
    showMessage(context, 'Articles achetés retirés de la liste.');
  }

  Future<void> _clearAll(BuildContext context) async {
    final bool ok = await confirm(
      context,
      title: 'Vider toute la liste ?',
      message: 'Tous les articles de la semaine seront retirés, même ceux qui '
          'ne sont pas encore achetés.',
      confirmLabel: 'Tout vider',
    );
    if (ok) {
      store.clearShopping(store.weekStart);
      if (context.mounted) {
        showMessage(context, 'Liste vidée.');
      }
    }
  }

  void _reorder(List<ShoppingGroup> groups, int oldIndex, int newIndex) {
    final List<ShoppingGroup> reordered = List<ShoppingGroup>.of(groups);
    final ShoppingGroup moved = reordered.removeAt(oldIndex);
    reordered.insert(newIndex, moved);

    final List<Aisle> displayed =
        groups.map((ShoppingGroup g) => g.aisle).toList();
    final List<Aisle> newOrder =
        reordered.map((ShoppingGroup g) => g.aisle).toList();
    final List<Aisle> order = List<Aisle>.of(store.data.settings.aisleOrder);
    int cursor = 0;
    for (int i = 0; i < order.length; i++) {
      if (displayed.contains(order[i])) {
        order[i] = newOrder[cursor];
        cursor++;
      }
    }
    store.setAisleOrder(order);
  }

  @override
  Widget build(BuildContext context) {
    final List<ShoppingGroup> groups =
        buildShoppingGroups(store.data, store.weekStart);
    final int total = groups.fold<int>(
      0,
      (int sum, ShoppingGroup group) => sum + group.lines.length,
    );
    final int bought = groups.fold<int>(
      0,
      (int sum, ShoppingGroup group) => sum + group.boughtCount,
    );

    return ReorderableListView.builder(
      padding: const EdgeInsets.all(16),
      buildDefaultDragHandles: false,
      header: _Header(
        store: store,
        total: total,
        bought: bought,
        onAdd: () => _addExtra(context),
        onShare: () => _share(context),
        onClearBought: total == 0 ? null : () => _clearBought(context),
        onClearAll: total == 0 ? null : () => _clearAll(context),
      ),
      itemCount: groups.length,
      onReorderItem: (int oldIndex, int newIndex) =>
          _reorder(groups, oldIndex, newIndex),
      itemBuilder: (BuildContext context, int index) {
        final ShoppingGroup group = groups[index];
        final AisleStyle style = aisleStyle(group.aisle);
        return Padding(
          key: ValueKey<Aisle>(group.aisle),
          padding: const EdgeInsets.only(bottom: 12),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 8, 8),
              child: Column(
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: style.color.withValues(alpha: 0.18),
                        child: Icon(style.icon, size: 18, color: style.color),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          group.aisle.label,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: style.color,
                          ),
                        ),
                      ),
                      Text(
                        '${group.boughtCount}/${group.lines.length}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      ReorderableDragStartListener(
                        index: index,
                        child: const Padding(
                          padding: EdgeInsets.all(8),
                          child: Icon(Icons.drag_handle),
                        ),
                      ),
                    ],
                  ),
                  for (ShoppingLine line in group.lines)
                    _ShoppingRow(
                      line: line,
                      onToggle: () => store.toggleLine(store.weekStart, line),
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

class _Header extends StatelessWidget {
  const _Header({
    required this.store,
    required this.total,
    required this.bought,
    required this.onAdd,
    required this.onShare,
    required this.onClearBought,
    required this.onClearAll,
  });

  final AppStore store;
  final int total;
  final int bought;
  final VoidCallback onAdd;
  final VoidCallback onShare;
  final VoidCallback? onClearBought;
  final VoidCallback? onClearAll;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.shopping_cart, color: scheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        bought == 1
                            ? '1 article sur $total achetés'
                            : '$bought articles sur $total achetés',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Semaine ${formatWeekRange(store.weekStart)}',
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: total == 0 ? 0 : bought / total,
                minHeight: 8,
                backgroundColor: scheme.surfaceContainerHighest,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                FilledButton.tonalIcon(
                  onPressed: onAdd,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Ajouter un article'),
                ),
                FilledButton.tonalIcon(
                  onPressed: onShare,
                  icon: const Icon(Icons.copy, size: 18),
                  label: const Text('Partager en texte'),
                ),
                OutlinedButton.icon(
                  onPressed: onClearBought,
                  icon: const Icon(Icons.shopping_bag_outlined, size: 18),
                  label: const Text('Vider ce qui est acheté'),
                ),
                TextButton.icon(
                  onPressed: onClearAll,
                  icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                  label: const Text('Tout vider'),
                ),
              ],
            ),
            if (total == 0) ...<Widget>[
              const SizedBox(height: 12),
              Text(
                'La liste est vide. Choisis des plats dans la semaine : les '
                'ingrédients arrivent ici tout seuls.',
                style: TextStyle(
                  fontSize: 13,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ShoppingRow extends StatelessWidget {
  const _ShoppingRow({required this.line, required this.onToggle});

  final ShoppingLine line;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onToggle,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: <Widget>[
            Checkbox(
              value: line.checked,
              onChanged: (_) => onToggle(),
            ),
            Expanded(
              child: Text(
                line.name,
                style: TextStyle(
                  fontSize: 15,
                  decoration: line.checked ? TextDecoration.lineThrough : null,
                  color: line.checked ? scheme.onSurfaceVariant : scheme.onSurface,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              line.quantityLabel,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                decoration: line.checked ? TextDecoration.lineThrough : null,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 6),
          ],
        ),
      ),
    );
  }
}

class _ExtraDialog extends StatefulWidget {
  const _ExtraDialog();

  @override
  State<_ExtraDialog> createState() => _ExtraDialogState();
}

class _ExtraDialogState extends State<_ExtraDialog> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _quantity = TextEditingController(text: '1');
  Unit _unit = Unit.piece;
  Aisle _aisle = Aisle.epicerie;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _quantity.dispose();
    super.dispose();
  }

  void _submit() {
    final String name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Écris le nom de l\'article.');
      return;
    }
    final double quantity =
        double.tryParse(_quantity.text.replaceAll(',', '.')) ?? 1;
    Navigator.of(context).pop(
      ExtraItem(
        id: newId(),
        name: name,
        quantity: quantity <= 0 ? 1 : quantity,
        unit: _unit,
        aisle: _aisle,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Ajouter un article'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            TextField(
              controller: _name,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Article',
                hintText: 'Exemple : Papier toilette',
                errorText: _error,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                SizedBox(
                  width: 100,
                  child: TextField(
                    controller: _quantity,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Quantité'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<Unit>(
                    initialValue: _unit,
                    decoration: const InputDecoration(labelText: 'Unité'),
                    items: Unit.values
                        .map((Unit u) => DropdownMenuItem<Unit>(
                              value: u,
                              child: Text(u.label),
                            ))
                        .toList(),
                    onChanged: (Unit? value) {
                      if (value != null) {
                        setState(() => _unit = value);
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<Aisle>(
              initialValue: _aisle,
              decoration: const InputDecoration(labelText: 'Rayon'),
              items: Aisle.values
                  .map((Aisle a) => DropdownMenuItem<Aisle>(
                        value: a,
                        child: Row(
                          children: <Widget>[
                            Icon(
                              aisleStyle(a).icon,
                              size: 18,
                              color: aisleStyle(a).color,
                            ),
                            const SizedBox(width: 8),
                            Text(a.label),
                          ],
                        ),
                      ))
                  .toList(),
              onChanged: (Aisle? value) {
                if (value != null) {
                  setState(() => _aisle = value);
                }
              },
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Ajouter'),
        ),
      ],
    );
  }
}
