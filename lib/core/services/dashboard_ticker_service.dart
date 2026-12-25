import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/circulars/models/circular_model.dart';
import '../../features/dashboard/models/dashboard_metric.dart';
import '../../features/news/models/news_article_model.dart';

/// Generates, caches, and shuffles crisp 1-line AI banking highlights for the
/// top TV-style Dashboard marquee ticker bar.
class DashboardTickerService {
  DashboardTickerService({http.Client? client})
      : _client = client ?? http.Client();

  static const String _apiKey = String.fromEnvironment('GEMINI_API_KEY');
  static const String _model = String.fromEnvironment(
    'GEMINI_MODEL',
    defaultValue: 'gemini-3.8-flash',
  );

  static const String _cacheKey = 'dashboard_ai_ticker_items_v1';
  static const String _cacheTimeKey = 'dashboard_ai_ticker_ts_v1';
  static const Duration _cacheTtl = Duration(hours: 4);

  final http.Client _client;
  final Random _random = Random();

  static bool get hasApiKey => _apiKey.trim().isNotEmpty;

  Future<List<String>> getHighlights({
    required List<DashboardMetric> metrics,
    required List<CircularModel> circulars,
    required List<NewsArticleModel> news,
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh) {
      final cached = await _readFreshCache();
      if (cached != null && cached.isNotEmpty) {
        return _shuffled(cached);
      }
    }

    List<String>? generated;
    if (hasApiKey) {
      generated = await _fetchFromGemini(
        metrics: metrics,
        circulars: circulars,
        news: news,
      );
    }

    final items = (generated != null && generated.length >= 4)
        ? generated
        : buildFallbackHighlights(
            metrics: metrics,
            circulars: circulars,
            news: news,
          );

    await _saveCache(items);
    return _shuffled(items);
  }

  List<String> _shuffled(List<String> source) {
    final copy = List<String>.from(source);
    copy.shuffle(_random);
    return copy;
  }

  Future<List<String>?> _readFreshCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final tsMs = prefs.getInt(_cacheTimeKey);
      final raw = prefs.getString(_cacheKey);
      if (tsMs == null || raw == null || raw.isEmpty) return null;
      final age = DateTime.now().difference(
        DateTime.fromMillisecondsSinceEpoch(tsMs),
      );
      if (age > _cacheTtl) return null;
      final decoded = jsonDecode(raw) as List<dynamic>;
      final list = decoded
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList(growable: false);
      return list.isEmpty ? null : list;
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveCache(List<String> items) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cacheKey, jsonEncode(items));
      await prefs.setInt(
        _cacheTimeKey,
        DateTime.now().millisecondsSinceEpoch,
      );
    } catch (_) {
      // Cache persistence is best-effort.
    }
  }

  Future<List<String>?> _fetchFromGemini({
    required List<DashboardMetric> metrics,
    required List<CircularModel> circulars,
    required List<NewsArticleModel> news,
  }) async {
    try {
      final metricLines = metrics
          .take(7)
          .map((m) => '${m.title}: ${m.value} (${m.deltaText})')
          .join('; ');
      final circularLines = circulars
          .take(5)
          .map((c) => '${c.circularNumber} [${c.department.code}]: ${c.title}')
          .join(' | ');
      final newsLines = news
          .take(4)
          .map((n) => '${n.headline} (${n.source})')
          .join(' | ');

      final prompt = '''
You are an executive treasury briefing editor for Bangladesh commercial banks.
Based on today's Bangladesh Bank indicators, circulars, and headlines, write 7 crisp, 1-line TV breaking-news ticker highlights.
Format each line cleanly as: "SHORT UPPERCASE TAG — concise insight with exact figures"
Keep every item under 95 characters. Return ONLY a JSON array of 7 strings, no markdown fences.

Indicators: $metricLines
Circulars: $circularLines
News: $newsLines
''';

      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/'
        '$_model:generateContent?key=${_apiKey.trim()}',
      );
      final resp = await _client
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
                'temperature': 0.75,
                'responseMimeType': 'application/json',
              },
            }),
          )
          .timeout(const Duration(seconds: 10));

      if (resp.statusCode != 200) return null;
      final body = jsonDecode(resp.body) as Map<String, dynamic>;
      final candidates = body['candidates'] as List<dynamic>?;
      if (candidates == null || candidates.isEmpty) return null;
      final content = candidates.first['content'] as Map<String, dynamic>?;
      final parts = content?['parts'] as List<dynamic>?;
      final rawText = parts?.firstOrNull?['text'] as String?;
      if (rawText == null || rawText.trim().isEmpty) return null;

      final cleaned = rawText
          .trim()
          .replaceAll(RegExp(r'^```(?:json)?\s*'), '')
          .replaceAll(RegExp(r'\s*```$'), '');
      final parsed = jsonDecode(cleaned) as List<dynamic>;
      return parsed
          .map((e) => e.toString().replaceAll(RegExp(r'\s+'), ' ').trim())
          .where((e) => e.isNotEmpty)
          .take(8)
          .toList(growable: false);
    } catch (_) {
      return null;
    }
  }

  /// Rich, realistic fallback highlights synthesized from current dashboard,
  /// circular, and news snapshots when offline or without GEMINI_API_KEY.
  static List<String> buildFallbackHighlights({
    required List<DashboardMetric> metrics,
    required List<CircularModel> circulars,
    required List<NewsArticleModel> news,
  }) {
    String metricVal(String id, String fallback) {
      for (final m in metrics) {
        if (m.id == id) return m.value;
      }
      return fallback;
    }

    final repo = metricVal('policy_rate_repo', '10.00%');
    final callMoney = metricVal('call_money_rate', '9.85%');
    final usdBdt = metricVal('usd_bdt_interbank', '৳120.00');
    final reserve = metricVal('forex_reserve_bpm6', '\$20.15B');
    final remittance = metricVal('monthly_remittance', '\$2.40B');
    final inflation = metricVal('inflation_p2p', '9.92%');
    final tbill = metricVal('tbill_91d_yield', '11.65%');

    final latestCircular = circulars.isNotEmpty ? circulars.first : null;
    final topNews = news.isNotEmpty ? news.first : null;

    return [
      'POLICY RATE HOLDS AT $repo — Call Money eases to $callMoney within BB corridor',
      if (latestCircular != null)
        'NEW ${latestCircular.circularNumber.toUpperCase()} — ${latestCircular.title}',
      'FX RESERVE AT $reserve (BPM6) — Remittance inflow surges to $remittance',
      'USD/BDT STEADY AT $usdBdt — 91D T-Bill cut-off yield firms to $tbill',
      'INFLATION COOLS TO $inflation — ALCO desks reprice floating corporate spreads',
      'BRPD CIRCULAR NO. 14 — Quarterly CL provisioning certification due 31 Dec',
      if (topNews != null) 'MARKET BRIEF — ${topNews.headline}',
    ];
  }
}
