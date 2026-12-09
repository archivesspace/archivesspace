# Restoring agent dates lost during the upgrade to 3.0

## Who needs this

Migration 143, which runs when a database is upgraded from a version before 3.0 to 3.0 or later, converts agent dates into structured dates. In databases with more than 1,000 rows in the `date` table, it skipped part of the agent dates ([#4458](https://github.com/archivesspace/archivesspace/issues/4458)). Those dates are still in the `date` table, but they lost the link to their agent, name or agent relationship, so they no longer show up anywhere in ArchivesSpace.

The migration is fixed, and this script is included, in ArchivesSpace v5.0.0 and later. v5.0.0-RC1 has neither.

To check whether your database is affected, count the date rows that belong to no record:

```sql
SELECT COUNT(*) FROM date
WHERE accession_id IS NULL AND deaccession_id IS NULL AND archival_object_id IS NULL AND resource_id IS NULL
  AND event_id IS NULL AND digital_object_id IS NULL AND digital_object_component_id IS NULL;
```

A count above 0 almost certainly means agent dates were lost. The dry run below shows exactly which ones the script can restore.

## Who does not need this

You don't need the script if any of these applies:

- The count above is 0.
- Your installation started on 3.0 or later. Migration 143 only converted data that existed before 3.0.
- Your `date` table had 1,000 rows or fewer when you upgraded to 3.0. The migration lost dates only after its first 1,000 rows.
- You upgraded from a version before 3.0 directly to v5.0.0 or later. Those releases include the fix for #4458, so migration 143 converted all agent dates. v5.0.0-RC1 does not include the fix.

## What you need

- **A backup taken before the upgrade to 3.0.** The upgrade removed the link between each lost date and its agent, so only a backup from before the upgrade still has it. The script needs that backup restored as a separate database, alongside your current one, for example on the same MySQL server:

  ```bash
  mysql -u root -p -e "CREATE DATABASE aspace_pre_upgrade; GRANT SELECT ON aspace_pre_upgrade.* TO 'as'@'%';"
  mysql -u root -p aspace_pre_upgrade < archivesspace-backup-before-upgrade.sql
  ```

  The script only reads from this database.
- **A fresh backup of your current database**, taken just before you run the script.
- The ArchivesSpace installation that runs on your current database. The script writes to the database in its `config/config.rb` (`AppConfig[:db_url]`).

## Running the script

From the ArchivesSpace directory, run a dry run first. It writes nothing and lists what would happen to each lost date:

```bash
scripts/restore-agent-dates.sh --dump-db-url 'jdbc:mysql://localhost:3306/aspace_pre_upgrade?user=as&password=as123&useSSL=false' --dry-run --report dry-run.csv
```

Put the URL in single quotes, because it contains `&`. On Windows, use `scripts\restore-agent-dates.bat` with the URL in double quotes.

`--report` writes the report to a file. A relative path is resolved against the directory you run the command from. Review `dry-run.csv`. If it looks right, run the same command without `--dry-run`, with a new report file:

```bash
scripts/restore-agent-dates.sh --dump-db-url 'jdbc:mysql://localhost:3306/aspace_pre_upgrade?user=as&password=as123&useSSL=false' --report restore.csv
```

ArchivesSpace can keep running while the script runs.

- Changed agents are reindexed automatically, so the restored dates show up in search after the next indexer run.
- Staff who have one of those agents open for editing get a conflict error when they save, instead of overwriting the restored dates.

Keep the report of the real run. It is the record of which dates were changed, and a second run can't produce it again, because restored dates are no longer unlinked.

In the Docker image, run the script inside the ArchivesSpace container. Leave out `--report` there: the report then goes to standard output, so the redirect saves it on the host instead of inside the container:

```bash
docker compose exec -T app /archivesspace/scripts/restore-agent-dates.sh --dump-db-url 'jdbc:mysql://db:3306/aspace_pre_upgrade?user=as&password=as123&useSSL=false' --dry-run > dry-run.csv
```

In a development checkout, use `./build/run db:restore_agent_dates -Ddump_db_url='jdbc:mysql://...' -Ddry_run=true -Dreport=/absolute/path/dry-run.csv`. Give `-Dreport` an absolute path, because `./build/run` runs from the `build` directory.

## The report

The report has one CSV line per lost date. It goes to the `--report` file, or to standard output without that option. A summary, and the report's path, go to standard error:

```
date_id,status,reason
"1003","restored","agent_person_id 366"
"1011","restored","related_agents_rlshp_id 92"
"1020","skipped","agent_person 373 no longer exists"
```

The `reason` of a restored date names what it was restored to. A date is skipped, and left untouched, in these cases:

| Reason | Meaning |
|---|---|
| `not in dump` | The backup has no date with this id. The backup is probably not from before the upgrade, or the date was added later. |
| `no agent link in dump` | The date belonged to no agent in the backup either. |
| `expression, begin differ from dump` | The date's values differ from the backup, so it can't be matched safely. |
| `agent_person 373 no longer exists` | The agent, name or relationship was deleted after the upgrade. |
| `... already has this date` | The same date was added again by hand. |

A `failed` line means an unexpected error. All dates of that agent are then rolled back, the other agents are processed, and the script exits with code 1. If the script stops early (for example, the backup database can't be reached), it prints the lines of the dates it already processed, then the error.

The script is safe to run again. Restored dates are no longer unlinked, so a second run only repeats the skipped lines.

## Known limit

Editing and saving an agent in ArchivesSpace recreates its names and relationships with new ids. Use dates of names and dates of relationships that belonged to an agent saved after the upgrade therefore show up as `name_person ... no longer exists` (or similar) and can't be restored. Re-enter those dates by hand, using the expression, begin and end values from the backup's `date` table.
