# Handoff — Alaa (Step 3) — Gate G3 PASSED

**Status:** G3 passed on 2026-12-26 on Oracle Database 23ai Free (`oracle-bank` / `FREEPDB1`). Step 4 (**Yassin**) can start.

---

## 1. What was implemented

| Task | Object | File |
|---|---|---|
| B1 | `F_CUSTOMER_NET_BALANCE` | `sql/03_alaa/08_accounts_plsql.sql` |
| B2 | `P_TRANSFER_FUNDS` (ascending `Account_ID` lock order) | same |
| B3 | `P_CARD_PAYMENT` | same |
| B3 extra | `TRG_TXN_CARD_CHECK` | same |
| B1–B3 tests | positive + negative, rolled back | `sql/03_alaa/08_accounts_tests.sql` |
| B11 | demo-only `P_TRANSFER_NAIVE_DEMO` + two-session runbook | `sql/03_alaa/09_deadlock_demo.sql` |
| Report | Arabic draft with live results | `report-sections/03_alaa.md` |

No `COMMIT` / `ROLLBACK` inside the production PL/SQL units. Error codes: `-20001`, `-20010` … `-20019`.

---

## 2. Live results (clean seed)

**Compile:** `F_CUSTOMER_NET_BALANCE`, `P_TRANSFER_FUNDS`, `P_CARD_PAYMENT`, `TRG_TXN_CARD_CHECK` all `VALID`. `USER_ERRORS` empty. → `outputs/03_alaa/B0_compile.txt`

**B1** (`B1_net_balance.txt`): 23000.00 / -2600.00 / 23500.00 / 17700.00 / 7600.00 / 5000.00. Missing customer → `ORA-20001`.

**B2** (`B2_transfer_tests.txt`):
- Positive 500 from 101 to 102: 101 `25000 → 24500`, 102 `8000 → 8500`, new `TRANSFER` row. Rolled back.
- Negatives: `-20010` (0 / -50 / NULL), `-20011`, `-20012`, `-20014`, `-20013`. Balances and txn count unchanged (15).
- Direct `UPDATE ... Balance = -1` → `ORA-02290 CK_ACCOUNT_BALANCE`.

**B3** (`B3_card_tests.txt`), using Muhammad seed cards:
- Card 1 `4111222233334441` / CVV `123` / account 101 / payment 120: balance `25000 → 24880`, `WITHDRAWAL` with `Card_ID=1`. Rolled back.
- Negatives: `-20015` unknown, `-20016` bad CVV, `-20017` card 5 expired, `-20018` card 4 BLOCKED, `-20019` card/account mismatch, `-20013` insufficient, `-20010` amount 0. No leftover rows.

**B11**:
- Naive two-session demo: Session A `ORA-00060`; Session B completed. Trace graph in `FREE_ora_592.trc`. → `B11_deadlock_error.txt`, `B11_deadlock_trace.txt`
- Fixed `P_TRANSFER_FUNDS` two-session demo: both succeeded, final `101=24800`, `102=8200`. → `B11_fixed_transfer.txt`

---

## 3. Extra privilege used

A6 did not grant `CREATE PROCEDURE` / `CREATE TRIGGER`. They were granted once as SYSDBA on `FREEPDB1` before compiling Step 3 objects:

```sql
GRANT CREATE PROCEDURE, CREATE TRIGGER TO homeworku;
```

`EXECUTE ON SYS.DBMS_LOCK` from Muhammad was already present and worked.

---

## 4. How to re-run

```powershell
docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1" "@/work/sql/03_alaa/08_accounts_plsql.sql"
docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1" "@/work/sql/03_alaa/08_accounts_tests.sql"
docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1" "@/work/sql/03_alaa/09_deadlock_demo.sql"
python sql/03_alaa/render_outputs.py
```

B11 needs two `homeworku` sessions; follow the header of `09_deadlock_demo.sql`.

---

## 5. Data state left for Yassin

After the live run, `03_seed_data.sql` was reloaded. Seed state is restored: 101=`25000`, 102=`8000`, txn count 15, B1 reference values unchanged. Yassin can start B4/B10 from this seed.

`P_TRANSFER_NAIVE_DEMO` remains installed as a demo-only object. Do not use it as the real transfer.

---

## 6. What Yassin must know

- Start from the restored seed.
- `TRG_TXN_CARD_CHECK` fires only when `TRANSACTION.Card_ID` is not null.
- Do not commit Alaa test rows; the test script already rolls back.
- Card numbers are Muhammad's seed values, not the illustrative numbers in the assignment brief.
