import 'dart:async';
import 'package:flutter/foundation.dart';

import '../data/garmin_watch_service.dart';
import '../domain/garmin_sensor_format.dart';

class GarminStreamController {
  final GarminWatchService _service;

  final _sensorController = StreamController<GarminSensorFormat>.broadcast();
  Stream<GarminSensorFormat> get sensorStream => _sensorController.stream;

  bool _connected = false;
  bool get isConnected => _connected;

  StreamSubscription<Map<String, dynamic>>? _sub;

  GarminStreamController(this._service);

  Future<void> init() async {
    debugPrint('[GarminStreamController] init() start');

    await _service.initialize();
    _connected = await _service.isPaired;

    debugPrint('[GarminStreamController] isConnected=$_connected');

    _sub = _service.messageStream.listen(
      _onMessage,
      onError: (e, st) {
        debugPrint('[GarminStreamController] message error: $e');
        debugPrint('$st');
      },
    );

    debugPrint('[GarminStreamController] messageStream listen registered');
  }

  void _onMessage(Map<String, dynamic> message) {
    debugPrint('[GarminStreamController] raw message: $message');

    Map<String, dynamic>? payload;

    // 1) message 자체에 hr/speedMps가 있는 경우
    if (message.containsKey('hr') || message.containsKey('speedMps')) {
      payload = message;
    }
    // 2) message['data'] 안에 있는 경우 (지금 네 로그가 딱 이 케이스)
    else if (message['data'] is Map) {
      final raw = message['data'] as Map;
      // key를 String으로 강제 캐스팅
      payload = raw.map((key, value) => MapEntry(key.toString(), value));
    }
    // 3) 예전처럼 "HR=145,SPEED=3.8" 문자열로 오는 경우
    else if (message['data'] is String) {
      final s = message['data'] as String;
      final sample = _parseLegacyStringPayload(s);
      if (sample != null) {
        _sensorController.add(sample);
      }
      return;
    }

    if (payload == null) {
      debugPrint('[GarminStreamController] no recognizable payload, ignore');
      return;
    }

    final hrVal = payload['hr'];
    final speedVal = payload['speedMps'];

    int? hr;
    double? speedMps;

    if (hrVal is int) {
      hr = hrVal;
    } else if (hrVal is double) {
      hr = hrVal.round();
    } else if (hrVal is String) {
      hr = int.tryParse(hrVal);
    }

    if (speedVal is double) {
      speedMps = speedVal;
    } else if (speedVal is int) {
      speedMps = speedVal.toDouble();
    } else if (speedVal is String) {
      speedMps = double.tryParse(speedVal);
    }

    final sample = GarminSensorFormat(hr: hr, speedMps: speedMps);

    _sensorController.add(sample);
  }

  GarminSensorFormat? _parseLegacyStringPayload(String payload) {
    // 예: "HR=145,SPEED=3.8"
    int? hr;
    double? speed;

    for (final pair in payload.split(',')) {
      final parts = pair.split('=');
      if (parts.length != 2) continue;
      final key = parts[0].trim().toUpperCase();
      final value = parts[1].trim();

      if (key == 'HR') {
        hr = int.tryParse(value);
      } else if (key == 'SPEED') {
        speed = double.tryParse(value);
      }
    }

    if (hr == null && speed == null) return null;

    return GarminSensorFormat(hr: hr, speedMps: speed);
  }

  void dispose() {
    _sub?.cancel();
    _sensorController.close();
  }
}
