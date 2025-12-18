// lib/core/state/app_state.dart

/// 화면을 나갔다가 다시 들어와도 입력값을 기억하기 위한
/// 아주 단순한 전역 상태 싱글톤.
///
/// - storyTheme: 스토리 페이지의 테마 입력값
/// - adviceTotalDistanceKm: 조언 페이지의 "오늘 계획 거리"
/// - adviceCurrentDistanceKm: 조언 페이지의 "현재까지 달린 거리"
/// - adviceHr: 조언 페이지의 "현재 심박"
class AppState {
  AppState._();
  static final AppState instance = AppState._();

  // --- Story page ---
  String storyTheme = '';

  // --- Advice page ---
  double adviceTotalDistanceKm = 5.0;
  double adviceCurrentDistanceKm = 0.0;
  int adviceHr = 130;
}
