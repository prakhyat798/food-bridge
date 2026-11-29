/// An NGO or rider account as seen on the admin approval screen.
class AdminAccount {
  const AdminAccount({
    required this.id,
    required this.role,
    required this.verified,
    this.email,
    this.fullName,
    this.organizationName,
    this.createdAt,
  });

  final String id;
  final String role; // 'ngo' or 'rider'
  final bool verified;
  final String? email;
  final String? fullName;
  final String? organizationName;
  final DateTime? createdAt;

  String get displayName {
    final name = fullName?.trim();
    if (name != null && name.isNotEmpty) return name;
    return email ?? 'Unnamed account';
  }

  String get roleLabel => role == 'ngo' ? 'NGO' : 'Rider';

  AdminAccount copyWith({bool? verified}) => AdminAccount(
        id: id,
        role: role,
        verified: verified ?? this.verified,
        email: email,
        fullName: fullName,
        organizationName: organizationName,
        createdAt: createdAt,
      );

  factory AdminAccount.fromJson(Map<String, dynamic> json) => AdminAccount(
        id: json['id'] as String,
        role: json['role'] as String,
        verified: json['verified'] as bool? ?? false,
        email: json['email'] as String?,
        fullName: json['full_name'] as String?,
        organizationName: json['organization_name'] as String?,
        createdAt: json['created_at'] == null
            ? null
            : DateTime.tryParse(json['created_at'] as String),
      );
}
