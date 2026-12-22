# Merge recolored panel A and panel B into the combined Figure 1, keeping the
# pixel height of the currently embedded combined image so docx extents stay valid.
import os
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

COL = Path(os.environ["MIMIC_PROJ"]) / "color"
# pixel canvas of the combined Figure 1 as shipped in figs/v22/Fig1.png (same extents as the docx embed)
old = Image.open(Path(os.environ["MIMIC_PROJ"]) / "figs" / "v22" / "Fig1.png")
W, oldH = old.size
print("old combined size", W, oldH)

A = Image.open(COL / "fig1_flow_color.png").convert("RGB")
B = Image.open(COL / "fig1B_flow_color.png").convert("RGB")
a = A.resize((W, round(A.height * W / A.width)), Image.LANCZOS)
top, gap, bottom = 180, 90, 40
bH = oldH - top - a.height - gap - bottom
b = B.resize((W, bH), Image.LANCZOS)
canvas = Image.new("RGB", (W, oldH), "white")
canvas.paste(a, (0, top))
canvas.paste(b, (0, top + a.height + gap))

font = None
for name in ("arialbd.ttf", "DejaVuSans-Bold.ttf"):
    try:
        font = ImageFont.truetype(name, 76)
        break
    except OSError:
        pass
draw = ImageDraw.Draw(canvas)
if font is not None:
    draw.text((34, 34), "A", fill="black", font=font)
    draw.text((34, top + a.height + 18), "B", fill="black", font=font)
canvas.save(COL / "fig1_flow_combined_color.png", dpi=(300, 300))
print("wrote combined", canvas.size)