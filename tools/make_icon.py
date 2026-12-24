#!/usr/bin/env python3
"""앱 아이콘 (딥 그린 코트 + 흰 라인 + 라임 테니스공). 외부 그림 없이 직접 그린다. 필요: Pillow
사용: python3 -I tools/make_icon.py CourtN/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png"""
import sys
from PIL import Image, ImageDraw

S = 4096  # 4배로 그려 줄이면 가장자리가 매끈하다
image = Image.new("RGB", (S, S), "#1F5E43")
draw = ImageDraw.Draw(image)
line = "#F4F8F0"
w = 84
# 코트 라인: 세로 두 줄, 서비스 라인, 센터 라인
for x in (760, S - 760):
    draw.rectangle((x - w // 2, 0, x + w // 2, S), fill=line)
draw.rectangle((760, 1000 - w // 2, S - 760, 1000 + w // 2), fill=line)
draw.rectangle((S // 2 - w // 2, 1000, S // 2 + w // 2, S), fill=line)

r, cx, cy = 1130, S // 2, 2250
draw.ellipse((cx - r - 110, cy - r - 110, cx + r + 110, cy + r + 110), fill="#1F5E43")
ball = Image.new("RGB", (S, S), "#C9E84B")
seam = ImageDraw.Draw(ball)
k = 1250
for side in (-1, 1):
    x = cx + side * 1650
    seam.ellipse((x - k, cy - k, x + k, cy + k), outline=line, width=130)
mask = Image.new("L", (S, S), 0)
ImageDraw.Draw(mask).ellipse((cx - r, cy - r, cx + r, cy + r), fill=255)
image.paste(ball, (0, 0), mask)
image.resize((1024, 1024), Image.LANCZOS).save(sys.argv[1])
