import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/ledger_theme.dart';
import '../bloc/theme_cubit.dart';

const _presets = {
  LedgerTheme.cobalt: 'Cobalt',
  0x047857: 'Emerald',
  0x7C3AED: 'Purple',
  0xBE185D: 'Rose',
  0xDB5B12: 'Orange',
  0x077D99: 'Ocean',
};

String _hex(int seed) => seed.toRadixString(16).padLeft(6, '0').toUpperCase();
String themeName(int seed) => _presets[seed] ?? 'Custom #${_hex(seed)}';

void openThemePage(BuildContext context) {
  Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => const ThemePage()));
}

class ThemePage extends StatefulWidget {
  const ThemePage({super.key});

  @override
  State<ThemePage> createState() => _ThemePageState();
}

class _ThemePageState extends State<ThemePage> {
  late int seed;
  late bool dark;
  late final TextEditingController input;
  bool valid = true;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    final current = context.read<ThemeCubit>().state;
    seed = current.seed;
    dark = current.dark;
    input = TextEditingController(text: _hex(seed));
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void select(int value) {
    setState(() {
      valid = true;
      seed = value;
      input.text = _hex(seed);
    });
  }

  Future<void> save() async {
    if (!valid || saving) return;
    setState(() => saving = true);
    try {
      await context.read<ThemeCubit>().saveColor(seed);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save theme. Try again.')),
      );
    }
  }

  Widget channel(String name, int shift) {
    final value = (seed >> shift) & 255;
    return Row(
      children: [
        SizedBox(width: 56, child: Text(name)),
        Expanded(
          child: Slider(
            value: value.toDouble(),
            max: 255,
            divisions: 255,
            label: value.toString(),
            onChanged: (v) =>
                select((seed & ~(255 << shift)) | (v.round() << shift)),
          ),
        ),
        SizedBox(width: 34, child: Text('$value', textAlign: TextAlign.end)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = LedgerTheme.accentFor(seed, dark);
    return Scaffold(
      backgroundColor: LedgerTheme.bg,
      appBar: AppBar(title: const Text('Theme color')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: SizedBox(
            height: 50,
            child: FilledButton(
              onPressed: valid && !saving ? save : null,
              child: const Text('Apply theme'),
            ),
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LedgerTheme.heroFor(seed),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Preview',
                    style: TextStyle(color: LedgerTheme.onHero),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    themeName(seed),
                    style: LedgerTheme.displaySerif(
                      28,
                      color: LedgerTheme.onHero,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(
                      dark ? 'Dark mode' : 'Light mode',
                      style: TextStyle(
                        color: LedgerTheme.foregroundForColor(accent),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text('Color options', style: LedgerTheme.headlineMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final entry in _presets.entries)
                  Semantics(
                    key: ValueKey(entry.value),
                    button: true,
                    selected: seed == entry.key,
                    label: entry.value,
                    child: Tooltip(
                      message: entry.value,
                      excludeFromSemantics: true,
                      child: InkWell(
                        onTap: () => select(entry.key),
                        borderRadius: BorderRadius.circular(24),
                        child: Container(
                          width: 48,
                          height: 48,
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: seed == entry.key
                                  ? LedgerTheme.text
                                  : Colors.transparent,
                              width: 2,
                            ),
                          ),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: LedgerTheme.rgb(entry.key),
                            ),
                            child: seed == entry.key
                                ? Icon(
                                    Icons.check,
                                    color: LedgerTheme.foregroundForColor(
                                      LedgerTheme.rgb(seed),
                                    ),
                                  )
                                : null,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Text('Custom color', style: LedgerTheme.headlineMedium),
            const SizedBox(height: 12),
            TextField(
              controller: input,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                labelText: 'HEX code',
                hintText: 'Example: 7C3AED',
                errorText: valid
                    ? null
                    : 'Use 6 hexadecimal digits, such as 7C3AED.',
                suffixIcon: Icon(Icons.circle, color: LedgerTheme.rgb(seed)),
              ),
              onChanged: (value) => setState(() {
                final hex = value.trim();
                valid = RegExp(r'^#?[0-9a-fA-F]{6}$').hasMatch(hex);
                if (valid)
                  seed = int.parse(hex.replaceFirst('#', ''), radix: 16);
              }),
            ),
            const SizedBox(height: 8),
            channel('Red', 16),
            channel('Green', 8),
            channel('Blue', 0),
            Text(
              'Colors adjust to keep text readable in both modes.',
              style: LedgerTheme.caption,
            ),
            TextButton(
              onPressed: () => select(LedgerTheme.cobalt),
              child: const Text('Restore default color'),
            ),
          ],
        ),
      ),
    );
  }
}
