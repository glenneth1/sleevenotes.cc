"""Draw the house sleeves, paper texture and vinyl. No official cover art.

Run with uv run --with numpy --with pillow --with 'fonttools[woff]' tools/press.py
"""
from io import BytesIO
from pathlib import Path

import numpy as np
from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw, ImageFont

STATIC = Path(__file__).resolve().parents[1] / "static"
ART = STATIC / "art"
SIZE = 960
Y, X = np.mgrid[0:SIZE, 0:SIZE] / SIZE
RNG = np.random.default_rng(33)
PAPER, INK = "#f8edcf", "#191922"


def font(name, height):
    face = TTFont(STATIC / "fonts" / (name + ".woff2"))
    face.flavor = None
    buf = BytesIO()
    face.save(buf)
    buf.seek(0)
    return ImageFont.truetype(buf, height)


def grain(image, strength):
    pixels = np.array(image, dtype=float)
    noise = RNG.normal(0, strength, (*pixels.shape[:2], 1))
    return Image.fromarray(np.clip(pixels + noise, 0, 255).astype("uint8"))


def vinyl():
    x, y = X - .5, Y - .5
    r = np.hypot(x, y) * SIZE
    angle = np.arctan2(y, x)
    shine = 58 * np.cos(angle + .66) ** 20 + 23 * np.cos(angle - .88) ** 12
    grooves = 9 * np.cos(2.44 * r) + 4 * np.cos(.72 * r)
    light = 18 + shine + grooves
    for gap in (204, 245, 301, 362, 408, 466, 474):
        light = np.where(abs(r-gap) < 3, 9 + .6 * shine, light)
        light = np.where(abs(r-gap-3) < 1, 44 + shine, light)
    disc = Image.fromarray(np.stack([light, light, light+4], axis=-1).astype("uint8"))
    d = ImageDraw.Draw(disc)
    d.ellipse((319,319,641,641), "#bd4424", outline="#64281f", width=3)
    d.ellipse((326,326,634,634), "#eb6038", outline=INK, width=2)
    d.ellipse((399,399,561,561), outline="#af3d23", width=2)
    for t, y, size in (("SLEEVENOTES",382,34),("STEREO",570,18)):
        d.text((480,y), t, INK, font=font("barlow-condensed", size), anchor="mm")
    d.text((590,480), "A", INK, font=font("barlow-condensed", 55), anchor="mm")
    disc = grain(disc, 2)
    disc.putalpha(Image.fromarray(np.where((r<479) & (r>10),255,0).astype("uint8")))
    disc.save(ART / "vinyl.webp", quality=92)


def sleeve(index, name, bg, fg, accent, style):
    u, v = X - .5, Y - .64
    radius = np.hypot(u,v)
    if style == "keys":
        # Bend a keyboard into a descending ribbon.
        t = Y + .15 * np.sin(5*X + .5) - .10*X - .042
        stripe = (X + .36*t + .035*np.sin(11*t)) * 16
        mask = (t > .37) & (t < .78)
        black = ((stripe % 1 < .042) |
                 ((stripe % 1 < .58) & (t < .61) & ~np.isin(stripe.astype(int)%7,[2,6])))
        pixels = np.select([mask & black, mask], [1, 2], 0)
    elif style == "hills":
        pixels = np.where(np.hypot(u-.09,v+.16)<.225,2,0)
        for n in range(9):
            ridge = .52 + n*.06 + .07*np.sin(X*6+n*.65)
            for f in (9, 25, 71, 155, 380):
                ridge += RNG.normal(0, .22 / f, (1, 1)) * np.sin(X*f+n)
            pixels = np.where(Y>ridge, [1,0,1,2][n%4], pixels)
    elif style == "echo":
        rings = (radius + .04*np.sin(12*u+7*v)) * 42
        pixels = np.select([radius<.087, (rings%1 < .55) & (radius < .39)], [2,1],0)
    elif style == "fold":
        pixels = np.select([abs(v+.45*u) < .18, abs(v-.68*u) < .14], [2,1],0)
        pixels = np.where(((X*56)%1 > .68) & (Y>.28), np.roll(pixels,90,axis=0),pixels)
    else:
        k = X + .38*Y + .13*np.sin(Y*11)
        pixels = np.where(Y>.3, ((k*10).astype(int) % 3), 0)
        pixels = np.where(radius<.24, (pixels+1)%3, pixels)
    design = Image.fromarray(pixels.astype("uint8"))
    design.putpalette([int(c[i:i+2],16) for c in [bg,fg,accent] for i in [1,3,5]])
    img = design.convert("RGB")
    d = ImageDraw.Draw(img)
    caption = font("manrope", 23)
    caption.set_variation_by_axes([700])
    d.text((53,41), "SLEEVENOTES   /   ALBUM REVIEW", fg, font=caption)
    d.text((907,41), "STEREO", fg, font=caption, anchor="ra")
    d.line((53,82,907,82), fg, 3)
    label = font("barlow-condensed", 180)
    size = min(180,int(180*846/d.textlength(name.upper(),label)))
    d.text((48,108), name.upper(), fg, font=font("barlow-condensed",size), anchor="lt")
    if style == "keys":
        d.ellipse((648,255,858,465), INK)
        d.ellipse((702,309,804,411), bg)
        d.ellipse((746,353,760,367), PAPER)
    for n in range(4):
        d.line((7+n*3,0,7+n*3,SIZE),fill=(0,0,0) if n==0 else fg,width=1)
    cover = grain(img,13)
    cover.save(ART / (index+".webp"),quality=79)
    cover.resize((192,192),Image.Resampling.LANCZOS).save(ART / (index+"-small.webp"),quality=86)


if __name__ == "__main__":
    vinyl()
    grain(Image.new("RGB",(160,160),"#808080"),24).save(ART/"grain.webp", quality=80)
    for cover in [
        ("yard-act-little-music","Yard Act","#f05129",INK,PAPER,"keys"),
        ("tricky-different-when-its-silent","Tricky",INK,"#d4c0e4","#fb6139","fold"),
        ("boards-of-canada-inferno","Boards of Canada","#94b6b7",INK,"#fcc164","hills"),
        ("pyecorneraudio-sun","Pye Corner Audio","#ffbb48",INK,"#c63522","echo"),
        ("bdrmm-microtonic","bdrmm","#313774","#ffc1bd","#b55994","shift"),
        ("weatherstation","The Weather Station","#e3d6bf","#223b36","#7f9d8e","hills"),
        ("dealmore","Kim Deal","#be2846",PAPER,"#20183e","echo"),
        ("primalhead","Primal Scream","#dbe556",INK,"#ed4b38","fold"),
        ("halseyimp","Halsey","#efb096","#583053","#ffe0a9","shift"),
        ("lykkeeye","Lykke Li","#173b58","#edc1b4","#f6dcb3","echo"),
        ("porridgeradio","Porridge Radio","#778e62",PAPER,"#da7134","hills"),
    ]:
        sleeve(*cover)
