// The mappers of benchmark/mapping_benchmark.dart and the same mappings
// written by hand. The generator writes the mappers into
// test/spring_gen/mapping_benchmark/benchmark_mappers.spring.dart, from
// `dart run build_runner build`.
import 'package:spring_boot_starter_web/spring_boot_starter_web.dart';

import '../spring_gen/mapping_benchmark/benchmark_mappers.spring.dart';

@ComponentScan()
final BeanModule benchmarkMappers = $benchmarkMappers;

enum Visibility { public, members, hidden }

enum VisibilityView { public, members, hidden }

class Author {
  Author(this.name, this.email);
  final String name;
  final String email;
}

class AuthorView {
  AuthorView(this.name, this.email);
  final String name;
  final String email;
}

class Post {
  Post(
    this.id,
    this.title,
    this.summary,
    this.visibility,
    this.author,
    this.tags,
    this.likes,
  );
  final int id;
  final String title;
  final String? summary;
  final Visibility visibility;
  final Author author;
  final List<String> tags;
  final int likes;
}

class PostView {
  PostView(this.id, this.title, this.visibility, this.author);
  final int id;
  final String title;
  final VisibilityView visibility;
  final AuthorView author;
  String summary = '';
  Set<String> tags = {};
  int likes = 0;
}

@Mapper()
abstract class AuthorMapper {
  AuthorView toView(Author author);
}

@Mapper(uses: [AuthorMapper])
abstract class PostMapper {
  @PropertyMapping(target: 'summary', source: 'summary', defaultValue: '-')
  PostView toView(Post post);

  List<PostView> toViews(List<Post> posts);
}

/// The author mapping, by hand.
AuthorView authorByHand(Author author) => AuthorView(author.name, author.email);

/// The post mapping, by hand.
PostView postByHand(Post post) =>
    PostView(
        post.id,
        post.title,
        switch (post.visibility) {
          Visibility.public => VisibilityView.public,
          Visibility.members => VisibilityView.members,
          Visibility.hidden => VisibilityView.hidden,
        },
        authorByHand(post.author),
      )
      ..summary = post.summary ?? '-'
      ..tags = post.tags.toSet()
      ..likes = post.likes;

/// The list mapping, by hand.
List<PostView> postsByHand(List<Post> posts) => [
  for (final post in posts) postByHand(post),
];
