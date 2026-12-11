import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models.dart';
import '../store.dart';
import '../theme.dart';

class DishEditorScreen extends StatefulWidget {
  const DishEditorScreen({super.key, required this.store, this.dish});

  final AppStore store;
  final Dish? dish;

  bool get isNew => dish == null;

  @override
  State<DishEditorScreen> createState() => _DishEditorScreenState();
}

class _Draft {
  _Draft({Ingredient? ingredient})
      : name = TextEditingController(text: ingredient?.name ?? ''),
        quantity = TextEditingController(
          text: ingredient == null ? '1' : _trim(ingredient.quantity),
        ),
        unit = ingredient?.unit ?? Unit.g,
        aisle = ingredient?.aisle ?? Aisle.fruitsLegumes;

  final TextEditingController name;
  final TextEditingController quantity;
  Unit unit;
  Aisle aisle;

  static String _trim(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toString();
  }

  void dispose() {
    name.dispose();
    quantity.dispose();
  }
}

class _DishEditorScreenState extends State<DishEditorScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _servings;
  late DishCategory _category;
  late List<_Draft> _ingredients;

  @override
  void initState() {
    super.initState();
    final Dish? dish = widget.dish;
    _name = TextEditingController(text: dish?.name ?? '');
    _servings = TextEditingController(text: (dish?.servings ?? 4).toString());
    _category = dish?.category ?? DishCategory.plat;
    _ingredients = (dish?.ingredients ?? <Ingredient>[])
        .map((Ingredient i) => _Draft(ingredient: i))
        .toList();
    if (_ingredients.isEmpty) {
      _ingredients.add(_Draft());
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _servings.dispose();
    for (_Draft draft in _ingredients) {
      draft.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final double? quantity = double.tryParse(
      _servings.text.replaceAll(',', '.'),
    );
    final int servings = (quantity ?? 4).round().clamp(1, 50);

    final List<Ingredient> ingredients = <Ingredient>[];
    for (_Draft draft in _ingredients) {
      final String name = draft.name.text.trim();
      if (name.isEmpty) {
        continue;
      }
      final double parsed =
          double.tryParse(draft.quantity.text.replaceAll(',', '.')) ?? 0;
      ingredients.add(
        Ingredient(
          name: name,
          quantity: parsed <= 0 ? 1 : parsed,
          unit: draft.unit,
          aisle: draft.aisle,
        ),
      );
    }

    final Dish dish = Dish(
      id: widget.dish?.id ?? newId(),
      name: _name.text.trim(),
      category: _category,
      ingredients: ingredients,
      servings: servings,
    );

    if (widget.isNew) {
      widget.store.addDish(dish);
    } else {
      widget.store.updateDish(dish);
    }
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(widget.isNew ? 'Plat ajouté.' : 'Plat modifié.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isNew ? 'Nouveau plat' : 'Modifier le plat'),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.check, size: 18),
              label: const Text('Enregistrer'),
            ),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Nom du plat',
                hintText: 'Exemple : Gratin dauphinois',
              ),
              validator: (String? value) =>
                  (value == null || value.trim().isEmpty)
                      ? 'Donne un nom au plat.'
                      : null,
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<DishCategory>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Catégorie'),
              items: DishCategory.values
                  .map((DishCategory c) => DropdownMenuItem<DishCategory>(
                        value: c,
                        child: Text(c.label),
                      ))
                  .toList(),
              onChanged: (DishCategory? value) {
                if (value != null) {
                  setState(() => _category = value);
                }
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _servings,
              keyboardType: TextInputType.number,
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.digitsOnly,
              ],
              decoration: const InputDecoration(
                labelText: 'Portions par défaut',
                helperText: 'Les quantités sont recalculées pour la maison.',
              ),
              validator: (String? value) {
                final int? parsed = int.tryParse(value ?? '');
                if (parsed == null || parsed < 1 || parsed > 50) {
                  return 'Entre un nombre entre 1 et 50.';
                }
                return null;
              },
            ),
            const SizedBox(height: 22),
            Row(
              children: <Widget>[
                const Expanded(
                  child: Text(
                    'Ingrédients',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => setState(() => _ingredients.add(_Draft())),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Ajouter'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (int index = 0; index < _ingredients.length; index++)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _IngredientCard(
                  key: ObjectKey(_ingredients[index]),
                  draft: _ingredients[index],
                  onRemove: _ingredients.length == 1
                      ? null
                      : () => setState(() {
                            _ingredients.removeAt(index).dispose();
                          }),
                  onChanged: () => setState(() {}),
                ),
              ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }
}

class _IngredientCard extends StatelessWidget {
  const _IngredientCard({
    super.key,
    required this.draft,
    required this.onRemove,
    required this.onChanged,
  });

  final _Draft draft;
  final VoidCallback? onRemove;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final AisleStyle style = aisleStyle(draft.aisle);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: <Widget>[
            Row(
              children: <Widget>[
                CircleAvatar(
                  radius: 15,
                  backgroundColor: style.color.withValues(alpha: 0.18),
                  child: Icon(style.icon, size: 17, color: style.color),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: draft.name,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Ingrédient',
                      isDense: true,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: onRemove,
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Retirer',
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                SizedBox(
                  width: 92,
                  child: TextFormField(
                    controller: draft.quantity,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Quantité',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<Unit>(
                    initialValue: draft.unit,
                    isDense: true,
                    decoration: const InputDecoration(labelText: 'Unité'),
                    items: Unit.values
                        .map((Unit u) => DropdownMenuItem<Unit>(
                              value: u,
                              child: Text(u.label),
                            ))
                        .toList(),
                    onChanged: (Unit? value) {
                      if (value != null) {
                        draft.unit = value;
                        onChanged();
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<Aisle>(
              initialValue: draft.aisle,
              isDense: true,
              decoration: const InputDecoration(labelText: 'Rayon du magasin'),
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
                  draft.aisle = value;
                  onChanged();
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
