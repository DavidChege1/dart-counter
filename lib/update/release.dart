/// A published version of the app, described by the `update.json` that
/// `tool/prepare_release.dart` writes for each release.
class Release {
  final String version;

  /// The app's file name in the release.
  final String apk;
  final int size;

  /// What the downloaded file must match, in hex.
  final String sha256;

  const Release({
    required this.version,
    required this.apk,
    required this.size,
    required this.sha256,
  });

  factory Release.fromJson(Map<String, dynamic> json) {
    final release = Release(
      version: json['version'] as String,
      apk: json['apk'] as String,
      size: json['size'] as int,
      sha256: json['sha256'] as String,
    );
    if (_numbers(release.version) == null || !RegExp(r'^[\w.-]+\.apk$').hasMatch(release.apk)) {
      throw const FormatException('not a release');
    }
    return release;
  }

  Map<String, dynamic> toJson() => {
    'version': version,
    'apk': apk,
    'size': size,
    'sha256': sha256,
  };

  bool isNewerThan(String installed) {
    final mine = _numbers(version), theirs = _numbers(installed);
    if (mine == null || theirs == null) return false;
    for (var i = 0; i < 3; i++) {
      if (mine[i] != theirs[i]) return mine[i] > theirs[i];
    }
    return false;
  }

  static List<int>? _numbers(String version) {
    final match = RegExp(r'^(\d+)\.(\d+)\.(\d+)$').firstMatch(version);
    return match == null ? null : [for (var i = 1; i <= 3; i++) int.parse(match[i]!)];
  }
}
