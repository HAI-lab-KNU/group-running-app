// lib/features/llm/data/openai_tts_service.dart
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:audioplayers/audioplayers.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/config/env.dart';

/// OpenAI TTS를 호출해서 음성을 재생하는 서비스.
///
/// - Env.llmBaseUrl / Env.llmApiKey 를 그대로 재사용한다. (예: https://api.openai.com/v1)
/// - 기본 모델은 OpenAI의 TTS용 모델(gpt-4o-mini-tts)로 가정.
/// - iOS에서 BytesSource가 깨지는 경우가 있어,
///   안전하게 임시 mp3 파일로 저장한 뒤 DeviceFileSource로 재생한다.
///
/// OpenAI 공식 문서 기준:
/// - endpoint: POST /audio/speech
/// - 필수 필드: model, input, voice
/// - 선택 필드: instructions (톤/감정/속도 등을 텍스트로 설명)
///   ref: Text to speech guide (instructions 필드)
class OpenAiTtsService {
  final String baseUrl;
  final String apiKey;
  final String model;
  final AudioPlayer _player;

  OpenAiTtsService({
    String? baseUrl,
    String? apiKey,
    String? model,
    AudioPlayer? audioPlayer,
  }) : baseUrl = baseUrl ?? Env.llmBaseUrl,
       apiKey = apiKey ?? Env.llmApiKey,
       model = model ?? 'gpt-4o-mini-tts',
       _player = audioPlayer ?? AudioPlayer();

  /// [text]를 OpenAI TTS로 변환해서 재생한다.
  ///
  /// [voice]  : OpenAI audio/speech 엔드포인트의 보이스 이름
  ///            (예: 'alloy', 'nova', 'onyx', 'fable' 등)
  /// [speed]  : 말하기 속도(0.25 ~ 4.0 권장). gpt-4o-mini-tts에서도 사용 가능.
  /// [instructions] : 말투/감정/속도/억양 등을 설명하는 텍스트.
  ///                  예) "Speak in a calm, low-energy tone in Korean."
  Future<void> speak({
    required String text,
    String voice = 'alloy',
    double speed = 1.0,
    String? instructions,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final uri = Uri.parse('$baseUrl/audio/speech');

    final Map<String, dynamic> payload = {
      'model': model,
      'input': trimmed,
      'voice': voice,
      'speed': speed,
      // response_format을 명시하지 않으면 기본 mp3 로 응답됨 (공식 문서 기준).
    };

    if (instructions != null && instructions.trim().isNotEmpty) {
      payload['instructions'] = instructions.trim();
    }

    final body = jsonEncode(payload);

    final resp = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $apiKey',
      },
      body: body,
    );

    if (resp.statusCode != 200) {
      throw Exception('OpenAI TTS error: ${resp.statusCode} ${resp.body}');
    }

    final bytes = resp.bodyBytes;
    if (bytes.isEmpty) {
      throw Exception('OpenAI TTS error: empty audio bytes');
    }

    // ✅ iOS에서 안정적으로 재생되도록: 임시 mp3 파일 생성 후 재생
    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/openai_tts_${DateTime.now().millisecondsSinceEpoch}.mp3',
    );

    await file.writeAsBytes(bytes, flush: true);

    // 혹시 이전 재생 중인 게 있으면 정지
    await _player.stop();

    // 임시 파일을 소스로 사용해서 재생
    await _player.play(DeviceFileSource(file.path));
  }

  Future<void> stop() async {
    await _player.stop();
  }
}
