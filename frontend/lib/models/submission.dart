class Submission {
  final String id;
  final String userId;
  final String? userName;
  final String? userMobile;
  final String adminId;
  final String number;
  final int count;
  final int amount;
  final String submissionType;
  final String status;
  final DateTime createdAt;

  Submission({
    required this.id,
    required this.userId,
    this.userName,
    this.userMobile,
    required this.adminId,
    required this.number,
    required this.count,
    required this.amount,
    required this.submissionType,
    required this.status,
    required this.createdAt,
  });

  factory Submission.fromJson(Map<String, dynamic> json) {
    // Handle populated user_id which might be an object
    String userId = '';
    String? userName;
    String? userMobile;
    
    if (json['user_id'] != null) {
      if (json['user_id'] is Map) {
        userId = json['user_id']['_id']?.toString() ?? '';
        userName = json['user_id']['name']?.toString();
        userMobile = json['user_id']['mobile']?.toString();
      } else {
        userId = json['user_id'].toString();
      }
    }
    
    // Handle populated admin_id which might be an object
    String adminId = '';
    if (json['admin_id'] != null) {
      adminId = json['admin_id'] is Map ? json['admin_id']['_id']?.toString() ?? '' : json['admin_id'].toString();
    }
    
    // Handle created_at which might be a string or DateTime object
    DateTime createdAt;
    if (json['created_at'] is DateTime) {
      createdAt = json['created_at'];
    } else if (json['created_at'] != null) {
      try {
        createdAt = DateTime.parse(json['created_at'].toString());
      } catch (e) {
        createdAt = DateTime.now();
      }
    } else {
      createdAt = DateTime.now();
    }
    
    return Submission(
      id: json['_id']?.toString() ?? '', // Changed from 'id' to '_id'
      userId: userId,
      userName: userName,
      userMobile: userMobile,
      adminId: adminId,
      number: json['number']?.toString() ?? '',
      count: json['count'] is int ? json['count'] : (json['count'] is double ? json['count'].toInt() : 1),
      amount: json['amount'] is int ? json['amount'] : (json['amount'] is double ? json['amount'].toInt() : 10),
      submissionType: json['submission_type']?.toString() ?? 'manual',
      status: json['status']?.toString() ?? 'paid',
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'admin_id': adminId,
      'number': number,
      'count': count,
      'amount': amount,
      'submission_type': submissionType,
      'status': status,
      'created_at': createdAt.toIso8601String(),
    };
  }
}

