/// The currently signed-in user's profile, resolved from Firebase Auth
/// (falling back to the signed-in email saved locally) and the matching
/// Firestore `users` document.
class CurrentUser {
  /// Firestore `users` document id — this is the id stored on every
  /// attendance record as `user_id` / `userId`.
  final String uid;
  final String email;
  final String name;

  /// Role assigned to this user in Firestore. Standard users are `user`;
  /// administrators are `admin`.
  final String role;

  const CurrentUser({
    required this.uid,
    required this.email,
    this.name = '',
    this.role = 'user',
  });

  String get displayName => name.isEmpty ? email : name;

  bool get isAdmin => role == 'admin';
}