#!/usr/bin/env python3
"""从已抠图的玻璃前景生成小组件素材，保留 Android 13+ 的镂空主题图标。

运行 python3 scripts/gen_adaptive_icons.py 后执行 dart run flutter_launcher_icons。
原始前景 assets/icon/glass_master.png 不由脚本覆盖。
"""

from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "assets" / "icon"

CANVAS = 1024  # adaptive 图层画布
SS = 4  # 超采样倍数

# 单色图层沿用原有 assets/logo.svg 的 256 viewBox 几何。
SCALE = 3.3
OFF_X = CANVAS / 2 - 128 * SCALE
OFF_Y = CANVAS / 2 - 119 * SCALE


def set_content_ratio(ratio):
    """设置内容(高 190 单位)占画布的比例,居中。"""
    global SCALE, OFF_X, OFF_Y
    SCALE = CANVAS * ratio / 190
    OFF_X = CANVAS / 2 - 128 * SCALE
    OFF_Y = CANVAS / 2 - 119 * SCALE

def pt(x, y):
    """256 坐标 → 超采样画布坐标"""
    return ((x * SCALE + OFF_X) * SS, (y * SCALE + OFF_Y) * SS)


def d(v):
    """256 尺度的长度 → 超采样画布长度"""
    return v * SCALE * SS


def ellipse_box(cx, cy, rx, ry):
    x0, y0 = pt(cx - rx, cy - ry)
    x1, y1 = pt(cx + rx, cy + ry)
    return [x0, y0, x1, y1]


def thick_line(draw, p0, p1, width, fill):
    """带圆头端点的粗线(PIL line 无 cap,用端点圆补)"""
    draw.line([p0, p1], fill=fill, width=int(width))
    for p in (p0, p1):
        r = width / 2
        draw.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r], fill=fill)


def antenna_points(side):
    """触角三次贝塞尔采样:M128,66 c 0,-14 10,-26 24,-28(side=±1 镜像)"""
    p0 = (128, 66)
    p1 = (128, 52)
    p2 = (128 + side * 10, 40)
    p3 = (128 + side * 24, 38)
    pts = []
    for i in range(21):
        t = i / 20
        x = ((1 - t) ** 3 * p0[0] + 3 * (1 - t) ** 2 * t * p1[0]
             + 3 * (1 - t) * t**2 * p2[0] + t**3 * p3[0])
        y = ((1 - t) ** 3 * p0[1] + 3 * (1 - t) ** 2 * t * p1[1]
             + 3 * (1 - t) * t**2 * p2[1] + t**3 * p3[1])
        pts.append(pt(x, y))
    return pts


def draw_antennae(draw, width, fill):
    for side in (1, -1):
        pts = antenna_points(side)
        for a, b in zip(pts, pts[1:]):
            thick_line(draw, a, b, width, fill)


def gen_monochrome():
    """单色版(选型 C「实心剪影」,2026-06-11 拍板):themed icon 只取 alpha 通道,
    特征全部用实心形 + 透明镂空表达,最接近 Google 官方 glyph 的粗壮风格:
    - 翅膀:实心椭圆,与头/身体之间留**负空间缝**(对应彩色版翅膀与身体的颜色
      分界;试过连体版,翅膀和头身糊成一团,拍板保留缝)
    - 头:实心圆 + 镂空眼睛
    - 身体:实心椭圆 + 镂空条纹缝
    - 触角:粗线
    画布占比 0.75:留白对齐 Gmail/Photos 等官方图标(0.90 太满,显得拥挤)。
    """
    set_content_ratio(0.75)
    # 用 L 模式画 alpha 蒙版:255=形状,0=透明(可表达镂空)
    mask = Image.new("L", (CANVAS * SS, CANVAS * SS), 0)
    dr = ImageDraw.Draw(mask)
    # 翅膀(实心,先画;比彩色版外移并加大一号 —— 负空间缝会吃掉贴近主体的部分)
    dr.ellipse(ellipse_box(84, 128, 31, 20), fill=255)
    dr.ellipse(ellipse_box(172, 128, 31, 20), fill=255)
    # 负空间缝:用放大的头/身体轮廓挖掉翅膀贴近主体的部分,留出分隔
    # (缝宽 3/3.5 单位:大尺寸有分界,小尺寸近乎连体 —— 试过 6/7 嫌宽、连体嫌糊)
    dr.ellipse(ellipse_box(128, 106, 39, 39), fill=0)
    dr.ellipse(ellipse_box(128, 174, 57.5, 43.5), fill=0)
    # 触角
    draw_antennae(dr, d(12), 255)
    # 头(实心)
    dr.ellipse(ellipse_box(128, 106, 36, 36), fill=255)
    # 身体(实心)
    dr.ellipse(ellipse_box(128, 174, 54, 40), fill=255)
    # 条纹:镂空缝(横穿身体,缝间留足实心带,小尺寸不糊)
    thick_line(dr, pt(66, 172), pt(190, 172), d(9), 0)
    thick_line(dr, pt(66, 191), pt(190, 191), d(9), 0)
    # 眼睛:镂空(透出背景色成为"眼睛")
    dr.ellipse(ellipse_box(116, 102, 8, 8), fill=0)
    dr.ellipse(ellipse_box(140, 102, 8, 8), fill=0)

    mask = mask.resize((CANVAS, CANVAS), Image.LANCZOS)
    out = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 255))
    out.putalpha(mask)
    return out


def gen_preview(mono):
    """模拟 Pixel themed icon 亮/暗效果,纯预览用"""
    size = 512
    pad = 40
    glyph = mono.resize((size, size), Image.LANCZOS)
    canvas = Image.new("RGBA", (size * 2 + pad * 3, size + pad * 2),
                       (255, 255, 255, 255))
    for i, (bg, fg) in enumerate([
        ((233, 226, 208, 255), (74, 68, 89, 255)),   # 亮:浅底深 glyph
        ((74, 68, 89, 255), (233, 226, 208, 255)),   # 暗:深底浅 glyph
    ]):
        cell = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        dr = ImageDraw.Draw(cell)
        dr.ellipse([0, 0, size, size], fill=bg)
        tinted = Image.new("RGBA", (size, size), fg)
        tinted.putalpha(glyph.getchannel("A"))
        cell = Image.alpha_composite(cell, tinted)
        canvas.paste(cell, (pad + i * (size + pad), pad), cell)
    return canvas


def main():
    # 全彩启动器直接使用 launcher_yellow.png，不对原图预裁圆角。
    with Image.open(OUT_DIR / "glass_master.png") as fg:
        glass = fg.crop(fg.getchannel("A").getbbox()).resize((320, 320), Image.LANCZOS)
        glass.save(OUT_DIR / "glass_widget.png", optimize=True)
        native = ROOT / "android/app/src/main/res/drawable-nodpi"
        native.mkdir(exist_ok=True)
        glass.save(native / "glass_widget.png", optimize=True)
    mono = gen_monochrome()
    mono.save(OUT_DIR / "adaptive_monochrome.png")
    gen_preview(mono).save(OUT_DIR / "preview_themed.png")
    print("✓ glass_widget / adaptive_monochrome / preview_themed →", OUT_DIR)


if __name__ == "__main__":
    main()
