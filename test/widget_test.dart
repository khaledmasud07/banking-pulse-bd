import 'package:banking_pulse_bd/app.dart';
import 'package:banking_pulse_bd/core/repositories/circulars_repository.dart';
import 'package:banking_pulse_bd/core/repositories/dashboard_repository.dart';
import 'package:banking_pulse_bd/core/repositories/news_repository.dart';
import 'package:banking_pulse_bd/core/repositories/user_sync_repository.dart';
import 'package:banking_pulse_bd/features/circulars/data/mock_circulars_data.dart';
import 'package:banking_pulse_bd/features/pdf_viewer/models/pdf_annotation_models.dart';
import 'package:banking_pulse_bd/features/pdf_viewer/providers/pdf_annotations_provider.dart';
import 'package:banking_pulse_bd/features/saved/models/deadline_item_model.dart';
import 'package:banking_pulse_bd/features/saved/models/offline_circular_model.dart';
import 'package:banking_pulse_bd/features/saved/providers/deadlines_provider.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });
  testWidgets('Banking Pulse dashboard renders core sections and metrics', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: BankingPulseApp()));
    await tester.pumpAndSettle();

    expect(find.text('Banking Pulse'), findsOneWidget);
    expect(find.text('Monetary & Rates'), findsOneWidget);
    expect(find.text('Policy Rate (Repo)'), findsOneWidget);
    expect(find.text('10.00%'), findsOneWidget);
    expect(find.text('+0.50%'), findsOneWidget);
    expect(find.text('↑'), findsWidgets);

    await tester.scrollUntilVisible(
      find.text('USD/BDT Interbank'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('৳120.00'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Sector Health & Macro'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Sector Health & Macro'), findsOneWidget);
    expect(find.text('CRR / SLR'), findsOneWidget);
    expect(find.text('4.0% / 13.0%'), findsOneWidget);
  });

  testWidgets('Tapping a Bento card opens interactive 6-month detail sheet', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: BankingPulseApp()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Policy Rate (Repo)'));
    await tester.pumpAndSettle();

    expect(find.text('WHAT THIS MEANS FOR BANKERS'), findsOneWidget);
    expect(find.text('6M Low'), findsOneWidget);
    expect(find.text('6M High'), findsOneWidget);
  });

  testWidgets('Settings sheet toggles Dark Mode and Font Size', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: BankingPulseApp()));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(CupertinoIcons.gear_alt).first);
    await tester.pumpAndSettle();

    expect(find.text('Display & Reading'), findsOneWidget);
    expect(find.text('True Dark Mode'), findsOneWidget);

    await tester.tap(find.byType(CupertinoSwitch));
    await tester.pumpAndSettle();
    expect(find.text('OLED #000000 enabled'), findsOneWidget);

    await tester.tap(find.text('Large'));
    await tester.pumpAndSettle();
    expect(find.text('114% scale'), findsOneWidget);
  });

  testWidgets(
    'Circulars tab filters departments, opens detail view, and navigates amendment timeline',
    (WidgetTester tester) async {
      await tester.pumpWidget(const ProviderScope(child: BankingPulseApp()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Circulars'));
      await tester.pumpAndSettle();

      expect(find.text('SMESPD'), findsWidgets);
      await tester.tap(find.text('BRPD Circular No. 14').first);
      await tester.pumpAndSettle();

      expect(find.text('Open PDF'), findsOneWidget);
      expect(find.text('AI Summary'), findsOneWidget);

      // Scroll to Policy History & Amendments timeline
      await tester.scrollUntilVisible(
        find.text('Policy History & Amendments'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Policy History & Amendments'), findsOneWidget);

      // Navigate to older version in the Policy History timeline
      await tester.scrollUntilVisible(
        find.text('BRPD Circular No. 05 (2023)'),
        250,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.ensureVisible(find.text('BRPD Circular No. 05 (2023)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('BRPD Circular No. 05 (2023)'));
      await tester.pumpAndSettle();
      expect(find.text('BRPD Circular No. 05'), findsWidgets);
    },
  );

  testWidgets(
    'Search tab supports recent chips, debounced matching, and filter sheet',
    (WidgetTester tester) async {
      await tester.pumpWidget(const ProviderScope(child: BankingPulseApp()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();

      expect(find.text('DEPARTMENT'), findsOneWidget);
      expect(find.text('CIRCULAR NO.'), findsOneWidget);
      expect(find.text('ISSUE DATE RANGE'), findsOneWidget);
      expect(find.text('RECENT SEARCHES'), findsOneWidget);

      await tester.tap(find.text('BRPD').first);
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('BRPD Circular No. 14'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('BRPD Circular No. 14'), findsOneWidget);

      // Scroll back up to open advanced filter sheet
      await tester.scrollUntilVisible(
        find.byIcon(CupertinoIcons.slider_horizontal_3),
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byIcon(CupertinoIcons.slider_horizontal_3));
      await tester.pumpAndSettle();
      expect(find.text('Advanced Filters'), findsOneWidget);
      expect(find.text('Has Deadline'), findsOneWidget);
    },
  );

  testWidgets(
    'News tab opens native reader with embedded Related Circular card',
    (WidgetTester tester) async {
      await tester.pumpWidget(const ProviderScope(child: BankingPulseApp()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('News'));
      await tester.pumpAndSettle();

      await tester.tap(
        find.text(
          'Banks Brace for Tighter Provisioning as BB Issues Master Loan Classification Rules',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('KEY TAKEAWAYS'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('RELATED CIRCULAR · BRPD'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('RELATED CIRCULAR · BRPD'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Policy History & Amendments'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Policy History & Amendments'), findsOneWidget);
    },
  );

  testWidgets('Saved tab displays Bookmarks filter chips, Storage Used, and Deadlines calendar', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: BankingPulseApp()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Saved'));
    await tester.pumpAndSettle();

    expect(find.text('Bookmarks'), findsOneWidget);
    expect(find.text('Deadlines'), findsOneWidget);
    expect(find.text('Circulars'), findsWidgets);
    expect(find.text('BRPD Circular No. 14'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Storage Used'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Storage Used'), findsOneWidget);

    await tester.tap(find.text('Deadlines'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('BRPD · BRPD Circular No. 14'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('BRPD · BRPD Circular No. 14'), findsOneWidget);
  });

  test('Deadline urgency logic and OfflineCircularModel formatting', () async {
    final circular = MockCircularsData.findById('brpd_14_2026')!;
    final today = DateTime(2026, 12, 24);
    final dueTodayItem = DeadlineItemModel(
      circular: circular,
      deadlineDate: today,
    );
    expect(dueTodayItem.urgencyLabelFor(today), 'Due Today');

    final completedItem = DeadlineItemModel(
      circular: circular,
      deadlineDate: today,
      isCompleted: true,
    );
    expect(completedItem.urgencyLabelFor(today), 'Completed');

    final overdueItem = DeadlineItemModel(
      circular: circular,
      deadlineDate: today.subtract(const Duration(days: 2)),
    );
    expect(overdueItem.urgencyLabelFor(today), 'Overdue');

    final offline = OfflineCircularModel(
      circularId: 'brpd_14_2026',
      localFilePath: '/tmp/brpd_14_2026.pdf',
      fileSizeBytes: 5684,
      cachedAt: today,
    );
    expect(offline.formattedSize, '5.6 KB');

    // Verify completed/reminder persistence
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container
        .read(deadlineTrackerProvider.notifier)
        .toggleCompleted('brpd_14_2026');
    expect(
      container
          .read(deadlineTrackerProvider)
          .completedIds
          .contains('brpd_14_2026'),
      isTrue,
    );
  });

  testWidgets(
    'AI Summary bottom sheet opens from CircularDetailView and toggles English/Bangla',
    (WidgetTester tester) async {
      await tester.pumpWidget(const ProviderScope(child: BankingPulseApp()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Circulars'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('BRPD Circular No. 14').first);
      await tester.pumpAndSettle();

      await tester.tap(find.text('AI Summary'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      expect(find.text('KEY TAKEAWAYS'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('WHO IT AFFECTS'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('WHO IT AFFECTS'), findsOneWidget);
      expect(find.text('Scheduled Banks'), findsOneWidget);

      await tester.tap(find.text('বাংলা'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      expect(find.text('মূল বিষয়সমূহ'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('প্রভাবিত পক্ষ'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('প্রভাবিত পক্ষ'), findsOneWidget);
    },
  );

  test('PDF annotations persist highlights and notes per circularId', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final notifier = container.read(pdfAnnotationsProvider.notifier);
    await notifier.addHighlight(
      circularId: 'brpd_14_2026',
      pageNumber: 2,
      snippet: 'Sub-Standard (SS): 20% specific provision.',
      color: HighlightPaletteColor.yellow,
      note: 'Verify Q4 bucket mapping',
    );
    await notifier.addPageNote(
      circularId: 'brpd_14_2026',
      pageNumber: 3,
      content: 'Submit certificate before 5 PM BST',
    );

    final loaded = container.read(pdfAnnotationsProvider)['brpd_14_2026']!;
    expect(loaded.highlights.length, 1);
    expect(loaded.notes.length, 2);

    // Verify persistence across a fresh container
    final fresh = ProviderContainer();
    addTearDown(fresh.dispose);
    await fresh
        .read(pdfAnnotationsProvider.notifier)
        .ensureLoaded('brpd_14_2026');
    final restored = fresh.read(pdfAnnotationsProvider)['brpd_14_2026']!;
    expect(restored.highlights.first.snippet,
        'Sub-Standard (SS): 20% specific provision.');
    expect(restored.notes.length, 2);
  });

  test('Supabase repositories fall back cleanly to mock data without keys',
      () async {
    final metrics = await DashboardRepository().fetchMetrics();
    final circulars = await CircularsRepository().fetchCirculars();
    final articles = await NewsRepository().fetchArticles();
    final sync = UserSyncRepository();

    expect(metrics.length, 9);
    expect(circulars.length, 12);
    expect(articles.length, 6);
    expect(sync.canSync, isFalse);
  });
}
