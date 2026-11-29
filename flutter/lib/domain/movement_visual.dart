/// How a movement is drawn. [representation] and [thumbnail] are repo paths,
/// like `visuals/arch-roll.mp4`. [localRepresentation] and [localThumbnail]
/// are files on the device. Null until that file exists.
class MovementVisual {
  const MovementVisual({
    required this.movementId,
    this.representation,
    this.thumbnail,
    this.localRepresentation,
    this.localThumbnail,
  });

  factory MovementVisual.fromJson(Map<String, dynamic> json) {
    return MovementVisual(
      movementId: json['movementId'] as String,
      representation: json['representation'] as String?,
      thumbnail: json['thumbnail'] as String?,
    );
  }

  final String movementId;

  /// The looping clip bundled with the app.
  final String? representation;

  /// A still frame from the clip, bundled with the app.
  final String? thumbnail;

  /// A clip stored on the device. Wins over [representation] for playback.
  final String? localRepresentation;

  /// A photo stored on the device. Wins over [thumbnail].
  final String? localThumbnail;
}
