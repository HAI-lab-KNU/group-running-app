// lib/features/memory/data/memory_repository.dart
import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/memory_entry.dart';

abstract class MemoryRepository {
  Future<void> save(MemoryEntry entry);
  Future<List<MemoryEntry>> getAllForUser(String userId);
  Future<List<MemoryEntry>> searchSimilar({
    required String userId,
    required List<double> queryEmbedding,
    int topK = 5,
  });
  Future<void> clearForUser(String userId);
}

/// 앱 내 로컬 저장 구현체
class LocalMemoryRepository implements MemoryRepository {
  static const _prefsKeyPrefix = 'memory_entries_';

  @override
  Future<void> save(MemoryEntry entry) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '$_prefsKeyPrefix${entry.userId}';

    final jsonList = prefs.getStringList(key) ?? [];
    jsonList.add(jsonEncode(entry.toJson()));

    await prefs.setStringList(key, jsonList);
  }

  @override
  Future<List<MemoryEntry>> getAllForUser(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '$_prefsKeyPrefix$userId';

    final jsonList = prefs.getStringList(key) ?? [];
    return jsonList
        .map((s) => MemoryEntry.fromJson(jsonDecode(s) as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> clearForUser(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '$_prefsKeyPrefix$userId';
    await prefs.remove(key);
  }

  @override
  Future<List<MemoryEntry>> searchSimilar({
    required String userId,
    required List<double> queryEmbedding,
    int topK = 5,
  }) async {
    final all = await getAllForUser(userId);
    if (all.isEmpty) return [];

    final scored = <_ScoredMemory>[];

    for (final entry in all) {
      final score = _cosineSimilarity(queryEmbedding, entry.embedding);
      scored.add(_ScoredMemory(entry, score));
    }

    scored.sort((a, b) => b.score.compareTo(a.score));
    return scored.take(min(topK, scored.length)).map((e) => e.entry).toList();
  }
}

class _ScoredMemory {
  final MemoryEntry entry;
  final double score;
  _ScoredMemory(this.entry, this.score);
}

double _cosineSimilarity(List<double> a, List<double> b) {
  final len = min(a.length, b.length);
  double dot = 0;
  double normA = 0;
  double normB = 0;

  for (var i = 0; i < len; i++) {
    final x = a[i];
    final y = b[i];
    dot += x * y;
    normA += x * x;
    normB += y * y;
  }

  if (normA == 0 || normB == 0) return 0.0;
  return dot / (sqrt(normA) * sqrt(normB));
}
