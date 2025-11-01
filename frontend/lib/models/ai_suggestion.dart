class AISuggestion {
  final String id;
  final String userId;
  final List<String> suggestedNumbers;
  final String mode;
  final String date;
  final DateTime createdAt;

  AISuggestion({
    required this.id,
    required this.userId,
    required this.suggestedNumbers,
    required this.mode,
    required this.date,
    required this.createdAt,
  });

  factory AISuggestion.fromJson(Map<String, dynamic> json) {
    return AISuggestion(
      id: json['id'] ?? '',
      userId: json['user_id'] ?? '',
      suggestedNumbers: List<String>.from(json['suggested_numbers'] ?? []),
      mode: json['mode'] ?? 'random',
      date: json['date'] ?? '',
      createdAt: DateTime.parse(json['created_at'] ?? DateTime.now().toIso8601String()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'suggested_numbers': suggestedNumbers,
      'mode': mode,
      'date': date,
      'created_at': createdAt.toIso8601String(),
    };
  }
}

