#!/usr/bin/env python
"""Generate the ERD figure for the final Arabic report.

The diagram is derived from the canonical schema in sql/01_osama/02_schema.sql
(10 entities, primary keys, foreign keys, relationships and optionality).
Run from the repository root:

    python report/make_erd.py

Output: report/assets/erd.png (committed, so the report build is reproducible).
"""
from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "report" / "assets" / "erd.png"

FONT_DIR = Path(r"C:\Windows\Fonts")
FONT_HEADER = ImageFont.truetype(str(FONT_DIR / "arialbd.ttf"), 23)
FONT_COL = ImageFont.truetype(str(FONT_DIR / "consola.ttf"), 19)
FONT_COLB = ImageFont.truetype(str(FONT_DIR / "consolab.ttf"), 19)
FONT_LEGEND = ImageFont.truetype(str(FONT_DIR / "arial.ttf"), 19)

W, H = 1640, 1010
NAVY = (31, 56, 100)
TEAL = (15, 107, 107)
GOLD = (176, 128, 32)
LINE = (70, 82, 100)
TEXT = (30, 36, 46)
BG = (255, 255, 255)
HEADER_TEXT = (255, 255, 255)

BOXES = {
    "BRANCH": dict(x=30, y=40, w=325, cols=[("PK", "Branch_ID")]),
    "EMPLOYEE": dict(x=395, y=40, w=325, cols=[("PK", "Employee_ID"), ("FK", "Branch_ID")]),
    "CUSTOMER": dict(x=760, y=40, w=325, cols=[("PK", "Customer_ID")]),
    "EXTERNAL_CUSTOMER": dict(x=1185, y=40, w=360, cols=[("PK", "ECustomer_ID")]),
    "ACCOUNT": dict(x=30, y=330, w=325, cols=[("PK", "Account_ID"), ("FK", "Branch_ID")]),
    "CUSTOMER_ACCOUNT": dict(x=395, y=330, w=325, cols=[("PK,FK", "Customer_ID"), ("PK,FK", "Account_ID")]),
    "LOAN": dict(x=760, y=330, w=325, cols=[("PK", "Loan_ID"), ("FK", "Customer_ID")]),
    "LOAN_PAYMENT": dict(x=1185, y=330, w=360, cols=[("PK", "Payment_ID"), ("FK", "Loan_ID"),
                                                      ("FK", "Customer_ID"), ("FK", "Account_ID")]),
    "CARD": dict(x=30, y=650, w=325, cols=[("PK", "Card_ID"), ("FK", "Account_ID"), ("FK", "Customer_ID")]),
    "TRANSACTION": dict(x=395, y=640, w=520, cols=[("PK", "Transaction_ID"), ("FK", "Sender_Account_ID"),
                                                    ("FK", "Receiver_Account_ID"), ("FK", "ECustomer_ID"),
                                                    ("FK", "Card_ID"), ("FK", "Employee_ID")]),
}

HEADER_H = 40
ROW_H = 29
PAD_BOTTOM = 10


def box_height(name: str) -> int:
    return HEADER_H + ROW_H * len(BOXES[name]["cols"]) + PAD_BOTTOM


def bbox(name: str):
    b = BOXES[name]
    return b["x"], b["y"], b["x"] + b["w"], b["y"] + box_height(name)


def edge_point(name: str, side: str, offset: float):
    """A point on the given side of a box. offset is measured from the top-left."""
    x1, y1, x2, y2 = bbox(name)
    if side == "top":
        return (x1 + offset, y1)
    if side == "bottom":
        return (x1 + offset, y2)
    if side == "left":
        return (x1, y1 + offset)
    if side == "right":
        return (x2, y1 + offset)
    raise ValueError(side)


img = Image.new("RGB", (W, H), BG)
d = ImageDraw.Draw(img)


def draw_box(name: str) -> None:
    x1, y1, x2, y2 = bbox(name)
    d.rounded_rectangle([x1, y1, x2, y2], radius=8, fill=(255, 255, 255), outline=NAVY, width=3)
    d.rounded_rectangle([x1, y1, x2, y1 + HEADER_H], radius=8, fill=NAVY, outline=NAVY, width=3)
    d.rectangle([x1 + 2, y1 + HEADER_H - 8, x2 - 2, y1 + HEADER_H], fill=NAVY)
    tw = d.textlength(name, font=FONT_HEADER)
    d.text((x1 + (x2 - x1 - tw) / 2, y1 + 6), name, font=FONT_HEADER, fill=HEADER_TEXT)
    y = y1 + HEADER_H + 8
    for tag, col in BOXES[name]["cols"]:
        color = GOLD if tag == "PK" else (TEAL if tag == "FK" else LINE)
        if tag == "PK,FK":
            color = GOLD
        tag_txt = f"{tag:<5s}"
        d.text((x1 + 12, y), tag_txt, font=FONT_COLB, fill=color)
        d.text((x1 + 12 + 72, y), col, font=FONT_COL, fill=TEXT)
        y += ROW_H


def shorten(points, a=20, b=20):
    """Trim the two ends of a polyline in pixels."""
    pts = [tuple(map(float, p)) for p in points]
    # trim from start
    rem = a
    while len(pts) >= 2 and rem > 0:
        x0, y0 = pts[0]
        x1, y1 = pts[1]
        seg = math.hypot(x1 - x0, y1 - y0)
        if seg <= rem:
            pts.pop(0)
            rem -= seg
        else:
            t = rem / seg
            pts[0] = (x0 + (x1 - x0) * t, y0 + (y1 - y0) * t)
            rem = 0
    rem = b
    while len(pts) >= 2 and rem > 0:
        x0, y0 = pts[-1]
        x1, y1 = pts[-2]
        seg = math.hypot(x1 - x0, y1 - y0)
        if seg <= rem:
            pts.pop()
            rem -= seg
        else:
            t = rem / seg
            pts[-1] = (x0 + (x1 - x0) * t, y0 + (y1 - y0) * t)
            rem = 0
    return pts


def unit(v):
    n = math.hypot(*v)
    return (v[0] / n, v[1] / n) if n else (1.0, 0.0)


def draw_relation(points, label_one="1", label_many="N", optional_many=False, optional_one=False,
                  many_bar=False, one_bar=True, dash=None, label_pos=None, label_align="center",
                  label_one_pos=None, label_many_pos=None, hide_labels=False):
    """Draw a crow's-foot relation. points goes from the ONE side to the MANY side."""
    full = [tuple(map(float, p)) for p in points]
    s = shorten(full, 22, 26)
    if dash:
        # dashed polyline (used for the secondary receiver FK of TRANSACTION)
        for i in range(len(s) - 1):
            x0, y0 = s[i]
            x1, y1 = s[i + 1]
            seg = math.hypot(x1 - x0, y1 - y0)
            ux, uy = unit((x1 - x0, y1 - y0))
            t = 0.0
            while t < seg:
                t2 = min(seg, t + dash)
                d.line([(x0 + ux * t, y0 + uy * t), (x0 + ux * t2, y0 + uy * t2)], fill=LINE, width=2)
                t += dash * 1.8
    else:
        d.line(s, fill=LINE, width=2, joint="curve")
        for p in s[1:-1]:
            d.ellipse([p[0] - 2.5, p[1] - 2.5, p[0] + 2.5, p[1] + 2.5], fill=LINE)

    # ---- ONE side (full[0]) ----
    p0 = full[0]
    p1 = full[1]
    u = unit((p1[0] - p0[0], p1[1] - p0[1]))  # points into the line, away from the entity
    perp = (-u[1], u[0])
    if one_bar:
        bx, by = p0[0] + u[0] * 11, p0[1] + u[1] * 11
        d.line([(bx - perp[0] * 10, by - perp[1] * 10), (bx + perp[0] * 10, by + perp[1] * 10)], fill=LINE, width=2)
    if optional_one:
        cx, cy = p0[0] + u[0] * 21, p0[1] + u[1] * 21
        d.ellipse([cx - 5, cy - 5, cx + 5, cy + 5], fill=BG, outline=LINE, width=2)

    # ---- MANY side (full[-1]) ----
    q0 = full[-1]
    q1 = full[-2]
    v = unit((q1[0] - q0[0], q1[1] - q0[1]))  # points into the line, away from the entity
    perp2 = (-v[1], v[0])
    if many_bar:
        bx, by = q0[0] + v[0] * 11, q0[1] + v[1] * 11
        d.line([(bx - perp2[0] * 10, by - perp2[1] * 10), (bx + perp2[0] * 10, by + perp2[1] * 10)], fill=LINE, width=2)
    else:
        # crow's foot: apex on the line (18 px from entity), toes at the entity edge
        apex = (q0[0] + v[0] * 18, q0[1] + v[1] * 18)
        toe_c = (q0[0] + v[0] * 2, q0[1] + v[1] * 2)
        for sgn in (-1, 0, 1):
            toe = (toe_c[0] + perp2[0] * 9 * sgn, toe_c[1] + perp2[1] * 9 * sgn)
            d.line([apex, toe], fill=LINE, width=2)
    if optional_many:
        cx, cy = q0[0] + v[0] * 29, q0[1] + v[1] * 29
        d.ellipse([cx - 5, cy - 5, cx + 5, cy + 5], fill=BG, outline=LINE, width=2)

    # ---- labels ----
    def put_label(txt, pt, dx=0, dy=0, color=LINE):
        tw = d.textlength(txt, font=FONT_COLB)
        x = pt[0] + dx - tw / 2
        y = pt[1] + dy - 10
        # white halo for readability
        d.rectangle([x - 3, y - 1, x + tw + 3, y + 22], fill=BG)
        d.text((x, y), txt, font=FONT_COLB, fill=color)

    if not hide_labels and label_one and label_one_pos:
        put_label(label_one, label_one_pos, 0, 0)
    elif not hide_labels and label_one:
        put_label(label_one, p0, u[0] * 34 + perp[0] * 0, u[1] * 34 + 2)
    if not hide_labels and label_many and label_many_pos:
        put_label(label_many, label_many_pos, 0, 0)
    elif not hide_labels and label_many:
        put_label(label_many, q0, v[0] * 40, v[1] * 40 + 2)
    if label_pos:
        put_label(label_pos[0], label_pos[1], 0, 0, color=TEAL)


# ---------------------------------------------------------------------------
# Relations (one -> many), routed through free corridors of the layout
# ---------------------------------------------------------------------------
rel = []

# 1. BRANCH 1 -- N EMPLOYEE (short link: symbols only, legend explains)
rel.append(dict(points=[edge_point("BRANCH", "right", 55), edge_point("EMPLOYEE", "left", 55)], hide_labels=True))
# 2. BRANCH 1 -- N ACCOUNT
rel.append(dict(points=[edge_point("BRANCH", "bottom", 120), edge_point("ACCOUNT", "top", 120)]))
# 3. CUSTOMER 1 -- N LOAN
rel.append(dict(points=[edge_point("CUSTOMER", "bottom", 220), edge_point("LOAN", "top", 220)]))
# 4. CUSTOMER 1 -- N CUSTOMER_ACCOUNT
rel.append(dict(points=[edge_point("CUSTOMER", "bottom", 90), (850, 250), (520, 250), edge_point("CUSTOMER_ACCOUNT", "top", 125)]))
# 5. CUSTOMER 1 -- N LOAN_PAYMENT (via gap above row 2)
rel.append(dict(points=[edge_point("CUSTOMER", "right", 55), (1122, 95), (1122, 250), (1365, 250), edge_point("LOAN_PAYMENT", "top", 180)]))
# 6. CUSTOMER 1 -- N CARD (corridor between col B/C then gap above row 3)
rel.append(dict(points=[edge_point("CUSTOMER", "left", 45), (742, 85), (742, 612), (192, 612), edge_point("CARD", "top", 162)]))
# 7. ACCOUNT 1 -- N CUSTOMER_ACCOUNT (short link: symbols only)
rel.append(dict(points=[edge_point("ACCOUNT", "right", 55), edge_point("CUSTOMER_ACCOUNT", "left", 55)], hide_labels=True))
# 8. ACCOUNT 1 -- N CARD
rel.append(dict(points=[edge_point("ACCOUNT", "bottom", 108), edge_point("CARD", "top", 108)]))
# 9. ACCOUNT 1 -- N LOAN_PAYMENT (corridor below row 2)
rel.append(dict(points=[edge_point("ACCOUNT", "bottom", 200), (230, 545), (1365, 545), edge_point("LOAN_PAYMENT", "bottom", 180)]))
# 10. LOAN 1 -- N LOAN_PAYMENT (short link: symbols only)
rel.append(dict(points=[edge_point("LOAN", "right", 55), edge_point("LOAN_PAYMENT", "left", 55)], hide_labels=True))
# 11. EMPLOYEE 0..1 -- 0..N TRANSACTION (corridor left of col B)
rel.append(dict(points=[edge_point("EMPLOYEE", "left", 55), (377, 95), (377, 624), (465, 624), edge_point("TRANSACTION", "top", 70)],
                label_one="0..1", label_one_pos=(424, 224), label_many="", optional_one=True, optional_many=True))
# 12. CARD 0..1 -- 0..N TRANSACTION (short link: symbols only)
rel.append(dict(points=[edge_point("CARD", "right", 70), edge_point("TRANSACTION", "left", 70)],
                label_one="0..1", label_many="0..N", optional_one=True, optional_many=True, hide_labels=True))
# 13. EXTERNAL_CUSTOMER 0..1 -- 0..N TRANSACTION (around right and bottom)
rel.append(dict(points=[edge_point("EXTERNAL_CUSTOMER", "right", 55), (1588, 95), (1588, 940), (600, 940), edge_point("TRANSACTION", "bottom", 205)],
                label_one="0..1", label_one_pos=(1610, 200), label_many="0..N", optional_one=True, optional_many=True))
# 14. ACCOUNT 1 -- N TRANSACTION (sender and receiver)
rel.append(dict(points=[edge_point("ACCOUNT", "bottom", 280), (310, 570), (800, 570), edge_point("TRANSACTION", "top", 405)],
                label_many="0..N", label_many_pos=(800, 602), label_pos=("sender / receiver", (500, 550))))

for r in rel:
    draw_relation(**r)

for name in BOXES:
    draw_box(name)

# Legend
ly = 965
d.line([(30, ly + 12), (70, ly + 12)], fill=LINE, width=2)
d.line([(50, ly + 2), (50, ly + 22)], fill=LINE, width=2)
d.text((82, ly), "one (exactly 1)", font=FONT_LEGEND, fill=TEXT)
# crow foot sample
cx = 250
d.line([(cx, ly + 12), (cx + 34, ly + 12)], fill=LINE, width=2)
for dy in (-9, 0, 9):
    d.line([(cx, ly + 12), (cx + 14, ly + 12 + dy)], fill=LINE, width=2)
d.text((cx + 46, ly), "many (N)", font=FONT_LEGEND, fill=TEXT)
# optional circle sample
cx = 400
d.ellipse([cx, ly + 6, cx + 12, ly + 18], fill=BG, outline=LINE, width=2)
d.text((cx + 22, ly), "optional (0)", font=FONT_LEGEND, fill=TEXT)
d.text((590, ly), "PK = Primary Key    FK = Foreign Key", font=FONT_LEGEND, fill=TEXT)
d.text((1120, ly), "Derived from 02_schema.sql (10 tables)", font=FONT_LEGEND, fill=TEXT)

OUT.parent.mkdir(parents=True, exist_ok=True)
img.save(OUT, optimize=True)
print("saved", OUT, img.size)
