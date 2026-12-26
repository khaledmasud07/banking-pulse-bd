import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/ai_summary/models/ai_summary_model.dart';
import '../../features/circulars/data/mock_circulars_data.dart';
import '../../features/circulars/models/circular_model.dart';
import '../services/offline_cache_service.dart';
import '../services/supabase_config.dart';
import '../widgets/ios_pagination_widgets.dart';

/// Fetches Bangladesh Bank circulars, amendment timelines, and cached Gemini
/// AI summaries from Supabase, falling back seamlessly to mock datasets.
class CircularsRepository {
  CircularsRepository({SupabaseClient? client}) : _overrideClient = client;

  final SupabaseClient? _overrideClient;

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

  Future<List<CircularModel>> fetchCirculars() async {
    final client = _client;
    if (client == null) return MockCircularsData.circulars;

    try {
      final rows = await client
          .from('circulars')
          .select()
          .neq('title', 'Download')
          .order('issue_date', ascending: false)
          .limit(120);

      if (rows.isEmpty) return MockCircularsData.circulars;

      final amendmentRows = await client.from('circular_amendments').select();

      final byId = <String, Map<String, dynamic>>{
        for (final r in rows)
          (r['id'] as String): Map<String, dynamic>.from(r),
      };

      final mapped = rows.map((raw) {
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

      return mapped;
    } catch (_) {
      return MockCircularsData.circulars;
    }
  }

  /// Real-time Supabase search modeled after `bb.org.bd`'s circular search:
  /// filters by department (`eq`), circular number (`ilike`), keyword/title
  /// (`or(ilike)`), and issue date range (`gte`/`lte`).
  Future<List<CircularModel>> searchCirculars({
    BbDepartment? department,
    String circularNo = '',
    String keyword = '',
    DateTime? fromDate,
    DateTime? toDate,
  }) async {
    final client = _client;
    final cleanNo = circularNo.trim();
    final cleanKw = keyword.trim();

    if (client == null) {
      return _filterLocalCirculars(
        MockCircularsData.circulars,
        department: department,
        circularNo: cleanNo,
        keyword: cleanKw,
        fromDate: fromDate,
        toDate: toDate,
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
      if (cleanNo.isNotEmpty) {
        final safeNo = cleanNo.replaceAll(',', ' ');
        query = query.ilike('circular_no', '%$safeNo%');
      }
      if (cleanKw.isNotEmpty) {
        final safeKw = cleanKw.replaceAll(',', ' ');
        query = query.or('title.ilike.%$safeKw%,circular_no.ilike.%$safeKw%');
      }
      if (fromDate != null) {
        query = query.gte(
          'issue_date',
          _isoDate(fromDate),
        );
      }
      if (toDate != null) {
        query = query.lte(
          'issue_date',
          _isoDate(toDate),
        );
      }

      final rows = await query.order('issue_date', ascending: false).limit(60);
      return rows
          .map((raw) => _mapCircularRow(Map<String, dynamic>.from(raw), const []))
          .where((c) => c.title.trim().toLowerCase() != 'download')
          .toList(growable: false);
    } catch (_) {
      return _filterLocalCirculars(
        MockCircularsData.circulars,
        department: department,
        circularNo: cleanNo,
        keyword: cleanKw,
        fromDate: fromDate,
        toDate: toDate,
      );
    }
  }

  String _isoDate(DateTime dt) =>
      '${dt.year.toString().padLeft(4, '0')}-'
      '${dt.month.toString().padLeft(2, '0')}-'
      '${dt.day.toString().padLeft(2, '0')}';

  List<CircularModel> _filterLocalCirculars(
    List<CircularModel> source, {
    BbDepartment? department,
    required String circularNo,
    required String keyword,
    DateTime? fromDate,
    DateTime? toDate,
  }) {
    final noLower = circularNo.toLowerCase();
    final kwTokens = keyword
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList(growable: false);

    return source.where((c) {
      if (department != null && c.department != department) return false;
      if (noLower.isNotEmpty &&
          !c.circularNumber.toLowerCase().contains(noLower)) {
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
      if (kwTokens.isNotEmpty) {
        final hay = '${c.circularNumber} ${c.title} ${c.department.code} '
                '${c.keywords.join(' ')}'
            .toLowerCase();
        if (!kwTokens.every(hay.contains)) return false;
      }
      return true;
    }).toList(growable: false);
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
