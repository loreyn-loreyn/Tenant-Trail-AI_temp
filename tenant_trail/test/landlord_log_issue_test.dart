import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tenant_trail/features/log_issue/log_issue.dart';
import 'package:tenant_trail/dev/main_log_issue_preview.dart';

const _properties = [
  RentalProperty(
    id: 'sun',
    name: 'Sunrise Apartment',
    units: [
      RentalUnit(id: '401', name: 'Suite 401'),
      RentalUnit(id: '402', name: 'Suite 402'),
    ],
  ),
  RentalProperty(id: 'west', name: 'Westwood Apartments', units: []),
];

Future<void> _tap(WidgetTester tester, String label) async {
  final target = find.text(label);
  await tester.ensureVisible(target.first);
  await tester.pump();
  await tester.tap(target.first);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('both camera exit actions keep the landlord form intact', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: LandlordLogIssueScreen(loadProperties: () async => _properties),
      ),
    );
    await _tap(tester, 'Select property or unit');
    await _tap(tester, 'Suite 402');
    await _tap(tester, 'Select a category');
    await _tap(tester, 'Plumbing');
    await _tap(tester, 'Mid');
    final description = find.byType(TextFormField);
    await tester.enterText(description, 'Leak under the kitchen sink.');
    await tester.pumpAndSettle();

    Future<void> openCamera() async {
      final capture = find.text('Capture Photo');
      await tester.ensureVisible(capture);
      await tester.pump();
      await tester.tap(capture);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    await openCamera();
    expect(find.byTooltip('Close camera'), findsOneWidget);
    await tester.tap(find.byTooltip('Close camera'));
    await tester.pumpAndSettle();

    await openCamera();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byType(LandlordLogIssueScreen), findsOneWidget);
    expect(find.text('Suite 402'), findsOneWidget);
    expect(find.text('Plumbing'), findsOneWidget);
    final selected = tester.widgetList<Semantics>(
      find.ancestor(of: find.text('Mid'), matching: find.byType(Semantics)),
    );
    expect(
      selected.any((semantics) => semantics.properties.selected == true),
      isTrue,
    );
    expect(find.text('Leak under the kitchen sink.'), findsOneWidget);
    expect(find.text('Optional | 0 of 3 added'), findsOneWidget);
  });

  testWidgets('landlord urgency cards show one semantic selection at 320dp', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const LogIssuePreviewApp());
    await _tap(tester, 'Landlord');
    const options = [
      (
        'Low',
        Icons.keyboard_arrow_down_rounded,
        0xFFEDF2F4,
        0xFF4F6B73,
        0xFF4F6B73,
      ),
      ('Mid', Icons.drag_handle_rounded, 0xFFFDF6E3, 0xFFB87A00, 0xFFB87A00),
      ('High', Icons.priority_high_rounded, 0xFFFDF0EC, 0xFFB84A27, 0xFFB84A27),
    ];
    final cardSize = tester.getSize(find.widgetWithText(OutlinedButton, 'Low'));

    for (final (selected, _, _, _, _) in options) {
      await _tap(tester, selected);
      for (final (label, icon, tint, border, foreground) in options) {
        final card = find.widgetWithText(OutlinedButton, label);
        final style = tester.widget<OutlinedButton>(card).style!;
        final active = label == selected;
        expect(tester.getSize(card), cardSize);
        expect(
          style.backgroundColor!.resolve({}),
          active ? Color(tint) : Colors.white,
        );
        expect(
          style.side!.resolve({})!.color,
          Color(active ? border : 0xFFE2DFD5),
        );
        expect(
          style.foregroundColor!.resolve({}),
          Color(active ? foreground : 0xFF66726A),
        );
        final semantics = tester.widgetList<Semantics>(
          find.ancestor(of: card, matching: find.byType(Semantics)),
        );
        expect(semantics.first.properties.selected, active);
        final iconCenter = tester.getCenter(find.byIcon(icon));
        final labelCenter = tester.getCenter(find.text(label));
        expect(iconCenter.dx, lessThan(labelCenter.dx));
        expect(iconCenter.dy, closeTo(labelCenter.dy, 1));
      }
    }
    expect(find.byIcon(Icons.check), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'long descriptions scroll and remain editable at 300 characters',
    (tester) async {
      await tester.pumpWidget(const LogIssuePreviewApp());
      await _tap(tester, 'Landlord');
      final field = find.byType(TextFormField);
      await tester.ensureVisible(field);
      final initialHeight = tester.getSize(field).height;
      final text = '${List.filled(30, '123456789').join('\n')}x';
      await tester.showKeyboard(field);
      tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: '${text}extra',
          selection: const TextSelection.collapsed(offset: 305),
        ),
      );
      await tester.pumpAndSettle();

      final editable = find.descendant(
        of: field,
        matching: find.byType(EditableText),
      );
      final controller = tester.widget<EditableText>(editable).controller;
      final editorScroll = tester
          .state<ScrollableState>(
            find.descendant(of: editable, matching: find.byType(Scrollable)),
          )
          .position;
      final pageScroll = Scrollable.of(tester.element(field)).position;
      final counter = find.text('300 / 300');
      final counterPosition = tester.getCenter(counter);
      final pageOffset = pageScroll.pixels;

      expect(controller.text, text);
      expect(tester.getSize(field).height, initialHeight);
      expect(editorScroll.pixels, greaterThan(0));
      for (var i = 0; i < 10 && editorScroll.pixels > 0; i++) {
        await tester.dragFrom(
          tester.getTopLeft(field) + const Offset(50, 20),
          const Offset(0, 100),
        );
        await tester.pumpAndSettle();
      }
      expect(editorScroll.pixels, closeTo(0, 1));
      expect(pageScroll.pixels, pageOffset);
      expect(tester.getCenter(counter), counterPosition);
      expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isTrue);

      await tester.tapAt(tester.getTopLeft(field) + const Offset(35, 25));
      await tester.pumpAndSettle();
      final offset = controller.selection.baseOffset;
      expect(offset, inInclusiveRange(1, 8));
      tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: text.replaceRange(offset - 1, offset, 'Z'),
          selection: TextSelection.collapsed(offset: offset),
        ),
      );
      await tester.pumpAndSettle();
      expect(controller.text[offset - 1], 'Z');
      expect(counter, findsOneWidget);
    },
  );

  testWidgets(
    'property search and selection work with a narrow keyboard viewport',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: LandlordLogIssueScreen(loadProperties: () async => _properties),
        ),
      );
      await _tap(tester, 'Select property or unit');
      expect(find.text('No available units'), findsOneWidget);

      final search = find.widgetWithText(
        TextField,
        'Search properties or units',
      );
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.enterText(search, 'sun');
      await tester.pumpAndSettle();
      expect(find.text('Suite 401'), findsOneWidget);
      expect(find.text('Westwood Apartments'), findsNothing);

      await tester.enterText(search, 'missing');
      await tester.pumpAndSettle();
      expect(find.text('No properties or units found.'), findsOneWidget);

      await tester.enterText(search, '402');
      await tester.pumpAndSettle();
      expect(find.text('Sunrise Apartment'), findsOneWidget);
      expect(find.text('Suite 401'), findsNothing);
      await _tap(tester, 'Suite 402');
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(find.text('Sunrise Apartment'), findsOneWidget);
      expect(find.text('Suite 402'), findsOneWidget);

      await _tap(tester, 'Sunrise Apartment');
      final tile = tester.widget<ListTile>(
        find.widgetWithText(ListTile, 'Suite 402'),
      );
      expect(tile.selected, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'property loading is retryable and distinguishes an empty account',
    (tester) async {
      final result = Completer<List<RentalProperty>>();
      var calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: LandlordLogIssueScreen(
            loadProperties: () async {
              if (++calls == 1) return result.future;
              return [];
            },
          ),
        ),
      );
      await tester.tap(find.text('Select property or unit'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      result.completeError(StateError('offline'));
      await tester.pumpAndSettle();
      expect(
        find.text("Couldn't load properties. Please try again."),
        findsOneWidget,
      );
      await _tap(tester, 'Retry');
      expect(
        find.text("You haven't registered any properties yet."),
        findsOneWidget,
      );
    },
  );

  testWidgets('landlord validates fields and blocks duplicate posts', (
    tester,
  ) async {
    final posted = <RepairIssue>[];
    final pending = Completer<void>();
    await tester.pumpWidget(
      MaterialApp(
        home: LandlordLogIssueScreen(
          loadProperties: () async => _properties,
          postIssue: (issue) {
            posted.add(issue);
            return pending.future;
          },
        ),
      ),
    );
    await _tap(tester, 'Post to Timeline');
    expect(
      find.text('Review the highlighted fields before posting.'),
      findsOneWidget,
    );
    expect(find.text('Please select a property or unit.'), findsOneWidget);
    expect(posted, isEmpty);

    await _tap(tester, 'Select property or unit');
    await _tap(tester, 'Suite 402');
    await _tap(tester, 'Select a category');
    await _tap(tester, 'Others');
    await _tap(tester, 'High');
    await tester.enterText(find.byType(TextFormField), 'Leaking under sink');
    await tester.pumpAndSettle();
    expect(find.text('18 / 300'), findsOneWidget);
    expect(find.text('Please select a property or unit.'), findsNothing);
    expect(
      find.text('Review the highlighted fields before posting.'),
      findsNothing,
    );

    final button = find.widgetWithText(FilledButton, 'Post to Timeline');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
    final loading = find.widgetWithText(FilledButton, 'Posting…');
    expect(tester.widget<FilledButton>(loading).onPressed, isNull);
    expect(posted, hasLength(1));
    expect(posted.single.propertyId, 'sun');
    expect(posted.single.unitId, '402');
    expect(posted.single.category, 'Others');
    expect(posted.single.urgency, IssueUrgencyChoice.high);
    expect(posted.single.postedAt.isUtc, isTrue);
    pending.complete();
    await tester.pumpAndSettle();
    expect(find.text('Report posted to Timeline.'), findsOneWidget);
  });

  testWidgets('landlord can save and reopen an incomplete Others draft', (
    tester,
  ) async {
    final drafts = <RepairIssueDraft>[];
    await tester.pumpWidget(
      MaterialApp(
        home: LandlordLogIssueScreen(
          loadProperties: () async => _properties,
          saveDraft: (draft) async => drafts.add(draft),
          postIssue: (_) async => fail('Draft saving must not post the issue.'),
        ),
      ),
    );
    await _tap(tester, 'Select property or unit');
    await _tap(tester, 'Suite 402');
    await _tap(tester, 'Select a category');
    const categories = [
      'Plumbing',
      'Electrical',
      'Structural Damage',
      'Appliances',
      'Water Leakage',
      'Pest Control',
      'Cleaning and Sanitation',
      'Others',
    ];
    final options = tester.widgetList<Text>(
      find.descendant(of: find.byType(TextButton), matching: find.byType(Text)),
    );
    expect(
      options.map((text) => text.data).where(categories.contains),
      orderedEquals(categories),
    );
    expect(find.text('Other'), findsNothing);
    await _tap(tester, 'Others');
    expect(find.byType(TextFormField), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'Leaking');
    await _tap(tester, 'Save draft');
    expect(drafts.single.description, 'Leaking');
    expect(drafts.single.propertyId, 'sun');
    expect(drafts.single.unitId, '402');
    expect(drafts.single.category, 'Others');
    expect(find.text('Draft saved.'), findsOneWidget);
    expect(find.text('7 / 300'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      MaterialApp(
        home: LandlordLogIssueScreen(
          loadProperties: () async => _properties,
          initialDraft: drafts.single,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Suite 402'), findsOneWidget);
    expect(find.text('Others'), findsOneWidget);
    expect(find.text('Leaking'), findsOneWidget);
  });

  testWidgets('app opens the landlord preview and its property selector', (
    tester,
  ) async {
    await tester.pumpWidget(const LogIssuePreviewApp());
    await _tap(tester, 'Landlord');
    expect(find.byType(LandlordLogIssueScreen), findsOneWidget);
    final label = find.byWidgetPredicate(
      (widget) =>
          widget is Text &&
          widget.textSpan?.toPlainText(includeSemanticsLabels: false) ==
              'Property / Unit *',
    );
    expect(label, findsOneWidget);
    expect(find.text('Log Maintenance'), findsOneWidget);
    expect(find.text('Evidence'), findsOneWidget);
    expect(find.byIcon(Icons.apartment_rounded), findsOneWidget);
    expect(find.text('Rental location'), findsNothing);

    await _tap(tester, 'Select property or unit');
    expect(find.text('Select Property / Unit'), findsOneWidget);
    expect(
      find.widgetWithText(TextField, 'Search properties or units'),
      findsOneWidget,
    );
    expect(
      find.text("You haven't registered any properties yet."),
      findsOneWidget,
    );
  });

  testWidgets(
    'tenant validates only the shared fields and posts to its rental unit',
    (tester) async {
      final posted = <RepairIssue>[];
      await tester.pumpWidget(
        MaterialApp(
          home: TenantLogIssueScreen(
            rentalLocation: (propertyId: 'sun', unitId: '402'),
            postIssue: (issue) async => posted.add(issue),
          ),
        ),
      );
      expect(find.byType(TenantLogIssueScreen), findsOneWidget);
      expect(find.text('Report an Issue'), findsOneWidget);
      expect(
        find.widgetWithText(OutlinedButton, 'Select a category'),
        findsOneWidget,
      );
      expect(find.text('Select property or unit'), findsNothing);
      expect(find.text('Rental location'), findsNothing);

      await _tap(tester, 'Post to Timeline');
      expect(find.text('Please select a category.'), findsOneWidget);
      expect(find.text('Please choose an urgency level.'), findsOneWidget);
      expect(
        find.text('Describe the issue in at least 10 characters.'),
        findsOneWidget,
      );
      expect(find.text('Please select a property or unit.'), findsNothing);
      expect(posted, isEmpty);

      await _tap(tester, 'Select a category');
      await _tap(tester, 'Others');
      await _tap(tester, 'Low');
      await tester.enterText(
        find.byType(TextFormField),
        'Water under the sink',
      );
      await tester.pumpAndSettle();
      expect(find.text('20 / 300'), findsOneWidget);
      await _tap(tester, 'Post to Timeline');
      expect(posted.single.propertyId, 'sun');
      expect(posted.single.unitId, '402');
      expect(posted.single.category, 'Others');
      expect(posted.single.urgency, IssueUrgencyChoice.low);
      expect(posted.single.description, 'Water under the sink');
      expect(posted.single.postedAt.isUtc, isTrue);
    },
  );
}
