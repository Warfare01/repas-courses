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

  void _clearBought(BuildContext context) {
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
      destructive: true,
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
        onClearBought: bought == 0 ? null : () => _clearBought(context),
        onClearAll: total == 0 ? null : () => _clearAll(context),
      ),
      itemCount: groups.length,
      onReorderItem: (int oldIndex, int newIndex) =>
          _reorder(groups, oldIndex, newIndex),
      itemBuilder: (BuildContext context, int index) {
        final ShoppingGroup group = groups[index];
        final AisleStyle style = aisleStyle(group.aisle);
        final ColorScheme scheme = Theme.of(context).colorScheme;
        final bool complete = group.boughtCount == group.lines.length;

        return Padding(
          key: ValueKey<Aisle>(group.aisle),
          padding: const EdgeInsets.only(bottom: 12),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 6, 8),
              child: Column(
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: style.color.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(11),
                        ),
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
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: complete
                              ? scheme.primaryContainer
                              : scheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            if (complete) ...<Widget>[
                              Icon(
                                Icons.check,
                                size: 13,
                                color: scheme.onPrimaryContainer,
                              ),
                              const SizedBox(width: 3),
                            ],
                            Text(
                              '${group.boughtCount}/${group.lines.length}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: complete
                                    ? scheme.onPrimaryContainer
                                    : scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      ReorderableDragStartListener(
                        index: index,
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Icon(
                            Icons.drag_handle,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  for (ShoppingLine line in group.lines)
                    _ShoppingRow(
                      line: line,
                      onToggle: () => store.toggleLine(store.weekStart, line),
                      onRemove: () => store.removeLine(store.weekStart, line),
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
    final double progress = total == 0 ? 0 : bought / total;
    final int percent = (progress * 100).round();

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: <Color>[
                        scheme.primary,
                        Color.lerp(scheme.primary, scheme.tertiary, 0.5)!,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(
                    Icons.shopping_cart,
                    color: scheme.onPrimary,
                    size: 23,
                  ),
                ),
                const SizedBox(width: 12),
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
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Semaine ${formatWeekRange(store.weekStart)}',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (total > 0)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '$percent %',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: progress,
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
  const _ShoppingRow({
    required this.line,
    required this.onToggle,
    required this.onRemove,
  });

  final ShoppingLine line;
  final VoidCallback onToggle;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onToggle,
      child: Row(
        children: <Widget>[
          Checkbox(
            value: line.checked,
            visualDensity: VisualDensity.compact,
            onChanged: (_) => onToggle(),
          ),
          const SizedBox(width: 2),
          Expanded(
            child: Text(
              line.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                decoration: line.checked ? TextDecoration.lineThrough : null,
                color: line.checked
                    ? scheme.onSurfaceVariant
                    : scheme.onSurface,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: line.checked
                  ? scheme.surfaceContainerHighest.withValues(alpha: 0.5)
                  : scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              line.quantityLabel,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                decoration: line.checked ? TextDecoration.lineThrough : null,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Retirer',
            visualDensity: VisualDensity.compact,
            iconSize: 18,
            color: scheme.onSurfaceVariant,
            icon: const Icon(Icons.close),
            onPressed: onRemove,
          ),
        ],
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
    final String name = cleanText(_name.text, maxIngredientNameLength);
    if (name.isEmpty) {
      setState(() => _error = 'Écris le nom de l\'article.');
      return;
    }
    final double quantity = cleanQuantity(_quantity.text, fallback: 1);
    Navigator.of(context).pop(
      ExtraItem(
        id: newId(),
        name: name,
        quantity: quantity,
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
              inputFormatters: <TextInputFormatter>[
                LengthLimitingTextInputFormatter(maxIngredientNameLength),
              ],
              decoration: InputDecoration(
                labelText: 'Article',
                hintText: 'Exemple : Papier toilette',
                prefixIcon: const Icon(Icons.add_shopping_cart),
                errorText: _error,
              ),
              onSubmitted: (_) => _submit(),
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
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                      LengthLimitingTextInputFormatter(9),
                    ],
                    decoration: const InputDecoration(labelText: 'Quantité'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<Unit>(
                    initialValue: _unit,
                    isExpanded: true,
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
              isExpanded: true,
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
