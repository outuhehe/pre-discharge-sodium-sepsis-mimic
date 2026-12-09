# Compose the submitted Figure 2 from panel A (MIMIC-IV) and panel B (eICU-CRD).
# Input:  figs/Figure2_A_MIMIC.png, figs/Figure2_B_eICU.png
# Output: figs/Figure2.png and fig/T1_sodium/fig2_flow_cohort.png
# The two panels are stacked, not redrawn: their counts come from the SQL and R stages.
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
A = Image.open(ROOT / "figs" / "Figure2_A_MIMIC.png").convert("RGB")
B = Image.open(ROOT / "figs" / "Figure2_B_eICU.png").convert("RGB")

W = 2160
a = A.resize((W, round(A.height * W / A.width)), Image.LANCZOS)
b = B.resize((W, round(B.height * W / B.width)), Image.LANCZOS)
top = 180
gap = 90
H = top + a.height + gap + b.height + 40
canvas = Image.new("RGB", (W, H), "white")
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

for out in (ROOT / "figs" / "Figure2.png", ROOT / "fig" / "T1_sodium" / "fig2_flow_cohort.png"):
    out.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out, dpi=(300, 300))
print("wrote", canvas.size)
