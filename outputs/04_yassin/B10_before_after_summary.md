# B10 — before / after plan summary

Captured on clean seed (12 `LOAN_PAYMENT` rows) on 2026-12-26, Oracle Database 23ai Free.

| Item | Before `IX_LP_OVERDUE_COVER` | After `IX_LP_OVERDUE_COVER` |
|---|---|---|
| Operation on `LOAN_PAYMENT` | `TABLE ACCESS FULL` | `INDEX RANGE SCAN` on `IX_LP_OVERDUE_COVER` |
| Table access on `LOAN_PAYMENT` | yes | none (covering) |
| Statement Cost | 11 | 9 |
| Bytes | 256 | 256 |
| Optimizer choice | full scan | covering index **without** a hint |
| Runtime `DISPLAY_CURSOR` | not captured: `HOMEWORKU` has no `SELECT` on `V$SESSION` | same |

Query result on clean seed: 3 rows — Loan 3 / 165.00, Loan 4 / 50.00, Loan 1 / 25.00.
SQL*Plus displayed the dates as `10-JUL-25`, `20-NOV-25`, `15-MAY-25` (session NLS format).
