import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'sample_dishes.dart';
import 'services/reminder_service.dart';
import 'shopping.dart';

/// Résultat d'un import.
class ImportOutcome {
  ImportOutcome({
    required this.dishCount,
    required this.mealCount,
    required this.merged,
  });

  final int dishCount;
  final int mealCount;
  final bool merged;

  String get message =>
      'Import terminé : $dishCount plats et $mealCount repas'
      '${merged ? ' (fusion)' : ' (remplacement)'}.';
}

/// Toutes les données et les actions de l'application.
class AppStore extends ChangeNotifier {
  static const String _prefsKey = 'repas_courses_data_v1';
  static const Duration _reminderDelay = Duration(milliseconds: 700);

  AppData data = AppData();
  bool isLoaded = false;
  ReminderStatus reminderStatus = ReminderStatus(ReminderState.disabled);

  DateTime _weekStart = startOfWeek(DateTime.now());
  DateTime get weekStart => _weekStart;

  SharedPreferences? _prefs;
  Timer? _reminderTimer;
  bool _persistScheduled = false;
  bool _dirty = false;
  bool _disposed = false;
  Map<String, Dish>? _dishIndex;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final String? raw = _prefs?.getString(_prefsKey);
    bool loaded = false;
    if (raw != null) {
      try {
        final dynamic decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          data = AppData.fromJson(decoded);
          loaded = true;
        }
      } catch (_) {
        loaded = false;
      }
    }
    if (!loaded) {
      data = AppData(dishes: buildSampleDishes());
    }
    _invalidateIndex();
    isLoaded = true;
    _notify();
    // Des données existantes mais illisibles restent sur l'appareil : on ne
    // les écrase pas. Seul le premier lancement enregistre les exemples.
    if (raw == null || loaded) {
      await _writeNow();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _reminderTimer?.cancel();
    super.dispose();
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  Future<void> _writeNow() async {
    try {
      await _prefs?.setString(_prefsKey, jsonEncode(data.toJson()));
    } catch (_) {
      // L'écriture peut échouer si le stockage est plein.
    }
  }

  /// Regroupe les écritures d'un même instant en une seule sauvegarde.
  void _schedulePersist() {
    _dirty = true;
    if (_persistScheduled) {
      return;
    }
    _persistScheduled = true;
    scheduleMicrotask(() {
      _persistScheduled = false;
      if (_dirty) {
        _dirty = false;
        _writeNow();
      }
    });
  }

  /// Écrit tout de suite les données en attente (fermeture de l'application).
  Future<void> flush() async {
    if (_dirty) {
      _dirty = false;
      await _writeNow();
    }
  }

  void _invalidateIndex() {
    _dishIndex = null;
  }

  void _changed({bool syncReminder = false}) {
    _invalidateIndex();
    _notify();
    _schedulePersist();
    if (syncReminder && data.settings.reminderEnabled) {
      _scheduleReminderRefresh();
    }
  }

  void _scheduleReminderRefresh() {
    _reminderTimer?.cancel();
    _reminderTimer = Timer(_reminderDelay, () {
      _reminderTimer = null;
      refreshReminder();
    });
  }

  // ---------------------------------------------------------------- semaines

  void setWeekStart(DateTime date) {
    _weekStart = startOfWeek(date);
    _notify();
  }

  void previousWeek() {
    setWeekStart(_weekStart.subtract(const Duration(days: 7)));
  }

  void nextWeek() {
    setWeekStart(_weekStart.add(const Duration(days: 7)));
  }

  void goToThisWeek() {
    setWeekStart(DateTime.now());
  }

  Map<int, String> slotsOf(DateTime weekStart) {
    return data.plan[weekKey(weekStart)] ?? <int, String>{};
  }

  void setMeal(DateTime weekStart, int slot, String? dishId) {
    if (slot < 0 || slot >= 21) {
      return;
    }
    final String week = weekKey(weekStart);
    final Map<int, String> slots =
        Map<int, String>.of(data.plan[week] ?? <int, String>{});
    if (dishId == null) {
      slots.remove(slot);
    } else {
      slots[slot] = dishId;
    }
    if (slots.isEmpty) {
      data.plan.remove(week);
    } else {
      data.plan[week] = slots;
    }
    // La liste de courses repart de zéro pour cette semaine.
    data.removed.remove(week);
    _changed(syncReminder: true);
  }

  void clearWeek(DateTime weekStart) {
    final String week = weekKey(weekStart);
    data.plan.remove(week);
    data.checked.remove(week);
    data.removed.remove(week);
    _changed(syncReminder: true);
  }

  /// Copie les repas de la semaine précédente dans [weekStart].
  /// Renvoie le nombre de repas copiés (0 si la semaine précédente est vide).
  int copyWeekFromPrevious(DateTime weekStart) {
    final String target = weekKey(weekStart);
    final String source = weekKey(weekStart.subtract(const Duration(days: 7)));
    final Map<int, String>? previous = data.plan[source];
    if (previous == null || previous.isEmpty) {
      return 0;
    }
    final Map<int, String> copy = <int, String>{};
    previous.forEach((int slot, String dishId) {
      if (slot >= 0 && slot < 21 && dishById(dishId) != null) {
        copy[slot] = dishId;
      }
    });
    if (copy.isEmpty) {
      return 0;
    }
    data.plan[target] = copy;
    data.removed.remove(target);
    data.checked.remove(target);
    _changed(syncReminder: true);
    return copy.length;
  }

  /// Remplit les repas vides de [weekStart] avec des plats variés.
  /// Renvoie le nombre de repas ajoutés.
  int fillEmptyMeals(DateTime weekStart) {
    if (data.dishes.isEmpty) {
      return 0;
    }
    final String week = weekKey(weekStart);
    final Map<int, String> slots =
        Map<int, String>.of(data.plan[week] ?? <int, String>{});
    final List<Dish> breakfast = <Dish>[];
    final List<Dish> main = <Dish>[];
    for (Dish dish in data.dishes) {
      if (dish.category == DishCategory.petitDejeuner) {
        breakfast.add(dish);
      } else if (dish.category == DishCategory.plat) {
        main.add(dish);
      }
    }
    final Random random = Random();
    final Set<String> used = slots.values.toSet();
    Dish pick(List<Dish> pool) {
      final List<Dish> fresh =
          pool.where((Dish dish) => !used.contains(dish.id)).toList();
      final List<Dish> source = fresh.isEmpty ? pool : fresh;
      return source[random.nextInt(source.length)];
    }

    int filled = 0;
    for (int slot = 0; slot < 21; slot++) {
      if (slots.containsKey(slot)) {
        continue;
      }
      final bool isBreakfast = slot % 3 == 0;
      final List<Dish> pool = isBreakfast && breakfast.isNotEmpty
          ? breakfast
          : main.isNotEmpty
              ? main
              : data.dishes;
      final Dish dish = pick(pool);
      slots[slot] = dish.id;
      used.add(dish.id);
      filled++;
    }
    if (filled == 0) {
      return 0;
    }
    data.plan[week] = slots;
    data.removed.remove(week);
    _changed(syncReminder: true);
    return filled;
  }

  // ------------------------------------------------------------------- plats

  /// Index id -> plat, mis en cache pour éviter un parcours à chaque repas.
  Map<String, Dish> get dishIndex =>
      _dishIndex ??= <String, Dish>{for (Dish dish in data.dishes) dish.id: dish};

  Dish? dishById(String? id) {
    if (id == null) {
      return null;
    }
    return dishIndex[id];
  }

  void toggleFavorite(String id) {
    final Dish? dish = dishById(id);
    if (dish == null) {
      return;
    }
    dish.favorite = !dish.favorite;
    _changed();
  }

  /// Ajoute un plat. Renvoie false quand la limite est atteinte.
  bool addDish(Dish dish) {
    if (data.dishes.length >= maxDishes) {
      return false;
    }
    data.dishes.add(dish);
    _changed(syncReminder: true);
    return true;
  }

  void updateDish(Dish dish) {
    final int index = data.dishes.indexWhere((Dish d) => d.id == dish.id);
    if (index >= 0) {
      data.dishes[index] = dish;
      _changed(syncReminder: true);
    }
  }

  void deleteDish(String id) {
    data.dishes.removeWhere((Dish d) => d.id == id);
    data.plan.forEach((String week, Map<int, String> slots) {
      slots.removeWhere((int slot, String dishId) => dishId == id);
    });
    data.plan.removeWhere(
        (String week, Map<int, String> slots) => slots.isEmpty);
    _changed(syncReminder: true);
  }

  // ----------------------------------------------------------------- courses

  void toggleLine(DateTime weekStart, ShoppingLine line) {
    final String week = weekKey(weekStart);
    if (line.isExtra) {
      for (ExtraItem item in data.extras[week] ?? <ExtraItem>[]) {
        if (item.id == line.extraId) {
          item.checked = !item.checked;
        }
      }
    } else {
      final List<String> checked =
          List<String>.of(data.checked[week] ?? <String>[]);
      if (checked.contains(line.key)) {
        checked.remove(line.key);
      } else {
        checked.add(line.key);
      }
      if (checked.isEmpty) {
        data.checked.remove(week);
      } else {
        data.checked[week] = checked;
      }
    }
    _changed(syncReminder: true);
  }

  /// Retire une seule ligne de la liste de courses.
  void removeLine(DateTime weekStart, ShoppingLine line) {
    if (line.isExtra) {
      removeExtra(weekStart, line.extraId!);
      return;
    }
    final String week = weekKey(weekStart);
    final List<String> removed =
        List<String>.of(data.removed[week] ?? <String>[]);
    if (!removed.contains(line.key)) {
      removed.add(line.key);
    }
    data.removed[week] = removed;
    final List<String>? checked = data.checked[week];
    if (checked != null) {
      checked.remove(line.key);
      if (checked.isEmpty) {
        data.checked.remove(week);
      }
    }
    _changed(syncReminder: true);
  }

  void addExtra(DateTime weekStart, ExtraItem item) {
    final String week = weekKey(weekStart);
    final List<ExtraItem> items =
        data.extras.putIfAbsent(week, () => <ExtraItem>[]);
    if (items.length >= maxExtrasPerWeek) {
      return;
    }
    items.add(item);
    _changed(syncReminder: true);
  }

  void removeExtra(DateTime weekStart, String id) {
    final String week = weekKey(weekStart);
    final List<ExtraItem>? items = data.extras[week];
    if (items == null) {
      return;
    }
    items.removeWhere((ExtraItem item) => item.id == id);
    if (items.isEmpty) {
      data.extras.remove(week);
    }
    _changed(syncReminder: true);
  }

  /// Retire de la liste les articles déjà achetés.
  void clearBought(DateTime weekStart) {
    final String week = weekKey(weekStart);
    final List<ShoppingLine> lines = allShoppingLines(data, weekStart);
    final List<String> removed =
        List<String>.of(data.removed[week] ?? <String>[]);
    final Set<String> extraIds = <String>{};
    for (ShoppingLine line in lines) {
      if (!line.checked) {
        continue;
      }
      if (line.isExtra) {
        extraIds.add(line.extraId!);
      } else if (!removed.contains(line.key)) {
        removed.add(line.key);
      }
    }
    if (removed.isNotEmpty) {
      data.removed[week] = removed;
    }
    data.checked.remove(week);
    data.extras[week]?.removeWhere(
        (ExtraItem item) => extraIds.contains(item.id) || item.checked);
    if ((data.extras[week] ?? <ExtraItem>[]).isEmpty) {
      data.extras.remove(week);
    }
    _changed(syncReminder: true);
  }

  /// Vide toute la liste de courses de la semaine, repas compris.
  void clearShopping(DateTime weekStart) {
    final String week = weekKey(weekStart);
    final List<String> removed =
        List<String>.of(data.removed[week] ?? <String>[]);
    for (ShoppingLine line in allShoppingLines(data, weekStart)) {
      if (!line.isExtra && !removed.contains(line.key)) {
        removed.add(line.key);
      }
    }
    data.removed[week] = removed;
    data.checked.remove(week);
    data.extras.remove(week);
    _changed(syncReminder: true);
  }

  void setAisleOrder(List<Aisle> order) {
    data.settings.aisleOrder = List<Aisle>.of(order);
    _changed();
  }

  void setServings(int servings) {
    data.settings.servings = servings.clamp(1, 10);
    _changed(syncReminder: true);
  }

  void setDarkMode(bool value) {
    data.settings.darkMode = value;
    _changed();
  }

  // ----------------------------------------------------------------- rappels

  Future<void> setReminderEnabled(bool enabled) async {
    data.settings.reminderEnabled = enabled;
    _notify();
    await _writeNow();
    await refreshReminder();
  }

  Future<void> setReminderDay(int day) async {
    data.settings.reminderDay = day.clamp(1, 7);
    _notify();
    await _writeNow();
    await refreshReminder();
  }

  Future<void> setReminderTime(int hour, int minute) async {
    data.settings.reminderHour = hour.clamp(0, 23);
    data.settings.reminderMinute = minute.clamp(0, 59);
    _notify();
    await _writeNow();
    await refreshReminder();
  }

  Future<void> refreshReminder() async {
    _reminderTimer?.cancel();
    _reminderTimer = null;
    final AppSettings settings = data.settings;
    if (!settings.reminderEnabled) {
      await ReminderService.cancel();
      reminderStatus = ReminderStatus(ReminderState.disabled);
      _notify();
      return;
    }
    if (!ReminderService.supported) {
      reminderStatus = ReminderStatus(
        ReminderState.unsupported,
        'Les rappels ne sont pas disponibles dans le navigateur. '
            'Ils fonctionnent dans l\'application installée.',
      );
      _notify();
      return;
    }

    final DateTime now = DateTime.now();
    int days = (settings.reminderDay - now.weekday) % 7;
    if (days < 0) {
      days += 7;
    }
    DateTime target = DateTime(
      now.year,
      now.month,
      now.day,
      settings.reminderHour,
      settings.reminderMinute,
    ).add(Duration(days: days));
    if (!target.isAfter(now)) {
      target = target.add(const Duration(days: 7));
    }
    final int remaining = allShoppingLines(data, startOfWeek(target))
        .where((ShoppingLine line) => !line.checked)
        .length;
    final String body = remaining == 0
        ? 'Ta liste de courses est vide pour cette semaine.'
        : remaining == 1
            ? 'Il te reste 1 article à acheter.'
            : 'Il te reste $remaining articles à acheter.';

    final ReminderStatus status = await ReminderService.scheduleWeekly(
      weekday: settings.reminderDay,
      hour: settings.reminderHour,
      minute: settings.reminderMinute,
      title: 'Courses à faire',
      body: body,
    );
    reminderStatus = status;
    _notify();
  }

  Future<void> openNotificationSettings() async {
    await ReminderService.openSystemSettings();
  }

  // ------------------------------------------------------------------ import

  AppData exportData() {
    return data.copy();
  }

  ImportOutcome importData(AppData incoming, {required bool merge}) {
    final int dishCount = incoming.dishes.length;
    final int mealCount = plannedMeals(incoming);

    if (!merge) {
      data.dishes =
          incoming.dishes.take(maxDishes).map((Dish d) => d.copy()).toList();
      data.plan = _sanitizePlan(incoming.plan, data.dishes);
      data.extras = _copyExtras(incoming.extras);
      data.checked = _copyListMap(incoming.checked);
      data.removed = _copyListMap(incoming.removed);
    } else {
      final Map<String, Dish> byName = <String, Dish>{
        for (Dish local in data.dishes)
          local.name.trim().toLowerCase(): local,
      };
      final Map<String, String> idMap = <String, String>{};
      for (Dish dish in incoming.dishes.take(maxDishes)) {
        final String key = dish.name.trim().toLowerCase();
        final Dish? existing = byName[key];
        if (existing != null) {
          idMap[dish.id] = existing.id;
        } else if (data.dishes.length < maxDishes) {
          final Dish copy = dish.copy();
          data.dishes.add(copy);
          byName[key] = copy;
          idMap[dish.id] = copy.id;
        }
      }

      incoming.plan.forEach((String week, Map<int, String> slots) {
        if (!isValidWeekKey(week)) {
          return;
        }
        final Map<int, String> local =
            Map<int, String>.of(data.plan[week] ?? <int, String>{});
        slots.forEach((int slot, String dishId) {
          if (slot < 0 || slot >= 21 || local.containsKey(slot)) {
            return;
          }
          final String? mapped = idMap[dishId];
          if (mapped != null) {
            local[slot] = mapped;
          }
        });
        if (local.isNotEmpty) {
          data.plan[week] = local;
        }
      });

      incoming.extras.forEach((String week, List<ExtraItem> items) {
        if (!isValidWeekKey(week)) {
          return;
        }
        final List<ExtraItem> local =
            data.extras.putIfAbsent(week, () => <ExtraItem>[]);
        for (ExtraItem item in items) {
          if (local.length >= maxExtrasPerWeek) {
            break;
          }
          final bool exists = local.any((ExtraItem e) =>
              e.name.trim().toLowerCase() == item.name.trim().toLowerCase());
          if (!exists) {
            local.add(ExtraItem.fromJson(item.toJson()));
          }
        }
      });

      incoming.checked.forEach((String week, List<String> keys) {
        if (!isValidWeekKey(week)) {
          return;
        }
        final List<String> local =
            List<String>.of(data.checked[week] ?? <String>[]);
        final Set<String> seen = local.toSet();
        for (String key in keys) {
          if (seen.add(key) && local.length < maxListPerWeek) {
            local.add(key);
          }
        }
        data.checked[week] = local;
      });
    }

    _changed(syncReminder: true);
    return ImportOutcome(
      dishCount: dishCount,
      mealCount: mealCount,
      merged: merge,
    );
  }

  Map<String, Map<int, String>> _sanitizePlan(
    Map<String, Map<int, String>> plan,
    List<Dish> dishes,
  ) {
    final Set<String> ids = dishes.map((Dish d) => d.id).toSet();
    final Map<String, Map<int, String>> result = <String, Map<int, String>>{};
    plan.forEach((String week, Map<int, String> slots) {
      if (!isValidWeekKey(week)) {
        return;
      }
      final Map<int, String> clean = <int, String>{};
      slots.forEach((int slot, String dishId) {
        if (ids.contains(dishId) && slot >= 0 && slot < 21) {
          clean[slot] = dishId;
        }
      });
      if (clean.isNotEmpty) {
        result[week] = clean;
      }
    });
    return result;
  }

  Map<String, List<ExtraItem>> _copyExtras(
    Map<String, List<ExtraItem>> source,
  ) {
    final Map<String, List<ExtraItem>> result =
        <String, List<ExtraItem>>{};
    source.forEach((String week, List<ExtraItem> items) {
      if (!isValidWeekKey(week)) {
        return;
      }
      final List<ExtraItem> copy = items
          .take(maxExtrasPerWeek)
          .map((ExtraItem e) => ExtraItem.fromJson(e.toJson()))
          .toList();
      if (copy.isNotEmpty) {
        result[week] = copy;
      }
    });
    return result;
  }

  Map<String, List<String>> _copyListMap(Map<String, List<String>> source) {
    final Map<String, List<String>> result = <String, List<String>>{};
    source.forEach((String week, List<String> values) {
      if (!isValidWeekKey(week)) {
        return;
      }
      final List<String> copy =
          values.take(maxListPerWeek).toList(growable: true);
      if (copy.isNotEmpty) {
        result[week] = copy;
      }
    });
    return result;
  }
}
