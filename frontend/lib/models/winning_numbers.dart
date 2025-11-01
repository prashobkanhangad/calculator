class WinningNumber {
  final int rank;
  final String number;

  WinningNumber({required this.rank, required this.number});

  factory WinningNumber.fromJson(Map<String, dynamic> json) {
    return WinningNumber(
      rank: json['rank'] ?? 0,
      number: json['number'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'rank': rank,
      'number': number,
    };
  }
}

class WinningNumbers {
  final String id;
  final String date;
  final String publishedByAdmin;
  final List<WinningNumber> numbers;
  final String? overriddenByMasterAdmin;
  final String? overrideReason;
  final DateTime createdAt;

  WinningNumbers({
    required this.id,
    required this.date,
    required this.publishedByAdmin,
    required this.numbers,
    this.overriddenByMasterAdmin,
    this.overrideReason,
    required this.createdAt,
  });

  factory WinningNumbers.fromJson(Map<String, dynamic> json) {
    return WinningNumbers(
      id: json['_id']?.toString() ?? json['id']?.toString() ?? '',
      date: json['date'] ?? '',
      publishedByAdmin: json['published_by_admin']?.toString() ?? '',
      numbers: (json['numbers'] as List<dynamic>?)
              ?.map((n) => WinningNumber.fromJson(n as Map<String, dynamic>))
              .toList() ??
          [],
      overriddenByMasterAdmin: json['overridden_by_master_admin']?.toString(),
      overrideReason: json['override_reason'],
      createdAt: DateTime.parse(json['created_at'] ?? DateTime.now().toIso8601String()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'date': date,
      'published_by_admin': publishedByAdmin,
      'numbers': numbers.map((n) => n.toJson()).toList(),
      'overridden_by_master_admin': overriddenByMasterAdmin,
      'override_reason': overrideReason,
      'created_at': createdAt.toIso8601String(),
    };
  }
}

