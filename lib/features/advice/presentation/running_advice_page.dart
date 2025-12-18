// lib/features/advice/presentation/running_advice_page.dart

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../garmin/application/garmin_stream_controller.dart';
import '../../garmin/data/garmin_watch_service.dart';
import '../../garmin/domain/garmin_sensor_format.dart';
import '../application/advice_service.dart';
import '../domain/running_progress.dart';
import '../../llm/data/openai_tts_service.dart';

class RunningAdvicePage extends StatefulWidget {
  const RunningAdvicePage({super.key});

  @override
  State<RunningAdvicePage> createState() => _RunningAdvicePageState();
}

class _RunningAdvicePageState extends State<RunningAdvicePage> {
  // 가민 스트림
  late final GarminStreamController _garminController;
  StreamSubscription<GarminSensorFormat>? _garminSub;
  GarminSensorFormat _latestSensor = GarminSensorFormat(
    hr: null,
    speedMps: null,
  );
  bool _garminConnected = false;

  // GPS / 러닝 상태
  bool _isRunning = false;
  double _targetDistanceKm = 5.0;
  double _distanceKm = 0.0;
  Position? _lastPosition;
  StreamSubscription<Position>? _gpsSub;

  final TextEditingController _targetController = TextEditingController(
    text: '5.0',
  );

  // 조언 생성
  bool _isGeneratingAdvice = false;
  String? _adviceText;

  // FSM + 스토리 + 프로필 + LLM + TTS
  late final AdviceService _adviceService;
  late final OpenAiTtsService _ttsService;

  // 유저 식별용 ID (일단 로컬 고정값)
  static const String _userId = 'local-user';

  @override
  void initState() {
    super.initState();

    _garminController = GarminStreamController(GarminWatchService());
    _adviceService = AdviceService();
    _ttsService = OpenAiTtsService();

    _initGarmin();
  }

  Future<void> _initGarmin() async {
    await _garminController.init();
    if (!mounted) return;

    setState(() {
      _garminConnected = _garminController.isConnected;
    });

    _garminSub = _garminController.sensorStream.listen((sample) {
      if (!mounted) return;
      setState(() {
        _latestSensor = sample;
      });
    });
  }

  @override
  void dispose() {
    _garminSub?.cancel();
    _gpsSub?.cancel();
    _garminController.dispose();
    _targetController.dispose();
    super.dispose();
  }

  Future<void> _toggleRun() async {
    if (_isRunning) {
      // 🔴 운동 종료
      await _gpsSub?.cancel();
      _gpsSub = null;
      setState(() {
        _isRunning = false;
        _lastPosition = null;
      });
      return;
    }

    // 🟢 운동 시작
    // 계획 거리 파싱
    final input = _targetController.text.trim();
    final parsed = double.tryParse(input);
    _targetDistanceKm = (parsed != null && parsed > 0) ? parsed : 5.0;

    // FSM 초기화
    try {
      await _adviceService.startNewRun(totalDistanceKm: _targetDistanceKm);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('러닝 준비 중 오류가 발생했습니다: $e')));
      return;
    }

    // GPS 권한 확인/요청
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('위치 서비스가 꺼져 있습니다. 활성화해 주세요.')),
      );
      return;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('위치 권한이 필요합니다. 설정에서 허용해 주세요.')),
      );
      return;
    }

    // 상태 초기화
    setState(() {
      _isRunning = true;
      _distanceKm = 0.0;
      _lastPosition = null;
      _adviceText = null;
    });

    // 위치 스트림 구독
    _gpsSub =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.best,
            distanceFilter: 1, // 최소 1m 이동마다 콜백
          ),
        ).listen((pos) {
          if (!mounted) return;

          if (_lastPosition != null) {
            final dMeters = Geolocator.distanceBetween(
              _lastPosition!.latitude,
              _lastPosition!.longitude,
              pos.latitude,
              pos.longitude,
            );
            _distanceKm += dMeters / 1000.0;
          }

          _lastPosition = pos;

          setState(() {
            // distance 업데이트 반영
          });
        });
  }

  Future<void> _generateAdviceAndSpeak() async {
    if (_isGeneratingAdvice) return;

    // 심박이 없으면 FSM이 의미 있는 상태를 만들기 어렵기 때문에 간단히 막아줌
    if (_latestSensor.hr == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('심박 데이터가 아직 들어오지 않았어요. 잠시만 기다렸다가 다시 시도해 주세요.'),
        ),
      );
      return;
    }

    setState(() {
      _isGeneratingAdvice = true;
    });

    try {
      final progress = RunningProgress(
        totalDistanceKm: _targetDistanceKm,
        currentDistanceKm: _distanceKm,
      );

      final result = await _adviceService.generateAdviceWithTtsMeta(
        userId: _userId,
        progress: progress,
        currentHr: _latestSensor.hr!, // 위에서 null 체크했으므로 !
      );

      if (!mounted) return;

      setState(() {
        _adviceText = result.adviceText;
      });

      // TTS 재생
      await _ttsService.speak(
        text: result.adviceText,
        voice: 'alloy', // 고정 보이스 사용 → 러닝 세션 내 일관된 목소리
        speed: 0.95, // 약간만 느리게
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
        _isGeneratingAdvice = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final kmh = _latestSensor.speedKmh;
    final paceMinPerKm = _latestSensor.paceMinPerKm;

    String paceStr;
    if (paceMinPerKm == null) {
      paceStr = '--:-- /km';
    } else {
      final totalSec = (paceMinPerKm * 60).round();
      final m = totalSec ~/ 60;
      final s = totalSec % 60;
      final sStr = s < 10 ? '0$s' : '$s';
      paceStr = '$m:$sStr /km';
    }

    final progress = RunningProgress(
      totalDistanceKm: _targetDistanceKm,
      currentDistanceKm: _distanceKm,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('러닝 조언')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // 목표 거리 입력 + 시작/종료 버튼
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _targetController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: '오늘 계획 거리 (km)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed: _toggleRun,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _isRunning ? Colors.red : Colors.green,
                  ),
                  child: Text(_isRunning ? '운동 종료' : '운동 시작'),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // 가민 연결 상태
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  _garminConnected ? Icons.watch_rounded : Icons.watch_off,
                  color: _garminConnected ? Colors.green : Colors.grey,
                ),
                const SizedBox(width: 8),
                Text(
                  _garminConnected ? '가민 연결됨' : '가민 미연결',
                  style: const TextStyle(fontSize: 14),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // 거리 / 진행도
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text(
                      '누적 거리: ${_distanceKm.toStringAsFixed(2)} km',
                      style: const TextStyle(fontSize: 20),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '목표 거리: ${_targetDistanceKm.toStringAsFixed(2)} km',
                      style: const TextStyle(fontSize: 14),
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: progress.ratio,
                      minHeight: 8,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '진행도: ${progress.percent.toString()}%',
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 심박 / 속도 / 페이스
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text(
                      _latestSensor.hr == null
                          ? '심박수: -- bpm'
                          : '심박수: ${_latestSensor.hr} bpm',
                      style: const TextStyle(fontSize: 20),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      kmh == null
                          ? '속도: -- km/h'
                          : '속도: ${kmh.toStringAsFixed(1)} km/h',
                      style: const TextStyle(fontSize: 18),
                    ),
                    const SizedBox(height: 8),
                    Text('페이스: $paceStr', style: const TextStyle(fontSize: 18)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // 조언 생성 + 듣기 버튼
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isGeneratingAdvice || !_isRunning
                    ? null
                    : _generateAdviceAndSpeak,
                icon: _isGeneratingAdvice
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.record_voice_over_outlined),
                label: Text(_isGeneratingAdvice ? '조언 생성 중...' : '조언 생성 및 듣기'),
              ),
            ),
            const SizedBox(height: 16),

            // 조언 텍스트 표시 (디버그/참고용)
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
