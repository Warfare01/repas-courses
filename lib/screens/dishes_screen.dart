import 'package:material_ui/material_ui.dart';

import '../main.dart' show confirm, showMessage;
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import 'dish_editor_screen.dart';

class DishesScreen extends StatefulWidget {
  const DishesScreen({super.key, required this.store});

  final AppStore store;

  @override
  State<DishesScreen> createState() => _DishesScreenState();
}

class _DishesScreenState extends State<DishesScreen> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _openEditor([Dish? dish]) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DishEditorScreen(store: widget.store, dish: dish),
      ),
    );
  }

  Future<void> _duplicate(Dish dish) async {
    widget.store.addDish(
      Dish(
        id: newId(),
        name: '${dish.name} (copie)',
        category: dish.category,
        ingredients: dish.ingredients.map((Ingredient i) => i.copy()).toList(),
        servings: dish.servings,
      ),
    );
    showMessage(context, 'Plat copié.');
  }

  Future<void> _delete(Dish dish) async {
    final bool ok = await confirm(
      context,
      title: 'Supprimer ce plat ?',
      message: '« ${dish.name} » sera supprimé. Il sera aussi retiré des repas '
          'déjà prévus.',
      confirmLabel: 'Supprimer',
    );
    if (ok) {
      widget.store.deleteDish(dish.id);
      if (mounted) {
        showMessage(context, 'Plat supprimé.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final List<Dish> dishes = widget.store.data.dishes
        .where((Dish d) =>
            _query.isEmpty ||
            d.name.toLowerCase().contains(_query.trim().toLowerCase()))
        .toList()
      ..sort((Dish a, Dish b) =>
          a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        const double spacing = 12;
        final int columns = constraints.maxWidth >= 1240
            ? 3
            : constraints.maxWidth >= 820
                ? 2
                : 1;
        final double itemWidth =
            (constraints.maxWidth - 32 - spacing * (columns - 1)) / columns;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _search,
                      decoration: const InputDecoration(
                        hintText: 'Rechercher par nom',
                        prefixIcon: Icon(Icons.search),
                      ),
                      onChanged: (String value) =>
                          setState(() => _query = value),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.icon(
                    onPressed: () => _openEditor(),
                    icon: const Icon(Icons.add, size: 20),
                    label: const Text('Nouveau plat'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 4),
                child: Text(
                  '${dishes.length} plat${dishes.length > 1 ? 's' : ''}',
                  style: TextStyle(
                    fontSize: 13,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (dishes.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: Text('Aucun plat ne correspond à la recherche.'),
                  ),
                ),
              Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: dishes
                    .map(
                      (Dish dish) => SizedBox(
                        width: itemWidth,
                        child: _DishCard(
                          dish: dish,
                          onEdit: () => _openEditor(dish),
                          onDuplicate: () => _duplicate(dish),
                          onDelete: () => _delete(dish),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }
}

class _DishCard extends StatelessWidget {
  const _DishCard({
    required this.dish,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
  });

  final Dish dish;
  final VoidCallback onEdit;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          dish.name,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${dish.category.label} · ${dish.servings} portions',
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Actions',
                    onSelected: (String value) {
                      switch (value) {
                        case 'edit':
                          onEdit();
                        case 'duplicate':
                          onDuplicate();
                        case 'delete':
                          onDelete();
                      }
                    },
                    itemBuilder: (BuildContext context) =>
                        const <PopupMenuEntry<String>>[
                      PopupMenuItem<String>(
                        value: 'edit',
                        child: Text('Modifier'),
                      ),
                      PopupMenuItem<String>(
                        value: 'duplicate',
                        child: Text('Dupliquer'),
                      ),
                      PopupMenuItem<String>(
                        value: 'delete',
                        child: Text('Supprimer'),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: dish.ingredients
                    .map(
                      (Ingredient ingredient) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: aisleStyle(ingredient.aisle)
                              .color
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${ingredient.name} · '
                          '${formatQuantity(ingredient.quantity, ingredient.unit)}',
                          style: TextStyle(
                            fontSize: 11,
                            color: aisleStyle(ingredient.aisle).color,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
