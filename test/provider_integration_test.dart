import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:stridewise/state/stride_state.dart';

void main() {
  testWidgets('Provider watch rebuilds UI after a read-based state update', (
    tester,
  ) async {
    final state = StrideState();
    addTearDown(state.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<StrideState>.value(
        value: state,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                final currentTab = context.watch<StrideState>().currentTab;
                return TextButton(
                  onPressed: () => context.read<StrideState>().setTab(2),
                  child: Text('Tab $currentTab'),
                );
              },
            ),
          ),
        ),
      ),
    );

    expect(find.text('Tab 0'), findsOneWidget);
    await tester.tap(find.text('Tab 0'));
    await tester.pump();
    expect(state.currentTab, 2);
    expect(find.text('Tab 2'), findsOneWidget);
    expect(find.text('Tab 0'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Provider.value does not dispose externally owned StrideState', (
    tester,
  ) async {
    final state = StrideState();
    addTearDown(state.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<StrideState>.value(
        value: state,
        child: Builder(
          builder: (context) {
            context.watch<StrideState>();
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    await tester.pumpWidget(const SizedBox.shrink());

    // The app (or test) that created the state remains its owner.
    expect(() => state.setTab(1), returnsNormally);
    expect(state.currentTab, 1);
  });
}
