import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/dashboard/data/mock_policy_data.dart';
import '../../features/dashboard/models/policy_models.dart';
import '../services/supabase_config.dart';

/// Fetches Bangladesh Bank MPS cycles & MoF National Budgets from Supabase
/// with fast SharedPreferences caching and rich offline fallback.
class PolicyRepository {
  PolicyRepository({SupabaseClient? client}) : _overrideClient = client;

  final SupabaseClient? _overrideClient;

  static const String _mpsCacheKey = 'cached_mps_statements_v1';
  static const String _fiscalCacheKey = 'cached_fiscal_budgets_v1';

  SupabaseClient? get _client => _overrideClient ?? SupabaseConfig.clientOrNull;

  Future<List<MonetaryPolicyStatement>> readCachedMps() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_mpsCacheKey);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(MonetaryPolicyStatement.fromJson)
          .where((e) => e.cycleKey.isNotEmpty)
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  Future<void> _writeCachedMps(List<MonetaryPolicyStatement> items) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _mpsCacheKey,
        jsonEncode(items.map((e) => e.toJson()).toList(growable: false)),
      );
    } catch (_) {}
  }

  Future<List<FiscalPolicyBudget>> readCachedFiscal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_fiscalCacheKey);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(FiscalPolicyBudget.fromJson)
          .where((e) => e.fyKey.isNotEmpty)
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  Future<void> _writeCachedFiscal(List<FiscalPolicyBudget> items) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _fiscalCacheKey,
        jsonEncode(items.map((e) => e.toJson()).toList(growable: false)),
      );
    } catch (_) {}
  }

  Future<List<MonetaryPolicyStatement>> fetchMonetaryStatements() async {
    final client = _client;
    if (client == null) {
      final cached = await readCachedMps();
      return cached.isNotEmpty ? cached : MockPolicyData.monetaryStatements;
    }

    try {
      final rows = await client
          .from('monetary_policy_statements')
          .select()
          .order('display_order', ascending: true);
      if (rows.isEmpty) return MockPolicyData.monetaryStatements;
      final parsed = rows
          .map((r) => MonetaryPolicyStatement.fromJson(Map<String, dynamic>.from(r)))
          .toList(growable: false);
      await _writeCachedMps(parsed);
      return parsed;
    } catch (_) {
      final cached = await readCachedMps();
      return cached.isNotEmpty ? cached : MockPolicyData.monetaryStatements;
    }
  }

  Future<List<FiscalPolicyBudget>> fetchFiscalBudgets() async {
    final client = _client;
    if (client == null) {
      final cached = await readCachedFiscal();
      return cached.isNotEmpty ? cached : MockPolicyData.fiscalBudgets;
    }

    try {
      final rows = await client
          .from('fiscal_policy_budgets')
          .select()
          .order('display_order', ascending: true);
      if (rows.isEmpty) return MockPolicyData.fiscalBudgets;
      final parsed = rows
          .map((r) => FiscalPolicyBudget.fromJson(Map<String, dynamic>.from(r)))
          .toList(growable: false);
      await _writeCachedFiscal(parsed);
      return parsed;
    } catch (_) {
      final cached = await readCachedFiscal();
      return cached.isNotEmpty ? cached : MockPolicyData.fiscalBudgets;
    }
  }
}
