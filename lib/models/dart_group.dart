/// People who share one game history and win table, such as "Family" or
/// "Friday friends".
class DartGroup {
  /// The secret that lets a phone in, see [GroupCode]. Also the group's id.
  final String code;
  final String name;

  /// Hidden id of the phone that created the group.
  final String owner;

  const DartGroup({required this.code, required this.name, required this.owner});

  Map<String, dynamic> toJson() => {'code': code, 'name': name, 'owner': owner};

  factory DartGroup.fromJson(Map<String, dynamic> json) => DartGroup(
    code: json['code'] as String,
    name: json['name'] as String,
    owner: json['owner'] as String,
  );
}
