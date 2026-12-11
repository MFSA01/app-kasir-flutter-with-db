/// Model admin yang sedang login.
class Admin {
  const Admin({required this.id, required this.name, required this.username});

  final int id;
  final String name;
  final String username;

  factory Admin.fromJson(Map<String, dynamic> json) {
    return Admin(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: (json['name'] ?? '').toString(),
      username: (json['username'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{'id': id, 'name': name, 'username': username};
  }
}
