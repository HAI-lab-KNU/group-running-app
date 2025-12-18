import 'package:flutter/material.dart';

import '../application/garmin_stream_controller.dart';
import '../data/garmin_watch_service.dart';
import '../domain/garmin_sensor_format.dart';

class GarminDebugPage extends StatefulWidget {
  const GarminDebugPage({super.key});

  @override
  State<GarminDebugPage> createState() => _GarminDebugPageState();
}

class _GarminDebugPageState extends State<GarminDebugPage> {
  late final GarminStreamController _controller;

  GarminSensorFormat _latest = GarminSensorFormat(hr: null, speedMps: null);

  bool _connected = false;

  @override
  void initState() {
    super.initState();
    _controller = GarminStreamController(GarminWatchService());
    _init();
  }

  Future<void> _init() async {
    await _controller.init();
    if (!mounted) return;

    setState(() {
      _connected = _controller.isConnected;
    });

    _controller.sensorStream.listen((sample) {
      if (!mounted) return;
      setState(() {
        _latest = sample;
      });
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final kmh = _latest.speedKmh;
    final paceMinPerKm = _latest.paceMinPerKm;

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

    return Scaffold(
      appBar: AppBar(title: const Text('Garmin HR / Pace')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // 연결 상태
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  _connected ? Icons.watch_rounded : Icons.watch_off_rounded,
                  color: _connected ? Colors.green : Colors.grey,
                ),
                const SizedBox(width: 8),
                Text(
                  _connected ? '워치 연결됨' : '워치 미연결',
                  style: const TextStyle(fontSize: 16),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // HR
            Text(
              _latest.hr == null ? '심박: -- bpm' : '심박: ${_latest.hr} bpm',
              style: const TextStyle(fontSize: 28),
            ),
            const SizedBox(height: 16),

            // 속도
            Text(
              kmh == null
                  ? '속도: -- km/h'
                  : '속도: ${kmh.toStringAsFixed(1)} km/h',
              style: const TextStyle(fontSize: 24),
            ),
            const SizedBox(height: 16),

            // 페이스
            Text('페이스: $paceStr', style: const TextStyle(fontSize: 24)),
            const SizedBox(height: 24),

            const Text(
              '※ 센서 값은 가민 앱에서 바로 브릿지로 들어옵니다.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}
