import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/ledger_theme.dart';

final dashboard = DashboardPreferences();

class DashboardPreferences extends ChangeNotifier {
  static const sections = [
    'Balance',
    'Assistant',
    'Quick actions',
    'Summary',
    'Activity',
  ];
  static const menus = ['Home', 'Activity', 'AI', 'Budgets', 'Accounts'];
  static const icons = [
    Icons.restaurant,
    Icons.directions_car,
    Icons.shopping_bag,
    Icons.home,
    Icons.paid,
    Icons.favorite,
    Icons.school,
    Icons.flight,
  ];
  static const colors = [
    0x1D4ED8,
    0x047857,
    0xBE185D,
    0x7C3AED,
    0xDB5B12,
    0x077D99,
  ];
  List<String> order = [...sections];
  Set<String> hidden = {};
  bool mask = false;
  bool compact = false;
  bool widgetBalance = false;
  Map<String, dynamic> styles = {};
  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    final saved = p.getStringList('home.order') ?? [];
    order = {...saved.where(sections.contains), ...sections}.toList();
    hidden = (p.getStringList('home.hidden') ?? []).toSet()..remove('Home');
    mask = p.getBool('home.mask') ?? false;
    compact = p.getBool('home.compact') ?? false;
    widgetBalance = p.getBool('home.widget') ?? false;
    try {
      styles = jsonDecode(
        p.getString('home.styles') ?? '{}',
      ) as Map<String, dynamic>;
    } catch (_) {
      styles = {};
    }
    styles.removeWhere(
      (_, v) =>
          v is! int ||
          v < 0 ||
          v ~/ 10 >= icons.length ||
          v % 10 >= colors.length,
    );
    if (sections.every(hidden.contains)) hidden.remove('Balance');
    notifyListeners();
  }

  Future<void> save() async {
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await Future.wait([
      p.setStringList('home.order', order),
      p.setStringList('home.hidden', hidden.toList()),
      p.setBool('home.mask', mask),
      p.setBool('home.compact', compact),
      p.setBool('home.widget', widgetBalance),
      p.setString('home.styles', jsonEncode(styles)),
    ]);
  }

  Future<void> resetWidgetConsent() async {
    widgetBalance = false;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('home.widget');
  }

  void toggleMask() {
    mask = !mask;
    save();
  }

  List<Widget> arrange(Map<String, Widget> parts) => [
    for (final key in order)
      if (!hidden.contains(key))
        Padding(padding: const EdgeInsets.only(bottom: 18), child: parts[key]),
  ];
}

class PersonalizationPage extends StatelessWidget {
  const PersonalizationPage({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: dashboard,
    builder: (_, _) => Scaffold(
      appBar: AppBar(title: const Text('Personalization')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SwitchListTile(
            title: const Text('Hide balance'),
            value: dashboard.mask,
            onChanged: (_) => dashboard.toggleMask(),
          ),
          SwitchListTile(
            title: const Text('Compact chart'),
            subtitle: const Text('Show a daily list instead of bars.'),
            value: dashboard.compact,
            onChanged: (v) {
              dashboard.compact = v;
              dashboard.save();
            },
          ),
          SwitchListTile(
            title: const Text('Android balance widget'),
            subtitle: const Text(
              'Your balance appears on the home screen even when Cuan is locked. Add the widget from your launcher.',
            ),
            value: dashboard.widgetBalance,
            onChanged: (v) {
              dashboard.widgetBalance = v;
              dashboard.save();
            },
          ),
          const Divider(),
          Text('Home card order', style: LedgerTheme.headlineMedium),
          for (final (i, key) in dashboard.order.indexed)
            ListTile(
              leading: Checkbox(
                value: !dashboard.hidden.contains(key),
                onChanged: (v) {
                  if (v == true) {
                    dashboard.hidden.remove(key);
                  } else {
                    if (DashboardPreferences.sections
                            .where((s) => !dashboard.hidden.contains(s))
                            .length ==
                        1) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Keep at least one Home card.'),
                        ),
                      );
                      return;
                    }
                    dashboard.hidden.add(key);
                  }
                  dashboard.save();
                },
              ),
              title: Text(key),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final delta in [-1, 1])
                    IconButton(
                      tooltip: delta < 0 ? 'Move up' : 'Move down',
                      icon: Icon(
                        delta < 0 ? Icons.arrow_upward : Icons.arrow_downward,
                      ),
                      onPressed:
                          i + delta < 0 || i + delta >= dashboard.order.length
                          ? null
                          : () {
                              dashboard.order.removeAt(i);
                              dashboard.order.insert(i + delta, key);
                              dashboard.save();
                            },
                    ),
                ],
              ),
            ),
          const Divider(),
          Text('Bottom navigation', style: LedgerTheme.headlineMedium),
          for (final key in DashboardPreferences.menus.skip(1))
            SwitchListTile(
              title: Text(key),
              value: !dashboard.hidden.contains(key),
              onChanged: (v) {
                if (v) {
                  dashboard.hidden.remove(key);
                } else {
                  dashboard.hidden.add(key);
                }
                dashboard.save();
              },
            ),
          const Text(
            'Tap a transaction icon to change category icons and colors.',
          ),
        ],
      ),
    ),
  );
}

Future<void> styleCategory(
  BuildContext context,
  String category,
  String label,
) async {
  final value = dashboard.styles[category] as int? ?? 0;
  int icon = value ~/ 10, color = value % 10;
  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (_, refresh) => AlertDialog(
        title: Text(label),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                children: [
                  for (final (i, v) in DashboardPreferences.icons.indexed)
                    IconButton(
                      isSelected: i == icon,
                      style: i == icon
                          ? IconButton.styleFrom(
                              backgroundColor: LedgerTheme.accentDim,
                            )
                          : null,
                      onPressed: () => refresh(() => icon = i),
                      icon: Icon(v),
                    ),
                ],
              ),
              Wrap(
                children: [
                  for (final (i, v) in DashboardPreferences.colors.indexed)
                    IconButton(
                      onPressed: () => refresh(() => color = i),
                      icon: Icon(
                        i == color ? Icons.check_circle : Icons.circle,
                        color: LedgerTheme.accentFor(v, LedgerTheme.isDark),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              dashboard.styles.remove(category);
              dashboard.save();
              Navigator.pop(ctx);
            },
            child: const Text('Default'),
          ),
          FilledButton(
            onPressed: () {
              dashboard.styles[category] = icon * 10 + color;
              dashboard.save();
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );
}
