// lib/features/story/presentation/story_setup_page.dart
import 'package:flutter/material.dart';

import 'package:flutter_garmin_bridge/core/state/app_state.dart' as app_state;
import '../application/story_service.dart';
import '../domain/narrative_plot.dart';

class StorySetupPage extends StatefulWidget {
  const StorySetupPage({super.key});

  @override
  State<StorySetupPage> createState() => _StorySetupPageState();
}

class _StorySetupPageState extends State<StorySetupPage> {
  final _appState = app_state.AppState.instance;
  final _themeController = TextEditingController();

  final _storyService = StoryService();

  NarrativePlot? _currentPlot;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // 이전에 입력해둔 테마 복원
    _themeController.text = _appState.storyTheme;
    _loadLastPlot();
  }

  Future<void> _loadLastPlot() async {
    // userId는 당장은 단일 사용자니까 고정값 사용
    const userId = 'local-user';
    final last = await _storyService.getLastPlot(userId);
    if (!mounted) return;
    setState(() {
      _currentPlot = last;
    });
  }

  @override
  void dispose() {
    // 현재 입력값을 AppState에 저장해두기
    _appState.storyTheme = _themeController.text;
    _themeController.dispose();
    super.dispose();
  }

  Future<void> _generateStory() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      const userId = 'local-user';
      final themeText = _themeController.text.trim();
      final plot = await _storyService.generateAndSavePlot(
        userId: userId,
        // 비어 있으면 "추천 스토리" 모드, 채워져 있으면 테마 기반
        optionalTheme: themeText.isEmpty ? null : themeText,
      );

      if (!mounted) return;
      setState(() {
        _currentPlot = plot;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '스토리 생성 중 오류가 발생했어: $e';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  String _plotToText(NarrativePlot plot) {
    return '''
테마: ${plot.theme}
목표 요약: ${plot.goalSummary}

[모험의 시작]
${plot.introStage.description}

[모험 단계]
${plot.adventureStage.description}

[보상 단계]
${plot.rewardStage.description}
''';
  }

  @override
  Widget build(BuildContext context) {
    final plot = _currentPlot;

    return Scaffold(
      appBar: AppBar(title: const Text('스토리 생성')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: _themeController,
              decoration: const InputDecoration(
                labelText: '스토리 테마 (비워두면 추천 스토리)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _loading ? null : _generateStory,
                icon: _loading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.auto_stories),
                label: Text(_loading ? '스토리 생성 중...' : '스토리 생성'),
              ),
            ),
            const SizedBox(height: 12),
            if (_error != null)
              Text(_error!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 12),
            Expanded(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: plot == null
                    ? const Text(
                        '아직 생성된 스토리가 없습니다.\n위에서 테마를 입력하거나 비워둔 채로 "스토리 생성" 버튼을 눌러보세요.',
                      )
                    : SingleChildScrollView(
                        child: Text(
                          _plotToText(plot),
                          style: const TextStyle(fontSize: 14),
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
