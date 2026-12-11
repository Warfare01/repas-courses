import 'dart:convert';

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

  AppData data = AppData();
  bool isLoaded = false;
  ReminderStatus reminderStatus = ReminderStatus(ReminderState.disabled);

  DateTime _weekStart = startOfWeek(DateTime.now());
  DateTime get weekStart => _weekStart;

  SharedPreferences? _prefs;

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
    isLoaded = true;
    notifyListeners();
    await _persist();
  }

  Future<void> _persist() async {
    try {
      await _prefs?.setString(_prefsKey, jsonEncode(data.toJson()));
    } catch (_) {
      // L'écriture peut échouer si le stockage est plein.
    }
  }

  void _changed({bool syncReminder = false}) {
    notifyListeners();
    _persist();
    if (syncReminder && data.settings.reminderEnabled) {
      refreshReminder();
    }
  }

  // ---------------------------------------------------------------- semaines

  void setWeekStart(DateTime date) {
    _weekStart = startOfWeek(date);
    notifyListeners();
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

  // ------------------------------------------------------------------- plats

  Dish? dishById(String? id) {
    if (id == null) {
      return null;
    }
    for (Dish dish in data.dishes) {
      if (dish.id == id) {
        return dish;
      }
    }
    return null;
  }

  void addDish(Dish dish) {
    data.dishes.add(dish);
    _changed(syncReminder: true);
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
      data.checked[week] = checked;
    }
    _changed(syncReminder: true);
  }

  void addExtra(DateTime weekStart, ExtraItem item) {
    final String week = weekKey(weekStart);
    data.extras.putIfAbsent(week, () => <ExtraItem>[]).add(item);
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
    data.removed[week] = removed;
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
    await _persist();
    notifyListeners();
    await refreshReminder();
  }

  Future<void> setReminderDay(int day) async {
    data.settings.reminderDay = day.clamp(1, 7);
    await _persist();
    notifyListeners();
    await refreshReminder();
  }

  Future<void> setReminderTime(int hour, int minute) async {
    data.settings.reminderHour = hour;
    data.settings.reminderMinute = minute;
    await _persist();
    notifyListeners();
    await refreshReminder();
  }

  Future<void> refreshReminder() async {
    final AppSettings settings = data.settings;
    if (!settings.reminderEnabled) {
      await ReminderService.cancel();
      reminderStatus = ReminderStatus(ReminderState.disabled);
      notifyListeners();
      return;
    }
    if (!ReminderService.supported) {
      reminderStatus = ReminderStatus(
        ReminderState.unsupported,
        'Les rappels ne sont pas disponibles dans le navigateur. '
            'Ils fonctionnent dans l\'application installée.',
      );
      notifyListeners();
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
    notifyListeners();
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
      data.dishes = incoming.dishes.map((Dish d) => d.copy()).toList();
      data.plan = _sanitizePlan(incoming.plan, data.dishes);
      data.extras = _copyExtras(incoming.extras);
      data.checked = _copyListMap(incoming.checked);
      data.removed = _copyListMap(incoming.removed);
    } else {
      final Map<String, String> idMap = <String, String>{};
      for (Dish dish in incoming.dishes) {
        Dish? existing;
        for (Dish local in data.dishes) {
          if (local.name.trim().toLowerCase() ==
              dish.name.trim().toLowerCase()) {
            existing = local;
            break;
          }
        }
        if (existing != null) {
          idMap[dish.id] = existing.id;
        } else {
          final Dish copy = dish.copy();
          data.dishes.add(copy);
          idMap[dish.id] = copy.id;
        }
      }

      incoming.plan.forEach((String week, Map<int, String> slots) {
        final Map<int, String> local =
            Map<int, String>.of(data.plan[week] ?? <int, String>{});
        slots.forEach((int slot, String dishId) {
          if (!local.containsKey(slot)) {
            final String? mapped = idMap[dishId];
            if (mapped != null) {
              local[slot] = mapped;
            }
          }
        });
        if (local.isNotEmpty) {
          data.plan[week] = local;
        }
      });

      incoming.extras.forEach((String week, List<ExtraItem> items) {
        final List<ExtraItem> local =
            data.extras.putIfAbsent(week, () => <ExtraItem>[]);
        for (ExtraItem item in items) {
          final bool exists = local.any((ExtraItem e) =>
              e.name.trim().toLowerCase() == item.name.trim().toLowerCase());
          if (!exists) {
            local.add(ExtraItem.fromJson(item.toJson()));
          }
        }
      });

      incoming.checked.forEach((String week, List<String> keys) {
        final List<String> local =
            List<String>.of(data.checked[week] ?? <String>[]);
        for (String key in keys) {
          if (!local.contains(key)) {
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
      result[week] = items
          .map((ExtraItem e) => ExtraItem.fromJson(e.toJson()))
          .toList();
    });
    return result;
  }

  Map<String, List<String>> _copyListMap(Map<String, List<String>> source) {
    final Map<String, List<String>> result = <String, List<String>>{};
    source.forEach((String week, List<String> values) {
      result[week] = List<String>.of(values);
    });
    return result;
  }
}
