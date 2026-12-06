#!/usr/bin/env python3
"""Generate the Nautilus app icons and the cover-art placeholder."""

import math
import os

from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
S = 2048


def gradient(size, top, bottom):
    image = Image.new("RGB", (size, size))
    draw = ImageDraw.Draw(image)
    for y in range(size):
        t = y / (size - 1)
        draw.line(
            [(0, y), (size, y)],
            fill=(
                int(top[0] + (bottom[0] - top[0]) * t),
                int(top[1] + (bottom[1] - top[1]) * t),
                int(top[2] + (bottom[2] - top[2]) * t),
            ),
        )
    return image


def spiral_points(cx, cy, turns, radius, decay):
    points = []
    steps = 900
    for i in range(steps + 1):
        t = i / steps
        theta = t * turns * 2.0 * math.pi
        r = radius * (decay ** (theta / (2.0 * math.pi)))
        points.append((cx + r * math.cos(theta), cy + r * math.sin(theta)))
    return points


def make_icon():
    # Deep teal circle, like the stock Sailfish launcher icons.
    image = gradient(S, (26, 155, 181), (5, 38, 58)).convert("RGBA")
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).ellipse((0, 0, S - 1, S - 1), fill=255)
    image.putalpha(mask)

    # Soft highlight at the top.
    glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    glow_draw = ImageDraw.Draw(glow)
    glow_draw.ellipse((-S * 0.35, -S * 0.85, S * 1.35, S * 0.35),
                      fill=(255, 255, 255, 70))
    glow = glow.filter(ImageFilter.GaussianBlur(S * 0.08))
    image = Image.alpha_composite(image, Image.composite(
        glow, Image.new("RGBA", (S, S), (0, 0, 0, 0)), mask))

    draw = ImageDraw.Draw(image)
    cx = S * 0.5
    cy = S * 0.52

    # Nautilus shell: a bold white logarithmic spiral.
    points = spiral_points(cx, cy, 2.75, S * 0.335, 0.58)
    draw.line(points, fill=(255, 255, 255, 255), width=int(S * 0.045),
              joint="curve")

    # Small filled centre so the spiral reads at launcher sizes.
    centre_r = S * 0.026
    draw.ellipse((cx - centre_r, cy - centre_r, cx + centre_r, cy + centre_r),
                 fill=(255, 255, 255, 255))

    # Three shell ribs for a bit of structure.
    for angle in (-2.55, -1.75, -0.95):
        r0 = S * 0.10
        r1 = S * 0.245
        x0 = cx + r0 * math.cos(angle)
        y0 = cy + r0 * math.sin(angle)
        x1 = cx + r1 * math.cos(angle)
        y1 = cy + r1 * math.sin(angle)
        draw.line([(x0, y0), (x1, y1)], fill=(255, 255, 255, 210),
                  width=int(S * 0.024))

    for size in (86, 108, 128, 172, 256):
        folder = os.path.join(ROOT, "icons", "{}x{}".format(size, size))
        os.makedirs(folder, exist_ok=True)
        image.resize((size, size), Image.LANCZOS).save(
            os.path.join(folder, "harbour-nautilus.png"))

    print("icons written")


def make_placeholder():
    size = 512
    image = gradient(size, (38, 56, 70), (14, 22, 30)).convert("RGBA")
    draw = ImageDraw.Draw(image)

    # A simple white quaver.
    draw.ellipse((140, 310, 250, 390), fill=(235, 240, 245, 255))
    draw.rectangle((232, 150, 252, 345), fill=(235, 240, 245, 255))
    draw.polygon([(252, 150), (360, 182), (340, 246), (252, 214)],
                 fill=(235, 240, 245, 255))

    path = os.path.join(ROOT, "qml", "images", "cover-placeholder.png")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    image.save(path)
    print("placeholder written")


if __name__ == "__main__":
    make_icon()
    make_placeholder()
