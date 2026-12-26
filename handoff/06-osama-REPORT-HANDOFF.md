# Handoff — G6 Final Arabic Report (next session starts here)

**Written:** 2026-12-26, end of the merge + full-review session (Osama / Lead).
**Read first:** this file, then `README.md`, `sql/00_INSTALL_RUNBOOK.md`, `report-sections/01…05*.md`.
**Mission of the next session:** generate the **final Arabic report** (`report/` DOCX + PDF) from the merged, reviewed repository, run the **page-by-page self-review**, write the G6 handoff note, commit and push. No new SQL features are planned.

---

## 0. TL;DR — what the next session does

1. Confirm `main` is up to date (this session pushed the merges + review fixes) and the container `oracle-bank` is up (`docker ps`; `docker start oracle-bank` if not).
2. Copy the two logos into the repo: `handoff/assets/Damas_univ.jpg` + `IT.png` from `D:\projects\db-bank-system-handoff\assets\` → `report/assets/` (do **not** rely on absolute Downloads paths).
3. Build `report/System-Management-Bank-Report.docx` (generator script committed, e.g. `report/build_report.py`, python-docx) and export `report/System-Management-Bank-Report.pdf` with **Word COM** (Word 16 is installed and verified working), updating the TOC field and page numbers first.
4. Apply the **content handling list in §5** (full code per answer from `sql/**`, B10 question/query, A2/A3/B7/B9 code, typos, …).
5. Run the **self-review of every page** (§7): render all PDF pages with `pypdfium2`, look at each page (multimodal), check identity/numbers/TOC/footers/captions/clipping; fix and repeat until clean; record the page checklist.
6. Write `handoff/06-osama-G6-DONE.md` (what was produced, QA results), update `README.md` status to ✅, commit `feat(step-6): Osama - final Arabic report (G6)` and push `main`.

---

## 1. State of the world after this session (2026-12-26)

- **Branches merged:** `origin/muhammad` → `origin/alaa` → `origin/yassin-amjad` were fast-forward merged into `main` (linear history, 10 commits; HEAD before this session's review commit = `207af08`). All 21 tasks + 5 report drafts + all outputs are on `main`; working tree clean after this session's commit.
- **Review performed (2 independent reviewers + Lead run):** code/spec audit and report/outputs/identity audit. Findings and their resolution are in §5/§6.
- **Clean rebuild executed end-to-end on the live DB by the Lead** using the fixed scripts and the rewritten `sql/00_INSTALL_RUNBOOK.md` §4 order (phases 1 → 7). Result: every script ran with 0 unexpected errors; all tests pass; A9 Data Pump final export succeeded; A2/A3/A8 work in CDB-root context.
- **Live database right now** (container `oracle-bank`, Oracle Database 23ai Free 23.9, PDB `FREEPDB1`):
  - after the rebuild's `12_audit_tests.sql`: `101 = 10000`, `102 = 23000`, `111 = 5000`; `TRANSACTION = 16` rows; `AUDIT_LOG = 6` committed rows; `LOAN_PAYMENT = 12` rows; `USER_ERRORS = 0`.
  - objects: 11 tables (`10` + `AUDIT_LOG`), 1 function, 3 procedures (incl. demo-only `P_TRANSFER_NAIVE_DEMO`), 1 view, 13 triggers (3 + 10 audit), 19 indexes, 10 sequences.
  - `homeworku` direct system privileges: 6 (`CREATE SESSION, CREATE TABLE, CREATE SEQUENCE, CREATE PROCEDURE, CREATE TRIGGER, CREATE VIEW`); role `HOMEWORK_ROLE`; `EXECUTE ON SYS.DBMS_LOCK`; `READ, WRITE ON DIRECTORY HOMEWORK_BACKUP_DIR`.
  - `HOME` etc.: SYS/SYSTEM password is **not in the repo** — it is in `D:\projects\db-bank-system-handoff\LOCAL-ACCESS.md`.
  - Re-running any script overwrites files in `outputs/`; **the report must quote the committed outputs** (canonical captures), not fresh ad-hoc query results.
- **Outputs refreshed this session (keep them):**
  - `outputs/01_osama/A6_part2_grants.txt` + `.png` (new; 3 → 6 direct privileges).
  - `outputs/02_muhammad/A9_segments_by_tablespace.txt` + `.png`, `A9_datapump_export.log` + `.png` (final integrated state: 11 tables, 17 index segments, PL/SQL objects exported, dump 1,183,744 bytes).
  - `outputs/04_yassin/B4_B5_compile.txt` + `.png` (view now created once; stray `/` removed).
  - All other output files are the members' original real captures (restored after the verification rebuild).
- **Files added/changed in this session:** `sql/01_osama/01b_part2_grants.sql` (new), `sql/00_INSTALL_RUNBOOK.md` (rewritten), `report-sections/01_osama.md` (A6 wording + role facts), `report-sections/02_muhammad.md` (A9 final numbers, B8 FK note, typo), `handoff/01-osama-DONE.md` (role facts), `README.md`, small robustness/comment fixes in `08_accounts_plsql.sql` (NULL account → `-20012/-20014`), `10_loans_plsql.sql` (stray `/`), `13_daily_query_tuning.sql` (self-normalising drop), header notes in several scripts.

---

## 2. Report identity — HARD requirements (already fixed once, do not regress)

| Item | Value |
|---|---|
| University | **جامعة دمشق** — Damascus University (NEVER "الجامعة العربية الدولية" / "Arab International University" / AIU) |
| Faculty | **كلية الهندسة المعلوماتية** — Faculty of Information Technology Engineering (per the faculty logo `IT.png`) |
| Department | **قسم هندسة البرمجيات ونظم المعلومات** — Software Engineering & Information Systems Dept. |
| Course | وظيفة عملي قواعد المعطيات 2 — Databases 2 (2026–2027) |
| Project title | **نظام إدارة بنك — System Management Bank** |
| Students (Arabic only) | **أسامة، محمد، علاء، ياسين، أمجد** — + contribution table (who owns what: see README table) |
| Student IDs | **NONE anywhere** (no university numbers) |
| Supervisor | **المهندسة رنيم قطيط** (رنيم قطيط) |
| Logos | `report/assets/Damas_univ.jpg` (جامعة دمشق) + `report/assets/IT.png` (كلية الهندسة المعلوماتية) — both on the cover |
| Meeting/interview date | **Do NOT mention any date** of a meeting/interview/mقابلة anywhere |
| Semester | use العام الدراسي 2026–2027 (do not invent an interview date) |

Also forbidden in the report: fabricated outputs (every number/figure must come from the committed `outputs/` files), English-only body (content is Arabic with English technical terms), left-to-right body layout.

---

## 3. Where everything lives

| Input | Path |
|---|---|
| Report drafts (Arabic, per member) | `report-sections/01_osama.md`, `02_muhammad.md`, `03_alaa.md`, `04_yassin.md`, `05_amjad.md` |
| SQL + automation code to embed | `sql/01_osama/` (01_environment.sql, 01b_part2_grants.sql, 02_schema.sql, test_schema.sql), `sql/02_muhammad/` (03_seed_data.sql, 04_role_and_grants.sql, 04_role_tests.sql, 05_redo_log.sql, 06_backup_precheck.sql, 06_datapump_export.cmd, 06_rman_backup.rman, 07_bitmap_demo.sql), `sql/03_alaa/` (08_accounts_plsql.sql, 08_accounts_tests.sql, 09_deadlock_demo.sql), `sql/04_yassin/` (10_loans_plsql.sql, 10_loans_tests.sql, 11_risk_report.sql), `sql/05_amjad/` (12_audit_log.sql, 12_audit_tests.sql, 13_daily_query_tuning.sql, 14_controlfile_check.sql, 15_memory_components.sql) |
| Runbook to reproduce everything | `sql/00_INSTALL_RUNBOOK.md` (full order §4, checklists §6, gotchas §7) |
| Captured outputs (text) | `outputs/01_osama/` (24 files), `outputs/02_muhammad/` (20), `outputs/03_alaa/` (18), `outputs/04_yassin/` (15), `outputs/05_amjad/` (28) — `.txt`/`.log`/`.md` + matching `.png` renderings |
| Handoff notes | `handoff/01-osama-DONE.md` … `05-amjad-DONE.md` |
| Logos | `D:\projects\db-bank-system-handoff\assets\Damas_univ.jpg`, `IT.png` → copy into `report/assets/` |
| Planning pack (outside repo) | `D:\projects\db-bank-system-handoff\` (briefs, `00-PROJECT-OVERVIEW.md` §7 report plan, interview prep) |
| Local DB password (outside repo) | `D:\projects\db-bank-system-handoff\LOCAL-ACCESS.md` |

Output naming: `.txt`/`.log` text + same basename `.png` figure (rendered from the text). Use the PNGs as figures; for very long tables that would be unreadable as an image, prefer a real Word table built from the text values (and optionally keep the PNG in the annex).

---

## 4. Final report structure & content plan

Deliverables in `report/`:
- `System-Management-Bank-Report.docx`
- `System-Management-Bank-Report.pdf`
- `assets/Damas_univ.jpg`, `assets/IT.png`
- `build_report.py` (the generator; commit it so the report is reproducible) — optional helper docs under `report/` are fine.

Suggested structure (based on `00-PROJECT-OVERVIEW.md` §7 + Osama's brief; adapt freely but keep every element):

1. **الغلاف** — الجامعة/الكلية/القسم، المقرر، عنوان المشروع، أسماء الطلاب بالعربية (دون أرقام جامعية)، إشراف المهندسة رنيم قطيط، العام الدراسي 2026–2027، الشعاران (جامعة دمشق + كلية الهندسة المعلوماتية). لا ذكر لأي تاريخ مقابلة.
2. **جدول توزيع العمل** (كل عضو وما يملك + بوابات G1–G5) ثم **جدول المحتويات** (TOC بحقل Word يُحدَّث).
3. **المقدمة ونظرة عامة**: قصة النظام، مخطط الكيانات والعلاقات (ERD) — يمكن رسمه من الجداول/العلاقات (جدول الكيانات + المفاتيح + FK) — **قاموس البيانات** (الجداول/الأعمدة/التعليقات، مختصر مع الإحالة إلى `02_schema.sql`) و**القرارات التصميمية D1–D15** (مترجمة وموثقة؛ ومنها D15: لكل عميل حساب واحد على الأقل؛ وD3 حقل المرسل nullable؛ D5/B4/B5؛ D7 الهوية من 1000؛ D10/D11 التدقيق).
4. **الفصل الأول — إعداد بيئة Oracle (A1–A10)**: لكل سؤال: نص السؤال الأصلي (من الملخصات/الأقسام)، الشرح، الكود الكامل، المخرجات الحقيقية (أرقام/صور). رتّب: A1، A4، A5، A6، A10 (من `01_osama.md`) ثم A7، A8، A9 (من `02_muhammad.md`) ثم A2، A3 (من `05_amjad.md`) — أو الترتيب الرقمي A1..A10 مع الإحالة للأقسام. **المطلوب تغطية A1–A10 جميعها.**
5. **الفصل الثاني — قواعد المعطيات الفعالة و PL/SQL (B1–B6)**: B1، B2، B3، B11 (من `03_alaa.md`)؛ B4، B5 (من `04_yassin.md`)؛ B6 (من `05_amjad.md`). ضع B11 في فصل التزامن إن رغبت (انظر 7).
6. **الفصل الثالث — الاستعلامات والفهارس والأداء (B7–B10)**: B8 (`02_muhammad.md`)، B7 و B9 (`05_amjad.md`)، B10 (`04_yassin.md`) مع خطط التنفيذ قبل/بعد (صور/جداول).
7. **الفصل الرابع — التزامن والجمود (B11)**: شرح `03_alaa.md` كاملاً + المشاهدات ورسالة `ORA-00060` ومقتطف التتبع + الحل بترتيب الأقفال التصاعدي.
8. **الفصل الخامس — الاختبارات والتحقق ودليل إعادة البناء**: ملخص نتائج الاختبارات (16/16 لقيود A10، اختبارات A7، B1–B5، B8، B9، B10، B11، …) + دليل إعادة البناء من `sql/00_INSTALL_RUNBOOK.md` (أوامر مختصرة + مراحل).
9. **الخاتمة والدروس المستفادة** (بيئة Oracle 23ai الفعلية: SMALLFILE، CREATE SEQUENCE للهوية، CREATE INDEX ليست صلاحية نظام، ORA-65040، ORA-02391 مع Data Pump، ORA-41900، …).
10. **الملاحق**: الكود الكامل لكل ملف SQL/CMD/RMAN (مصدره `sql/**` حرفياً)، فهرس المخرجات، دليل التشغيل على لابتوب المقابلة، جدول الأخطاء/الأكواد.

### 4.1 Figures & tables
- Number every figure/table/code block (`شكل 1، جدول 1، كود 1 …`) consistently and refer to them in the text.
- Prefer `outputs/**/*.png` as figures for plans/results; short outputs can be shown as monospace text.
- TOC: insert as Word TOC field (levels 1–3), then update via Word COM so page numbers are filled. Ensure heading styles are used (Heading 1/2/3) so the TOC picks them up.
- Header/footer: project title + page number (`صفحة X من Y` using PAGE/NUMPAGES fields); cover page can omit the footer. RTL paragraph direction for footers.

---

## 5. Handling list — content fixes & code inclusion (from the review; DO THESE while building)

### 5.1 Every answer must show its final code (drafts mostly don't)
The current Arabic drafts describe the answers but most omit code bodies. **The final report must include, for each task, the final code block (complete for that task's object/statement), monospaced LTR, with the file name.** Pull verbatim from the files in §3 (and put whole files in the appendix). Mapping:

| Task | Code to embed (source file) |
|---|---|
| A1, A4, A5, A6 | `sql/01_osama/01_environment.sql` (per-task blocks) + `01b_part2_grants.sql` (A6 Part-2 grants) |
| A10 | `02_schema.sql` (cleanup block + 10 CREATE TABLEs + comments note) and `test_schema.sql` key checks (full files in appendix) |
| Seed | `03_seed_data.sql` (header/cleanup + a few INSERT samples + verification queries) |
| A7 | `04_role_and_grants.sql` (role/grants section) + `04_role_tests.sql` (positive/negative statements) |
| A8 | `05_redo_log.sql` |
| A9 | `06_backup_precheck.sql`, `06_datapump_export.cmd`, `06_rman_backup.rman` |
| A2 | `14_controlfile_check.sql` key commands (SHUTDOWN/STARTUP MOUNT, v$controlfile, OPEN) |
| A3 | `15_memory_components.sql` queries (v$memory_dynamic_components, v$sgainfo, v$sga, v$pgastat, v$parameter) |
| B1 | `F_CUSTOMER_NET_BALANCE` body from `08_accounts_plsql.sql` + the SELECT query + error -20001 |
| B2 | `P_TRANSFER_FUNDS` body from `08_accounts_plsql.sql` |
| B3 | `P_CARD_PAYMENT` body (+ `TRG_TXN_CARD_CHECK`) from `08_accounts_plsql.sql` |
| B11 | demo procedure from `09_deadlock_demo.sql` + the fixed `P_TRANSFER_FUNDS` lock order |
| B4 | `TRG_LOAN_PAYMENT_BI` from `10_loans_plsql.sql` |
| B5 | `V_CUSTOMER_LOAN_PAYMENTS` + `TRG_V_CLP_INS` from `10_loans_plsql.sql` |
| B6 | `AUDIT_LOG` DDL + one full `TRG_AUDIT_*` example (e.g. ACCOUNT) + note that the other 9 are analogous; full 10 triggers in appendix |
| B7 | the `> 10000` query from `12_audit_tests.sql` |
| B8 | `07_bitmap_demo.sql` (cardinality queries + CREATE BITMAP INDEX demo + EXPLAIN) |
| B9 | query + `CREATE INDEX IX_LOAN_PAYMENT_CUST_DATE` from `13_daily_query_tuning.sql` |
| B10 | full risk query + `CREATE INDEX IX_LP_OVERDUE_COVER` + `DBMS_STATS` from `11_risk_report.sql` |
| Tests | optional representative test blocks; full test files in appendix |

Also make sure the **original Arabic question text** of every task appears (source: the briefs in `D:\projects\db-bank-system-handoff\01-Osama.md`…`05-Amjad.md` or the drafts).

### 5.2 Per-draft fixes (already partly done by this session)
- **`04_yassin.md` — B10:** the question at `:91` is truncated ("..."). Paste the full question from the brief (it lists the required columns, sort order, and (a)–(d)). Print the final SQL query for (a) (it is missing — only described in prose), expand (b) why full scan cost/reads are high (all `LOAN_PAYMENT` blocks read, scales with table growth, no index covers the filter/report columns; on 12 rows absolute cost is tiny), keep (c) covering index and (d) before/after plans (Cost 11 → 9, FULL SCAN → INDEX RANGE SCAN; no `TABLE ACCESS BY INDEX ROWID` on `LOAN_PAYMENT` in the after plan). Keep the honest `DISPLAY_CURSOR` note (`User has no SELECT privilege on V$SESSION`, outputs `B10_explain_before.txt`/`B10_explain_after.txt`). Fix typo `حُاول` → `حاولنا` / `جُرِّب`.
- **`04_yassin.md` — B4/B5:** add the trigger/view code (§5.1). `Payment_ID` values `1016/1017/1020/1027` in the draft come from the captured run (`B4_loan_payment_tests.txt`, `B5_view_tests.txt`) — fine; explain they depend on sequence state (≥ 1000).
- **`03_alaa.md`:** add function/procedure bodies (§5.1). B11 steps say pause `10` but captured run used `12` (`B11_deadlock_error.txt`, `B11_session_A_naive.txt`); align wording ("10–12 ثانية" or use 12). Add the missing outputs `B11_session_A_naive.txt`, `B11_session_B_naive.txt` (+ `.png`; `B11_session_A_naive.txt` is identical to `B11_deadlock_error.txt`) to the outputs list or drop the duplicates consistently. Fix Arabic: `لتحويلان متعاكسان … انتظاراً دائرياً` → e.g. `لنشأ انتظار دائري بين تحويلين متعاكسين`.
- **`05_amjad.md`:** add code for A2/A3/B6/B7/B9 (§5.1). It correctly reports B9 BEFORE = `INDEX SKIP SCAN` on `IX_LP_OVERDUE_COVER` (Cost 3) → AFTER `INDEX RANGE SCAN` on `IX_LOAN_PAYMENT_CUST_DATE` (Cost 2) — keep this honest (the overview's guess "full table scan" was wrong). A2/A3 numbers in the draft match the original capture; canonical outputs are unchanged.
- **`02_muhammad.md`:** A9 section was updated by this session to the **final** Data Pump run (11 tables, 17 index segments, 2 LOBINDEX, 2 LOBSEGMENT, dump 1,183,744 bytes, elapsed 44 s, includes FUNCTION/PROCEDURE/VIEW/TRIGGER). B8 FK non-candidates note added; typo `2 دفعتان` fixed. Still to add: code (§5.1). RMAN paragraph: see §6.
- **`01_osama.md`:** A6 wording was updated by this session: `A6_user_privs.txt` is the Step-1 snapshot (3 privileges), later grants are listed (A7 role, A9 directory, B11 DBMS_LOCK, Part-2 `01b_part2_grants.sql` → `A6_part2_grants.txt`, 6 direct privileges). Add `A6_part2_grants.txt/.png` to the output list when relevant. Terminology note: "الجدول المكاني" (tablespace) is understandable but "المساحة الجدولية/مساحة التخزين" is more idiomatic — light edit only.

### 5.3 Do not do
- Do not overwrite canonical outputs with fresh runs (see §1). Do not fabricate any output/plan/number.
- Do not change technical claims of members beyond the light fixes listed above (ask/flag instead).
- Do not add the SYS password or any binary dump/backup to git.

---

## 6. Open item — RMAN log for A9 (optional / honest if not done)

- `outputs/02_muhammad/A9_rman_backup.log` does not exist: RMAN was never executed because the pinned image `gvenzl/oracle-free:23.9-slim` has no `rman` binary. The script `sql/02_muhammad/06_rman_backup.rman` is ready.
- Current wording in `02_muhammad.md` A9 item 3 + intro note states this honestly. That is acceptable for the report (the assignment asks to *write the appropriate commands with a log*; Data Pump log is real and complete, RMAN script is provided).
- If you want to attempt it (optional, time-boxed): a full image `gvenzl/oracle-free:23.9` was being pulled in the background at the end of this session (check `docker images`). If it is present, you can try copying its `$ORACLE_HOME/bin/rman` into the running slim container (`docker cp`) and running `06_rman_backup.rman` with `log=outputs/02_muhammad/A9_rman_backup.log` (same 23.9 release; `CONFIGURE CONTROLFILE AUTOBACKUP ON` may need a CDB-root connection — see script notes). If it works, add the log + update A9 item 3 and the intro note; if not, keep the disclosure. Do not spend the whole session on it.

---

## 7. Tooling guide (verified on this laptop)

Available: Python 3.14 with **python-docx 1.2.0**, **Pillow 13**, **pypdfium2**, lxml; **Microsoft Word 16 (COM automation works)**; fonts Arial / Segoe UI / Simplified Arabic / Traditional Arabic etc. Not available: pandoc, LibreOffice, wkhtmltopdf, reportlab, weasyprint.

### 7.1 DOCX generation (python-docx, RTL Arabic)
Key points (test on a small sample first):
- Page: A4, margins ~2.0–2.2 cm; default paragraph style font **Arial** (or Simplified Arabic) with complex-script font set: in `style.element.rPr.rFonts` set `w:cs="Arial"` and add `w:szCs`. Headings: bold, sizes 20/16/13 pt.
- RTL paragraph: add `<w:bidi w:val="1"/>` to `w:pPr` and `<w:jc w:val="both"/>` (justify) or `right`; for each Arabic run add `<w:rtl w:val="1"/>` to `w:rPr` (use a helper). Section defaults: `<w:bidi/>` in `w:sectPr` helps page direction; table direction: `<w:bidiVisual/>` in `w:tblPr` for RTL tables (or keep LTR for purely Latin data tables).
- **Code blocks**: separate paragraphs, LTR (`bidi=0`, alignment left), font **Consolas** ~8–8.5 pt, light-grey shading, small spacing; put the file name in a bold Latin caption above. Long lines: either wrap (Word wraps automatically at spaces; hard-wrap long SQL lines at ~105 chars when emitting) — do not let code run off the page. Keep code ASCII; file names/paths in Latin.
- Captions: `شكل N: …` / `جدول N: …` / `كود N: …` in bold, centred, smaller font. Insert PNG figures with width ≤ ~16.5 cm (fit to content width); tall images may need splitting or scaled height.
- TOC field: insert a paragraph with a `fldSimple`/complex field `TOC \o "1-3" \h \z \u` (python-docx helper with `w:fldChar begin/separate/end`); Word fills it when updated.
- Header/footer: footer with `صفحة ` + PAGE field + ` من ` + NUMPAGES field; header with project title; cover page optionally uses `different first page` (`w:titlePg`) with empty first footer.
- Cover: two logos side by side (use a 2-cell borderless table), university/faculty/dept/course/title/names/supervisor/semester; don't mention any interview date.

### 7.2 Word COM: update TOC/fields → save DOCX → export PDF
```powershell
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$doc = $word.Documents.Open("D:\projects\db-bank-system\report\System-Management-Bank-Report.docx")
$doc.Fields.Update() | Out-Null
if ($doc.TablesOfContents.Count -gt 0) { $doc.TablesOfContents(1).Update() | Out-Null }
$doc.Repaginate()
$doc.Save()
$doc.ExportAsFixedFormat("D:\projects\db-bank-system\report\System-Management-Bank-Report.pdf", 17)  # 17 = wdExportFormatPDF
$doc.Close($false); $word.Quit()
```
(`ExportAsFixedFormat(OutputFileName, ExportFormat)`; `SaveAs2(path,17)` also works.) If Word shows a dialog, keep `Visible=$false`, `DisplayAlerts=0`.

### 7.3 Page-by-page self-review rendering
```python
import pypdfium2 as pdfium
pdf = pdfium.PdfDocument("report/System-Management-Bank-Report.pdf")
for i in range(len(pdf)):
    pdf[i].render(scale=1.6).to_pil().save(f"review/page-{i+1:03d}.png")
```
Put temporary review renders outside the repo (e.g. `C:\Users\LENOVO\AppData\Local\Temp\opencode\report_review\`), not in git. Then **look at every page image** (read tool / visual subagent) and check the list in §8.

---

## 8. Self-review protocol — EVERY page

### 8.1 Automated checks (before visual pass)
- `python-docx` reopen: file valid; count paragraphs/tables/images.
- pypdfium2 text extraction: contains all 21 task IDs (`A1…A10`, `B1…B11`); contains `جامعة دمشق`, `كلية الهندسة المعلوماتية`, `رنيم قطيط`, all five student names; **zero** matches for forbidden strings: `Arab International`, `AIU`, `الجامعة العربية الدولية`, `Informatics Engineering`, `العربية الدولية`; no U+FFFD; no `???` runs; no interview/meeting date wording (`تاريخ المقابلة`, `موعد المقابلة`, `interview date`).
- Page count > 0; every PDF page has a page number in footer (except cover if designed so); TOC page numbers populated (not only placeholder text) and match actual heading pages (spot-check 3+ entries).
- Figure/table numbering: sequence continuous (no missing numbers), each figure has a caption.
- Check the DOCX and PDF exist, sizes sane, PDF opens.

### 8.2 Visual pass (all pages, not a sample)
For **each rendered page** verify and record (page no. → OK / issue → fix):
1. RTL direction correct (Arabic right-to-left, headings right-aligned, tables RTL where Arabic); no reversed/disconnected Arabic letters; no tofu boxes `▯`/`?`.
2. No clipped/cut-off text, tables, code lines, images; nothing off the right/left margin; figures legible at 100% zoom.
3. Cover: both logos visible, university **جامعة دمشق**, faculty **كلية الهندسة المعلوماتية**, dept, course, title, 5 names (Arabic), supervisor **المهندسة رنيم قطيط**, year; no IDs; no interview date.
4. Headers/footers/page numbers present and correct (`صفحة X من Y`), no stray page-number resets.
5. TOC matches actual pages after Word update; section numbering consistent.
6. Code blocks: monospace, readable size, complete, file names correct, no overflow; SQL/ASCII unchanged.
7. Numbers/values match `outputs/` (spot table below); no fabricated data.
8. Layout quality: no empty pages, no orphan headings at page bottoms (keep-with-next on headings), balanced spacing, images not pixelated, consistent fonts/colours, captions attached to their figures.
9. Every one of the 21 tasks present with explanation + code + output; D1–D15 present; contribution table present; conclusion + appendices + rebuild guide present.

Record the page-by-page result in `handoff/06-osama-G6-DONE.md` (e.g. `pages 1–84 reviewed on YYYY-MM-DD; issues found/fixed: …; final pass clean`). Iterate: fix generator → rebuild → Word update/export → re-render → re-check affected pages and re-check the whole doc once at the end.

### 8.3 Reference values for spot checks (canonical outputs)
- Seed counts: BRANCH 3, EMPLOYEE 5, CUSTOMER 6, EXTERNAL_CUSTOMER 3, ACCOUNT 11, CUSTOMER_ACCOUNT 13, CARD 6, LOAN 5, LOAN_PAYMENT 12, TRANSACTION 15; totals 108,200 assets; 101=25000, 102=8000, 111=5000 (seed state).
- B1 net: 23000 / −2600 / 23500 / 17700 / 7600 / 5000; sum 74200.
- B10: rows Loan 3 / 165.00 / 10-JUL-25, Loan 4 / 50.00 / 20-NOV-25, Loan 1 / 25.00 / 15-MAY-25; Cost 11 → 9.
- B2: 101 25000→24500, 102 8000→8500; errors -20010/-20011/-20012/-20014/-20013. B3: 25000→24880, errors -20015…-20019/-20013/-20010.
- B4: Payment_IDs 1016/1017/1020 (7500 PARTIAL, 7200 OVERDUE, 0 PAID; balances 24500/24200/17000); errors -20020..-20026. B5: 1027 (15000, balance 7000), second 14000/balance 6000.
- B6: demo account 1000 (901) 3 audit rows; business flow rolled back; B7 Audit_ID 10 (102: 8000→23000, +15000), committed after 101=10000/102=23000.
- B9: before INDEX SKIP SCAN Cost 3; after INDEX RANGE SCAN Cost 2, no SORT; customer 1 → 6 rows, customer 2 → 4 rows.
- A7: ORA-00990 (no CREATE INDEX priv), ORA-00942, ORA-01031, ORA-41900; 4 positive tests. A8: seq 17/18 → 19, archived 13–17. A2: 2 control files, controlfile_sequence# 1372, 43 sections, ORA-12514 then OPEN. A3: 1536/832/512/448/128/80/16 etc.
- A10: 10 tables / 67 columns / 77 comments; P10 U4 R15 C74 (18 named CHECK + 56 NOT NULL); 47 named constraints; 9 identity cols at 1000; 16/16 tests pass.
- A9: final Data Pump (job `SYS_EXPORT_SCHEMA_01` completed, 11 tables exported incl. `AUDIT_LOG` 6 rows, `TRANSACTION` 16 rows; dump `1,183,744` bytes ≈ 1.13 MB; elapsed 44 s; includes FUNCTION/PROCEDURE/VIEW/TRIGGER object types); segments: TABLE 11 / 0.69 MB, INDEX 17 / 1.06 MB, LOBINDEX 2 / 0.13 MB, LOBSEGMENT 2 / 0.5 MB; 0 outside HOMEWORKTS.

---

## 9. Definition of done for the next session (G6)

- [ ] `report/System-Management-Bank-Report.docx` + `.pdf` generated (with `report/assets/` logos, generator script committed).
- [ ] All 21 tasks answered with explanation + final code + real outputs; D1–D15 + data dictionary + ERD; contribution table; TOC with page numbers; headers/footers; numbered captions; full-code appendix; rebuild guide.
- [ ] Identity QA passed (جامعة دمشق، كلية الهندسة المعلوماتية، قسم هندسة البرمجيات ونظم المعلومات؛ الأسماء العربية؛ المهندسة رنيم قطيط؛ الشعاران؛ لا أرقام جامعية؛ لا تاريخ مقابلة؛ لا "Arab International"/AIU).
- [ ] Page-by-page visual self-review completed for the final PDF and recorded in `handoff/06-osama-G6-DONE.md`.
- [ ] `README.md` status row 6 = ✅ Done; `handoff/06-osama-G6-DONE.md` written with evidence and QA log.
- [ ] `git add -A && git commit -m "feat(step-6): Osama - final Arabic report (G6)" && git push origin main`.
- [ ] Report to Osama: deliverables, page count, QA summary, any residual caveats (e.g. RMAN if still pending, DISPLAY_CURSOR note, B9 plan note).
