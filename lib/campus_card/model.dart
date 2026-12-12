import 'dart:typed_data';

class CampusCardCode {
  const CampusCardCode({
    required this.qrImageBytes,
    required this.balance,
    required this.fetchedAt,
  });

  final Uint8List qrImageBytes;
  final String? balance;
  final DateTime fetchedAt;

  static const lifetime = Duration(seconds: 60);

  Duration remaining(DateTime now) {
    final elapsed = now.difference(fetchedAt);
    if (elapsed.isNegative) return lifetime;
    final left = lifetime - elapsed;
    return left.isNegative ? Duration.zero : left;
  }

  bool isExpired(DateTime now) => remaining(now) == Duration.zero;
}

final _openIdParamPattern = RegExp(
  r'(?:^|[?&#\s])openid=([^&#\s]+)',
  caseSensitive: false,
);
final _validOpenIdPattern = RegExp(r'^[A-Za-z0-9_-]{8,128}$');
final _rawOpenIdPattern = RegExp(r'^[A-Za-z0-9_-]{16,128}$');

/// Extracts the campus card `openid` from a DingTalk URL or a raw token.
String? extractCampusCardOpenId(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) return null;

  final match = _openIdParamPattern.firstMatch(trimmed);
  if (match != null) {
    final raw = match.group(1)!;
    String decoded;
    try {
      decoded = Uri.decodeQueryComponent(raw).trim();
    } on ArgumentError {
      return null;
    }
    return _validOpenIdPattern.hasMatch(decoded) ? decoded : null;
  }

  return _rawOpenIdPattern.hasMatch(trimmed) ? trimmed : null;
}
