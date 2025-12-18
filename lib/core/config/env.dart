// lib/core/config/env.dart
import 'package:flutter_dotenv/flutter_dotenv.dart';

class Env {
  static String get llmApiKey => dotenv.env['LLM_API_KEY'] ?? '';
  static String get llmBaseUrl => dotenv.env['LLM_BASE_URL'] ?? 'https://api.openai.com/v1';
  static String get llmModel => dotenv.env['LLM_MODEL'] ?? 'gpt-4.1-mini';
  static String get llmEmbeddingModel => dotenv.env['LLM_EMBEDDING_MODEL'] ?? 'text-embedding-3-small';
}
