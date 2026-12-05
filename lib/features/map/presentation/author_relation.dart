import 'package:flutter/material.dart';

/// how the author of a post or drawing relates to the current user.
/// decides the border color of post pins and drawings
/// ([self]'s color is also used for the user's location marker).
enum AuthorRelation {
  self(Colors.green),
  friend(Colors.yellow),
  other(Colors.white);

  const AuthorRelation(this.color);

  final Color color;
}
