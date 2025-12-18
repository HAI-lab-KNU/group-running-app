// lib/features/story/domain/narrative_plot.dart

class NarrativeBeat {
  final double kmStart;
  final double kmEnd;
  final String summary; // 이 구간에서 일어나는 서사 요약
  final String tone; // 톤/분위기 (예: 긴장, 평온, 전투 전, 보상 등)
  final String exampleCoachLine; // 예시 코치 대사 (나중에 참고용)

  NarrativeBeat({
    required this.kmStart,
    required this.kmEnd,
    required this.summary,
    required this.tone,
    required this.exampleCoachLine,
  });

  factory NarrativeBeat.fromJson(Map<String, dynamic> json) {
    return NarrativeBeat(
      kmStart: (json['kmStart'] as num).toDouble(),
      kmEnd: (json['kmEnd'] as num).toDouble(),
      summary: json['summary'] as String,
      tone: json['tone'] as String,
      exampleCoachLine: json['exampleCoachLine'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'kmStart': kmStart,
      'kmEnd': kmEnd,
      'summary': summary,
      'tone': tone,
      'exampleCoachLine': exampleCoachLine,
    };
  }
}

class NarrativeStage {
  final String title; // 예: 모험의 시작, 던전 입구, 보상 등
  final String description; // 이 단계 전체에 대한 짧은 설명
  final List<NarrativeBeat> beats;

  NarrativeStage({
    required this.title,
    required this.description,
    required this.beats,
  });

  factory NarrativeStage.fromJson(Map<String, dynamic> json) {
    final beatsJson = json['beats'] as List<dynamic>? ?? [];
    return NarrativeStage(
      title: json['title'] as String,
      description: json['description'] as String,
      beats: beatsJson
          .map((e) => NarrativeBeat.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'description': description,
      'beats': beats.map((b) => b.toJson()).toList(),
    };
  }
}

class NarrativePlot {
  final String theme; // 예: "사이버펑크 시티", "중세 판타지"
  final String goalSummary; // 오늘 러닝의 목표/미션
  final NarrativeStage introStage;
  final NarrativeStage adventureStage;
  final NarrativeStage rewardStage;

  NarrativePlot({
    required this.theme,
    required this.goalSummary,
    required this.introStage,
    required this.adventureStage,
    required this.rewardStage,
  });

  factory NarrativePlot.fromJson(Map<String, dynamic> json) {
    final theme = json['theme'];
    final goalSummary = json['goalSummary'];
    final stagesDynamic = json['stages'];

    if (theme == null || goalSummary == null || stagesDynamic == null) {
      throw FormatException(
        'NarrativePlot JSON이 잘못되었습니다. '
        'theme=$theme, goalSummary=$goalSummary, stages=$stagesDynamic',
      );
    }
    if (stagesDynamic is! Map<String, dynamic>) {
      throw FormatException('stages 필드가 Map 이 아닙니다: $stagesDynamic');
    }

    final introJson = stagesDynamic['intro'];
    final advJson = stagesDynamic['adventure'];
    final rewardJson = stagesDynamic['reward'];

    if (introJson == null || advJson == null || rewardJson == null) {
      throw FormatException(
        'stages.intro/adventure/reward 중 하나가 비어 있습니다. '
        'intro=$introJson, adventure=$advJson, reward=$rewardJson',
      );
    }

    return NarrativePlot(
      theme: theme as String,
      goalSummary: goalSummary as String,
      introStage: NarrativeStage.fromJson(introJson as Map<String, dynamic>),
      adventureStage: NarrativeStage.fromJson(advJson as Map<String, dynamic>),
      rewardStage: NarrativeStage.fromJson(rewardJson as Map<String, dynamic>),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'theme': theme,
      'goalSummary': goalSummary,
      'stages': {
        'intro': introStage.toJson(),
        'adventure': adventureStage.toJson(),
        'reward': rewardStage.toJson(),
      },
    };
  }
}
