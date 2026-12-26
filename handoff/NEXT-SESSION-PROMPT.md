# NEXT SESSION PROMPT — G6 Arabic report: autonomous iterative polish

You are taking over the final polish (G6) of the **System Management Bank** university report (Oracle Database 23ai Free course project) in `D:\projects\db-bank-system` (branch `main`, public repo `https://github.com/osama784/db-bank-system`).

The user has enabled **orchestrator mode** and **goal mode** for this session. Do not worry about orchestrator's generic instructions; follow this prompt's protocol instead.

## 0. Your goal and working style

Inspect the whole report repeatedly, find real issues, fix them at the source, rebuild, and keep iterating until the report is clean and polished. The user will join occasionally with their own notes; apply them and verify no regressions.

**Critical orchestration rule — protect your context:**
- **You (the lead agent) must NOT render, open, or look at page screenshots/images yourself.** Never run a visual pass in the main context.
- Delegate all visual inspection to **subagents** in small batches (about 10–14 pages per subagent). Each subagent renders its own assigned pages with `pypdfium2` to a temp folder outside the repo, looks at them one by one with its vision capability, and returns a **concise structured findings report** (page number, issue, severity, suggested fix, or "OK").
- You own all edits, builds, automation checks, delegation, synthesis, commits. Subagents only review (read-only) — do not let them edit the report unless you deliberately split a well-scoped task.
- Use goal mode to continue looping autonomously: audit → delegate → fix → rebuild → QA → delegate re-review of changed pages → full-document pass → repeat. Stop when a full delegated pass is clean, automated QA is green, and the user has no pending notes; then update the DONE note and deliver.

## 1. Read these first (in the repo)

- `handoff/06-osama-REPORT-HANDOFF.md` — original G6 requirements, identity rules, reference values, review checklist.
- `handoff/G6-ONLINE-AGENT-BRIEF.md` — pipeline & QA protocol.
- `handoff/06_osama_g6_done.md` — previous DONE note (partially outdated: it still mentions 214 pages and old structure; update at the end).
- `report/build_report.py`, `report/export_pdf.ps1`, `report/fix_toc.py`, `report/qa_report.py`.
- `report/content/*.md` — master Arabic content (9 files, reading order 00→08).

## 2. Current state (baseline you start from)

- Built report: `report/System-Management-Bank-Report.docx` + `.pdf` — **207 pages**, 73 figures, 57 tables, 66 code blocks, 65 TOC entries; `python report/qa_report.py` = 10/10 PASS.
- Content already includes these user-requested changes (do NOT regress them):
  - **Full student names** (cover, work-distribution table, outputs table, closing thanks, docx metadata): أسامة مازن الدوجي — محمد عمر ذي النون — علاء الدين خليل غباش — محمد ياسين عامر رمضان — أمجد محمود فرج الزرعي.
  - **No team-member names next to sections/tasks**: names appear only on the cover, the team section (page 2), and the closing acknowledgment. No owner columns in task-map tables, no `(اسم)` in headings.
  - **Handoff gates removed**: no G1–G6, no gates section/table/column, no "بوابة التسليم".
  - **No external repo or file paths in the report**: no `sql/…`, `outputs/…`, `handoff/…`, `report/…`, script/output file names, "المستودع", "GitHub", "README", line-number references, or code/output columns in tables. Everything is inside the report. (Only technical Oracle artifact names inside commands/results remain, e.g. `homeworku_01.dmp`, `redo01.log`, `control01.ctl`.)
  - **Appendices now**: ملحق أ — الكود الكامل للمشروع; ملحق ب — دليل التشغيل والعرض العملي; ملحق ج — جدول الأخطاء والأكواد. (Old output index appendix and report-regeneration appendix were removed intentionally.)
  - **RTL fixes**: all table cells are base-RTL and right-aligned except headers and explicitly centred numeric columns; cover English lines are RTL-based/centred; no left-aligned body paragraphs.
- `report/qa_report.py` check 7 expects appendices أ/ب/ج; keep it aligned if headings/appendix letters change.

## 3. Hard rules (never violate)

- **Identity**: جامعة دمشق — كلية الهندسة المعلوماتية — قسم هندسة البرمجيات ونظم المعلومات; course وظيفة عملي قواعد المعطيات 2 (العام الدراسي 2026–2027); title نظام إدارة بنك — System Management Bank; supervisor المهندسة رنيم قطيط; cover logos `report/assets/Damas_univ.jpg` + `IT.png`. No student IDs, no interview/meeting date.
- **Forbidden strings anywhere**: `Arab International`, `AIU`, `الجامعة العربية الدولية`, `Informatics Engineering`, `العربية الدولية`, `تاريخ المقابلة`, `موعد المقابلة`, `interview date`, `???`, U+FFFD.
- **Canonical data**: every number/plan/error must match committed `outputs/**` (see reference values in the handoff §8.3). Never edit `outputs/**` or `sql/**`, never re-run database scripts, never fabricate a result. Keep the honest notes: RMAN not executed (slim image lacks `rman`); B10 `DISPLAY_CURSOR` lacks `V$SESSION` privilege; B9 before-plan is `INDEX SKIP SCAN` → `RANGE SCAN`; B2/B5 etc. error-code lists in Ch. 5 are exact — do not "correct" them from memory.
- Do not re-add gates, paths, per-section member names, or removed appendices.
- Do not leave Word temp lock files or review images inside the repo; keep temp renders outside (e.g. `%TEMP%\opencode\report_review\`).

## 4. Known open issue to fix first (user observation)

**Section headings look left-aligned in some places.** Investigate and fix globally:
- Ensure heading paragraphs and their styles are explicitly RTL and right-aligned at every level: `Heading 1`, `Heading 2`, `Heading 3` (plus `Subhead AR`, `TOC Heading AR`, captions and table-of-contents styles). Currently the Heading styles rely on inheritance from `Normal` for `w:bidi` and Word strips redundant direct props; some viewers may not inherit RTL for headings. Set explicit `<w:bidi w:val="1"/>` and `w:jc=right` **inside the Heading 1/2/3 and related style definitions** (via `set_style_rtl`/style XML in `setup_document` of `build_report.py`), and keep direct paragraph RTL/right in `render_heading`.
- Also verify appendix `####` headings, numbered headings `5.1…`, and TOC entries (TOC is handled by `fix_toc.py` — keep it).
- Verify in DOCX XML (all heading paragraphs/styles RTL+right) **and** delegate 2–3 sample pages with headings to a subagent to confirm visually after rebuild. Add an automated check to `qa_report.py` (headings/styles effective RTL + right).
- If the user's next notes mention other alignment/RTL oddities, apply the same style-level + paragraph-level rigor.

## 5. Build & QA commands

From the repo root (use `$env:PYTHONIOENCODING='utf-8'` in PowerShell when printing Arabic):

```powershell
python report/build_report.py
powershell -NoProfile -ExecutionPolicy Bypass -File report\export_pdf.ps1
python report/qa_report.py
```

- `build_report.py` (python-docx): writes the DOCX (~seconds); prints objects/keys/blocks. Dependencies already installed: python-docx, Pillow, pypdfium2, lxml.
- `export_pdf.ps1` needs Microsoft Word (COM). It does pass 1 (fill TOC/fields, repaginate, save) → `fix_toc.py` (sets TOC entries RTL; count printed) → pass 2 (repaginate + export PDF without regenerating TOC). Expect `OK docx=... pdf=... pages=N tocFields=1`. If Word has the DOCX open, close it first (check for `report/~$stem-Management-Bank-Report.docx`); never run Word's TOC update after `fix_toc.py` without re-running `export_pdf.ps1` end-to-end.
- `qa_report.py`: 10 checks (DOCX/PDF integrity, 21 tasks, identity, forbidden strings, footers, TOC page match, caption numbering, team-name placement, key reference values). Update it whenever structure legitimately changes; it must end 10/10 PASS.
- If you edit content or `build_report.py`, always rebuild DOCX + PDF; never deliver a DOCX whose TOC is unpopulated.

Content directives (in `report/content/*.md`): `{{COVER}} {{TOC}} {{PAGEBREAK}} {{DATADICT}} {{FIG:key|path|caption}} {{CODE:key|path|start|end|caption}} {{CODEBLOCK:key|caption}} {{TCAP:key|caption}} {{REF:key}}`; Markdown headings, lists, `>` quote boxes, pipe tables (`:---:` centres a column). The hidden `path` argument of FIG/CODE directives is not rendered — only captions are, so keep captions free of file paths. The data dictionary is auto-parsed from `sql/01_osama/02_schema.sql`; figures come from `outputs/**/*.png`; code is pulled verbatim from `sql/**`.

## 6. Delegated visual review protocol

For each full pass, split pages into batches of ~10–14 pages and launch subagents in parallel. Give each subagent this instruction (adapt batch numbers):

> You are a visual QA reviewer for an Arabic (RTL) Word/PDF report. Render PDF pages X–Y of `D:\projects\db-bank-system\report\System-Management-Bank-Report.pdf` at scale 1.5 with `pypdfium2` into a temp folder outside the repo (e.g. `C:\Users\<user>\AppData\Local\Temp\opencode\sub_review_<batch>\`), then look at **every** page image in your batch. Report concisely as a table: page, status (OK / issue), severity (high/medium/low/cosmetic), description, suggested fix. Check: RTL direction and RIGHT-aligned headings everywhere (a known open issue: headings may appear left-aligned in some places — flag any); no reversed/disconnected Arabic or tofu/?; tables RTL, columns right/centre aligned sensibly, no clipped text or ugly mid-word wraps; no text/code/table/figure overflow or clipping; figures legible, captions attached, split-figure parts numbered; no orphan headings at page bottoms; no empty pages; header `نظام إدارة بنك — System Management Bank | وظيفة عملي قواعد المعطيات 2 — العام الدراسي 2026–2027` and footer `صفحة X من Y` present/correct (cover excluded); TOC entries RTL with correct page numbers; code blocks monospace/LTR ~8pt with filename-free Arabic captions; numbers/tables consistent; identity strings only as allowed; cover design clean. Do NOT edit files. Return only the findings table + a one-line summary.

Lead workflow:
1. Run automated QA + your own structural checks (docx XML checks for RTL, heading alignment, no paths, etc.).
2. Spawn batch subagents (parallel) for a full pass (or affected pages after a fix round).
3. Merge findings, prioritise real issues (high/medium first, then cosmetic worth fixing). Fix at source in `report/content/*.md` or `report/build_report.py` (never patch the binary DOCX directly).
4. Rebuild DOCX/PDF, run QA, delegate re-review of the changed page range to a subagent; confirm clean.
5. When stable, `git add -A && git commit -m "<concise message>"` (and push `main` if credentials are available); keep iterating until the next full delegated pass is clean.

## 7. What to look for beyond the obvious

- Heading alignment/RTL at all levels (open issue above).
- Any remaining left-aligned or oddly wrapped Latin-only lines inside tables/captions/lists (paths are gone; identifiers like `HOMEWORKTS`, `IX_…`, `ORA-…` should sit right-aligned inside RTL prose).
- Typos/grammar in Arabic prose, awkward leftover phrasing from the path-removal cleanup (search for stray `()`, dangling `في/من`, `،،`, double spaces, `**:**`).
- Chapter 5 tables (tests summary, reference values, rebuild stages) after restructuring: consistency of numbers/facts with other chapters.
- Appendix transitions, headings hierarchy numbering (أ.1…, ب, ج), TOC entries (65 now).
- Page breaks: avoid headings stranded at page bottom; split figures/captions kept together; long code blocks start cleanly.
- Anything the user flags in new messages.

## 8. Wrap-up when done

- Update `handoff/06_osama_g6_done.md` (new page count, object counts, QA results, review log, residual caveats — RMAN, DISPLAY_CURSOR, B9) and `README.md` status row (page count 207+, QA).
- Final files: `report/System-Management-Bank-Report.docx`, `report/System-Management-Bank-Report.pdf`, updated `report/qa_report.py`, `report/content/*.md`, `report/build_report.py`.
- Commit and push `main` (if push unavailable, say so clearly and give the commit hash).
- Report to the user: what changed, final page/object counts, QA summary, delegated review summary, remaining caveats.
