import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ConfigurableEnvironment, ConfigurationPropertySources;

/// The SQL migration of the starter's tables that an application's
/// configuration switches on: the locks of
/// `spring.task.scheduling.lock.registry: supabase`, the sessions of
/// `spring.ai.session.repository.supabase.enabled` (with the deletion of
/// the expired ones by pg_cron) and the vector store of
/// `spring.ai.vectorstore.supabase.enabled`.
///
/// Every statement runs again without harm (`if not exists`, `or
/// replace`, `revoke` then `grant`), so the newest migration is the whole
/// state and a project that has an older one takes the new one as it is.
/// Every table has row-level security on, without a policy, and is
/// granted to `service_role` alone (nothing to `anon`, `authenticated`
/// or `public`); every function runs as its caller (`security invoker`)
/// and only `service_role` may call it. The running application creates
/// nothing: this is what the deploy applies (`supabase db push`).
///
/// ```dart
/// final migration = SupabaseMigration.of(environment);
/// if (migration != null) {
///   File('supabase/migrations/20261216120000_${migration.name}.sql')
///       .writeAsStringSync(migration.sql);
/// }
/// ```
///
/// `dart run spring_boot_starter_supabase:migrations` reads the
/// application's configuration as the running application does and
/// writes the file (`writeMigration`).
final class SupabaseMigration {
  SupabaseMigration._(this.features, this.sql);

  /// The first line of every migration the command writes: how a file of
  /// the command is told from the others of the directory.
  static const header =
      '-- Written by `dart run spring_boot_starter_supabase:migrations`';

  static final _name = RegExp(r'^[a-z_][a-z0-9_]*$');
  static final _cronField = RegExp(r'^[0-9*/,\-]+$');
  static final _seconds = RegExp(r'^([1-9]|[1-5][0-9]) seconds$');

  /// The features of [environment] as a migration, or `null` when it
  /// switches none on. Throws an [ArgumentError] naming the property when
  /// a value cannot go into the SQL (a table that is no name, a vector
  /// store without its dimensions, a schedule that is no cron schedule).
  static SupabaseMigration? of(ConfigurableEnvironment environment) {
    ConfigurationPropertySources.attach(environment);
    String? value(String name) {
      final text = environment.getProperty(name)?.trim();
      return text == null || text.isEmpty ? null : text;
    }

    bool on(String name) => value(name)?.toLowerCase() == 'true';

    final schema = _identifier(
      value('spring.supabase.db.schema') ?? 'public',
      'spring.supabase.db.schema',
    );
    final parts = <String, String>{};
    if (on('spring.task.scheduling.lock.enabled') &&
        value('spring.task.scheduling.lock.registry')?.toLowerCase() ==
            'supabase') {
      parts['lock_registry'] = _locks(
        schema,
        _identifier(
          value('spring.supabase.lock-registry.table') ?? 'spring_lock',
          'spring.supabase.lock-registry.table',
          maxLength: 55,
        ),
      );
    }
    if (on('spring.ai.session.enabled') &&
        on('spring.ai.session.repository.supabase.enabled')) {
      parts['ai_sessions'] = _sessions(
        schema,
        _cron(
          value('spring.ai.session.repository.supabase.cleanup-cron') ??
              '17 * * * *',
        ),
      );
    }
    if (on('spring.ai.vectorstore.supabase.enabled')) {
      const dimensionsProperty = 'spring.ai.vectorstore.supabase.dimensions';
      final dimensions = int.tryParse(value(dimensionsProperty) ?? '');
      if (dimensions == null || dimensions < 1 || dimensions > 2000) {
        throw ArgumentError.value(
          value(dimensionsProperty),
          dimensionsProperty,
          '$dimensionsProperty is the length of the vectors, 1 to 2000 (the '
          'most an HNSW index of pgvector takes): the migration writes '
          "it into the column's type",
        );
      }
      parts['vector_store'] = _vectors(
        schema,
        _identifier(
          value('spring.ai.vectorstore.supabase.table') ?? 'vector_store',
          'spring.ai.vectorstore.supabase.table',
          maxLength: 57,
        ),
        _identifier(
          value('spring.ai.vectorstore.supabase.extension-schema') ??
              'extensions',
          'spring.ai.vectorstore.supabase.extension-schema',
        ),
        dimensions,
      );
    }
    if (parts.isEmpty) {
      return null;
    }
    final sql = StringBuffer()
      ..writeln(header)
      ..writeln(
        "-- from the application's configuration: ${parts.keys.join(', ')}.",
      )
      ..write(_preamble);
    if (schema != 'public') {
      sql.write(_schema(schema));
    }
    for (final part in parts.values) {
      sql
        ..writeln()
        ..write(part);
    }
    return SupabaseMigration._(List.unmodifiable(parts.keys), '$sql');
  }

  /// What the migration holds, in order: `lock_registry`, `ai_sessions`,
  /// `vector_store`.
  final List<String> features;

  /// The SQL.
  final String sql;

  /// The name of its file after the time: `spring_<features>`.
  String get name => 'spring_${features.join('_')}';

  static String _identifier(String name, String property, {int? maxLength}) {
    final most = maxLength ?? 63;
    if (!_name.hasMatch(name) || name.length > most) {
      throw ArgumentError.value(
        name,
        property,
        '$property is written into the SQL: a lower-case name (letters, '
        'digits and _) of at most $most characters',
      );
    }
    return name;
  }

  // The schedule, or null for none: five cron fields, or pg_cron's
  // `<n> seconds`.
  static String? _cron(String schedule) {
    const property = 'spring.ai.session.repository.supabase.cleanup-cron';
    if (schedule == '-') {
      return null;
    }
    final fields = schedule.split(RegExp(r'\s+'));
    if (_seconds.hasMatch(schedule) ||
        (fields.length == 5 && fields.every(_cronField.hasMatch))) {
      return fields.join(' ');
    }
    throw ArgumentError.value(
      schedule,
      property,
      '$property is a cron schedule of five fields (minute, hour, day of '
      "the month, month, day of the week), pg_cron's \"<1 to 59> "
      'seconds", or - for no cleanup',
    );
  }

  static const _preamble = '''
-- It writes a new file when the configuration asks for other SQL. Every
-- statement runs again without harm (if not exists, or replace, revoke
-- then grant), so the newest file is the whole state.
--
-- Security: every table has row-level security on and no policy, and only
-- service_role is granted it; anon, authenticated and public get nothing
-- (Supabase's default privileges grant new tables and functions to them,
-- so they are revoked by name). The application reaches these tables as
-- service_role through the REST API. The functions run as their caller
-- (security invoker), never as their owner, and touch only their own
-- table. The running application creates nothing here: no table, role,
-- grant, job or secret. No table has an identity column, so there is no
-- sequence to grant.
''';

  static String _schema(String schema) =>
      '''

-- The schema of spring.supabase.db.schema. The REST API serves it only
-- when it is one of the project's exposed schemas (API settings, or
-- [api] schemas of config.toml).
create schema if not exists $schema;
grant usage on schema $schema to service_role;
''';

  static String _closed(String table) =>
      '''
-- Row-level security on and no policy: through the REST API only
-- service_role (which bypasses it) reads and writes $table.
alter table $table enable row level security;
revoke all on table $table from public, anon, authenticated;
grant select, insert, update, delete on table $table to service_role;
''';

  static String _function(String signature) =>
      '''
revoke all on function $signature from public, anon, authenticated;
grant execute on function $signature to service_role;
''';

  static String _locks(String schema, String name) {
    final table = '$schema.$name';
    final acquire = '${table}_acquire';
    final renew = '${table}_renew';
    const arguments = '(text, text, double precision)';
    return '''
-- The locks of @Scheduled (spring.task.scheduling.lock.registry:
-- supabase): a row per lock, its holder and the end of its lease on the
-- clock of the database.
create table if not exists $table (
  lock_key text primary key,
  holder text not null,
  expires_at timestamp with time zone not null
);

${_closed(table)}
-- Takes the lock of p_key for p_holder for p_lease seconds when it is
-- free, when its lease ran out or when p_holder has it already: one
-- statement, atomic however many servers call it at once. It runs as its
-- caller, with an empty search_path.
create or replace function $acquire(
  p_key text,
  p_holder text,
  p_lease double precision
)
returns boolean
language sql
volatile
security invoker
set search_path = ''
as \$\$
  with taken as (
    insert into $table as l (lock_key, holder, expires_at)
    values (p_key, p_holder, clock_timestamp() + make_interval(secs => p_lease))
    on conflict (lock_key) do update set
      holder = excluded.holder,
      expires_at = excluded.expires_at
    where l.holder = excluded.holder or l.expires_at <= clock_timestamp()
    returning 1
  )
  select exists (select 1 from taken)
\$\$;

${_function('$acquire$arguments')}
-- Gives the lease of p_holder's lock on p_key p_lease seconds from now;
-- false when the lock is no longer p_holder's.
create or replace function $renew(
  p_key text,
  p_holder text,
  p_lease double precision
)
returns boolean
language sql
volatile
security invoker
set search_path = ''
as \$\$
  with renewed as (
    update $table
    set expires_at = clock_timestamp() + make_interval(secs => p_lease)
    where lock_key = p_key and holder = p_holder
    returning 1
  )
  select exists (select 1 from renewed)
\$\$;

${_function('$renew$arguments')}''';
  }

  static String _sessions(String schema, String? cron) {
    final sessions = '$schema.ai_sessions';
    final events = '$schema.ai_session_events';
    final cleanup = cron == null
        ? r'''
-- No deletion of the expired sessions by pg_cron
-- (spring.ai.session.repository.supabase.cleanup-cron is -): the job of
-- an earlier migration is removed, when pg_cron is there.
do $$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.unschedule(jobid) from cron.job
    where jobname = 'spring_ai_sessions_expired';
  end if;
end
$$;
'''
        : '''
-- Deletes the expired sessions, their logs with them, on the schedule
-- $cron (spring.ai.session.repository.supabase.cleanup-cron): a job of
-- pg_cron in the database, made by this migration at deploy time, never
-- by the application. pg_cron is an extension of the project (Database,
-- Extensions); cron.schedule replaces the job of the same name.
create extension if not exists pg_cron;
select cron.schedule(
  'spring_ai_sessions_expired',
  '$cron',
  \$\$delete from $sessions where expires_at < now()\$\$
);
''';
    return '''
-- Spring AI's sessions (spring.ai.session.repository.supabase.enabled): a
-- row per session. attributes holds the metadata's values as text, for
-- findByMetadata through its GIN index.
create table if not exists $sessions (
  id text primary key,
  created_at timestamp with time zone not null default now(),
  expires_at timestamp with time zone,
  metadata jsonb not null default '{}'::jsonb,
  attributes jsonb not null default '{}'::jsonb
);

create index if not exists ai_sessions_attributes_idx
  on $sessions using gin (attributes jsonb_path_ops);

create index if not exists ai_sessions_expires_at_idx
  on $sessions (expires_at)
  where expires_at is not null;

${_closed(sessions)}
-- The log of each session. The events of one append share a version, in
-- their order (position); the primary key lets one writer have a
-- version, so two appends never interleave. An event id is unique in all
-- logs. The events go with their session.
create table if not exists $events (
  session_id text not null,
  version integer not null,
  position integer not null,
  event_id text not null,
  event_type text not null,
  message_type text,
  message_content text,
  payload text not null,
  synthetic boolean not null default false,
  metadata jsonb not null default '{}'::jsonb,
  occurred_at timestamp with time zone not null,
  created_at timestamp with time zone not null default now(),
  constraint ai_session_events_version_key
    primary key (session_id, version, position),
  constraint ai_session_events_event_id_key unique (event_id),
  constraint ai_session_events_session_id_fkey foreign key (session_id)
    references $sessions (id) on delete cascade
);

${_closed(events)}
$cleanup''';
  }

  static String _vectors(
    String schema,
    String name,
    String extensions,
    int dimensions,
  ) {
    final table = '$schema.$name';
    final function = '$schema.match_$name';
    final vector = '$extensions.vector($dimensions)';
    final distance =
        'd.embedding operator($extensions.<=>) '
        "((\$1 operator(pg_catalog.->>) 'embedding')::$vector)";
    final ownSchema = extensions == 'extensions'
        ? ''
        : '''
-- The schema of spring.ai.vectorstore.supabase.extension-schema;
-- service_role finds the vector type and its distance operator there.
create schema if not exists $extensions;
grant usage on schema $extensions to service_role;

''';
    return '''
-- The vector store (spring.ai.vectorstore.supabase.*): pgvector, in the
-- schema $extensions.
${ownSchema}create extension if not exists vector with schema $extensions;

-- A row per document, its embedding of $dimensions values
-- (spring.ai.vectorstore.supabase.dimensions). Other dimensions need a
-- migration of their own (the column's type changes and the documents
-- are embedded again): this one leaves a table that is there as it is.
create table if not exists $table (
  id text primary key,
  content text not null,
  metadata jsonb not null default '{}'::jsonb,
  embedding $vector not null
);

-- The index of the cosine distance the search orders by.
create index if not exists ${name}_embedding_idx
  on $table using hnsw (embedding $extensions.vector_cosine_ops);

${_closed(table)}
-- The search: the documents closest to the vector of the body
-- ({"embedding": "[...]"}), their score 1 - the cosine distance, the
-- closest first. One select in SQL, stable, run as its caller, every name
-- and operator qualified and no settings of its own: PostgreSQL inlines it
-- into the query of the REST API, whose limit and filters reach the index
-- scan.
create or replace function $function(jsonb)
returns table (id text, content text, metadata jsonb, score double precision)
language sql
stable
security invoker
as \$\$
  select d.id, d.content, d.metadata, 1 operator(pg_catalog.-) ($distance)
  from $table d
  order by $distance
\$\$;

${_function('$function(jsonb)')}''';
  }
}
