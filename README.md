# System Management Bank — Databases 2 Practical Assignment (2026–2027)

**Damascus University** (جامعة دمشق) — Faculty of Information Technology Engineering (كلية الهندسة المعلوماتية) — Software Engineering & Information Systems Dept. (قسم هندسة البرمجيات ونظم المعلومات)
Course: Databases 2 — Practical Assignment (`وظيفة عملي قواعد المعطيات 2`)
Supervisor: المهندسة رنيم قطيط

An Oracle Database project implementing a bank management system: environment setup (tablespaces, profile, user, privileges, role, redo logs, backup), a relational schema of 10 tables, seed data, PL/SQL (function, procedures, triggers, composite view), a JSON audit trail, indexing & query tuning, and a concurrency/deadlock analysis.

## Team & division of work (equal packages, dependency-based order)

| Order | Member | Role | Owns |
|---|---|---|---|
| 1st (foundation) → last (report) | **Osama** | Foundation & Report Lead | A1, A4, A5, A6, A10 (environment + schema) + final Arabic report |
| 2nd | **Muhammad** | Data, Security, Backup & Index Design | Seed data, A7 (role & grants), A8 (redo log), A9 (Data Pump + RMAN backup), B8 (bitmap analysis) |
| 3rd | **Alaa** | Accounts, Transfers, Cards & Concurrency | B1 (net balance function), B2 (transfer procedure), B3 (card payment), B11 (deadlock) |
| 4th | **Yassin** | Loans, Payments & Risk Reporting | B4 (loan-payment trigger), B5 (view + INSTEAD OF trigger), B10 (risk report + covering index) |
| 5th (last technical) | **Amjad** | Audit, Performance Tuning & Instance Monitoring | A2 (control files), A3 (memory), B6 (JSON audit), B7 (> 10,000 query), B9 (daily-query tuning) |

Each member leaves: final scripts, test scripts, captured outputs, an Arabic report section, and a handoff note. Handoff chain: Osama → Muhammad → Alaa → Yassin → Amjad → Osama (final Arabic report).

## Repository layout

```
docs/                 assignment PDF (given, never modified)
sql/00_INSTALL_RUNBOOK.md   exact ordered commands for a clean rebuild
sql/01_osama/         environment + schema + Part 2 grants (01b_part2_grants.sql)
sql/02_muhammad/      seed data, role & grants, redo log, backups, bitmap analysis
sql/03_alaa/          accounts PL/SQL + deadlock demo
sql/04_yassin/        loans PL/SQL + risk report
sql/05_amjad/         audit log, tuning, monitoring
outputs/<NN>_<name>/  captured outputs (spool .txt + rendered .png figures)
report-sections/      Arabic draft per member
handoff/              handoff notes (G1…G6)
report/               final Arabic report (DOCX + PDF + build/TOC/QA pipeline + content + assets)
```

## Environment

- Oracle Database 23ai Free (23.9) running in **Docker**: image `gvenzl/oracle-free:23.9-slim`, container `oracle-bank`, volume `oracle-bank-data`, PDB/service `FREEPDB1`, host port `1522` → container `1521`. Full `docker run` command and rebuild steps: `sql/00_INSTALL_RUNBOOK.md`.
- Main schema user: `homeworku` (project convention password `Homework2026`), default tablespace `homeworkts`, temporary tablespace `homeworktemp` (database default), profile `homeworkpf`. Direct system privileges: `CREATE SESSION, CREATE TABLE, CREATE SEQUENCE` at Step 1 (the third is required by Oracle for `IDENTITY` columns), plus `CREATE PROCEDURE, CREATE TRIGGER, CREATE VIEW` granted for the Part 2 modules by `sql/01_osama/01b_part2_grants.sql` (6 direct privileges in the final state; no DBA/RESOURCE/UNLIMITED TABLESPACE/CREATE ANY).
- Seed data is English ASCII; the final report is Arabic.

## Status

| Step | Owner | Gate | Status |
|---|---|---|---|
| 0 | Osama | Planning & division | ✅ Done |
| 1 | Osama | G1 — environment + schema | ✅ Done (2026-12-25) — see `handoff/01-osama-DONE.md` |
| 2 | Muhammad | G2 — seed + security + backups | ✅ Done (2026-12-26; RMAN pending full image) — see `handoff/02-muhammad-DONE.md` |
| 3 | Alaa | G3 — accounts PL/SQL + deadlock | ✅ Done (2026-12-26) — see `handoff/03-alaa-DONE.md` |
| 4 | Yassin | G4 — loans PL/SQL + risk report | ✅ Done (2026-12-26) — see `handoff/04-yassin-DONE.md` |
| 5 | Amjad | G5 — audit + tuning + monitoring | ✅ Done (2026-12-26) — see `handoff/05-amjad-DONE.md` |
| 6 | Osama | G6 — final rebuild + Arabic report | ✅ Done (2026-12-27) — final Arabic report DOCX + PDF (214 pages) in `report/`, verified by `report/qa_report.py` (10/10 PASS) and full 214-page visual review; see `handoff/06-osama-G6-DONE.md` |

## How to run

- **Database rebuild**: See `sql/00_INSTALL_RUNBOOK.md` (Docker run command, connect strings, exact rebuild order) and each member's handoff note in `handoff/`.
- **Report pipeline**: `report/content/*.md` → `python report/build_report.py` → `powershell -NoProfile -ExecutionPolicy Bypass -File report\export_pdf.ps1` (runs `report/fix_toc.py` for RTL TOC) → `python report/qa_report.py`.
