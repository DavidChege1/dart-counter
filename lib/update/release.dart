/// A published version of the app, from GitHub's list of releases.
class Release {
  final String version;
  final Uri apk;
  final int size;

  /// What the downloaded file must match, in hex.
  final String sha256;

  const Release({
    required this.version,
    required this.apk,
    required this.size,
    required this.sha256,
  });

  /// Null when the release has no Android app that can be checked.
  static Release? fromGitHub(Map<String, dynamic> json) {
    if (json['draft'] == true || json['prerelease'] == true) return null;
    final version = (json['tag_name'] as String).replaceFirst(RegExp('^v'), '');
    if (_numbers(version) == null) return null;
    for (final asset in (json['assets'] as List).cast<Map<String, dynamic>>()) {
      final digest = asset['digest'] as String? ?? '';
      if (!(asset['name'] as String).endsWith('.apk') || !digest.startsWith('sha256:')) continue;
      return Release(
        version: version,
        apk: Uri.parse(asset['browser_download_url'] as String),
        size: asset['size'] as int,
        sha256: digest.substring('sha256:'.length).toLowerCase(),
      );
    }
    return null;
  }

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
