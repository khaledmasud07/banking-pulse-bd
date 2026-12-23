import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/pdf_viewer/models/pdf_annotation_models.dart';
import '../services/supabase_config.dart';

/// Best-effort Supabase cloud sync for authenticated user data
/// (`user_bookmarks`, `user_pdf_annotations`, `user_deadline_status`).
///
/// Silently no-ops when Supabase is unconfigured, offline, or signed out so
/// local `SharedPreferences` storage remains instant and authoritative.
class UserSyncRepository {
  UserSyncRepository({SupabaseClient? client}) : _overrideClient = client;

  final SupabaseClient? _overrideClient;

  SupabaseClient? get _client => _overrideClient ?? SupabaseConfig.clientOrNull;

  String? get _userId => _client?.auth.currentUser?.id;

  bool get canSync => _client != null && _userId != null;

  Future<void> syncBookmark({
    required String itemType,
    required String itemId,
    required bool saved,
  }) async {
    final client = _client;
    final userId = _userId;
    if (client == null || userId == null) return;

    try {
      final col = itemType == 'circular' ? 'circular_id' : 'news_id';
      if (saved) {
        await client.from('user_bookmarks').insert({
          'user_id': userId,
          'item_type': itemType,
          col: itemId,
        });
      } else {
        await client
            .from('user_bookmarks')
            .delete()
            .eq('user_id', userId)
            .eq(col, itemId);
      }
    } catch (_) {
      // Keep local state resilient if remote sync fails.
    }
  }

  Future<void> syncHighlight(PdfHighlightModel highlight) async {
    final client = _client;
    final userId = _userId;
    if (client == null || userId == null) return;

    try {
      await client.from('user_pdf_annotations').insert({
        'user_id': userId,
        'circular_id': highlight.circularId,
        'annotation_type': 'highlight',
        'page_number': highlight.pageNumber,
        'highlighted_text': highlight.snippet,
        'note_content': highlight.note,
        'color': highlight.color.name,
      });
    } catch (_) {
      // Non-fatal background sync.
    }
  }

  Future<void> syncNote(PdfNoteModel note) async {
    final client = _client;
    final userId = _userId;
    if (client == null || userId == null) return;

    try {
      await client.from('user_pdf_annotations').insert({
        'user_id': userId,
        'circular_id': note.circularId,
        'annotation_type': 'note',
        'page_number': note.pageNumber,
        'note_content': note.content,
        'color': note.color.name,
      });
    } catch (_) {
      // Non-fatal background sync.
    }
  }

  Future<void> syncDeadlineStatus({
    required String circularId,
    required bool isCompleted,
    required bool reminderEnabled,
  }) async {
    final client = _client;
    final userId = _userId;
    if (client == null || userId == null) return;

    try {
      await client.from('user_deadline_status').upsert(
        {
          'user_id': userId,
          'circular_id': circularId,
          'is_completed': isCompleted,
          'reminder_enabled': reminderEnabled,
          'updated_at': DateTime.now().toIso8601String(),
        },
        onConflict: 'user_id,circular_id',
      );
    } catch (_) {
      // Non-fatal background sync.
    }
  }
}
