#!/usr/bin/env python
"""Build the final Arabic report of the "System Management Bank" project (G6).

Inputs (all inside the repository):
  report/content/*.md     master Arabic content (Markdown + report directives)
  report/assets/*.png|jpg logos and the generated ERD
  sql/**                  final code (quoted verbatim in the report / appendices)
  outputs/**              canonical captured outputs (figures)
  sql/01_osama/02_schema.sql   parsed for the data-dictionary tables

Output:
  report/System-Management-Bank-Report.docx

Directives supported in the master Markdown:
  {{COVER}} {{TOC}} {{PAGEBREAK}} {{DATADICT}} {{OUTPUTINDEX}}
  {{FIG:key|path|caption}}                figure, auto-numbered "شكل N"
  {{CODE:key|path|start|end|caption}}     code block from a source file (- = whole file)
  {{TCAP:key|caption}}                    table caption (must precede a pipe table)
  {{REF:key}}                             inline cross reference (figure/table/code)
Markdown: # / ## / ### headings, **bold**, `inline code`, - / 1. lists,
> quoted question boxes, pipe tables (with :---: for centred columns).

The DOCX is complete and valid on its own; run report/export_pdf.ps1 afterwards
(Microsoft Word COM) to update the TOC/fields and export the PDF.
"""
from __future__ import annotations

import re
import sys
import tempfile
from collections import OrderedDict
from pathlib import Path

from docx import Document
from docx.enum.section import WD_SECTION
from docx.enum.style import WD_STYLE_TYPE
from docx.enum.table import WD_TABLE_ALIGNMENT, WD_ALIGN_VERTICAL
from docx.enum.text import WD_ALIGN_PARAGRAPH, WD_LINE_SPACING, WD_BREAK
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Pt, RGBColor, Emu
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
REPORT_DIR = ROOT / "report"
CONTENT_DIR = REPORT_DIR / "content"
ASSETS_DIR = REPORT_DIR / "assets"
OUT_DOCX = REPORT_DIR / "System-Management-Bank-Report.docx"
TMP_DIR = Path(tempfile.gettempdir()) / "opencode" / "report_build"
TMP_DIR.mkdir(parents=True, exist_ok=True)

CONTENT_WIDTH_CM = 17.0
FIG_WIDTH_CM = 16.4
FIG_MAX_H_CM = 22.0
CODE_MAX_COLS = 100

NAVY = "1F3864"
TEAL = "0F6B6B"
GOLD = "B08020"
GRAY = "595959"
LIGHT_GRAY = "7F7F7F"
CAPTION = "2F4858"
BORDER = "C9D3DF"
ROW_ALT = "F2F6FA"
CODE_BG = "F5F7FA"
CODE_FG = "1F2933"
INLINE_CODE_FG = "8B1E3F"
QUOTE_BG = "EAF1F8"

FONT_BODY = "Arial"
FONT_CODE = "Consolas"

# ---------------------------------------------------------------------------
# Registry of numbered objects (built in the pre-pass)
# ---------------------------------------------------------------------------
KEYS: "OrderedDict[str, dict]" = OrderedDict()
FIG_FILES: dict[str, list[tuple[Path, bool]]] = {}
_COUNTERS = {"fig": 0, "table": 0, "code": 0}
KIND_WORD = {"fig": ("شكل", "الأشكال"), "table": ("جدول", "الجداول"), "code": ("كود", "الأكواد")}


def register_key(key: str, kind: str, caption: str, count: int = 1, files=None):
    if key in KEYS:
        raise ValueError(f"duplicate key: {key}")
    _COUNTERS[kind] += count
    nums = list(range(_COUNTERS[kind] - count + 1, _COUNTERS[kind] + 1))
    KEYS[key] = {"kind": kind, "numbers": nums, "caption": caption}
    if files is not None:
        FIG_FILES[key] = files
    return nums


def _find_key_for_number(kind: str, num: int) -> str:
    for k, info in KEYS.items():
        if info["kind"] == kind and num in info["numbers"]:
            return k
    raise KeyError(num)


def resolve_refs(text: str) -> str:
    def repl(m):
        key = m.group(1).strip()
        if key not in KEYS:
            raise KeyError(f"unknown reference key: {key}")
        info = KEYS[key]
        w1, wm = KIND_WORD[info["kind"]]
        nums = info["numbers"]
        if len(nums) == 1:
            return f"{w1} {nums[0]}"
        return f"{wm} {nums[0]}–{nums[-1]}"

    return re.sub(r"\{\{REF:([^}]+)\}\}", repl, text)


# ---------------------------------------------------------------------------
# Content parsing
# ---------------------------------------------------------------------------
def split_table_row(line: str) -> list[str]:
    line = line.strip()
    if line.startswith("|"):
        line = line[1:]
    if line.endswith("|") and not line.endswith("\\|"):
        line = line[:-1]
    return [c.strip().replace("\\|", "|") for c in re.split(r"(?<!\\)\|", line)]


def parse_table(lines: list[str]):
    rows = [split_table_row(l) for l in lines]
    if len(rows) < 2:
        raise ValueError("table needs header + separator")
    sep = rows[1]
    if not all(re.fullmatch(r":?-{2,}:?", c.strip()) for c in sep):
        raise ValueError(f"bad table separator: {sep}")
    aligns = []
    for c in sep:
        c = c.strip()
        if c.startswith(":") and c.endswith(":"):
            aligns.append("center")
        else:
            aligns.append("auto")
    header = rows[0]
    body = rows[2:]
    ncol = len(header)
    for r in body:
        if len(r) != ncol:
            raise ValueError(f"table row has {len(r)} cols, expected {ncol}: {r}")
    return header, aligns, body


def parse_markdown(text: str, source: str):
    blocks = []
    lines = text.replace("\r\n", "\n").split("\n")
    i = 0
    pending_table = None
    pending_code = None
    while i < len(lines):
        raw = lines[i]
        line = raw.rstrip()
        s = line.strip()
        if not s:
            i += 1
            continue
        if s.startswith("<!--"):
            while i < len(lines) and "-->" not in lines[i]:
                i += 1
            i += 1
            continue
        if s == "---":
            i += 1
            continue
        # fenced raw code block (must follow a CODEBLOCK directive)
        if s.startswith("```"):
            if pending_code is None:
                raise ValueError(f"{source}: fenced code without CODEBLOCK caption: {s}")
            if pending_table is not None:
                raise ValueError(f"{source}: TCAP without table: {pending_table[0]}")
            lang = s[3:].strip()
            i += 1
            code_lines = []
            while i < len(lines) and not lines[i].strip().startswith("```"):
                code_lines.append(lines[i].rstrip("\r"))
                i += 1
            if i >= len(lines):
                raise ValueError(f"{source}: unterminated code fence")
            i += 1
            blocks.append({"type": "rawcode", "key": pending_code[0], "caption": pending_code[1],
                           "lang": lang, "lines": code_lines, "src": source})
            pending_code = None
            continue
        if pending_code is not None:
            raise ValueError(f"{source}: CODEBLOCK without fenced block: {pending_code[0]}")
        # headings
        m = re.match(r"^(#{1,4})\s+(.*)$", s)
        if m:
            if pending_table is not None:
                raise ValueError(f"{source}: TCAP without table: {pending_table[0]}")
            level = len(m.group(1))
            btype = "plainhead" if level == 4 else f"h{level}"
            blocks.append({"type": btype, "text": m.group(2).strip(), "src": source})
            i += 1
            continue
        # directives on their own line
        if s.startswith("{{") and s.endswith("}}"):
            inner = s[2:-2]
            kind, _, rest = inner.partition(":")
            kind = kind.strip()
            if kind == "FIG":
                parts = [p.strip() for p in rest.split("|")]
                if len(parts) < 3:
                    raise ValueError(f"bad FIG directive: {s}")
                key, path, caption = parts[0], parts[1], parts[2]
                width = float(parts[3]) if len(parts) > 3 and parts[3] else None
                blocks.append({"type": "fig", "key": key, "path": path, "caption": caption,
                               "width": width, "src": source})
            elif kind == "CODE":
                parts = [p.strip() for p in rest.split("|", 4)]
                if len(parts) != 5:
                    raise ValueError(f"bad CODE directive: {s}")
                key, path, start, end, caption = parts
                blocks.append({"type": "code", "key": key, "path": path,
                               "start": None if start in ("-", "") else int(start),
                               "end": None if end in ("-", "") else int(end),
                               "caption": caption, "src": source})
            elif kind == "TCAP":
                if pending_table is not None:
                    raise ValueError(f"{source}: two TCAP in a row: {rest}")
                key, _, caption = rest.partition("|")
                pending_table = (key.strip(), caption.strip())
                # do not emit yet; attach to the following table
            elif kind == "CODEBLOCK":
                if pending_code is not None:
                    raise ValueError(f"{source}: two CODEBLOCK in a row: {rest}")
                key, _, caption = rest.partition("|")
                pending_code = (key.strip(), caption.strip())
            elif kind == "REF":
                blocks.append({"type": "p", "text": s, "src": source})
            elif kind in ("COVER", "TOC", "PAGEBREAK", "DATADICT", "OUTPUTINDEX"):
                if pending_table is not None:
                    raise ValueError(f"{source}: TCAP without table: {pending_table[0]}")
                blocks.append({"type": kind.lower(), "src": source})
            else:
                raise ValueError(f"{source}: unknown directive: {s}")
            i += 1
            continue
        # quoted block (consecutive > lines)
        if s.startswith(">"):
            if pending_table is not None:
                raise ValueError(f"{source}: TCAP without table: {pending_table[0]}")
            paras = []
            cur = []
            while i < len(lines) and lines[i].strip().startswith(">"):
                q = lines[i].strip()[1:]
                if q.startswith(" "):
                    q = q[1:]
                q = q.rstrip()
                if not q.strip():
                    if cur:
                        paras.append(" ".join(cur).strip())
                        cur = []
                else:
                    cur.append(q.strip())
                i += 1
            if cur:
                paras.append(" ".join(cur).strip())
            for p in paras:
                blocks.append({"type": "quote", "text": p, "src": source})
            continue
        # table
        if s.startswith("|"):
            if pending_table is None:
                raise ValueError(f"{source}: table without TCAP caption: {s[:80]}")
            tlines = []
            while i < len(lines) and lines[i].strip().startswith("|"):
                tlines.append(lines[i])
                i += 1
            header, aligns, body = parse_table(tlines)
            blocks.append({"type": "table", "key": pending_table[0], "caption": pending_table[1],
                           "rows": [header] + body, "aligns": aligns, "src": source})
            pending_table = None
            continue
        if pending_table is not None:
            raise ValueError(f"{source}: TCAP without table: {pending_table[0]}")
        # lists
        mb = re.match(r"^(\s*)[-*]\s+(.*)$", raw)
        if mb:
            indent = len(mb.group(1).replace("\t", "  "))
            blocks.append({"type": "li", "level": indent // 2, "ordered": False,
                           "marker": "•", "text": mb.group(2).strip(), "src": source})
            i += 1
            continue
        mn = re.match(r"^(\s*)(\d+)[.)]\s+(.*)$", raw)
        if mn:
            indent = len(mn.group(1).replace("\t", "  "))
            blocks.append({"type": "li", "level": indent // 2, "ordered": True,
                           "marker": mn.group(2) + ".", "text": mn.group(3).strip(), "src": source})
            i += 1
            continue
        # paragraph (join consecutive plain lines)
        para = [s]
        i += 1
        while i < len(lines):
            nxt = lines[i].strip()
            if (not nxt or nxt.startswith(("#", ">", "|", "- ", "* ", "{{", "---"))
                    or re.match(r"^\d+[.)]\s", nxt)):
                break
            para.append(nxt)
            i += 1
        blocks.append({"type": "p", "text": " ".join(para), "src": source})
    if pending_table is not None:
        raise ValueError(f"{source}: TCAP without table: {pending_table[0]}")
    if pending_code is not None:
        raise ValueError(f"{source}: CODEBLOCK without fenced block: {pending_code[0]}")
    return blocks


# ---------------------------------------------------------------------------
# Dynamic sections: data dictionary + outputs index
# ---------------------------------------------------------------------------
def parse_data_dictionary():
    schema = (ROOT / "sql" / "01_osama" / "02_schema.sql").read_text(encoding="utf-8")
    comments = {}
    for m in re.finditer(r"COMMENT\s+ON\s+COLUMN\s+(\w+)\.(\w+)\s+IS\s+'((?:[^']|'')*)'\s*;", schema):
        comments[(m.group(1).upper(), m.group(2).upper())] = m.group(3).replace("''", "'")
    table_comments = {}
    for m in re.finditer(r"COMMENT\s+ON\s+TABLE\s+(\w+)\s+IS\s+'((?:[^']|'')*)'\s*;", schema):
        table_comments[m.group(1).upper()] = m.group(2).replace("''", "'")

    tables = OrderedDict()
    for m in re.finditer(r"CREATE TABLE (\w+) \((.*?)\n\);", schema, re.S):
        tname = m.group(1).upper()
        body = m.group(2)
        cols = []
        for line in body.split("\n"):
            s = line.strip()
            if not s or s.upper().startswith("CONSTRAINT"):
                continue
            cm = re.match(r"^(\w+)\s+(.+?)(,)?$", s)
            if not cm:
                continue
            col, rest = cm.group(1), cm.group(2)
            tm = re.match(r"^([A-Z0-9_]+(?:\s*\([^)]*\))?)", rest)
            ctype = tm.group(1).replace(" ", "") if tm else rest
            identity = "GENERATED BY DEFAULT ON NULL AS IDENTITY" in rest.upper()
            if identity:
                sm = re.search(r"START WITH\s+(\d+)", rest)
                ctype += f" IDENTITY({sm.group(1) if sm else '?'})"
            not_null = "NOT NULL" in rest.upper() or "PRIMARY KEY" in rest.upper()
            cons = []
            cname = re.search(r"CONSTRAINT\s+(\w+)", rest)
            if "PRIMARY KEY" in rest.upper():
                cons.append("PK " + (cname.group(1) if cname else ""))
            elif cname:
                cons.append(cname.group(1))
            elif "UNIQUE" in rest.upper():
                cons.append("UNIQUE")
            if not_null:
                cons.append("NOT NULL")
            if "REFERENCES" in rest.upper():
                ref = re.search(r"REFERENCES\s+(\w+)\s*\((\w+)\)", rest)
                if ref:
                    cons.append(f"FK → {ref.group(1)}.{ref.group(2)}")
            cols.append((col, ctype, "، ".join(dict.fromkeys(cons)), comments.get((tname, col.upper()), "")))
        tables[tname] = {"comment": table_comments.get(tname, ""), "cols": cols}
    return tables


AR_TABLE_NAMES = {
    "BRANCH": "الفروع",
    "EMPLOYEE": "الموظفون",
    "CUSTOMER": "العملاء",
    "EXTERNAL_CUSTOMER": "العملاء الخارجيون",
    "ACCOUNT": "الحسابات",
    "CUSTOMER_ACCOUNT": "ملكية العملاء للحسابات",
    "CARD": "البطاقات",
    "LOAN": "القروض",
    "LOAN_PAYMENT": "دفعات القروض",
    "TRANSACTION": "الحركات المالية",
}


def expand_datadict(blocks):
    tables = parse_data_dictionary()
    out = []
    for b in blocks:
        if b["type"] != "datadict":
            out.append(b)
            continue
        for tname, info in tables.items():
            out.append({"type": "plainhead", "text": f"جدول `{tname}` — {AR_TABLE_NAMES.get(tname, '')} ({info['comment']})", "src": "datadict"})
            rows = [["العمود", "النوع", "القيود / المفتاح", "التعليق (COMMENT ON COLUMN)"]]
            for col, ctype, cons, comment in info["cols"]:
                rows.append([col, ctype, cons, comment])
            out.append({"type": "table", "key": f"tbl-dd-{tname.lower()}",
                        "caption": f"قاموس بيانات الجدول `{tname}`: {len(info['cols'])} أعمدة وتعليقاتها من قاموس Oracle",
                        "rows": rows,
                        "aligns": ["auto", "auto", "auto", "auto"], "src": "datadict"})
    return out


OUTPUT_DESC = {
    "A1_tablespace_created": "مخرجات A1 — تنفيذ CREATE SMALLFILE TABLESPACE والتحقق: 3 ملفات (400+300+300 = 1000 MB)، تمدد 10M وحد أقصى 2000M لكل ملف.",
    "A4_temp_default": "مخرجات A4 — المساحة المؤقتة HOMEWORKTEMP (200 MB) وجعلها الافتراضية على مستوى القاعدة.",
    "A5_profile_limits": "مخرجات A5 — قيود الـ Profile HOMEWORKPF الثمانية عشر وقيمة RESOURCE_LIMIT = TRUE.",
    "A5_lockout_proof": "إثبات A5 العملي — الحساب الاختباري HW_TEST يُقفل LOCKED(TIMED) بعد 3 محاولات خاطئة (ORA-28000) ثم يُفتح ويُحذف.",
    "A6_user_properties": "مخرجات A6 — خصائص HOMEWORKU في DBA_USERS (المساحة الافتراضية والمؤقتة والـ Profile والحالة OPEN).",
    "A6_user_quota": "مخرجات A6 — الحصة التخزينية على HOMEWORKTS: 104,857,600 بايت = 100 MB.",
    "A6_user_privs": "مخرجات A6 — الصلاحيات المباشرة وقت الخطوة 1 (3 صلاحيات: CREATE SESSION, CREATE TABLE, CREATE SEQUENCE) ولا أدوار ولا صلاحيات كائنات.",
    "A6_connect_test": "مخرجات A6 — اختبار اتصال فعلي باسم homeworku وظهور جداول المخطط العشرة.",
    "A6_part2_grants": "مخرجات A6 (تكامل الجزء الثاني) — تنفيذ 01b_part2_grants.sql: الصلاحيات المباشرة تنتقل من 3 إلى 6 (CREATE PROCEDURE, CREATE TRIGGER, CREATE VIEW).",
    "A10_tables_list": "مخرجات A10 — الجداول العشرة وأعداد الأعمدة (67) والتعليقات (10 + 67).",
    "A10_constraints_summary": "مخرجات A10 — توزيع القيود (P=10, U=4, R=15, C=74) وقائمة القيود المسمّاة السبعة والأربعين.",
    "A10_identity_columns": "مخرجات A10 — أعمدة الهوية التسعة: GENERATED BY DEFAULT، START WITH 1000، INCREMENT BY 1.",
    "A10_constraint_tests": "مخرجات A10 — 16 اختبار سلوك: 13 حالة سلبية مرفوضة و3 حالات إيجابية مقبولة ثم ROLLBACK.",
    "seed_verification": "مخرجات البيانات التجريبية — أعداد الصفوف، مجموع نسب الملكية 1.00، فحص D15 (0 عملاء بلا حساب)، الأرصدة المرجعية، ملخص B10 وB1.",
    "A7_role_grants_setup": "مخرجات A7 — إنشاء HOMEWORK_OTHER في USERS، والجدولين، والدور HOMEWORK_ROLE، والمنح، ومنح DBMS_LOCK.",
    "A7_role_positive_tests": "مخرجات A7 — الاختبارات الإيجابية الأربعة: session_roles، SELECT/INSERT/UPDATE/DELETE، CREATE INDEX على جدول المالك، DBMS_LOCK.",
    "A7_role_negative_tests": "مخرجات A7 — الاختبارات السلبية: ORA-00942 على secret_table، ORA-01031 على ALTER، ORA-41900 على فهرس مخطط آخر، SET ROLE NONE ثم إعادة التمكين.",
    "A8_redo_before_after": "مخرجات A8 — حالة V$LOG قبل التبديل وبعده (CURRENT ينتقل وSEQUENCE# من 18 إلى 19) وسجل الأرشيف V$ARCHIVED_LOG.",
    "A9_log_mode": "مخرجات A9 — ARCHIVELOG للـ CDB وحالة PDB مفتوحة READ WRITE.",
    "A9_segments_by_tablespace": "مخرجات A9 — مقاطع HOMEWORKU (11 جدولاً، 17 فهرساً، 2 LOBINDEX، 2 LOBSEGMENT) داخل HOMEWORKTS فقط، وإنشاء الدليل والمنح.",
    "A9_datapump_export": "مخرجات A9 — سجل Data Pump النهائي (SYSTEM → SCHEMAS=HOMEWORKU): 11 جدولاً والكائنات البرمجية، dump بحجم 1,183,744 بايت خلال 44 ثانية.",
    "B8_cardinalities": "مخرجات B8 — قيم التعددية الفعلية: 7 أعمدة منخفضة التعددية مرشحة و4 أعمدة غير مرشحة.",
    "B8_bitmap_demo_plan": "مخرجات B8 — الخطة الافتراضية (FULL SCAN Cost 3) والخطة بالتلميح (BITMAP INDEX SINGLE VALUE Cost 5) والنتيجة 4 ثم حذف الفهرس التجريبي.",
    "B0_compile": "مخرجات B1–B3 — تجميع F_CUSTOMER_NET_BALANCE وP_TRANSFER_FUNDS وP_CARD_PAYMENT وTRG_TXN_CARD_CHECK: الكل VALID وUSER_ERRORS فارغ.",
    "B1_net_balance": "مخرجات B1 — صافي أرصدة العملاء الستة (23000, −2600, 23500, 17700, 7600, 5000) واختبار العميل 9999 (ORA-20001).",
    "B2_transfer_tests": "مخرجات B2 — تحويل 500 من 101 إلى 102 (24500/8500) ثم اختبارات الرفض -20010… -20014 وقيد CK_ACCOUNT_BALANCE.",
    "B3_card_tests": "مخرجات B3 — دفع 120 بالبطاقة 1 (101: 25000 → 24880) واختبارات الرفض -20015… -20019 و-20013 و-20010.",
    "B11_deadlock_error": "مخرجات B11 — الجلسة A في المسار الساذج: ORA-00060: deadlock detected while waiting for resource.",
    "B11_deadlock_trace": "مخرجات B11 — مقتطف Deadlock Graph من ملف التتبع FREE_ora_592.trc: الجلستان 211 و213 وكل منهما تنتظر قفل الأخرى.",
    "B11_fixed_transfer": "مخرجات B11 — المسار المصحح: الجلستان تنجحان بلا ORA-00060 والنتيجة النهائية 101=24800 و102=8200.",
    "B11_session_A_naive": "مخرجات B11 — لقطة الجلسة A في المسار الساذج (نص مطابق لملف B11_deadlock_error).",
    "B11_session_B_naive": "مخرجات B11 — الجلسة B في المسار الساذج تكمل التحويل 102→101 ثم تُرجع التغيير بـ ROLLBACK.",
    "B4_B5_compile": "مخرجات B4/B5 — تجميع TRG_LOAN_PAYMENT_BI والمنظور V_CUSTOMER_LOAN_PAYMENTS وقادح TRG_V_CLP_INS: الكل VALID.",
    "B4_loan_payment_tests": "مخرجات B4 — الدفعات 500/300+15/7200 (1016/1017/1020) والنتائج PARTIAL/OVERDUE/PAID والأخطاء -20020… -20026.",
    "B5_view_tests": "مخرجات B5 — إدخال دفعتين 1000 عبر المنظور (1027 ثم 1028): المتبقي 15000 ثم 14000، والحساب 102: 8000 → 7000 → 6000، واختبارات الرفض.",
    "B10_query_output": "مخرجات B10 — نتيجة تقرير المخاطر على البذرة النظيفة: ثلاثة صفوف (Loan 3 / 165، Loan 4 / 50، Loan 1 / 25).",
    "B10_explain_before": "مخرجات B10 — خطة التنفيذ قبل الفهرس المغطي: TABLE ACCESS FULL على LOAN_PAYMENT، التكلفة 11، وملاحظة DISPLAY_CURSOR (لا صلاحية على V$SESSION).",
    "B10_index_created": "مخرجات B10 — إنشاء الفهرس المغطي IX_LP_OVERDUE_COVER على (Late_Fee, Loan_ID, Customer_ID, Payment_Date) وجمع الإحصاءات.",
    "B10_explain_after": "مخرجات B10 — خطة التنفيذ بعد الفهرس: INDEX RANGE SCAN على IX_LP_OVERDUE_COVER بلا TABLE ACCESS على LOAN_PAYMENT، التكلفة 9، والخطة بالتلميح مطابقة.",
    "B10_before_after_summary": "ملخص B10 قبل/بعد (ملف Markdown مساعد).",
    "A2_controlfile_mount": "مخرجات A2 — SHUTDOWN ثم STARTUP MOUNT، ملفا التحكم، V$DATABASE، 43 قسماً في V$CONTROLFILE_RECORD_SECTION، فشل ORA-12514 ثم OPEN.",
    "A3_memory_dynamic_components": "مخرجات A3 — V$MEMORY_DYNAMIC_COMPONENTS: SGA Target 1536، buffer cache 832، PGA 512، shared pool 448، java pool 128، Shared IO 80، large pool 16 (MB).",
    "A3_sgainfo": "مخرجات A3 — V$SGAINFO: Maximum SGA 1529.02، Buffer Cache 912، Shared Pool 448، Java 128، Shared IO 80، Granule 16 (MB).",
    "A3_sga": "مخرجات A3 — V$SGA: Fixed 4.7، Variable 608، Database Buffers 912، Redo Buffers 4.32 (MB).",
    "A3_pgastat": "مخرجات A3 — V$PGASTAT: target 512، auto target 123.73، inuse 376.69، allocated 423.54، maximum 486.26، freeable 17.63 (MB).",
    "A3_memory_parameters": "مخرجات A3 — معاملات الذاكرة: sga_target وsga_max_size = 1610612736، pga_aggregate_target = 536870912، memory_target = 0.",
    "B6_compile": "مخرجات B6 — إنشاء AUDIT_LOG وقوادح التدقيق العشرة ENABLED وUSER_ERRORS فارغ.",
    "B6_account_demo": "مخرجات B6 — مثال الحساب: INSERT (رصيد 1000) وUPDATE (+250) وDELETE مع JSON منسّق قديم/جديد (Audit_ID 1–3).",
    "B6_business_flow": "مخرجات B6 — تحويل 100 ثم دفعة 500 عبر المنظور: صفوف تدقيق 4–8 ثم ROLLBACK (التدقيق معاملاتي).",
    "B7_query": "مخرجات B7 — تحويل 15000 من 101 إلى 102 ثم استعلام الزيادة > 10000: صف واحد Audit_ID=10 (102: 8000 → 23000).",
    "B9_explain_before": "مخرجات B9 — الخطة قبل الفهرس: INDEX SKIP SCAN على IX_LP_OVERDUE_COVER وTABLE ACCESS BY INDEX ROWID BATCHED وSORT، التكلفة 3.",
    "B9_index_created": "مخرجات B9 — إنشاء IX_LOAN_PAYMENT_CUST_DATE (Customer_ID, Payment_Date DESC, Payment_ID DESC) وجمع الإحصاءات.",
    "B9_explain_after": "مخرجات B9 — الخطة بعد الفهرس: INDEX RANGE SCAN على IX_LOAN_PAYMENT_CUST_DATE، التكلفة 2، واختفاء SORT ORDER BY؛ الخطة بالتلميح مطابقة.",
    "B9_query_output": "مخرجات B9 — نتائج الاستعلام: العميل 1 (6 دفعات) والعميل 2 (4 دفعات) مرتبة من الأحدث.",
}


def expand_outputindex(blocks):
    out = []
    for b in blocks:
        if b["type"] != "outputindex":
            out.append(b)
            continue
        rows = [["المجلد / الاسم الأساسي", "الملفات", "الوصف"]]
        outdir = ROOT / "outputs"
        seen = set()
        missing_desc = []
        for d in sorted(p for p in outdir.iterdir() if p.is_dir()):
            files = sorted(d.iterdir())
            bases = OrderedDict()
            for f in files:
                if f.is_file():
                    bases.setdefault(f.stem, []).append(f.suffix.lower().lstrip("."))
            for base, exts in bases.items():
                seen.add(base)
                desc = OUTPUT_DESC.get(base)
                if desc is None:
                    missing_desc.append(f"{d.name}/{base}")
                    desc = ""
                exts_s = " / ".join("." + e for e in exts)
                rows.append([f"{d.name} / {base}", exts_s, desc])
        if missing_desc:
            raise ValueError(f"outputs without description: {missing_desc}")
        extra = sorted(set(OUTPUT_DESC) - seen)
        if extra:
            raise ValueError(f"OUTPUT_DESC entries with no file: {extra}")
        out.append({"type": "table", "key": "tbl-outputs",
                    "caption": "فهرس ملفات المخرجات الحقيقية في المجلد `outputs/` (54 مجموعة مخرجات)",
                    "rows": rows, "aligns": ["auto", "center", "auto"], "src": "outputindex"})
    return out


# ---------------------------------------------------------------------------
# Figure slicing
# ---------------------------------------------------------------------------
def slice_figure(path: Path, width_cm: float, max_h_cm: float, key: str):
    """Return list of (file_path, is_slice). Long figures are cut at white gaps."""
    im = Image.open(path).convert("RGB")
    w, h = im.size
    if width_cm * h / w <= max_h_cm:
        return [(path, False)]
    max_h_px = int(max_h_cm / width_cm * w)
    gray = im.convert("L")
    # average brightness per row (1 x H image)
    row_avg = list(gray.resize((1, h), Image.BOX).getdata())
    white = [v >= 250 for v in row_avg]
    n = max(1, int((h + max_h_px * 0.94 - 1) // (max_h_px * 0.94)))
    target_h = h / n
    pieces = []
    start = 0
    for k in range(n - 1):
        target = int(start + target_h)
        lo = max(start + int(target_h * 0.62), start + 1)
        hi = min(start + max_h_px, target + int(target_h * 0.25))
        best = None
        y = lo
        while y < hi:
            if white[y]:
                y0 = y
                while y < hi and white[y]:
                    y += 1
                y1 = y
                length = y1 - y0
                if length >= 3:
                    cand = (y0 + y1) // 2
                    score = abs(cand - target) + (0 if length >= 6 else 25)
                    if best is None or score < best[0]:
                        best = (score, cand)
            else:
                y += 1
        cut = best[1] if best else min(start + max_h_px, target)
        if cut <= start:
            cut = min(start + max_h_px, h)
        pieces.append((start, cut))
        start = cut
    pieces.append((start, h))

    # trim blank margins of every piece and save
    result = []
    for idx, (a, b) in enumerate(pieces, 1):
        a2, b2 = a, b
        while a2 < b2 - 1 and white[a2]:
            a2 += 1
        while b2 > a2 + 1 and white[b2 - 1]:
            b2 -= 1
        pad = 8
        a2 = max(0, a2 - pad)
        b2 = min(h, b2 + pad)
        crop = im.crop((0, a2, w, b2))
        out = TMP_DIR / f"fig_{key}_{idx}.png"
        crop.save(out, optimize=True)
        result.append((out, True))
    return result


def prepare_figures(blocks):
    for b in blocks:
        if b["type"] != "fig":
            continue
        path = ROOT / b["path"]
        if not path.exists() and (REPORT_DIR / b["path"]).exists():
            path = REPORT_DIR / b["path"]
        if not path.exists():
            raise FileNotFoundError(path)
        width = b["width"] or FIG_WIDTH_CM
        slices = slice_figure(path, width, FIG_MAX_H_CM, b["key"])
        register_key(b["key"], "fig", b["caption"], count=len(slices), files=slices)
        b["width"] = width


# ---------------------------------------------------------------------------
# DOCX helpers
# ---------------------------------------------------------------------------
def _remove_children(parent, tag):
    for el in parent.findall(qn(tag)):
        parent.remove(el)


def _el(tag, **attrs):
    e = OxmlElement(tag)
    for k, v in attrs.items():
        e.set(qn(k), str(v))
    return e


def set_style_fonts(rPr, font, size_pt, bold=False, italic=False, color=None):
    for tag in ("w:rFonts", "w:b", "w:bCs", "w:i", "w:iCs", "w:color", "w:sz", "w:szCs"):
        _remove_children(rPr, tag)
    rf = _el("w:rFonts", **{"w:ascii": font, "w:hAnsi": font, "w:cs": font, "w:eastAsia": font})
    rPr.append(rf)
    if bold:
        rPr.append(_el("w:b"))
        rPr.append(_el("w:bCs"))
    if italic:
        rPr.append(_el("w:i"))
        rPr.append(_el("w:iCs"))
    if color:
        rPr.append(_el("w:color", **{"w:val": color}))
    rPr.append(_el("w:sz", **{"w:val": str(int(round(size_pt * 2)))}))
    rPr.append(_el("w:szCs", **{"w:val": str(int(round(size_pt * 2)))}))


def set_style_rtl(style, rtl=True):
    pPr = style.element.get_or_add_pPr()
    _remove_children(pPr, "w:bidi")
    if rtl:
        pPr.append(_el("w:bidi", **{"w:val": "1"}))


def add_style_paragraph_border(style, side="bottom", color=TEAL, sz=8, space=4):
    pPr = style.element.get_or_add_pPr()
    _remove_children(pPr, "w:pBdr")
    pbdr = OxmlElement("w:pBdr")
    b = _el(f"w:{side}", **{"w:val": "single", "w:sz": str(sz), "w:space": str(space), "w:color": color})
    pbdr.append(b)
    pPr.append(pbdr)


def has_arabic(text: str) -> bool:
    return any("\u0600" <= ch <= "\u06FF" or "\u0750" <= ch <= "\u077F" or "\uFB50" <= ch <= "\uFDFF" or "\uFE70" <= ch <= "\uFEFF" for ch in text)


def make_run(p, text, size=11.0, font=FONT_BODY, bold=False, italic=False, color=None,
             rtl=None, code=False, shade=None, underline=False, superscript=False):
    r = p.add_run(text)
    rPr = r._r.get_or_add_rPr()
    if rtl is None:
        rtl = has_arabic(text)
    if rtl:
        # keep numeric en-dash ranges (2026–2027, 13–17, ...) in LTR visual order
        r._r.find(qn("w:t")).text = re.sub(r"(\d+–\d+)", "\u200e\\1\u200e", text)
    set_style_fonts(rPr, font, size, bold=bold, italic=italic, color=color)
    if code and shade:
        rPr.append(_el("w:shd", **{"w:val": "clear", "w:color": "auto", "w:fill": shade}))
    if rtl:
        rPr.append(_el("w:rtl", **{"w:val": "1"}))
    if underline:
        rPr.append(_el("w:u", **{"w:val": "single"}))
    if superscript:
        rPr.append(_el("w:vertAlign", **{"w:val": "superscript"}))
    rPr.append(_el("w:lang", **{"w:val": "en-US", "w:bidi": "ar-SY"}))
    return r


INLINE_RE = re.compile(r"(\*\*.+?\*\*|`[^`]+`)")


def add_inline(p, text, size=11.0, color=None, bold=False, force_rtl=None, code_color=INLINE_CODE_FG):
    text = resolve_refs(text)
    # split inline tokens (bold / code); nested bold inside code is not needed
    for tok in INLINE_RE.split(text):
        if not tok:
            continue
        if tok.startswith("**") and tok.endswith("**") and len(tok) >= 4:
            make_run(p, tok[2:-2], size=size, bold=True, color=color, rtl=force_rtl)
        elif tok.startswith("`") and tok.endswith("`") and len(tok) >= 2:
            inner = tok[1:-1]
            rtl = has_arabic(inner) if force_rtl is None else force_rtl
            make_run(p, inner, size=max(size - 1.0, 6.5), font=FONT_CODE, bold=bold, color=code_color,
                     rtl=rtl, code=True, shade="EEF1F5")
        else:
            make_run(p, tok, size=size, bold=bold, color=color, rtl=force_rtl)


def norm_par(p, bidi=True, align=None, before=None, after=None, line=None, keep_next=False,
             keep_together=False, indent_right=None, indent_left=None, spacing_rule=None):
    pPr = p._p.get_or_add_pPr()
    _remove_children(pPr, "w:bidi")
    pPr.append(_el("w:bidi", **{"w:val": "1" if bidi else "0"}))
    if align is not None:
        p.alignment = align
    pf = p.paragraph_format
    if before is not None:
        pf.space_before = Pt(before)
    if after is not None:
        pf.space_after = Pt(after)
    if line is not None:
        pf.line_spacing = line
    if spacing_rule is not None:
        pf.line_spacing_rule = spacing_rule
    if keep_next:
        pf.keep_with_next = True
    if keep_together:
        pf.keep_together = True
    if indent_right is not None:
        pf.right_indent = Cm(indent_right)
    if indent_left is not None:
        pf.left_indent = Cm(indent_left)


def set_cell_shading(cell, fill):
    tcPr = cell._tc.get_or_add_tcPr()
    _remove_children(tcPr, "w:shd")
    tcPr.append(_el("w:shd", **{"w:val": "clear", "w:color": "auto", "w:fill": fill}))


def set_table_borders(table, color=BORDER, sz=4):
    tblPr = table._tbl.tblPr
    _remove_children(tblPr, "w:tblBorders")
    borders = OxmlElement("w:tblBorders")
    for side in ("top", "left", "bottom", "right", "insideH", "insideV"):
        borders.append(_el(f"w:{side}", **{"w:val": "single", "w:sz": str(sz), "w:space": "0", "w:color": color}))
    tblPr.append(borders)


def clear_table_borders(table):
    tblPr = table._tbl.tblPr
    _remove_children(tblPr, "w:tblBorders")
    borders = OxmlElement("w:tblBorders")
    for side in ("top", "left", "bottom", "right", "insideH", "insideV"):
        borders.append(_el(f"w:{side}", **{"w:val": "nil"}))
    tblPr.append(borders)


def set_table_width(table, width_cm=CONTENT_WIDTH_CM):
    tblPr = table._tbl.tblPr
    _remove_children(tblPr, "w:tblW")
    tblPr.append(_el("w:tblW", **{"w:w": str(int(width_cm / 2.54 * 1440)), "w:type": "dxa"}))
    _remove_children(tblPr, "w:tblLayout")
    tblPr.append(_el("w:tblLayout", **{"w:type": "fixed"}))


def set_table_bidi(table):
    tblPr = table._tbl.tblPr
    if tblPr.find(qn("w:bidiVisual")) is None:
        tblPr.append(OxmlElement("w:bidiVisual"))


def set_col_widths(table, widths_cm):
    table.autofit = False
    grid = table._tbl.tblGrid
    for i, gc in enumerate(grid.findall(qn("w:gridCol"))):
        if i < len(widths_cm):
            gc.set(qn("w:w"), str(int(widths_cm[i] / 2.54 * 1440)))
    for row in table.rows:
        for i, cell in enumerate(row.cells):
            if i < len(widths_cm):
                cell.width = Cm(widths_cm[i])


def set_cell_margins(table, top=45, bottom=45, left=85, right=85):
    tblPr = table._tbl.tblPr
    _remove_children(tblPr, "w:tblCellMar")
    mar = OxmlElement("w:tblCellMar")
    for side, val in (("top", top), ("left", left), ("bottom", bottom), ("right", right)):
        mar.append(_el(f"w:{side}", **{"w:w": str(val), "w:type": "dxa"}))
    tblPr.append(mar)


def estimate_col_widths(rows, aligns, total=CONTENT_WIDTH_CM, font_pt=9.0, header_weight=1.15):
    ncol = len(rows[0])
    weights = []
    for c in range(ncol):
        lengths = []
        for ri, row in enumerate(rows):
            txt = resolve_refs(row[c]).replace("**", "").replace("`", "")
            # rough visual width: Arabic ~ shorter glyphs than Latin, but word lengths matter
            ln = len(txt)
            if ri == 0:
                ln = ln * header_weight
            lengths.append(ln)
        lengths.sort()
        # use 80th percentile to avoid one huge row dominating
        idx = min(len(lengths) - 1, int(len(lengths) * 0.8))
        w = max(6.0, min(float(lengths[idx]), 60.0))
        weights.append(w)
    widths = []
    min_cm = 1.15
    avail = total - min_cm * ncol
    total_w = sum(weights)
    for w in weights:
        widths.append(min_cm + avail * (w / total_w))
    # enforce a minimum for very short columns
    return widths


def set_repeat_header(row):
    trPr = row._tr.get_or_add_trPr()
    trPr.append(OxmlElement("w:tblHeader"))
    trPr.append(OxmlElement("w:cantSplit"))


def set_row_cant_split(row):
    trPr = row._tr.get_or_add_trPr()
    trPr.append(OxmlElement("w:cantSplit"))


# ---------------------------------------------------------------------------
# Document setup / styles
# ---------------------------------------------------------------------------
def setup_document():
    doc = Document()
    sec = doc.sections[0]
    sec.page_width = Cm(21.0)
    sec.page_height = Cm(29.7)
    sec.top_margin = Cm(1.9)
    sec.bottom_margin = Cm(1.9)
    sec.left_margin = Cm(2.0)
    sec.right_margin = Cm(2.0)
    sec.header_distance = Cm(0.85)
    sec.footer_distance = Cm(0.85)

    styles = doc.styles

    # Normal
    normal = styles["Normal"]
    normal.font.name = FONT_BODY
    normal.font.size = Pt(10.5)
    set_style_fonts(normal.element.get_or_add_rPr(), FONT_BODY, 10.5, color="1E2430")
    normal.paragraph_format.line_spacing = 1.18
    normal.paragraph_format.space_after = Pt(4)
    normal.paragraph_format.space_before = Pt(0)
    set_style_rtl(normal, True)
    normal.paragraph_format.alignment = WD_ALIGN_PARAGRAPH.JUSTIFY

    def config_heading(name, size, color, before, after, page_break=False, border=None):
        st = styles[name]
        rPr = st.element.get_or_add_rPr()
        set_style_fonts(rPr, FONT_BODY, size, bold=True, color=color)
        pPr = st.element.get_or_add_pPr()
        # remove theme font leftovers
        st.font.name = FONT_BODY
        pf = st.paragraph_format
        pf.space_before = Pt(before)
        pf.space_after = Pt(after)
        pf.keep_with_next = True
        pf.line_spacing = 1.05
        pf.alignment = WD_ALIGN_PARAGRAPH.RIGHT
        pf.page_break_before = page_break
        set_style_rtl(st, True)
        if border:
            add_style_paragraph_border(st, "bottom", color=border, sz=10, space=3)
        return st

    config_heading("Heading 1", 19.0, NAVY, 0, 12, page_break=True, border=TEAL)
    config_heading("Heading 2", 14.5, TEAL, 13, 5)
    config_heading("Heading 3", 11.8, NAVY, 9, 3)

    # TOC heading (looks like H1, not part of the TOC itself)
    s = styles.add_style("TOC Heading AR", WD_STYLE_TYPE.PARAGRAPH)
    s.base_style = styles["Normal"]
    set_style_fonts(s.element.get_or_add_rPr(), FONT_BODY, 19.0, bold=True, color=NAVY)
    s.paragraph_format.space_before = Pt(0)
    s.paragraph_format.space_after = Pt(12)
    s.paragraph_format.keep_with_next = True
    s.paragraph_format.alignment = WD_ALIGN_PARAGRAPH.RIGHT
    s.paragraph_format.page_break_before = True
    set_style_rtl(s, True)
    add_style_paragraph_border(s, "bottom", color=TEAL, sz=10, space=3)

    # TOC entry styles (Word uses them when it builds the TOC field)
    for lvl, size in ((1, 11.0), (2, 10.2), (3, 9.5)):
        ts = styles.add_style(f"toc {lvl}", WD_STYLE_TYPE.PARAGRAPH)
        ts.base_style = styles["Normal"]
        set_style_fonts(ts.element.get_or_add_rPr(), FONT_BODY, size, bold=(lvl == 1), color=(NAVY if lvl == 1 else "1E2430"))
        ts.paragraph_format.space_before = Pt(5 if lvl == 1 else 0)
        ts.paragraph_format.space_after = Pt(1.5)
        ts.paragraph_format.line_spacing = 1.05
        ts.paragraph_format.alignment = WD_ALIGN_PARAGRAPH.RIGHT
        ts.paragraph_format.left_indent = Cm(0.6 * (lvl - 1))
        set_style_rtl(ts, True)

    # Quote box
    q = styles.add_style("Quote Box", WD_STYLE_TYPE.PARAGRAPH)
    q.base_style = styles["Normal"]
    set_style_fonts(q.element.get_or_add_rPr(), FONT_BODY, 10.5, color="1B2A41")
    q.paragraph_format.space_before = Pt(3)
    q.paragraph_format.space_after = Pt(3)
    q.paragraph_format.line_spacing = 1.16
    q.paragraph_format.left_indent = Cm(0.35)
    q.paragraph_format.right_indent = Cm(0.15)
    q.paragraph_format.alignment = WD_ALIGN_PARAGRAPH.RIGHT
    set_style_rtl(q, True)
    qpPr = q.element.get_or_add_pPr()
    qpPr.append(_el("w:shd", **{"w:val": "clear", "w:color": "auto", "w:fill": QUOTE_BG}))
    pbdr = OxmlElement("w:pBdr")
    pbdr.append(_el("w:right", **{"w:val": "single", "w:sz": "24", "w:space": "6", "w:color": NAVY}))
    pbdr.append(_el("w:left", **{"w:val": "single", "w:sz": "6", "w:space": "4", "w:color": "B9CCE0"}))
    qpPr.append(pbdr)

    # Code line
    c = styles.add_style("Code Line", WD_STYLE_TYPE.PARAGRAPH)
    c.base_style = styles["Normal"]
    set_style_fonts(c.element.get_or_add_rPr(), FONT_CODE, 7.6, color=CODE_FG)
    c.paragraph_format.space_before = Pt(0)
    c.paragraph_format.space_after = Pt(0)
    c.paragraph_format.line_spacing = Pt(9.8)
    c.paragraph_format.line_spacing_rule = WD_LINE_SPACING.EXACTLY
    c.paragraph_format.left_indent = Cm(0.12)
    c.paragraph_format.right_indent = Cm(0.12)
    c.paragraph_format.alignment = WD_ALIGN_PARAGRAPH.LEFT
    c.paragraph_format.keep_together = True
    c.paragraph_format.widow_control = False
    set_style_rtl(c, False)
    cpPr = c.element.get_or_add_pPr()
    cpPr.append(_el("w:shd", **{"w:val": "clear", "w:color": "auto", "w:fill": CODE_BG}))
    cpbdr = OxmlElement("w:pBdr")
    cpbdr.append(_el("w:left", **{"w:val": "single", "w:sz": "18", "w:space": "4", "w:color": TEAL}))
    cpPr.append(cpbdr)

    # captions
    fc = styles.add_style("Figure Caption", WD_STYLE_TYPE.PARAGRAPH)
    fc.base_style = styles["Normal"]
    set_style_fonts(fc.element.get_or_add_rPr(), FONT_BODY, 8.8, bold=True, color=CAPTION)
    fc.paragraph_format.alignment = WD_ALIGN_PARAGRAPH.CENTER
    fc.paragraph_format.space_before = Pt(2)
    fc.paragraph_format.space_after = Pt(9)
    fc.paragraph_format.line_spacing = 1.08
    set_style_rtl(fc, True)

    tc = styles.add_style("Table Caption", WD_STYLE_TYPE.PARAGRAPH)
    tc.base_style = styles["Normal"]
    set_style_fonts(tc.element.get_or_add_rPr(), FONT_BODY, 9.2, bold=True, color=NAVY)
    tc.paragraph_format.alignment = WD_ALIGN_PARAGRAPH.CENTER
    tc.paragraph_format.space_before = Pt(8)
    tc.paragraph_format.space_after = Pt(3)
    tc.paragraph_format.keep_with_next = True
    tc.paragraph_format.line_spacing = 1.08
    set_style_rtl(tc, True)

    cc = styles.add_style("Code Caption", WD_STYLE_TYPE.PARAGRAPH)
    cc.base_style = styles["Normal"]
    set_style_fonts(cc.element.get_or_add_rPr(), FONT_BODY, 9.0, bold=True, color=CAPTION)
    cc.paragraph_format.alignment = WD_ALIGN_PARAGRAPH.CENTER
    cc.paragraph_format.space_before = Pt(8)
    cc.paragraph_format.space_after = Pt(3)
    cc.paragraph_format.keep_with_next = True
    cc.paragraph_format.line_spacing = 1.08
    set_style_rtl(cc, True)

    # sub-heading (not listed in the TOC)
    sh = styles.add_style("Subhead AR", WD_STYLE_TYPE.PARAGRAPH)
    sh.base_style = styles["Normal"]
    set_style_fonts(sh.element.get_or_add_rPr(), FONT_BODY, 11.3, bold=True, color=NAVY)
    sh.paragraph_format.space_before = Pt(8)
    sh.paragraph_format.space_after = Pt(2)
    sh.paragraph_format.keep_with_next = True
    sh.paragraph_format.alignment = WD_ALIGN_PARAGRAPH.RIGHT
    sh.paragraph_format.line_spacing = 1.08
    set_style_rtl(sh, True)

    # source label / small note
    sn = styles.add_style("Small Note", WD_STYLE_TYPE.PARAGRAPH)
    sn.base_style = styles["Normal"]
    set_style_fonts(sn.element.get_or_add_rPr(), FONT_BODY, 9.0, color=GRAY)
    sn.paragraph_format.space_before = Pt(1)
    sn.paragraph_format.space_after = Pt(5)
    sn.paragraph_format.line_spacing = 1.1
    set_style_rtl(sn, True)

    # bullet paragraph style helper (RTL)
    b = styles.add_style("List AR", WD_STYLE_TYPE.PARAGRAPH)
    b.base_style = styles["Normal"]
    set_style_fonts(b.element.get_or_add_rPr(), FONT_BODY, 10.5, color="1E2430")
    b.paragraph_format.space_before = Pt(1)
    b.paragraph_format.space_after = Pt(1.5)
    b.paragraph_format.line_spacing = 1.15
    b.paragraph_format.alignment = WD_ALIGN_PARAGRAPH.JUSTIFY
    set_style_rtl(b, True)

    return doc


def add_field(paragraph, instr, placeholder="1", size=9.0, color=GRAY, font=FONT_BODY):
    def fld_run(kind=None, text=None, instr_text=None):
        r = paragraph.add_run()
        rPr = r._r.get_or_add_rPr()
        set_style_fonts(rPr, font, size, color=color)
        if kind:
            r._r.append(_el("w:fldChar", **{"w:fldCharType": kind}))
        if instr_text is not None:
            it = OxmlElement("w:instrText")
            it.set(qn("xml:space"), "preserve")
            it.text = f" {instr_text} "
            r._r.append(it)
        if text is not None:
            r.text = text
        return r

    fld_run(kind="begin")
    fld_run(instr_text=instr)
    fld_run(kind="separate")
    fld_run(text=placeholder)
    fld_run(kind="end")


def setup_header_footer(doc):
    sec = doc.sections[0]
    sec.different_first_page_header_footer = True
    # default header
    hp = sec.header.paragraphs[0]
    hp.style = doc.styles["Normal"]
    norm_par(hp, bidi=True, align=WD_ALIGN_PARAGRAPH.RIGHT, before=0, after=0, line=1.0)
    add_inline(hp, "نظام إدارة بنك — **System Management Bank** | وظيفة عملي قواعد المعطيات 2 — العام الدراسي 2026–2027", size=8.0, color=LIGHT_GRAY)
    pPr = hp._p.get_or_add_pPr()
    pbdr = OxmlElement("w:pBdr")
    pbdr.append(_el("w:bottom", **{"w:val": "single", "w:sz": "4", "w:space": "4", "w:color": "BFC7D5"}))
    pPr.append(pbdr)
    # default footer
    fp = sec.footer.paragraphs[0]
    fp.style = doc.styles["Normal"]
    norm_par(fp, bidi=True, align=WD_ALIGN_PARAGRAPH.CENTER, before=0, after=0, line=1.0)
    make_run(fp, "صفحة ", size=8.5, color=GRAY, rtl=True)
    add_field(fp, "PAGE", "1", size=8.5, color=GRAY)
    make_run(fp, " من ", size=8.5, color=GRAY, rtl=True)
    add_field(fp, "NUMPAGES", "1", size=8.5, color=GRAY)
    # first page: empty header/footer
    for part in (sec.first_page_header, sec.first_page_footer):
        p = part.paragraphs[0]
        p.text = ""


# ---------------------------------------------------------------------------
# Cover + TOC
# ---------------------------------------------------------------------------
def render_cover(doc):
    def cover_par(text, size, color="1E2430", bold=False, font=FONT_BODY, space_before=0, space_after=2,
                  align=WD_ALIGN_PARAGRAPH.CENTER, line=1.08):
        p = doc.add_paragraph()
        norm_par(p, bidi=has_arabic(text), align=align, before=space_before, after=space_after, line=line)
        if text:
            make_run(p, text, size=size, font=font, bold=bold, color=color, rtl=has_arabic(text))
        return p

    cover_par("", 6, space_after=0)
    # logos: RTL table -> first cell on the right (university), second on the left (faculty)
    t = doc.add_table(rows=1, cols=2)
    t.alignment = WD_TABLE_ALIGNMENT.CENTER
    clear_table_borders(t)
    set_table_width(t, 17.0)
    set_table_bidi(t)
    set_col_widths(t, [8.5, 8.5])
    cell_r, cell_l = t.rows[0].cells
    cell_r.vertical_alignment = WD_ALIGN_VERTICAL.CENTER
    cell_l.vertical_alignment = WD_ALIGN_VERTICAL.CENTER
    pr = cell_r.paragraphs[0]
    norm_par(pr, bidi=True, align=WD_ALIGN_PARAGRAPH.CENTER, before=2, after=2, line=1.0)
    pr.add_run().add_picture(str(ASSETS_DIR / "Damas_univ.jpg"), width=Cm(4.2))
    pl = cell_l.paragraphs[0]
    norm_par(pl, bidi=True, align=WD_ALIGN_PARAGRAPH.CENTER, before=2, after=2, line=1.0)
    pl.add_run().add_picture(str(ASSETS_DIR / "IT.png"), width=Cm(3.55))

    cover_par("جامعة دمشق", 27, NAVY, bold=True, space_before=10, space_after=1)
    cover_par("كلية الهندسة المعلوماتية", 18, TEAL, bold=True, space_after=1)
    cover_par("قسم هندسة البرمجيات ونظم المعلومات", 13.5, GRAY, bold=False, space_after=8)

    # thin rule
    rule = doc.add_paragraph()
    norm_par(rule, bidi=True, align=WD_ALIGN_PARAGRAPH.CENTER, before=2, after=10, line=1.0)
    pPr = rule._p.get_or_add_pPr()
    pbdr = OxmlElement("w:pBdr")
    pbdr.append(_el("w:bottom", **{"w:val": "single", "w:sz": "12", "w:space": "1", "w:color": TEAL}))
    pPr.append(pbdr)

    cover_par("وظيفة عملي قواعد المعطيات 2", 14.5, "1E2430", bold=True, space_after=0)
    cover_par("Databases 2 — Practical Assignment", 11.5, GRAY, font=FONT_BODY, space_after=1)
    cover_par("العام الدراسي 2026–2027", 12.5, "1E2430", bold=True, space_after=4)

    cover_par("نظام إدارة بنك", 36, NAVY, bold=True, space_before=26, space_after=0, line=1.0)
    cover_par("System Management Bank", 20, TEAL, bold=True, space_after=4, line=1.0)
    cover_par("تقرير المشروع النهائي", 13.5, GRAY, bold=True, space_after=12)

    cover_par("إعداد الطلاب", 12.5, "1E2430", bold=True, space_before=12, space_after=2)
    cover_par("أسامة — محمد — علاء — ياسين — أمجد", 19, NAVY, bold=True, space_after=10)
    cover_par("إشراف", 12.5, "1E2430", bold=True, space_before=6, space_after=2)
    cover_par("المهندسة رنيم قطيط", 16, TEAL, bold=True, space_after=12)

    # bottom rule + environment line
    rule2 = doc.add_paragraph()
    norm_par(rule2, bidi=True, align=WD_ALIGN_PARAGRAPH.CENTER, before=6, after=6, line=1.0)
    pPr2 = rule2._p.get_or_add_pPr()
    pbdr2 = OxmlElement("w:pBdr")
    pbdr2.append(_el("w:bottom", **{"w:val": "single", "w:sz": "6", "w:space": "1", "w:color": "BFC7D5"}))
    pPr2.append(pbdr2)
    cover_par("Oracle Database 23ai Free — Docker (FREEPDB1) — PL/SQL — Indexing & Tuning — Concurrency", 10, GRAY, space_after=0)


def render_toc(doc):
    title = doc.add_paragraph("جدول المحتويات", style="TOC Heading AR")
    norm_par(title, bidi=True, align=WD_ALIGN_PARAGRAPH.RIGHT, keep_next=True)
    p = doc.add_paragraph()
    norm_par(p, bidi=True, align=WD_ALIGN_PARAGRAPH.RIGHT, before=4, after=4, line=1.0)
    add_field(p, 'TOC \\o "1-3" \\h \\z \\u', "سيتم تحديث جدول المحتويات تلقائياً بواسطة Word عند فتح التقرير (Ctrl+A ثم F9).", size=10)
    # a small note under the TOC field
    note = doc.add_paragraph()
    note.style = doc.styles["Small Note"]
    norm_par(note, bidi=True, align=WD_ALIGN_PARAGRAPH.RIGHT)
    add_inline(note, "ملاحظة: أرقام الصفحات في جدول المحتويات تُحدَّث آلياً عبر Word عند بناء النسخة النهائية (DOCX/PDF)؛ الحقول المستخدمة هي `TOC \\o \"1-3\" \\h \\z \\u` وحقلا `PAGE` و`NUMPAGES` في التذييل.", size=8.8, color=GRAY)


# ---------------------------------------------------------------------------
# Renderers
# ---------------------------------------------------------------------------
def render_heading(doc, level, text):
    p = doc.add_paragraph(style=f"Heading {level}")
    norm_par(p, bidi=True, align=WD_ALIGN_PARAGRAPH.RIGHT, keep_next=True)
    size = {1: 19.0, 2: 14.5, 3: 11.8}[level]
    color = {1: NAVY, 2: TEAL, 3: NAVY}[level]
    add_inline(p, text, size=size, color=color, bold=True)
    return p


def render_paragraph(doc, text, style=None):
    p = doc.add_paragraph(style=style) if style else doc.add_paragraph()
    norm_par(p, bidi=True, align=WD_ALIGN_PARAGRAPH.JUSTIFY)
    add_inline(p, text, size=10.5)
    return p


def render_quote(doc, text):
    p = doc.add_paragraph(style="Quote Box")
    norm_par(p, bidi=True, align=WD_ALIGN_PARAGRAPH.RIGHT)
    add_inline(p, text, size=10.5, color="1B2A41")
    return p


def render_list_item(doc, block):
    lvl = min(block["level"], 2)
    p = doc.add_paragraph(style="List AR")
    norm_par(p, bidi=True, align=WD_ALIGN_PARAGRAPH.JUSTIFY)
    p.paragraph_format.right_indent = Cm(0.55 + 0.55 * lvl)
    p.paragraph_format.left_indent = Cm(0.0)
    # hanging indent via right indent? RTL bullet: put marker then tab-like spaces
    marker = block["marker"] if block["ordered"] else ("•" if lvl == 0 else "–")
    make_run(p, marker + "  ", size=10.5, color=(TEAL if not block["ordered"] else NAVY), bold=block["ordered"], rtl=True)
    add_inline(p, block["text"], size=10.5)
    return p


def render_caption(doc, style_name, prefix, num, caption, suffix=""):
    p = doc.add_paragraph(style=style_name)
    norm_par(p, bidi=True, align=WD_ALIGN_PARAGRAPH.CENTER, keep_next=True)
    make_run(p, f"{prefix} {num}: ", size=(9.0 if style_name == "Code Caption" else 8.8 if style_name == "Figure Caption" else 9.2),
             bold=True, color=(NAVY if style_name == "Table Caption" else CAPTION), rtl=True)
    add_inline(p, caption + suffix, size=(9.0 if style_name == "Code Caption" else 8.8 if style_name == "Figure Caption" else 9.2),
               color=(NAVY if style_name == "Table Caption" else CAPTION), bold=True)
    return p


def _emit_code(doc, raw_lines, caption, num):
    # visual wrap of long lines (display only; original files/strings unchanged)
    wrapped = []
    for ln in raw_lines:
        ln = ln.replace("\t", "    ").rstrip()
        if len(ln) <= CODE_MAX_COLS:
            wrapped.append(ln if ln else " ")
            continue
        leading = len(ln) - len(ln.lstrip(" "))
        cont_prefix = " " * min(leading + 4, 24)
        remaining = ln
        first_line = True
        while len(remaining) > CODE_MAX_COLS:
            cut = remaining.rfind(" ", 0, CODE_MAX_COLS + 1)
            if cut <= (len(cont_prefix) + 1 if not first_line else 1):
                cut = CODE_MAX_COLS
            chunk = remaining[:cut].rstrip()
            wrapped.append(chunk if chunk else " ")
            remaining = cont_prefix + remaining[cut:].lstrip()
            first_line = False
        wrapped.append(remaining.rstrip() if remaining.strip() else " ")

    # caption
    p = doc.add_paragraph(style="Code Caption")
    norm_par(p, bidi=True, align=WD_ALIGN_PARAGRAPH.CENTER, keep_next=True, before=8, after=3)
    make_run(p, f"كود {num}: ", size=9.0, bold=True, color=CAPTION, rtl=True)
    add_inline(p, caption, size=9.0, color=CAPTION, bold=True)

    for idx, ln in enumerate(wrapped):
        cp = doc.add_paragraph(style="Code Line")
        norm_par(cp, bidi=False, align=WD_ALIGN_PARAGRAPH.LEFT, before=0, after=0)
        cp.paragraph_format.line_spacing = Pt(9.8)
        cp.paragraph_format.line_spacing_rule = WD_LINE_SPACING.EXACTLY
        if idx == 0:
            cp.paragraph_format.keep_with_next = True
        if idx == len(wrapped) - 1:
            cp.paragraph_format.space_after = Pt(7)
        make_run(cp, ln if ln else " ", size=7.6, font=FONT_CODE, color=CODE_FG, rtl=False)
    return p


def render_code(doc, block):
    key = block["key"]
    nums = KEYS[key]["numbers"]
    num = nums[0]
    path = ROOT / block["path"]
    if not path.exists():
        raise FileNotFoundError(path)
    src_lines = path.read_text(encoding="utf-8").splitlines()
    start = 1 if block["start"] is None else block["start"]
    end = len(src_lines) if block["end"] is None else block["end"]
    if not (1 <= start <= end <= len(src_lines)):
        raise ValueError(f"bad line range {start}-{end} for {block['path']} ({len(src_lines)} lines)")
    lines = [ln.rstrip("\r\n") for ln in src_lines[start - 1:end]]
    return _emit_code(doc, lines, block["caption"], num)


def render_rawcode(doc, block):
    num = KEYS[block["key"]]["numbers"][0]
    return _emit_code(doc, block["lines"], block["caption"], num)


def render_figure(doc, block):
    key = block["key"]
    info = KEYS[key]
    slices = FIG_FILES[key]
    nums = info["numbers"]
    n = len(slices)
    for idx, ((fpath, is_slice), num) in enumerate(zip(slices, nums), 1):
        p = doc.add_paragraph()
        norm_par(p, bidi=False, align=WD_ALIGN_PARAGRAPH.CENTER, before=(4 if idx == 1 else 2), after=1, line=1.0)
        p.paragraph_format.keep_with_next = True
        p.paragraph_format.keep_together = True
        # thin frame around the figure paragraph
        pPr = p._p.get_or_add_pPr()
        pbdr = OxmlElement("w:pBdr")
        for side in ("top", "left", "bottom", "right"):
            pbdr.append(_el(f"w:{side}", **{"w:val": "single", "w:sz": "4", "w:space": "3", "w:color": BORDER}))
        pPr.append(pbdr)
        run = p.add_run()
        run.add_picture(str(fpath), width=Cm(block["width"]))
        suffix = f" — الجزء {idx} من {n}" if n > 1 else ""
        cap = render_caption(doc, "Figure Caption", "شكل", num, block["caption"], suffix)
        # keep image + caption together
        p.paragraph_format.keep_with_next = True


def render_table(doc, block):
    key = block["key"]
    num = KEYS[key]["numbers"][0]
    rows = block["rows"]
    aligns = block["aligns"]
    caption = block["caption"]
    # caption
    render_caption(doc, "Table Caption", "جدول", num, caption)

    ncol = len(rows[0])
    widths = estimate_col_widths(rows, aligns)
    table = doc.add_table(rows=len(rows), cols=ncol)
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    set_table_bidi(table)
    set_table_borders(table)
    set_table_width(table, CONTENT_WIDTH_CM)
    set_cell_margins(table, top=38, bottom=38, left=80, right=80)
    set_col_widths(table, widths)
    base_size = 9.0
    if len(rows) > 30:
        base_size = 8.2
    for ri, row in enumerate(rows):
        tr = table.rows[ri]
        if ri == 0:
            set_repeat_header(tr)
        else:
            set_row_cant_split(tr)
        for ci, val in enumerate(row):
            cell = tr.cells[ci]
            cell.vertical_alignment = WD_ALIGN_VERTICAL.CENTER
            if ri == 0:
                set_cell_shading(cell, NAVY)
            elif ri % 2 == 0:
                set_cell_shading(cell, ROW_ALT)
            p = cell.paragraphs[0]
            txt = val.strip()
            has_ar = has_arabic(resolve_refs(txt))
            al = aligns[ci] if ci < len(aligns) else "auto"
            if ri == 0:
                align = WD_ALIGN_PARAGRAPH.CENTER
                bidi = has_ar
            elif al == "center":
                align = WD_ALIGN_PARAGRAPH.CENTER
                bidi = has_ar
            else:
                clean = re.sub(r"[`*]", "", resolve_refs(txt))
                if has_ar:
                    align = WD_ALIGN_PARAGRAPH.RIGHT
                    bidi = True
                elif len(clean) <= 22 and "\n" not in clean:
                    align = WD_ALIGN_PARAGRAPH.CENTER
                    bidi = False
                else:
                    align = WD_ALIGN_PARAGRAPH.LEFT
                    bidi = False
            norm_par(p, bidi=bidi, align=align, before=1, after=1, line=1.04)
            if ri == 0:
                add_inline(p, txt, size=base_size, color="FFFFFF", bold=True, force_rtl=has_ar)
            else:
                add_inline(p, txt, size=base_size, color="1E2430", bold=False, force_rtl=None)
    # small spacer after table
    sp = doc.add_paragraph()
    norm_par(sp, bidi=True, align=WD_ALIGN_PARAGRAPH.RIGHT, before=0, after=0, line=1.0)
    make_run(sp, " ", size=3)
    return table


# ---------------------------------------------------------------------------
# Main build
# ---------------------------------------------------------------------------
def load_blocks():
    files = sorted(CONTENT_DIR.glob("*.md"))
    if not files:
        raise SystemExit("no content files in report/content")
    blocks = []
    for f in files:
        blocks.extend(parse_markdown(f.read_text(encoding="utf-8"), f.name))
    blocks = expand_datadict(blocks)
    blocks = expand_outputindex(blocks)
    # number every object in document order
    for b in blocks:
        t = b["type"]
        if t == "fig":
            prepare_figures([b])
        elif t in ("code", "rawcode"):
            register_key(b["key"], "code", b["caption"])
        elif t == "table":
            register_key(b["key"], "table", b["caption"])
    # validate references
    def check_text(s, where):
        for m in re.finditer(r"\{\{REF:([^}]+)\}\}", s):
            if m.group(1).strip() not in KEYS:
                raise KeyError(f"unknown ref '{m.group(1)}' in {where}")
    for b in blocks:
        for k in ("text", "caption"):
            if k in b:
                check_text(b[k], f"{b.get('src')}:{b['type']}")
        if b["type"] == "table":
            for row in b["rows"]:
                for c in row:
                    check_text(c, f"{b.get('src')}:table")
    return blocks


def build():
    blocks = load_blocks()
    doc = setup_document()
    setup_header_footer(doc)
    props = doc.core_properties
    props.title = "نظام إدارة بنك — System Management Bank — التقرير النهائي"
    props.subject = "وظيفة عملي قواعد المعطيات 2 — العام الدراسي 2026–2027"
    props.author = "أسامة، محمد، علاء، ياسين، أمجد"
    props.language = "ar-SY"
    props.comments = "تم توليد هذا التقرير بواسطة report/build_report.py"

    for b in blocks:
        t = b["type"]
        if t == "cover":
            render_cover(doc)
        elif t == "toc":
            render_toc(doc)
        elif t == "pagebreak":
            p = doc.add_paragraph()
            norm_par(p, bidi=True, before=0, after=0)
            p.add_run().add_break(WD_BREAK.PAGE)
        elif t in ("h1", "h2", "h3"):
            render_heading(doc, int(t[1]), b["text"])
        elif t == "plainhead":
            p = doc.add_paragraph(style="Subhead AR")
            norm_par(p, bidi=True, align=WD_ALIGN_PARAGRAPH.RIGHT, keep_next=True)
            add_inline(p, b["text"], size=11.3, color=NAVY, bold=True)
        elif t == "p":
            render_paragraph(doc, b["text"])
        elif t == "quote":
            render_quote(doc, b["text"])
        elif t == "li":
            render_list_item(doc, b)
        elif t == "fig":
            render_figure(doc, b)
        elif t == "code":
            render_code(doc, b)
        elif t == "rawcode":
            render_rawcode(doc, b)
        elif t == "table":
            render_table(doc, b)
        else:
            raise ValueError(f"unknown block type {t}")

    OUT_DOCX.parent.mkdir(parents=True, exist_ok=True)
    doc.save(str(OUT_DOCX))

    # summary
    counts = {k: sum(len(v["numbers"]) for v in KEYS.values() if v["kind"] == k) for k in ("fig", "table", "code")}
    print(f"Saved {OUT_DOCX}")
    print(f"Objects: {counts['fig']} figures (incl. split parts), {counts['table']} tables, {counts['code']} code blocks")
    print(f"Keys: {len(KEYS)}; blocks: {len(blocks)}")


if __name__ == "__main__":
    build()
