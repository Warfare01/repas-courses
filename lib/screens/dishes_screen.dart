import 'dart:math' as math;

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
  DishCategory? _category;
  bool _favoritesOnly = false;

  /// Dernier plat ajouté : il reste en haut de la liste pour être visible
  /// tout de suite, même si la liste est longue.
  String? _recentId;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _openEditor([Dish? dish]) async {
    final Dish? saved = await Navigator.of(context).push<Dish>(
      MaterialPageRoute<Dish>(
        builder: (_) => DishEditorScreen(store: widget.store, dish: dish),
      ),
    );
    if (!mounted || saved == null || dish != null) {
      return;
    }
    setState(() {
      _recentId = saved.id;
      _category = null;
      _favoritesOnly = false;
      if (_query.trim().isNotEmpty &&
          !saved.name.toLowerCase().contains(_query.trim().toLowerCase())) {
        _search.clear();
        _query = '';
      }
    });
  }

  void _openDish(Dish dish) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) => _DishDetailSheet(
        store: widget.store,
        dishId: dish.id,
        onEdit: () {
          Navigator.of(sheetContext).pop();
          _openEditor(dish);
        },
      ),
    );
  }

  void _duplicate(Dish dish) {
    final bool added = widget.store.addDish(
      Dish(
        id: newId(),
        name: cleanText('${dish.name} (copie)', maxDishNameLength),
        category: dish.category,
        ingredients: dish.ingredients.map((Ingredient i) => i.copy()).toList(),
        servings: dish.servings,
        steps: List<String>.of(dish.steps),
        favorite: false,
      ),
    );
    showMessage(
      context,
      added ? 'Plat copié.' : 'Limite de $maxDishes plats atteinte.',
    );
  }

  Future<void> _delete(Dish dish) async {
    final bool ok = await confirm(
      context,
      title: 'Supprimer ce plat ?',
      message: '« ${dish.name} » sera supprimé. Il sera aussi retiré des repas '
          'déjà prévus.',
      confirmLabel: 'Supprimer',
      destructive: true,
    );
    if (ok) {
      widget.store.deleteDish(dish.id);
      if (mounted) {
        showMessage(context, 'Plat supprimé.');
      }
    }
  }

  void _resetFilters() {
    _search.clear();
    setState(() {
      _query = '';
      _category = null;
      _favoritesOnly = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final String query = _query.trim().toLowerCase();
    final List<Dish> dishes = widget.store.data.dishes
        .where((Dish d) =>
            (_category == null || d.category == _category) &&
            (!_favoritesOnly || d.favorite) &&
            (query.isEmpty || d.name.toLowerCase().contains(query)))
        .toList()
      ..sort((Dish a, Dish b) {
        if (a.id == _recentId) {
          return -1;
        }
        if (b.id == _recentId) {
          return 1;
        }
        if (a.favorite != b.favorite) {
          return a.favorite ? -1 : 1;
        }
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    final bool filtered =
        query.isNotEmpty || _category != null || _favoritesOnly;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        const double spacing = 12;
        final int columns = constraints.maxWidth >= 1240
            ? 3
            : constraints.maxWidth >= 820
                ? 2
                : 1;
        final int rows = (dishes.length / columns).ceil();

        // Liste paresseuse : seules les cartes visibles sont construites.
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: rows + 1,
          itemBuilder: (BuildContext context, int index) {
            if (index == 0) {
              return _buildHeader(
                context,
                dishes.length,
                filtered,
                narrow: constraints.maxWidth < 560,
              );
            }
            final int start = (index - 1) * columns;
            final List<Dish> rowDishes = dishes.sublist(
              start,
              math.min(start + columns, dishes.length),
            );
            return Padding(
              padding: const EdgeInsets.only(bottom: spacing),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (int column = 0; column < columns; column++) ...<Widget>[
                      if (column > 0) const SizedBox(width: spacing),
                      Expanded(
                        child: column < rowDishes.length
                            ? _DishCard(
                                dish: rowDishes[column],
                                isNew: rowDishes[column].id == _recentId,
                                onOpen: () => _openDish(rowDishes[column]),
                                onFavorite: () => widget.store
                                    .toggleFavorite(rowDishes[column].id),
                                onEdit: () => _openEditor(rowDishes[column]),
                                onDuplicate: () => _duplicate(rowDishes[column]),
                                onDelete: () => _delete(rowDishes[column]),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildHeader(
    BuildContext context,
    int count,
    bool filtered, {
    required bool narrow,
  }) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Widget searchField = TextField(
      controller: _search,
      decoration: InputDecoration(
        hintText: 'Rechercher par nom',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _query.isEmpty
            ? null
            : IconButton(
                tooltip: 'Effacer',
                icon: const Icon(Icons.clear),
                onPressed: () {
                  _search.clear();
                  setState(() => _query = '');
                },
              ),
      ),
      onChanged: (String value) => setState(() => _query = value),
    );
    final Widget addButton = FilledButton.icon(
      onPressed: () => _openEditor(),
      icon: const Icon(Icons.add, size: 20),
      label: const Text('Nouveau plat'),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (narrow) ...<Widget>[
          searchField,
          const SizedBox(height: 10),
          addButton,
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(child: searchField),
              const SizedBox(width: 10),
              addButton,
            ],
          ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            ChoiceChip(
              label: const Text('Tous'),
              selected: _category == null && !_favoritesOnly,
              onSelected: (_) => setState(() {
                _category = null;
                _favoritesOnly = false;
              }),
            ),
            for (DishCategory category in DishCategory.values)
              ChoiceChip(
                label: Text(category.shortLabel),
                selected: _category == category,
                onSelected: (_) => setState(() {
                  _category = _category == category ? null : category;
                }),
              ),
            FilterChip(
              avatar: Icon(
                _favoritesOnly ? Icons.star : Icons.star_border,
                size: 16,
                color: _favoritesOnly ? scheme.onPrimaryContainer : null,
              ),
              label: const Text('Favoris'),
              selected: _favoritesOnly,
              onSelected: (bool value) =>
                  setState(() => _favoritesOnly = value),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '$count plat${count > 1 ? 's' : ''}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (filtered)
                TextButton(
                  onPressed: _resetFilters,
                  child: const Text('Tout afficher'),
                ),
            ],
          ),
        ),
        if (count == 0)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 36),
            child: Center(
              child: Text('Aucun plat ne correspond à la recherche.'),
            ),
          ),
      ],
    );
  }
}

class _DishCard extends StatelessWidget {
  const _DishCard({
    required this.dish,
    required this.isNew,
    required this.onOpen,
    required this.onFavorite,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
  });

  final Dish dish;
  final bool isNew;
  final VoidCallback onOpen;
  final VoidCallback onFavorite;
  final VoidCallback onEdit;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;

  static const int _maxChips = 5;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AisleStyle category = categoryStyle(dish.category);
    final List<Ingredient> shown =
        dish.ingredients.take(_maxChips).toList(growable: false);
    final int hidden = dish.ingredients.length - shown.length;

    return Card(
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: category.color.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(category.icon, size: 19, color: category.color),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          dish.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                '${dish.category.label} · ${dish.servings} portions'
                                '${dish.steps.isNotEmpty ? ' · ${dish.steps.length} étape${dish.steps.length > 1 ? 's' : ''}' : ''}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            if (isNew) ...<Widget>[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'Nouveau',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: scheme.onPrimaryContainer,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: dish.favorite
                        ? 'Retirer des favoris'
                        : 'Ajouter aux favoris',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      dish.favorite ? Icons.star : Icons.star_border,
                      color: dish.favorite
                          ? const Color(0xFFE0A100)
                          : scheme.onSurfaceVariant,
                    ),
                    onPressed: onFavorite,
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
              if (shown.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      for (Ingredient ingredient in shown)
                        _IngredientChip(ingredient: ingredient),
                      if (hidden > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '+$hidden',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _IngredientChip extends StatelessWidget {
  const _IngredientChip({required this.ingredient});

  final Ingredient ingredient;

  @override
  Widget build(BuildContext context) {
    final Color color = aisleStyle(ingredient.aisle).color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '${ingredient.name} · '
        '${formatQuantity(ingredient.quantity, ingredient.unit)}',
        style: TextStyle(
          fontSize: 11,
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Fiche d'un plat : ingrédients et étapes de préparation.
class _DishDetailSheet extends StatelessWidget {
  const _DishDetailSheet({
    required this.store,
    required this.dishId,
    required this.onEdit,
  });

  final AppStore store;
  final String dishId;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (BuildContext context, Widget? child) {
        final Dish? dish = store.dishById(dishId);
        if (dish == null) {
          return const SizedBox(
            height: 160,
            child: Center(child: Text('Ce plat a été supprimé.')),
          );
        }
        return _buildSheet(context, dish);
      },
    );
  }

  Widget _buildSheet(BuildContext context, Dish dish) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AisleStyle category = categoryStyle(dish.category);
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.82,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 12, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: category.color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(category.icon, size: 23, color: category.color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        dish.name,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${dish.category.label} · ${dish.servings} portions',
                        style: TextStyle(
                          fontSize: 13,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: dish.favorite
                      ? 'Retirer des favoris'
                      : 'Ajouter aux favoris',
                  icon: Icon(
                    dish.favorite ? Icons.star : Icons.star_border,
                    color: dish.favorite
                        ? const Color(0xFFE0A100)
                        : scheme.onSurfaceVariant,
                  ),
                  onPressed: () => store.toggleFavorite(dish.id),
                ),
              ],
            ),
          ),
          const Divider(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
              children: <Widget>[
                _SheetTitle(
                  icon: Icons.shopping_basket_outlined,
                  label: 'Ingrédients (${dish.ingredients.length})',
                ),
                const SizedBox(height: 8),
                if (dish.ingredients.isEmpty)
                  Text(
                    'Aucun ingrédient.',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                for (Ingredient ingredient in dish.ingredients)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: aisleStyle(ingredient.aisle)
                                .color
                                .withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Icon(
                            aisleStyle(ingredient.aisle).icon,
                            size: 16,
                            color: aisleStyle(ingredient.aisle).color,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            ingredient.name,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Text(
                          formatQuantity(ingredient.quantity, ingredient.unit),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 18),
                _SheetTitle(
                  icon: Icons.format_list_numbered,
                  label: 'Préparation',
                ),
                const SizedBox(height: 8),
                if (dish.steps.isEmpty)
                  Text(
                    'Aucune étape enregistrée. Ajoute-les avec « Modifier ».',
                    style: TextStyle(
                      fontSize: 13,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                for (int index = 0; index < dish.steps.length; index++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Container(
                          width: 24,
                          height: 24,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '${index + 1}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: scheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            dish.steps[index],
                            style: const TextStyle(fontSize: 14.5, height: 1.35),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: onEdit,
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('Modifier'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Fermer'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SheetTitle extends StatelessWidget {
  const _SheetTitle({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 8),
        Text(
          label,
          style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}
