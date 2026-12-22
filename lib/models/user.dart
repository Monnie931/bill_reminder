class User {
  final int? id;
  final String fullName;
  final String email;
  final String passwordHash;

  User({this.id, required this.fullName, required this.email, required this.passwordHash});

  Map<String, dynamic> toMap() => {
        'id': id,
        'full_name': fullName,
        'email': email,
        'password_hash': passwordHash,
      };

  factory User.fromMap(Map<String, dynamic> m) => User(
        id: m['id'] as int?,
        fullName: m['full_name'] as String,
        email: m['email'] as String,
        passwordHash: m['password_hash'] as String,
      );
}