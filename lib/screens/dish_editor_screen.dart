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
  late final TextEditingController _steps;
  late DishCategory _category;
  late bool _favorite;
  late List<_Draft> _ingredients;

  static final List<TextInputFormatter> _decimalFormatters =
      <TextInputFormatter>[
    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
    LengthLimitingTextInputFormatter(9),
  ];

  @override
  void initState() {
    super.initState();
    final Dish? dish = widget.dish;
    _name = TextEditingController(text: dish?.name ?? '');
    _servings = TextEditingController(text: (dish?.servings ?? 4).toString());
    _steps = TextEditingController(text: dish?.steps.join('\n') ?? '');
    _category = dish?.category ?? DishCategory.plat;
    _favorite = dish?.favorite ?? false;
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
    _steps.dispose();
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
      final String name = cleanText(draft.name.text, maxIngredientNameLength);
      if (name.isEmpty) {
        continue;
      }
      final double parsed = cleanQuantity(draft.quantity.text, fallback: 1);
      ingredients.add(
        Ingredient(
          name: name,
          quantity: parsed,
          unit: draft.unit,
          aisle: draft.aisle,
        ),
      );
      if (ingredients.length >= maxIngredientsPerDish) {
        break;
      }
    }

    final List<String> steps = _steps.text
        .split('\n')
        .map((String line) => cleanText(line, maxStepLength))
        .where((String line) => line.isNotEmpty)
        .take(maxStepsPerDish)
        .toList();

    final Dish dish = Dish(
      id: widget.dish?.id ?? newId(),
      name: cleanText(_name.text, maxDishNameLength),
      category: _category,
      ingredients: ingredients,
      servings: servings,
      steps: steps,
      favorite: _favorite,
    );

    if (widget.isNew) {
      if (!widget.store.addDish(dish)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Limite de $maxDishes plats atteinte.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
    } else {
      widget.store.updateDish(dish);
    }
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop(dish);
    messenger.showSnackBar(
      SnackBar(
        content: Text(widget.isNew ? 'Plat ajouté.' : 'Plat modifié.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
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
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: <Widget>[
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              inputFormatters: <TextInputFormatter>[
                LengthLimitingTextInputFormatter(maxDishNameLength),
              ],
              decoration: const InputDecoration(
                labelText: 'Nom du plat',
                hintText: 'Exemple : Gratin dauphinois',
                prefixIcon: Icon(Icons.restaurant_menu),
              ),
              validator: (String? value) =>
                  (value == null || value.trim().isEmpty)
                      ? 'Donne un nom au plat.'
                      : null,
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: DropdownButtonFormField<DishCategory>(
                    initialValue: _category,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Catégorie',
                    ),
                    items: DishCategory.values
                        .map((DishCategory c) =>
                            DropdownMenuItem<DishCategory>(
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
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 118,
                  child: TextFormField(
                    controller: _servings,
                    keyboardType: TextInputType.number,
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(2),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Portions',
                    ),
                    validator: (String? value) {
                      final int? parsed = int.tryParse(value ?? '');
                      if (parsed == null || parsed < 1 || parsed > 50) {
                        return '1 à 50.';
                      }
                      return null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Material(
              color: scheme.surfaceContainerLow,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: scheme.outlineVariant.withValues(alpha: 0.6),
                ),
              ),
              child: SwitchListTile(
                title: const Text(
                  'Plat favori',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'Placé en haut de la liste, avec une étoile.',
                  style: TextStyle(fontSize: 12.5),
                ),
                secondary: Icon(
                  _favorite ? Icons.star : Icons.star_border,
                  color: _favorite
                      ? const Color(0xFFE0A100)
                      : scheme.onSurfaceVariant,
                ),
                value: _favorite,
                onChanged: (bool value) => setState(() => _favorite = value),
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: <Widget>[
                Icon(Icons.shopping_basket_outlined,
                    size: 20, color: scheme.primary),
                const SizedBox(width: 8),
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
                  onPressed: _ingredients.length >= maxIngredientsPerDish
                      ? null
                      : () => setState(() => _ingredients.add(_Draft())),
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
                  decimalFormatters: _decimalFormatters,
                  onRemove: _ingredients.length == 1
                      ? null
                      : () => setState(() {
                            _ingredients.removeAt(index).dispose();
                          }),
                  onChanged: () => setState(() {}),
                ),
              ),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Icon(Icons.format_list_numbered,
                    size: 20, color: scheme.primary),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Étapes de préparation',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _steps,
              minLines: 4,
              maxLines: 10,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Étapes de préparation',
                hintText: 'Écris une étape par ligne.\n'
                    'Exemple : Faire cuire les pâtes 8 minutes.',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Une étape par ligne ($maxStepsPerDish étapes maximum). '
              'Les étapes s\'affichent quand on touche un plat.',
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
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
    required this.decimalFormatters,
    required this.onRemove,
    required this.onChanged,
  });

  final _Draft draft;
  final List<TextInputFormatter> decimalFormatters;
  final VoidCallback? onRemove;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AisleStyle style = aisleStyle(draft.aisle);
    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              CircleAvatar(
                radius: 16,
                backgroundColor: style.color.withValues(alpha: 0.18),
                child: Icon(style.icon, size: 17, color: style.color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  controller: draft.name,
                  textCapitalization: TextCapitalization.sentences,
                  inputFormatters: <TextInputFormatter>[
                    LengthLimitingTextInputFormatter(maxIngredientNameLength),
                  ],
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
                color: onRemove == null ? scheme.outline : scheme.onSurfaceVariant,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 96,
                  child: TextFormField(
                    controller: draft.quantity,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: decimalFormatters,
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
                        draft.unit = value;
                        onChanged();
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: DropdownButtonFormField<Aisle>(
              initialValue: draft.aisle,
              isDense: true,
              isExpanded: true,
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
          ),
        ],
      ),
    );
  }
}
