import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/ai_summary/models/ai_summary_model.dart';
import '../../features/circulars/data/mock_circulars_data.dart';
import '../../features/circulars/models/circular_model.dart';
import '../services/offline_cache_service.dart';
import '../services/supabase_config.dart';
import '../widgets/highlighted_text.dart';
import '../widgets/ios_pagination_widgets.dart';
import 'news_repository.dart';

/// Fetches Bangladesh Bank circulars, live `bb.org.bd` updates on refresh,
/// amendment timelines, and cached Gemini AI summaries from Supabase.
class CircularsRepository {
  CircularsRepository({SupabaseClient? client, http.Client? httpClient})
      : _overrideClient = client,
        _httpClient = httpClient ?? http.Client();

  final SupabaseClient? _overrideClient;
  final http.Client _httpClient;

  static const String _bbCircularsUrl =
      'https://www.bb.org.bd/en/index.php/mediaroom/circular';
  static const Set<String> _junkTitles = {
    '',
    'download',
    'pdf',
    'view',
    'english',
    'bangla',
    'bengali',
    'click here',
    'not available',
    'n/a',
    '-',
  };

  SupabaseClient? get _client => _overrideClient ?? SupabaseConfig.clientOrNull;

  /// Fetches a paginated slice of circulars directly via Supabase `.range(from, to)`
  /// with `CountOption.exact`, falling back cleanly to local mock slices.
  Future<PaginatedResult<CircularModel>> fetchCircularsPage({
    int page = 1,
    int pageSize = 50,
    BbDepartment? department,
    bool masterOnly = false,
  }) async {
    final safePage = page < 1 ? 1 : page;
    final from = (safePage - 1) * pageSize;
    final to = from + pageSize - 1;
    final client = _client;

    if (client == null) {
      return _localPaginatedSlice(
        page: safePage,
        pageSize: pageSize,
        department: department,
        masterOnly: masterOnly,
      );
    }

    try {
      var query = client
          .from('circulars')
          .select()
          .neq('title', 'Download');
      if (department != null) {
        query = query.eq('department', department.code);
      }
      if (masterOnly) {
        query = query.eq('is_master', true);
      }

      final res = await query
          .order('issue_date', ascending: false)
          .range(from, to)
          .count(CountOption.exact);

      final rows = res.data;
      final totalCount = res.count;

      if (rows.isEmpty && safePage == 1) {
        return _localPaginatedSlice(
          page: safePage,
          pageSize: pageSize,
          department: department,
          masterOnly: masterOnly,
        );
      }

      final mapped = rows
          .map((raw) => _mapCircularRow(Map<String, dynamic>.from(raw), const []))
          .where((c) => c.title.trim().toLowerCase() != 'download')
          .toList(growable: false);

      return PaginatedResult<CircularModel>(
        items: mapped,
        totalCount: totalCount > 0 ? totalCount : mapped.length,
        page: safePage,
        pageSize: pageSize,
      );
    } catch (_) {
      return _localPaginatedSlice(
        page: safePage,
        pageSize: pageSize,
        department: department,
        masterOnly: masterOnly,
      );
    }
  }

  PaginatedResult<CircularModel> _localPaginatedSlice({
    required int page,
    required int pageSize,
    BbDepartment? department,
    required bool masterOnly,
  }) {
    final filtered = MockCircularsData.circulars.where((c) {
      if (department != null && c.department != department) return false;
      if (masterOnly && !c.isMaster) return false;
      return true;
    }).toList(growable: false)
      ..sort((a, b) => b.issueDate.compareTo(a.issueDate));

    final total = filtered.length;
    final from = ((page - 1) * pageSize).clamp(0, total);
    final to = (from + pageSize).clamp(0, total);

    return PaginatedResult<CircularModel>(
      items: filtered.sublist(from, to),
      totalCount: total,
      page: page,
      pageSize: pageSize,
    );
  }

  /// Fetches the first ~40 newest rows directly from `bb.org.bd` circular listing
  /// so freshly published circulars appear immediately before GitHub Actions syncs.
  Future<List<CircularModel>> fetchLiveBbRecentCirculars({
    int maxItems = 40,
  }) async {
    try {
      final resp = await _httpClient.get(
        Uri.parse(_bbCircularsUrl),
        headers: const {
          'User-Agent':
              'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 Chrome/128.0.0.0 Mobile Safari/537.36',
          'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        },
      ).timeout(const Duration(seconds: 12));

      if (resp.statusCode != 200 || resp.body.isEmpty) {
        return const [];
      }
      return parseLiveBbCircularsHtml(resp.body, maxItems: maxItems);
    } catch (_) {
      return const [];
    }
  }

  /// Parses the top rows of Bangladesh Bank's `mediaroom/circular` HTML table.
  List<CircularModel> parseLiveBbCircularsHtml(
    String html, {
    int maxItems = 40,
  }) {
    final rowMatches = RegExp(
      r'<tr\b[^>]*>([\s\S]*?)</tr>',
      caseSensitive: false,
    ).allMatches(html);

    final results = <CircularModel>[];
    final seenUrls = <String>{};

    for (final rowMatch in rowMatches) {
      final rowHtml = rowMatch.group(1) ?? '';
      final tds = RegExp(
        r'<td\b[^>]*>([\s\S]*?)</td>',
        caseSensitive: false,
      ).allMatches(rowHtml).map((m) => m.group(1) ?? '').toList(growable: false);

      if (tds.length < 2) continue;

      final pdfMatch = RegExp(
        r'''href\s*=\s*["']([^"']*\.pdf(?:\?[^"']*)?)["']''',
        caseSensitive: false,
      ).firstMatch(tds.length > 2 ? tds.sublist(2).join(' ') : rowHtml);
      if (pdfMatch == null) continue;

      final rawHref = pdfMatch.group(1)!.trim();
      final resolvedUrl = rawHref.startsWith('http')
          ? OfflineCacheService.sanitizePdfUrl(rawHref)
          : OfflineCacheService.sanitizePdfUrl(
              'https://www.bb.org.bd${rawHref.startsWith('/') ? '' : '/'}$rawHref',
            );
      if (!resolvedUrl.toLowerCase().contains('bb.org.bd') ||
          !seenUrls.add(resolvedUrl)) {
        continue;
      }

      final dateRaw = NewsRepository.sanitizeHtmlToPlainText(tds[0]);
      final issueDate = _parseBbDate(dateRaw);
      if (issueDate == null) continue;

      // Extract real subject strictly from subject td[1], removing anchor-only labels.
      final td1WithoutDownloadAnchors = tds[1].replaceAllMapped(
        RegExp(r'<a\b[^>]*>([\s\S]*?)</a>', caseSensitive: false),
        (m) {
          final txt = NewsRepository.sanitizeHtmlToPlainText(m.group(1) ?? '');
          return _junkTitles.contains(txt.toLowerCase()) ? ' ' : txt;
        },
      );
      final subject = NewsRepository.sanitizeHtmlToPlainText(
        td1WithoutDownloadAnchors,
      ).trim();
      if (_junkTitles.contains(subject.toLowerCase()) || subject.length < 6) {
        continue;
      }

      final dept = _inferDepartment(subject, resolvedUrl);
      final split = _splitCircularNoAndTitle(subject, dept, issueDate);
      final lowerTitle = split.$2.toLowerCase();
      final status = lowerTitle.contains('supersed') ||
              lowerTitle.contains('cancel')
          ? CircularStatus.superseded
          : (lowerTitle.contains('amend') ||
                  lowerTitle.contains('partial modification') ||
                  lowerTitle.contains('clarif'))
              ? CircularStatus.amended
              : CircularStatus.active;
      final isMaster = lowerTitle.contains('master') ||
          lowerTitle.contains('gfet') ||
          lowerTitle.contains('loan classification') ||
          lowerTitle.contains('single borrower');

      results.add(
        CircularModel(
          id: 'live_${resolvedUrl.hashCode.abs()}',
          circularNumber: split.$1,
          department: dept,
          title: split.$2,
          summary:
              'Live official Bangladesh Bank directive issued by ${dept.fullName}. Open the PDF viewer to read full circular instructions.',
          keyHighlights: const [],
          issueDate: issueDate,
          effectiveDate: issueDate,
          status: status,
          keywords: [dept.code, if (isMaster) 'Master Circular'],
          pdfUrl: resolvedUrl,
          isMaster: isMaster,
        ),
      );

      if (results.length >= maxItems) break;
    }

    return results;
  }

  DateTime? _parseBbDate(String raw) {
    final cleaned = raw.replaceAll(',', ' ').replaceAll('.', '/').trim();
    final dmy = RegExp(r'(\d{1,2})[/-](\d{1,2})[/-](\d{2,4})').firstMatch(cleaned);
    if (dmy != null) {
      final d = int.tryParse(dmy.group(1)!);
      final m = int.tryParse(dmy.group(2)!);
      var y = int.tryParse(dmy.group(3)!);
      if (d != null && m != null && y != null) {
        if (y < 100) y += 2000;
        if (y >= 1970 && y <= DateTime.now().year + 1 && m >= 1 && m <= 12 && d >= 1 && d <= 31) {
          return DateTime(y, m, d);
        }
      }
    }
    return DateTime.tryParse(cleaned);
  }

  BbDepartment _inferDepartment(String text, String url) {
    final combined = '$text $url'.toUpperCase();
    for (final dept in BbDepartment.values) {
      if (combined.contains(dept.code)) return dept;
    }
    if (combined.contains('FE ')) return BbDepartment.feid;
    return BbDepartment.brpd;
  }

  (String, String) _splitCircularNoAndTitle(
    String raw,
    BbDepartment dept,
    DateTime issueDate,
  ) {
    final match = RegExp(
      r'^([^:–—]{4,95}?(?:Circular(?:\s+Letter)?|Letter|Notification)\s*(?:No\.?|#)?\s*[A-Za-z0-9./()-]*\d+[A-Za-z0-9./()-]*)\s*[:\-–—]\s*(.+)$',
      caseSensitive: false,
    ).firstMatch(raw);
    if (match != null) {
      var no = match.group(1)!.trim();
      final subj = match.group(2)!.trim();
      if (!RegExp(r'\b(?:19|20)\d{2}\b').hasMatch(no)) {
        no = '$no (${issueDate.year})';
      }
      if (subj.length >= 6) return (no, subj);
    }
    return ('${dept.code} (${issueDate.year})', raw);
  }

  Future<List<CircularModel>> fetchCirculars({bool includeLiveBb = false}) async {
    final client = _client;
    final liveFuture = includeLiveBb
        ? fetchLiveBbRecentCirculars()
        : Future.value(const <CircularModel>[]);

    List<CircularModel> dbItems = MockCircularsData.circulars;
    if (client != null) {
      try {
        final rows = await client
            .from('circulars')
            .select()
            .neq('title', 'Download')
            .order('issue_date', ascending: false)
            .limit(120);

        if (rows.isNotEmpty) {
          final amendmentRows = await client.from('circular_amendments').select();

          final byId = <String, Map<String, dynamic>>{
            for (final r in rows)
              (r['id'] as String): Map<String, dynamic>.from(r),
          };

          dbItems = rows.map((raw) {
            final row = Map<String, dynamic>.from(raw);
            final id = row['id'] as String;
            final nodes = _buildTimelineNodes(
              currentId: id,
              byId: byId,
              amendments: amendmentRows
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList(growable: false),
            );
            return _mapCircularRow(row, nodes);
          }).toList(growable: false);
        }
      } catch (_) {
        dbItems = MockCircularsData.circulars;
      }
    }

    final liveItems = await liveFuture;
    if (liveItems.isEmpty) return dbItems;
    return mergeLiveAndStored(liveItems: liveItems, storedItems: dbItems);
  }

  /// Prepends newly published `bb.org.bd` circulars not yet synced to Supabase
  /// without duplicating records already present by circular number or PDF path.
  static List<CircularModel> mergeLiveAndStored({
    required List<CircularModel> liveItems,
    required List<CircularModel> storedItems,
  }) {
    final seenKeys = <String>{};
    for (final c in storedItems) {
      seenKeys.add(c.circularNumber.trim().toLowerCase());
      if (c.pdfUrl != null) {
        seenKeys.add(Uri.tryParse(c.pdfUrl!)?.path.toLowerCase() ?? c.pdfUrl!);
      }
    }

    final fresh = <CircularModel>[];
    for (final live in liveItems) {
      final noKey = live.circularNumber.trim().toLowerCase();
      final pdfKey = live.pdfUrl != null
          ? (Uri.tryParse(live.pdfUrl!)?.path.toLowerCase() ?? live.pdfUrl!)
          : '';
      if (seenKeys.contains(noKey) ||
          (pdfKey.isNotEmpty && seenKeys.contains(pdfKey))) {
        continue;
      }
      seenKeys.add(noKey);
      if (pdfKey.isNotEmpty) seenKeys.add(pdfKey);
      fresh.add(live);
    }
    return [...fresh, ...storedItems];
  }

  /// Real-time database-wide Supabase search across all 2010–2026 circulars:
  /// splits query into trimmed tokens (collapsing spaced acronyms like `cm sme`)
  /// and filters `title`, `circular_no`, and `department` in Postgres via
  /// chained `.or(...)` clauses, returning both sorted results and exact total count.
  Future<PaginatedResult<CircularModel>> searchCircularsDetailed({
    BbDepartment? department,
    Set<BbDepartment> departments = const {},
    String keyword = '',
    DateTime? fromDate,
    DateTime? toDate,
    bool activeOnly = false,
    bool hasDeadline = false,
    bool amendedOnly = false,
    int limit = 150,
  }) async {
    final client = _client;
    final tokens = SearchQueryHelper.tokenize(keyword);
    final normalizedPhrase = SearchQueryHelper.normalizePhrase(keyword);

    if (client == null) {
      final local = _filterLocalCirculars(
        MockCircularsData.circulars,
        department: department,
        departments: departments,
        tokens: tokens,
        normalizedPhrase: normalizedPhrase,
        fromDate: fromDate,
        toDate: toDate,
        activeOnly: activeOnly,
        hasDeadline: hasDeadline,
        amendedOnly: amendedOnly,
      );
      return PaginatedResult<CircularModel>(
        items: local,
        totalCount: local.length,
        page: 1,
        pageSize: limit,
      );
    }

    try {
      var query = client
          .from('circulars')
          .select()
          .neq('title', 'Download');

      if (department != null) {
        query = query.eq('department', department.code);
      } else if (departments.isNotEmpty) {
        query = query.inFilter(
          'department',
          departments.map((d) => d.code).toList(growable: false),
        );
      }

      for (final token in tokens) {
        final safeTok = token.replaceAll(',', ' ').replaceAll("'", '');
        if (safeTok.isEmpty) continue;
        query = query.or(
          'title.ilike.%$safeTok%,circular_no.ilike.%$safeTok%,department.ilike.%$safeTok%',
        );
      }

      if (fromDate != null) {
        query = query.gte('issue_date', _isoDate(fromDate));
      }
      if (toDate != null) {
        query = query.lte('issue_date', _isoDate(toDate));
      }
      if (activeOnly) {
        query = query.neq('status', 'superseded');
      }
      if (amendedOnly) {
        query = query.inFilter('status', const ['amended', 'superseded']);
      }
      if (hasDeadline) {
        query = query.not('deadline_date', 'is', null);
      }

      final res = await query
          .order('issue_date', ascending: false)
          .range(0, limit - 1)
          .count(CountOption.exact);

      final mapped = res.data
          .map((raw) => _mapCircularRow(Map<String, dynamic>.from(raw), const []))
          .where((c) => c.title.trim().toLowerCase() != 'download')
          .toList(growable: true);

      if (normalizedPhrase.isNotEmpty) {
        mapped.sort((a, b) {
          final ra = _searchRelevanceRank(a, normalizedPhrase, tokens);
          final rb = _searchRelevanceRank(b, normalizedPhrase, tokens);
          if (ra != rb) return ra.compareTo(rb);
          return b.issueDate.compareTo(a.issueDate);
        });
      }

      return PaginatedResult<CircularModel>(
        items: mapped,
        totalCount: res.count > 0 ? res.count : mapped.length,
        page: 1,
        pageSize: limit,
      );
    } catch (_) {
      final local = _filterLocalCirculars(
        MockCircularsData.circulars,
        department: department,
        departments: departments,
        tokens: tokens,
        normalizedPhrase: normalizedPhrase,
        fromDate: fromDate,
        toDate: toDate,
        activeOnly: activeOnly,
        hasDeadline: hasDeadline,
        amendedOnly: amendedOnly,
      );
      return PaginatedResult<CircularModel>(
        items: local,
        totalCount: local.length,
        page: 1,
        pageSize: limit,
      );
    }
  }

  /// Backwards-compatible convenience wrapper returning matched circulars.
  Future<List<CircularModel>> searchCirculars({
    BbDepartment? department,
    String circularNo = '',
    String keyword = '',
    DateTime? fromDate,
    DateTime? toDate,
  }) async {
    final combined = [circularNo.trim(), keyword.trim()]
        .where((s) => s.isNotEmpty)
        .join(' ');
    final res = await searchCircularsDetailed(
      department: department,
      keyword: combined,
      fromDate: fromDate,
      toDate: toDate,
    );
    return res.items;
  }

  int _searchRelevanceRank(
    CircularModel c,
    String phraseLower,
    List<String> tokens,
  ) {
    final noLower = c.circularNumber.toLowerCase();
    final titleLower = c.title.toLowerCase();
    if (noLower == phraseLower || noLower.startsWith(phraseLower)) return 0;
    if (titleLower.startsWith(phraseLower)) return 1;
    if (noLower.contains(phraseLower) || titleLower.contains(phraseLower)) {
      return 2;
    }
    if (tokens.isNotEmpty &&
        tokens.every(
          (t) => noLower.contains(t.toLowerCase()) || titleLower.contains(t.toLowerCase()),
        )) {
      return 3;
    }
    return 4;
  }

  String _isoDate(DateTime dt) =>
      '${dt.year.toString().padLeft(4, '0')}-'
      '${dt.month.toString().padLeft(2, '0')}-'
      '${dt.day.toString().padLeft(2, '0')}';

  List<CircularModel> _filterLocalCirculars(
    List<CircularModel> source, {
    BbDepartment? department,
    Set<BbDepartment> departments = const {},
    required List<String> tokens,
    required String normalizedPhrase,
    DateTime? fromDate,
    DateTime? toDate,
    bool activeOnly = false,
    bool hasDeadline = false,
    bool amendedOnly = false,
  }) {
    final matched = source.where((c) {
      if (department != null && c.department != department) return false;
      if (department == null &&
          departments.isNotEmpty &&
          !departments.contains(c.department)) {
        return false;
      }
      if (fromDate != null) {
        final start = DateTime(fromDate.year, fromDate.month, fromDate.day);
        if (c.issueDate.isBefore(start)) return false;
      }
      if (toDate != null) {
        final end = DateTime(toDate.year, toDate.month, toDate.day, 23, 59, 59);
        if (c.issueDate.isAfter(end)) return false;
      }
      if (activeOnly && c.status == CircularStatus.superseded) return false;
      if (hasDeadline && !c.hasDeadline) return false;
      if (amendedOnly && !c.isAmendedTag) return false;
      if (tokens.isNotEmpty) {
        final hay = '${c.circularNumber} ${c.department.code} '
                '${c.department.fullName} ${c.title} ${c.summary} '
                '${c.keywords.join(' ')}'
            .toLowerCase();
        if (!tokens.every((t) => hay.contains(t.toLowerCase()))) return false;
      }
      return true;
    }).toList(growable: true);

    matched.sort((a, b) {
      if (normalizedPhrase.isNotEmpty) {
        final ra = _searchRelevanceRank(a, normalizedPhrase, tokens);
        final rb = _searchRelevanceRank(b, normalizedPhrase, tokens);
        if (ra != rb) return ra.compareTo(rb);
      }
      return b.issueDate.compareTo(a.issueDate);
    });
    return matched;
  }

  /// Reads a pre-generated summary from `public.circular_ai_summaries` if
  /// Supabase is configured and a row exists for `(circularId, language)`.
  Future<AiSummaryModel?> fetchCachedAiSummary({
    required String circularId,
    required AiSummaryLanguage language,
  }) async {
    final client = _client;
    if (client == null) return null;

    try {
      final row = await client
          .from('circular_ai_summaries')
          .select()
          .eq('circular_id', circularId)
          .eq('language', language.code)
          .maybeSingle();

      if (row == null) return null;

      final rich = row['rich_summary'] as Map<String, dynamic>?;
      final rawImpact = rich?['practical_impact'] as Map<String, dynamic>? ?? const {};
      final impact = <String, String>{
        for (final e in rawImpact.entries)
          if (e.value != null && e.value.toString().trim().isNotEmpty)
            e.key: e.value.toString(),
      };
      final actionItems = (rich?['action_items'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(growable: false);
      final actionRequired = row['action_required'] as String? ?? '';

      return AiSummaryModel(
        circularId: circularId,
        language: language,
        executiveSummary: rich?['executive_summary'] as String? ?? '',
        keyTakeaways: (row['key_takeaways'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(growable: false),
        practicalImpact: impact,
        affectedParties: (row['who_it_affects'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(growable: false),
        actionRequired: actionRequired,
        actionItems: actionItems.isNotEmpty
            ? actionItems
            : (actionRequired.isNotEmpty ? actionRequired.split('\n') : const []),
        referencedCirculars:
            (rich?['referenced_circulars'] as List<dynamic>? ?? const [])
                .map((e) => e.toString())
                .toList(growable: false),
        generatedAt: DateTime.tryParse(row['generated_at'] as String? ?? '') ??
            DateTime.now(),
        isLiveGenerated: true,
      );
    } catch (_) {
      return null;
    }
  }

  CircularModel _mapCircularRow(
    Map<String, dynamic> row,
    List<AmendmentNode> nodes,
  ) {
    final deptCode = (row['department'] as String? ?? 'BRPD').toUpperCase();
    final dept = BbDepartment.values.firstWhere(
      (d) => d.code == deptCode,
      orElse: () => BbDepartment.brpd,
    );

    final status = switch (row['status'] as String?) {
      'amended' => CircularStatus.amended,
      'superseded' => CircularStatus.superseded,
      _ => CircularStatus.active,
    };

    final circularNo = row['circular_no'] as String? ?? '';
    final mockMatch = _findMockByNumber(circularNo);

    final issueDate =
        DateTime.tryParse(row['issue_date'] as String? ?? '') ?? DateTime.now();
    final effectiveDate =
        DateTime.tryParse(row['effective_date'] as String? ?? '') ?? issueDate;
    final deadlineDate = row['deadline_date'] != null
        ? DateTime.tryParse(row['deadline_date'] as String)
        : null;

    final rawTitle = row['title'] as String? ?? '';
    final tags = (row['tags'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList(growable: false);
    final combinedLower = '$rawTitle ${tags.join(' ')}'.toLowerCase();
    final hasMasterSignal =
        combinedLower.contains('master') ||
        combinedLower.contains('gfet') ||
        combinedLower.contains('single borrower') ||
        combinedLower.contains('loan classification') ||
        combinedLower.contains('risk management') ||
        combinedLower.contains('bfiu');
    final isMaster =
        (row['is_master'] as bool? ?? false) ||
        hasMasterSignal ||
        (mockMatch?.isMaster ?? false);

    final rawPdfUrl = (row['pdf_url'] as String?) ?? mockMatch?.pdfUrl;
    final cleanPdfUrl = rawPdfUrl != null && rawPdfUrl.trim().isNotEmpty
        ? OfflineCacheService.sanitizePdfUrl(rawPdfUrl)
        : null;

    return CircularModel(
      id: row['id'] as String? ?? mockMatch?.id ?? circularNo,
      circularNumber: circularNo,
      department: dept,
      title: rawTitle,
      summary: mockMatch?.summary ??
          'Official Bangladesh Bank directive issued by ${dept.fullName}. Open the PDF viewer to inspect full regulatory text.',
      keyHighlights: mockMatch?.keyHighlights ?? const [],
      issueDate: issueDate,
      effectiveDate: effectiveDate,
      complianceDeadline: deadlineDate,
      status: status,
      keywords: tags.isNotEmpty ? tags : (mockMatch?.keywords ?? const []),
      pageCount: (row['page_count'] is int && (row['page_count'] as int) > 0)
          ? row['page_count'] as int
          : null,
      amendments: nodes.isNotEmpty ? nodes : (mockMatch?.amendments ?? const []),
      pdfUrl: cleanPdfUrl,
      isMaster: isMaster,
      masterCategory:
          (row['master_category'] as String?) ?? mockMatch?.masterCategory,
    );
  }

  List<AmendmentNode> _buildTimelineNodes({
    required String currentId,
    required Map<String, Map<String, dynamic>> byId,
    required List<Map<String, dynamic>> amendments,
  }) {
    final related = <String>{currentId};
    var changed = true;
    while (changed) {
      changed = false;
      for (final edge in amendments) {
        final parent = edge['parent_circular_id'] as String?;
        final child = edge['child_circular_id'] as String?;
        if (parent == null || child == null) continue;
        if (related.contains(parent) && related.add(child)) changed = true;
        if (related.contains(child) && related.add(parent)) changed = true;
      }
    }
    if (related.length <= 1) return const [];

    final sortedIds = related
        .where(byId.containsKey)
        .toList()
      ..sort((a, b) {
        final da = byId[a]!['issue_date'] as String? ?? '';
        final db = byId[b]!['issue_date'] as String? ?? '';
        return da.compareTo(db);
      });

    return List<AmendmentNode>.generate(sortedIds.length, (i) {
      final id = sortedIds[i];
      final row = byId[id]!;
      final issueYear =
          DateTime.tryParse(row['issue_date'] as String? ?? '')?.year ?? 2026;
      final incomingEdge = amendments.cast<Map<String, dynamic>?>().firstWhere(
            (e) => e?['child_circular_id'] == id,
            orElse: () => null,
          );
      final stageLabel = i == 0
          ? 'Original'
          : (id == currentId
              ? 'Current'
              : (incomingEdge?['relation_type'] == 'supersedes'
                  ? 'Supersedes'
                  : 'Amended'));

      return AmendmentNode(
        circularId: id,
        stageLabel: stageLabel,
        circularNumber: '${row['circular_no']} ($issueYear)',
        year: issueYear,
        note: (incomingEdge?['notes'] as String?) ??
            (i == 0 ? 'Original baseline directive.' : 'Updated directive.'),
        isCurrent: id == currentId,
      );
    }, growable: false);
  }

  CircularModel? _findMockByNumber(String circularNo) {
    for (final c in MockCircularsData.circulars) {
      if (c.circularNumber.toLowerCase() == circularNo.toLowerCase()) {
        return c;
      }
    }
    return null;
  }
}
