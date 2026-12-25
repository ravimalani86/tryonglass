"""Create original aligned transparent front-facing 2D eyewear sprites.
No external images. Coordinates share pupil centers at ~288 and 736.
Requires Pillow (only for regenerating already bundled art).
"""
from PIL import Image, ImageDraw
import os
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "glasses"
OUT.mkdir(exist_ok=True, parents=True)
W,H = 1024,420

# Coordinates in the left half; mirror them for the right lens.
SHAPES = {
    "wayfarer": [
        ("M",66,112),("C",135,66,355,64,458,103),
        ("C",489,115,492,159,482,218),("C",470,318,420,365,292,363),
        ("C",165,361,111,326,89,252),("C",66,190,50,141,66,112),("Z",)
    ],
    "optical": [
        ("M",78,117),("C",145,82,360,80,453,112),
        ("C",482,125,485,160,477,215),("C",467,312,433,348,292,349),
        ("C",155,350,109,316,91,244),("C",75,186,66,135,78,117),("Z",)
    ],
    "aviator": [
        ("M",89,94),("C",180,61,370,64,450,108),
        ("C",489,130,486,185,460,242),("C",431,317,365,384,287,368),
        ("C",184,349,113,277,82,210),("C",60,156,65,113,89,94),("Z",)
    ],
    "round": [
        ("M",284,59),("C",416,59,492,129,492,215),
        ("C",492,316,406,375,285,375),("C",160,375,76,310,76,215),
        ("C",76,121,159,59,284,59),("Z",)
    ],
    "soft": [
        ("M",283,70),("C",403,70,477,112,485,199),
        ("C",491,292,421,355,289,356),("C",165,357,86,299,84,215),
        ("C",81,118,169,70,283,70),("Z",)
    ]
}
def flatten(commands, mirror=False, shrink=1.0):
    points=[]
    cx,cy=284,215
    def transform(x,y):
        x=cx+(x-cx)*shrink; y=cy+(y-cy)*shrink
        return (W-x if mirror else x,y)
    for cmd,*args in commands:
        if cmd=="M" or cmd=="L": points.append(transform(*args))
        elif cmd=="C":
            p0=points[-1]; p1=transform(*args[:2]); p2=transform(*args[2:4]); p3=transform(*args[4:6])
            for i in range(1,41):
                t=i/40; r=1-t
                points.append(tuple(r**3*p0[k]+3*r*r*t*p1[k]+3*r*t*t*p2[k]+t**3*p3[k] for k in (0,1)))
        elif cmd=="Z": points.append(points[0])
    return points

def mask_for(commands, shrink):
    m=Image.new("L",(W*2,H*2),0)
    d=ImageDraw.Draw(m)
    for mirror in (False,True):
        d.polygon([(round(x*2),round(y*2)) for x,y in flatten(commands,mirror,shrink)],fill=255)
    return m.resize((W,H),Image.Resampling.LANCZOS)

def gradient(top,bottom):
    pix=Image.new("RGBA",(W,H)); d=ImageDraw.Draw(pix)
    for y in range(H):
        t=y/(H-1)
        rgba=tuple(round(a+(b-a)*t) for a,b in zip(top,bottom))
        d.line((0,y,W,y),fill=rgba)
    return pix

def curve(im, commands, color, width):
    points=flatten(commands)
    d=ImageDraw.Draw(im)
    d.line(points,fill=color,width=width,joint="curve")
    for x,y in (points[0],points[-1]):
        d.ellipse((x-width/2,y-width/2,x+width/2,y+width/2),fill=color)

def frame(name, shape, rim, rim2, glass1, glass2, shrink, double_bridge=False):
    outline=mask_for(SHAPES[shape],1)
    inner=mask_for(SHAPES[shape],shrink)
    # Draw metal/acrylic arms and a center bridge before composing lenses.
    im=Image.new("RGBA",(W,H))
    d=ImageDraw.Draw(im)
    d.rounded_rectangle((22,124,113,159),radius=11,fill=rim)
    d.rounded_rectangle((911,124,1002,159),radius=11,fill=rim)
    curve(im,[("M",465,154),("C",486,115,538,115,559,154)],rim,16 if shrink>.93 else 25)
    if double_bridge:
        curve(im,[("M",440,99),("C",485,81,539,81,584,99)],rim,10)
    # Frame outer shell. Remove lens cut-outs and tint the underlying glass.
    from PIL import ImageChops
    ring=ImageChops.subtract(outline,inner)
    rgba=gradient(rim2,rim)
    im.paste(rgba,(0,0),ring)
    lens=gradient(glass1,glass2)
    # Apply the lens shape to its own alpha exactly once.
    lens.putalpha(ImageChops.multiply(lens.getchannel("A"),inner))
    im=Image.alpha_composite(im,lens)
    # Tiny hinge insets with a subtle realistic highlight.
    d=ImageDraw.Draw(im)
    for x in (86,938):
        d.rounded_rectangle((x-9,130,x+9,136),radius=3,fill=(177,187,195,220))
    im.save(OUT / (name+".png"),optimize=True)

frame("classic_black","wayfarer",(17,19,25,255),(61,65,70,255),(10,16,24,238),(41,49,65,203),.84)
frame("optical_black","optical",(19,23,30,255),(65,72,83,255),(186,217,236,17),(221,239,248,7),.925)
frame("blue_aviator","aviator",(167,146,103,255),(230,212,173,255),(23,79,144,220),(92,180,220,170),.96,True)
frame("round_sun","round",(37,24,21,255),(130,77,48,255),(61,38,31,232),(145,95,63,182),.92)
frame("soft_round","soft",(28,53,78,255),(86,124,148,255),(184,218,236,17),(223,242,251,9),.94)
print("Generated",len(list(OUT.glob("*.png"))),"sprites")

# Weekly collection: one source file for the Flutter material catalog and PNG thumbnails.
import json
variants = json.loads((ROOT / "tool" / "weekly_frames.json").read_text())
families = {
    "classic_black": ("wayfarer", "sunglasses"),
    "optical_black": ("optical", "eyeglasses"),
    "blue_aviator": ("aviator", "aviators"),
    "round_sun": ("round", "sunglasses"),
    "soft_round": ("soft", "eyeglasses"),
}
def rgb(value):
    return tuple(bytes.fromhex(value)) + (255,)
def argb(value):
    a, r, g, b = bytes.fromhex(value)
    return (r, g, b, a)
dart = ["// Generated by tool/create_frames.py from tool/weekly_frames.json.", "part of 'glasses.dart';", "", "const weeklyFrames = <GlassesFrame>["]
for id, name, base, week, rim, highlight, lens, lower, opening, depth in variants:
    shape, category = families[base]
    frame(id, shape, rgb(rim), rgb(highlight), argb(lens), argb(lower), opening, shape == "aviator")
    dart.append(f"  GlassesFrame('{id}', '{name}', FrameCategory.{category}, variant: FrameVariant('{base}', {week}, 0xff{rim}, 0xff{highlight}, 0x{lens}, 0x{lower}, {opening}, {depth})),")
dart.append("];")
(ROOT / "lib" / "models" / "weekly_catalog.dart").write_text("\n".join(dart) + "\n")
print("Generated",len(variants),"weekly designs")
