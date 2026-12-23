import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/theme/ledger_theme.dart';
import 'features/accounts/bloc/accounts_cubit.dart';
import 'features/accounts/data/accounts_repository.dart';
import 'features/activity/bloc/activity_cubit.dart';
import 'features/activity/data/activity_repository.dart';
import 'features/assistant/bloc/assistant_cubit.dart';
import 'features/assistant/data/assistant_repository.dart';
import 'features/auth/bloc/app_gate_cubit.dart';
import 'features/auth/bloc/auth_bloc.dart';
import 'features/auth/bloc/auth_event.dart';
import 'features/auth/bloc/auth_state.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/presentation/app_lock_screen.dart';
import 'features/auth/presentation/auth_gate.dart';
import 'features/onboarding/presentation/onboarding_screen.dart';
import 'features/budgets/bloc/budgets_cubit.dart';
import 'features/budgets/data/budgets_repository.dart';
import 'features/home/bloc/home_cubit.dart';
import 'features/home/data/home_repository.dart';
import 'features/settings/bloc/settings_cubit.dart';
import 'features/settings/bloc/theme_cubit.dart';
import 'features/settings/data/settings_repository.dart';
import 'features/shell/bloc/navigation_cubit.dart';

/// Cuan root widget — dependency injection + MaterialApp.
///
/// Repositories wrap [CuanApi]; blocs/cubits consume repositories.
/// [AuthBloc] starts the session check on creation.
class CuanApp extends StatelessWidget {
  const CuanApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider(create: (_) => AuthRepository()),
        RepositoryProvider(create: (_) => HomeRepository()),
        RepositoryProvider(create: (_) => ActivityRepository()),
        RepositoryProvider(create: (_) => AssistantRepository()),
        RepositoryProvider(create: (_) => BudgetsRepository()),
        RepositoryProvider(create: (_) => AccountsRepository()),
        RepositoryProvider(create: (_) => SettingsRepository()),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (c) =>
                AuthBloc(c.read<AuthRepository>())..add(const AuthAppStarted()),
          ),
          BlocProvider(create: (_) => ThemeCubit()..load()),
          BlocProvider(create: (_) => AppGateCubit()..checkGates()),
        ],
        child: BlocBuilder<ThemeCubit, ThemeChoice>(
          builder: (context, _) {
            return BlocListener<ThemeCubit, ThemeChoice>(
              // C1: keep status/nav bar readable in both modes.
              listener: (_, choice) {
                final dark = choice.dark;
                SystemChrome.setSystemUIOverlayStyle(
                  SystemUiOverlayStyle(
                    statusBarColor: Colors.transparent,
                    statusBarIconBrightness: dark
                        ? Brightness.light
                        : Brightness.dark,
                    systemNavigationBarColor: LedgerTheme.bg,
                    systemNavigationBarIconBrightness: dark
                        ? Brightness.light
                        : Brightness.dark,
                  ),
                );
              },
              child: BlocSelector<AuthBloc, AuthState, bool>(
                selector: (state) => state is AuthAuthenticated,
                builder: (_, signedIn) {
                  final app = MaterialApp(
                    title: 'Cuan',
                    debugShowCheckedModeBanner: false,
                    theme: LedgerTheme.current,
                    builder: (_, child) => _PrivacyGate(child: child!),
                    home: const _AppRoot(),
                  );
                  return SessionScope(signedIn: signedIn, child: app);
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Root that gates behind onboarding, biometric lock, then auth.
class _AppRoot extends StatefulWidget {
  const _AppRoot();
  @override
  State<_AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<_AppRoot> {
  bool opened = false;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AppGateCubit, AppGateState>(
      builder: (context, state) {
        if (!opened && (state.checking || state.locked || state.failed)) {
          return Scaffold(
            backgroundColor: LedgerTheme.bg,
            body: Center(
              child: CircularProgressIndicator(color: LedgerTheme.accent),
            ),
          );
        }
        if (state.showOnboarding) {
          return OnboardingScreen(
            onDone: () => context.read<AppGateCubit>().completeOnboarding(),
          );
        }
        opened = true;
        return const AuthGate();
      },
    );
  }
}

/// Cover the entire navigator, including dialogs, while the app is locked.
class _PrivacyGate extends StatefulWidget {
  const _PrivacyGate({required this.child});
  final Widget child;
  @override
  State<_PrivacyGate> createState() => _PrivacyGateState();
}

class _PrivacyGateState extends State<_PrivacyGate> {
  late final AppLifecycleListener _listener;
  bool _hidden = false;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(
      onHide: () {
        setState(() => _hidden = true);
        context.read<AppGateCubit>().noteHidden();
      },
      onResume: () {
        context.read<AppGateCubit>().protectOnResume();
        if (_hidden) setState(() => _hidden = false);
      },
    );
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<AppGateCubit, AppGateState>(
    builder: (context, gate) {
      final cubit = context.read<AppGateCubit>();
      final covered = _hidden || gate.checking || gate.locked || gate.failed;
      return Stack(
        fit: StackFit.expand,
        children: [
          Offstage(
            offstage: covered,
            child: ExcludeFocus(excluding: covered, child: widget.child),
          ),
          if (covered) ColoredBox(color: LedgerTheme.bg),
          if (gate.checking && !_hidden)
            const Center(child: CircularProgressIndicator()),
          if (gate.failed && !_hidden)
            Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Security settings could not be read.'),
                      TextButton(
                        onPressed: cubit.checkGates,
                        child: const Text('Try again'),
                      ),
                      TextButton(
                        onPressed: SystemNavigator.pop,
                        child: const Text('Close app'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (gate.locked && !_hidden)
            AppLockScreen(
              onUnlocked: () {
                if (!_hidden) cubit.unlock();
              },
              biometricEnabled: gate.biometricEnabled,
              pinEnabled: gate.pinEnabled,
            ),
        ],
      );
    },
  );
}

/// The navigator and all private data providers live for exactly one session.
class SessionScope extends StatelessWidget {
  const SessionScope({super.key, required this.signedIn, required this.child});
  final bool signedIn;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!signedIn) return child;
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => NavigationCubit()),
        BlocProvider(create: (c) => HomeCubit(c.read<HomeRepository>())),
        BlocProvider(
          create: (c) => ActivityCubit(c.read<ActivityRepository>()),
        ),
        BlocProvider(
          create: (c) => AssistantCubit(c.read<AssistantRepository>()),
        ),
        BlocProvider(create: (c) => BudgetsCubit(c.read<BudgetsRepository>())),
        BlocProvider(
          create: (c) => AccountsCubit(c.read<AccountsRepository>()),
        ),
        BlocProvider(
          create: (c) => SettingsCubit(c.read<SettingsRepository>()),
        ),
      ],
      child: child,
    );
  }
}
