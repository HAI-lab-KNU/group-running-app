// lib/features/story/application/story_service.dart
import '../data/story_repository.dart';
import '../data/story_plot_agent.dart';
import '../domain/narrative_plot.dart';

import '../../memory/data/memory_repository.dart';
import '../../memory/data/embedding_service.dart';
import '../../memory/domain/memory_entry.dart';

class StoryService {
  final StoryRepository _repo;
  final StoryPlotAgent _agent;
  final MemoryRepository _memoryRepo;
  final EmbeddingService _embedding;

  StoryService({
    StoryRepository? repository,
    StoryPlotAgent? agent,
    MemoryRepository? memoryRepository,
    EmbeddingService? embeddingService,
  }) : _repo = repository ?? StoryRepository(),
       _agent = agent ?? StoryPlotAgent(),
       _memoryRepo = memoryRepository ?? LocalMemoryRepository(),
       _embedding = embeddingService ?? EmbeddingService();

  /// 이전 스토리들을 참고해서 새 플롯을 만들고 저장한 뒤,
  /// 이번 러닝 세션의 메모리를 "이 스토리 정보"로 초기화한다.
  Future<NarrativePlot> generateAndSaveStory({
    required String userId,
    required String runnerName,
    required double distanceKm,
    required String difficulty,
    String? theme,
    String? customGoal,
  }) async {
    // 1) 이전 스토리 불러오기
    final previousPlots = await _repo.getPlots(userId);

    // 2) LLM으로 새 스토리 플롯 생성
    final plot = await _agent.generatePlot(
      theme: theme,
      previousPlots: previousPlots,
    );

    // 3) 스토리 히스토리에 저장
    await _repo.savePlot(userId: userId, plot: plot);

    // 4) 이번 러닝 세션 메모리를 "새 스토리로 초기화"
    await _resetRunMemoryWithStory(userId, plot);

    return plot;
  }

  Future<NarrativePlot?> getLastStory(String userId) {
    return _repo.getLastPlot(userId);
  }

  // 편의 메서드: 기존 UI에서 사용하던 이름들과 호환시키기 위한 래퍼
  Future<NarrativePlot?> getLastPlot(String userId) {
    return getLastStory(userId);
  }

  Future<void> clearAllStories(String userId) async {
    await _repo.clearPlots(userId);
  }

  // --- 내부 유틸: 이번 러닝 메모리를 스토리로 초기화 ---

  Future<void> _resetRunMemoryWithStory(
    String userId,
    NarrativePlot plot,
  ) async {
    // 1) 이전 러닝 메모리 완전히 삭제
    await _memoryRepo.clearForUser(userId);

    // 2) 이번 스토리를 요약한 문장 몇 개를 메모리에 심기
    final now = DateTime.now();

    final chunks = <String>[
      '이번 러닝의 테마는 "${plot.theme}" 이고, 목표는 "${plot.goalSummary}" 이다.',
      '모험의 시작 단계: ${plot.introStage.description}',
      '모험 단계: ${plot.adventureStage.description}',
      '보상 단계: ${plot.rewardStage.description}',
    ];

    for (final content in chunks) {
      final embedding = await _embedding.embedText(content);

      final entry = MemoryEntry(
        id: _genId(),
        userId: userId,
        role: MemoryRole.assistant,
        content: content,
        embedding: embedding,
        createdAt: now,
      );

      await _memoryRepo.save(entry);
    }
  }

  String _genId() {
    final ts = DateTime.now().microsecondsSinceEpoch;
    return 'story-$ts-${_randSuffix()}';
  }

  /// 편의 메서드: 간단한 호출로 스토리 생성/저장을 수행
  /// 기존 `generateAndSaveStory`의 모든 파라미터를 UI에서 제공하지 않기 때문에
  /// 기본값(runnerName/distanceKm/difficulty)을 사용합니다.
  Future<NarrativePlot> generateAndSavePlot({
    required String userId,
    String? optionalTheme,
  }) {
    const runnerName = 'Runner';
    const distanceKm = 5.0;
    const difficulty = 'normal';

    return generateAndSaveStory(
      userId: userId,
      runnerName: runnerName,
      distanceKm: distanceKm,
      difficulty: difficulty,
      theme: optionalTheme,
    );
  }

  int _counter = 0;
  String _randSuffix() {
    _counter++;
    return _counter.toString();
  }
}
