import 'package:cartica_pos/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('arranca y muestra el nombre del producto', (tester) async {
    await tester.pumpWidget(const CarticaPosApp());

    expect(find.text('Cartica POS'), findsOneWidget);
  });
}
