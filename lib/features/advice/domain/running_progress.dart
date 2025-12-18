// lib/features/advice/domain/running_progress.dart

class RunningProgress {
  final double totalDistanceKm;
  final double currentDistanceKm;

  const RunningProgress({
    required this.totalDistanceKm,
    required this.currentDistanceKm,
  });

  /// 0.0 ~ 1.0 사이의 진행 비율
  double get ratio {
    if (totalDistanceKm <= 0) return 0.0;
    final raw = currentDistanceKm / totalDistanceKm;
    if (raw.isNaN) return 0.0;
    if (raw < 0) return 0.0;
    if (raw > 1) return 1.0;
    return raw;
  }

  /// 0 ~ 100 사이의 정수 퍼센트
  int get percent => (ratio * 100).round();
}
