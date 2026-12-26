#!/usr/bin/env python
"""Post-process the Word-updated DOCX: make the TOC field result right-to-left.

Microsoft Word regenerates the TOC entries as LTR paragraphs (``<w:bidi w:val="0"/>``)
even in an RTL document, which scrambles mixed Arabic/Latin headings.  After the
first Word pass (which fills the TOC and page numbers), this script sets every
TOC paragraph (styles ``toc 1``/``toc 2``/``toc 3``) to RTL with right alignment,
keeping Word's right tab stop with dot leader.  The second Word pass then only
repaginates and exports the PDF without touching the TOC field.

Usage: python report/fix_toc.py [path\\to\\docx]
"""
from __future__ import annotations

import sys
from pathlib import Path

from docx import Document
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.oxml import OxmlElement
from docx.oxml.ns import qn

ROOT = Path(__file__).resolve().parent.parent
DEFAULT = ROOT / "report" / "System-Management-Bank-Report.docx"


def fix(path: Path) -> int:
    doc = Document(str(path))
    n = 0
    for p in doc.paragraphs:
        name = (p.style.name or "").lower().strip()
        if name in ("toc 1", "toc 2", "toc 3"):
            pPr = p._p.get_or_add_pPr()
            for b in pPr.findall(qn("w:bidi")):
                pPr.remove(b)
            pPr.append(OxmlElement("w:bidi"))
            p.alignment = WD_ALIGN_PARAGRAPH.RIGHT
            n += 1
    doc.save(str(path))
    return n


if __name__ == "__main__":
    target = Path(sys.argv[1]) if len(sys.argv) > 1 else DEFAULT
    count = fix(target)
    print(f"fix_toc: set RTL on {count} TOC entries in {target}")
