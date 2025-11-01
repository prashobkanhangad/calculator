class User {
  final String id;
  final String name;
  final String? email;
  final String? mobile;
  final String role;
  final String? createdBy;
  final int? unlockNumber;
  final String status;

  User({
    required this.id,
    required this.name,
    this.email,
    this.mobile,
    required this.role,
    this.createdBy,
    this.unlockNumber,
    required this.status,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'] ?? json['_id'] ?? '',
      name: json['name'] ?? '',
      email: json['email'],
      mobile: json['mobile'],
      role: json['role'] ?? 'user',
      createdBy: json['created_by'],
      unlockNumber: json['unlock_number'],
      status: json['status'] ?? 'active',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'mobile': mobile,
      'role': role,
      'created_by': createdBy,
      'unlock_number': unlockNumber,
      'status': status,
    };
  }
}

