#!/usr/bin/env python3
"""앱 아이콘. 1024 기준 좌표를 4배(4096)로 그린 뒤 LANCZOS 로 줄인다. 알파 채널 없는 RGB PNG. 필요: Pillow
사용: python3 -I tools/make_icon.py CourtN/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png"""
import sys
from PIL import Image, ImageDraw

SIZE, K = 1024, 4
BACKGROUND, CREAM, LIME = "#1B4836", "#F9F6E7", "#D8EF49"

image = Image.new("RGB", (SIZE * K, SIZE * K), BACKGROUND)
draw = ImageDraw.Draw(image)


def box(x0, y0, x1, y1):
    """Pillow 는 오른쪽 · 아래 끝 픽셀도 칠하므로 1 을 뺀다"""
    return (x0 * K, y0 * K, x1 * K - 1, y1 * K - 1)


def circle(cx, cy, r, color):
    draw.ellipse(box(cx - r, cy - r, cx + r, cy + r), fill=color)


draw.rounded_rectangle(box(151, 483, 872, 539), radius=12 * K, fill=CREAM)
circle(391, 299, 79, CREAM)
circle(632, 724, 79, LIME)

image.resize((SIZE, SIZE), Image.LANCZOS).save(sys.argv[1], format="PNG")
