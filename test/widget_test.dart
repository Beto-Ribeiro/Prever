import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prever/controles/controle_acessibilidade.dart';
import 'package:prever/main.dart';
import 'package:prever/telas/tela_principal.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('MyApp configura a tela principal e o tema de acessibilidade', (
    tester,
  ) async {
    final acessibilidade = AccessibilityController();
    late MaterialApp app;

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: acessibilidade,
        child: Builder(
          builder: (context) {
            app = const MyApp().build(context) as MaterialApp;
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(app.home, isA<TelaPrincipal>());
    expect(app.theme?.scaffoldBackgroundColor, acessibilidade.fundo);

    await tester.pumpWidget(const SizedBox.shrink());
    acessibilidade.dispose();
  });
}
