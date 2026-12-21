import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_navigation/spring_boot_starter_flutter_navigation.dart';
import 'package:theme_showcase_material/spring_gen/main.spring.dart';
import 'package:theme_showcase_material/src/widgets/page_frame.dart';
import 'package:theme_showcase_material/src/widgets/section.dart';
import 'package:theme_showcase_material/src/widgets/theme_picture.dart';
import 'package:theme_showcase_material/src/widgets/yaml_box.dart';

/// Images from the theme: an asset here, an https URL with a cache and an
/// asset fallback in the `network` profile.
@ScreenRoute('/images', title: '#{nav.images}')
class ImagesPage extends StatelessWidget {
  const ImagesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final space = theme.spacing;
    final badge = theme.tokens.brand.badge;
    final backgroundImage = theme.background?.image?.image;
    final scheme = Theme.of(context).colorScheme;
    Widget fact(String name, Object? value) => Text(
      '$name: ${value ?? '-'}',
      style: theme.typography.code.copyWith(color: scheme.onSurfaceVariant),
    );
    return PageFrame(
      title: context.messages.nav.images,
      intro:
          'An image is a location (an asset path, a URL or a prefix the '
          'application reads) and a few options. '
          'The background, the screens\' backgrounds and image tokens take '
          'the same map. This app never goes online on its own: the network '
          'form is in the `network` profile.',
      children: [
        Section(
          title: 'An asset',
          note:
              'tokens.brand.badge is a ThemeImage; ThemePicture paints its '
              'provider.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const YamlBox(
                'badge: { location: assets/images/badge.png }',
                label: 'application.yml: tokens.brand',
              ),
              SizedBox(height: space.m),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(
                      theme.tokens.corner.roomy,
                    ),
                    child: ThemePicture(badge, width: 140, height: 140),
                  ),
                  SizedBox(width: space.l),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      fact('location', badge.location),
                      fact('isNetwork', badge.isNetwork),
                      fact('fallback', badge.fallback),
                      fact('refresh', badge.refresh),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
        Section(
          title: 'The same image from the network',
          note:
              'Start with --dart-define=SPRING_PROFILES_ACTIVE=network and '
              'application-network.yml replaces the locations. The app shows '
              'the cache at once; with no cache, the fallback; the download '
              'never delays the start. Replace the hosts with your own.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const YamlBox(
                'location: https://cdn.example.com/theme-showcase-material/badge.png\n'
                'fallback: assets/images/badge.png\n'
                'refresh: 1d',
                label: 'application-network.yml: tokens.brand.badge',
              ),
              SizedBox(height: space.m),
              const YamlBox(
                'refresh: 1d\n'
                '# sha256: <64 hexadecimal digits>   pins the content\n'
                '# headers and timeouts: an HTTP service group of the '
                'RestClient starter',
                label: 'more keys of an image (application-network.yml)',
              ),
            ],
          ),
        ),
        Section(
          title: 'The background image',
          note: 'themes.neon.background.image takes the same keys.',
          child: backgroundImage == null
              ? const Text('This theme has no background image. Try neon.')
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(space.m),
                      child: ThemePicture(
                        backgroundImage,
                        width: 320,
                        height: 200,
                      ),
                    ),
                    SizedBox(width: space.l),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        fact('location', backgroundImage.location),
                        fact('isNetwork', backgroundImage.isNetwork),
                        fact('fallback', backgroundImage.fallback),
                      ],
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}
