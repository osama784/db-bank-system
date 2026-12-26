# Handoff — Amjad (Step 5) — Gate G5 PASSED

**Status:** G5 passed on 2026-12-26 on Oracle Database 23ai Free (`oracle-bank` / `FREEPDB1`). Osama can start G6 (final rebuild + Arabic report).

---

## 1. What was implemented

| Task | What | File |
|---|---|---|
| A2 | Control-file inspection at MOUNT | `sql/05_amjad/14_controlfile_check.sql` |
| A3 | SGA / PGA allocated sizes | `sql/05_amjad/15_memory_components.sql` |
| B6 | `AUDIT_LOG` + 10 `TRG_AUDIT_*` triggers | `sql/05_amjad/12_audit_log.sql` |
| B6/B7 tests | ACCOUNT demo, business-flow coverage, `> 10000` query | `sql/05_amjad/12_audit_tests.sql` |
| B9 | daily customer loan-payments tuning | `sql/05_amjad/13_daily_query_tuning.sql` |
| Report | Arabic draft with live results | `report-sections/05_amjad.md` |

No `COMMIT` inside audit triggers. JSON keys are uppercase column names.

---

## 2. Database health after A2

A2 bounced the instance: `SHUTDOWN IMMEDIATE` → `STARTUP MOUNT` → control-file queries → normal-user connect failed with `ORA-12514` → `ALTER DATABASE OPEN` → `ALTER PLUGGABLE DATABASE ALL OPEN`.

Final check: CDB `FREE` = `READ WRITE`, PDB `FREEPDB1` = `READ WRITE`. The database was **not** left in MOUNT.

Control files: `/opt/oracle/oradata/FREE/control01.ctl` and `control02.ctl`, status blank/normal.

---

## 3. Audit triggers and `AUDIT_LOG`

All 10 triggers compiled and are `ENABLED`:

`TRG_AUDIT_BRANCH`, `TRG_AUDIT_EMPLOYEE`, `TRG_AUDIT_CUSTOMER`, `TRG_AUDIT_ACCOUNT`, `TRG_AUDIT_CUSTOMER_ACCOUNT`, `TRG_AUDIT_CARD`, `TRG_AUDIT_LOAN`, `TRG_AUDIT_LOAN_PAYMENT`, `TRG_AUDIT_TRANSACTION`, `TRG_AUDIT_EXTERNAL_CUSTOMER`.

**Committed `AUDIT_LOG` rows left in the DB: 6**
- 3 from the ACCOUNT demo (`INSERT`/`UPDATE`/`DELETE` of generated account 1000 / number `901`)
- 3 from the committed B7 transfer (ACCOUNT update 101, ACCOUNT update 102, TRANSACTION insert)

Business-flow demo rows (transfer 100 + view payment 500) were rolled back, so they left no audit rows.

**Version note:** PL/SQL assignment `JSON_OBJECT(... RETURNING CLOB)` raised `PLS-00684` on this 23.9 build. Triggers use `SELECT JSON_OBJECT(... NULL ON NULL RETURNING CLOB) INTO ... FROM dual`.

---

## 4. B7 result

Demo committed:

```sql
P_TRANSFER_FUNDS(101, 102, 15000, 'B7 demo - large transfer');
COMMIT;
```

Balances at that moment, starting from untouched seed: 101 `25000 → 10000`, 102 `8000 → 23000`.

B7 query returned **exactly 1 row**: Account 102, old 8000, new 23000, increase 15000, `DB_User=HOMEWORKU`, `Audit_ID=10`.

---

## 5. B9 index and plans

Index:

```sql
CREATE INDEX IX_LOAN_PAYMENT_CUST_DATE
  ON LOAN_PAYMENT (Customer_ID, Payment_Date DESC, Payment_ID DESC);
```

- BEFORE (`B9_explain_before.txt`): optimizer used `INDEX SKIP SCAN` on Yassin's `IX_LP_OVERDUE_COVER` + `TABLE ACCESS BY INDEX ROWID BATCHED` + `SORT ORDER BY`, Cost 3. It did **not** choose `TABLE ACCESS FULL` on this live DB.
- AFTER (`B9_explain_after.txt`): optimizer chose `INDEX RANGE SCAN` on `IX_LOAN_PAYMENT_CUST_DATE` **without a hint**, and `SORT ORDER BY` disappeared, Cost 2.
- Query output: customer 1 → 6 payments, customer 2 → 4 payments.

---

## 6. A3 snapshot

Instance memory (CDB `CON_ID=0`): SGA Target 1536 MB, buffer cache 832 MB (`V$SGAINFO` Buffer Cache Size 912), shared pool 448, java pool 128, large pool 16, PGA target 512. `memory_target=0`. This 23ai `V$SGA` uses `VALUE`, not `BYTES`. `V$PGASTAT` has `total freeable PGA memory`, not `free PGA memory left`.

---

## 7. How to re-run

```powershell
docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1" "@/work/sql/05_amjad/12_audit_log.sql"
docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1" "@/work/sql/05_amjad/12_audit_tests.sql"
docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1" "@/work/sql/05_amjad/13_daily_query_tuning.sql"
docker exec -i oracle-bank sqlplus -S / as sysdba "@/work/sql/05_amjad/15_memory_components.sql"
docker exec -i oracle-bank sqlplus -S / as sysdba "@/work/sql/05_amjad/14_controlfile_check.sql"
python sql/05_amjad/render_outputs.py
```

A2 bounces the instance — nobody else connected. B7 needs clean balances 101=`25000`, 102=`8000` if the expected 8000→23000 row is required again.

---

## 8. What Osama must know for G6

- Final backup re-run (Data Pump + RMAN, with Muhammad), then report assembly.
- Current live balances are **not** seed: 101=`10000`, 102=`23000` because B7 was committed. Reload seed (and follow rebuild order) before any "seed-state" capture.
- Audit triggers will fire on seed reload DELETEs/INSERTs if they stay enabled. Clean rebuild should install audit **after** seed (D11).
- `homeworku` still cannot read `V$SESSION`; B10 runtime cursor stats were not captured.
- Muhammad's RMAN note from G2 still applies if the slim image lacks full RMAN tooling.
