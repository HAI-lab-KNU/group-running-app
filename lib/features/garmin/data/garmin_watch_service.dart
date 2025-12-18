// lib/features/garmin/data/garmin_watch_service.dart
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:watch_connectivity_garmin/watch_connectivity_garmin.dart';

class GarminWatchService {
  final WatchConnectivityGarmin _watch = WatchConnectivityGarmin();

  bool _initialized = false; // ✅ 중복 init 방지

  /// 워치에서 오는 메시지 스트림 (Map<String, dynamic>)
  Stream<Map<String, dynamic>> get messageStream => _watch.messageStream;

  GarminWatchService();

  Future<void> initialize() async {
    if (_initialized) {
      debugPrint('[GarminWatchService] already initialized, skip');
      return;
    }
    _initialized = true;

    debugPrint('[GarminWatchService] init() start');

    await _watch.initialize(
      GarminInitializationOptions(
        applicationId: '8ca310c1-4c66-4553-97f9-bdd37cb373bf',
        urlScheme: 'fluttergarminbridge',
        autoUI: false,
      ),
    );

    // 🔍 현재 페어링 상태 확인
    var isPaired = await _watch.isPaired;
    debugPrint('[GarminWatchService] isPaired=$isPaired');

    // ✅ 아직 아무 디바이스도 선택된 적 없으면, iOS에서만 한 번 디바이스 선택 UI 띄우기
    if (!isPaired && Platform.isIOS) {
      debugPrint('[GarminWatchService] showDeviceSelection() first time');
      try {
        await _watch.showDeviceSelection();
      } catch (e) {
        debugPrint('[GarminWatchService] showDeviceSelection error: $e');
      }

      // 선택 후 다시 페어링 상태 체크
      isPaired = await _watch.isPaired;
      debugPrint('[GarminWatchService] isPaired(after selection)=$isPaired');
    }

    debugPrint('[GarminWatchService] init() done');
  }

  /// 현재 페어링 여부
  Future<bool> get isPaired => _watch.isPaired;

  /// 필요하면 “디바이스 다시 선택” 버튼에서 호출할 수도 있음
  Future<void> reselectDevice() async {
    if (!Platform.isIOS) return;
    try {
      await _watch.showDeviceSelection();
    } catch (e) {
      debugPrint('[GarminWatchService] reselectDevice error: $e');
    }
  }

  void dispose() {
    // 현재 플러그인에서는 별도 dispose 필요 없음.
  }
}
