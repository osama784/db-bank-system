# Handoff — Yassin (Step 4) — Gate G4 PASSED

**Status:** G4 passed on 2026-12-26 on Oracle Database 23ai Free (`oracle-bank` / `FREEPDB1`). Step 5 (**Amjad**) can start.

---

## 1. What was implemented

| Task | Object | File |
|---|---|---|
| B4 | `TRG_LOAN_PAYMENT_BI` | `sql/04_yassin/10_loans_plsql.sql` |
| B5 | `V_CUSTOMER_LOAN_PAYMENTS` + `TRG_V_CLP_INS` | same |
| B4/B5 tests | positive + negative, rolled back | `sql/04_yassin/10_loans_tests.sql` |
| B10 | risk query + `IX_LP_OVERDUE_COVER` | `sql/04_yassin/11_risk_report.sql` |
| Report | Arabic draft with live results | `report-sections/04_yassin.md` |

No `COMMIT` / `ROLLBACK` inside the triggers. B4 is the only calculation/deduction engine (D5). Error codes: `-20020` … `-20026`.

---

## 2. Live results (clean seed)

**Compile:** `TRG_LOAN_PAYMENT_BI`, `V_CUSTOMER_LOAN_PAYMENTS`, `TRG_V_CLP_INS` all `VALID`. `USER_ERRORS` empty. → `outputs/04_yassin/B4_B5_compile.txt`

**B4** (`B4_loan_payment_tests.txt`):
- 500 on loan 1: remaining `7500`, `PARTIAL`, account 101 `25000 → 24500`.
- 300 + late fee 15: remaining `7200`, `OVERDUE`, fee recorded, account 101 `24200`. Only `Payment_Amount` is deducted.
- 7200 final: remaining `0`, `PAID`, account 101 `17000`.
- Rejections: `-20020` (pending loan 5 and missing loan 999), `-20021`, `-20022`, `-20023`, `-20024`, `-20025`, `-20026`. Failed statements left row counts and balances unchanged.
- Account-ownership rejection was executed while loan 1 still had outstanding `7200`, so the overpayment check did not hide `-20022`.

**B5** (`B5_view_tests.txt`):
- View insert 1000 on loan 3: remaining `15000`, `PARTIAL`, account 102 `8000 → 7000`.
- Second view insert 1000: remaining `14000`, `PARTIAL`, account 102 `6000`.
- View failures propagated B4 codes `-20021`, `-20022`, `-20024`.
- Loan 5 had 0 view rows (inner join).

**B10** (captured **before** tests and **before** any extra `LOAN_PAYMENT` index):
- Query returned the 3 expected rows: Loan 3 / 165.00, Loan 4 / 50.00, Loan 1 / 25.00. Dates displayed as `10-JUL-25` etc.
- Before plan: `TABLE ACCESS FULL` on `LOAN_PAYMENT`, statement Cost 11. → `B10_explain_before.txt`
- Index: `IX_LP_OVERDUE_COVER (Late_Fee, Loan_ID, Customer_ID, Payment_Date)` + `GATHER_TABLE_STATS`. → `B10_index_created.txt`
- After plan: optimizer chose `INDEX RANGE SCAN` on `IX_LP_OVERDUE_COVER` **without a hint**, no `TABLE ACCESS` on `LOAN_PAYMENT`, Cost 9. → `B10_explain_after.txt`
- `DISPLAY_CURSOR` runtime stats were not available: `HOMEWORKU` has no `SELECT` on `V$SESSION`.

---

## 3. Extra privilege used

```sql
GRANT CREATE VIEW TO homeworku;
```

`CREATE PROCEDURE` / `CREATE TRIGGER` were already granted in Step 3.

---

## 4. How to re-run

```powershell
docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1" "@/work/sql/04_yassin/10_loans_plsql.sql"
docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1" "@/work/sql/04_yassin/11_risk_report.sql"
docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1" "@/work/sql/04_yassin/10_loans_tests.sql"
python sql/04_yassin/render_outputs.py
```

Run `11_risk_report.sql` on clean seed **before** loan tests and **before** Amjad's B9 index. The script drops `IX_LP_OVERDUE_COVER` first if it already exists, so the BEFORE plan stays honest.

---

## 5. Data state left for Amjad

`10_loans_tests.sql` ended with `ROLLBACK`. After that run the seed was restored: 12 payments, 101=`25000`, 102=`8000`. `IX_LP_OVERDUE_COVER` remains installed.

Amjad later committed the B7 transfer; see `handoff/05-amjad-DONE.md` for the final balances.

---

## 6. What Amjad must know

- B7 demo must transfer **15,000 from 101 to 102** to create the single `> 10,000` balance increase.
- B9 baseline runs **after** `IX_LP_OVERDUE_COVER`. Leading `Late_Fee` does not serve `Customer_ID` lookups the way `(Customer_ID, Payment_Date DESC, Payment_ID DESC)` does. On this live DB the B9 BEFORE plan used `INDEX SKIP SCAN` on the covering index, not a full scan — report the plan the optimizer actually chose.
- Audit triggers must be installed **after** seed (D11). Seed reload after audit exists will write audit rows unless the triggers are disabled or the rebuild order is followed.
- `TRG_AUDIT_LOAN_PAYMENT` fires AFTER `TRG_LOAN_PAYMENT_BI`, so it records the computed remaining/status.
