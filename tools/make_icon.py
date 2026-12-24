#!/usr/bin/env python3
"""Generate the Perudo LAN app icon for Android and iOS."""
import json
import os
from PIL import Image, ImageDraw

APP = "/root/perudo/app"
SIZE = 1024

def rounded_rect(draw, box, radius, fill):
    draw.rounded_rectangle(box, radius=radius, fill=fill)

def star(draw, cx, cy, r_out, r_in, fill):
    import math
    pts = []
    for i in range(10):
        r = r_out if i % 2 == 0 else r_in
        a = -math.pi / 2 + i * math.pi / 5
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    draw.polygon(pts, fill=fill)

def make_icon(size=SIZE):
    img = Image.new("RGBA", (size, size), (18, 16, 26, 255))
    d = ImageDraw.Draw(img)
    # vertical gradient background
    for y in range(size):
        t = y / size
        c = (int(58 + 42 * t), int(38 + 24 * t), int(132 + 60 * t), 255)
        d.line([(0, y), (size, y)], fill=c)

    # two dice
    s = int(size * 0.40)
    gap = int(size * 0.06)
    left = (size - (s * 2 + gap)) // 2
    top = (size - s) // 2

    # back die (green paco die)
    x2, y2 = left + s + gap, top - int(size * 0.05)
    d.rounded_rectangle([x2, y2, x2 + s, y2 + s], radius=int(s * 0.2),
                        fill=(46, 125, 50, 255), outline=(20, 60, 24, 255), width=int(size*0.008))
    star(d, x2 + s * 0.35, y2 + s * 0.3, s * 0.10, s * 0.045, (255, 255, 255, 255))
    star(d, x2 + s * 0.68, y2 + s * 0.7, s * 0.10, s * 0.045, (255, 255, 255, 255))

    # front die (white)
    x1, y1 = left, top + int(size * 0.05)
    d.rounded_rectangle([x1, y1, x1 + s, y1 + s], radius=int(s * 0.2),
                        fill=(255, 255, 255, 255), outline=(210, 210, 220, 255), width=int(size*0.008))
    r = s * 0.075
    pips = [(0.27, 0.27), (0.73, 0.27), (0.5, 0.5), (0.27, 0.73), (0.73, 0.73)]
    for px, py in pips:
        d.ellipse([x1 + s * px - r, y1 + s * py - r, x1 + s * px + r, y1 + s * py + r],
                  fill=(27, 27, 27, 255))
    return img

def main():
    icon = make_icon()
    # --- Android mipmaps ---
    android_sizes = {
        "mipmap-mdpi": 48, "mipmap-hdpi": 72, "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144, "mipmap-xxxhdpi": 192,
    }
    for folder, px in android_sizes.items():
        p = f"{APP}/android/app/src/main/res/{folder}/ic_launcher.png"
        icon.resize((px, px), Image.LANCZOS).save(p)
        print("android:", p, px)

    # --- iOS app icon set ---
    set_dir = f"{APP}/ios/Runner/Assets.xcassets/AppIcon.appiconset"
    contents = json.load(open(f"{set_dir}/Contents.json"))
    for entry in contents["images"]:
        name = entry.get("filename")
        if not name:
            continue
        base = float(entry["size"].split("x")[0])
        scale = float(entry["scale"].rstrip("x"))
        px = int(round(base * scale))
        icon.resize((px, px), Image.LANCZOS).convert("RGB").save(f"{set_dir}/{name}")
        print("ios:", name, px)

    # --- store the master ---
    os.makedirs(f"{APP}/assets", exist_ok=True)
    icon.save(f"{APP}/assets/app_icon.png")
    print("master:", f"{APP}/assets/app_icon.png")

if __name__ == "__main__":
    main()
