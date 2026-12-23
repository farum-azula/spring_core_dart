---
title: "Theme images — Spring for Dart"
description: "Images in a Flutter theme from assets or a location: cache, refresh, SHA-256 pin, fallback, the application's UrlFetcher, web CORS and image tokens."
slug: /docs/flutter/theme/images
section: Flutter / Theme
order: 10
keywords: [flutter, theme, yaml, images, network image, cache, refresh, sha256, location, fallback, cors, ThemeImage]
---

# Theme images

A theme can name images: the [background](background.md) image, the images of
single screens, and **image tokens** you read in Dart. All use the same map.
An image is either an **asset** of the app or a file read from a
**location**. Such images are downloaded in the background, kept in a cache
that survives restarts, checked against a SHA-256 digest if you give one, and
refreshed when you ask.

```yaml
spring:
  flutter:
    theme:
      background:
        image:
          location: https://cdn.example.com/neon/background.jpg
          refresh: 1d
          sha256: 9f2c1a5e7b2d4a6f8c0e1b3d5f7a9c2e4b6d8f0a1c3e5b7d9f1a3c5e7b9d1f3a
          fallback: assets/images/background.jpg
      tokens:
        brand:
          hero:
            location: https://cdn.example.com/hero.png
            refresh: 1d
```

## Properties

| Property | Type | Values | Default | What it does |
|---|---|---|---|---|
| `location` | text | an asset path, `asset:` and a path, an `https://` URL, a `github:owner/repo/path@ref` address, the prefix of a `ProtocolResolver` bean | required | Where the image is. A path with no prefix (and a Windows drive such as `C:`) or `asset:` and the path is an asset; any other location is read through the `ResourceLocations` bean, as every location of the configuration. `http://` stops the start unless `spring.remote.allow-insecure` is `true` (see [insecure connections](properties.md#insecure-connections)). A prefix nothing reads stops the start |
| `refresh` | duration | `30m`, `12h`, `1.5d` | none | How old the cache may get before the file is looked at again in the background. Without it the first download is kept for ever and there is never another request |
| `sha256` | text | 64 hexadecimal digits | none | The file must have exactly this digest. Any other file is refused |
| `fallback` | text | an asset path | none | An asset shown while an image from a location is not there yet |

An image has no headers or timeout of its own. An address is read through the
application's `UrlFetcher`: with the RestClient starter, a private address
takes its headers (a token) and timeouts from the HTTP service group whose
`base-url` it starts with:

```yaml
spring:
  http:
    serviceclient:
      cdn:
        base-url: https://cdn.example.com/private/
        default-header:
          Authorization: Bearer ${CDN_TOKEN}
```

Durations here are the same as everywhere in a theme: a number (decimals
allowed) with a unit (`ms`, `s`, `m`, `h`, `d`), like `1.5s` or `0.5d`. A
plain number is milliseconds. ISO-8601 (`PT1H30M`) is not accepted.

In a [background image](background.md#the-image) these keys sit next to
`fit`, `alignment`, `opacity` and `blur`. Any other key stops the start and
lists the valid ones.

References (`$colors.primary`) are not resolved in `location`, `fallback` or
`sha256`, so a `$` that came from a placeholder stays exactly as it is. See
[tokens and references](tokens-and-references.md).

## What is shown, and when

The start never waits for the network.

| Situation | What the app shows |
|---|---|
| An asset | The asset, at once |
| An image from a location, with a cache | The cached image, at once |
| An image from a location without a cache, with a `fallback` | The fallback; the download runs in the background and the image replaces it when it arrives |
| An image from a location without a cache and without a fallback | Nothing; for a background, its `color` |

When a download ends, the new image fades in (for a background, over its
[`transition`](background.md#the-transition)).

## Downloads and the cache

- **Where.** The cache is in the app's `support` files place, in
  `spring/images/<sha256 of location and digest>/` (`image` and `meta.json`).
  It survives restarts. In a browser it is in IndexedDB. The folder belongs
  to the location and the digest, so a changed `location` or `sha256`
  downloads again. Images that are no longer in any theme are removed at
  start. Two themes that name the same image share one download.
- **First start.** No cache means a download in the background, once. The
  request asks for `image/*`.
- **Refresh.** With `refresh`, a cache that is older than that is read again
  in the background, with `If-None-Match` and `If-Modified-Since`. A `304`
  only renews the age. A new file is swapped in as soon as it arrives. If a
  download fails, it is tried again after the refresh time, but not later than
  five minutes.
- **Digest.** A downloaded file with a different SHA-256 is refused and the
  image on screen stays. A cached file that does not match is dropped with a
  warning.
- **Limits.** A file may be 20 MiB at most; an empty answer is an error.
- **Failures.** Offline, a timeout, a wrong digest, a web page in the image's
  place (a sign-in portal, a host's index page) or a file that is too big
  keep what is shown, and write a warning to the log.
- **Redirects** are the `UrlFetcher`'s to follow; an answer it did not follow
  (a `3xx`) is no image, and what is shown stays.
- **On the web** the server must allow your origin with CORS headers
  (`Access-Control-Allow-Origin`). If a download fails there, the log says so.

## Image tokens

A token that is a map with a `location` and **only** the keys of the table
above is an image. A map with another key next to `location` is a group of
tokens. The image sits at least at `tokens.<group>.<key>`.

```yaml
spring:
  flutter:
    theme:
      tokens:
        neon:
          hero: { location: https://cdn.example.com/hero.png, refresh: 1d }
          logo: { location: assets/images/logo.png }
```

```dart
final hero = context.theme.tokens.neon.hero;      // a ThemeImage
ValueListenableBuilder(
  valueListenable: hero.listenable,
  builder: (context, provider, _) =>
      provider == null ? const SizedBox() : Image(image: provider),
);
```

`ThemeImage.provider` is the image to paint now (`null` while an image from a
location has neither a cache nor a fallback), and `listenable` notifies when a
download arrives or is refreshed. `theme.tokenImage('neon.hero')` reads the
same image without the generator.

## Errors

The build checks the images first, with the typed keys: an asset path (or
`asset:`) whose file is missing or not declared under `flutter: assets:` of
its package's `pubspec.yaml` (`packages/<package>/<path>` in that
package's), a `fallback` with a prefix, an `http://` address no
configuration file allows (`spring.remote.allow-insecure`), a malformed
`github:` location or a `sha256` that is not 64 hexadecimal digits fails
`build_runner`, every one in one report that names the property and its
file:

```
The locations of the themes cannot be read:
  - spring.flutter.theme.themes.neon.background.image.location (lib/resources/themes/neon.yml): there is no file assets/image/bg.jpg in the package neon_ui
```

A value with a placeholder (`${...}`), a prefix of a `ProtocolResolver`
bean and the images of a theme read from an address are known only at the
start. A package that ships a theme names its own images
`packages/<package>/<path>`; an image without that prefix is one of the
application's, and the build of the package only warns when it has a file
of that path itself.

A wrong value stops the start and names the property, for example
`tokens.neon.hero.sha256` with "must be 64 hexadecimal digits". The
locations of every theme are checked together at the start: an `http://`
address ("the connection is not secure", unless
`spring.remote.allow-insecure` is `true`) or a prefix nothing reads stops it
with one `ResourceLocationException` naming each property. A missing
`location` is an error too: every image needs one.

## See also

- [Background](background.md)
- [Tokens and references](tokens-and-references.md)
- [Properties](properties.md#a-theme-from-a-url): a whole theme from a URL
