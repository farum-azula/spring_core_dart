@TestOn('browser')
library;

// AssetResource.nativeLocation() in a real browser: the URL the engine
// fetches the asset from, against the page's base and the engine's asset
// manager. `flutter test --platform chrome
// test/asset_location_web_test.dart`. The VM run skips it.
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_flutter/spring_boot_starter_flutter.dart';
import 'package:spring_boot_starter_flutter/src/asset_web_url.dart';

@JS('document.baseURI')
external String get _documentBase;

@JS('location.href')
external String get _pageAddress;

@JS('history.replaceState')
external void _replaceState(JSAny? state, String unused, String url);

@JS('document.createElement')
external _Element _createElement(String tag);

@JS('document.head')
external _Element get _head;

extension type _Element._(JSObject _) implements JSObject {
  external void setAttribute(String name, String value);
  external void prepend(JSObject child);
  external void remove();
}

/// Runs [body] on a page at [path] whose `<base href>` is [baseHref], as a
/// Flutter web app with path URLs is on a deep link; restores the page.
T _onPage<T>(String path, String baseHref, T Function() body) {
  final address = _pageAddress;
  final base = _createElement('base')..setAttribute('href', baseHref);
  _head.prepend(base);
  _replaceState(null, '', path);
  try {
    return body();
  } finally {
    _replaceState(null, '', address);
    base.remove();
  }
}

void main() {
  const key = 'assets/models/gemma.task';

  test('on a deep link the URL is under the base, not the page path', () {
    final url = _onPage(
      '/catalog/42',
      '/',
      () => (AssetResource(key).nativeLocation() as AssetUrl).url,
    );
    expect(url.path, isNot(contains('/catalog/')));
    expect(
      url,
      Uri.parse(_pageAddress).resolve('/assets/assets/models/gemma.task'),
    );
  });

  test('the URL is the one the engine fetches, against document.baseURI', () {
    final url = _onPage(
      '/shop/catalog/42',
      '/shop/',
      () => (
        actual: (AssetResource(key).nativeLocation() as AssetUrl).url,
        expected: Uri.parse(
          _documentBase,
        ).resolve(ui_web.assetManager.getAssetUrl(key)),
      ),
    );
    expect(url.actual, url.expected);
    expect(url.actual.path, startsWith('/shop/'));
  });

  group("the engine's own asset manager", () {
    String url(String key, String page, {String? assetBase}) =>
        resolveWebAssetUrl(
          key,
          documentBase: Uri.parse(page),
          engineAssetUrl: ui_web.AssetManager(
            assetBase: assetBase,
          ).getAssetUrl,
        ).toString();

    test('bases with paths and <base href>', () {
      expect(
        url(key, 'https://cards.example/shop/'),
        'https://cards.example/shop/assets/assets/models/gemma.task',
      );
      expect(
        url(key, 'https://cards.example/shop/index.html?x=1#/catalog/42'),
        'https://cards.example/shop/assets/assets/models/gemma.task',
      );
    });

    test('an absolute and a root-relative assetBase', () {
      expect(
        url(
          key,
          'https://cards.example/shop/',
          assetBase: 'https://cdn.example/v2/',
        ),
        'https://cdn.example/v2/assets/assets/models/gemma.task',
      );
      expect(
        url(key, 'https://cards.example/shop/', assetBase: '/static/'),
        'https://cards.example/static/assets/assets/models/gemma.task',
      );
    });

    test('keys with spaces, # and ?', () {
      final address = Uri.parse(
        url('assets/my file #1?.task', 'https://cards.example/'),
      );
      expect(
        address.toString(),
        'https://cards.example/assets/assets/my%2520file%2520%25231%253F.task',
      );
      expect(address.hasQuery, isFalse);
      expect(address.hasFragment, isFalse);
    });
  });
}
