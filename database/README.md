# Daily Challenge database

This directory contains a PostgreSQL 15 schema that works both locally and on
Supabase.

## Files

- `schema.sql` — tables, constraints, indexes, triggers, and Row Level Security.
- `seed.sql` — deterministic test data.
- `test.sql` — self-test that rolls back all temporary records.

## Test locally with Docker

1. Install Docker Desktop (Docker and Docker Compose are not currently
   installed in this workspace).
2. Copy `.env.example` to `.env` and change the password if desired.
3. Start PostgreSQL:

   ```powershell
   docker compose up -d db
   ```

4. Confirm that the logs report that the schema test passed:

   ```powershell
   docker compose logs db
   ```

5. Connect with `psql`:

   ```powershell
   docker compose exec db psql -U postgres -d coc_winter
   ```

The schema, seed, and self-test only run when the database volume is first
created. To recreate the test database from scratch:

```powershell
docker compose down -v
docker compose up -d db
```

To rerun just the self-test in PowerShell:

```powershell
Get-Content -Raw database/test.sql | docker compose exec -T db psql -U postgres -d coc_winter
```

## Apply to Supabase

Use the Supabase Dashboard's **SQL Editor** and run `database/schema.sql`, then
run `database/seed.sql` only if sample data is wanted in the hosted database.
For a production database, do not run the seed file.

The schema enables Row Level Security. Public Supabase clients can read only
published challenges. The Supabase `service_role`, the SQL editor, and direct
PostgreSQL service connections can read and write all tables.

## GitHub Actions access

After applying the schema, add one of these as an encrypted repository secret:

- `SUPABASE_DB_URL` — a direct PostgreSQL connection string. The scheduled job
  can use it with `psql` or a PostgreSQL client library.
- `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` — use these with a Supabase
  client library instead of a direct database connection.

Never put either value in the repository, workflow YAML, or an environment
file committed to Git. For GitHub-hosted runners, Supabase's IPv4-compatible
session pooler connection string is usually the most reliable option.

The current Discord workflow is intentionally unchanged. Once the hosted schema
exists, the workflow can upsert a row using `challenge_date` as the idempotency
key and save the returned Discord thread ID.
