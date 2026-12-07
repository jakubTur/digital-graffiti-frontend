/// why a user's images (drawings, post backgrounds, avatars) are hidden from the current user.
enum HiddenReason {
  /// the current user blocked the author, or the author blocked the current user.
  blocked('user blocked'),

  /// the author's account is disabled. hidden for everyone.
  disabled('user inactive');

  const HiddenReason(this.label);

  /// placeholder text shown in place of the hidden drawing.
  final String label;
}
