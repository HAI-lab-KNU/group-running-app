// lib/features/memory/data/embedding_service.dart
// 추후 서버 사이드로 이동

import 'dart:convert';
import 'package:http/http.dart' as http;

import '../../../core/config/env.dart';

class EmbeddingService {
  final String baseUrl;
  final String apiKey;
  final String embeddingModel;

  EmbeddingService({
    this.baseUrl = Env.llmBaseUrl,
    this.apiKey = Env.llmApiKey,
    this.embeddingModel = Env.llmEmbeddingModel, // Env에 추가한다고 가정
  });

  Future<List<double>> embedText(String text) async {
    final uri = Uri.parse('$baseUrl/embeddings'); // OpenAI 스타일

    final body = jsonEncode({'model': embeddingModel, 'input': text});

    final resp = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $apiKey',
      },
      body: body,
    );

    if (resp.statusCode != 200) {
      throw Exception('Embedding error: ${resp.statusCode} ${resp.body}');
    }

    final json = jsonDecode(resp.body) as Map<String, dynamic>;
    final data = json['data'] as List<dynamic>;
    if (data.isEmpty) {
      throw Exception('No embedding data returned');
    }
    final embedding = (data.first['embedding'] as List<dynamic>)
        .map((e) => (e as num).toDouble())
        .toList();

    return embedding;
  }
}
