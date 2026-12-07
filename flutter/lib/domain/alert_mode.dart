/// What happens when a hold ends.
enum AlertMode {
  /// No buzz and no sound.
  off,

  /// Buzz only.
  vibrate,

  /// Buzz and play the chosen phone alert.
  sound;

  static AlertMode parse(String? name, {bool vibrate = true}) {
    for (final mode in values) {
      if (mode.name == name) return mode;
    }
    return vibrate ? AlertMode.vibrate : AlertMode.off;
  }

  AlertMode get next => switch (this) {
    off => vibrate,
    vibrate => sound,
    sound => off,
  };

  String get label => switch (this) {
    off => 'Mute',
    vibrate => 'Vibrate',
    sound => 'Vibrate and sound',
  };

  bool get buzzes => this != off;

  bool get playsSound => this == sound;
}

/// A notification sound already on the phone. An empty [uri] is the default.
class AlertSound {
  const AlertSound({required this.uri, required this.title});

  final String uri;
  final String title;
}
