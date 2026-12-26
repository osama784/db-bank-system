# G6 — Online Agent Brief: finalize, QA and deliver the Arabic report (DOCX + PDF)

> **Paste this whole file into the online model/agent.** It is self-contained: mission, repository, hard rules, build pipeline, QA protocol, and delivery steps.

## 0. Your mission in one paragraph

You are taking over the last step (G6) of the **System Management Bank** university project (Oracle Database 23ai Free). The Arabic report content, the DOCX generator, the figures and the code are already written and pushed to the public repository **https://github.com/osama784/db-bank-system** (branch `main`, latest commit). Your job: **clone the repo, generate the final `report/System-Management-Bank-Report.docx` (and PDF if your environment allows), run the automated QA + a page-by-page visual review of the final PDF, fix any issue found, write `handoff/06-osama-G6-DONE.md`, update the status row in `README.md`, and commit.** If you have push access, push to `main`; if you do not, leave the commits in your workspace and give the user the files / a patch / exact push commands.

Work from the repository as ground truth. Do **not** rewrite the report from scratch, and do **not** invent any number, output, plan, or identity detail.

- Repository: `https://github.com/osama784/db-bank-system.git` (public, default branch `main`).
- If `git clone` is impossible in your sandbox, ask the user to upload a zip of the repo, then continue with the same instructions.
- Python packages needed: `python-docx`, `Pillow`, `pypdfium2`, `lxml` (`pip install python-docx Pillow pypdfium2 lxml`).
- No database, Docker, or network beyond cloning is needed. **Never re-run the SQL scripts and never overwrite `outputs/**`.**

## 1. Hard identity and content rules (non-negotiable)

| Item | Required value |
|---|---|
| University | **جامعة دمشق** — NEVER "الجامعة العربية الدولية" / "Arab International" / "AIU" |
| Faculty | **كلية الهندسة المعلوماتية** |
| Department | **قسم هندسة البرمجيات ونظم المعلومات** |
| Course | **وظيفة عملي قواعد المعطيات 2** — العام الدراسي **2026–2027** |
| Report title | **نظام إدارة بنك — System Management Bank** |
| Students (Arabic only, no IDs) | **أسامة، محمد، علاء، ياسين، أمجد** |
| Supervisor | **المهندسة رنيم قطيط** |
| Cover logos | `report/assets/Damas_univ.jpg` + `report/assets/IT.png` (already positioned by the builder) |
| Forbidden strings | `Arab International`, `AIU`, `الجامعة العربية الدولية`, `Informatics Engineering`, `العربية الدولية`, `تاريخ المقابلة`, `موعد المقابلة`, `interview date`, `???`, U+FFFD |
| No student/university IDs, no interview/meeting date anywhere | — |

**Team-member mentioning rule (explicit user request):** do **not** put a member's name next to sections/tasks. This has already been fixed in `report/content/*.md`: chapter headings, chapter intros, the per-chapter task-map tables (owner column removed), and appendix subsection titles no longer name members. Member names appear only in:
1. the cover (5 names),
2. the required **توزيع العمل والفريق** tables (page 2–3),
3. the closing acknowledgment (last paragraph of `07_conclusion.md`).
Directory paths such as `sql/01_osama/`, `outputs/03_alaa/` are real repo paths and stay. Do not re-add `(اسم)` to headings or owner columns.

**Canonical outputs:** every number/figure in the report comes from the committed `outputs/**` (107 files: 54 text/log + 53 PNG). Do not alter them.

## 2. What is already done (baseline in the repo)

- `report/content/*.md` — complete Arabic master content, 9 files in reading order: `00_front.md`, `01_intro.md`, `02_ch1_a1_a10.md`, `03_ch2_plsql.md`, `04_ch3_perf.md`, `05_ch4_b11.md`, `06_ch5_tests.md`, `07_conclusion.md`, `08_appendix.md`.
  - Contains: cover, team distribution + gates, TOC directive, introduction (ERD, auto data dictionary, D1–D15, environment), **all 21 tasks A1–A10 / B1–B11** (original Arabic question + explanation + final code from `sql/**` with file name + real outputs), seed data, tests summary, reference numbers, rebuild guide, conclusion & lessons, appendices (full code of every SQL/CMD/RMAN file, full output index, run guide, Oracle error table, app error codes, report rebuild note).
  - Applied content fixes from the handoff §5: full B10 question + full final query + honest `DISPLAY_CURSOR` note; B9 honest `INDEX SKIP SCAN → RANGE SCAN`; B11 pause 12 s + session A/B outputs; A9 final Data Pump numbers; A2/A3/B7/B9 code; typos.
- `report/build_report.py` — python-docx generator (the whole DOCX). Directives you can edit if needed:
  `{{COVER}} {{TOC}} {{PAGEBREAK}} {{DATADICT}} {{OUTPUTINDEX}} {{FIG:key|path|caption}} {{CODE:key|path|start|end|caption}} {{CODEBLOCK:key|caption}} {{TCAP:key|caption}} {{REF:key}}`; Markdown headings `#/##/###`, `**bold**`, `` `code` ``, lists, `>` question boxes, pipe tables (`:---:` centres a column), fenced blocks after `{{CODEBLOCK:...}}`.
  - Auto features: numbered figures/tables/code with cross-refs; ERD from `report/assets/erd.png`; data dictionary parsed from `sql/01_osama/02_schema.sql`; output index built from `outputs/**` with a description map and completeness check; tall PNG figures auto-split at white gaps into numbered parts; Arabic bidi handling incl. LRM around `1234–5678` numeric ranges; code display-wrapped at 100 cols (originals untouched).
- `report/make_erd.py` → regenerates `report/assets/erd.png` from `02_schema.sql` (optional; asset already committed).
- `report/export_pdf.ps1` + `report/fix_toc.py` — **Word COM** two-pass finalizer (Windows + Microsoft Word only): pass 1 opens the DOCX, updates all fields + TOC, repaginates, saves; `fix_toc.py` sets the Word-generated TOC paragraphs (`styles: toc 1/2/3`) to RTL (`<w:bidi/>`, right-aligned, keeps Word's right tab with dot leader); pass 2 repaginates and exports the PDF **without** regenerating the TOC. Usage: `powershell -NoProfile -ExecutionPolicy Bypass -File report\export_pdf.ps1`.
- Baseline generated artifacts (when you clone): `report/System-Management-Bank-Report.docx` and `.pdf`. The last local build produced **214 pages**, **73 figures** (incl. split parts), **60 tables**, **68 code blocks**, 181 keys, 684 blocks (page count may move by ±1 because the recent heading cleanup removed member names; record the actual final numbers).
- `handoff/06-osama-REPORT-HANDOFF.md` — the original handoff with the full requirements/checklists (read §8 and §9).
- `README.md` — row 6 is still 🔨 pending; you will update it.
- `handoff/06-osama-G6-DONE.md` — does not exist yet; you will write it.

## 3. Build pipeline (verified on Windows; adapt on Linux)

From the repo root:

```bash
pip install python-docx Pillow pypdfium2 lxml
python report/build_report.py                      # ~seconds; writes the DOCX; prints objects/keys/blocks
powershell -NoProfile -ExecutionPolicy Bypass -File report/export_pdf.ps1   # Windows + Word only
```

Expected build output from `build_report.py`:
```
Saved ...\report\System-Management-Bank-Report.docx
Objects: 73 figures (incl. split parts), 60 tables, 68 code blocks
Keys: 181; blocks: 684
```
(`Pillow` may print a harmless `getdata is deprecated` warning.)

**TOC handling — important**
- `build_report.py` emits a real Word TOC field (`TOC \o "1-3" \h \z \u`). The page numbers inside it are filled only by Word (`export_pdf.ps1`) or LibreOffice.
- If you run on **Windows with Word**: run `export_pdf.ps1` and expect the final line `OK docx=... pdf=... pages=N tocFields=1` and `fix_toc: set RTL on ~68 TOC entries`. Never run Word's `Update()`/`TablesOfContents.Update()` after `fix_toc.py` — it resets TOC paragraphs to LTR and must be re-fixed by `fix_toc.py` (then repaginate/export).
- If you are on **Linux without Word**: you can still produce the complete DOCX with `build_report.py`. To get populated TOC page numbers + PDF, install LibreOffice and use a UNO/Basic macro to update all indexes/fields, repaginate, save the DOCX and export PDF, then make TOC paragraphs RTL (see `report/fix_toc.py`) and verify. If you cannot produce a faithful populated TOC/PDF, deliver the DOCX and say clearly in the handoff note and final answer that the Word/LibreOffice finalization pass is pending — do not silently commit an unpopulated TOC.
- Editing content? Edit `report/content/*.md` only; the generator pulls code verbatim from `sql/**` and figures from `outputs/**`. Use the `edit` tool for targeted changes and rebuild from scratch each time (`build_report.py` overwrites the DOCX).

**Temporary review renders** go outside the repo (e.g. `/tmp/report_review/` or `%TEMP%\opencode\report_review\`), never in git.

## 4. Automated QA — write and run `report/qa_report.py`

Create `report/qa_report.py` (commit it) that reopens the built files and prints PASS/FAIL per check. Required checks:

1. **DOCX integrity**: reopen with `python-docx`; count paragraphs, tables (~60), embedded images; non-trivial file size (~4 MB); headings use Heading styles.
2. **PDF integrity**: open with `pypdfium2`; page count > 0; extract text per page. Normalize before matching (NFKC, strip tatweel/diacritics; PDF text extraction can reorder Arabic ligatures, so prefer robust substrings and allow for `علاء`→`عالء` style extraction artifacts; verify visually instead when in doubt).
3. **All 21 task IDs** present in headings: `A1…A10`, `B1…B11` (check TOC/heading regex per line, not just substring in prose; ensure each has a section page).
4. **Identity strings present**: `جامعة دمشق`, `كلية الهندسة المعلوماتية`, `قسم هندسة البرمجيات ونظم المعلومات`, `رنيم قطيط`, `System Management Bank`, the five names (cover), `2026–2027`.
5. **Forbidden strings = 0** (whole PDF + all content md): `Arab International`, `AIU`, `الجامعة العربية الدولية`, `Informatics Engineering`, `العربية الدولية`, `تاريخ المقابلة`, `موعد المقابلة`, `interview date`, and any `???`, U+FFFD.
6. **Footers**: every page except the cover contains `صفحة <page> من <total>` with the right numbers (check pages 2..N).
7. **TOC**: TOC entries exist with page numbers (not placeholder); verify at least 5 entries against actual heading pages located by scanning PDF pages; spot-check the chapter starts and appendix starts. (Reference page map from the pre-cleanup build — recompute, do not trust blindly: intro 6; A1 15, A2 18, A3 23, A4 27, A5 30, A6 35, A7 42, A8 53, A9 57, A10 62; Seed 73; B1 81, B2 84, B3 89, B4 94, B5 99, B6 103; B7 110, B8 112, B9 117, B10 122; B11 128; Ch5 135; conclusion 140; appendix A 142, output index ~209, run guide ~211, errors ~212, rebuild ~213.)
8. **Numbering continuity**: figure/table/code counters sequential with no gaps; scan the DOCX/PDF text for caption prefixes (`شكل N`, `جدول N`, `كود N`) and verify the max equals the builder counts (73/60/68).
9. **Team-name placement**: outside the cover, the team section (`توزيع العمل والفريق` pages), and the final acknowledgment, no member name appears in section headings or chapter map tables.
10. **Key reference values present** in PDF text (extraction-tolerant): `23000`, `−2600`/`-2600`, `23500`, `17700`, `7600`, `5000`, `ORA-00060`, `ORA-02391`, `ORA-41900`, `ORA-00990`, `ORA-65040`, `1,183,744`, `Cost` numbers present.

Run it, fix anything red, re-run until clean; save the final console summary into the DONE file.

## 5. Page-by-page visual self-review (mandatory, every page)

Render all PDF pages at ~1.5 scale with `pypdfium2` to a temp folder outside the repo, e.g. `page-001.png` … `page-NNN.png`. Then **look at every page**:

- Recommended efficient workflow: build contact sheets (e.g. 4×4 thumbnails = 16 pages per sheet, with page numbers drawn on each thumb) and inspect them all with your image/vision capability; if your sandbox has no vision, you cannot do the visual review yourself — say so in the DONE file or use an available vision tool. Zoom into individual full pages for cover, TOC pages, first page of every chapter/task, code-heavy pages, tables, split-figure pages, appendix boundaries, and the last page.
- Checklist per page (record OK / issue → fix → rechecked):
  1. RTL correct; Arabic letters connected/correct direction; no tofu `▯` / `?`.
  2. Nothing clipped/overflowing margins (text, tables, code lines, images); figures legible.
  3. Cover: both logos, جامعة دمشق, كلية الهندسة المعلوماتية, القسم, course, title, 5 Arabic names, supervisor, year 2026–2027, no IDs, no interview date. (Year must read `2026–2027`, not reversed.)
  4. Header/footer present (`صفحة X من Y`), header title sane, cover has no header/footer.
  5. TOC pages: entries right-to-left with page numbers on the left and readable mixed Arabic/Latin headings; numbers match actual pages.
  6. Code blocks: monospace, small readable size (~8 pt), full file name caption above, no overflow; split long files are intentionally marked as parts.
  7. Captions attached to figures/tables; no orphan headings at page bottom; no empty pages; balanced tables.
  8. Every task has question + explanation + code + output; D1–D15, contribution table, conclusion, appendices, rebuild guide present.
  9. Spot-check numbers against `outputs/` (reference values in §6).
- Fix issues at the source (`report/content/*.md` or `report/build_report.py`), rebuild, re-export, re-render, recheck affected pages, then do one final whole-document pass. Keep the page-by-page log for the DONE file.

## 6. Reference values for spot checks (canonical outputs)

- Seed: BRANCH 3, EMPLOYEE 5, CUSTOMER 6, EXTERNAL_CUSTOMER 3, ACCOUNT 11, CUSTOMER_ACCOUNT 13, CARD 6, LOAN 5, LOAN_PAYMENT 12, TRANSACTION 15; totals 108,200 assets; accounts 101=25000, 102=8000, 111=5000.
- B1 net balances: 23000 / −2600 / 23500 / 17700 / 7600 / 5000 (sum 74200).
- B10 risk rows: Loan 3 / 165.00 / 10-JUL-25; Loan 4 / 50.00 / 20-NOV-25; Loan 1 / 25.00 / 15-MAY-25; Cost 11 → 9; no `TABLE ACCESS BY INDEX ROWID` on LOAN_PAYMENT after the covering index; honest note that `DISPLAY_CURSOR` was not usable (`User has no SELECT privilege on V$SESSION`).
- B2: 101 25000→24500, 102 8000→8500; errors −20010…−20014 etc. B3: 25000→24880; errors −20015…−20019, −20013, −20010.
- B4: Payment_IDs 1016/1017/1020; 7500 PARTIAL, 7200 OVERDUE, 0 PAID; balances 24500/24200/17000. B5: 1027 (15000, balance 7000), then 14000/balance 6000.
- B6/B7: demo account 1000 (901) 3 audit rows; B7 Audit_ID 10 (102: 8000→23000, +15000); 16 transactions; BUSINESS_ID ≥ 1000.
- B9: before `INDEX SKIP SCAN` Cost 3 on `IX_LP_OVERDUE_COVER`; after `INDEX RANGE SCAN` Cost 2 on `IX_LOAN_PAYMENT_CUST_DATE`, no SORT; customer 1 → 6 rows, customer 2 → 4 rows.
- B11: `ORA-00060`, pause 12 s, lock order fixed ascending (101 then 102), balances 101=24800, 102=8200 after the correct demo; outputs include session A/B naive files.
- A7: ORA-00990, ORA-00942, ORA-01031, ORA-41900; 4 positive tests. A8: sequence 17/18→19, archived 13–17, run from CDB root (ORA-65040 inside PDB). A2: 2 control files, controlfile_sequence# 1372, 43 sections, ORA-12514 while mounted then OPEN. A3: 1536/832/512/448/128/80/16 etc.
- A10: 10 tables / 67 columns / 77 comments; P10 U4 R15 C74 (18 named CHECK + 56 NOT NULL); 47 named constraints; 9 identity columns starting 1000; 16/16 tests pass.
- A9: final Data Pump `SYS_EXPORT_SCHEMA_01` completed; 11 tables incl. AUDIT_LOG (6 rows) and TRANSACTION (16 rows); dump 1,183,744 bytes ≈ 1.13 MB; elapsed 44 s; includes FUNCTION/PROCEDURE/VIEW/TRIGGER; segments TABLE 11 / 0.69 MB, INDEX 17 / 1.06 MB, LOBINDEX 2 / 0.13 MB, LOBSEGMENT 2 / 0.5 MB; 0 outside HOMEWORKTS. **RMAN was not executed** (slim image `gvenzl/oracle-free:23.9-slim` lacks the `rman` binary) — the report already discloses this honestly; keep the disclosure unless a real log exists.

## 7. Residual caveats (do not "fix" by inventing data)

- RMAN log `outputs/02_muhammad/A9_rman_backup.log` does not exist; script is ready and the report states this honestly. Do not fabricate a log.
- B10 `DISPLAY_CURSOR` could not run (no `SELECT` on `V$SESSION`); report uses `EXPLAIN PLAN` and says so. Keep honest.
- B9 "before" plan is `INDEX SKIP SCAN` Cost 3 (due to the covering index `IX_LP_OVERDUE_COVER` existing), after is `INDEX RANGE SCAN` Cost 2. Keep honest.
- Some table cells with long paths may wrap mid-token (cosmetic); only fix if you find it ugly and safe (e.g., widen columns).
- `report/assets/erd.png` is already generated and reviewed; regenerate only if you change the schema (you should not).

## 8. Final delivery steps

1. Ensure final files exist: `report/System-Management-Bank-Report.docx`, `report/System-Management-Bank-Report.pdf` (if Word/LibreOffice available), `report/qa_report.py`, all `report/content/*.md`, scripts and assets.
2. Write `handoff/06-osama-G6-DONE.md` (Arabic or English) containing:
   - deliverables + final page count and object counts (figures/tables/code blocks);
   - tooling/environment used (Python version, Word or LibreOffice, how TOC/PDF was finalized);
   - automated QA results (each check PASS + key numbers);
   - page-by-page visual review log: ranges reviewed, issues found, fixes applied, final clean pass; note any residual cosmetic warnings;
   - residual caveats (RMAN, DISPLAY_CURSOR, B9, RMAN pending, any missing tooling pass);
   - commit hash(es).
3. Update `README.md` status row 6 to something like:
   `| 6 | Osama | G6 — final rebuild + Arabic report | ✅ Done (2026-12-26) — final Arabic report DOCX + PDF (N pages) in report/; see handoff/06-osama-G6-DONE.md |`
   and optionally mention the report pipeline (`report/build_report.py`, `report/export_pdf.ps1`, `report/fix_toc.py`, `report/qa_report.py`, `report/content/`).
4. Commit everything on `main`:
   ```bash
   git add -A
   git commit -m "feat(step-6): Osama - final Arabic report (G6)"
   git push origin main
   ```
   (If push is unavailable in your sandbox, state that and provide the commit + changed files or a bundle.)
5. Reply to the user with: what was generated, page count, QA summary (automated + visual), fixes made, remaining caveats, and whether/when push succeeded.

## 9. Quick sanity commands

```bash
# text dump of any page (0-based index)
python - <<'PY'
import pypdfium2 as pdfium
pdf = pdfium.PdfDocument("report/System-Management-Bank-Report.pdf")
print("pages:", len(pdf))
print(pdf[0].get_textpage().get_text_range()[:500])
PY

# list object counts from the DOCX
python - <<'PY'
from docx import Document
d = Document("report/System-Management-Bank-Report.docx")
print("paragraphs", len(d.paragraphs), "tables", len(d.tables), "images", len(d.inline_shapes))
PY
```

Good luck — keep the report faithful to the canonical outputs and the identity rules, and make the final visual pass genuinely page-by-page.
