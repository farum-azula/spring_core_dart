// The Mini App's client (APP-8, APP-9, APP-14, APP-16) on the VM, with
// FakeTelegramWebApp: the start policy's calls in order, popups as
// futures and their limits, the three storages with their limits, links
// and invoices, theme params, events, versions, buttons, and the bridge
// outside a browser.
import 'dart:async';

import 'package:spring_boot_starter_telegram/src/mini_app/client/fake_telegram_web_app.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_events.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_haptics.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_limits.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_links.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_permissions.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_popups.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_start.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_storages.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_types.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/telegram_web_app.dart';
import 'package:test/test.dart';

const _start = ['expand', 'disableVerticalSwipes'];

Matcher _unsupported(String member, String version) => throwsA(
  isA<MiniAppUnsupportedError>()
      .having((error) => error.member, 'member', member)
      .having((error) => error.requiredVersion, 'requiredVersion', version),
);

void main() {
  group('the start policy', () {
    test('expand and disableVerticalSwipes before ready, again after the '
        'first frame', () {
      final telegram = FakeTelegramWebApp();
      final start = MiniAppStart(telegram)..start();
      expect(telegram.methods, _start);

      start.firstFrame();
      expect(telegram.methods, [..._start, ..._start, 'ready']);
      expect(telegram.isExpanded, isTrue);
      expect(telegram.isVerticalSwipesEnabled, isFalse);
      expect(telegram.isReady, isTrue);
    });

    test('again on activated and fullscreenChanged, until stopped', () async {
      final telegram = FakeTelegramWebApp();
      final start = MiniAppStart(telegram)
        ..start()
        ..firstFrame();
      telegram.calls.clear();

      await telegram.emit(MiniAppEvents.activated);
      expect(telegram.methods, _start);

      telegram.calls.clear();
      await telegram.emit(MiniAppEvents.fullscreenChanged);
      expect(telegram.methods, _start);

      telegram.calls.clear();
      await telegram.emit(MiniAppEvents.deactivated);
      await telegram.emit(MiniAppEvents.themeChanged);
      expect(telegram.methods, isEmpty);

      await start.stop();
      await telegram.emit(MiniAppEvents.activated);
      expect(telegram.methods, isEmpty);
    });

    test(
      'entering fullscreen re-applies it through fullscreenChanged',
      () async {
        final telegram = FakeTelegramWebApp();
        MiniAppStart(telegram).start();
        telegram
          ..calls.clear()
          ..requestFullscreen();
        await pumpEventQueue();
        expect(telegram.methods, ['requestFullscreen', ..._start]);
        expect(telegram.isFullscreen, isTrue);
      },
    );

    test('a Telegram app older than 7.7 is only expanded', () async {
      final telegram = FakeTelegramWebApp(version: '7.6');
      MiniAppStart(telegram)
        ..start()
        ..firstFrame();
      await telegram.emit(MiniAppEvents.activated);
      expect(telegram.methods, ['expand', 'expand', 'ready', 'expand']);
      expect(telegram.isVerticalSwipesEnabled, isTrue);
    });

    test('verticalSwipes: true keeps them; expand: false does not expand', () {
      final telegram = FakeTelegramWebApp();
      MiniAppStart(telegram)
        ..start(expand: false, verticalSwipes: true)
        ..firstFrame();
      expect(telegram.methods, ['ready']);
      expect(telegram.isVerticalSwipesEnabled, isTrue);
      expect(telegram.isExpanded, isFalse);
    });

    test('closing confirmation when asked, after the swipes', () {
      final telegram = FakeTelegramWebApp();
      MiniAppStart(telegram).start(closingConfirmation: true);
      expect(telegram.methods, [..._start, 'enableClosingConfirmation']);
      expect(telegram.isClosingConfirmationEnabled, isTrue);

      final old = FakeTelegramWebApp(version: '6.1');
      MiniAppStart(old).start(closingConfirmation: true);
      expect(old.methods, ['expand']);
    });

    test('ready only once', () {
      final telegram = FakeTelegramWebApp();
      MiniAppStart(telegram)
        ..firstFrame()
        ..firstFrame();
      expect(telegram.methods, [..._start, 'ready']);
    });
  });

  group('popups', () {
    test(
      'an alert completes when closed; the fake fires popupClosed',
      () async {
        final telegram = FakeTelegramWebApp();
        final closed = telegram.popupClosed.first;
        await MiniAppPopups(telegram).alert('Saved');
        expect(
          telegram.calls.single,
          const TelegramWebAppCall('showAlert', [
            'Saved',
          ]),
        );
        expect(await closed, '');
      },
    );

    test('confirm: true for OK, false for Cancel', () async {
      final telegram = FakeTelegramWebApp();
      final popups = MiniAppPopups(telegram);
      expect(await popups.confirm('Delete?'), isTrue);

      telegram.popupAnswer = (params) {
        expect(params.buttons.map((button) => button.type), [
          MiniAppPopupButtonType.ok,
          MiniAppPopupButtonType.cancel,
        ]);
        return '';
      };
      expect(await popups.confirm('Delete?'), isFalse);
    });

    test('a popup answers the pressed button, null when none', () async {
      final telegram = FakeTelegramWebApp()..popupAnswer = (_) => 'discard';
      final popups = MiniAppPopups(telegram);
      const params = MiniAppPopupParams(
        title: 'Draft',
        message: 'Keep the draft?',
        buttons: [
          MiniAppPopupButton('keep', 'Keep'),
          MiniAppPopupButton.destructive('discard', 'Discard'),
          MiniAppPopupButton.cancel(),
        ],
      );
      expect(await popups.popup(params), 'discard');

      telegram.popupAnswer = (_) => null;
      expect(await popups.popup(params), isNull);
    });

    test('popups open one after another', () async {
      final telegram = FakeTelegramWebApp();
      final first = Completer<String?>();
      telegram.popupAnswer = (_) => first.future;
      final popups = MiniAppPopups(telegram);
      final one = popups.alert('one');
      final two = popups.alert('two');
      await pumpEventQueue();
      expect(telegram.methods, ['showAlert']);

      telegram.popupAnswer = (_) => '';
      first.complete('');
      await Future.wait([one, two]);
      expect(telegram.calls.map((call) => call.arguments.single), [
        'one',
        'two',
      ]);
    });

    test('limits are checked before the call', () async {
      final telegram = FakeTelegramWebApp();
      final popups = MiniAppPopups(telegram);
      expect(() => popups.alert(''), throwsArgumentError);
      expect(() => popups.alert('   '), throwsArgumentError);
      expect(() => popups.confirm('x' * 257), throwsArgumentError);
      expect(
        () => popups.popup(MiniAppPopupParams(title: 't' * 65, message: 'm')),
        throwsArgumentError,
      );
      expect(
        () => popups.popup(const MiniAppPopupParams(message: 'm', buttons: [])),
        throwsArgumentError,
      );
      expect(
        () => popups.popup(
          const MiniAppPopupParams(
            message: 'm',
            buttons: [
              MiniAppPopupButton.ok(),
              MiniAppPopupButton.close(),
              MiniAppPopupButton.cancel(),
              MiniAppPopupButton('more', 'More'),
            ],
          ),
        ),
        throwsArgumentError,
      );
      expect(
        () => popups.popup(
          const MiniAppPopupParams(
            message: 'm',
            buttons: [MiniAppPopupButton('blank', ' ')],
          ),
        ),
        throwsArgumentError,
      );
      expect(
        () => popups.popup(
          MiniAppPopupParams(
            message: 'm',
            buttons: [MiniAppPopupButton.ok('i' * 65)],
          ),
        ),
        throwsArgumentError,
      );
      expect(telegram.calls, isEmpty);
      await popups.alert('x' * 256);
      expect(telegram.methods, ['showAlert']);
    });

    test('before Bot API 6.2 the future fails, naming the version', () {
      final telegram = FakeTelegramWebApp(version: '6.1');
      final popups = MiniAppPopups(telegram);
      expect(popups.isSupported, isFalse);
      expect(popups.alert('Saved'), _unsupported('showAlert', '6.2'));
      expect(telegram.calls, isEmpty);
    });
  });

  group('cloud storage', () {
    test('round trips; a missing key reads null', () async {
      final telegram = FakeTelegramWebApp();
      final cloud = MiniAppCloudStorage(telegram);
      await cloud.write('draft', 'milk');
      await cloud.write('list-1_a', 'eggs');
      expect(await cloud.read('draft'), 'milk');
      expect(await cloud.read('missing'), isNull);
      expect(await cloud.readAll(['draft', 'missing', 'list-1_a']), {
        'draft': 'milk',
        'list-1_a': 'eggs',
      });
      expect(await cloud.keys(), ['draft', 'list-1_a']);
      await cloud.remove('draft');
      await cloud.removeAll(['list-1_a']);
      expect(telegram.cloudStorage.items, isEmpty);
    });

    test('keys and values are checked before the call', () {
      final telegram = FakeTelegramWebApp();
      final cloud = MiniAppCloudStorage(telegram);
      expect(() => cloud.write('', 'v'), throwsArgumentError);
      expect(() => cloud.write('a b', 'v'), throwsArgumentError);
      expect(() => cloud.write('ключ', 'v'), throwsArgumentError);
      expect(() => cloud.write('k' * 129, 'v'), throwsArgumentError);
      expect(() => cloud.write('k', 'v' * 4097), throwsArgumentError);
      expect(() => cloud.read('a.b'), throwsArgumentError);
      expect(() => cloud.readAll(['ok', 'not ok']), throwsArgumentError);
      expect(telegram.calls, isEmpty);
      expect(cloud.write('k' * 128, 'v' * 4096), completes);
    });

    test('up to 1024 items; overwriting is allowed at the limit', () async {
      final telegram = FakeTelegramWebApp();
      telegram.cloudStorage.items.addAll({
        for (var index = 0; index < MiniAppLimits.cloudMaxItems; index++)
          'k$index': 'v',
      });
      final cloud = MiniAppCloudStorage(telegram);
      await expectLater(
        cloud.write('one_more', 'v'),
        throwsA(isA<MiniAppStorageException>()),
      );
      expect(telegram.cloudStorage.items, isNot(contains('one_more')));

      await cloud.write('k0', 'changed');
      expect(telegram.cloudStorage.items['k0'], 'changed');

      // Another device removed one: the keys are read again.
      telegram.cloudStorage.items.remove('k1');
      await cloud.write('one_more', 'v');
      expect(telegram.cloudStorage.items['one_more'], 'v');
    });

    test("Telegram's refusal fails the future", () async {
      final telegram = FakeTelegramWebApp();
      telegram.cloudStorage.error = 'STORAGE_ERROR';
      await expectLater(
        MiniAppCloudStorage(telegram).read('draft'),
        throwsA(
          isA<MiniAppStorageException>().having(
            (error) => error.error,
            'error',
            'STORAGE_ERROR',
          ),
        ),
      );
    });

    test('before Bot API 6.9 the future fails', () {
      final cloud = MiniAppCloudStorage(FakeTelegramWebApp(version: '6.8'));
      expect(cloud.isSupported, isFalse);
      expect(cloud.read('draft'), _unsupported('CloudStorage.getItem', '6.9'));
    });
  });

  group('device storage', () {
    test('round trips; clear removes everything', () async {
      final telegram = FakeTelegramWebApp();
      final device = MiniAppDeviceStorage(telegram);
      await device.write('feed', '[1, 2]');
      expect(await device.read('feed'), '[1, 2]');
      expect(await device.read('missing'), isNull);
      await device.remove('feed');
      expect(await device.read('feed'), isNull);
      await device.write('a', '1');
      await device.clear();
      expect(telegram.deviceStorage.items, isEmpty);
    });

    test('5 MB: an item alone, then the known items together', () async {
      final telegram = FakeTelegramWebApp();
      final device = MiniAppDeviceStorage(telegram);
      const half = MiniAppLimits.deviceStorageMaxBytes ~/ 2;
      expect(
        () => device.write('k', 'x' * MiniAppLimits.deviceStorageMaxBytes),
        throwsArgumentError,
      );
      await device.write('a', 'x' * (half - 1));
      await device.write('b', 'x' * (half - 1));
      await expectLater(
        device.write('c', 'xx'),
        throwsA(isA<MiniAppStorageException>()),
      );
      // Rewriting a known key counts it once.
      await device.write('a', 'x' * (half - 1));
      await device.remove('b');
      await device.write('c', 'xx');
      expect(telegram.deviceStorage.items.keys, ['a', 'c']);
    });

    test('before Bot API 9.0 the future fails', () {
      final device = MiniAppDeviceStorage(FakeTelegramWebApp(version: '8.2'));
      expect(device.isSupported, isFalse);
      expect(
        device.write('k', 'v'),
        _unsupported('DeviceStorage.setItem', '9.0'),
      );
    });
  });

  group('secure storage', () {
    test('up to 10 items; a rewrite and a removal keep the count', () async {
      final telegram = FakeTelegramWebApp();
      final secure = MiniAppSecureStorage(telegram);
      for (
        var index = 0;
        index < MiniAppLimits.secureStorageMaxItems;
        index++
      ) {
        await secure.write('k$index', 'v');
      }
      await expectLater(
        secure.write('k10', 'v'),
        throwsA(isA<MiniAppStorageException>()),
      );
      await secure.write('k0', 'changed');
      await secure.remove('k1');
      await secure.write('k10', 'v');
      expect(telegram.secureStorage.items, hasLength(10));
    });

    test('a value this device lost is restored when asked', () async {
      final telegram = FakeTelegramWebApp();
      telegram.secureStorage.restorable['token'] = 'secret';
      final secure = MiniAppSecureStorage(telegram);
      expect(await secure.read('token'), isNull);
      expect(await secure.canRestore('token'), isTrue);
      expect(await secure.read('token', restore: true), 'secret');
      expect(await secure.read('token'), 'secret');
      expect(telegram.methods, contains('SecureStorage.restoreItem'));
    });
  });

  group('links and invoices', () {
    test('the invoice status as an enum, and invoiceClosed', () async {
      const url = r'https://t.me/$abc-123_X=';
      final telegram = FakeTelegramWebApp();
      final links = MiniAppLinks(telegram);
      final closed = telegram.invoiceClosed.first;
      for (final status in MiniAppInvoiceStatus.values) {
        telegram.invoiceAnswer = (_) => status;
        expect(await links.openInvoice(url), status);
      }
      final event = await closed;
      expect((event.url, event.status), (url, MiniAppInvoiceStatus.paid));
      expect(
        await links.openInvoice('https://t.me/invoice/slug'),
        MiniAppInvoiceStatus.pending,
      );
      expect(
        MiniAppInvoiceStatus.parse('refunded'),
        MiniAppInvoiceStatus.failed,
      );
    });

    test('an invoice link not of createInvoiceLink throws', () {
      final links = MiniAppLinks(FakeTelegramWebApp());
      for (final url in [
        'https://example.org/invoice/slug',
        'https://t.me/channel',
        r'tg://t.me/$slug',
      ]) {
        expect(() => links.openInvoice(url), throwsArgumentError, reason: url);
      }
    });

    test('sendData takes 1 to 4096 bytes in UTF-8', () {
      final telegram = FakeTelegramWebApp();
      final links = MiniAppLinks(telegram);
      expect(() => links.sendData(''), throwsArgumentError);
      expect(() => links.sendData('я' * 2049), throwsArgumentError);
      links.sendData('я' * 2048);
      expect(telegram.methods, ['sendData']);
      expect(telegram.isClosed, isTrue);
    });

    test('links are checked before the call', () {
      final telegram = FakeTelegramWebApp();
      final links = MiniAppLinks(telegram);
      expect(() => links.openLink('javascript:alert(1)'), throwsArgumentError);
      expect(() => links.openLink('tg://resolve'), throwsArgumentError);
      expect(
        () => links.openTelegramLink('https://example.org/x'),
        throwsArgumentError,
      );
      expect(
        () => links.switchInlineQuery('q' * 257),
        throwsArgumentError,
      );
      links
        ..openLink('https://example.org/terms', tryInstantView: true)
        ..openTelegramLink('https://t.me/example_channel')
        ..switchInlineQuery(
          'notes',
          chooseChatTypes: [MiniAppChatType.users, MiniAppChatType.groups],
        );
      expect(telegram.calls, const [
        TelegramWebAppCall('openLink', [
          'https://example.org/terms',
          'tryInstantView',
        ]),
        TelegramWebAppCall('openTelegramLink', [
          'https://t.me/example_channel',
        ]),
        TelegramWebAppCall('switchInlineQuery', [
          'notes',
          MiniAppChatType.users,
          MiniAppChatType.groups,
        ]),
      ]);
    });

    test('shareMessage answers whether it was sent', () async {
      final telegram = FakeTelegramWebApp()..shareMessageAnswer = (_) => true;
      expect(await MiniAppLinks(telegram).shareMessage('prepared-1'), isTrue);
      expect(
        MiniAppLinks(FakeTelegramWebApp(version: '7.10')).shareMessage('p'),
        _unsupported('shareMessage', '8.0'),
      );
    });
  });

  group('permissions', () {
    test('write access and a shared contact', () async {
      final telegram = FakeTelegramWebApp()
        ..writeAccessAnswer = (() => true)
        ..contactAnswer = (() => MiniAppContact.shared(
          phoneNumber: '+10000000000',
          firstName: 'Ada',
          userId: 42,
        ));
      final permissions = MiniAppPermissions(telegram);
      final answered = telegram.contactRequested.first;
      expect(await permissions.requestWriteAccess(), isTrue);
      final contact = await permissions.requestContact();
      expect(contact.isShared, isTrue);
      expect(
        (contact.phoneNumber, contact.firstName, contact.userId),
        ('+10000000000', 'Ada', 42),
      );
      expect(contact.response, startsWith('contact='));
      expect((await answered).phoneNumber, '+10000000000');
    });

    test('a declined contact request', () async {
      final contact = await MiniAppPermissions(
        FakeTelegramWebApp(),
      ).requestContact();
      expect(contact.isShared, isFalse);
      expect(contact.response, isNull);
    });
  });

  group('theme params', () {
    test('#RRGGBB and #RGB become opaque ARGB; missing keys are null', () {
      final theme = MiniAppThemeParams.fromMap({
        'bg_color': '#17212b',
        'text_color': '#FFF',
        'button_color': ' #2481CC ',
        'hint_color': 'blue',
        'link_color': 7,
      });
      expect(theme.bgColor, 0xFF17212B);
      expect(theme.textColor, 0xFFFFFFFF);
      expect(theme.buttonColor, 0xFF2481CC);
      expect(theme.hintColor, isNull);
      expect(theme.linkColor, isNull);
      expect(theme.destructiveTextColor, isNull);
      expect(theme.raw, {
        'bg_color': '#17212b',
        'text_color': '#FFF',
        'button_color': ' #2481CC ',
        'hint_color': 'blue',
      });
      expect(theme, MiniAppThemeParams.fromMap({...theme.raw}));
    });

    test('colors given to Telegram', () {
      expect(const MiniAppColor.rgb(0xFF2481CC).value, '#2481cc');
      expect(const MiniAppColor.rgb(0x80000001).value, '#000001');
      expect(MiniAppColor.secondaryBackground.value, 'secondary_bg_color');
      final telegram = FakeTelegramWebApp(
        themeParams: MiniAppThemeParams.fromMap({'secondary_bg_color': '#123'}),
      )..setHeaderColor(MiniAppColor.secondaryBackground);
      expect(telegram.headerColor, 0xFF112233);
      expect(
        () => telegram.setHeaderColor(MiniAppColor.bottomBarBackground),
        throwsArgumentError,
      );
    });
  });

  group('events', () {
    test('the 44 events of the page and the 2 of requestChat', () {
      expect(MiniAppEvents.all, hasLength(46));
      expect(MiniAppEvents.all.toSet(), hasLength(46));
      expect(
        MiniAppEvents.all,
        containsAll(['activated', 'fileDownloadRequested', 'gyroscopeFailed']),
      );
    });

    test('every event reaches the stream with its payload', () async {
      final telegram = FakeTelegramWebApp();
      final received = <MiniAppEvent>[];
      final subscription = telegram.events.listen(received.add);
      for (final name in MiniAppEvents.all) {
        await telegram.emit(name, {'name': name});
      }
      await subscription.cancel();
      expect(received.map((event) => event.name), MiniAppEvents.all);
      expect(received.every((e) => e.payload['name'] == e.name), isTrue);
    });

    test('typed streams read the new values', () async {
      final telegram = FakeTelegramWebApp();
      final theme = telegram.themeChanged.first;
      final stable = telegram.viewportChanged.first;
      final safeArea = telegram.safeAreaChanged.first;
      final qr = telegram.qrTextReceived.first;
      final activated = telegram.activated.first;

      telegram
        ..themeParams = MiniAppThemeParams.fromMap({'bg_color': '#000000'})
        ..safeAreaInset = const MiniAppInsets(top: 44, bottom: 34);
      await telegram.emit(MiniAppEvents.themeChanged);
      await telegram.emit(MiniAppEvents.viewportChanged, {
        'isStateStable': true,
      });
      await telegram.emit(MiniAppEvents.safeAreaChanged);
      await telegram.emit(MiniAppEvents.qrTextReceived, {'data': 'hello'});
      await telegram.emit(MiniAppEvents.activated);

      expect((await theme).bgColor, 0xFF000000);
      expect(await stable, isTrue);
      expect(await safeArea, const MiniAppInsets(top: 44, bottom: 34));
      expect(await qr, 'hello');
      await activated;
    });

    test('insets of Telegram objects', () {
      expect(
        MiniAppInsets.fromMap({'top': 10, 'left': 2.5}),
        const MiniAppInsets(top: 10, left: 2.5),
      );
    });
  });

  group('versions', () {
    test("compared as Telegram's script compares them", () {
      expect(MiniAppVersions.compare('6.10', '6.9'), greaterThan(0));
      expect(MiniAppVersions.compare('7.0', '6.10'), greaterThan(0));
      expect(MiniAppVersions.compare('7.0', '7'), 0);
      expect(MiniAppVersions.compare('10.1', '9.6'), greaterThan(0));
      expect(MiniAppVersions.compare('7.10', '7.7'), greaterThan(0));
      expect(MiniAppVersions.compare('', '6.0'), lessThan(0));
      final telegram = FakeTelegramWebApp(version: '7.7');
      expect(telegram.isVersionAtLeast('7.7'), isTrue);
      expect(telegram.isVersionAtLeast('7.10'), isFalse);
    });

    test('a command the app is too old for does nothing', () {
      final telegram = FakeTelegramWebApp(version: '7.7')
        ..setBottomBarColor(const MiniAppColor.rgb(0xFF000000))
        ..requestFullscreen()
        ..lockOrientation()
        ..hideKeyboard()
        ..secondaryButton.show()
        ..setHeaderColor(const MiniAppColor.rgb(0xFF000000));
      expect(telegram.methods, ['setHeaderColor']);
      expect(telegram.secondaryButton.isVisible, isFalse);
      expect(telegram.isFullscreen, isFalse);

      final older = FakeTelegramWebApp(version: '6.8')
        ..setHeaderColor(const MiniAppColor.rgb(0xFF000000))
        ..setHeaderColor(MiniAppColor.background);
      expect(older.calls, const [
        TelegramWebAppCall('setHeaderColor', ['bg_color']),
      ]);
    });
  });

  group('buttons and haptics', () {
    test('the main button: params, progress and presses', () async {
      final telegram = FakeTelegramWebApp();
      final button = telegram.mainButton;
      final presses = <void>[];
      final subscription = button.clicks.listen(presses.add);

      await button.click();
      button.setParams(
        const MiniAppBottomButtonParams(
          text: 'Save',
          color: 0xFF2481CC,
          isVisible: true,
        ),
      );
      expect(
        (button.text, button.color, button.isVisible),
        (
          'Save',
          0xFF2481CC,
          true,
        ),
      );
      await button.click();
      button.showProgress();
      expect((button.isProgressVisible, button.isActive), (true, false));
      await button.click();
      button.hideProgress();
      await button.click();
      await subscription.cancel();

      expect(presses, hasLength(2));
      expect(telegram.methods, [
        'MainButton.setParams',
        'MainButton.showProgress',
        'MainButton.hideProgress',
      ]);
      expect(
        () => button.setText('t' * 65),
        throwsArgumentError,
      );
      expect(
        () => button.setParams(
          const MiniAppBottomButtonParams(iconCustomEmojiId: '12'),
        ),
        throwsArgumentError,
      );
    });

    test('the back button presses only while shown', () async {
      final telegram = FakeTelegramWebApp();
      final presses = <void>[];
      final subscription = telegram.backButton.clicks.listen(presses.add);
      await telegram.backButton.click();
      telegram.backButton.show();
      await telegram.backButton.click();
      telegram.backButton.hide();
      await telegram.backButton.click();
      await subscription.cancel();
      expect(presses, hasLength(1));
      expect(telegram.methods, ['BackButton.show', 'BackButton.hide']);
    });

    test('haptics, and nothing before Bot API 6.1', () {
      final telegram = FakeTelegramWebApp();
      MiniAppHaptics(telegram)
        ..impact()
        ..notify(MiniAppNotificationType.success)
        ..selection();
      expect(telegram.calls, const [
        TelegramWebAppCall('HapticFeedback.impactOccurred', [
          MiniAppImpactStyle.medium,
        ]),
        TelegramWebAppCall('HapticFeedback.notificationOccurred', [
          MiniAppNotificationType.success,
        ]),
        TelegramWebAppCall('HapticFeedback.selectionChanged'),
      ]);

      final old = FakeTelegramWebApp(version: '6.0');
      final haptics = MiniAppHaptics(old)..impact();
      expect(haptics.isSupported, isFalse);
      expect(old.calls, isEmpty);
    });
  });

  group('outside a browser', () {
    test('there is no Telegram.WebApp', () {
      expect(TelegramWebApp.isAvailable, isFalse);
      expect(TelegramWebApp.current, throwsUnsupportedError);
    });
  });
}
