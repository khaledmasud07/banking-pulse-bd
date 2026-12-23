import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/ai_summary/models/ai_summary_model.dart';
import '../../features/circulars/data/mock_circulars_data.dart';
import '../../features/circulars/models/circular_model.dart';
import '../services/supabase_config.dart';

/// Fetches Bangladesh Bank circulars, amendment timelines, and cached Gemini
/// AI summaries from Supabase, falling back seamlessly to mock datasets.
class CircularsRepository {
  CircularsRepository({SupabaseClient? client}) : _overrideClient = client;

  final SupabaseClient? _overrideClient;

  SupabaseClient? get _client => _overrideClient ?? SupabaseConfig.clientOrNull;

  Future<List<CircularModel>> fetchCirculars() async {
    final client = _client;
    if (client == null) return MockCircularsData.circulars;

    try {
      final rows = await client
          .from('circulars')
          .select()
          .order('issue_date', ascending: false);

      if (rows.isEmpty) return MockCircularsData.circulars;

      final amendmentRows = await client.from('circular_amendments').select();

      final byId = <String, Map<String, dynamic>>{
        for (final r in rows)
          (r['id'] as String): Map<String, dynamic>.from(r),
      };

      return rows.map((raw) {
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
    } catch (_) {
      return MockCircularsData.circulars;
    }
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

      return AiSummaryModel(
        circularId: circularId,
        language: language,
        keyTakeaways: (row['key_takeaways'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(growable: false),
        affectedParties: (row['who_it_affects'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(growable: false),
        actionRequired: row['action_required'] as String? ?? '',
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

    final tags = (row['tags'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList(growable: false);

    return CircularModel(
      id: row['id'] as String? ?? mockMatch?.id ?? circularNo,
      circularNumber: circularNo,
      department: dept,
      title: row['title'] as String? ?? '',
      summary: mockMatch?.summary ??
          'Official Bangladesh Bank directive issued by ${dept.fullName}. Open the PDF viewer to inspect full regulatory text.',
      keyHighlights: mockMatch?.keyHighlights ?? const [],
      issueDate: issueDate,
      effectiveDate: effectiveDate,
      complianceDeadline: deadlineDate,
      status: status,
      keywords: tags.isNotEmpty ? tags : (mockMatch?.keywords ?? const []),
      pageCount: mockMatch?.pageCount ?? 6,
      amendments: nodes.isNotEmpty ? nodes : (mockMatch?.amendments ?? const []),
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
