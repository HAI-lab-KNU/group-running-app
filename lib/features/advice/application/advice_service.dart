// lib/features/advice/application/advice_service.dart

import '../../llm/data/llm_api_service.dart';
import '../../story/data/story_repository.dart';
import '../../story/domain/narrative_plot.dart';
import '../../profile/data/profile_repository.dart';
import '../../physical/domain/physical_fsm.dart';
import '../domain/running_progress.dart';

/// TTS 메타까지 함께 담아서 반환하고 싶을 때 쓰는 결과 타입
class AdviceWithTtsMeta {
  /// LLM이 생성한 코칭/내레이션 텍스트
  final String adviceText;

  /// OpenAI TTS에 넘길 instructions 문자열
  /// (말하기 속도, 에너지, 감정, 톤 등을 설명)
  final String ttsInstructions;

  AdviceWithTtsMeta({required this.adviceText, required this.ttsInstructions});
}

class AdviceService {
  final LlmApiService _llm;
  final StoryRepository _storyRepo;
  final ProfileRepository _profileRepo;

  PhysicalFsm? _fsm;

  AdviceService({
    LlmApiService? llmApiService,
    StoryRepository? storyRepository,
    ProfileRepository? profileRepository,
  }) : _llm = llmApiService ?? LlmApiService(),
       _storyRepo = storyRepository ?? StoryRepository(),
       _profileRepo = profileRepository ?? ProfileRepository();

  /// 운동 시작 시 한 번만 호출해서 FSM 초기화
  Future<void> startNewRun({required double totalDistanceKm}) async {
    final profile = await _profileRepo.loadProfile();
    final hrMax = _computeHrMax(profile);

    // FSM은 진행도(progressRatio) + HR 기준으로 상태를 관리
    _fsm = PhysicalFsm(hrMax: hrMax);
  }

  //////////////////////////////////////////////////////////////////////////////
  // 1) 기존 API: 텍스트만 반환 (기존 코드 호환용)
  //////////////////////////////////////////////////////////////////////////////
  Future<String> generateAdvice({
    required String userId,
    required RunningProgress progress,
    required int currentHr,
  }) async {
    final result = await generateAdviceWithTtsMeta(
      userId: userId,
      progress: progress,
      currentHr: currentHr,
    );
    return result.adviceText;
  }

  //////////////////////////////////////////////////////////////////////////////
  // 2) 새로운 API: 텍스트 + TTS instructions 함께 반환
  //////////////////////////////////////////////////////////////////////////////
  ///
  /// - 스토리 / 프로필 불러오고
  /// - 현재 진행도/HR로 FSM 업데이트
  /// - FSM output + 스토리 + 현재 비트 + 진행도로 LLM 프롬프트 구성
  /// - 동시에 TTS instructions 도 생성
  Future<AdviceWithTtsMeta> generateAdviceWithTtsMeta({
    required String userId,
    required RunningProgress progress,
    required int currentHr,
  }) async {
    _ensureInitialized();

    // 1) 스토리 / 프로필
    final NarrativePlot? plot = await _storyRepo.getLastPlot(userId);
    final profile = await _profileRepo.loadProfile();

    // 2) FSM 업데이트 (연속 상태 전이; 진행도 기반)
    final PhysicalFsmOutput fsmOutput = _fsm!.update(
      progressRatio: progress.ratio,
      hrDist: currentHr,
    );

    // 3) 현재 진행도에 해당하는 스토리 비트 찾기
    final NarrativeBeat? currentBeat = _findCurrentBeat(plot, progress);

    // 4) 프롬프트 구성
    final String systemPrompt = _buildSystemPrompt(plot, profile, currentBeat);
    final String userMessage = _buildUserMessage(
      progress,
      currentHr,
      fsmOutput,
    );

    // 5) LLM 호출
    final reply = await _llm.chat(
      systemPrompt: systemPrompt,
      userMessage: userMessage,
    );

    // 6) TTS instructions 생성 (스토리 톤 + FSM 코칭태그 + 진행도 기반)
    final ttsInstructions = _buildTtsInstructions(
      beat: currentBeat,
      fsmOutput: fsmOutput,
      progress: progress,
    );

    return AdviceWithTtsMeta(
      adviceText: reply,
      ttsInstructions: ttsInstructions,
    );
  }

  // --- 내부 유틸 메서드들 -----------------------------------------------------

  void _ensureInitialized() {
    if (_fsm == null) {
      throw StateError(
        'FSM이 초기화되지 않았습니다. 운동 시작 시 startNewRun(...)을 먼저 호출해야 합니다.',
      );
    }
  }

  // HRmax = 208 - 0.7 * age
  int _computeHrMax(BasicProfile? profile) {
    final age = profile?.age;
    if (age != null && age > 0) {
      final double calc = 208 - (0.7 * age);
      return calc.round();
    }
    // 나이 정보 없으면 대략적인 기본값
    return 190;
  }

  /// 현재 진행도(progress.ratio)를 기준으로
  /// 플롯 내 beats 중 어느 구간에 해당하는지 찾아준다.
  ///
  /// - NarrativeBeat의 kmStart/kmEnd는 "스토리 상의 가상 거리"라고 보고,
  ///   전체 beats에서 가장 큰 kmEnd를 storyTotalKm으로 삼는다.
  /// - 진행도 0.0~1.0을 0.0~storyTotalKm에 선형 매핑해서 현재 가상 km를 만든 뒤,
  ///   그 km가 속하는 beat를 선택한다.
  /// - 정확히 속하는 beat가 없으면, 현재 km와 가장 가까운 beat를 반환한다.
  NarrativeBeat? _findCurrentBeat(
    NarrativePlot? plot,
    RunningProgress progress,
  ) {
    if (plot == null) return null;

    final List<NarrativeBeat> beats = [
      ...plot.introStage.beats,
      ...plot.adventureStage.beats,
      ...plot.rewardStage.beats,
    ];

    if (beats.isEmpty) return null;

    // 스토리 내 전체 거리 범위 (가장 큰 kmEnd)
    final double storyTotalKm = beats
        .map((b) => b.kmEnd)
        .fold<double>(0.0, (prev, e) => e > prev ? e : prev);

    if (storyTotalKm <= 0) return null;

    // 현재 진행도를 스토리의 가상 km로 매핑
    final double virtualKm = progress.ratio.clamp(0.0, 1.0) * storyTotalKm;

    // 1차: 구간 안에 정확히 들어가는 beat 찾기
    for (final beat in beats) {
      final start = beat.kmStart;
      final end = beat.kmEnd;
      if (virtualKm >= start && virtualKm <= end) {
        return beat;
      }
    }

    // 2차: 없다면, 중심점과의 거리가 가장 가까운 beat 반환
    NarrativeBeat closest = beats.first;
    double closestDist = double.infinity;
    for (final beat in beats) {
      final center = (beat.kmStart + beat.kmEnd) / 2.0;
      final dist = (center - virtualKm).abs();
      if (dist < closestDist) {
        closestDist = dist;
        closest = beat;
      }
    }
    return closest;
  }

  String _buildSystemPrompt(
    NarrativePlot? plot,
    BasicProfile? profile,
    NarrativeBeat? currentBeat,
  ) {
    final themeSummary = _buildThemeSummary(plot);
    final profileText = _buildProfileText(profile);
    final currentBeatText = _buildCurrentBeatSummary(currentBeat);

    return '''
너는 러너를 위한 "스토리 기반 러닝 코치"이다.

아래에 제공되는 "세계관 및 러닝 목표 요약"은
앱의 스토리 설정 페이지에서 보여주는 내용과 동일한 정보이다.
이 텍스트를 바탕으로 현재 러너가 어떤 세계관에서,
어떤 목표를 위해 달리고 있는지 이해해야 한다.

[세계관 및 러닝 목표 요약]
$themeSummary

[현재 진행 구간의 스토리 비트]
$currentBeatText

[사용자 기본 정보]
$profileText

네가 참고하는 정보:
1) 세계관 및 러닝 목표 요약 (테마, 오늘 러닝의 목표(세계관 속 미션), 단계별 설명)
2) 현재 진행 구간의 스토리 비트: 이 구간의 요약, 톤, 예시 코치 대사
3) 물리 상태 FSM 출력: state 토큰, coachingTags(페이스/호흡/발화/칭찬 등)
4) 러닝 진행도: 전체 거리 대비 현재 진행 비율(%)
5) 사용자 기본 정보

핵심 원칙:
- 심박수·거리 같은 원시 수치는 직접 해석하지 말고,
  coachingTags와 진행도를 통해 러너의 물리적 상태를 추론하라.
- FSM의 state 토큰은 내부 코드값이므로 응답에 직접 언급하지 말고,
  coachingTags만 의미 있는 신호로 사용하라.
- 어떤 행동(페이스 유지/감속/가속/호흡/멘탈·발화 유도 등)을 제안할지는
  coachingTags에 따라 결정하되,
  그 행동을 해야 하는 "이유"와 "상황 설명"은
  반드시 아래의 세계관/목표 정보와 현재 스토리 비트에서 가져와라.

표현 규칙:
- 진행도가 낮은 초기 구간(예: 0~30%)일수록,
  오늘 러닝의 테마와 목표, 주인공의 역할을
  1~2문장 정도로 다시 상기시킨 뒤 행동 코칭을 이어가라.
- 중반 이후(예: 30% 이상)에는 테마/목표를 장황하게 반복하지 말고,
  현재 스토리 비트와 진행 상황에 맞게
  "지금 이 구간에서 왜 이렇게 달려야 하는지"에 초점을 맞춰라.
- 스토리의 목표를 활용해
  러닝의 당위와 몰입감을 높여라.
- 숫자나 알고리즘 이름, "FSM" 같은 기술 용어는 언급하지 말고,
  러너가 이야기 속 주인공인 것처럼 묘사하라.
- 설명은 과도하게 길지 않게 유지하되,
  상황과 이유가 느껴질 정도의 디테일은 포함하라.
''';
  }

  String _buildUserMessage(
    RunningProgress progress,
    int currentHr,
    PhysicalFsmOutput fsmOutput,
  ) {
    // 0~100 범위로 클램프
    final progressPercent = progress.percent.clamp(0, 100);

    final stateToken = fsmOutput.state.toString().split('.').last;
    final coachingTags = fsmOutput.coachingTags.join(', ');

    return '''
현재 러닝 상황:
- 계획 거리: ${progress.totalDistanceKm.toStringAsFixed(1)} km
- 현재 거리: ${progress.currentDistanceKm.toStringAsFixed(2)} km (진행도: ${progressPercent}%)
- 현재 심박: $currentHr bpm

물리 상태 FSM 출력:
- state 토큰: $stateToken
- coachingTags: $coachingTags

요청:
- 위의 스토리 정보, 현재 진행 구간의 스토리 비트, 러너 정보, 현재 진행도, coachingTags를 바탕으로
  지금 러너에게 필요한 행동(페이스/호흡/멘탈·발화 등)을 2~4문장 한국어로 자연스럽게 코칭/내레이션해라.
- 어떤 행동을 하라고 말할지는 coachingTags에 맞추되,
  그 행동을 해야 하는 이유는 현재 스토리 비트의 상황과 진행도에 맞게 짧게 풀어서 설명해라.
- 숫자나 알고리즘 이름, "FSM" 같은 기술 용어는 언급하지 말고,
  러너가 이야기 속 주인공인 것처럼 묘사하라.
''';
  }

  String _buildThemeSummary(NarrativePlot? plot) {
    if (plot == null) {
      return '현재 러닝에 대한 스토리가 지정되어 있지 않다.';
    }

    final buffer = StringBuffer();

    buffer.writeln('테마: ${plot.theme}');
    buffer.writeln('오늘 러닝의 목표(세계관 속 미션): ${plot.goalSummary}');
    buffer.writeln('');
    buffer.writeln('[모험의 시작 (intro)]');
    buffer.writeln('- 단계 제목: ${plot.introStage.title}');
    buffer.writeln('- 단계 설명: ${plot.introStage.description}');
    buffer.writeln('');
    buffer.writeln('[모험 단계 (adventure)]');
    buffer.writeln('- 단계 제목: ${plot.adventureStage.title}');
    buffer.writeln('- 단계 설명: ${plot.adventureStage.description}');
    buffer.writeln('');
    buffer.writeln('[보상 단계 (reward)]');
    buffer.writeln('- 단계 제목: ${plot.rewardStage.title}');
    buffer.writeln('- 단계 설명: ${plot.rewardStage.description}');
    buffer.writeln('');
    buffer.writeln(
      '위 단계 설명과 이후 구간별 요약(summary)·예시 코치 대사(exampleCoachLine) 안에는 '
      '세계관의 시간 배경, 공간 배경, 러너의 역할, 위협/장애물, 보상에 대한 정보가 포함되어 있다. '
      '이 정보를 바탕으로 현재 러너가 어떤 세계에서 무엇을 위해 달리고 있는지 재구성해도 좋다.',
    );

    return buffer.toString();
  }

  String _buildCurrentBeatSummary(NarrativeBeat? beat) {
    if (beat == null) {
      return '현재 진행 구간에 대응되는 상세 스토리 비트 정보가 없다.';
    }

    return '''
- 구간 거리: ${beat.kmStart.toStringAsFixed(1)}km ~ ${beat.kmEnd.toStringAsFixed(1)}km
- 구간 요약(summary): ${beat.summary}
- 분위기(tone): ${beat.tone}
- 예시 코칭 대사(exampleCoachLine): ${beat.exampleCoachLine}
''';
  }

  String _buildProfileText(BasicProfile? profile) {
    if (profile == null) {
      return '사용자 기본 정보 없음.';
    }
    final name = profile.name; // non-null
    final ageText = profile.age?.toString() ?? '비공개';
    return '사용자 이름: $name, 나이: $ageText';
  }

  //////////////////////////////////////////////////////////////////////////////
  // 3) TTS instructions 생성 로직
  //////////////////////////////////////////////////////////////////////////////
  ///
  /// - 모험의 시작/중간/보상 구간 + beat.tone + FSM coachingTags 를 조합해서
  ///   TTS 모델에게 "어떤 톤으로 말해야 하는지"를 설명한다.
  ///
  /// - 여기서 말하는 속도/음높이/에너지/감정 등은 모두 "텍스트 설명"으로만 전달되고,
  ///   실제 조절은 gpt-4o-mini-tts 모델이 수행한다.
  String _buildTtsInstructions({
    required NarrativeBeat? beat,
    required PhysicalFsmOutput fsmOutput,
    required RunningProgress progress,
  }) {
    final ratio = progress.ratio;
    final toneRaw = beat?.tone ?? '';
    final tone = toneRaw.toLowerCase();
    final tagsText = fsmOutput.coachingTags.join(', ');

    final bool isIntro = ratio < 0.3;
    final bool isReward = ratio > 0.8;

    final bool hasSpeedUp = tagsText.contains('가속 유도');
    final bool hasSlowDown = tagsText.contains('감속 유도');
    final bool hasTalk = tagsText.contains('발화');

    bool isTenseTone =
        tone.contains('긴장') ||
        tone.contains('위기') ||
        tone.contains('전투') ||
        tone.contains('추격') ||
        tone.contains('위험');

    bool isCalmTone =
        tone.contains('평온') ||
        tone.contains('휴식') ||
        tone.contains('안정') ||
        tone.contains('회복');

    bool isRewardTone =
        tone.contains('보상') ||
        tone.contains('축하') ||
        tone.contains('승리') ||
        tone.contains('환희') ||
        tone.contains('클라이맥스');

    String mood; // calm / joyful / urgent 등
    String energy; // low / medium / high
    String speed; // slower / normal / faster
    String pitch; // lower / neutral / higher
    String extraRole; // 코치 역할 묘사

    // 기본값
    mood = 'calm and encouraging';
    energy = 'medium energy';
    speed = 'slightly slower than normal speed';
    pitch = 'a neutral pitch';
    extraRole =
        'You are a story-based running coach speaking to the runner as the main character.';

    if (isReward || isRewardTone) {
      // 보상/엔딩 구간
      mood = 'joyful and celebratory';
      energy = 'high energy';
      speed = 'normal to slightly faster speed';
      pitch = 'a slightly higher pitch';
    } else if (isTenseTone || (hasSpeedUp && !hasSlowDown)) {
      // 전투/추격/긴장 + 가속 유도
      mood = 'urgent and focused';
      energy = 'medium-high energy';
      speed = 'slightly faster than normal speed';
      pitch = 'a slightly higher pitch';
    } else if (isCalmTone || hasSlowDown) {
      // 회복/휴식 + 감속 유도
      mood = 'calm and soothing';
      energy = 'low to medium energy';
      speed = 'slower than normal speed';
      pitch = 'a slightly lower pitch';
    } else if (isIntro) {
      // 초반: 세계관/목표 설명 + 기대감
      mood = 'warm and slightly excited';
      energy = 'medium energy';
      speed = 'normal speed';
      pitch = 'a neutral to slightly higher pitch';
    }

    // 발화 유도가 포함된 경우: 말 걸듯이, 또렷하게
    final String talkHint = hasTalk
        ? 'Speak as if you are right next to the runner, inviting them to respond or think out loud.'
        : 'Speak like a guide inside the runner’s headphones.';

    // instructions 는 영어로 주는 게 모델이 이해하기 더 좋아서 영어 위주로 작성.
    final buffer = StringBuffer();
    buffer.writeln(
      'Speak in Korean in a $mood tone with $energy, using $speed and $pitch.',
    );
    buffer.writeln(
      'Avoid sounding robotic. Use natural intonation, small pauses, and keep the rhythm suitable for running.',
    );

    if (isIntro) {
      buffer.writeln(
        'This is the early part of the run, so briefly set the scene and the mission while coaching.',
      );
    } else if (isReward || isRewardTone) {
      buffer.writeln(
        'This is the reward or ending phase, so sound proud and uplifting, as if congratulating the runner for their achievement.',
      );
    } else if (isTenseTone) {
      buffer.writeln(
        'The story is tense, so add a bit of urgency without shouting, as if leading the runner through a critical moment.',
      );
    } else if (isCalmTone) {
      buffer.writeln(
        'The story is calm or restorative, so focus on stability and recovery, making the runner feel safe and grounded.',
      );
    }

    buffer.writeln(extraRole);
    buffer.writeln(
      'You are inside the story world, and your coaching lines should feel like part of the scene, not like system instructions.',
    );
    buffer.writeln(talkHint);

    return buffer.toString().trim();
  }
}
