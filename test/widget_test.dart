import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:slotly/booking_store.dart';
import 'package:slotly/catalog_view.dart';
import 'package:slotly/main.dart';

void main() {
  testWidgets('Запись, пересечение, перенос, отмена и повторное открытие',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    Future<void> tap(Finder target) async {
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    Future<void> startApp() async {
      await tester.pumpWidget(Slotly(store: PreferencesBookingStore()));
      await tester.pumpAndSettle();
    }

    Future<void> openLoft() async {
      await tester.enterText(find.byType(TextField), 'loft');
      await tester.pumpAndSettle();
      expect(find.text('Стретчинг'), findsNothing);
      final loft = find.text('Зал Loft');
      await tester.scrollUntilVisible(loft, 120,
          scrollable: find
              .descendant(
                of: find.byType(CatalogView),
                matching: find.byType(Scrollable),
              )
              .first);
      await tap(loft);
    }

    Finder timeChip(String time) => find.widgetWithText(ChoiceChip, time);

    Future<void> tomorrow() => tap(find.byType(ChoiceChip).at(1));

    await startApp();
    await openLoft();
    await tomorrow();
    await tap(timeChip('12:00'));
    await tester.enterText(find.byType(TextFormField).first, 'Амир');
    await tester.enterText(find.byType(TextFormField).last, '+77000000000');
    await tap(find.byType(FilledButton));
    expect(find.text('Подтверждена'), findsOneWidget);

    await tap(find.byIcon(Icons.grid_view_rounded));
    await openLoft();
    await tomorrow();
    expect(find.text('Занято (5)'), findsOneWidget);
    expect(tester.widget<ChoiceChip>(timeChip('13:00')).onSelected, isNull);
    expect(tester.widget<ChoiceChip>(timeChip('13:30')).onSelected, isNotNull);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tap(find.text('Брони'));
    await tap(find.text('Перенести'));
    expect(find.text('Амир'), findsOneWidget);
    expect(find.text('+77000000000'), findsOneWidget);
    await tap(timeChip('15:00'));
    await tap(find.text('Сохранить изменения'));
    expect(find.textContaining('15:00–16:30'), findsOneWidget);
    await tap(find.text('Отменить'));
    await tap(find.text('Да, отменить'));
    expect(find.text('Отменена'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await startApp();
    await tap(find.text('Брони'));
    await tap(find.text('История'));
    expect(find.text('Отменена'), findsOneWidget);
    expect(find.textContaining('15:00–16:30'), findsOneWidget);
    await tap(find.byIcon(Icons.grid_view_rounded));
    await openLoft();
    await tomorrow();
    expect(tester.widget<ChoiceChip>(timeChip('15:00')).onSelected, isNotNull);
    await tester.pumpWidget(const SizedBox());
  });
}
