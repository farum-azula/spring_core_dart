import 'dart:io' as io;

/// The SQL of the Supabase project a package belongs to, the schema its
/// `@PostgrestQuery` texts are checked against.
///
/// The project is the nearest `supabase/` directory with a `config.toml`
/// (what `supabase init` writes) in the package's directory or above it,
/// up to the repository's root: `supabase/` beside `app/` for
/// `app/pubspec.yaml`. Its `migrations/*.sql`, in the order of their
/// names (the timestamps `supabase migration new` gives), are one schema;
/// its declarative `schemas/*.sql`, when it has them, another, since
/// they may run ahead of the migrations.
///
/// ```dart
/// final variants = SupabaseMigrations.find(Uri.directory('/work/app'));
/// // [[create table notes ..., alter table notes ...]]
/// ```
///
/// Nothing is found when a file cannot be read: a schema missing a
/// migration would report the columns it adds as mistakes.
abstract final class SupabaseMigrations {
  /// The schemas of the project of the package in [directory]; empty when
  /// there is none or it cannot be read.
  static List<List<String>> find(Uri? directory) {
    if (directory == null || directory.scheme != 'file') {
      return const [];
    }
    final project = _project(io.Directory.fromUri(directory));
    if (project == null) {
      return const [];
    }
    try {
      return [
        for (final folder in const ['migrations', 'schemas'])
          if (_scripts(io.Directory('${project.path}/$folder'))
              case final scripts when scripts.isNotEmpty)
            scripts,
      ];
    } on io.FileSystemException {
      return const [];
    }
  }

  // The nearest `supabase/` with a `config.toml` at or above [start], up
  // to the directory that holds `.git`.
  static io.Directory? _project(io.Directory start) {
    var directory = start.absolute;
    while (true) {
      final project = io.Directory('${directory.path}/supabase');
      if (io.File('${project.path}/config.toml').existsSync()) {
        return project;
      }
      final parent = directory.parent;
      if (parent.path == directory.path ||
          io.Directory('${directory.path}/.git').existsSync() ||
          io.File('${directory.path}/.git').existsSync()) {
        return null;
      }
      directory = parent;
    }
  }

  // The text of each `.sql` file of [folder], in the order of their names.
  static List<String> _scripts(io.Directory folder) {
    if (!folder.existsSync()) {
      return const [];
    }
    final files = [
      for (final entity in folder.listSync())
        if (entity is io.File && entity.path.endsWith('.sql')) entity,
    ]..sort((a, b) => a.path.compareTo(b.path));
    return [for (final file in files) file.readAsStringSync()];
  }
}
