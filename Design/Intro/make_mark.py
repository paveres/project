"""Белая маска логотипа на прозрачном фоне (глаза — прорези) из Design/Logo/logo-source.png.
Фигура заливается целиком (без бликов по краю), прорезаются только глаза."""
import sys
from PIL import Image, ImageChops, ImageDraw, ImageFilter
src, out = sys.argv[1], sys.argv[2]
im = Image.open(src).convert("L").crop((330, 280, 900, 880))
W, H = im.size

dark = im.point(lambda v: 255 if v < 150 else 0)
# всё, что снаружи фигуры: заливка от угла по «не тёмному»
outside = dark.copy()
ImageDraw.floodfill(outside, (0, 0), 128)
shape = outside.point(lambda v: 0 if v == 128 else 255)          # фигура с заполненными дырами
shape = shape.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.MinFilter(3))

# глаза: светлые места внутри фигуры; тонкие блики убираем «открытием»
bright = im.point(lambda v: 255 if v > 190 else 0)
holes = ImageChops.multiply(bright, shape.filter(ImageFilter.MinFilter(9)))
holes = holes.filter(ImageFilter.MinFilter(7)).filter(ImageFilter.MaxFilter(9))
alpha = ImageChops.subtract(shape, holes)

# мягкий край: рисуем в 4× и уменьшаем
big = alpha.resize((W * 4, H * 4), Image.NEAREST).filter(ImageFilter.GaussianBlur(3))
alpha = big.resize((W, H), Image.LANCZOS)

box = alpha.point(lambda v: 255 if v > 20 else 0).getbbox()
alpha = alpha.crop(box)
side = max(alpha.size) + 40
canvas = Image.new("L", (side, side), 0)
canvas.paste(alpha, ((side - alpha.width) // 2, (side - alpha.height) // 2))
canvas = canvas.resize((1024, 1024), Image.LANCZOS)
mark = Image.new("RGBA", canvas.size, (255, 255, 255, 0))
mark.putalpha(canvas)
mark.save(out)
print("ok", box)
