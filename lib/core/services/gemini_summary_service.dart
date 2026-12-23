import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/ai_summary/models/ai_summary_model.dart';
import '../../features/circulars/models/circular_model.dart';
import '../repositories/circulars_repository.dart';

/// Generates, caches, and retrieves structured Bangla/English summaries for
/// Bangladesh Bank circulars via Supabase cache + Gemini REST API.
///
/// Pass `--dart-define=GEMINI_API_KEY=<key>` at build/run time to enable live
/// generation. When empty or unreachable, falls back gracefully to realistic
/// offline mock summaries.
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

  String _cacheKey(String circularId, AiSummaryLanguage language) =>
      'ai_summary_${circularId}_${language.code}';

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
      // Brief shimmer pause so loading state feels smooth and intentional.
      await Future<void>.delayed(const Duration(milliseconds: 420));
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
        : 'Respond strictly in concise, executive banking English.';

    final prompt = '''
You are a senior banking compliance analyst summarizing a Bangladesh Bank circular for busy bank executives.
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

Return JSON with:
- keyTakeaways: array of 3 to 4 crisp bullet points
- affectedParties: array of 3 to 4 short tags (e.g., "Scheduled Banks", "AD Branches", "Risk Committees")
- actionRequired: 1-2 sentence concrete compliance action
- deadlineText: short deadline phrase or null if none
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
                'temperature': 0.25,
                'responseSchema': {
                  'type': 'OBJECT',
                  'properties': {
                    'keyTakeaways': {
                      'type': 'ARRAY',
                      'items': {'type': 'STRING'},
                    },
                    'affectedParties': {
                      'type': 'ARRAY',
                      'items': {'type': 'STRING'},
                    },
                    'actionRequired': {'type': 'STRING'},
                    'deadlineText': {'type': 'STRING', 'nullable': true},
                  },
                  'required': [
                    'keyTakeaways',
                    'affectedParties',
                    'actionRequired',
                  ],
                },
              },
            }),
          )
          .timeout(const Duration(seconds: 15));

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
      return AiSummaryModel(
        circularId: circular.id,
        language: language,
        keyTakeaways: (parsed['keyTakeaways'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .take(4)
            .toList(growable: false),
        affectedParties:
            (parsed['affectedParties'] as List<dynamic>? ?? const [])
                .map((e) => e.toString())
                .take(5)
                .toList(growable: false),
        actionRequired: parsed['actionRequired'] as String? ?? circular.summary,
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

    if (language == AiSummaryLanguage.bangla) {
      return AiSummaryModel(
        circularId: circular.id,
        language: language,
        keyTakeaways: _banglaTakeaways(circular),
        affectedParties: affected,
        actionRequired: circular.hasDeadline
            ? 'সংশ্লিষ্ট বিভাগকে ${circular.formattedDeadline!} তারিখের মধ্যে অভ্যন্তরীণ যাচাই সম্পন্ন করে বাংলাদেশ ব্যাংকের নির্ধারিত পোর্টালে প্রতিবেদন দাখিল করতে হবে।'
            : 'নীতিমালাটি ${circular.formattedEffectiveDate} থেকে কার্যকর হয়েছে; সংশ্লিষ্ট শাখা ও ঝুঁকি ব্যবস্থাপনা টিমকে অভ্যন্তরীণ প্রক্রিয়া হালনাগাদ করার পরামর্শ দেওয়া হলো।',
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

    return AiSummaryModel(
      circularId: circular.id,
      language: language,
      keyTakeaways: takeaways,
      affectedParties: affected,
      actionRequired: circular.hasDeadline
          ? 'Complete internal compliance review and submit the required ${circular.department.code} certification through the Bangladesh Bank reporting portal prior to ${circular.formattedDeadline!}.'
          : 'Align internal policy SOPs and branch checklists with this ${circular.department.code} directive effective ${circular.formattedEffectiveDate}.',
      deadlineText: circular.formattedDeadline != null
          ? '${circular.formattedDeadline!} (5:00 PM BST)'
          : null,
      generatedAt: DateTime.now(),
      isLiveGenerated: false,
    );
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
