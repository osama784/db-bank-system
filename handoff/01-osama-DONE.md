# Handoff — Osama (Step 1) — Gate G1 PASSED

**Status:** G1 passed on 2026-12-25. Step 2 (**Muhammad**) can start.

---

## 1. Environment (verified)

| Item | Value |
|---|---|
| Docker image / tag | `gvenzl/oracle-free:23.9-slim` (image id `945400df5e3f`, 2.52 GB) — **pinned** |
| Oracle version / edition | Oracle Database **23ai** Free — Release 23.0.0.0.0 (SQL*Plus 23.9.0.25.07) |
| Container name | `oracle-bank` |
| Persistent volume | `oracle-bank-data` → `/opt/oracle/oradata` |
| Repo bind mount | `D:\projects\db-bank-system` → `/work` |
| Host port mapping | `-p 1522:1521` — **host 1522** → container 1521 (host 1521 is occupied by a native Oracle XE listener on this laptop) |
| CDB / PDB / service | `FREE` / **`FREEPDB1`** / service `FREEPDB1` (also `freepdb1`) |
| Datafile directory (inside container) | `/opt/oracle/oradata/FREE/FREEPDB1` |
| Archive log mode | `ARCHIVELOG` (already enabled) |
| PDB open mode | `READ WRITE`, saved state = open (auto-opens after `docker restart`) |
| `RESOURCE_LIMIT` | `TRUE` (SPFILE, SCOPE=BOTH) |
| Charset / block size | `AL32UTF8` / 8192 |

**Exact `docker run` command used** (run in PowerShell; `<SYS_PASSWORD>` is NOT stored in this repo):

```powershell
docker volume create oracle-bank-data
docker run -d --name oracle-bank `
  -p 1522:1521 `
  -e ORACLE_PASSWORD=<SYS_PASSWORD> `
  -e ORACLE_PDB=FREEPDB1 `
  -v oracle-bank-data:/opt/oracle/oradata `
  -v "D:\projects\db-bank-system:/work" `
  --restart unless-stopped `
  gvenzl/oracle-free:23.9-slim
```

- **SYS / SYSTEM password:** kept outside git in `D:\projects\db-bank-system-handoff\LOCAL-ACCESS.md` (the local handoff folder). Do not commit it.
- After first start we enabled ARCHIVELOG (CDB root, OS auth `sqlplus / as sysdba`): `shutdown immediate; startup mount; alter database archivelog; alter database open; alter pluggable database freepdb1 save state;` → verified `ARCHIVELOG`, `FREEPDB1 READ WRITE`.
- Restart verified: `docker restart oracle-bank` → DB returns `READ WRITE` / `ARCHIVELOG`, `RESOURCE_LIMIT TRUE`, 10 tables intact.
- Why `23.9-slim` and not `23-slim`: the moving tags `23-slim` / `latest` / `23` now resolve to Oracle **26ai** (23.26.4, product dir `26ai`). `23.9-slim` is the newest tag that is truly **23ai** (`product/23ai/dbhomeFree`). Keep it pinned.

## 2. Connect strings used

| Who | From | Connect string |
|---|---|---|
| SYSDBA | inside container | `sqlplus -S "sys/<SYS_PASSWORD>@//localhost:1521/FREEPDB1" as sysdba` |
| SYSDBA (OS auth) | inside container | `docker exec -i oracle-bank sqlplus -S / as sysdba` (CDB root) |
| **homeworku** | **inside container** (use this in `docker exec`) | `homeworku/Homework2026@//localhost:1521/FREEPDB1` |
| **homeworku** | **from Windows** (SQL Developer etc.) | `homeworku/Homework2026@//localhost:1522/FREEPDB1` |

Run a repo script as SYSDBA (from PowerShell):

```powershell
docker exec -i oracle-bank sqlplus -S "sys/<SYS_PASSWORD>@//localhost:1521/FREEPDB1" as sysdba "@/work/sql/01_osama/01_environment.sql"
```

Run a repo script as homeworku (quote `@/work/...` in PowerShell):

```powershell
docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1" "@/work/sql/01_osama/02_schema.sql"
```

Scripts SPOOL to `/work/outputs/...` (= repo `outputs/`), so the `/work` mount must be present.

## 3. Files added

- `sql/00_INSTALL_RUNBOOK.md` — Docker run command, connect strings, exact ordered rebuild phases (§6.8), gotchas.
- `sql/01_osama/01_environment.sql` — SYSDBA on FREEPDB1: A1, A4, A5, A6 (re-runnable, spools its own outputs).
- `sql/01_osama/02_schema.sql` — as `homeworku`: A10 (guarded cleanup + canonical 10-table DDL + 77 `COMMENT ON` statements; destructive reset).
- `sql/01_osama/test_schema.sql` — as `homeworku`: dictionary checks + 16 constraint behavior checks (all rolled back).
- `sql/01_osama/render_outputs.py` — helper: renders every `outputs/01_osama/*.txt` spool file to a readable `.png` with the same name (`python sql/01_osama/render_outputs.py`).
- `outputs/01_osama/` — 12 `.txt` spool captures + 12 matching `.png` renderings: `A1_tablespace_created`, `A4_temp_default`, `A5_profile_limits`, `A5_lockout_proof`, `A6_user_properties`, `A6_user_quota`, `A6_user_privs`, `A6_connect_test`, `A10_tables_list`, `A10_constraints_summary`, `A10_identity_columns`, `A10_constraint_tests`.
- `report-sections/01_osama.md` — Arabic report-ready section (A1, A4, A5, A6, A10 + design notes).
- `handoff/01-osama-DONE.md` — this file.
- `README.md` — status table updated (Step 1 done, Step 2 next).

## 4. How to run (exact order, verified)

```powershell
# 1) environment (SYSDBA, PDB FREEPDB1) - safe to re-run
docker exec -i oracle-bank sqlplus -S "sys/<SYS_PASSWORD>@//localhost:1521/FREEPDB1" as sysdba "@/work/sql/01_osama/01_environment.sql"
# 2) schema (homeworku) - destructive reset, drops + recreates the 10 tables
docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1" "@/work/sql/01_osama/02_schema.sql"
# 3) verification (homeworku) - writes outputs/01_osama/A10_*.txt, rolls everything back
docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1" "@/work/sql/01_osama/test_schema.sql"
```

The two optional A5/A6 proofs were captured from the container shell:
`A5_lockout_proof.txt` (throwaway user `HW_TEST` with profile `homeworkpf`: 3 × `ORA-01017`, 4th → `ORA-28000`, status `LOCKED(TIMED)`, `ALTER USER … ACCOUNT UNLOCK` → `OPEN`, then dropped) and
`A6_connect_test.txt` (`sqlplus -S homeworku/Homework2026@//localhost:1521/FREEPDB1`).

## 5. Verified results

- **A1** — `HOMEWORKTS`: 3 datafiles (`homeworkts01/02/03.dbf`) = **400 + 300 + 300 = 1000 MB**, each `AUTOEXTENSIBLE = YES`, `NEXT = 10 MB`, `MAX = 2000 MB`; `PERMANENT / ONLINE / 8192 / LOGGING / LOCAL / SYSTEM / AUTO`. → `A1_tablespace_created.txt`
- **A4** — `HOMEWORKTEMP`: tempfile 200 MB (autoextend 10M / max 2000M); `DEFAULT_TEMP_TABLESPACE = HOMEWORKTEMP`. → `A4_temp_default.txt`
- **A5** — `HOMEWORKPF`: `FAILED_LOGIN_ATTEMPTS 3`, `IDLE_TIME 15`, `PASSWORD_GRACE_TIME 0`, `PASSWORD_LIFE_TIME 30`, `PASSWORD_LOCK_TIME 1`, `SESSIONS_PER_USER 2`; `resource_limit = TRUE`; lockout proof captured. → `A5_profile_limits.txt`, `A5_lockout_proof.txt`
- **A6** — `HOMEWORKU`: default `HOMEWORKTS`, temporary `HOMEWORKTEMP`, profile `HOMEWORKPF`, `OPEN`; quota `MAX_BYTES = 104857600` (100 MB) on `HOMEWORKTS`; **3 direct system privileges** `CREATE SEQUENCE`, `CREATE SESSION`, `CREATE TABLE`; no roles, no object grants; connect test OK. → `A6_user_properties.txt`, `A6_user_quota.txt`, `A6_user_privs.txt`, `A6_connect_test.txt`
- **A10** — 10 tables OK (67 columns), 10 table comments + 67 column comments, constraints: **P 10, U 4, R 15, C 74** (18 named `CK_*` + 56 system NOT NULL checks), **47 named constraints**; identity columns: **9** (all `BY DEFAULT`, `START WITH: 1000`, `INCREMENT BY: 1`); behavior tests **16/16 PASS** (13 invalid rows rejected incl. bad type, negative balance, sender = receiver, duplicate account number, FK delete; 3 valid rows accepted; everything rolled back). → `A10_tables_list.txt`, `A10_constraints_summary.txt`, `A10_identity_columns.txt`, `A10_constraint_tests.txt`
- Re-run safety verified: `01_environment.sql` second run = only skip/re-apply messages, no errors; `02_schema.sql` second run = drops 10 tables + recreates cleanly.

## 6. Known issues / caveats / deviations (read before Step 2)

1. **`CREATE SEQUENCE` added to `homeworku` (only deviation from the plan).** The canonical DDL uses `IDENTITY` columns; Oracle requires the `CREATE SEQUENCE` privilege to create them — with only `CREATE SESSION, CREATE TABLE` the first `CREATE TABLE` fails with `ORA-01031` (verified on 23.9). So `homeworku`'s direct system privileges at Step 1 are **`CREATE SESSION, CREATE TABLE, CREATE SEQUENCE`** (no DBA/RESOURCE/UNLIMITED TABLESPACE/CREATE ANY). ⇒ In A7 tell Muhammad: the A6 proof expects 3 rows in `DBA_SYS_PRIVS` at Step 1; the `HOMEWORK_ROLE` content is `CREATE SESSION` + `SELECT, INSERT, UPDATE, DELETE` on `homework_other.BRANCH_TARGETS` (Oracle has no `CREATE INDEX` system privilege — the owner indexes own tables; see `handoff/02-muhammad-DONE.md`). Part-2 object creation later needs `CREATE PROCEDURE, CREATE TRIGGER, CREATE VIEW` — granted by the integration script `sql/01_osama/01b_part2_grants.sql` (added during the G6 review; output `outputs/01_osama/A6_part2_grants.txt`, 6 direct system privileges).
2. **Host port 1522, not 1521.** A native Oracle XE listener already uses 1521 on this laptop. Inside the container it is still 1521. Use `localhost:1522` only when connecting from Windows tools.
3. **`CREATE SMALLFILE TABLESPACE` is required for A1** in this Oracle release (default is BIGFILE → `ORA-32774` on multiple datafiles). Already handled in the script.
4. **9 identity columns, not 10.** `CUSTOMER_ACCOUNT` has the composite PK `(Customer_ID, Account_ID)` and no identity column; the other 9 tables have one each. (The plan text said "10"; the DDL is authoritative.)
5. **D15 (instructor rule) is a data rule, not DDL.** The schema is exactly §6.4; Muhammad's seed must include customer 6 → account 111 (5,000.00, SAVINGS, branch 2, share 1.00) and the verification block must show "customers without an account → 0 rows".
6. **Docker image pinned to `23.9-slim`.** Do not `docker pull 23-slim`/`latest` (26ai) and do not recreate the volume casually. SYS/SYSTEM password is in `D:\projects\db-bank-system-handoff\LOCAL-ACCESS.md` (not in git).
7. **SYS password is not in the repo** — scripts/docs use `<SYS_PASSWORD>`; read the local file above.
8. SQL*Plus quirk: a line ending with `-` continues on the next line — never end `PROMPT` lines with `-`.

## 7. What the next member (Muhammad, Step 2) must know / do

- **Inputs ready:** `homeworku` exists with the 10 tables (empty), default tablespace `homeworkts` (quota 100M), temp `homeworktemp`, profile `homeworkpf`, privileges `CREATE SESSION, CREATE TABLE, CREATE SEQUENCE`.
- **`03_seed_data.sql`** runs as `homeworku` (`homeworku/Homework2026@//localhost:1521/FREEPDB1` inside container), follows the seed contract in `00-PROJECT-OVERVIEW.md` §6.6 **including D15** (customer 6 owns account 111; counts ACCOUNT 11, CUSTOMER_ACCOUNT 13; B1 reference C6 = 5,000.00; verification must include "customers without an account → 0 rows"). All IDs < 1000. Ends with `COMMIT`, `DBMS_STATS.GATHER_SCHEMA_STATS`, verification SELECTs.
- **Do NOT create audit triggers** during seed — audit triggers come later (Amjad, `12_audit_log.sql`, after seed per D11). If `AUDIT_LOG` exists at seed time, `DELETE FROM AUDIT_LOG` is acceptable.
- **`04_role_and_grants.sql`** runs as **SYSDBA** on FREEPDB1; `homework_other` (password `Homework2026`) must live in the default permanent tablespace `USERS` (NOT `homeworkts`) so `homeworkts` stays `homeworku`-only (needed for A9 tablespace backup). `HOMEWORK_ROLE` grants exactly `CREATE SESSION` + `SELECT, INSERT, UPDATE, DELETE` on `homework_other.branch_targets` (no `CREATE INDEX`: Oracle has no such system privilege; the schema owner can index its own tables), plus direct `EXECUTE ON SYS.DBMS_LOCK` to `homeworku` for the B11 demo (see `handoff/02-muhammad-DONE.md`). Part 2 objects need `CREATE PROCEDURE, CREATE TRIGGER, CREATE VIEW` to `homeworku` — `sql/01_osama/01b_part2_grants.sql` (G6 review addition).
- **A8 redo-log switch** (`05_redo_log.sql`) runs as SYSDBA; DB is already in ARCHIVELOG.
- **A9** — DB is in ARCHIVELOG already; the gvenzl image runs the DB in a container so Data Pump `DIRECTORY` must point inside the container (e.g. `/opt/oracle/backup` or a folder under `/work/backup` if the mount allows oracle user writes) — document what you choose in your handoff. Remember `HOMEWORK_BACKUP_DIR` directory object + `GRANT READ, WRITE` to `homeworku` (for `expdp ... SCHEMAS=HOMEWORKU`). Never commit `*.dmp`/`*.bkp` (already in `.gitignore`).
- **Command pattern for your scripts:** put `SPOOL /work/outputs/02_muhammad/<TASK>_<short>.txt` inside your scripts (or capture via shell); repo is mounted at `/work`; outputs must be named by task ID (`A7_*`, `A8_*`, `A9_*`, `B8_*`).
- **Clean rebuild order** is documented in `sql/00_INSTALL_RUNBOOK.md` §4 — follow it; your phase 3 seeds right after phase 2 (`02_schema.sql`).
- At the end: write `report-sections/02_muhammad.md` (Arabic), `handoff/02-muhammad-DONE.md`, update README status, commit + push `feat(step-2): Muhammad - ... (G2)`.

## 8. Open questions for Osama

- None blocking. One decision was made during implementation (already documented in §6.1): adding `CREATE SEQUENCE` to `homeworku`'s direct privileges because the canonical `IDENTITY` columns cannot be created without it (`ORA-01031`). If Osama prefers another resolution, tell the team before Step 2's A7 role work.
