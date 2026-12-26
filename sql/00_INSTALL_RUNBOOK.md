# 00 — Install & Clean Rebuild Runbook

Project: **System Management Bank** — Databases 2 Practical Assignment (2026–2027)
Database: **Oracle Database 23ai Free** running in **Docker** on Windows.
Last verified: 2026-12-26 — **G6 integration**: all five branches merged into `main`, clean rebuild executed end-to-end (phases 1–8 below) on the live database, and the Part 2 prerequisite grants + B9/B10 re-run safety + A9 final export verified.

> **Provenance of `outputs/`.** The files under `outputs/` are the real captures taken by each member on the team database (`handoff/01…05-*-DONE.md`). They are the canonical evidence quoted by `report-sections/*.md`. Re-running the phases below regenerates equivalent captures, but *volatile* details change: identity/sequence numbers (e.g. `Payment_ID`, `Audit_ID`, `ISEQ$$_…` names), timestamps, redo sequences, control-file `CHECKPOINT_CHANGE#`, memory figures, and "created / already existed" messages. **Do not blind-overwrite the canonical outputs**: if you re-run for verification, snapshot `outputs/` first (e.g. `git checkout -- outputs` afterwards, or compare with `git diff`) and keep only intentionally refreshed files (see §4.1).

---

## 1. Environment facts (verified on the team database)

| Item | Value |
|---|---|
| Docker image / tag | `gvenzl/oracle-free:23.9-slim` (image id `945400df5e3f`, 2.52 GB) — **pinned** |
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
| Project accounts | `homeworku / Homework2026`; `homework_other / Homework2026` (helper schema in `USERS`, created by `02_muhammad/04_role_and_grants.sql`) |
| Backup directory (inside container) | `/opt/oracle/backup/homeworku` (directory object `HOMEWORK_BACKUP_DIR`; dump files stay outside git) |

> Why the `23.9-slim` tag? The moving tag `23-slim` / `latest` currently resolves to Oracle **26ai**
> (23.26.4, product directory `26ai`). `23.9-slim` is the newest tag that is really **23ai**
> (product directory `23ai`), matching the assignment's target DBMS. Pin the tag; do not use `latest`.
> RMAN note: `-slim` strips `$ORACLE_HOME/bin/rman`; the RMAN script `02_muhammad/06_rman_backup.rman`
> needs a non-slim Oracle 23.9 image or native Oracle install (see phase 8).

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

A `docker restart oracle-bank` takes roughly 30–90 s; wait until the `homeworku` connection answers
before running scripts.

---

## 3. Connect strings and how to run a script

Two SYSDBA contexts are needed — keeping them straight avoids `ORA-65040` / `ORA-01031`:

| Context | Use for | Command (PowerShell) |
|---|---|---|
| **SYSDBA on the PDB** | `01_environment.sql`, `04_role_and_grants.sql`, `01b_part2_grants.sql`, `06_backup_precheck.sql` | `docker exec -i oracle-bank sqlplus -S "sys/<SYS_PASSWORD>@//localhost:1521/FREEPDB1" as sysdba "@..."` |
| **SYSDBA on the CDB root (OS auth)** | `05_redo_log.sql`, `14_controlfile_check.sql`, `15_memory_components.sql` | `docker exec -i oracle-bank sqlplus -S / as sysdba "@..."` |
| `homeworku` (inside container) | all schema / PL/SQL / test scripts | `docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1" "@..."` |
| `homeworku` from Windows (SQLcl/SQL Developer) | ad-hoc | `homeworku/Homework2026@//localhost:1522/FREEPDB1` |
| `homework_other` (helper schema) | A7 proof | `homework_other/Homework2026@//localhost:1521/FREEPDB1` |

Quote the `@/work/...` argument in PowerShell (otherwise `@` is parsed as a splatting token).
Every script writes its captured output files to `/work/outputs/<NN>_<name>/...`
(= `D:\projects\db-bank-system\outputs\...`) with SQL*Plus `SPOOL` — the `/work` mount must exist.

Readable PNG copies of the text outputs are rendered from the real `.txt`/`.log` files with the
per-member scripts `python sql/<NN>_<name>/render_outputs.py` (Pillow; run from the repo root on
Windows). Re-run the matching script after recapturing an output.

---

## 4. Clean rebuild — exact verified order

Run every phase from top to bottom on a freshly created container/volume (§5) or on an existing
database (phase 2 resets the schema). **Order matters**: the Part 2 triggers must not exist while
seeding (D11/D13), `test_schema.sql` needs an empty schema, `11_risk_report.sql` needs clean seed and
no extra `LOAN_PAYMENT` index, and A2 bounces the instance.

| Phase | Run as | Script(s) in order | Writes / notes |
|---|---|---|---|
| **1** | SYSDBA (PDB) | `sql/01_osama/01_environment.sql` | A1 `homeworkts`, A4 `homeworktemp` + DB default, A5 `homeworkpf` + `RESOURCE_LIMIT`, A6 `homeworku` + 3 grants → `outputs/01_osama/A1_*, A4_*, A5_*, A6_user_*` (A6 snapshot = 3 privileges; only pristine on a fresh database) |
| **2** | homeworku | `sql/01_osama/02_schema.sql` | A10 destructive reset: drops view `V_CUSTOMER_LOAN_PAYMENTS`, `AUDIT_LOG`, the 10 tables; creates the 10 tables, constraints and 77 comments (no spool) |
| **2b** | homeworku | `sql/01_osama/test_schema.sql` | **Must run on the fresh empty schema, before seed** (fixtures use IDs 1 / 101 / 102). → `outputs/01_osama/A10_*.txt`; expect `RESULT: ALL TESTS PASSED` (16/16) and `A10_identity_columns`: 9 / 9 |
| **3** | homeworku | `sql/02_muhammad/03_seed_data.sql` | Seed + stats + verification block (D15) → `outputs/02_muhammad/seed_verification.txt`. **Do not re-run after phase 4** |
| **3b** | SYSDBA (PDB), then homeworku | `sql/02_muhammad/04_role_and_grants.sql` → `sql/02_muhammad/04_role_tests.sql` | A7 `HOMEWORK_OTHER` in `USERS`, `HOMEWORK_ROLE`, `EXECUTE ON DBMS_LOCK` → `outputs/02_muhammad/A7_role_grants_setup.txt`, `A7_role_positive_tests.txt`, `A7_role_negative_tests.txt` (4 expected ORA errors are the negative tests) |
| **3c** | SYSDBA (PDB) | `sql/01_osama/01b_part2_grants.sql` | **NEW (G6 review)**: `GRANT CREATE PROCEDURE, CREATE TRIGGER, CREATE VIEW TO homeworku` → `outputs/01_osama/A6_part2_grants.txt` (shows 3 → 6 direct privileges) |
| **3d** | homeworku | `sql/02_muhammad/07_bitmap_demo.sql` | B8 cardinalities + temporary bitmap demo (index dropped) → `outputs/02_muhammad/B8_cardinalities.txt`, `B8_bitmap_demo_plan.txt`. Run on seed state, before B7 |
| **4** | homeworku | `sql/03_alaa/09_deadlock_demo.sql` (installs demo-only `P_TRANSFER_NAIVE_DEMO`), `sql/03_alaa/08_accounts_plsql.sql`, `sql/04_yassin/10_loans_plsql.sql`, `sql/04_yassin/11_risk_report.sql`, `sql/05_amjad/12_audit_log.sql` | Installs `F_CUSTOMER_NET_BALANCE`, `P_TRANSFER_FUNDS`, `P_CARD_PAYMENT`, `TRG_TXN_CARD_CHECK`, `TRG_LOAN_PAYMENT_BI`, `V_CUSTOMER_LOAN_PAYMENTS`, `TRG_V_CLP_INS`, `AUDIT_LOG` + 10 `TRG_AUDIT_*`. B10 baseline + covering index run **here** (clean seed, no extra `LOAN_PAYMENT` index; the script drops `IX_LP_OVERDUE_COVER` first if present). → `03_alaa/B0_compile.txt`, `04_yassin/B4_B5_compile.txt`, `04_yassin/B10_*.txt`, `05_amjad/B6_compile.txt` |
| **4b** | homeworku (manual, two sessions) | `sql/03_alaa/09_deadlock_demo.sql` header: B11 naive deadlock + fixed transfer | Optional recapture of `outputs/03_alaa/B11_*.txt` (needs two sessions, `ROLLBACK` at the end). Must run **before** phase 6 commits B7, while seed balances are 101=25000 / 102=8000 |
| **5** | homeworku | `sql/03_alaa/08_accounts_tests.sql`, `sql/04_yassin/10_loans_tests.sql`, `sql/05_amjad/12_audit_tests.sql`, `sql/05_amjad/13_daily_query_tuning.sql` | B1/B2/B3 outputs (B1 captured first on clean seed, all rolled back), B4/B5 tests (rolled back), B6 demo + B7 (12_audit_tests **commits** the 15,000 transfer 101→102 → 101=10000, 102=23000; not re-runnable without reset), B9 before/after plans + index (self-normalising since G6 review) |
| **6** | SYSDBA (CDB root) | `sql/02_muhammad/05_redo_log.sql`, `sql/05_amjad/14_controlfile_check.sql`, `sql/05_amjad/15_memory_components.sql` | A8 redo switch (`ORA-65040` if run in the PDB!), A2 control files at MOUNT (**bounces the instance** — nobody else connected; the script re-opens CDB + PDB), A3 memory views → `02_muhammad/A8_redo_before_after.txt`, `05_amjad/A2_controlfile_mount.txt`, `05_amjad/A3_*.txt` |
| **7** | SYSDBA (PDB) → Windows host | `sql/02_muhammad/06_backup_precheck.sql` → `sql\02_muhammad\06_datapump_export.cmd` | A9: directory object + grants, `ARCHIVELOG` + segment counts (final state: 11 tables / 17 index segments / 2 LOBINDEX / 2 LOBSEGMENT, 0 outside `HOMEWORKTS`) → `A9_log_mode.txt`, `A9_segments_by_tablespace.txt`; Data Pump export **as SYSTEM** (`SCHEMAS=HOMEWORKU`, complete schema incl. PL/SQL) → `A9_datapump_export.log`. `expdp` as `HOMEWORKU` would hit `ORA-02391` because `HOMEWORKPF` allows only 2 sessions |
| **7b** | RMAN (non-slim image) | `sql/02_muhammad/06_rman_backup.rman` | **Pending**: `rman` binary is absent from `23.9-slim`; execute on the full `gvenzl/oracle-free:23.9` image or native Oracle with `log=outputs/02_muhammad/A9_rman_backup.log` (and `CONFIGURE CONTROLFILE AUTOBACKUP ON` at CDB root if the PDB connection raises `RMAN-01009`/`ORA-65040`) |
| **8** | — | `report/` | Final Arabic report (DOCX + PDF) and assets — G6 |

### 4.1 Exact commands

```powershell
# ---- Phase 1 : SYSDBA on the PDB -------------------------------------------
docker exec -i oracle-bank sqlplus -S "sys/<SYS_PASSWORD>@//localhost:1521/FREEPDB1" as sysdba "@/work/sql/01_osama/01_environment.sql"
# ---- Phase 2 / 2b : homeworku ----------------------------------------------
docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1" "@/work/sql/01_osama/02_schema.sql"
docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1" "@/work/sql/01_osama/test_schema.sql"
# ---- Phase 3 : seed ---------------------------------------------------------
docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1" "@/work/sql/02_muhammad/03_seed_data.sql"
# ---- Phase 3b : A7 role & tests --------------------------------------------
docker exec -i oracle-bank sqlplus -S "sys/<SYS_PASSWORD>@//localhost:1521/FREEPDB1" as sysdba "@/work/sql/02_muhammad/04_role_and_grants.sql"
docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1" "@/work/sql/02_muhammad/04_role_tests.sql"
# ---- Phase 3c : Part 2 prereq grants (SYSDBA, PDB) --------------------------
docker exec -i oracle-bank sqlplus -S "sys/<SYS_PASSWORD>@//localhost:1521/FREEPDB1" as sysdba "@/work/sql/01_osama/01b_part2_grants.sql"
# ---- Phase 3d : B8 bitmap demo ----------------------------------------------
docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1" "@/work/sql/02_muhammad/07_bitmap_demo.sql"
# ---- Phase 4 : install Part 2 modules (homeworku) ---------------------------
docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1" "@/work/sql/03_alaa/09_deadlock_demo.sql"
docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1" "@/work/sql/03_alaa/08_accounts_plsql.sql"
docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1" "@/work/sql/04_yassin/10_loans_plsql.sql"
docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1" "@/work/sql/04_yassin/11_risk_report.sql"
docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1" "@/work/sql/05_amjad/12_audit_log.sql"
# ---- Phase 5 : tests (homeworku) --------------------------------------------
docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1" "@/work/sql/03_alaa/08_accounts_tests.sql"
docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1" "@/work/sql/04_yassin/10_loans_tests.sql"
docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1" "@/work/sql/05_amjad/12_audit_tests.sql"
docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1" "@/work/sql/05_amjad/13_daily_query_tuning.sql"
# ---- Phase 6 : CDB-root scripts (OS auth; 14 bumps the instance) ------------
docker exec -i oracle-bank sqlplus -S / as sysdba "@/work/sql/02_muhammad/05_redo_log.sql"
docker exec -i oracle-bank sqlplus -S / as sysdba "@/work/sql/05_amjad/14_controlfile_check.sql"
docker exec -i oracle-bank sqlplus -S / as sysdba "@/work/sql/05_amjad/15_memory_components.sql"
# ---- Phase 7 : A9 precheck + Data Pump (SYSTEM) -----------------------------
docker exec -i oracle-bank sqlplus -S "sys/<SYS_PASSWORD>@//localhost:1521/FREEPDB1" as sysdba "@/work/sql/02_muhammad/06_backup_precheck.sql"
$env:SYS_PASSWORD = "<SYS_PASSWORD>"; cmd /c "sql\02_muhammad\06_datapump_export.cmd"
```

### 4.2 Optional manual captures (not SPOOL-driven)

- **A5 lockout proof** (`outputs/01_osama/A5_lockout_proof.txt`): as SYSDBA create a throwaway user
  `HW_TEST` with `PROFILE homeworkpf`, fail 3 logins (`ORA-01017`), 4th login `ORA-28000`, show
  `LOCKED(TIMED)`, `ALTER USER hw_test ACCOUNT UNLOCK`, drop the user.
- **A6 connect test** (`outputs/01_osama/A6_connect_test.txt`): `sqlplus homeworku/Homework2026@//localhost:1521/FREEPDB1`
  → `USER = HOMEWORKU`, `SERVICE_NAME = freepdb1`, 10 tables.
- **B11 deadlock** (`outputs/03_alaa/B11_*.txt`): two `homeworku` sessions; see the header of
  `sql/03_alaa/09_deadlock_demo.sql`. Session A calls `P_TRANSFER_NAIVE_DEMO(101,102,500,12)` and
  session B starts 2–3 s later with `P_TRANSFER_NAIVE_DEMO(102,101,300,12)`; one gets `ORA-00060`.
  Then the fixed path with `P_TRANSFER_FUNDS(101,102,500)` / `(102,101,300)`; `ROLLBACK` both at the
  end (or accept the 101=24800 / 102=8200 result and reset via phase 2). The trace is read as SYSDBA
  from `v$diag_info` (`Default Trace File`, e.g. `FREE_ora_592.trc`).
- After manual B11 capture, balances are back at seed (101=25000, 102=8000) — continue with phase 5.

### 4.3 State after the verified G6 rebuild

- All objects installed: 11 tables (10 schema + `AUDIT_LOG`), 1 function, 3 procedures (incl. demo-only
  `P_TRANSFER_NAIVE_DEMO`), 1 view, 13 triggers, 19 indexes, 10 sequences; all valid.
- `homeworku` direct system privileges: 6 (`CREATE SESSION, CREATE TABLE, CREATE SEQUENCE,
  CREATE PROCEDURE, CREATE TRIGGER, CREATE VIEW`); role `HOMEWORK_ROLE`; object grants
  `EXECUTE ON DBMS_LOCK` and `READ, WRITE ON DIRECTORY HOMEWORK_BACKUP_DIR`.
- Data after phase 5: B7 demo committed → **101 = 10000, 102 = 23000**; `AUDIT_LOG` has 6 committed
  rows (3 ACCOUNT demo + 3 B7 transfer). This is the same end state as the members' captured outputs.

---

## 5. Reset everything from scratch (wipe the database)

```powershell
docker rm -f oracle-bank
docker volume rm oracle-bank-data
docker volume create oracle-bank-data
# repeat §2 (docker run) and §2.1 (ARCHIVELOG + PDB save state)
# then run §4 phases from phase 1
```

Deleting the volume deletes all tablespaces, users and the backup folder inside the container.

---

## 6. Final verification checklist (G6)

| Check | Expected | Evidence |
|---|---|---|
| A1 `HOMEWORKTS` | 3 datafiles 400+300+300 = 1000 MB, autoextend 10M / max 2000M each | `outputs/01_osama/A1_tablespace_created.txt` |
| A4 `HOMEWORKTEMP` | 200 MB tempfile, database default temp tablespace | `outputs/01_osama/A4_temp_default.txt` |
| A5 `HOMEWORKPF` | 30 / 0 grace / 3 fails / 1 day lock / 15 min idle / 2 sessions; `resource_limit TRUE`; lockout proof | `A5_profile_limits.txt`, `A5_lockout_proof.txt` |
| A6 `HOMEWORKU` | default `HOMEWORKTS`, quota 100 MB, profile, OPEN; 3 privileges at Step 1 → 6 after Part-2 grants; connect test | `A6_user_properties.txt`, `A6_user_quota.txt`, `A6_user_privs.txt`, `A6_connect_test.txt`, `A6_part2_grants.txt` |
| A7 role & grants | `HOMEWORK_OTHER` in `USERS`; `HOMEWORK_ROLE` = `CREATE SESSION` + DML on `branch_targets`; `DBMS_LOCK` grant; 4 positive + negative tests | `outputs/02_muhammad/A7_*.txt` |
| A8 redo | CURRENT group moves, sequence +1, archived logs listed (CDB root) | `outputs/02_muhammad/A8_redo_before_after.txt` |
| A9 backup | ARCHIVELOG; all segments in `HOMEWORKTS`; 0 outside; directory + grants; Data Pump completed (11 tables + PL/SQL objects); RMAN pending full image | `outputs/02_muhammad/A9_log_mode.txt`, `A9_segments_by_tablespace.txt`, `A9_datapump_export.log` |
| Seed / D15 | counts 3/5/6/3/11/13/6/5/12/15; shares = 1.00; customers without account → 0 rows; 101=25000, 102=8000, 111=5000 | `outputs/02_muhammad/seed_verification.txt` |
| A10 schema | 10 tables / 67 columns / 77 comments; P10 U4 R15 C74 (18 named CHECK + 56 NOT NULL); 47 named constraints; 9 identity columns at 1000; 16/16 behaviour tests | `outputs/01_osama/A10_*.txt` |
| B1–B3 | net balances 23000 / −2600 / 23500 / 17700 / 7600 / 5000; transfer 500 → 24500/8500; card 120 → 24880; all negative codes | `outputs/03_alaa/B0_compile.txt`, `B1_net_balance.txt`, `B2_transfer_tests.txt`, `B3_card_tests.txt` |
| B4–B5 | remaining 7500/7200/0, statuses PARTIAL/OVERDUE/PAID, deductions 24500→24200→17000; view inserts 15000/14000, 102: 8000→7000→6000; error codes -20020…-20026 | `outputs/04_yassin/B4_B5_compile.txt`, `B4_loan_payment_tests.txt`, `B5_view_tests.txt` |
| B6–B7 | 10 audit triggers ENABLED, JSON keys uppercase, transactional audit; B7 returns 1 row (ACCOUNT 102, 8000→23000, +15000) | `outputs/05_amjad/B6_*.txt`, `B7_query.txt` |
| B8 | cardinalities; default plan FULL SCAN Cost 3; hinted plan BITMAP CONVERSION Cost 5; count 4; demo index dropped | `outputs/02_muhammad/B8_*.txt` |
| B9 | before: INDEX SKIP SCAN on `IX_LP_OVERDUE_COVER` (Cost 3); after: RANGE SCAN `IX_LOAN_PAYMENT_CUST_DATE` (Cost 2), no SORT | `outputs/05_amjad/B9_*.txt` |
| B10 | 3 rows (165 / 50 / 25); before FULL SCAN Cost 11; after INDEX RANGE SCAN covering index, Cost 9, no table access on `LOAN_PAYMENT` | `outputs/04_yassin/B10_*.txt` |
| B11 | naive deadlock `ORA-00060` + trace excerpt; fixed 101=24800, 102=8200 | `outputs/03_alaa/B11_*.txt` |
| A2 / A3 | control files at MOUNT (2 files, 43 sections, ORA-12514 then OPEN); memory figures | `outputs/05_amjad/A2_controlfile_mount.txt`, `A3_*.txt` |

---

## 7. Gotchas learned in the project (keep these in mind)

1. **Host port 1521 is taken** on this laptop by the native Oracle XE listener (`OracleXETNSListener`).
   The container is published on host **1522** (`-p 1522:1521`); inside the container nothing changes.
2. **`CREATE TABLESPACE` defaults to BIGFILE** in Oracle Database Free 23ai (verified on 23.9), which
   rejects multiple datafiles (`ORA-32774`). A1 uses `CREATE SMALLFILE TABLESPACE homeworkts ...`.
3. **Identity columns need `CREATE SEQUENCE`**; Part 2 PL/SQL objects need `CREATE PROCEDURE`,
   `CREATE TRIGGER`, `CREATE VIEW`. The user gets 3 privileges at A6 and 3 more via
   `01b_part2_grants.sql` — no other privilege, role or grant beyond A7/A9.
4. **9 identity columns, not 10** — `CUSTOMER_ACCOUNT` has the composite PK
   (`Customer_ID`, `Account_ID`).
5. **`CREATE INDEX` is not an Oracle system privilege** (`ORA-00990`); schema owners index their own
   tables, and for another schema only `CREATE ANY INDEX` would exist (not granted). `HOMEWORK_ROLE`
   = `CREATE SESSION` + DML on `homework_other.branch_targets`.
6. **CDB-root scripts:** `05_redo_log.sql` (`ALTER SYSTEM SWITCH LOGFILE` → `ORA-65040` inside a PDB)
   and `14_controlfile_check.sql` (SHUTDOWN/STARTUP MOUNT + `CONNECT / AS SYSDBA`) must run via
   `docker exec -i oracle-bank sqlplus -S / as sysdba ...`; `15_memory_components.sql` too.
7. **Data Pump and the profile:** `expdp` as `HOMEWORKU` fails with `ORA-02391` (profile allows 2
   sessions, Data Pump opens 3). Run it as `SYSTEM` with `SCHEMAS=HOMEWORKU`; the log still covers the
   whole schema, including Part 2 objects.
8. **RMAN binary** is not in the `-slim` image; the script is ready for a full 23.9 image/native Oracle.
9. **`test_schema.sql` needs the empty schema** (run right after `02_schema.sql`); its fixtures reuse
   IDs 1 / 101 / 102 and would collide with seed data. Its identity check expects the 9 schema
   identity columns (run before `AUDIT_LOG` exists).
10. **Never re-run `03_seed_data.sql` after phase 4**: with `TRG_LOAN_PAYMENT_BI` installed the 12 seed
    loan-payment inserts would be deducted from accounts, and the audit triggers would log seed rows.
    To reseed, re-run from phase 2.
11. **`12_audit_tests.sql` commits the B7 transfer** (101=10000, 102=23000) and expects clean seed
    balances at start; it is not re-runnable without a reset. `11_risk_report.sql` and
    `13_daily_query_tuning.sql` drop their index first, so their BEFORE plans stay honest on re-run.
12. **SQL*Plus:** a line ending in `-` continues on the next line (never end `PROMPT` lines with `-`);
    scripts are ASCII-only and start with `SET SERVEROUTPUT ON SIZE UNLIMITED` + `SET DEFINE OFF`.
    `01_environment.sql` and `06_backup_precheck.sql` temporarily use `SET DEFINE ^` for `^data_dir` /
    `^backup_dir` and switch `SET DEFINE OFF` again at the end.
13. **Datafile directory** inside the image: `/opt/oracle/oradata/FREE/FREEPDB1`.
