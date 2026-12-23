import 'dart:convert';

import '../../../core/api/cuan_api.dart';
import '../../activity/data/local_ledger.dart';

import 'dart:async';

import 'package:home_widget/home_widget.dart';

import '../../activity/presentation/add_transaction_sheet.dart';
import '../../activity/bloc/activity_cubit.dart';
import '../../home/bloc/home_cubit.dart';
import '../../home/bloc/home_state.dart';
import '../../../core/utils/format.dart';
import '../../settings/presentation/personalization.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/pro/pro_gate.dart';
import '../../../core/theme/ledger_theme.dart';
import '../../accounts/presentation/accounts_page.dart';
import '../../activity/presentation/activity_page.dart';
import '../../assistant/presentation/assistant_page.dart';
import '../../budgets/presentation/budgets_page.dart';
import '../../home/presentation/home_page.dart';
import '../../settings/bloc/theme_cubit.dart';
import '../bloc/navigation_cubit.dart';

/// Bottom navigation shell — Assistant is the raised centerpiece.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  StreamSubscription<Uri?>? subscription;
  static bool _initialChecked = false;
  bool _adding = false;
  late final AppLifecycleListener _lifecycle;
  bool _checking = false;
  DateTime? _lastCheck;
  Future<void> _checkSessions() async {
    if (_checking ||
        !mounted ||
        (_lastCheck != null &&
            DateTime.now().difference(_lastCheck!) <
                const Duration(minutes: 1)))
      return;
    _checking = true;
    final generation = api.sessionGeneration;
    try {
      final session = await api.currentAuthSession();
      final id = session['user']?['id'];
      final own = session['session']?['id'];
      if (id is! String ||
          id.isEmpty ||
          own is! String ||
          own.isEmpty ||
          !mounted ||
          api.sessionGeneration != generation)
        return;
      final list = await api.listAuthSessions();
      if (!mounted || api.sessionGeneration != generation) return;
      final ids = list
          .map((e) => e['id'])
          .whereType<String>()
          .where((s) => s != own)
          .toSet();
      final key = 'cuan.sessions.${base64Url.encode(utf8.encode(id))}';
      final prior = await LocalLedger.storage.read(key: key);
      if (!mounted || generation != api.sessionGeneration) return;
      await LocalLedger.storage.write(
        key: key,
        value: jsonEncode(ids.toList()),
      );
      _lastCheck = DateTime.now();
      if (prior != null &&
          mounted &&
          generation == api.sessionGeneration &&
          ids
              .difference(Set<String>.from(jsonDecode(prior) as List))
              .isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            duration: Duration(seconds: 10),
            content: Text(
              'New sign-in detected. Review devices in Settings → Account security.',
            ),
          ),
        );
      }
    } catch (_) {
      // Keep the last known session list when offline or the API is unavailable.
    } finally {
      _checking = false;
    }
  }

  @override
  void initState() {
    super.initState();
    dashboard.addListener(_update);
    _lifecycle = AppLifecycleListener(onResume: _checkSessions);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      _update();
      _checkSessions();
      try {
        subscription = HomeWidget.widgetClicked.listen(_open, onError: (_) {});
        if (!_initialChecked) {
          _initialChecked = true;
          _open(await HomeWidget.initiallyLaunchedFromHomeWidget());
        }
      } catch (_) {}
    });
  }

  void _update() {
    if (!mounted) return;
    final home = context.read<HomeCubit>().state;
    updateWidgetBalance(
      dashboard.widgetBalance &&
              !dashboard.mask &&
              home.status == HomeStatus.loaded
          ? idr(home.total)
          : 'Cuan',
    );
  }

  Future<void> _open(Uri? uri) async {
    if (!mounted || _adding || uri?.toString() != 'cuan://add') return;
    _adding = true;
    try {
      if (await AddTransactionSheet.show(context) && mounted) {
        context.read<HomeCubit>().load();
        context.read<ActivityCubit>().load();
      }
    } finally {
      _adding = false;
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    subscription?.cancel();
    dashboard.removeListener(_update);
    updateWidgetBalance('Cuan');
    super.dispose();
  }

  // Refresh colors on theme changes while retaining each tab’s State.
  List<Widget> get _screens => [
    HomePage(),
    ActivityPage(),
    ProGate(child: AssistantPage()),
    BudgetsPage(),
    AccountsPage(),
  ];

  @override
  Widget build(BuildContext context) {
    return BlocListener<HomeCubit, HomeState>(
      listener: (_, _) => _update(),
      child: ListenableBuilder(
        listenable: dashboard,
        builder: (_, _) => BlocBuilder<ThemeCubit, ThemeChoice>(
          builder: (context, _) {
            return BlocBuilder<NavigationCubit, int>(
              builder: (context, index) {
                return Scaffold(
                  backgroundColor: LedgerTheme.bg,
                  body: IndexedStack(index: index, children: _screens),
                  bottomNavigationBar: _LedgerNav(
                    index: index,
                    onTap: (i) => context.read<NavigationCubit>().selectTab(i),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

Future<void> updateWidgetBalance(String value) async {
  try {
    await HomeWidget.saveWidgetData<String>('balance', value);
    await HomeWidget.updateWidget(
      qualifiedAndroidName: 'com.cuan.app.CuanWidget',
    );
  } catch (_) {}
}

class _LedgerNav extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;

  const _LedgerNav({required this.index, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: LedgerTheme.surface,
        border: Border(top: BorderSide(color: LedgerTheme.border)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _item(0, Icons.home_outlined, Icons.home, 'Home'),
              if (!dashboard.hidden.contains(DashboardPreferences.menus[1]) ||
                  index == 1)
                _item(
                  1,
                  Icons.receipt_long_outlined,
                  Icons.receipt_long,
                  'Activity',
                ),
              // Context-aware center button: when the AI tab is already
              // active, the raised FAB is redundant, so render it as a plain
              // nav item. Otherwise keep the raised FAB as a shortcut.
              if (!dashboard.hidden.contains("AI") || index == 2)
                if (index == 2)
                  _item(
                    2,
                    Icons.auto_awesome_outlined,
                    Icons.auto_awesome,
                    'AI',
                  )
                else
                  _assistantFab(),
              if (!dashboard.hidden.contains(DashboardPreferences.menus[3]) ||
                  index == 3)
                _item(3, Icons.pie_chart_outline, Icons.pie_chart, 'Budgets'),
              if (!dashboard.hidden.contains(DashboardPreferences.menus[4]) ||
                  index == 4)
                _item(4, Icons.wallet_outlined, Icons.wallet, 'Accounts'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _item(int i, IconData outlined, IconData filled, String label) {
    final active = index == i;
    return InkWell(
      onTap: () => onTap(i),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              active ? filled : outlined,
              size: 24,
              color: active ? LedgerTheme.accent : LedgerTheme.muted,
            ),
            SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                color: active ? LedgerTheme.text : LedgerTheme.muted,
                fontWeight: active ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The "super power" — raised Assistant button at the center.
  Widget _assistantFab() {
    final active = index == 2;
    return Tooltip(
      message: 'Assistant',
      child: GestureDetector(
        onTap: () => onTap(2),
        child: Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active ? LedgerTheme.accent : LedgerTheme.accentDim,
          ),
          child: Icon(
            Icons.auto_awesome,
            size: 26,
            color: active ? LedgerTheme.onAccent : LedgerTheme.accent,
          ),
        ),
      ),
    );
  }
}
