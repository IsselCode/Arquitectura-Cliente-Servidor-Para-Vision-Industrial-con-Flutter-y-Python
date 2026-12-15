enum UserRole {
  admin('Administrador'),
  technician('Técnico'),
  quality('Calidad');

  const UserRole(this.label);

  final String label;
}

typedef ServerUser = ({
  String uid,
  String displayName,
  String username,
  UserRole role,
  bool isActive,
  DateTime createdAt,
});

typedef NewUser = ({
  String username,
  String displayName,
  String password,
  UserRole role,
});

class UserChanges {
  const UserChanges({
    this.username,
    this.displayName,
    this.password,
    this.role,
    this.isActive,
  });

  final String? username;
  final String? displayName;
  final String? password;
  final UserRole? role;
  final bool? isActive;

  bool get isEmpty =>
      username == null &&
      displayName == null &&
      password == null &&
      role == null &&
      isActive == null;
}
