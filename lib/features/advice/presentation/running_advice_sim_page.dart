// lib/features/advice/presentation/running_advice_sim_page.dart

import 'package:flutter/material.dart';

import '../application/advice_service.dart';
import '../domain/running_progress.dart';
import '../../llm/data/openai_tts_service.dart';

class RunningAdviceSimPage extends StatefulWidget {
  const RunningAdviceSimPage({super.key});

  @override
  State<RunningAdviceSimPage> createState() => _RunningAdviceSimPageState();
}

class _RunningAdviceSimPageState extends State<RunningAdviceSimPage> {
  static const String _userId = 'local-user';

  // 5km 러닝 가정
  double _targetDistanceKm = 5.0;

  // 슬라이더 값
  double _hrSlider = 90.0; // 60 ~ 220
  double _progressSlider = 0.0; // 0 ~ 120 (%)

  bool _isRunning = false;
  bool _isGenerating = false;

  String? _adviceText;

  late final AdviceService _adviceService;
  late final OpenAiTtsService _ttsService;

  @override
  void initState() {
    super.initState();
    _adviceService = AdviceService();
    _ttsService = OpenAiTtsService();
  }

  Future<void> _startRun() async {
    try {
      await _adviceService.startNewRun(totalDistanceKm: _targetDistanceKm);
      setState(() {
        _isRunning = true;
        _adviceText = null;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('시뮬레이션 러닝 준비 중 오류: $e')));
    }
  }

  Future<void> _generateAdviceAndSpeak() async {
    if (_isGenerating || !_isRunning) return;

    setState(() {
      _isGenerating = true;
    });

    try {
      // 슬라이더는 0~120%, LLM에는 0~100%까지만 반영
      final cappedPercent = _progressSlider.clamp(0.0, 100.0);
      final cappedRatio = cappedPercent / 100.0;

      final currentDistanceKm = _targetDistanceKm * cappedRatio;

      final progress = RunningProgress(
        totalDistanceKm: _targetDistanceKm,
        currentDistanceKm: currentDistanceKm,
      );

      final result = await _adviceService.generateAdviceWithTtsMeta(
        userId: _userId,
        progress: progress,
        currentHr: _hrSlider.round(),
      );

      if (!mounted) return;

      setState(() {
        _adviceText = result.adviceText;
      });

      await _ttsService.speak(
        text: result.adviceText,
        voice: 'alloy',
        speed: 0.95,
        instructions: result.ttsInstructions,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _adviceText = '조언 생성/재생 중 오류가 발생했습니다: $e';
      });
    } finally {
      if (!mounted) return;
      setState(() {
        _isGenerating = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final displayPercent = _progressSlider.round();

    return Scaffold(
      appBar: AppBar(title: const Text('러닝 조언 시뮬레이터')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // 심박 슬라이더
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '심박 (bpm)',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${_hrSlider.round()} bpm',
                      style: const TextStyle(fontSize: 20),
                    ),
                    Slider(
                      min: 60,
                      max: 220,
                      divisions: 160,
                      value: _hrSlider,
                      label: '${_hrSlider.round()}',
                      onChanged: (v) {
                        setState(() {
                          _hrSlider = v;
                        });
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 진행도 슬라이더
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '진행도 (%)',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '$displayPercent%',
                      style: const TextStyle(fontSize: 20),
                    ),
                    Slider(
                      min: 0,
                      max: 120,
                      divisions: 120,
                      value: _progressSlider,
                      label: '$displayPercent%',
                      onChanged: (v) {
                        setState(() {
                          _progressSlider = v;
                        });
                      },
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '0%는 시작 직후, 100%는 목표 거리 도달, 120%는 초과 달리기 상황을 가정합니다.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface.withOpacity(0.6),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // 운동 시작 버튼
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _startRun,
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(_isRunning ? '시뮬레이션 다시 시작' : '시뮬레이션 운동 시작'),
              ),
            ),
            const SizedBox(height: 16),

            // 조언 생성 + 듣기 버튼
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isGenerating || !_isRunning
                    ? null
                    : _generateAdviceAndSpeak,
                icon: _isGenerating
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.record_voice_over_outlined),
                label: Text(_isGenerating ? '조언 생성 중...' : '조언 생성 및 듣기'),
              ),
            ),
            const SizedBox(height: 16),

            // 조언 내용 텍스트
            if (_adviceText != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: Colors.grey.shade100,
                ),
                child: Text(_adviceText!, style: const TextStyle(fontSize: 16)),
              ),
          ],
        ),
      ),
    );
  }
}
