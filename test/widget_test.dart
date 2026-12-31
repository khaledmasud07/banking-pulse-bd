import 'package:banking_pulse_bd/app.dart';
import 'package:banking_pulse_bd/core/providers/app_settings_provider.dart';
import 'package:banking_pulse_bd/core/providers/notification_preferences_provider.dart';
import 'package:banking_pulse_bd/core/repositories/circulars_repository.dart';
import 'package:banking_pulse_bd/core/repositories/dashboard_repository.dart';
import 'package:banking_pulse_bd/core/repositories/news_repository.dart';
import 'package:banking_pulse_bd/core/repositories/policy_repository.dart';
import 'package:banking_pulse_bd/core/repositories/user_sync_repository.dart';
import 'package:banking_pulse_bd/core/services/dashboard_ticker_service.dart';
import 'package:banking_pulse_bd/core/services/offline_cache_service.dart';
import 'package:banking_pulse_bd/core/utils/mailto_launcher.dart';
import 'package:banking_pulse_bd/core/utils/webview_ad_blocker.dart';
import 'package:banking_pulse_bd/core/widgets/highlighted_text.dart';
import 'package:banking_pulse_bd/features/circulars/data/mock_circulars_data.dart';
import 'package:banking_pulse_bd/features/circulars/models/circular_model.dart';
import 'package:banking_pulse_bd/features/dashboard/data/mock_dashboard_data.dart';
import 'package:banking_pulse_bd/features/news/data/mock_news_data.dart';
import 'package:banking_pulse_bd/features/news/models/news_article_model.dart';
import 'package:banking_pulse_bd/features/news/presentation/news_reader_screen.dart';
import 'package:banking_pulse_bd/features/pdf_viewer/models/pdf_annotation_models.dart';
import 'package:banking_pulse_bd/features/pdf_viewer/presentation/pdf_viewer_screen.dart';
import 'package:banking_pulse_bd/features/pdf_viewer/providers/pdf_annotations_provider.dart';
import 'package:banking_pulse_bd/features/saved/presentation/bank_holiday_screen.dart';
import 'package:banking_pulse_bd/features/saved/presentation/saved_screen.dart';
import 'package:banking_pulse_bd/features/saved/models/deadline_item_model.dart';
import 'package:banking_pulse_bd/features/saved/models/offline_circular_model.dart';
import 'package:banking_pulse_bd/features/saved/providers/deadlines_provider.dart';
import 'package:banking_pulse_bd/features/saved/providers/offline_cache_provider.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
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
    expect(find.text('LIVE BANGLADESH BANK PULSE'), findsOneWidget);
    expect(find.text('Monetary & Rates'), findsOneWidget);
    expect(find.text('Policy Rate (Repo)'), findsOneWidget);
    expect(find.text('Point-to-Point Inflation'), findsOneWidget);
    expect(find.text('-0.45% YoY'), findsWidgets);
    expect(find.text('91-Day T-Bill Yield'), findsNothing);
    expect(find.text('10.00%'), findsWidgets);
    expect(find.text('+0.50%'), findsWidgets);
    expect(find.text('↑'), findsWidgets);

    await tester.scrollUntilVisible(
      find.text('USD/BDT Interbank'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('৳120.00'), findsWidgets);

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

    await tester.scrollUntilVisible(
      find.text('Policy Rate (Repo)'),
      180,
      scrollable: find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ).first,
    );
    await tester.ensureVisible(find.text('Policy Rate (Repo)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Policy Rate (Repo)'));
    await tester.pumpAndSettle();

    expect(
      find.text('সাধারণ মানুষের জন্য (Everyday Impact)'),
      findsOneWidget,
    );
    expect(find.text('অর্থনীতিবিদ ও ব্যাংকার বিশ্লেষণ'), findsOneWidget);
    expect(find.text('6M Low'), findsOneWidget);
    expect(find.text('6M High'), findsOneWidget);

    // Toggle insight language to English
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text('Everyday Citizen Impact'), findsOneWidget);
    expect(find.text('Economist & Banker View'), findsOneWidget);

    // Tapping a chart data point pins it cleanly even after finger release
    final chartCenter = tester.getCenter(find.byType(LineChart).last);
    await tester.tapAt(Offset(chartCenter.dx - 40, chartCenter.dy));
    await tester.pumpAndSettle();
    expect(find.textContaining('Pinned '), findsOneWidget);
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

    await tester.tap(find.byType(CupertinoSwitch).first);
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
      expect(find.text('CIRCULAR NO.'), findsNothing);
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

  testWidgets('More tab opens BookmarksScreen without Deadlines or Clear Cache', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: BankingPulseApp()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();

    expect(find.text('Bookmarks'), findsOneWidget);
    expect(find.text('Deadlines'), findsNothing);
    expect(find.text('Clear Cache'), findsNothing);
    expect(find.text('Storage Used'), findsNothing);

    await tester.tap(find.text('Bookmarks'));
    await tester.pumpAndSettle();

    expect(find.text('Circulars'), findsWidgets);
    expect(find.text('BRPD Circular No. 14'), findsOneWidget);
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

      // Bangla is the default active language
      expect(find.text('সারসংক্ষেপ'), findsOneWidget);
      expect(find.text('মূল বিষয়সমূহ'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('প্রভাবিত পক্ষ'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('প্রভাবিত পক্ষ'), findsOneWidget);

      await tester.tap(find.text('English'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      expect(find.text('EXECUTIVE SUMMARY'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('KEY TAKEAWAYS'),
        180,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('KEY TAKEAWAYS'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('PRACTICAL IMPACT ON BANKS & BRANCHES'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('PRACTICAL IMPACT ON BANKS & BRANCHES'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('WHO IT AFFECTS'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('WHO IT AFFECTS'), findsOneWidget);
      expect(find.text('Scheduled Banks'), findsOneWidget);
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

    expect(metrics.length, 8);
    expect(metrics.any((m) => m.id == 'inflation_p2p'), isTrue);
    expect(metrics.any((m) => m.id == 'tbill_91d_yield'), isFalse);
    expect(circulars.length, 16);
    expect(articles.length, 7);
    expect(sync.canSync, isFalse);
  });

  testWidgets(
    'Open PDF launches in-app PdfViewerScreen and NewsReaderScreen shows WebView toggle for sourceUrl',
    (WidgetTester tester) async {
      await tester.pumpWidget(const ProviderScope(child: BankingPulseApp()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Circulars'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('BRPD Circular No. 14').first);
      await tester.pumpAndSettle();

      // Before PDF load, Document Length row is hidden completely (never a fake page count)
      expect(find.text('Document Length'), findsNothing);
      expect(find.textContaining('6 pages (PDF)'), findsNothing);

      await tester.tap(find.text('Open PDF'));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();

      expect(find.byTooltip('Reading Mode (Dark Invert)'), findsOneWidget);
      expect(find.byTooltip('Search inside PDF'), findsOneWidget);
      expect(find.text('22 Dec 2026'), findsWidgets);
      expect(find.textContaining('Page 1 of'), findsNothing);
      expect(find.text('Page 1'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(PdfViewerScreen),
          matching: find.text('AI Summary'),
        ),
        findsOneWidget,
      );

      // Pop PdfViewerScreen cleanly before mounting NewsReaderScreen so SfPdfViewer disposes.
      Navigator.of(tester.element(find.byType(PdfViewerScreen))).pop();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      final snippetArticle = NewsArticleModel(
        id: 'bn_snippet_1',
        category: NewsCategory.monetaryPolicy,
        headline: 'বাংলাদেশ ব্যাংকের নতুন মুদ্রানীতি ঘোষণা',
        excerpt: 'নীতি সুদহার অপরিবর্তিত রাখা হয়েছে।',
        source: 'প্রথম আলো',
        author: 'ডেস্ক রিপোর্ট',
        publishedAt: DateTime(2026, 12, 24),
        publishTimeLabel: 'Just now',
        readTimeMinutes: 2,
        bodyParagraphs: const ['নীতি সুদহার অপরিবর্তিত রাখা হয়েছে।'],
        keyTakeaways: const ['রেপো রেট ১০.০০%'],
        relatedCircularId: 'brpd_14_2026',
        keywords: const ['Repo'],
        sourceUrl: 'https://www.prothomalo.com/business/bank/sample',
      );

      await tester.pumpWidget(
        ProviderScope(
          child: CupertinoApp(
            home: NewsReaderScreen(article: snippetArticle),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('In-App Reader'), findsOneWidget);
      expect(find.text('Source WebView'), findsOneWidget);
      expect(find.text('Read full source article in-app'), findsOneWidget);
    },
  );

  testWidgets(
    'Superseded circular displays Obsolete banner linking to active replacement and News shows Refresh button',
    (WidgetTester tester) async {
      await tester.pumpWidget(const ProviderScope(child: BankingPulseApp()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('News'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Refresh News'), findsOneWidget);

      await tester.tap(find.text('Circulars'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('BRPD Circular No. 05'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Superseded · Obsolete'), findsWidgets);

      await tester.tap(find.text('BRPD Circular No. 05').first);
      await tester.pumpAndSettle();

      expect(find.text('OBSOLETE / SUPERSEDED CIRCULAR'), findsOneWidget);
      expect(find.text('Replaced by BRPD Circular No. 14 (2026)'), findsOneWidget);
      await tester.tap(find.text('Replaced by BRPD Circular No. 14 (2026)'));
      await tester.pumpAndSettle();
      expect(find.text('BRPD Circular No. 14'), findsWidgets);
    },
  );

  test('NotificationPreferences matchesCircular respects toggle, departments, and keywords',
      () {
    final brpdCircular = MockCircularsData.circulars.firstWhere(
      (c) => c.department == BbDepartment.brpd,
    );
    final feidCircular = MockCircularsData.circulars.firstWhere(
      (c) => c.department == BbDepartment.feid,
    );

    const defaultPrefs = NotificationPreferences();
    expect(defaultPrefs.alertsEnabled, isTrue);
    expect(defaultPrefs.isAllDepartments, isTrue);
    expect(defaultPrefs.matchesCircular(brpdCircular), isTrue);
    expect(defaultPrefs.matchesCircular(feidCircular), isTrue);

    const disabledPrefs = NotificationPreferences(alertsEnabled: false);
    expect(disabledPrefs.matchesCircular(brpdCircular), isFalse);

    const deptFiltered = NotificationPreferences(
      selectedDepartments: {BbDepartment.feid},
    );
    expect(deptFiltered.matchesCircular(brpdCircular), isFalse);
    expect(deptFiltered.matchesCircular(feidCircular), isTrue);

    const kwFiltered = NotificationPreferences(
      keywords: ['Single Borrower'],
    );
    expect(
      kwFiltered.matchesCircular(
        MockCircularsData.circulars
            .firstWhere((c) => c.id == 'brpd_single_borrower_master'),
      ),
      isTrue,
    );
    expect(kwFiltered.matchesCircular(feidCircular), isFalse);
  });

  testWidgets(
    'Circulars tab supports Master Circulars switcher, Refresh button, and Settings notification controls',
    (WidgetTester tester) async {
      await tester.pumpWidget(const ProviderScope(child: BankingPulseApp()));
      await tester.pumpAndSettle();

      // Dashboard Market Pulse strip renders daily movers
      expect(find.textContaining('Call Money'), findsWidgets);

      // Open Settings and inspect Circular Alerts & Watchlist
      await tester.tap(find.byIcon(CupertinoIcons.gear_alt).first);
      await tester.pumpAndSettle();

      expect(find.text('CIRCULAR ALERTS & WATCHLIST'), findsOneWidget);
      expect(find.text('Circular Alerts'), findsOneWidget);
      expect(find.text('Send Test Alert'), findsOneWidget);

      await tester.tap(find.byIcon(CupertinoIcons.xmark).first);
      await tester.pumpAndSettle();

      // Navigate to Circulars tab
      await tester.tap(find.text('Circulars'));
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('Refresh Circulars'), findsOneWidget);
      expect(find.text('All Circulars'), findsOneWidget);
      expect(find.text('Master Circulars'), findsOneWidget);

      // Switch to Master Circulars
      await tester.tap(find.text('Master Circulars'));
      await tester.pumpAndSettle();

      expect(find.text('CORE MASTER GUIDELINES'), findsOneWidget);
      expect(
        find.text('Loan Classification & Provisioning'),
        findsOneWidget,
      );
      expect(
        find.text('Guidelines for Foreign Exchange (GFET)'),
        findsOneWidget,
      );

      // Trigger manual Refresh in Circulars header
      await tester.tap(find.bySemanticsLabel('Refresh Circulars'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.textContaining('Already up to date'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Dashboard renders AI PULSE ticker, cross-rates, and Policy & Sector segmented widgets',
    (WidgetTester tester) async {
      await tester.pumpWidget(const ProviderScope(child: BankingPulseApp()));
      await tester.pumpAndSettle();

      // Top AI ticker bar & 3-segment 2-line switcher
      expect(find.text('AI PULSE'), findsOneWidget);
      expect(find.text('Market\nPulse'), findsOneWidget);
      expect(find.text('Monetary\n& Fiscal'), findsOneWidget);
      expect(find.text('Policy &\nSector'), findsOneWidget);
      expect(find.text('EUR/BDT'), findsOneWidget);
      expect(find.text('GBP/BDT'), findsOneWidget);
      expect(find.text('SAR/BDT'), findsOneWidget);
      expect(find.text('AED/BDT'), findsOneWidget);
      expect(find.text('Deadlines'), findsNothing);

      // Switch to Policy & Sector view
      await tester.tap(find.text('Policy &\nSector'));
      await tester.pumpAndSettle();

      expect(find.text('INTEREST RATE CORRIDOR'), findsOneWidget);
      expect(find.text('SDF (Floor)'), findsOneWidget);
      expect(find.text('SLF (Ceiling)'), findsOneWidget);
      expect(find.text('MPS TARGET VS. ACTUAL'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('SECTOR LIQUIDITY & ADR SNAPSHOT'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('SECTOR LIQUIDITY & ADR SNAPSHOT'), findsOneWidget);
      expect(find.text('Excess Liquidity'), findsOneWidget);
      expect(find.text('Advance-Deposit (ADR)'), findsOneWidget);
    },
  );

  test('DashboardTickerService generates fallback highlights safely', () {
    final items = DashboardTickerService.buildFallbackHighlights(
      metrics: MockDashboardData.metrics,
      circulars: MockCircularsData.circulars,
      news: MockNewsData.articles,
    );
    expect(items.length, greaterThanOrEqualTo(6));
    expect(items.any((t) => t.contains('10.00%')), isTrue);
  });

  testWidgets(
    'News tab supports All/Bangla/EN switcher, category chips, and High Impact badge',
    (WidgetTester tester) async {
      await tester.pumpWidget(const ProviderScope(child: BankingPulseApp()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('News'));
      await tester.pumpAndSettle();

      expect(find.text('High Impact'), findsWidgets);
      expect(find.text('Central Bank'), findsOneWidget);
      expect(find.text('Forex & LC'), findsOneWidget);
      expect(find.text('বাংলা'), findsOneWidget);
      expect(find.text('EN'), findsOneWidget);

      // Filter by Bangla news
      await tester.tap(find.text('বাংলা'));
      await tester.pumpAndSettle();
      expect(
        find.text('রেমিট্যান্স ও রিজার্ভ বৃদ্ধিতে আন্তঃব্যাংক ডলার বাজারে স্বস্তি ফিরেছে'),
        findsOneWidget,
      );

      // Switch back to EN and filter by Forex & LC chip
      await tester.tap(find.text('EN'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Forex & LC'));
      await tester.pumpAndSettle();
      expect(
        find.text('Remittance Momentum & Updated LC Margins Ease AD Branch Settlement Queues'),
        findsOneWidget,
      );
    },
  );

  testWidgets('Settings Advanced / Storage section holds Offline PDF Storage',
      (WidgetTester tester) async {
    PackageInfo.setMockInitialValues(
      appName: 'BB Pulse',
      packageName: 'com.khaledmasud.bbpulse',
      version: '1.0.2',
      buildNumber: '3',
      buildSignature: '',
    );

    await tester.pumpWidget(const ProviderScope(child: BankingPulseApp()));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(CupertinoIcons.gear_alt).first);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('ADVANCED / STORAGE'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('ADVANCED / STORAGE'), findsOneWidget);
    expect(find.text('Offline PDF Storage'), findsOneWidget);
    expect(find.text('Clear Cache'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('BB Pulse · v1.0.2 (Build 3)'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('BB Pulse · v1.0.2 (Build 3)'), findsOneWidget);
  });

  test('NewsRepository strips Google News escaped HTML tags and filters non-banking noise',
      () {
    const sampleXml = '''
<rss version="2.0"><channel>
  <item>
    <title>Bangladesh Bank holds Repo Rate at 10% to tame inflation - The Daily Star</title>
    <link>https://news.google.com/rss/articles/CBMiTest1</link>
    <description>&lt;a href="https://news.google.com/rss/articles/CBMiTest1" target="_blank"&gt;Bangladesh Bank holds Repo Rate at 10%&lt;/a&gt;&amp;nbsp;&lt;font color="#6f6f6f"&gt;The Daily Star&lt;/font&gt;</description>
    <source>The Daily Star</source>
  </item>
  <item>
    <title>ডিসেম্বর ঘিরে নাশকতার সমাধান কোন পথে? - Sample Portal</title>
    <link>https://news.google.com/rss/articles/CBMiTest2</link>
    <description>&lt;a href="https://news.google.com/rss/articles/CBMiTest2"&gt;রাজনৈতিক আলোচনা&lt;/a&gt;</description>
    <source>Sample Portal</source>
  </item>
</channel></rss>
''';

    final items = NewsRepository().parseRssFeedXml(
      sampleXml,
      sourceName: 'Google News',
      filterKeywords: true,
    );

    expect(items.length, 1);
    final item = items.first;
    expect(item.headline, 'Bangladesh Bank holds Repo Rate at 10% to tame inflation');
    expect(item.excerpt.contains('<a'), isFalse);
    expect(item.excerpt.contains('<font'), isFalse);
    expect(item.keyTakeaways.first.contains('<a'), isFalse);
    expect(item.contentMarkdown!.contains('href='), isFalse);
  });

  test('OfflineCacheNotifier persists verified PDF page counts across restarts',
      () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await container.read(offlineCacheProvider.notifier).load();
    await container
        .read(offlineCacheProvider.notifier)
        .recordVerifiedPageCount('brpd_14_2026', 1);

    expect(
      container
          .read(offlineCacheProvider)
          .verifiedPageCountFor('brpd_14_2026'),
      1,
    );

    final reloaded = ProviderContainer();
    addTearDown(reloaded.dispose);
    await reloaded.read(offlineCacheProvider.notifier).load();
    expect(
      reloaded
          .read(offlineCacheProvider)
          .verifiedPageCountFor('brpd_14_2026'),
      1,
    );
  });

  test('OfflineCacheService encodes BB PDF spaces cleanly and all fallback circulars use bb.org.bd',
      () {
    expect(
      OfflineCacheService.sanitizePdfUrl(
        'https://www.bb.org.bd/mediaroom/circulars/brpd/BRPD Circular No 1.pdf',
      ),
      'https://www.bb.org.bd/mediaroom/circulars/brpd/BRPD%20Circular%20No%201.pdf',
    );
    expect(
      OfflineCacheService.sanitizePdfUrl(
        'https://www.bb.org.bd/mediaroom/circulars/brpd/BRPD%20Circular%20No%201.pdf',
      ),
      'https://www.bb.org.bd/mediaroom/circulars/brpd/BRPD%20Circular%20No%201.pdf',
    );
    expect(
      MockCircularsData.circulars.every(
        (c) => c.pdfUrl != null && c.pdfUrl!.startsWith('https://www.bb.org.bd/'),
      ),
      isTrue,
    );
  });

  test('Repositories return accurate server-style paginated slices and counts',
      () async {
    final p1 = await CircularsRepository().fetchCircularsPage(
      page: 1,
      pageSize: 5,
    );
    final p2 = await CircularsRepository().fetchCircularsPage(
      page: 2,
      pageSize: 5,
    );
    expect(p1.totalCount, 16);
    expect(p1.totalPages, 4);
    expect(p1.items.length, 5);
    expect(p2.items.length, 5);
    expect(p1.items.first.id, isNot(p2.items.first.id));

    final newsP1 = await NewsRepository().fetchArticlesPage(
      page: 1,
      pageSize: 50,
    );
    expect(newsP1.totalCount, 7);
    expect(newsP1.totalPages, 1);
    expect(newsP1.items.length, 7);
  });

  testWidgets(
    'Circulars and News tabs render 50/100/200 page size selector and floating pagination bar',
    (WidgetTester tester) async {
      await tester.pumpWidget(const ProviderScope(child: BankingPulseApp()));
      await tester.pumpAndSettle();

      // Circulars tab
      await tester.tap(find.text('Circulars'));
      await tester.pumpAndSettle();

      expect(find.text('50'), findsOneWidget);
      expect(find.text('100'), findsOneWidget);
      expect(find.text('200'), findsOneWidget);
      expect(find.text('Prev'), findsOneWidget);
      expect(find.text('Page 1 of 1'), findsOneWidget);
      expect(find.text('Next'), findsOneWidget);

      await tester.tap(find.text('100'));
      await tester.pumpAndSettle();

      // News tab
      await tester.tap(find.text('News'));
      await tester.pumpAndSettle();

      expect(find.text('50'), findsOneWidget);
      expect(find.text('100'), findsOneWidget);
      expect(find.text('200'), findsOneWidget);
      expect(find.text('Page 1 of 1'), findsOneWidget);
    },
  );

  test(
    'WebViewAdBlocker blocks ad/tracker domains while allowing main article and news.google.com',
    () {
      const blockedSamples = [
        'https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js',
        'https://googleads.g.doubleclick.net/pagead/ads',
        'https://www.googleadservices.com/pagead/conversion.js',
        'https://adservice.google.com.bd/adsid/integrator.js',
        'https://cdn.taboola.com/libtrc/impl.js',
        'https://widgets.outbrain.com/outbrain.js',
        'https://ib.adnxs.com/ut/v3',
        'https://static.criteo.net/js/ld/publishertag.js',
        'https://ads.pubmatic.com/AdServer/js/pwt.js',
        'https://fastlane.rubiconproject.com/a/api/fastlane.json',
        'https://c1.popads.net/pop.js',
        'https://jsc.mgid.com/m/g/mgid.js',
        'https://connect.facebook.net/tr?id=12345&ev=PageView',
        'https://analytics.google.com/g/collect',
      ];

      for (final url in blockedSamples) {
        expect(
          WebViewAdBlocker.shouldBlockRequest(
            url,
            articleHost: 'www.tbsnews.net',
          ),
          isTrue,
          reason: 'Expected $url to be blocked',
        );
      }

      expect(
        WebViewAdBlocker.shouldBlockRequest(
          'https://www.tbsnews.net/economy/banking/bb-policy-update-123',
          articleHost: 'www.tbsnews.net',
        ),
        isFalse,
      );
      expect(
        WebViewAdBlocker.shouldBlockRequest(
          'https://news.google.com/rss/articles/CBMi...',
          articleHost: 'www.tbsnews.net',
        ),
        isFalse,
      );
      expect(WebViewAdBlocker.cosmeticAdBlockScript, contains('.adsbygoogle'));
      expect(
        WebViewAdBlocker.cosmeticAdBlockScript,
        contains('MutationObserver'),
      );
    },
  );

  testWidgets(
    'Settings sheet defaults Block Ads in News WebView to ON and persists toggle',
    (WidgetTester tester) async {
      await tester.pumpWidget(const ProviderScope(child: BankingPulseApp()));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(CupertinoIcons.gear).first);
      await tester.pumpAndSettle();

      expect(find.text('Block Ads in News WebView'), findsOneWidget);

      final container = ProviderScope.containerOf(
        tester.element(find.text('Block Ads in News WebView')),
      );
      expect(container.read(appSettingsProvider).blockWebViewAds, isTrue);

      await container
          .read(appSettingsProvider.notifier)
          .setWebViewAdBlocker(enabled: false);
      await tester.pumpAndSettle();

      expect(container.read(appSettingsProvider).blockWebViewAds, isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('webview_ad_blocker_enabled_v1'), isFalse);
    },
  );

  test(
    'Unified search tokenizer normalizes spaced abbreviations and filters Google News placeholder icons',
    () {
      expect(
        SearchQueryHelper.tokenize('master cm sme'),
        equals(['master', 'cmsme']),
      );
      expect(
        SearchQueryHelper.tokenize('  BRPD, 14 (2026)  '),
        equals(['brpd', '14', '2026']),
      );

      expect(
        NewsRepository.isPlaceholderImageUrl(
          'https://lh3.googleusercontent.com/J6_coFbogxhRI9iM864NL_liGXvsQp2AupsKei7z0cNNfDvGUmWUy20nuUhkREQyrpY4bEeIBuc=w300-rw',
        ),
        isTrue,
      );
      expect(
        NewsRepository.isPlaceholderImageUrl(
          'https://news.google.com/images/branding/product/2x/news_96dp.png',
        ),
        isTrue,
      );
      expect(
        NewsRepository.isPlaceholderImageUrl(
          'https://www.tbsnews.net/sites/default/files/styles/big_2/public/images/2026/12/bb_building.jpg',
        ),
        isFalse,
      );
    },
  );

  test(
    'MailtoLauncher builds encoded feedback URI and CircularsRepository parses live BB HTML',
    () {
      final uri = MailtoLauncher.buildFeedbackUri(
        message: 'Add dark chart tooltips',
      );
      expect(uri.scheme, 'mailto');
      expect(uri.path, 'khaled.masud.bb@gmail.com');
      expect(uri.toString(), contains('BB%20Pulse%20App'));
      expect(uri.toString(), contains('Add%20dark%20chart%20tooltips'));

      const sampleBbHtml = '''
      <table>
        <tr>
          <td>31/12/2026</td>
          <td>BRPD Circular No. 18: Revised Liquidity Support Window for Scheduled Banks</td>
          <td><a href="/mediaroom/circulars/brpd/dec312026brpdl18.pdf">Download</a></td>
        </tr>
        <tr>
          <td>31/12/2026</td>
          <td>Download</td>
          <td><a href="/mediaroom/circulars/brpd/bad.pdf">PDF</a></td>
        </tr>
      </table>
      ''';
      final parsed = CircularsRepository().parseLiveBbCircularsHtml(sampleBbHtml);
      expect(parsed.length, 1);
      expect(parsed.first.circularNumber, 'BRPD Circular No. 18 (2026)');
      expect(
        parsed.first.title,
        'Revised Liquidity Support Window for Scheduled Banks',
      );
      expect(
        parsed.first.pdfUrl,
        'https://www.bb.org.bd/mediaroom/circulars/brpd/dec312026brpdl18.pdf',
      );
    },
  );

  testWidgets(
    'Saved tab shows About Creator & Feedback Box, Detail hides Offline Ready, and MainShell supports PageView swipe',
    (WidgetTester tester) async {
      await tester.pumpWidget(const ProviderScope(child: BankingPulseApp()));
      await tester.pumpAndSettle();

      // Swipeable PageView synced with bottom nav bar
      expect(find.byType(PageView), findsOneWidget);
      await tester.fling(
        find.byType(PageView),
        const Offset(-350, 0),
        1000,
      );
      await tester.pumpAndSettle();

      // We are now on Circulars tab -> open a circular detail screen
      await tester.tap(find.text('BRPD Circular No. 14').first);
      await tester.pumpAndSettle();
      expect(find.text('Offline Ready'), findsNothing);
      expect(find.text('Save PDF for Offline'), findsNothing);
      expect(find.text('No fixed deadline'), findsNothing);
      expect(find.text('সারসংক্ষেপ ও মূল নির্দেশনা'), findsOneWidget);

      await tester.tap(find.byIcon(CupertinoIcons.back));
      await tester.pumpAndSettle();

      // Tap More tab and scroll to Creator & Feedback cards
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();

      final savedScrollable = find
          .descendant(
            of: find.byType(SavedScreen),
            matching: find.byType(Scrollable),
          )
          .first;

      // Creator Profile Card is immediately visible at the top of More tab
      expect(find.byType(Image), findsWidgets);
      expect(find.text('CREATOR & DEVELOPER'), findsOneWidget);
      expect(find.text('Md. Khaled Masud'), findsOneWidget);
      expect(find.text('Assistant Director'), findsOneWidget);
      expect(find.text('Bangladesh Bank'), findsOneWidget);

      final creatorTop = tester.getTopLeft(find.text('CREATOR & DEVELOPER')).dy;
      final bookmarksTop = tester.getTopLeft(find.text('Bookmarks')).dy;
      expect(creatorTop, lessThan(bookmarksTop));

      expect(find.text('Share App with Colleagues'), findsOneWidget);
      await tester.tap(find.text('Bank Holiday Calendar'));
      await tester.pumpAndSettle();

      expect(find.text('NEXT UPCOMING HOLIDAY'), findsOneWidget);
      expect(find.text('Upcoming'), findsOneWidget);
      expect(find.text('Previous'), findsOneWidget);
      expect(find.text('National'), findsOneWidget);
      expect(find.text('Religious'), findsOneWidget);
      expect(find.text('Long Weekend!'), findsWidgets);
      expect(find.text('Moon Sighting'), findsWidgets);

      final holidayScrollable = find
          .descendant(
            of: find.byType(BankHolidayScreen),
            matching: find.byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            ),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('* Marked holidays are subject to moon sighting.'),
        250,
        scrollable: holidayScrollable,
      );
      expect(
        find.text('* Marked holidays are subject to moon sighting.'),
        findsOneWidget,
      );

      // Scroll back up to filter chips and switch to Previous tab
      await tester.scrollUntilVisible(
        find.text('Previous'),
        -250,
        scrollable: holidayScrollable,
      );
      await tester.tap(find.text('Previous'));
      await tester.pumpAndSettle();
      expect(find.text('Christmas Day'), findsOneWidget);
      await tester.tap(find.byIcon(CupertinoIcons.back));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('OFFICIAL PORTALS'),
        300,
        scrollable: savedScrollable,
      );
      expect(find.text('Bangladesh Bank Website'), findsOneWidget);
      expect(find.text('CIB Online Portal'), findsOneWidget);
      expect(find.text('Online Foreign Exchange (FX)'), findsOneWidget);
      expect(find.text('Daily Rate of Exchange'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('SUGGESTION / COMPLAINT BOX'),
        300,
        scrollable: savedScrollable,
      );
      expect(find.text('Private'), findsOneWidget);
      expect(find.text('Suggestion'), findsOneWidget);
      expect(find.text('Bug Report'), findsOneWidget);
      expect(find.text('Missing Circular'), findsOneWidget);
      expect(find.text('Submit Feedback'), findsOneWidget);
      expect(find.text('Copy Email'), findsOneWidget);
      expect(find.text('khaled.masud.bb@gmail.com'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.textContaining('Data Source: bb.org.bd'),
        300,
        scrollable: savedScrollable,
      );
      expect(find.textContaining('Data Source: bb.org.bd'), findsOneWidget);
    },
  );

  testWidgets(
    'Monetary & Fiscal tab renders 100% Bangla BB MPS, MoF YoY dashboards & comparison tables without English toggle',
    (WidgetTester tester) async {
      await tester.pumpWidget(const ProviderScope(child: BankingPulseApp()));
      await tester.pumpAndSettle();

      // Switch to Monetary & Fiscal main tab
      await tester.tap(find.text('Monetary\n& Fiscal'));
      await tester.pumpAndSettle();

      expect(find.text('বাংলাদেশ ব্যাংক মুদ্রানীতি (MPS)'), findsOneWidget);
      expect(find.text('Monetary Policy (BB)'), findsOneWidget);
      expect(find.text('Fiscal Policy (MoF)'), findsOneWidget);
      expect(find.text('H1 FY27'), findsOneWidget);
      expect(find.text('CRR'), findsOneWidget);
      expect(find.text('SLR'), findsOneWidget);
      expect(find.text('Bank Rate'), findsOneWidget);
      expect(find.text('English'), findsNothing);

      // Tap corridor card -> opens 100% Bangla dual-audience insight sheet
      await tester.tap(find.text('সুদহার করিডোর (SDF — Repo — SLF)'));
      await tester.pumpAndSettle();
      expect(find.text('সাধারণ মানুষের জন্য'), findsOneWidget);
      expect(
        find.text('অর্থনীতিবিদ ও ব্যাংকারদের বিশ্লেষণ'),
        findsOneWidget,
      );
      expect(find.text('English'), findsNothing);
      await tester.tap(find.byIcon(CupertinoIcons.xmark));
      await tester.pumpAndSettle();

      // Open MPS Cycle dropdown and verify prior cycles exist
      await tester.tap(find.text('H1 FY27'));
      await tester.pumpAndSettle();
      expect(find.textContaining('H2 FY26'), findsOneWidget);
      expect(find.textContaining('H1 FY26'), findsOneWidget);
      await tester.tap(find.textContaining('H2 FY26'));
      await tester.pumpAndSettle();
      expect(find.text('H2 FY26'), findsOneWidget);

      // Switch inner sub-toggle to Fiscal Policy (MoF)
      await tester.tap(find.text('Fiscal Policy (MoF)'));
      await tester.pumpAndSettle();

      expect(find.text('জাতীয় বাজেট · অর্থ মন্ত্রণালয় (MoF)'), findsOneWidget);
      expect(find.text('FY 2026–27'), findsOneWidget);
      expect(find.text('আয় বনাম ব্যয় তুলনা (FY 2026–27)'), findsOneWidget);
      expect(find.text('খাতভিত্তিক বরাদ্দ (শীর্ষ খাতসমূহ)'), findsOneWidget);
      expect(find.text('ঘাটতি ও ব্যাংক ঋণ তুলনা (YoY)'), findsOneWidget);
      expect(
        find.text('করমুক্ত সীমা ও ব্যাংক আবগারি শুল্ক টেবিল'),
        findsOneWidget,
      );
      expect(find.text('English'), findsNothing);

      await tester.tap(find.text('FY 2026–27'));
      await tester.pumpAndSettle();
      expect(find.text('FY 2025–26 (জুলাই ২০২৫ – জুন ২০২৬)'), findsOneWidget);
    },
  );

  testWidgets(
    'Tapping Policy Rate card opens Dual-Audience Citizen + Banker insight sheet',
    (WidgetTester tester) async {
      await tester.pumpWidget(const ProviderScope(child: BankingPulseApp()));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Policy Rate (Repo)'),
        180,
        scrollable: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ).first,
      );
      await tester.ensureVisible(find.text('Policy Rate (Repo)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Policy Rate (Repo)'));
      await tester.pumpAndSettle();

      expect(
        find.text('সাধারণ মানুষের জন্য (Everyday Impact)'),
        findsOneWidget,
      );
      expect(find.text('অর্থনীতিবিদ ও ব্যাংকার বিশ্লেষণ'), findsOneWidget);

      // Toggle insight sheet language to English
      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();
      expect(find.text('Everyday Citizen Impact'), findsOneWidget);
      expect(find.text('Economist & Banker View'), findsOneWidget);
    },
  );

  test(
    'PolicyRepository falls back cleanly to seeded Monetary & Fiscal data offline',
    () async {
      final repo = PolicyRepository();
      final mps = await repo.fetchMonetaryStatements();
      final budgets = await repo.fetchFiscalBudgets();

      expect(mps.length, 3);
      expect(mps.first.cycleKey, 'h1_fy27');
      expect(mps.first.targets.length, 6);
      expect(mps.first.directives.length, 4);
      for (final statement in mps) {
        expect(statement.pdfUrl, contains('supabase.co/storage/v1/object/public/policy_pdfs/'));
        expect(statement.pdfUrl, isNot(contains('bb.org.bd')));
      }

      expect(budgets.length, 2);
      expect(budgets.first.fyKey, 'fy_2026_27');
      expect(budgets.first.highlights.length, 5);
    },
  );

  test(
    'OfflineCacheService classifies Connection reset / Handshake / WAF errors for fallback',
    () {
      expect(
        OfflineCacheService.isConnectionOrWafFailure(
          'ClientException: Connection reset by peer, uri=https://www.bb.org.bd/...',
        ),
        isTrue,
      );
      expect(
        OfflineCacheService.isConnectionOrWafFailure(
          'TLS HandshakeException: Connection terminated during handshake',
        ),
        isTrue,
      );
      expect(
        OfflineCacheService.isConnectionOrWafFailure('HTTP 403 Forbidden'),
        isTrue,
      );
      expect(
        OfflineCacheService.isConnectionOrWafFailure('SocketException: Failed host lookup'),
        isFalse,
      );
    },
  );
}
