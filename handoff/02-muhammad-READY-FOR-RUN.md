# Handoff — Muhammad (Step 2) — Scripts Ready (Pending Live Oracle Run for G2)

**Status:** All scripts, Arabic report section, and offline static/contract validation are **complete (585/585 checks passed)**.
**Gate G2 is NOT yet closed** because Docker / Oracle (`oracle-bank`) is not installed on this machine, so live SQL*Plus / Data Pump / RMAN outputs could not be captured here. Do **not** fabricate outputs (`00-PROJECT-OVERVIEW.md` §6.9). Run the exact commands below on the laptop hosting `oracle-bank`, verify every output file, commit the outputs, and rename/update this note to `02-muhammad-DONE.md`.

---

## 1. Files added in Step 2

| File | Run as | Purpose |
|---|---|---|
| `sql/02_muhammad/03_seed_data.sql` | `homeworku` | Exact §6.6 seed data + D15 + `COMMIT` + `DBMS_STATS` + verification block |
| `sql/02_muhammad/04_role_and_grants.sql` | `SYSDBA` (PDB) | `HOMEWORK_OTHER` in `USERS`, 2 helper tables, `HOMEWORK_ROLE`, `DBMS_LOCK` grant, dictionary checks |
| `sql/02_muhammad/04_role_tests.sql` | `homeworku` | 4 positive + 4 negative least-privilege proof tests (`WHENEVER SQLERROR CONTINUE`) |
| `sql/02_muhammad/05_redo_log.sql` | `SYSDBA` | `V$LOGFILE` / `V$LOG` before & after `ALTER SYSTEM SWITCH LOGFILE`, `V$ARCHIVED_LOG`, `V$LOG_HISTORY` |
| `sql/02_muhammad/06_backup_precheck.sql` | `SYSDBA` (PDB) | `log_mode`, `HOMEWORKU` segments in `HOMEWORKTS` check, `HOMEWORK_BACKUP_DIR` + grants |
| `sql/02_muhammad/06_datapump_export.cmd` | Windows host | `expdp SCHEMAS=HOMEWORKU` inside container with `LOGFILE` and `REUSE_DUMPFILES=YES` |
| `sql/02_muhammad/06_rman_backup.rman` | `RMAN` (PDB) | `CONFIGURE CONTROLFILE AUTOBACKUP ON`, compressed backup of `TABLESPACE HOMEWORKTS`, `LIST`, `REPORT SCHEMA` |
| `sql/02_muhammad/07_bitmap_demo.sql` | `homeworku` | Cardinalities + temporary `BIX_TXN_TYPE_DEMO` EXPLAIN PLAN (dropped cleanly at end) |
| `sql/02_muhammad/render_outputs.py` | Windows host | Converts `outputs/02_muhammad/*.txt` and `*.log` into readable `.png` images |
| `report-sections/02_muhammad.md` | — | Arabic report-ready draft covering Seed, A7, A8, A9, B8 |
| `handoff/02-muhammad-READY-FOR-RUN.md` | — | This file |

## 2. Offline verification performed (2026-12-26)

Ran a Python validator against all scripts in `sql/02_muhammad/` (**585 passed, 0 failed**):
- All 6 `.sql` files are pure English ASCII (D9), include `SET SERVEROUTPUT ON SIZE UNLIMITED`, `SET DEFINE OFF`, and `SPOOL OFF`, with no `PROMPT` lines ending in `-`.
- `06_rman_backup.rman` uses `#` comments (not `--`, which breaks RMAN parsing).
- `06_datapump_export.cmd` specifies `SCHEMAS=HOMEWORKU`, `DIRECTORY=HOMEWORK_BACKUP_DIR`, and `LOGFILE=`.
- `04_role_and_grants.sql` puts `HOMEWORK_OTHER` in `USERS` (NOT `homeworkts`) and grants `EXECUTE ON SYS.DBMS_LOCK TO homeworku`.
- `07_bitmap_demo.sql` drops `BIX_TXN_TYPE_DEMO` at the end.
- `03_seed_data.sql` satisfies every contract rule:
  - Row counts: BRANCH 3, EMPLOYEE 5, CUSTOMER 6, EXTERNAL_CUSTOMER 3, ACCOUNT 11, CUSTOMER_ACCOUNT 13, CARD 6, LOAN 5, LOAN_PAYMENT 12, TRANSACTION 15.
  - All PKs unique and `< 1000`; all FKs valid; all `UNIQUE` and `CHECK` constraints satisfied (`CK_TXN_ACCOUNTS`, `CK_CARD_NUMBER`, `CK_CARD_CVV`, etc.).
  - Every account ownership share sums to `1.00`.
  - **D15:** every customer (`1..6`) owns at least 1 account (customer 6 owns account 111 = `5,000.00`).
  - Exact `Remaining_Balance` chain (D2) and `Payment_Status` (D4); Loan 5 (`PENDING`) has 0 payments.
  - **B1 reference:** C1 `23,000.00`, C2 `-2,600.00`, C3 `23,500.00`, C4 `17,700.00`, C5 `7,600.00`, C6 `5,000.00` (assets `108,200.00` - debt `34,000.00` = `74,200.00`).
  - **B10 reference:** (2, Sara Haddad, L3, 20000, 3, 165.00, 2025-07-10), (3, Omar Nasser, L4, 9000, 2, 50.00, 2025-11-20), (1, Ahmed Khalil, L1, 12000, 1, 25.00, 2025-05-15).
  - Card payments match each card's account (cards 1, 2, 3, 6); external outgoing (102 -> ECustomer 1) and incoming (109 <- ECustomer 3); ATM & employee rows; `15,000.00` DEPOSIT into 105; dates within `2026-09-01..2026-10-18`.

## 3. Exact commands to execute on the Oracle Docker host (to close G2)

Run from the repo root in PowerShell (replace `<SYS_PASSWORD>` with the value in `LOCAL-ACCESS.md`):

```powershell
# Ensure output folder exists
mkdir -Force outputs\02_muhammad | Out-Null

# 1) Seed data (homeworku) -> outputs/02_muhammad/seed_verification.txt
docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1" "@/work/sql/02_muhammad/03_seed_data.sql"

# 2) A7 role & grants (SYSDBA on FREEPDB1) -> A7_role_grants_setup.txt
docker exec -i oracle-bank sqlplus -S "sys/<SYS_PASSWORD>@//localhost:1521/FREEPDB1" as sysdba "@/work/sql/02_muhammad/04_role_and_grants.sql"

# 3) A7 role proof tests (homeworku) -> A7_role_positive_tests.txt, A7_role_negative_tests.txt
docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1" "@/work/sql/02_muhammad/04_role_tests.sql"

# 4) A8 redo log switch (SYSDBA) -> A8_redo_before_after.txt
docker exec -i oracle-bank sqlplus -S "sys/<SYS_PASSWORD>@//localhost:1521/FREEPDB1" as sysdba "@/work/sql/02_muhammad/05_redo_log.sql"

# 5) A9 precheck (SYSDBA on FREEPDB1) -> A9_log_mode.txt, A9_segments_by_tablespace.txt
docker exec -u oracle oracle-bank mkdir -p /opt/oracle/backup/homeworku
docker exec -i oracle-bank sqlplus -S "sys/<SYS_PASSWORD>@//localhost:1521/FREEPDB1" as sysdba "@/work/sql/02_muhammad/06_backup_precheck.sql"

# 6) A9 Data Pump export -> outputs/02_muhammad/A9_datapump_export.log
.\sql\02_muhammad\06_datapump_export.cmd

# 7) A9 RMAN physical backup (connected to PDB FREEPDB1) -> outputs/02_muhammad/A9_rman_backup.log
#    Note: if CONFIGURE CONTROLFILE AUTOBACKUP ON fails on PDB, run it once on CDB root first:
#    "CONFIGURE CONTROLFILE AUTOBACKUP ON;" | docker exec -i oracle-bank rman target /
docker exec -i oracle-bank rman target "sys/<SYS_PASSWORD>@//localhost:1521/FREEPDB1" cmdfile=/work/sql/02_muhammad/06_rman_backup.rman log=/work/outputs/02_muhammad/A9_rman_backup.log

# 8) B8 cardinalities & temporary bitmap demo (homeworku) -> B8_cardinalities.txt, B8_bitmap_demo_plan.txt
docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1" "@/work/sql/02_muhammad/07_bitmap_demo.sql"

# 9) Render PNG figures from the real captured outputs
python sql/02_muhammad/render_outputs.py
```

## 4. Known issues / notes for the team

1. **`HOMEWORKU` has 3 direct system privileges**, not 2 (`CREATE SESSION`, `CREATE TABLE`, `CREATE SEQUENCE` — documented by Osama in G1).
2. **Typo in `02-Muhammad.md` line 85:** it mentions "with quota on homeworkts" for `homework_other`, contradicting line 80 and `00-PROJECT-OVERVIEW.md` §6.7. Our script correctly puts `HOMEWORK_OTHER` in **`USERS`** (`QUOTA 10M ON users`) so `HOMEWORKTS` contains only `HOMEWORKU` segments.
3. **A9 RMAN PDB note:** `CONFIGURE CONTROLFILE AUTOBACKUP ON;` is CDB-level; if RMAN rejects it when connected to `FREEPDB1`, run that one line connected to the CDB root (`rman target /`).
4. **Environment note:** Docker / Oracle is not installed on the current machine (`e:\db project`). Also `LOCAL-ACCESS.md` is not present in the local handoff folder.
5. **For Alaa (Step 3):** Do not alter seed balances/payments; run G3 tests on the clean seed state verified above. Re-run `06_datapump_export.cmd` and `06_rman_backup.rman` again at G6 so final backups include Steps 3–5 PL/SQL objects.
