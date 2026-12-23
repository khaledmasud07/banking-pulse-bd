import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/repositories_provider.dart';
import '../models/pdf_annotation_models.dart';

@immutable
class CircularAnnotationsState {
  const CircularAnnotationsState({
    this.highlights = const [],
    this.notes = const [],
    this.isLoaded = false,
  });

  final List<PdfHighlightModel> highlights;
  final List<PdfNoteModel> notes;
  final bool isLoaded;

  int get totalCount => highlights.length + notes.length;

  CircularAnnotationsState copyWith({
    List<PdfHighlightModel>? highlights,
    List<PdfNoteModel>? notes,
    bool? isLoaded,
  }) {
    return CircularAnnotationsState(
      highlights: highlights ?? this.highlights,
      notes: notes ?? this.notes,
      isLoaded: isLoaded ?? this.isLoaded,
    );
  }
}

/// Riverpod store managing PDF highlights and personal notes per `circularId`,
/// persisted locally via `SharedPreferences`.
class PdfAnnotationsNotifier
    extends Notifier<Map<String, CircularAnnotationsState>> {
  @override
  Map<String, CircularAnnotationsState> build() => const {};

  String _highlightsKey(String circularId) => 'pdf_highlights_$circularId';
  String _notesKey(String circularId) => 'pdf_notes_$circularId';

  CircularAnnotationsState forCircular(String circularId) {
    return state[circularId] ?? const CircularAnnotationsState();
  }

  /// Lazily loads persisted highlights and notes for [circularId].
  Future<void> ensureLoaded(String circularId) async {
    if (state[circularId]?.isLoaded == true) return;
    final prefs = await SharedPreferences.getInstance();
    final rawHighlights = prefs.getString(_highlightsKey(circularId));
    final rawNotes = prefs.getString(_notesKey(circularId));

    final highlights = _decodeList(
      rawHighlights,
      PdfHighlightModel.fromJson,
    );
    final notes = _decodeList(
      rawNotes,
      PdfNoteModel.fromJson,
    );

    state = {
      ...state,
      circularId: CircularAnnotationsState(
        highlights: highlights,
        notes: notes,
        isLoaded: true,
      ),
    };
  }

  List<T> _decodeList<T>(
    String? raw,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(fromJson)
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  Future<void> _persist(String circularId, CircularAnnotationsState next) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _highlightsKey(circularId),
      jsonEncode(next.highlights.map((e) => e.toJson()).toList()),
    );
    await prefs.setString(
      _notesKey(circularId),
      jsonEncode(next.notes.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> addHighlight({
    required String circularId,
    required int pageNumber,
    required String snippet,
    required HighlightPaletteColor color,
    String? note,
  }) async {
    final current = forCircular(circularId);
    final id = 'hl_${DateTime.now().microsecondsSinceEpoch}';
    final trimmedNote = note?.trim();

    final highlight = PdfHighlightModel(
      id: id,
      circularId: circularId,
      pageNumber: pageNumber,
      snippet: snippet.trim(),
      color: color,
      createdAt: DateTime.now(),
      note: (trimmedNote != null && trimmedNote.isNotEmpty) ? trimmedNote : null,
    );

    final nextNotes = List<PdfNoteModel>.from(current.notes);
    if (trimmedNote != null && trimmedNote.isNotEmpty) {
      nextNotes.insert(
        0,
        PdfNoteModel(
          id: 'note_${DateTime.now().microsecondsSinceEpoch}',
          circularId: circularId,
          pageNumber: pageNumber,
          content: trimmedNote,
          createdAt: DateTime.now(),
          color: color,
          linkedHighlightId: id,
        ),
      );
    }

    final next = current.copyWith(
      highlights: [highlight, ...current.highlights],
      notes: nextNotes,
      isLoaded: true,
    );
    state = {...state, circularId: next};
    await _persist(circularId, next);
    await ref.read(userSyncRepositoryProvider).syncHighlight(highlight);
  }

  Future<void> attachNoteToHighlight({
    required String circularId,
    required String highlightId,
    required String content,
  }) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return;

    final current = forCircular(circularId);
    PdfHighlightModel? target;
    final updatedHighlights = current.highlights.map((h) {
      if (h.id == highlightId) {
        target = h.copyWith(note: trimmed);
        return target!;
      }
      return h;
    }).toList(growable: false);

    final noteEntry = PdfNoteModel(
      id: 'note_${DateTime.now().microsecondsSinceEpoch}',
      circularId: circularId,
      pageNumber: target?.pageNumber ?? 1,
      content: trimmed,
      createdAt: DateTime.now(),
      color: target?.color ?? HighlightPaletteColor.blue,
      linkedHighlightId: highlightId,
    );

    final next = current.copyWith(
      highlights: updatedHighlights,
      notes: [noteEntry, ...current.notes],
      isLoaded: true,
    );
    state = {...state, circularId: next};
    await _persist(circularId, next);
  }

  Future<void> addPageNote({
    required String circularId,
    required int pageNumber,
    required String content,
    HighlightPaletteColor color = HighlightPaletteColor.blue,
  }) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return;

    final current = forCircular(circularId);
    final note = PdfNoteModel(
      id: 'note_${DateTime.now().microsecondsSinceEpoch}',
      circularId: circularId,
      pageNumber: pageNumber,
      content: trimmed,
      createdAt: DateTime.now(),
      color: color,
    );

    final next = current.copyWith(
      notes: [note, ...current.notes],
      isLoaded: true,
    );
    state = {...state, circularId: next};
    await _persist(circularId, next);
    await ref.read(userSyncRepositoryProvider).syncNote(note);
  }

  Future<void> deleteHighlight(String circularId, String highlightId) async {
    final current = forCircular(circularId);
    final next = current.copyWith(
      highlights: current.highlights
          .where((h) => h.id != highlightId)
          .toList(growable: false),
      notes: current.notes
          .where((n) => n.linkedHighlightId != highlightId)
          .toList(growable: false),
      isLoaded: true,
    );
    state = {...state, circularId: next};
    await _persist(circularId, next);
  }

  Future<void> deleteNote(String circularId, String noteId) async {
    final current = forCircular(circularId);
    final next = current.copyWith(
      notes: current.notes.where((n) => n.id != noteId).toList(growable: false),
      isLoaded: true,
    );
    state = {...state, circularId: next};
    await _persist(circularId, next);
  }
}

final pdfAnnotationsProvider = NotifierProvider<PdfAnnotationsNotifier,
    Map<String, CircularAnnotationsState>>(
  PdfAnnotationsNotifier.new,
);
