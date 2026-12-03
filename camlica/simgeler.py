# Çamlıca logosundan bütün simgeleri üretir. Çalıştırma: python camlica/simgeler.py (depo kökünden)
import base64, io
from PIL import Image

src = Image.open("camlica/logo-kaynak.png").convert("RGBA")
w, h = src.size
kenar = max(w, h)
kare = Image.new("RGBA", (kenar, kenar), (0, 0, 0, 0))
kare.paste(src, ((kenar - w) // 2, (kenar - h) // 2), src)

def boyut(n):
    return kare.resize((n, n), Image.LANCZOS)

ico_boyut = [(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)]
for yol in ["res/icon.ico", "res/tray-icon.ico", "flutter/windows/runner/resources/app_icon.ico"]:
    boyut(256).save(yol, sizes=ico_boyut)
for yol, n in [("res/icon.png", 512), ("res/mac-icon.png", 512), ("res/32x32.png", 32), ("res/64x64.png", 64),
               ("res/128x128.png", 128), ("res/128x128@2x.png", 256), ("flutter/assets/icon.png", 256)]:
    boyut(n).save(yol)

buf = io.BytesIO(); boyut(256).save(buf, "PNG")
b64 = base64.b64encode(buf.getvalue()).decode()
svg = ('<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" '
       'width="256" height="256" viewBox="0 0 256 256">'
       f'<image width="256" height="256" xlink:href="data:image/png;base64,{b64}"/></svg>\n')
for yol in ["flutter/assets/icon.svg", "res/logo.svg", "res/scalable.svg"]:
    open(yol, "w", encoding="utf-8").write(svg)
print("tamam")
