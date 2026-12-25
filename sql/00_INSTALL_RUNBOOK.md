# 00 — Install & Clean Rebuild Runbook

Project: **System Management Bank** — Databases 2 Practical Assignment (2026–2027)
Database: **Oracle Database 23ai Free** running in **Docker** on Windows.
Last verified: 2026-12-25 — Step 1 / Gate **G1** (phases 1–2 and phase 7's `test_schema.sql` executed and captured).

> Phases 3–9 belong to Muhammad, Alaa, Yassin and Amjad. Their script names and order below follow
> `00-PROJECT-OVERVIEW.md` §6.2/§6.8; each owner records the exact invocation in their handoff note and
> Osama refreshes this runbook at G6. Only phases 1–2 (plus `test_schema.sql`) are executable today.

---

## 1. Environment facts (verified on the team database)

| Item | Value |
|---|---|
| Docker image / tag | `gvenzl/oracle-free:23.9-slim` (image id `945400df5e3f`, 2.52 GB) |
| Oracle version | Oracle Database 23ai Free — Release 23.0.0.0.0 (SQL*Plus 23.9.0.25.07) |
| Container name | `oracle-bank` (restart policy `unless-stopped`) |
| Persistent volume | named volume `oracle-bank-data` mounted at `/opt/oracle/oradata` |
| Host port mapping | `1522:1521` — host **1522** → container **1521** (host 1521 is used by a native Oracle XE service on this laptop; inside the container Oracle always listens on 1521) |
| Repo bind mount | `D:\projects\db-bank-system` → `/work` (SQL*Plus scripts read `/work/sql/...` and SPOOL to `/work/outputs/...`) |
| CDB / PDB / service | CDB `FREE`, PDB and service **`FREEPDB1`**, character set `AL32UTF8`, block size 8192 |
| Datafile directory inside the container | `/opt/oracle/oradata/FREE/FREEPDB1` (set once as `data_dir` at the top of `sql/01_osama/01_environment.sql`) |
| Archive log mode | `ARCHIVELOG` (enabled at Step 1 for A9 RMAN; persisted in the volume) |
| PDB open mode | `READ WRITE`; PDB saved state = open, so it re-opens automatically after a container restart |
| Resource limit | `RESOURCE_LIMIT = TRUE` (SPFILE, `SCOPE = BOTH`) |
| SYSDBA / SYSTEM password | **not stored in this public repo** — team members keep it in the local record `D:\projects\db-bank-system-handoff\LOCAL-ACCESS.md` (outside git). Replace `<SYS_PASSWORD>` below with it. |
| Project accounts | `homeworku / Homework2026` (Step 1); `homework_other / Homework2026` (Step 2, A7) |

> Why the `23.9-slim` tag? The moving tag `23-slim` / `latest` currently resolves to Oracle **26ai**
> (23.26.4, product directory `26ai`). `23.9-slim` is the newest tag that is really **23ai**
> (product directory `23ai`), matching the assignment's target DBMS. Pin the tag; do not use `latest`.

---

## 2. First-time setup (once per machine)

Requirements: Docker Desktop (Linux containers) running, PowerShell, ~3 GB free disk for the image,
~1.5 GB for the database volume, free host port 1522.

```powershell
# 1) persistent volume for the database files
docker volume create oracle-bank-data

# 2) start the database container (first start creates the CDB + FREEPDB1: 2-4 minutes)
docker run -d --name oracle-bank `
  -p 1522:1521 `
  -e ORACLE_PASSWORD=<SYS_PASSWORD> `
  -e ORACLE_PDB=FREEPDB1 `
  -v oracle-bank-data:/opt/oracle/oradata `
  -v "D:\projects\db-bank-system:/work" `
  --restart unless-stopped `
  gvenzl/oracle-free:23.9-slim

# 3) wait until the log says "DATABASE IS READY TO USE!"
docker logs oracle-bank --tail 20
docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
```

The `-v "...:/work"` mount is what lets the scripts inside the container see the repository and write
their captured outputs straight into `outputs/` on Windows. If the repo lives elsewhere, change that
path only.

### 2.1 One-time database settings (ARCHIVELOG + PDB auto-open)

Already applied to the team volume; repeat only when the volume is recreated. Run from the CDB root
(OS authentication as `SYS`, no password needed inside the container):

```powershell
@'
shutdown immediate
startup mount
alter database archivelog;
alter database open;
alter pluggable database freepdb1 save state;
select name, open_mode from v$pdbs;
select log_mode from v$database;
exit
'@ | docker exec -i oracle-bank sqlplus -S / as sysdba
```

Expected: `FREEPDB1 READ WRITE` and `ARCHIVELOG`.

### 2.2 Daily use

```powershell
docker start oracle-bank     # after a Windows reboot / docker stop (PDB re-opens by itself)
docker stop oracle-bank      # clean shutdown - keep the volume
```

A `docker restart oracle-bank` takes roughly 30–90 s; wait until
`sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1"` answers before running scripts.

---

## 3. Connect strings and how to run a script

| Who / where | Command |
|---|---|
| SYSDBA, in the PDB (inside container) | `docker exec -i oracle-bank sqlplus -S "sys/<SYS_PASSWORD>@//localhost:1521/FREEPDB1" as sysdba` |
| SYSDBA, OS auth (CDB root) | `docker exec -i oracle-bank sqlplus -S / as sysdba` — then `ALTER SESSION SET CONTAINER = FREEPDB1;` |
| `homeworku` inside the container | `homeworku/Homework2026@//localhost:1521/FREEPDB1` |
| `homeworku` from Windows (SQL Developer, SQLcl, …) | `homeworku/Homework2026@//localhost:1522/FREEPDB1` |
| `homework_other` inside container (created in Step 2) | `homework_other/Homework2026@//localhost:1521/FREEPDB1` |

Run a repository script as **SYSDBA** (quote the `@/work/...` argument in PowerShell):

```powershell
docker exec -i oracle-bank sqlplus -S "sys/<SYS_PASSWORD>@//localhost:1521/FREEPDB1" as sysdba "@/work/sql/01_osama/01_environment.sql"
```

Run a repository script as **homeworku**:

```powershell
docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1" "@/work/sql/01_osama/02_schema.sql"
```

Each script writes its captured output files to `/work/outputs/<NN>_<name>/...`
(= `D:\projects\db-bank-system\outputs\...`) with SQL*Plus `SPOOL` — the `/work` mount must exist.

Readable PNG copies of the Step 1 outputs (same base name, `.png`) are generated from the real
`.txt` spool files with `python sql/01_osama/render_outputs.py` (Pillow; run from the repo root on
Windows). Re-run it after recapturing the text outputs.

---

## 4. Clean rebuild — exact order (overview §6.8)

Start from a freshly created container/volume (§5) or from any state; phase 2 drops the previous
schema objects. Run every phase from top to bottom. Status: **[ready]** = exists now (Step 1);
**[Step N]** = delivered by that member.

| Phase | Run as | Script (order inside the phase) | Purpose | Status |
|---|---|---|---|---|
| 1 | SYSDBA | `sql/01_osama/01_environment.sql` | A1 `homeworkts`, A4 `homeworktemp` + DB default, A5 `homeworkpf` + `RESOURCE_LIMIT`, A6 `homeworku` + grants | **ready** |
| 2 | homeworku | `sql/01_osama/02_schema.sql` | A10 destructive reset: drops view `V_CUSTOMER_LOAN_PAYMENTS`, `AUDIT_LOG`, the 10 tables, then creates the 10 tables, constraints and comments | **ready** |
| 3 | homeworku | `sql/02_muhammad/03_seed_data.sql` | Seed data + `DBMS_STATS` + verification block (D15: every customer has an account) | [Step 2] |
| 4 | homeworku | `sql/03_alaa/08_accounts_plsql.sql`, `sql/04_yassin/10_loans_plsql.sql`, `sql/05_amjad/12_audit_log.sql` | Install all PL/SQL modules and the 10 audit triggers **after** seed (D11) | [Steps 3–5] |
| 5 | homeworku | `sql/04_yassin/11_risk_report.sql` | B10 baseline EXPLAIN (no extra index on `LOAN_PAYMENT` yet) → create `IX_LP_OVERDUE_COVER` → stats → after EXPLAIN → report query | [Step 4] |
| 6 | SYSDBA, then homeworku, then SYSDBA | `sql/02_muhammad/04_role_and_grants.sql` (SYSDBA) → `sql/02_muhammad/04_role_tests.sql` (homeworku) → `sql/02_muhammad/05_redo_log.sql` (SYSDBA) | A7 role/grants + proof tests, A8 redo-log switch | [Step 2] |
| 7 | homeworku | `sql/01_osama/test_schema.sql` → seed verification (`03_seed_data.sql` verification block) → `sql/03_alaa/08_accounts_tests.sql` (B1 captured **before** loan tests change balances) → `sql/04_yassin/10_loans_tests.sql` → `sql/05_amjad/12_audit_tests.sql` (B6 + B7 incl. 15,000 transfer 101→102) → `sql/05_amjad/13_daily_query_tuning.sql` (B9) | Test suite in fixed order | `test_schema.sql` **ready**, rest [Steps 2–5] |
| 8 | SYSDBA | `sql/05_amjad/14_controlfile_check.sql` (at MOUNT — coordinate shutdown/startup, nobody else connected), `sql/05_amjad/15_memory_components.sql` | A2 control files, A3 memory components | [Step 5] |
| 9 | SYSDBA → homeworku → RMAN | `sql/02_muhammad/06_backup_precheck.sql` (SYSDBA), `sql/02_muhammad/06_datapump_export.cmd` (Data Pump), `sql/02_muhammad/06_rman_backup.rman` (RMAN) | A9 final backups + logs | [Step 2, re-run at G6] |
| 10 | — | `report/` | Final Arabic report (DOCX + PDF) and assets | Osama at G6 |

Exactly as today, phases 1 → 2 → `test_schema.sql` run with:

```powershell
# Phase 1 - SYSDBA
docker exec -i oracle-bank sqlplus -S "sys/<SYS_PASSWORD>@//localhost:1521/FREEPDB1" as sysdba "@/work/sql/01_osama/01_environment.sql"
# Phase 2 - homeworku (destructive: resets the schema)
docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1" "@/work/sql/01_osama/02_schema.sql"
# Phase 7 (Step 1 part) - homeworku: writes outputs/01_osama/A10_*.txt
docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1" "@/work/sql/01_osama/test_schema.sql"
```

Both Step 1 scripts are re-runnable: `01_environment.sql` skips what already exists and re-applies the
rest; `02_schema.sql` drops and re-creates everything. `test_schema.sql` rolls back all its test rows
(fixture included), so the schema stays empty.

Notes that stay valid for every phase:

- After phase 7 the data differs from the seed (committed test rows). Never capture a "seed-state"
  output afterwards — re-run phases 2–5 first.
- B10's baseline EXPLAIN must be captured in phase 5, before any extra index exists on `LOAN_PAYMENT`.
- Phase 8 needs the instance at MOUNT for `14_controlfile_check.sql` (A2) — nobody else connected.

---

## 5. Reset everything from scratch (wipe the database)

```powershell
docker rm -f oracle-bank
docker volume rm oracle-bank-data
docker volume create oracle-bank-data
# repeat §2 (docker run) and §2.1 (ARCHIVELOG + PDB save state)
# then run §4 phases from phase 1
```

Deleting the volume deletes all tablespaces, users and backup-directory data inside the container.

---

## 6. Step 1 verification checklist (G1)

| Check | Expected | Evidence |
|---|---|---|
| `DBA_DATA_FILES` for `HOMEWORKTS` | 3 files, 400 + 300 + 300 = 1000 MB, all `AUTOEXTENSIBLE=YES`, next 10 MB, max 2000 MB | `outputs/01_osama/A1_tablespace_created.txt` |
| `DBA_TEMP_FILES` for `HOMEWORKTEMP` | 1 tempfile 200 MB, autoextend 10 MB, max 2000 MB | `outputs/01_osama/A4_temp_default.txt` |
| `DEFAULT_TEMP_TABLESPACE` | `HOMEWORKTEMP` | `outputs/01_osama/A4_temp_default.txt` |
| `DBA_PROFILES` for `HOMEWORKPF` | `PASSWORD_LIFE_TIME 30`, `PASSWORD_GRACE_TIME 0`, `FAILED_LOGIN_ATTEMPTS 3`, `PASSWORD_LOCK_TIME 1`, `IDLE_TIME 15`, `SESSIONS_PER_USER 2`; `resource_limit TRUE` | `outputs/01_osama/A5_profile_limits.txt`, `A5_lockout_proof.txt` |
| `DBA_USERS` for `HOMEWORKU` | default `HOMEWORKTS`, temporary `HOMEWORKTEMP`, profile `HOMEWORKPF`, `OPEN` | `outputs/01_osama/A6_user_properties.txt`, `A6_connect_test.txt` |
| `DBA_TS_QUOTAS` for `HOMEWORKU` | `HOMEWORKTS`, `MAX_BYTES = 104857600` (100 MB), 0 used | `outputs/01_osama/A6_user_quota.txt` |
| `DBA_SYS_PRIVS` for `HOMEWORKU` | exactly `CREATE SESSION`, `CREATE TABLE`, `CREATE SEQUENCE`; no roles, no object grants | `outputs/01_osama/A6_user_privs.txt` |
| Schema objects | 10 tables (67 columns), 77 comments, 10 PK, 4 UQ, 15 FK, 18 named CHECK, 9 identity columns starting at 1000 | `outputs/01_osama/A10_tables_list.txt`, `A10_constraints_summary.txt`, `A10_identity_columns.txt` |
| Constraint behavior | 13 invalid rows rejected, 3 valid rows accepted, all rolled back — `ALL TESTS PASSED` | `outputs/01_osama/A10_constraint_tests.txt` |
| Container restart | DB returns `READ WRITE` / `ARCHIVELOG`, `RESOURCE_LIMIT TRUE`, 10 tables intact | verified 2026-12-25 |

---

## 7. Gotchas learned in Step 1

1. **Host port 1521 is already taken** on this laptop by the native Oracle XE listener
   (`OracleXETNSListener`). The container is published on host **1522** (`-p 1522:1521`); inside the
   container nothing changes (1521). Use `localhost:1522` from Windows clients, `localhost:1521`
   inside `docker exec`.
2. **`CREATE TABLESPACE` defaults to BIGFILE** in the current Oracle Free releases, which rejects
   multiple datafiles (`ORA-32774`). A1 therefore uses `CREATE SMALLFILE TABLESPACE homeworkts
   DATAFILE ...` so the three datafiles are accepted.
3. **Identity columns need `CREATE SEQUENCE`.** With only `CREATE SESSION, CREATE TABLE`, the canonical
   DDL fails at the first table with `ORA-01031: insufficient privileges` (every IDENTITY column
   creates an internal sequence). `homeworku` therefore gets exactly three system privileges:
   `CREATE SESSION`, `CREATE TABLE`, `CREATE SEQUENCE` — nothing else. Documented in the A6 report
   section and the handoff note.
4. **9 identity columns, not 10.** `CUSTOMER_ACCOUNT` has the composite primary key
   (`Customer_ID`, `Account_ID`) and no surrogate key; the other 9 tables each have one identity
   column starting at 1000.
5. **SQL*Plus line continuation:** a line ending with `-` continues on the next line. `PROMPT` lines
   must not end with `-` (comments `-- ...` are safe). `A10` scripts were checked for this.
6. **Datafile directory** inside this image is `/opt/oracle/oradata/FREE/FREEPDB1` (contains `FREE`
   because the CDB is `FREE`). It is set once at the top of `01_environment.sql`
   (`DEFINE data_dir = ...`, substituted with `^data_dir` while `SET DEFINE ^` is active).
7. **SQL*Plus inside SQL scripts:** scripts start with `SET DEFINE OFF`; `01_environment.sql`
   temporarily switches to `SET DEFINE ^` only for `^data_dir`, and back off at the end.
8. **`-e ORACLE_PASSWORD`** is only read at first start (when the volume is empty). On later starts the
   container logs a warning that the password is ignored; that is harmless.
9. The moving `23-slim` tag pulls Oracle **26ai** (23.26.4). Keep `23.9-slim` pinned (see §1).
