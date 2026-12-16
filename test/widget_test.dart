import 'package:flutter_test/flutter_test.dart';
import 'package:pinterest_downloader/main.dart';

void main() {
  testWidgets('AvaRaha home screen renders the downloader interface', (tester) async {
    await tester.pumpWidget(const AvaRahaApp());
    await tester.pump();

    expect(find.text('آوا و رها'), findsOneWidget);
    expect(find.text('دانلود از Pinterest'), findsOneWidget);
    expect(find.text('چسباندن لینک'), findsOneWidget);
    expect(find.text('شناسایی تصویر یا ویدئو'), findsOneWidget);
    expect(find.text('تاریخچه دانلودها'), findsOneWidget);
  });
}
