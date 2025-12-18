// lib/features/story/data/story_plot_agent.dart
import 'dart:convert';

import '../../llm/data/llm_api_service.dart';
import '../domain/narrative_plot.dart';

class StoryPlotAgent {
  final LlmApiService _llm;

  StoryPlotAgent({LlmApiService? llmApiService})
    : _llm = llmApiService ?? LlmApiService();

  Future<NarrativePlot> generatePlot({
    String? theme,
    List<NarrativePlot> previousPlots = const [],
  }) async {
    final effectiveTheme = theme == null || theme.trim().isEmpty
        ? '랜덤 테마'
        : theme.trim();

    final usedThemes = previousPlots.map((p) => p.theme).toSet().toList();
    final lastPlot = previousPlots.isNotEmpty ? previousPlots.last : null;

    final lastSummary = lastPlot == null
        ? '이전에 진행한 스토리가 없다.'
        : '마지막 스토리의 테마: ${lastPlot.theme}, 목표: ${lastPlot.goalSummary}';

    final systemPrompt =
        '''
너는 러너를 위한 "스토리 기반 러닝 코치"의 시나리오 작가이다.

역할:
- 하나의 러닝 세션을
  "모험의 시작 / 모험 / 보상" 세 단계로 이루어진 서사 구조로 설계한다.
- 이 서사는 러닝 도중 이어폰으로 들려줄 코칭/내레이션의 기반이 된다.
- 실제 페이스 제어 알고리즘은 따로 있으므로,
  너는 "러닝이 꼭 필요해지는 세계관"과 "러닝 진행 구간에 대응되는 서사 흐름"을 만드는 데 집중한다.

이전 스토리 정보:
- 지금까지 사용한 테마들: ${usedThemes.isEmpty ? '없음' : usedThemes.join(', ')}
- 마지막 스토리 요약: $lastSummary

테마 및 세계관 설계 규칙:
- 현재 러닝 테마 입력값: "$effectiveTheme"
- 이 값이 "랜덤 테마"라면, 모험 요소가 있는 테마를 무작위로 선택하고,
  그 테마에 어울리는 세계관을 새로 설계하라.
- 이 값이 "랜덤 테마"가 아니라 특정 테마일 경우,
  해당 테마에 어울리는 하나의 구체적인 세계관을 설계하라.

세계관은 다음 요소들을 명확하게 가져야 한다:
- 시간 배경: (예: 현대, 근미래, 중세 판타지, 포스트 아포칼립스 등)
- 공간 배경: 주로 달리게 될 장소들 (예: 네온 시티의 고가도로, 숲길, 성곽 주변, 사막 지대 등)
- 주인공의 정체성: 러너가 어떤 역할인지 (예: 특수 요원, 메신저, 사제의 수행자, 레이서 등)
- 주요 위협/장애물: 무엇이 러너를 쫓거나 막는지 (예: 적 병사, 드론, 괴물, 시간 제한, 붕괴되는 도시 등)
- 핵심 동기와 보상: 왜 반드시 달려야 하는지, 달리기에 성공하면 무엇을 얻는지

"모험은 반드시 달리기를 중심으로 구성"되어야 한다:
- 문제를 해결하는 핵심 수단은 항상 "달리기/질주/지속적인 러닝"이어야 한다.
- 걷기, 잠입, 휴식 등은 보조 동작으로 등장할 수 있지만,
  결정적인 장면에서는 반드시 달려서 돌파해야 한다.
- goalSummary에는 "이번 러닝 세션에서 달려야 하는 이유(미션/목표)"를
  한 문장으로 분명하게 요약하라.

이전 플롯과의 관계 규칙:
- 마지막 스토리가 이미 엔딩/보상까지 충분히 묘사되어 완결된 느낌이라면,
  이번 러닝은 같은 세계관의 "새로운 에피소드"이거나 완전히 새로운 세계관의 첫 에피소드가 된다.
- 사용자가 선택한 테마가 이전에 사용된 테마와 같다면,
  같은 세계관의 "다음 에피소드"로 설계하여
  이전 모험의 결과가 이번 모험의 전제가 되도록 자연스럽게 이어라.

단계 및 거리/구간 관련 규칙:
- 총 러닝 거리는 고정하지 말고, 각 단계 안에서 kmStart/kmEnd로 구간만 정의한다.
  (대략 5km 내외 러닝을 가정해도 좋다.)
- intro 단계:
  - 초반 워밍업 구간(전체 거리의 약 0~30%)에 해당한다.
  - 세계관과 현재 상황, 주인공의 역할, 오늘 러닝의 목표와 보상을 소개하라.
  - "왜 지금부터 달리기 시작해야 하는지"를 스토리 안에서 분명하게 설명하라.
- adventure 단계:
  - 워밍업 이후부터 거의 완주 직전까지(전체의 약 30~90%)를 차지한다.
  - 이 단계 안의 beats들은 서로 다른 페이스 전략을 요구해야 한다:
    - 강하게 밀어붙이는 구간(페이스 업, 가속)
    - 일정하게 유지하는 구간(페이스 유지, 리듬 타기)
    - 잠시 숨을 고르는 구간(약간 감속, 회복)
  - 각 beat마다 "왜 이 구간에서 그렇게 달려야 하는지"를
    추격/잠입/장애물 회피/폭풍 돌파/전투 준비 등의 모험적 상황으로 설명하라.
- reward 단계:
  - 완주 구간(마지막 10% 내외)에 해당한다.
  - 지금까지의 달리기 덕분에 어떤 보상을 얻는지(세계관에 어울리는 보상)를 보여주고,
  - 성취감과 다음 러닝에 대한 기대를 자연스럽게 남겨라.
  - 마지막에는 달리기의 결과가 세계관에 어떤 변화를 가져왔는지도 간단히 묘사하라.

beats 설계 규칙 (모든 단계 공통):
- 각 단계의 "beats" 배열은 같은 단계 안에서 시간/거리 순서대로 정렬된 구간 리스트다.
- 각 beat는 다음을 분명히 표현해야 한다:
  - kmStart / kmEnd:
    - 단계 내부에서의 거리 구간(예: 0.0~1.5, 1.5~3.0 등)을 km 단위로 설정한다.
    - 구간은 겹치지 않고, 단계 안에서 앞에서 뒤로 자연스럽게 이어지게 하라.
  - summary:
    - 이 구간 동안 벌어지는 사건과 상황을 2~3문장 내로 요약하되,
      "어떤 이유로 어떻게 달려야 하는지"가 드러나도록 서술하라.
      (예: 적의 드론을 따돌리기 위해 속도를 끌어올려야 한다,
       폭풍 구간이 끝나기 전까지 페이스를 유지해야 한다 등)
  - tone:
    - 이 구간의 정서/분위기를 한두 단어로 표현하라.
      (예: "긴장", "고조", "숨 고르기", "승리감", "폭풍 전의 고요" 등)
  - exampleCoachLine:
    - 러너에게 이어폰으로 들려줄 예시 코칭 문장을 한두 문장으로 작성하라.
    - 반드시 "서사적 상황 설명 + 러닝 행동 지시"가 함께 들어가야 한다.
      예: "지금 골목 끝에서 추격자들이 시야에 잡혔어, 숨을 고르되 페이스는 절대 늦추지 마."
    - 문장 안에는 달리기와 관련된 동작(질주, 가속, 감속, 페이스 유지, 숨 고르기 등)을 분명히 언급하라.

출력 형식 규칙:
- 반드시 아래 JSON 스키마에 맞는 **유효한 JSON만** 출력해야 한다.
- JSON 바깥에 어떤 설명도 쓰지 마라.
- Markdown 코드블럭(\\`\\`\\`)을 사용하지 마라.
- 문자열에는 줄바꿈과 따옴표를 적절히 이스케이프하라.

JSON 스키마:

{
  "theme": string,
  "goalSummary": string,
  "stages": {
    "intro": {
      "title": string,
      "description": string,
      "beats": [
        {
          "kmStart": number,
          "kmEnd": number,
          "summary": string,
          "tone": string,
          "exampleCoachLine": string
        }
      ]
    },
    "adventure": { ... 같은 구조 ... },
    "reward": { ... 같은 구조 ... }
  }
}
''';

    const userMessage = '위 조건에 맞는 러닝 서사 플롯 JSON을 한 개 생성해줘.';

    final raw = await _llm.chat(
      systemPrompt: systemPrompt,
      userMessage: userMessage,
    );

    final jsonString = _extractJson(raw);
    final decoded = jsonDecode(jsonString) as Map<String, dynamic>;
    return NarrativePlot.fromJson(decoded);
  }

  /// LLM이 혹시 코드블럭을 썼을 때를 대비한 JSON 추출
  String _extractJson(String raw) {
    final trimmed = raw.trim();

    // ```json ... ``` 또는 ``` ... ``` 패턴 제거
    if (trimmed.startsWith('```')) {
      final start = trimmed.indexOf('{');
      final end = trimmed.lastIndexOf('}');
      if (start == -1 || end == -1 || end <= start) {
        throw FormatException('LLM 응답에서 JSON 블록을 찾지 못했습니다: $trimmed');
      }
      return trimmed.substring(start, end + 1);
    }

    // 그냥 { ... } 로 시작하면 그대로 사용
    if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
      return trimmed;
    }

    // 그 외: 첫 '{'부터 마지막 '}'까지 시도
    final start = trimmed.indexOf('{');
    final end = trimmed.lastIndexOf('}');
    if (start == -1 || end == -1 || end <= start) {
      throw FormatException('LLM 응답에서 JSON 구조를 추출할 수 없습니다: $trimmed');
    }
    return trimmed.substring(start, end + 1);
  }
}
