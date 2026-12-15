/// One person on this phone. A later backend can load and save the same id.
class Profile {
  const Profile({required this.id, required this.name});

  final String id;
  final String name;

  Map<String, dynamic> toJson() => {'id': id, 'name': name};
}

/// The profile that already owned every row before profiles were added.
const melissaProfileId = 'me';

const melissaProfileName = 'Melissa';

const melissaProfile = Profile(id: melissaProfileId, name: melissaProfileName);

var _nextProfile = 0;

String newProfileId() {
  _nextProfile += 1;
  return 'profile-${DateTime.now().microsecondsSinceEpoch}-$_nextProfile';
}
