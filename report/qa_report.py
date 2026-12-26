#!/usr/bin/env python3
"""Automated QA suite for System-Management-Bank-Report (DOCX + PDF + Markdown).

Reopens the built DOCX and PDF artifacts plus all ``report/content/*.md`` files
and runs 10 verification checks, printing PASS/FAIL per check with exact counts
and diagnostics.

Usage:
    python3 report/qa_report.py
"""
from __future__ import annotations

import re
import sys
import unicodedata
from pathlib import Path

import pypdfium2 as pdfium
from docx import Document

ROOT = Path(__file__).resolve().parent.parent
DOCX_PATH = ROOT / "report" / "System-Management-Bank-Report.docx"
PDF_PATH = ROOT / "report" / "System-Management-Bank-Report.pdf"
CONTENT_DIR = ROOT / "report" / "content"

AR_DIACRITICS_RE = re.compile(r"[\u0640\u064B-\u065F\u0670\u200E\u200F\u202A-\u202E]")
ALEF_RE = re.compile(r"[أإآٱ]")
TASK_IDS = [f"A{i}" for i in range(1, 11)] + [f"B{i}" for i in range(1, 12)]
MEMBER_NAMES = ["أسامة", "محمد", "علاء", "ياسين", "أمجد"]


def norm_ar(text: str) -> str:
    """Normalize Arabic/Latin text for robust matching against PDF extraction."""
    s = unicodedata.normalize("NFKC", text)
    s = AR_DIACRITICS_RE.sub("", s)
    # Fix common PDF visual-order lam-alef ligature extraction artifacts (e.g. علاء -> عالء)
    s = s.replace("عالء", "علاء")
    s = s.replace("األ", "الأ").replace("اإل", "الإ").replace("اآل", "الآ")
    s = s.replace("لال", "للا")
    s = ALEF_RE.sub("ا", s)
    s = re.sub(r"\s+", " ", s)
    return s.strip()


def match_ar(needle: str, haystack: str) -> bool:
    return norm_ar(needle) in norm_ar(haystack)


def extract_pdf_pages(pdf_path: Path) -> list[str]:
    pdf = pdfium.PdfDocument(str(pdf_path))
    pages = []
    for i in range(len(pdf)):
        tp = pdf[i].get_textpage()
        pages.append(tp.get_text_range())
    return pages


def main() -> int:
    results: list[tuple[str, bool, str]] = []

    def record(name: str, ok: bool, detail: str) -> None:
        results.append((name, ok, detail))
        status = "PASS" if ok else "FAIL"
        print(f"[{status}] {name}: {detail}")

    # 1. DOCX integrity
    if not DOCX_PATH.exists():
        record("1. DOCX integrity", False, f"Missing {DOCX_PATH}")
        return 1
    docx_size = DOCX_PATH.stat().st_size
    doc = Document(str(DOCX_PATH))
    headings = [
        (p.style.name, p.text.strip())
        for p in doc.paragraphs
        if (p.style.name or "").startswith("Heading") and p.text.strip()
    ]
    docx_ok = (
        docx_size > 1_000_000
        and len(doc.paragraphs) > 1000
        and len(doc.tables) >= 50
        and len(doc.inline_shapes) >= 50
        and len(headings) >= 40
    )
    record(
        "1. DOCX integrity",
        docx_ok,
        f"size={docx_size:,} bytes ({docx_size/1024/1024:.2f} MB), "
        f"paragraphs={len(doc.paragraphs)}, tables={len(doc.tables)}, "
        f"images={len(doc.inline_shapes)}, headings={len(headings)}",
    )

    # 2. PDF integrity
    if not PDF_PATH.exists():
        record("2. PDF integrity", False, f"Missing {PDF_PATH}")
        return 1
    pdf_size = PDF_PATH.stat().st_size
    pdf_pages = extract_pdf_pages(PDF_PATH)
    total_pages = len(pdf_pages)
    empty_pages = [i + 1 for i, t in enumerate(pdf_pages) if len(t.strip()) < 10]
    pdf_ok = total_pages > 0 and pdf_size > 1_000_000 and len(empty_pages) == 0
    record(
        "2. PDF integrity",
        pdf_ok,
        f"size={pdf_size:,} bytes ({pdf_size/1024/1024:.2f} MB), "
        f"pages={total_pages}, empty_pages={empty_pages}",
    )

    full_pdf_text = "\n".join(pdf_pages)
    cover_text = pdf_pages[0] if pdf_pages else ""

    # 3. All 21 task IDs present in DOCX headings & PDF pages
    missing_docx_tasks = []
    task_heading_map: dict[str, str] = {}
    for tid in TASK_IDS:
        pat = re.compile(rf"(?:^|\b){tid}(?:\b|\s|—|-)")
        found = [txt for _, txt in headings if pat.search(txt)]
        if not found:
            missing_docx_tasks.append(tid)
        else:
            task_heading_map[tid] = found[0]

    # Locate each task's actual body page in PDF (skipping TOC pages 1..5)
    task_pdf_pages: dict[str, int] = {}
    for tid in TASK_IDS:
        # In PDF RTL extraction, "A1 —" can appear as "1A —" or "A1 —"
        m_num = re.match(r"([AB])(\d+)", tid)
        letter, num = m_num.group(1), m_num.group(2)
        pat_fwd = re.compile(rf"(?:^|\s){letter}{num}\s*[—\-]")
        pat_rev = re.compile(rf"(?:^|\s){num}{letter}\s*[—\-]")
        pat_rev2 = re.compile(rf"[—\-]\s*{letter}{num}(?:\s|$)")
        for idx in range(5, total_pages):
            lines = [ln.strip() for ln in pdf_pages[idx].splitlines()]
            if any(pat_fwd.search(ln) or pat_rev.search(ln) or pat_rev2.search(ln) for ln in lines):
                task_pdf_pages[tid] = idx + 1
                break

    missing_pdf_tasks = [t for t in TASK_IDS if t not in task_pdf_pages]
    tasks_ok = not missing_docx_tasks and not missing_pdf_tasks
    record(
        "3. All 21 task IDs in headings",
        tasks_ok,
        f"docx_found={21-len(missing_docx_tasks)}/21, pdf_found={21-len(missing_pdf_tasks)}/21"
        + (f", missing_docx={missing_docx_tasks}" if missing_docx_tasks else "")
        + (f", missing_pdf={missing_pdf_tasks}" if missing_pdf_tasks else ""),
    )

    # 4. Identity strings present
    required_cover = [
        "جامعة دمشق",
        "كلية الهندسة المعلوماتية",
        "قسم هندسة البرمجيات ونظم المعلومات",
        "رنيم قطيط",
        "System Management Bank",
        "أسامة",
        "محمد",
        "علاء",
        "ياسين",
        "أمجد",
    ]
    missing_id = [s for s in required_cover if not match_ar(s, cover_text)]
    has_year = ("2026" in cover_text and "2027" in cover_text)
    if not has_year:
        missing_id.append("2026–2027")
    record(
        "4. Identity strings on cover",
        len(missing_id) == 0,
        "all required identity strings & 5 names & 2026-2027 present"
        if not missing_id
        else f"missing: {missing_id}",
    )

    # 5. Forbidden strings = 0 (PDF + DOCX + all content/*.md)
    forbidden = [
        "Arab International",
        "AIU",
        "الجامعة العربية الدولية",
        "Informatics Engineering",
        "العربية الدولية",
        "تاريخ المقابلة",
        "موعد المقابلة",
        "interview date",
        "???",
        "\ufffd",
    ]
    forbidden_hits: list[str] = []
    # Check PDF
    for idx, ptxt in enumerate(pdf_pages):
        for fstr in forbidden:
            if fstr.lower() in ptxt.lower():
                forbidden_hits.append(f"PDF p.{idx+1}: {fstr!r}")
    # Check DOCX paragraphs & tables
    docx_all_text = "\n".join(p.text for p in doc.paragraphs)
    for tbl in doc.tables:
        for row in tbl.rows:
            for cell in row.cells:
                docx_all_text += "\n" + cell.text
    for fstr in forbidden:
        if fstr.lower() in docx_all_text.lower():
            forbidden_hits.append(f"DOCX: {fstr!r}")
    # Check content/*.md
    for md_file in sorted(CONTENT_DIR.glob("*.md")):
        md_txt = md_file.read_text(encoding="utf-8")
        for fstr in forbidden:
            if fstr.lower() in md_txt.lower():
                forbidden_hits.append(f"{md_file.name}: {fstr!r}")

    record(
        "5. Forbidden strings = 0",
        len(forbidden_hits) == 0,
        "0 hits across PDF, DOCX, and report/content/*.md"
        if not forbidden_hits
        else f"{len(forbidden_hits)} hits: {forbidden_hits[:10]}",
    )

    # 6. Footers: every page 2..N contains "صفحة <page> من <total>"
    bad_footers: list[int] = []
    cover_has_footer = bool(re.search(r"صفحة\s+\d+\s+من\s+\d+", cover_text))
    for i in range(1, total_pages):
        pnum = i + 1
        txt = pdf_pages[i]
        # Accept normal or RTL-flipped numeric extraction
        pat1 = f"صفحة {pnum} من {total_pages}"
        pat2 = f"{total_pages} من {pnum} صفحة"
        if pat1 not in txt and pat2 not in txt:
            bad_footers.append(pnum)
    footer_ok = (not cover_has_footer) and len(bad_footers) == 0
    record(
        "6. Page footers (pages 2..N)",
        footer_ok,
        f"cover_footer={cover_has_footer}, verified={total_pages - 1 - len(bad_footers)}/{total_pages - 1}"
        + (f", mismatched_pages={bad_footers[:10]}" if bad_footers else ""),
    )

    # 7. TOC populated and matches actual heading pages
    toc_entries: list[tuple[str, int]] = []
    for p in doc.paragraphs:
        st = (p.style.name or "").lower().strip()
        if st in ("toc 1", "toc 2", "toc 3"):
            m = re.search(r"\t(\d+)\s*$", p.text)
            if m:
                title = p.text[: m.start()].strip()
                toc_entries.append((title, int(m.group(1))))

    # Verify key TOC entries against actual PDF pages
    toc_checks = [
        ("المقدمة ونظرة عامة", "المقدمة ونظرة عامة"),
        ("الفصل الأول", "الفصل الأول"),
        ("A1 —", "A1"),
        ("A10 —", "A10"),
        ("الفصل الثاني", "الفصل الثاني"),
        ("B1 —", "B1"),
        ("B6 —", "B6"),
        ("الفصل الثالث", "الفصل الثالث"),
        ("B10 —", "B10"),
        ("الفصل الرابع", "الفصل الرابع"),
        ("B11 —", "B11"),
        ("الفصل الخامس", "الفصل الخامس"),
        ("الخاتمة والدروس", "الخاتمة والدروس"),
        ("ملحق أ —", "ملحق أ"),
        ("ملحق ب —", "ملحق ب"),
        ("ملحق ج —", "ملحق ج"),
    ]
    toc_mismatches = []
    toc_verified = 0
    for needle, pdf_needle in toc_checks:
        matched_toc = [(t, pg) for t, pg in toc_entries if match_ar(needle, t)]
        if not matched_toc:
            toc_mismatches.append(f"not in TOC: {needle}")
            continue
        toc_title, toc_pg = matched_toc[0]
        if toc_pg < 1 or toc_pg > total_pages:
            toc_mismatches.append(f"{needle}: invalid page {toc_pg}")
            continue
        actual_txt = pdf_pages[toc_pg - 1]
        # For task IDs, also check reversed extraction like 1A / 10A
        ok_match = match_ar(pdf_needle, actual_txt)
        if not ok_match and re.fullmatch(r"[AB]\d+", pdf_needle):
            rev = pdf_needle[1:] + pdf_needle[0]
            ok_match = rev in actual_txt
        if ok_match:
            toc_verified += 1
        else:
            toc_mismatches.append(f"{needle} -> TOC p.{toc_pg} not found on that page")

    toc_ok = len(toc_entries) >= 50 and len(toc_mismatches) == 0
    record(
        "7. TOC populated & page-verified",
        toc_ok,
        f"entries={len(toc_entries)}, spot_checks_matched={toc_verified}/{len(toc_checks)}"
        + (f", mismatches={toc_mismatches}" if toc_mismatches else ""),
    )

    # 8. Numbering continuity (figures / tables / code blocks)
    fig_nums: list[int] = []
    tbl_nums: list[int] = []
    code_nums: list[int] = []
    for p in doc.paragraphs:
        t = p.text.strip()
        m = re.match(r"^شكل\s+(\d+)\s*[:：]", t)
        if m:
            fig_nums.append(int(m.group(1)))
        m = re.match(r"^جدول\s+(\d+)\s*[:：]", t)
        if m:
            tbl_nums.append(int(m.group(1)))
        m = re.match(r"^كود\s+(\d+)\s*[:：]", t)
        if m:
            code_nums.append(int(m.group(1)))

    def is_seq(nums: list[int]) -> bool:
        return len(nums) > 0 and nums == list(range(1, len(nums) + 1))

    seq_ok = is_seq(fig_nums) and is_seq(tbl_nums) and is_seq(code_nums)
    record(
        "8. Caption numbering continuity",
        seq_ok,
        f"figures=1..{max(fig_nums) if fig_nums else 0} (count={len(fig_nums)}, seq={is_seq(fig_nums)}), "
        f"tables=1..{max(tbl_nums) if tbl_nums else 0} (count={len(tbl_nums)}, seq={is_seq(tbl_nums)}), "
        f"codes=1..{max(code_nums) if code_nums else 0} (count={len(code_nums)}, seq={is_seq(code_nums)})",
    )

    # 9. Team-name placement (no member names in headings or chapter map tables)
    heading_name_hits: list[str] = []
    for st, txt in headings:
        # Allowed headings: none actually need member names
        for nm in MEMBER_NAMES:
            if nm in txt:
                heading_name_hits.append(f"{st}: {txt}")

    # Check tables outside the team distribution section (first 3 tables are cover/team/outputs/gates)
    # Specifically check chapter task-map tables (any table whose header has "المهمة" or "المسؤول" or "المالك")
    table_name_hits: list[str] = []
    for ti, tbl in enumerate(doc.tables):
        hdr = " | ".join(c.text.strip() for c in tbl.rows[0].cells) if tbl.rows else ""
        # Skip the required "توزيع العمل والفريق" tables (tables 0..3: cover/team/deliverables/gates)
        if any(k in hdr for k in ("العضو", "المسؤول", "البوابة", "بوابة")):
            # Verify this is indeed in the team section (first 5 tables)
            if ti > 4:
                table_name_hits.append(f"Table #{ti+1} has owner/member header: {hdr[:80]}")
        else:
            # Check if any chapter map table accidentally lists member names in Arabic
            if "المهمة" in hdr or "الملف" in hdr:
                for ri, row in enumerate(tbl.rows[1:], start=2):
                    rtxt = " ".join(c.text for c in row.cells)
                    for nm in MEMBER_NAMES:
                        if nm in rtxt:
                            table_name_hits.append(f"Table #{ti+1} row {ri}: {nm}")

    names_ok = len(heading_name_hits) == 0 and len(table_name_hits) == 0
    record(
        "9. Team-name placement rule",
        names_ok,
        "0 member names in headings or non-team tables"
        if names_ok
        else f"headings={heading_name_hits}, tables={table_name_hits}",
    )

    # 10. Key reference values present in PDF text
    ref_checks = [
        ("23000", ["23000", "23,000"]),
        ("-2600", ["-2600", "−2600", "2600-"]),
        ("23500", ["23500", "23,500"]),
        ("17700", ["17700", "17,700"]),
        ("7600", ["7600", "7,600"]),
        ("5000", ["5000", "5,000"]),
        ("ORA-00060", ["ORA-00060", "00060-ORA"]),
        ("ORA-02391", ["ORA-02391", "02391-ORA"]),
        ("ORA-41900", ["ORA-41900", "41900-ORA"]),
        ("ORA-00990", ["ORA-00990", "00990-ORA"]),
        ("ORA-65040", ["ORA-65040", "65040-ORA"]),
        ("1,183,744", ["1,183,744", "1183744"]),
        ("Cost", ["Cost"]),
    ]
    missing_refs = []
    for label, variants in ref_checks:
        if not any(v in full_pdf_text for v in variants):
            missing_refs.append(label)

    record(
        "10. Key reference values in PDF",
        len(missing_refs) == 0,
        f"found {len(ref_checks)-len(missing_refs)}/{len(ref_checks)} reference values"
        + (f", missing={missing_refs}" if missing_refs else ""),
    )

    print("\n--- Summary ---")
    passed = sum(1 for _, ok, _ in results if ok)
    print(f"Passed {passed}/{len(results)} checks.")
    print("\nTask page map (PDF):")
    for tid in TASK_IDS:
        print(f"  {tid}: p.{task_pdf_pages.get(tid, '?')}")

    return 0 if passed == len(results) else 2


if __name__ == "__main__":
    sys.exit(main())