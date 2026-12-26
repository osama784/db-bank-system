# Handoff — Muhammad (Step 2) — Gate G2 PASSED (with documented slim-image note for RMAN)

**Status:** Executed and verified live on **Oracle Database 23ai Free (Release 23.0.0.0.0, SQL*Plus 23.9.0.25.07)** on **2026-12-26**. Step 3 (**Alaa**) can start.

---

## 1. Execution environment

- Container: `oracle-bank` (`gvenzl/oracle-free:23.9-slim`, image ID `945400df5e3f`, 2.52 GB) on Ubuntu Server 26.04.1 LTS VM (`192.168.63.129`, disk expanded to `18G`, swap `2.0Gi`).
- PDB / Service: `FREEPDB1` (`READ WRITE`, saved state), `LOG_MODE = ARCHIVELOG`.
- Osama's Phase 1 (`01_environment.sql`) and Phase 2 (`02_schema.sql`) ran cleanly first (10 tables, 67 columns, 77 comments).
- `SYS_PASSWORD` was set locally on the container only and is **never** committed to git.

## 2. Files added / updated

- `sql/02_muhammad/03_seed_data.sql` (`homeworku`) — exact §6.6 contract + rule **D15**
- `sql/02_muhammad/04_role_and_grants.sql` (`SYSDBA` on PDB) — `HOMEWORK_OTHER` in `USERS`, `HOMEWORK_ROLE`, `EXECUTE ON SYS.DBMS_LOCK` to `HOMEWORKU`
- `sql/02_muhammad/04_role_tests.sql` (`homeworku`) — 4 positive + 4 negative proof tests
- `sql/02_muhammad/05_redo_log.sql` (`SYSDBA` on **CDB root**) — redo status before/after switch + `V$ARCHIVED_LOG` + `V$LOG_HISTORY`
- `sql/02_muhammad/06_backup_precheck.sql` (`SYSDBA` on PDB) — `ARCHIVELOG`, segments in `HOMEWORKTS`, `HOMEWORK_BACKUP_DIR` + grants
- `sql/02_muhammad/06_datapump_export.cmd` (Windows host / `SYSTEM`) — Data Pump `expdp SCHEMAS=HOMEWORKU` with `LOGFILE`
- `sql/02_muhammad/06_rman_backup.rman` (`RMAN`) — physical backup script (ready for full image / native Oracle)
- `sql/02_muhammad/07_bitmap_demo.sql` (`homeworku`) — cardinalities + temporary bitmap index demo (dropped cleanly)
- `sql/02_muhammad/render_outputs.py` — renders `.txt`/`.log` into `.png` figures
- `outputs/02_muhammad/` — 10 real captured `.txt`/`.log` files + matching `.png` figures
- `report-sections/02_muhammad.md` — final Arabic report draft with real verified results
- `handoff/02-muhammad-DONE.md` — this file (replaces `02-muhammad-READY-FOR-RUN.md`)

## 3. Verified live results (real Oracle 23ai outputs)

- **Seed data (`seed_verification.txt`):**
  - Counts: `BRANCH 3, EMPLOYEE 5, CUSTOMER 6, EXTERNAL_CUSTOMER 3, ACCOUNT 11, CUSTOMER_ACCOUNT 13, CARD 6, LOAN 5, LOAN_PAYMENT 12, TRANSACTION 15`.
  - Ownership shares: every account sums to `1.00`.
  - **D15:** customers without an account → `no rows selected`.
  - Balances: `101=25000`, `102=8000`, `111=5000`, total `108200`.
  - **B1 reference:** `C1=23000, C2=-2600, C3=23500, C4=17700, C5=7600, C6=5000`.
  - **B10 reference:** Loan 3 (`3 / 165 / 2025-07-10`), Loan 4 (`2 / 50 / 2025-11-20`), Loan 1 (`1 / 25 / 2025-05-15`).
  - All seeded IDs `< 1000`.
- **A7 (`A7_role_grants_setup.txt`, `A7_role_positive_tests.txt`, `A7_role_negative_tests.txt`):**
  - `HOMEWORK_OTHER` in `USERS` (4 segments); `HOMEWORKU` in `HOMEWORKTS` (0 segments outside `HOMEWORKTS`).
  - `HOMEWORKU` direct system privileges: `CREATE SEQUENCE`, `CREATE SESSION`, `CREATE TABLE` (3 rows).
  - `HOMEWORK_ROLE`: `CREATE SESSION` + `SELECT/INSERT/UPDATE/DELETE` on `HOMEWORK_OTHER.BRANCH_TARGETS`; `DEFAULT_ROLE = YES`.
  - Direct grant: `EXECUTE ON SYS.DBMS_LOCK` to `HOMEWORKU` (`SYS.DBMS_LOCK.SLEEP(0.1)` PASS).
  - Positive tests: 4/4 PASS (including `CREATE INDEX` on own `ACCOUNT` table + drop).
  - Negative tests: `secret_table` → `ORA-00942`; `ALTER TABLE` → `ORA-01031`; cross-schema `CREATE INDEX` → `ORA-41900`; `SET ROLE NONE` → `ORA-00942`; `SET ROLE HOMEWORK_ROLE` → 3 rows.
- **A8 (`A8_redo_before_after.txt`):**
  - Ran on CDB root: Group 2 `CURRENT` (`SEQ 18`) → `ALTER SYSTEM CHECKPOINT; ALTER SYSTEM SWITCH LOGFILE;` → Group 1 `CURRENT` (`SEQ 19`).
  - Archived logs verified in `V$ARCHIVED_LOG` (sequences `13..17`) and `V$LOG_HISTORY` (`14..18`).
- **A9 (`A9_log_mode.txt`, `A9_segments_by_tablespace.txt`, `A9_datapump_export.log`):**
  - `LOG_MODE = ARCHIVELOG`, `FREEPDB1 READ WRITE`.
  - All `HOMEWORKU` segments in `HOMEWORKTS` only (`10` tables = `0.63 MB`, `14` indexes = `0.88 MB`, `0` outside).
  - `HOMEWORK_BACKUP_DIR` = `/opt/oracle/backup/homeworku` (`READ, WRITE` granted to `HOMEWORKU`).
  - Data Pump (`expdp` as `SYSTEM`, `SCHEMAS=HOMEWORKU`): `Job "SYSTEM"."SYS_EXPORT_SCHEMA_01" successfully completed` (`homeworku_01.dmp` = `1.5 MB`, outside git).
  - Leftover `HOMEWORKU.SYS_EXPORT_SCHEMA_01` table from the first `expdp` attempt (failed with `ORA-02391`) was dropped cleanly (`DROP TABLE ... PURGE`); `USER_TABLES` count verified = `10`.
- **B8 (`B8_cardinalities.txt`, `B8_bitmap_demo_plan.txt`):**
  - Exact cardinalities captured for all 7 low-cardinality candidates + 4 non-candidates.
  - Default plan: `TABLE ACCESS FULL` (`Cost = 3`); hinted plan: `BITMAP INDEX SINGLE VALUE | BIX_TXN_TYPE_DEMO` → `BITMAP CONVERSION TO ROWIDS` → `TABLE ACCESS BY INDEX ROWID BATCHED` (`Cost = 5`).
  - Demo query returned `4`; temporary index dropped (`REMAINING_DEMO_INDEXES = 0`).

## 4. Real-world Oracle 23ai findings & caveats (important for report / G6)

1. **`CREATE INDEX` is NOT a valid system privilege (`ORA-00990`).** Schema owners can already index their own tables without a system privilege; only `CREATE ANY INDEX` exists (intentionally NOT granted). Fixed in `04_role_and_grants.sql`.
2. **Cross-schema index error in 23ai is `ORA-41900`**, not `ORA-01031`. Documented in `04_role_tests.sql`.
3. **`ALTER SYSTEM SWITCH LOGFILE` inside a PDB raises `ORA-65040`.** `05_redo_log.sql` must run connected to the **CDB root** (`/ as sysdba`). Also fixed `V$LOG_HISTORY` query (`FIRST_CHANGE#`, `NEXT_CHANGE#` instead of `NEXT_TIME`).
4. **`expdp` as `HOMEWORKU` raises `ORA-02391: exceeded simultaneous SESSIONS_PER_USER limit`** because `HOMEWORKPF` sets `SESSIONS_PER_USER = 2` (A5) while Data Pump spawns 3 sessions (client + `DM00` + `DW00`). Fix: run `expdp` as **`SYSTEM`** exporting `SCHEMAS=HOMEWORKU` (keeps `HOMEWORKPF` intact). Updated in `06_datapump_export.cmd`.
5. **RMAN binary is omitted in `gvenzl/oracle-free:23.9-slim`.** `$ORACLE_HOME/bin/rman` does not exist in the `-slim` image. `06_rman_backup.rman` is ready and should be executed on the full `gvenzl/oracle-free:23.9` image or a native Oracle install (e.g. during G6 final rebuild).
6. **Minor artifact in `A9_datapump_export.log`:** line 24 shows `HOMEWORKU.SYS_EXPORT_SCHEMA_01` (from the failed first `expdp` attempt) was exported before we dropped it. Re-running `expdp` at G6 (required anyway to capture Steps 3–5 PL/SQL objects) will produce a completely spotless log.

## 5. What Alaa (Step 3) must know

- Seed state is live and verified on `oracle-bank` (`C1=23000, C2=-2600, C3=23500, C4=17700, C5=7600, C6=5000`; `101=25000, 102=8000`; `USER_TABLES = 10`).
- `EXECUTE ON SYS.DBMS_LOCK` is granted directly to `HOMEWORKU` (verified PASS) — ready for your B11 deadlock sleep demo.
- Do not modify seed balances permanently outside savepoints/rollback if later tests depend on them; follow `sql/00_INSTALL_RUNBOOK.md` order.
- Note for Osama (G6): refresh `00_INSTALL_RUNBOOK.md` with the CDB-root note for `05_redo_log.sql`, the `SYSTEM` connection for `expdp`, and running `06_rman_backup.rman` on a full Oracle image/install.
