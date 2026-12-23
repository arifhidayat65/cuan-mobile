import 'package:cuan_mobile/core/widgets/error_state_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('menampilkan pesan error dan tombol Coba lagi', (tester) async {
    var retried = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ErrorStateCard(
            message: 'Tidak bisa terhubung ke server.',
            onRetry: () => retried = true,
          ),
        ),
      ),
    );

    expect(find.text('Tidak bisa terhubung ke server.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    expect(retried, isTrue);
  });

  testWidgets('judul "Gagal memuat data" selalu tampil', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ErrorStateCard(message: 'x', onRetry: _noop),
        ),
      ),
    );

    expect(find.text('Could not load data'), findsOneWidget);
  });
}

void _noop() {}
