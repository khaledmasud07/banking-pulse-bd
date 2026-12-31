import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/ai_summary/models/ai_summary_model.dart';
import '../../features/circulars/models/circular_model.dart';
import '../repositories/circulars_repository.dart';

/// Generates, caches, and retrieves banker-grade Bangla/English summaries for
/// Bangladesh Bank circulars via Supabase cache + Gemini REST API.
class GeminiSummaryService {
  GeminiSummaryService({
    http.Client? client,
    CircularsRepository? circularsRepository,
  })  : _client = client ?? http.Client(),
        _circularsRepository = circularsRepository ?? CircularsRepository();

  static const String _apiKey = String.fromEnvironment('GEMINI_API_KEY');
  static const String _model = String.fromEnvironment(
    'GEMINI_MODEL',
    defaultValue: 'gemini-3.8-flash',
  );

  final http.Client _client;
  final CircularsRepository _circularsRepository;

  static bool get hasApiKey => _apiKey.trim().isNotEmpty;

  /// Synchronous localized Bangla summary built cleanly from circular metadata
  /// when a cached Gemini response is not yet stored locally or in Supabase.
  static AiSummaryModel buildQuickBanglaSummary(CircularModel circular) {
    final deptBn = switch (circular.department) {
      BbDepartment.brpd => 'ব্যাংকিং প্রবিধি ও নীতি বিভাগ (BRPD)',
      BbDepartment.feid => 'বৈদেশিক মুদ্রা বিনিয়োগ বিভাগ (FEID)',
      BbDepartment.dos => 'অফ-সাইট সুপারভিশন বিভাগ (DOS)',
      BbDepartment.dfim => 'আর্থিক প্রতিষ্ঠান ও বাজার বিভাগ (DFIM)',
      BbDepartment.psd => 'পেমেন্ট সিস্টেমস বিভাগ (PSD)',
      BbDepartment.smespd => 'এসএমই ও স্পেশাল প্রোগ্রামস বিভাগ (SMESPD)',
      BbDepartment.acd => 'কৃষি ঋণ বিভাগ (ACD)',
    };

    final deadlineClause = circular.hasDeadline
        ? ' নির্ধারিত কমপ্লায়েন্স সময়সীমা ${circular.formattedDeadline!}।'
        : '';
    final statusClause = switch (circular.status) {
      CircularStatus.superseded =>
        'উল্লেখ্য, এই সার্কুলারটি পরবর্তী নির্দেশনা দ্বারা প্রতিস্থাপিত (Superseded) হয়েছে।',
      CircularStatus.amended =>
        'এটি পূর্ববর্তী নির্দেশনার আংশিক সংশোধনী/পরিমার্জন হিসেবে প্রযোজ্য।',
      CircularStatus.supersedesPrevious =>
        'এই সার্কুলারটি পূর্ববর্তী সংশ্লিষ্ট নির্দেশনা রহিত করে কার্যকর করা হয়েছে।',
      CircularStatus.active =>
        'তফসিলি ব্যাংক ও সংশ্লিষ্ট শাখাগুলোকে অবিলম্বে এই নির্দেশনা অনুসরণ করতে বলা হয়েছে।',
    };

    final exec =
        'বাংলাদেশ ব্যাংকের $deptBn কর্তৃক জারিকৃত ${circular.circularNumber} সার্কুলারে “${circular.title}” সংক্রান্ত নির্দেশনা প্রদান করা হয়েছে (${circular.formattedIssueDate})। $statusClause$deadlineClause';

    final bullets = <String>[
      'প্রযোজ্য বিভাগ: $deptBn (${circular.department.code}) ও তফসিলি ব্যাংকসমূহের সংশ্লিষ্ট ডেস্ক।',
      'কার্যকর তারিখ: ${circular.formattedEffectiveDate}${circular.hasDeadline ? ' · শেষ সময়: ${circular.formattedDeadline!}' : ''}।',
      'বিস্তারিত শর্ত ও সংযুক্তি দেখতে উপরের Open PDF বা AI Summary বাটনে ট্যাপ করুন।',
    ];

    return AiSummaryModel(
      circularId: circular.id,
      language: AiSummaryLanguage.bangla,
      executiveSummary: exec,
      keyTakeaways: bullets,
      affectedParties: [circular.department.code, 'তফসিলি ব্যাংক'],
      actionRequired: bullets.last,
      actionItems: bullets.take(2).toList(growable: false),
      generatedAt: DateTime.now(),
      isLiveGenerated: false,
    );
  }

  String _cacheKey(String circularId, AiSummaryLanguage language) =>
      'ai_summary_v2_${circularId}_${language.code}';

  Future<AiSummaryModel?> readCached(
    String circularId,
    AiSummaryLanguage language,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheKey(circularId, language));
      if (raw == null || raw.isEmpty) return null;
      return AiSummaryModel.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveCached(AiSummaryModel summary) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _cacheKey(summary.circularId, summary.language),
        jsonEncode(summary.toJson()),
      );
    } catch (_) {
      // Cache write failure should never block reading the summary.
    }
  }

  Future<AiSummaryModel> getSummary({
    required CircularModel circular,
    required AiSummaryLanguage language,
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh) {
      final cached = await readCached(circular.id, language);
      if (cached != null) return cached;

      final remoteCached = await _circularsRepository.fetchCachedAiSummary(
        circularId: circular.id,
        language: language,
      );
      if (remoteCached != null) {
        await _saveCached(remoteCached);
        return remoteCached;
      }
    }

    AiSummaryModel? live;
    if (hasApiKey) {
      live = await _fetchFromGemini(circular, language);
    } else {
      await Future<void>.delayed(const Duration(milliseconds: 360));
    }

    final result = live ?? _buildFallback(circular, language);
    await _saveCached(result);
    return result;
  }

  Future<AiSummaryModel?> _fetchFromGemini(
    CircularModel circular,
    AiSummaryLanguage language,
  ) async {
    final langInstruction = language == AiSummaryLanguage.bangla
        ? 'Respond strictly in professional Bangladeshi banking Bangla (বাংলা).'
        : 'Respond strictly in concise, banker-grade executive English.';

    final prompt = '''
You are a senior banking compliance & treasury analyst summarizing a Bangladesh Bank circular for bank CXOs, branch managers, and risk teams.
$langInstruction

Circular Number: ${circular.circularNumber}
Department: ${circular.department.code} (${circular.department.fullName})
Title: ${circular.title}
Issue Date: ${circular.formattedIssueDate}
Effective Date: ${circular.formattedEffectiveDate}
Compliance Deadline: ${circular.formattedDeadline ?? 'None specified'}
Summary: ${circular.summary}
Directives:
${circular.keyHighlights.map((e) => '- $e').join('\n')}
Linked History:
${circular.amendments.map((n) => '- ${n.circularNumber} (${n.stageLabel}): ${n.note}').join('\n')}

Return structured JSON with:
- executiveSummary: 2 to 3 crisp sentences explaining the core directive.
- whatChanged: array of 3 to 4 bullets comparing old vs. new rules where applicable.
- practicalImpact: object with keys credit, treasury, forex_ad, compliance (1 crisp line each).
- affectedParties: array of 3 to 5 short tags.
- actionItems: array of 2 to 3 mandatory compliance actions and deadlines.
- referencedCirculars: array of referenced or superseded circular numbers.
- deadlineText: short deadline phrase or null if none.
''';

    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/$_model:generateContent?key=$_apiKey',
    );

    try {
      final response = await _client
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'contents': [
                {
                  'parts': [
                    {'text': prompt},
                  ],
                },
              ],
              'generationConfig': {
                'responseMimeType': 'application/json',
                'temperature': 0.2,
                'responseSchema': {
                  'type': 'OBJECT',
                  'properties': {
                    'executiveSummary': {'type': 'STRING'},
                    'whatChanged': {
                      'type': 'ARRAY',
                      'items': {'type': 'STRING'},
                    },
                    'practicalImpact': {
                      'type': 'OBJECT',
                      'properties': {
                        'credit': {'type': 'STRING'},
                        'treasury': {'type': 'STRING'},
                        'forex_ad': {'type': 'STRING'},
                        'compliance': {'type': 'STRING'},
                      },
                    },
                    'affectedParties': {
                      'type': 'ARRAY',
                      'items': {'type': 'STRING'},
                    },
                    'actionItems': {
                      'type': 'ARRAY',
                      'items': {'type': 'STRING'},
                    },
                    'referencedCirculars': {
                      'type': 'ARRAY',
                      'items': {'type': 'STRING'},
                    },
                    'deadlineText': {'type': 'STRING', 'nullable': true},
                  },
                  'required': [
                    'executiveSummary',
                    'whatChanged',
                    'practicalImpact',
                    'affectedParties',
                    'actionItems',
                  ],
                },
              },
            }),
          )
          .timeout(const Duration(seconds: 18));

      if (response.statusCode != 200) return null;

      final root = jsonDecode(response.body) as Map<String, dynamic>;
      final candidates = root['candidates'] as List<dynamic>?;
      if (candidates == null || candidates.isEmpty) return null;
      final parts =
          ((candidates.first as Map<String, dynamic>)['content']
              as Map<String, dynamic>?)?['parts'] as List<dynamic>?;
      final text = (parts?.first as Map<String, dynamic>?)?['text'] as String?;
      if (text == null || text.isEmpty) return null;

      final parsed = jsonDecode(text) as Map<String, dynamic>;
      final whatChanged = (parsed['whatChanged'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .take(4)
          .toList(growable: false);
      final actionItems = (parsed['actionItems'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .take(4)
          .toList(growable: false);
      final rawImpact =
          parsed['practicalImpact'] as Map<String, dynamic>? ?? const {};
      final impact = <String, String>{
        for (final entry in rawImpact.entries)
          if (entry.value != null && entry.value.toString().trim().isNotEmpty)
            entry.key: entry.value.toString(),
      };

      return AiSummaryModel(
        circularId: circular.id,
        language: language,
        executiveSummary:
            parsed['executiveSummary'] as String? ?? circular.summary,
        keyTakeaways: whatChanged,
        practicalImpact: impact,
        affectedParties:
            (parsed['affectedParties'] as List<dynamic>? ?? const [])
                .map((e) => e.toString())
                .take(5)
                .toList(growable: false),
        actionRequired: actionItems.join('\n'),
        actionItems: actionItems,
        referencedCirculars:
            (parsed['referencedCirculars'] as List<dynamic>? ?? const [])
                .map((e) => e.toString())
                .take(6)
                .toList(growable: false),
        deadlineText:
            (parsed['deadlineText'] as String?) ?? circular.formattedDeadline,
        generatedAt: DateTime.now(),
        isLiveGenerated: true,
      );
    } catch (_) {
      return null;
    }
  }

  AiSummaryModel _buildFallback(
    CircularModel circular,
    AiSummaryLanguage language,
  ) {
    final affected = _affectedPartiesFor(circular.department, language);
    final referenced = circular.amendments
        .where((n) => n.circularId != circular.id)
        .map((n) => n.circularNumber)
        .toList(growable: false);

    if (language == AiSummaryLanguage.bangla) {
      final exec =
          '${circular.circularNumber} (${circular.department.code}) অনুযায়ী ${circular.title} বিষয়ে বাংলাদেশ ব্যাংক নতুন নীতিগত নির্দেশনা জারি করেছে। এটি ${circular.formattedEffectiveDate} থেকে কার্যকর হবে এবং ব্যাংকগুলোর অভ্যন্তরীণ ঝুঁকি ও রিপোর্টিং কাঠামোতে প্রযোজ্য হবে।';
      final actionList = [
        circular.hasDeadline
            ? 'আগামী ${circular.formattedDeadline!} তারিখের মধ্যে অভ্যন্তরীণ যাচাই সম্পন্ন করে বাংলাদেশ ব্যাংকের পোর্টালে কমপ্লায়েন্স প্রতিবেদন দাখিল করুন।'
            : 'কার্যকর তারিখ (${circular.formattedEffectiveDate}) অনুযায়ী সংশ্লিষ্ট শাখা ও প্রধান কার্যালয়ের এসওপি হালনাগাদ করুন।',
        'সংশ্লিষ্ট ক্রেডিট, ট্রেজারি ও অডিট টিমের মধ্যে সার্কুলারের মূল পরিবর্তনগুলো অবিলম্বে প্রচার করুন।',
      ];
      return AiSummaryModel(
        circularId: circular.id,
        language: language,
        executiveSummary: exec,
        keyTakeaways: _banglaTakeaways(circular),
        practicalImpact: _banglaImpact(circular.department),
        affectedParties: affected,
        actionRequired: actionList.first,
        actionItems: actionList,
        referencedCirculars: referenced,
        deadlineText: circular.formattedDeadline != null
            ? '${circular.formattedDeadline!} (বিকেল ৫:০০টা বিএসটি)'
            : null,
        generatedAt: DateTime.now(),
        isLiveGenerated: false,
      );
    }

    final takeaways = <String>[
      circular.summary,
      ...circular.keyHighlights.take(3),
    ].take(4).toList(growable: false);

    final actionList = [
      circular.hasDeadline
          ? 'Submit ${circular.department.code} compliance certification via Bangladesh Bank reporting portal prior to ${circular.formattedDeadline!}.'
          : 'Update internal SOPs, branch checklists, and core banking parameters effective ${circular.formattedEffectiveDate}.',
      'Circulate key policy shifts to Risk Management, Treasury/ALCO, and Internal Audit committees.',
    ];

    return AiSummaryModel(
      circularId: circular.id,
      language: language,
      executiveSummary:
          '${circular.circularNumber} issued by ${circular.department.fullName} establishes updated operational standards effective ${circular.formattedEffectiveDate}. ${circular.summary}',
      keyTakeaways: takeaways,
      practicalImpact: _englishImpact(circular.department),
      affectedParties: affected,
      actionRequired: actionList.first,
      actionItems: actionList,
      referencedCirculars: referenced,
      deadlineText: circular.formattedDeadline != null
          ? '${circular.formattedDeadline!} (5:00 PM BST)'
          : null,
      generatedAt: DateTime.now(),
      isLiveGenerated: false,
    );
  }

  Map<String, String> _englishImpact(BbDepartment dept) {
    return switch (dept) {
      BbDepartment.brpd => const {
          'credit': 'Tightens overdue aging buckets and loan upgrade criteria.',
          'treasury': 'Higher specific provisioning may weigh on Q4 capital buffers.',
          'forex_ad': 'Ensure FX-linked funded exposures follow updated classification.',
          'compliance': 'Board-reviewed adequacy sign-off required quarterly.',
        },
      BbDepartment.feid => const {
          'credit': 'Align import financing limits with updated cash LC margin brackets.',
          'treasury': 'Weekly Net Open Position (NOP) reconciliation required.',
          'forex_ad': 'AD branches must log overdue export bills via FEID portal.',
          'compliance': 'Strict verification of export proceeds realization timelines.',
        },
      _ => const {
          'credit': 'Review branch credit underwriting & portfolio classification rules.',
          'treasury': 'Monitor CRR/SLR liquidity impact and ALCO pricing spreads.',
          'forex_ad': 'Verify cross-border reporting alignment with AD desk logs.',
          'compliance': 'Log circular acknowledgment and audit committee sign-off.',
        },
    };
  }

  Map<String, String> _banglaImpact(BbDepartment dept) {
    return switch (dept) {
      BbDepartment.brpd => const {
          'credit': 'মেয়াদোত্তীর্ণ ঋণ শ্রেণিকরণ ও পুনঃতফসিল যাচাই কঠোর হবে।',
          'treasury': 'প্রভিশনিং বৃদ্ধির কারণে মূলধন ও তারল্য পরিকল্পনায় সমন্বয় প্রয়োজন।',
          'forex_ad': 'বৈদেশিক মুদ্রা-সংশ্লিষ্ট ঋণ হিসাবগুলো নতুন শ্রেণিকরণে আনতে হবে।',
          'compliance': 'ত্রৈমাসিক ভিত্তিতে পরিচালনা পর্ষদের প্রভিশন সনদ দাখিল জরুরি।',
        },
      BbDepartment.feid => const {
          'credit': 'আমদানি ঋণের এলসি মার্জিন নীতিমালার সাথে সমন্বয় করতে হবে।',
          'treasury': 'সাপ্তাহিক নেট ওপেন পজিশন (NOP) সমন্বয় বাধ্যতামূলক।',
          'forex_ad': 'এডি শাখাগুলোকে এফইআইডি পোর্টালে রপ্তানি বিল হালনাগাদ করতে হবে।',
          'compliance': 'নির্ধারিত সময়ে রপ্তানি আয় প্রত্যাবাসন যাচাই করতে হবে।',
        },
      _ => const {
          'credit': 'শাখা পর্যায়ে ঋণ বিতরণ ও ঝুঁকি যাচাই নীতিমালা হালনাগাদ করুন।',
          'treasury': 'সিআরআর/এসএলআর ও তারল্য ব্যবস্থাপনায় প্রভাব পর্যালোচনা করুন।',
          'forex_ad': 'প্রযোজ্য ক্ষেত্রে এডি শাখার রিপোর্টিংয়ে সামঞ্জস্য রাখুন।',
          'compliance': 'অডিট কমিটি ও অভ্যন্তরীণ কমপ্লায়েন্স চেকলিস্টে অন্তর্ভুক্ত করুন।',
        },
    };
  }

  List<String> _banglaTakeaways(CircularModel circular) {
    if (circular.id == 'brpd_14_2026') {
      return const [
        'আন্তর্জাতিক ঝুঁকিভিত্তিক তদারকির সাথে সামঞ্জস্য রেখে ঋণ শ্রেণিকরণ ও প্রভিশনিংয়ের সময়সীমা কঠোর করা হয়েছে।',
        'পূর্ববর্তী BRPD সার্কুলার ০৫ (২০২৩) ও ১২ (২০২৫) রহিত করে নতুন মাস্টার নীতিমালা ১ জানুয়ারি ২০২৭ থেকে কার্যকর হবে।',
        'পুনঃতফসিলকৃত ঋণ আনক্লাসিফায়েড করার আগে ধারাবাহিক নগদ পরিশোধের প্রমাণ থাকতে হবে।',
        'প্রতি প্রান্তিকে পরিচালনা পর্ষদ কর্তৃক পর্যালোচিত প্রভিশনিং পর্যাপ্ততা সনদ দাখিল বাধ্যতামূলক।',
      ];
    }
    if (circular.id == 'feid_22_2026') {
      return const [
        'বৈদেশিক মুদ্রা বাজার স্থিতিশীল রাখতে রপ্তানি আয় প্রত্যাবাসনের ডিজিটাল রিপোর্টিং আরও সহজ করা হয়েছে।',
        'নিত্যপ্রয়োজনীয় পণ্য ও মূলধনী যন্ত্রপাতি আমদানিতে এলসি মার্জিন ও নিষ্পত্তিতে অগ্রাধিকার বজায় থাকবে।',
        'এডি শাখা ও ট্রেজারি ডেস্ককে সাপ্তাহিক নেট ওপেন পজিশন (NOP) সমন্বয় প্রতিবেদন দিতে হবে।',
      ];
    }

    return [
      '${circular.circularNumber} (${circular.department.code}): ${circular.title} বিষয়ে হালনাগাদ নির্দেশনা জারি করেছে বাংলাদেশ ব্যাংক।',
      'নির্দেশনাটি ${circular.formattedEffectiveDate} থেকে কার্যকর হবে এবং সংশ্লিষ্ট অভ্যন্তরীণ নিয়ন্ত্রণ ব্যবস্থায় পরিবর্তন আনতে হবে।',
      'নিয়ন্ত্রক ঝুঁকি এড়াতে সংশ্লিষ্ট টিমগুলোর মধ্যে দ্রুত সার্কুলারটি প্রচার ও পর্যালোচনা করা প্রয়োজন।',
    ];
  }

  List<String> _affectedPartiesFor(
    BbDepartment dept,
    AiSummaryLanguage language,
  ) {
    final isBn = language == AiSummaryLanguage.bangla;
    return switch (dept) {
      BbDepartment.brpd => isBn
          ? ['তফসিলি ব্যাংক', 'ঝুঁকি ব্যবস্থাপনা', 'ক্রেডিট কমিটি']
          : ['Scheduled Banks', 'Risk Committees', 'Credit Admin'],
      BbDepartment.feid => isBn
          ? ['এডি শাখা', 'ট্রেজারি ডেস্ক', 'ট্রেড ফাইন্যান্স']
          : ['AD Branches', 'Treasury Desks', 'Trade Finance'],
      BbDepartment.dos => isBn
          ? ['ট্রেজারি অপারেশন', 'সিআরআর/এসএলআর টিম', 'সিআরও']
          : ['Treasury Ops', 'ALM / ALCO', 'Scheduled Banks'],
      BbDepartment.dfim => isBn
          ? ['আর্থিক প্রতিষ্ঠান (NBFI)', 'অডিট কমিটি', 'বোর্ড সচিবালয়']
          : ['Finance Companies', 'Audit Committees', 'Board Directors'],
      BbDepartment.psd => isBn
          ? ['ডিজিটাল ব্যাংকিং', 'এমএফএস অপারেটর', 'পেমেন্ট সুইচ']
          : ['MFS Operators', 'Acquiring Banks', 'Payment Switches'],
      BbDepartment.smespd => isBn
          ? ['এসএমই বিভাগ', 'শাখা ব্যবস্থাপক', 'নারী উদ্যোক্তা ডেস্ক']
          : ['CMSME Divisions', 'Branch Managers', 'Refinance Desks'],
      BbDepartment.acd => isBn
          ? ['কৃষি ঋণ শাখা', 'গ্রামীণ ব্যাংকিং', 'তফসিলি ব্যাংক']
          : ['Agri Credit Desks', 'Rural Branches', 'Scheduled Banks'],
    };
  }
}
