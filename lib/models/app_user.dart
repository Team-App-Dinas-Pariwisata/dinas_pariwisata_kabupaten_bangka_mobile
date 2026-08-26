class AppUser {
  final int id;
  final String role;
  final String name;
  final String email;
  final String? phone;
  final String? avatarUrl;

  const AppUser({
    required this.id,
    required this.role,
    required this.name,
    required this.email,
    this.phone,
    this.avatarUrl,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        id: int.tryParse('${json['id'] ?? json['uid'] ?? 0}') ?? 0,
        role: '${json['role'] ?? ''}',
        name: '${json['name'] ?? ''}',
        email: '${json['email'] ?? ''}',
        phone: json['phone']?.toString(),
        avatarUrl: (json['avatarUrl'] ?? json['avatar_url'])?.toString(),
      );
}
