// lib/features/llm/data/llm_api_service.dart
import 'dart:convert';
import 'package:http/http.dart' as http;

import '../../../core/config/env.dart';

class LlmApiService {
  final String baseUrl;
  final String apiKey;
  final String model;

  LlmApiService({
    this.baseUrl = Env.llmBaseUrl,
    this.apiKey = Env.llmApiKey,
    this.model = Env.llmModel,
  });

  Future<String> chat({
    required String systemPrompt,
    required String userMessage,
  }) async {
    final uri = Uri.parse('$baseUrl/chat/completions');

    final body = jsonEncode({
      'model': model,
      'messages': [
        {'role': 'system', 'content': systemPrompt},
        {'role': 'user', 'content': userMessage},
      ],
    });

    final resp = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $apiKey',
      },
      body: body,
    );

    if (resp.statusCode != 200) {
      throw Exception('LLM error: ${resp.statusCode} ${resp.body}');
    }

    final json = jsonDecode(resp.body) as Map<String, dynamic>;
    final choices = json['choices'] as List<dynamic>;
    if (choices.isEmpty) {
      throw Exception('No choices returned from LLM');
    }

    final msg = choices.first['message'] as Map<String, dynamic>;
    return msg['content'] as String;
  }
}
