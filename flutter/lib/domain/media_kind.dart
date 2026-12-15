/// A photo or a video. The stored word is the enum name, `image` or `video`.
enum MediaKind {
  image,
  video;

  static MediaKind? parse(String? value) {
    for (final kind in values) {
      if (kind.name == value) return kind;
    }
    return null;
  }
}
