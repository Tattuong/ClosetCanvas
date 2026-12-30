import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_closetcanvas/activity.dart';
import 'package:app_closetcanvas/wallet.dart';
import 'package:app_closetcanvas/config.dart';
import 'package:app_closetcanvas/main.dart';
import 'factory_test.dart' show Memory, FakePlay, tap;

void main() {
  test('A look earns once even after removal', () async {
    final w = Wallet(Memory());
    await saveLook(w, [0, 1, 2], 'Travel');
    expect(await saveLook(w, [0, 1, 2], 'Office'), false);
    await w.remove('0-1-2');
    await saveLook(w, [0, 1, 2], 'Travel');
    expect(w.coins, 2);
  });
  testWidgets('First action offline, save state and return', (t) async {
    final box = Memory();
    final w = Wallet(box);
    await initialize(w);
    await t.pumpWidget(Root(w, FakePlay(w)));
    await t.pump();
    await tap(t, find.byTooltip('Next Top'));
    expect(selection(Wallet(box)).first, 1);
    await t.scrollUntilVisible(
      find.text('Save look'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tap(t, find.text('Save look'));
    expect(Wallet(box).groups.length, 1);
    await t.scrollUntilVisible(
      find.byTooltip('Lookbook'),
      -100,
      scrollable: find.byType(Scrollable).first,
    );
    await tap(t, find.byTooltip('Lookbook'));
    expect(find.textContaining('Citrus tee'), findsWidgets);
    await t.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('Every shop option applies and can be toggled off and reused', (
    t,
  ) async {
    t.view.physicalSize = const Size(340, 715);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final w = Wallet(Memory());
    await initialize(w);
    final p = FakePlay(w);
    await w.deliver(packs.keys.last, 'credit');
    await t.pumpWidget(Root(w, p));
    await t.pumpAndSettle();
    for (final item in Item.values) {
      await tap(t, find.byKey(const Key('coin-shop')));
      await tap(
        t,
        find.text(switch (item.category) {
          Category.skin => 'Inks',
          Category.theme => 'Colors',
          Category.wallpaper => 'Scenes',
          Category.tools => 'Tools',
        }).last,
      );
      final target = find.byKey(ValueKey(item.name));
      if (target.evaluate().isEmpty) {
        await t.scrollUntilVisible(
          target,
          100,
          scrollable: find.byType(Scrollable).last,
        );
      }
      await tap(t, target);
      expect(w.active(item), true);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.byType(Home), findsOneWidget);
      final balance = w.coins;
      await w.apply(item);
      await t.pump();
      expect(w.active(item), false);
      await w.apply(item);
      await t.pump();
      expect(w.coins, balance);
    }
    await w.resetLook();
    await t.pump();
    expect(w.active(Item.rare), false);
    await t.pumpWidget(const SizedBox.shrink());
  });
}
