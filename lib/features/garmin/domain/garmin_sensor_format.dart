class GarminSensorFormat {
  final int? hr; // bpm
  final double? speedMps; // m/s

  GarminSensorFormat({required this.hr, required this.speedMps});

  /// km/h
  double? get speedKmh => speedMps == null ? null : speedMps! * 3.6;

  /// 페이스 (분/킬로): m/s → 분/킬로
  double? get paceMinPerKm {
    if (speedMps == null || speedMps! <= 0) return null;
    final secondsPerKm = 1000.0 / speedMps!;
    return secondsPerKm / 60.0;
  }
}
