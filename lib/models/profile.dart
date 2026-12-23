/// One person whose medicines are kept separately on this phone.
///
/// Profiles are only an organising label chosen by the user, for
/// example a parent or a child. They hold no account and no medical
/// information beyond the medicines the user entered for that person.
library;

/// Id of the profile that existed before family profiles. Medicines
/// saved by older versions have no profile id and belong here, so an
/// upgrade never loses or moves them.
const defaultProfileId = 'me';

class FamilyProfile {
  const FamilyProfile({required this.id, required this.name});

  final String id;

  /// Name as typed by the user. Empty for the default profile, whose
  /// label follows the app language instead.
  final String name;

  bool get isDefault => id == defaultProfileId;

  Map<String, dynamic> toJson() => {'id': id, 'name': name};

  factory FamilyProfile.fromJson(Map<String, dynamic> json) => FamilyProfile(
    id: json['id'] as String? ?? defaultProfileId,
    name: json['name'] as String? ?? '',
  );
}
