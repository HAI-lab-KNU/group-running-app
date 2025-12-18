// lib/features/physical/domain/physical_fsm.dart

/// 달리기 중 심박(HR)과 진행도(progress)를 기반으로 러너의
/// 물리적 상태를 간단한 FSM으로 표현하는 에이전트.
///
/// 상태 집합 S = { Swarm, Sstab, Sover, Sunder, Scool }
///  - Swarm  : 워밍업 (초기 상태)
///  - Sstab  : 안정 구간 (목표 심박 범위 60~70% HRmax)
///  - Sover  : 목표보다 높은 심박 (과부하 구간)
///  - Sunder : 목표보다 낮은 심박 (부족 구간)
///  - Scool  : 쿨다운 / 종료 상태
///
/// 입력 X = { progressRatio, HRdist }
///  - progressRatio : 0.0 ~ 1.0 사이의 러닝 진행 비율 (ex. 0.5 = 50%)
///  - HRdist        : 현재 심박(bpm)
///
/// 전이 규칙:
///
/// (1) 종료 규칙 (진행도 기준):
///     - 어떤 상태에서든 progressRatio >= 1.0 ⇒ Scool
///
/// (2) 워밍업 종료/안정 상태 진입:
///     - 현재 상태 = Swarm 이고
///     - HRdist / HRmax >= 0.6 이면 ⇒ Sstab 로 전이
///       (60% 이상 도달하는 순간부터 "본 운동"으로 간주)
///
/// (3) 그 이후(본 운동 구간) 전이:
///     - 현재 상태 = Sstab:
///         - HRdist / HRmax > 0.7  ⇒ Sover (과부하)
///         - HRdist / HRmax < 0.6  ⇒ Sunder (부족)
///         - 그 사이(0.6~0.7)     ⇒ 유지(Sstab)
///
///     - 현재 상태 ∈ {Sover, Sunder}:
///         - HRdist / HRmax 가 0.6~0.7 범위로 돌아오면 ⇒ Sstab
///         - 아니면 현재 상태 유지
///
///  (Scool 에 들어가면 그 이후에는 상태 유지)
///
/// 출력:
///  - Swarm : 페이스 안정화, 호흡, 발화 유도
///  - Sstab : 속력 유지, 발화 유도
///  - Sover : 감속 유도
///  - Sunder: 가속 유도, 발화 유도
///  - Scool : 감속 유도, 칭찬
enum PhysicalState {
  /// 워밍업 구간
  swarm,

  /// 안정 구간 (목표 심박 범위 60~70% HRmax)
  stab,

  /// 목표보다 높은 심박 (과부하 구간)
  over,

  /// 목표보다 낮은 심박 (부족 구간)
  under,

  /// 쿨다운 / 종료 상태
  cool,
}

/// FSM의 출력(상태 + 그 상태에서 취해야 할 코칭 방향).
class PhysicalFsmOutput {
  final PhysicalState state;

  /// 이 상태에서 취해야 할 코칭 방향(태그들).
  ///
  /// 예:
  ///  - '페이스 안정화'
  ///  - '호흡 안내'
  ///  - '러너 발화 유도'
  ///  - '감속 유도'
  ///  - '가속 유도'
  ///  - '칭찬'
  final List<String> coachingTags;

  PhysicalFsmOutput({required this.state, required this.coachingTags});

  @override
  String toString() =>
      'PhysicalFsmOutput(state: $state, coachingTags: $coachingTags)';
}

/// 실제 FSM을 관리하는 클래스.
///
/// - 생성 시 HRmax를 받아둔다.
/// - [update] 를 호출할 때마다 진행도/심박을 넣으면
///   다음 상태와 그 상태에 대응하는 코칭 태그를 돌려준다.
/// - 내부적으로 현재 상태를 들고 있으므로, 주기적으로 호출하면 된다.
class PhysicalFsm {
  PhysicalState _state = PhysicalState.swarm;

  /// 최대 심박수 (이미 계산된 HRmax; 여기서는 나이를 모른다)
  final int hrMax;

  PhysicalFsm({required this.hrMax});

  PhysicalState get currentState => _state;

  /// 현재 상태와 입력(progressRatio, HRdist)을 바탕으로 FSM 전이를 수행하고,
  /// 새로운 상태 + 코칭 태그를 반환한다.
  ///
  /// [progressRatio] : 0.0 ~ 1.0 사이의 러닝 진행 비율
  /// [hrDist]        : 현재 지점에서의 심박수(bpm)
  PhysicalFsmOutput update({
    required double progressRatio,
    required int hrDist,
  }) {
    // 입력 방어 (0.0 ~ 1.0로 클램프)
    final double clampedProgress = progressRatio.isNaN
        ? 0.0
        : progressRatio.clamp(0.0, 1.0);
    final double hrRatio = hrDist / hrMax;

    // (1) 종료 규칙: 어떤 상태에서든 진행도 100% 이상이면 Scool
    if (clampedProgress >= 1.0) {
      _state = PhysicalState.cool;
      return _buildOutput();
    }

    // (2) 워밍업 상태 처리
    if (_state == PhysicalState.swarm) {
      // HR이 HRmax의 60% 이상 도달하면 본 운동(안정 상태)으로 전이
      if (hrRatio >= 0.6) {
        _state = PhysicalState.stab;
      }
      // 그 외에는 Swarm 유지
      return _buildOutput();
    }

    // (3) 본 운동 구간 상태 전이 (Sstab, Sover, Sunder 사이)
    final bool inStableBand = hrRatio >= 0.6 && hrRatio <= 0.7;

    if (_state == PhysicalState.stab) {
      if (!inStableBand) {
        if (hrRatio > 0.7) {
          _state = PhysicalState.over;
        } else if (hrRatio < 0.6) {
          _state = PhysicalState.under;
        }
      }
      // inStableBand면 그대로 Sstab 유지
      return _buildOutput();
    }

    if (_state == PhysicalState.over || _state == PhysicalState.under) {
      // 과부하/부족 상태에서 다시 안정 밴드로 돌아오면 Sstab로 전이
      if (inStableBand) {
        _state = PhysicalState.stab;
      }
      // 아니면 현재 상태 유지
      return _buildOutput();
    }

    // Scool 등 그 외 상태는 여기까지 오지 않지만, 방어적으로 output 반환
    return _buildOutput();
  }

  /// 현재 상태에 맞는 코칭 태그들을 만들어준다.
  PhysicalFsmOutput _buildOutput() {
    switch (_state) {
      case PhysicalState.swarm:
        return PhysicalFsmOutput(
          state: _state,
          coachingTags: ['천천히 페이스 상승', '호흡 안내', '러너 발화 유도'],
        );
      case PhysicalState.stab:
        return PhysicalFsmOutput(
          state: _state,
          coachingTags: ['속력 유지', '러너 발화 유도'],
        );
      case PhysicalState.over:
        return PhysicalFsmOutput(
          state: _state,
          coachingTags: ['감속 유도', '러너 발화 제한'],
        );
      case PhysicalState.under:
        return PhysicalFsmOutput(
          state: _state,
          coachingTags: ['가속 유도', '러너 발화 유도'],
        );
      case PhysicalState.cool:
        return PhysicalFsmOutput(
          state: _state,
          coachingTags: ['감속 유도', '칭찬', '러너 발화 유도'],
        );
    }
  }
}
