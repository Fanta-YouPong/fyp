import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/layout/responsive.dart';
import 'package:fyp/core/theme/app_tokens.dart';

void main() {
  Widget host({required double width, required Widget child}) {
    return MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(size: Size(width, 800)),
        child: Scaffold(body: child),
      ),
    );
  }

  group('AppSizeContext', () {
    testWidgets('classi di larghezza dai breakpoint semantici', (tester) async {
      late AppSize at400, at800, at1280;
      await tester.pumpWidget(
        host(
          width: 400,
          child: Builder(
            builder: (context) {
              at400 = context.appSize;
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpWidget(
        host(
          width: 800,
          child: Builder(
            builder: (context) {
              at800 = context.appSize;
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpWidget(
        host(
          width: 1280,
          child: Builder(
            builder: (context) {
              at1280 = context.appSize;
              return const SizedBox();
            },
          ),
        ),
      );
      expect(at400, AppSize.compact);
      expect(at800, AppSize.medium);
      expect(at1280, AppSize.expanded);
    });
  });

  group('ContentWidth', () {
    testWidgets('compact: nessun limite (usa tutta la larghezza)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ContentWidth(
              child: Container(height: 10, color: const Color(0xFF000000)),
            ),
          ),
        ),
      );
      final box = tester.getSize(find.byType(Container));
      expect(box.width, 400);
    });

    testWidgets('expanded: contenuto vincolato alla max width', (tester) async {
      tester.view.physicalSize = const Size(1600, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ContentWidth(
              child: Container(height: 10, color: const Color(0xFF000000)),
            ),
          ),
        ),
      );
      final box = tester.getSize(find.byType(Container));
      expect(box.width, AppLayout.contentMaxWidthExpanded);
    });
  });
}
