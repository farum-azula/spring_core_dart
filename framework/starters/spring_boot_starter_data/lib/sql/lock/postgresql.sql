-- The table of the JDBC lock registry (JdbcLockRegistry) on PostgreSQL.
-- Copy it into the application's migrations when the application does not
-- create it itself (spring.data.jdbc.lock-registry.initialize-schema).
--
-- One row is one lock: its key, its holder and the end of its lease on the
-- server's clock.
create table if not exists spring_lock (
  lock_key text primary key,
  holder text not null,
  expires_at timestamp with time zone not null
);
