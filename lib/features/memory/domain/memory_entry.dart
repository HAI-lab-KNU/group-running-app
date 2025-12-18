// lib/features/memory/domain/memory_entry.dart

enum MemoryRole { user, assistant }

class MemoryEntry {
  final String id; // 간단히 uuid or timestamp string
  final String userId; // 나중에 멀티 유저/서버에서도 그대로 사용
  final MemoryRole role;
  final String content; // 실제 텍스트
  final List<double> embedding; // 임베딩 벡터
  final DateTime createdAt;

  MemoryEntry({
    required this.id,
    required this.userId,
    required this.role,
    required this.content,
    required this.embedding,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'role': role.name,
      'content': content,
      'embedding': embedding,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory MemoryEntry.fromJson(Map<String, dynamic> json) {
    return MemoryEntry(
      id: json['id'] as String,
      userId: json['userId'] as String,
      role: (json['role'] as String) == 'user'
          ? MemoryRole.user
          : MemoryRole.assistant,
      content: json['content'] as String,
      embedding: (json['embedding'] as List<dynamic>)
          .map((e) => (e as num).toDouble())
          .toList(),
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }
}
