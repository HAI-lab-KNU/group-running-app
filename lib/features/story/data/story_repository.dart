// lib/features/story/data/story_repository.dart

// 🔧 나중에 NAS/서버로 옮길 때는 StoryRepository를 HTTP 호출로 구현한 RemoteStoryRepository로 교체하면 됨. UI/서비스 로직은 그대로.
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/narrative_plot.dart';

class StoryRepository {
  static const _prefsKeyPrefix = 'story_plots_';

  Future<void> savePlot({
    required String userId,
    required NarrativePlot plot,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '$_prefsKeyPrefix$userId';

    final list = prefs.getStringList(key) ?? [];
    list.add(jsonEncode(plot.toJson()));
    await prefs.setStringList(key, list);
  }

  Future<List<NarrativePlot>> getPlots(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '$_prefsKeyPrefix$userId';

    final list = prefs.getStringList(key) ?? [];
    return list
        .map(
          (s) => NarrativePlot.fromJson(jsonDecode(s) as Map<String, dynamic>),
        )
        .toList();
  }

  Future<NarrativePlot?> getLastPlot(String userId) async {
    final all = await getPlots(userId);
    if (all.isEmpty) return null;
    return all.last;
  }

  Future<void> clearPlots(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '$_prefsKeyPrefix$userId';
    await prefs.remove(key);
  }
}
