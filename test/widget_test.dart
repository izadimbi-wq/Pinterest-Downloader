import 'package:flutter_test/flutter_test.dart';
import 'package:pinterest_downloader/main.dart';

void main() {
  testWidgets('Ava va Raha app starts and shows its title', (tester) async {
    await tester.pumpWidget(const AvaRahaApp());
    expect(find.text('آوا و رها'), findsOneWidget);
    expect(find.text('دانلود از شبکه‌های اجتماعی'), findsOneWidget);
  });
}
