import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'errors.dart';
import 'model.dart';

final _qrBase64Pattern = RegExp(
  r'data:image/png;base64,([A-Za-z0-9+/=\s]+)',
  caseSensitive: false,
);
final _balancePattern = RegExp(r'余额[：:]\s*(-?[0-9]+(?:\.[0-9]+)?)\s*元');
final _whitespacePattern = RegExp(r'\s+');
final _serverMessagePattern = RegExp(
  r'''<p\b[^>]*\bid=["']message["'][^>]*>([^<]+)</p>''',
  caseSensitive: false,
);

/// Parses the virtual card HTML returned by `dkykt.info.bit.edu.cn`.
CampusCardCode parseVirtualCardHtml(String html, {DateTime? fetchedAt}) {
  final qrMatch = _qrBase64Pattern.firstMatch(html);
  if (qrMatch == null) {
    final serverMessage = _serverMessagePattern
        .firstMatch(html)
        ?.group(1)
        ?.trim();
    throw CampusCardFailure(
      CampusCardIssue.authFailed,
      detail: serverMessage != null && serverMessage.isNotEmpty
          ? serverMessage
          : null,
    );
  }

  final cleaned = qrMatch.group(1)!.replaceAll(_whitespacePattern, '');
  try {
    final bytes = base64Decode(cleaned);
    if (bytes.isEmpty) {
      throw const CampusCardFailure(CampusCardIssue.authFailed);
    }
    final balance = _balancePattern.firstMatch(html)?.group(1);
    return CampusCardCode(
      qrImageBytes: bytes,
      balance: balance,
      fetchedAt: fetchedAt ?? DateTime.now(),
    );
  } on FormatException {
    throw const CampusCardFailure(CampusCardIssue.authFailed);
  }
}

class CampusCardClient {
  CampusCardClient({
    this.timeout = const Duration(seconds: 12),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  static final _baseUri = Uri.https('dkykt.info.bit.edu.cn');
  static const _dingTalkUserAgent = 'DingTalk';
  static const _maxRedirects = 5;
  final Duration timeout;
  final DateTime Function() _clock;

  Future<CampusCardCode> fetch(String openId) async {
    final client = HttpClient()..connectionTimeout = timeout;
    final cookies = <String, String>{};
    try {
      await _get(
        client,
        _baseUri.replace(
          path: '/home/openHomePage',
          queryParameters: {'openid': openId},
        ),
        cookies,
      );

      final html = await _get(
        client,
        _baseUri.replace(
          path: '/virtualcard/openVirtualcard',
          queryParameters: {'openid': openId, 'displayflag': '1', 'id': '1'},
        ),
        cookies,
      );

      return parseVirtualCardHtml(html, fetchedAt: _clock());
    } on CampusCardFailure {
      rethrow;
    } on TimeoutException {
      throw const CampusCardFailure(CampusCardIssue.timeout);
    } on SocketException catch (error) {
      throw CampusCardFailure(
        CampusCardIssue.networkFailed,
        detail: error.message,
      );
    } on HandshakeException catch (error) {
      throw CampusCardFailure(
        CampusCardIssue.networkFailed,
        detail: error.message,
      );
    } on HttpException catch (error) {
      throw CampusCardFailure(
        CampusCardIssue.networkFailed,
        detail: error.message,
      );
    } finally {
      client.close(force: true);
    }
  }

  Future<String> _get(
    HttpClient client,
    Uri initialUri,
    Map<String, String> cookies,
  ) async {
    var uri = initialUri;
    for (var hop = 0; hop <= _maxRedirects; hop++) {
      final request = await client.getUrl(uri).timeout(timeout);
      request.followRedirects = false;
      request.headers.set(HttpHeaders.userAgentHeader, _dingTalkUserAgent);
      request.headers.set(
        HttpHeaders.acceptHeader,
        'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
      );
      if (cookies.isNotEmpty) {
        request.headers.set(
          HttpHeaders.cookieHeader,
          cookies.entries.map((e) => '${e.key}=${e.value}').join('; '),
        );
      }

      final response = await request.close().timeout(timeout);
      for (final cookie in response.cookies) {
        if (cookie.name.isNotEmpty) {
          cookies[cookie.name] = cookie.value;
        }
      }

      if (response.isRedirect) {
        await response.drain<void>().timeout(timeout);
        final location = response.headers.value(HttpHeaders.locationHeader);
        if (location == null || location.isEmpty) {
          throw const CampusCardFailure(CampusCardIssue.authFailed);
        }
        final next = uri.resolve(location);
        if (next.host != _baseUri.host) {
          throw const CampusCardFailure(CampusCardIssue.authFailed);
        }
        uri = next;
        continue;
      }

      final body = await response
          .transform(const Utf8Decoder(allowMalformed: true))
          .join()
          .timeout(timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw CampusCardFailure(
          CampusCardIssue.networkFailed,
          detail: 'HTTP ${response.statusCode}',
        );
      }
      return body;
    }
    throw const CampusCardFailure(CampusCardIssue.authFailed);
  }
}
