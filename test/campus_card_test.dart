import 'dart:convert';
import 'dart:io';

import 'package:bitree/app/ui/app_screen.dart';
import 'package:bitree/campus_card/client.dart';
import 'package:bitree/campus_card/controller.dart';
import 'package:bitree/campus_card/errors.dart';
import 'package:bitree/campus_card/model.dart';
import 'package:bitree/campus_card/ui/campus_card_screen.dart';
import 'package:bitree/core/platform/campus_card_platform.dart';
import 'package:bitree/l10n/l10n.dart';
import 'package:bitree/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/http.dart';
import 'support/test_app.dart';

// Minimal valid 1x1 transparent PNG.
const _samplePngBase64 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';

class _FakeCampusCardClient extends CampusCardClient {
  _FakeCampusCardClient(this.handler);

  final Future<CampusCardCode> Function(String openId) handler;
  final List<String> fetchedOpenIds = [];

  @override
  Future<CampusCardCode> fetch(String openId) {
    fetchedOpenIds.add(openId);
    return handler(openId);
  }
}

class _FakeCampusCardPlatform extends CampusCardPlatform {
  _FakeCampusCardPlatform({
    this.pendingOpen = false,
    this.pinResult = true,
    this.tileResult = TileAddResult.added,
  });

  bool pendingOpen;
  bool pinResult;
  TileAddResult tileResult;
  VoidCallback? _onOpen;
  final List<bool> brightnessCalls = [];
  int pinCalls = 0;
  int tileCalls = 0;

  void triggerOpen() => _onOpen?.call();

  @override
  Future<bool> takePendingOpen() async {
    final result = pendingOpen;
    pendingOpen = false;
    return result;
  }

  @override
  void watchOpenRequests(VoidCallback onOpen) {
    _onOpen = onOpen;
  }

  @override
  Future<CampusCardCapabilities> capabilities() async =>
      const CampusCardCapabilities(
        supportsQuickEntries: true,
        canPinShortcut: true,
        canRequestTile: true,
      );

  @override
  Future<bool> pinShortcut() async {
    pinCalls++;
    return pinResult;
  }

  @override
  Future<TileAddResult> requestAddTile() async {
    tileCalls++;
    return tileResult;
  }

  @override
  Future<void> setMaxBrightness(bool enabled) async {
    brightnessCalls.add(enabled);
  }

  @override
  void dispose() {
    _onOpen = null;
  }
}

CampusCardCode _sampleCode({String? balance = '42.50', DateTime? fetchedAt}) =>
    CampusCardCode(
      qrImageBytes: base64Decode(_samplePngBase64),
      balance: balance,
      fetchedAt: fetchedAt ?? DateTime(2026, 12, 12, 12, 0),
    );

Widget _testApp(Widget home, {Locale locale = const Locale('zh')}) =>
    MaterialApp(
      theme: bitreeTheme(Brightness.light),
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: bitreeLocalizationsDelegates,
      home: home,
    );

void main() {
  group('extractCampusCardOpenId', () {
    test('extracts openid from full DingTalk URL and ignores extra params', () {
      expect(
        extractCampusCardOpenId(
          'https://dkykt.info.bit.edu.cn/home/openHomePage?openid=AbCdEf1234567890&foo=bar#hash',
        ),
        'AbCdEf1234567890',
      );
      expect(
        extractCampusCardOpenId('  OPENID=DCFDE1134D316C1242D25B6EAB6B41A3  '),
        'DCFDE1134D316C1242D25B6EAB6B41A3',
      );
    });

    test('accepts raw token and rejects invalid inputs', () {
      expect(
        extractCampusCardOpenId('DCFDE1134D316C1242D25B6EAB6B41A3'),
        'DCFDE1134D316C1242D25B6EAB6B41A3',
      );
      expect(extractCampusCardOpenId(''), isNull);
      expect(extractCampusCardOpenId('hello world'), isNull);
      expect(extractCampusCardOpenId('short'), isNull);
      expect(
        extractCampusCardOpenId(
          'https://dkykt.info.bit.edu.cn/home/openHomePage?openid=bad/value',
        ),
        isNull,
      );
    });
  });

  group('parseVirtualCardHtml', () {
    test('extracts QR PNG bytes with embedded whitespace and balance', () {
      final splitBase64 =
          '${_samplePngBase64.substring(0, 20)}\n  ${_samplePngBase64.substring(20)}';
      final html =
          '''
        <html><body>
          <img src="data:image/png;base64,$splitBase64">
          <p>余额：128.45 元</p>
        </body></html>
      ''';
      final now = DateTime(2026, 12, 12, 12, 0);
      final code = parseVirtualCardHtml(html, fetchedAt: now);

      expect(code.qrImageBytes, base64Decode(_samplePngBase64));
      expect(code.balance, '128.45');
      expect(code.fetchedAt, now);
    });

    test('succeeds when balance text is absent', () {
      final html = '<img src="data:image/png;base64,$_samplePngBase64">';
      final code = parseVirtualCardHtml(html);

      expect(code.qrImageBytes, isNotEmpty);
      expect(code.balance, isNull);
    });

    test('extracts server error message when QR is missing', () {
      const html = '''
        <html><body>
          <p class="fr" id="message">认证错误。请联系管理员</p>
        </body></html>
      ''';
      expect(
        () => parseVirtualCardHtml(html),
        throwsA(
          isA<CampusCardFailure>()
              .having((e) => e.issue, 'issue', CampusCardIssue.authFailed)
              .having((e) => e.detail, 'detail', '认证错误。请联系管理员'),
        ),
      );
    });
  });

  group('CampusCardClient', () {
    test('passes session cookie and DingTalk User-Agent across two requests', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);

      final seenPaths = <String>[];
      String? virtualCardCookie;
      String? virtualCardUa;

      server.listen((request) async {
        seenPaths.add(request.uri.path);
        if (request.uri.path == '/dkykt.info.bit.edu.cn/home/openHomePage') {
          expect(request.uri.queryParameters['openid'], 'VALID_OPENID_123456');
          request.response.cookies.add(Cookie('JSESSIONID', 'SESSION_ABC'));
          request.response.write('<html>ok</html>');
          await request.response.close();
          return;
        }
        if (request.uri.path ==
            '/dkykt.info.bit.edu.cn/virtualcard/openVirtualcard') {
          expect(request.uri.queryParameters['openid'], 'VALID_OPENID_123456');
          expect(request.uri.queryParameters['displayflag'], '1');
          expect(request.uri.queryParameters['id'], '1');
          virtualCardCookie = request.headers.value(HttpHeaders.cookieHeader);
          virtualCardUa = request.headers.value(HttpHeaders.userAgentHeader);
          request.response.write(
            '<img src="data:image/png;base64,$_samplePngBase64"><p>余额: 56.78 元</p>',
          );
          await request.response.close();
          return;
        }
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
      });

      final code = await HttpOverrides.runWithHttpOverrides(
        () => CampusCardClient().fetch('VALID_OPENID_123456'),
        LocalHttpOverrides(server.port),
      );

      expect(seenPaths, [
        '/dkykt.info.bit.edu.cn/home/openHomePage',
        '/dkykt.info.bit.edu.cn/virtualcard/openVirtualcard',
      ]);
      expect(virtualCardCookie, contains('JSESSIONID=SESSION_ABC'));
      expect(virtualCardUa, 'DingTalk');
      expect(code.balance, '56.78');
      expect(code.qrImageBytes, base64Decode(_samplePngBase64));
    });

    test(
      'rejects cross-host redirects to protect openid and cookies',
      () async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(server.close);

        server.listen((request) async {
          request.response.statusCode = HttpStatus.found;
          request.response.headers.set(
            HttpHeaders.locationHeader,
            'https://evil.example/steal',
          );
          await request.response.close();
        });

        await HttpOverrides.runWithHttpOverrides(
          () => expectLater(
            () => CampusCardClient().fetch('VALID_OPENID_123456'),
            throwsA(
              isA<CampusCardFailure>().having(
                (e) => e.issue,
                'issue',
                CampusCardIssue.authFailed,
              ),
            ),
          ),
          LocalHttpOverrides(server.port),
        );
      },
    );
  });

  group('CampusCardController', () {
    test(
      'saveLink verifies before saving and preserves existing link on failure',
      () async {
        final storage = MemoryCampusCardStorage('EXISTING_OPENID_1234');
        final client = _FakeCampusCardClient((openId) async {
          if (openId == 'BROKEN_OPENID_1234') {
            throw const CampusCardFailure(CampusCardIssue.authFailed);
          }
          return _sampleCode(balance: '99.00');
        });
        final controller = CampusCardController(
          storage: storage,
          client: client,
        );
        addTearDown(controller.dispose);

        await controller.load();
        expect(controller.hasLink, isTrue);

        await expectLater(
          () => controller.saveLink(
            'https://dkykt.info.bit.edu.cn/home/openHomePage?openid=BROKEN_OPENID_1234',
          ),
          throwsA(
            isA<CampusCardFailure>().having(
              (e) => e.issue,
              'issue',
              CampusCardIssue.authFailed,
            ),
          ),
        );
        expect(storage.openId, 'EXISTING_OPENID_1234');

        await controller.saveLink(
          'https://dkykt.info.bit.edu.cn/home/openHomePage?openid=FRESH_OPENID_5678',
        );
        expect(storage.openId, 'FRESH_OPENID_5678');
        expect(controller.code?.balance, '99.00');

        await controller.clearLink();
        expect(storage.openId, isNull);
        expect(controller.hasLink, isFalse);
        expect(controller.code, isNull);
      },
    );
  });

  group('CampusCardScreen', () {
    testWidgets('shows disclaimer modal on first open and pops when declined', (
      tester,
    ) async {
      final controller = CampusCardController(
        storage: MemoryCampusCardStorage('VALID_OPENID_123456'),
        client: _FakeCampusCardClient((_) async => _sampleCode()),
      );
      final platform = _FakeCampusCardPlatform();
      var accepted = false;
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _testApp(
          Builder(
            builder: (context) => Scaffold(
              body: FilledButton(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => CampusCardScreen(
                      controller: controller,
                      platform: platform,
                      disclaimerAccepted: accepted,
                      onAcceptDisclaimer: () async => accepted = true,
                    ),
                  ),
                ),
                child: const Text('打开'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('打开'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(platform.brightnessCalls, isEmpty);

      // Declining closes the campus card route.
      await tester.tap(find.text('退出'));
      await tester.pumpAndSettle();
      expect(find.byType(CampusCardScreen), findsNothing);
      expect(accepted, isFalse);

      // Accepting stays on the page, boosts brightness, and persists acceptance.
      await tester.tap(find.text('打开'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('我已了解并继续'));
      await tester.pumpAndSettle();
      expect(find.byType(CampusCardScreen), findsOneWidget);
      expect(accepted, isTrue);
      expect(platform.brightnessCalls, [true]);
    });

    testWidgets(
      'sets up link, displays QR and balance, boosts brightness, and triggers quick actions',
      (tester) async {
        final now = DateTime(2026, 12, 12, 12, 0);
        final storage = MemoryCampusCardStorage();
        final client = _FakeCampusCardClient(
          (_) async => _sampleCode(balance: '38.60', fetchedAt: now),
        );
        final controller = CampusCardController(
          storage: storage,
          client: client,
        );
        final platform = _FakeCampusCardPlatform(
          pinResult: false,
          tileResult: TileAddResult.added,
        );
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          _testApp(
            CampusCardScreen(
              controller: controller,
              platform: platform,
              disclaimerAccepted: true,
              clock: () => now,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('保存并获取付款码'), findsOneWidget);
        expect(find.text('免责声明'), findsOneWidget);
        await tester.enterText(find.byType(TextField), 'not a link');
        await tester.tap(find.text('保存并获取付款码'));
        await tester.pumpAndSettle();
        expect(find.textContaining('未找到有效的 openid'), findsOneWidget);
        expect(find.text('not a link'), findsOneWidget);

        await tester.enterText(
          find.byType(TextField),
          'https://dkykt.info.bit.edu.cn/home/openHomePage?openid=VALID_OPENID_123456',
        );
        await tester.tap(find.text('保存并获取付款码'));
        await tester.pumpAndSettle();

        expect(find.text('¥38.60'), findsOneWidget);
        expect(find.byType(Image), findsOneWidget);
        expect(platform.brightnessCalls, [true]);

        await tester.ensureVisible(find.text('固定到桌面'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('固定到桌面'));
        await tester.pumpAndSettle();
        expect(platform.pinCalls, 1);
        expect(find.textContaining('长按 BITree 图标'), findsOneWidget);
        await tester.pump(const Duration(seconds: 3));

        await tester.ensureVisible(find.text('添加到快捷磁贴'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('添加到快捷磁贴'));
        await tester.pumpAndSettle();
        expect(platform.tileCalls, 1);
        expect(find.text('已添加「北理一卡通」快捷磁贴'), findsOneWidget);
        await tester.ensureVisible(find.text('免责声明'));
        expect(find.text('免责声明'), findsOneWidget);

        await tester.pumpWidget(_testApp(const SizedBox.shrink()));
        await tester.pumpAndSettle();
        expect(platform.brightnessCalls.last, isFalse);
      },
    );
  });

  group('AppScreen campus card launch routing', () {
    testWidgets(
      'opens CampusCardScreen on cold start and deduplicates warm triggers',
      (tester) async {
        final campusCard = CampusCardController(
          storage: MemoryCampusCardStorage(),
          client: _FakeCampusCardClient((_) async => _sampleCode()),
        );
        final platform = _FakeCampusCardPlatform(pendingOpen: true);
        final appController = TestAppController(
          campusCard: campusCard,
          campusCardPlatform: platform,
        );
        await appController.prepareFirstFrame();

        await tester.pumpWidget(
          _testApp(
            AppScreen(
              controller: appController,
              updateChecker: (_, {silent = false}) async {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(CampusCardScreen), findsOneWidget);
        expect(find.byType(AlertDialog), findsOneWidget);
        await tester.tap(find.text('我已了解并继续'));
        await tester.pumpAndSettle();
        expect(appController.settings.campusCardDisclaimerAccepted, isTrue);

        platform.triggerOpen();
        await tester.pumpAndSettle();
        expect(find.byType(CampusCardScreen), findsOneWidget);

        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(find.byType(CampusCardScreen), findsNothing);

        platform.triggerOpen();
        await tester.pumpAndSettle();
        expect(find.byType(CampusCardScreen), findsOneWidget);
        expect(find.byType(AlertDialog), findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );
  });
}
