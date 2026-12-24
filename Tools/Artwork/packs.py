"""Canisters, instant packs, memory cards and tape for the film door."""

from math import cos, pi, sin, sqrt

import bpy
from studio import BLACK, GOLD, IVORY, RED, SILVER, box, cyl, label, mat, ring

INK = "191A22"
PAPER = "FFF5DB"
BODY = "393943"
X = 120
RADIUS = 106


def contrast(color):
    rgb = bytes.fromhex(color.lstrip("#"))
    return INK if sum(v * k for v, k in zip(rgb, (0.2126, 0.7152, 0.0722))) > 149 else PAPER


def wrap(x, y, r):
    angle = x / RADIUS + 0.22
    return X + r * sin(angle), -y, r * cos(angle)


def lettering(text, y, height, width, color):
    # Set by cap height, then condense long names to fit the front of the roll.
    title = label(text, 0, 0, 0, height, color)
    mesh = bpy.data.meshes.new_from_object(title)
    bpy.data.objects.remove(title)
    points = [v.co for v in mesh.vertices]
    left, right = min(v.x for v in points), max(v.x for v in points)
    bottom, top = min(v.y for v in points), max(v.y for v in points)
    sy = height / (top - bottom)
    sx = min(sy * 1.15, width / (right - left))
    for v in points:
        x = (v.x - (left + right) / 2) * sx
        row = y - (v.y - (top + bottom) / 2) * sy
        v.xyz = wrap(x, row, RADIUS + 2.6 + v.z)
    bpy.context.scene.collection.objects.link(bpy.data.objects.new(text, mesh))


def print_band(color, top, bottom, half=196, layer=1, center=0):
    # Lay the ink on the cylinder in strips to follow the paper even at the edges.
    vertices, faces = [], []
    for i in range(65):
        x = center + half * (i / 32 - 1)
        for edge in (top, bottom):
            vertices.append(wrap(x, edge(x) if callable(edge) else edge, RADIUS + layer))
        if i:
            n = 2 * i
            faces.append((n - 2, n - 1, n + 1, n))
    mesh = bpy.data.meshes.new("Lithograph")
    mesh.from_pydata(vertices, [], faces)
    mesh.materials.append(mat(color))
    bpy.context.scene.collection.objects.link(bpy.data.objects.new("Ink", mesh))


def leader(mono):
    stock = mat("53505A" if mono else "91411E", 0.18, 0.26)
    box(225, 207, 0, 24, 274, 28, INK, 5)
    box(234, 207, 12, 8, 266, 8, BODY, 3)
    box(270, 202, 0, 80, 186, 3, stock, 1)
    # Leave open sprocket holes along both edges.
    for side in (-1, 1):
        box(270, 202 + side * 109, 0, 80, 8, 3, stock, 1)
        for i in range(4):
            box(237 + 22 * i, 202 + side * 99, 0, 14, 12, 3, stock, 0.5)
    box(270, 203, 1.5, 80, 149, 1, "393038" if mono else "632C1A", 0.4)
    box(284, 203, 2, 4, 148, 1, "827A77" if mono else "A55329", 0.4)


def roll(id, kind, name, speed, base, band, accent):
    leader(kind == "mono")
    cyl(X, 207, 0, RADIUS, 278, base, "y", 3)
    for y in (67, 347):
        cyl(X, y, 0, 111, 19, BLACK, "y", 5)
        cyl(X, y, 0, 112, 9, SILVER, "y", 3)
    cyl(X, 56, 0, 102, 9, BODY, "y", 4)
    cyl(X, 50, 0, 69, 8, INK, "y", 3)
    cyl(X, 33, 0, 34, 44, BODY, "y", 4)
    cyl(X, 11, 0, 23, 3, "0F1016", "y")
    for i in range(12):
        a = i * pi / 6
        cyl(X + 33 * sin(a), 33, 33 * cos(a), 3.5, 38, BLACK, "y", 2)

    lettering(name, 113, 40, 213, contrast(base))
    if id == "parlour-400":
        for i, color in enumerate((band, base, band, base, band)):
            radius = 91 - 15 * i
            print_band(
                color, lambda x, r=radius: 236 - sqrt(max(0, r * r - x * x)), 241, radius, 0.5 + i * 0.18
            )
        print_band(band, 241, 339)
    elif id == "juniper-400":
        for x, height in ((-76, 67), (76, 67), (0, 99)):
            print_band(
                band, lambda u, x=x, h=height: 240 - h + abs(u - x) * 1.65, 241, height / 1.65, center=x
            )
        print_band(band, 240, 339)
    elif id == "foyer-500":
        print_band(band, 149, 236)
        for x in range(-135, 136, 30):
            for y in (154, 221):
                print_band(base, y, y + 10, 9, 1.4, x)
        for x in (-96, 0, 96):
            print_band(base, 170, 215, 43, 1.4, x)
        print_band(band, 175, 210, 23, 1.8)
        print_band(accent, 193, 210, 23, 2)
        print_band(band, 245, 339)
    elif id == "brickyard-64":
        for row in range(3):
            y = 148 + row * 31
            for x in range(-144, 145, 72):
                print_band(PAPER if row == 1 else band, y, y + 23, 31, center=x + 36 * (row % 2))
        print_band(band, 244, 339)
    elif id == "flint-400":
        print_band("888683", lambda x: 153 + abs(x + 45) * 0.83, 244, 101, center=-45)
        print_band(band, lambda x: 142 + abs(x - 33) * 0.95, 245, 106, 1.4, 33)
        print_band(base, lambda x: 159 + abs(x - 38) * 0.95, 244, 84, 1.8, 38)
        print_band(band, 245, 339)
    elif kind == "mono":
        for i in range(4):
            y = 166 + 14 * i
            print_band(band, lambda x, y=y: y - 0.22 * x, lambda x, y=y: y + 6 - 0.22 * x, 110)
        print_band(band, lambda x: 224 - 0.22 * x, 339, 190)
    elif kind == "slide":
        print_band(PAPER, 148, 236, 77)
        print_band(band, 157, 224, 65, 1.4)
        print_band(accent, 192, 224, 65, 1.8)
        print_band(band, 244, 339)
    elif id in ("switchback", "daylight-250", "matinee"):
        for i, color in enumerate((band, accent, band)):
            y = 185 + 22 * i
            print_band(color, lambda x, y=y: y - abs(x) * 0.21, lambda x, y=y: y + 15 - abs(x) * 0.21)
        print_band(band, 248, 339)
    else:
        # Fogbox's setting sun and its reflection in three bands of fog.
        print_band(band, lambda x: 207 - sqrt(max(0, 61**2 - x * x)), 207, 61)
        print_band(accent, 207, 217)
        print_band(band, 217, 225)
        print_band(band, 232, 239)
        print_band(band, 245, 339)
    lettering(speed, 282, 60, 188, contrast(band))
    lettering("35 mm    /    36", 325, 11, 120, contrast(band))


def instant(name, speed, base, band, accent, *, picnic=False):
    box(150, 33, 0, 82, 50, 36, BODY, 7)
    box(150, 207, 0, 252, 344, 66, BLACK, 17)
    box(150, 207, 31, 243, 332, 16, BODY, 9)
    for side in (-1, 1):
        for y in (73, 304):
            box(150 + side * 126, y, 8, 12, 37, 36, BODY, 5)
    box(150, 207, 42, 213, 299, 9, base, 5)
    box(150, 172, 47, 182, 187, 4, band, 2)
    if picnic:
        cyl(150, 168, 50, 63, 3, PAPER)
        for side in (-1, 1):
            box(150 + side * 14, 151, 53, 6, 64, 2, "27553C").rotation_euler.z = side * 0.46
            cyl(150 + side * 29, 184, 56, 27, 5, "CB2630")
            cyl(142 + side * 29, 175, 59, 6, 2, PAPER)
        for row in range(2):
            for col in range(8):
                color = (base, "B82431")[(row + col) % 2]
                box(70.5 + col * 22.7, 231 + row * 22, 52, 22.7, 22, 2, color, 0.2)
    else:
        cyl(151, 177, 50, 53, 3, PAPER)
        for i in range(5):
            box(150, 186 + 17 * i, 52, 182, 9 + i * 2, 2, accent, 0.6)
    label(name, 150, 301, 47, 55, contrast(base))
    label("ISO  " + speed, 150, 338, 47, 24, contrast(base))


def card(name, speed, base, band, accent):
    box(150, 203, 0, 220, 318, 36, BLACK, 14)
    box(150, 206, 18, 210, 296, 10, BODY, 5)
    box(150, 234, 24, 188, 219, 6, base, 3)
    for i in range(8):
        x = 66 + 24 * i
        box(x, 85, 24, 20, 60, 5, INK)
        box(x, 84, 26, 16, 46 if i in (2, 6) else 54, 6, GOLD)
    box(40, 162, 6, 11, 48, 20, RED, 4)
    label(name, 150, 156, 28, 39, contrast(base))
    for i, h in enumerate((2, 5, 3, 4, 1, 2, 4, 6, 3, 2, 4)):
        for j in range(h):
            box(70 + 16 * i, 266 - j * 16, 28, 15, 15, 1, accent if j == h - 1 else band, 0.4)
    box(150, 307, 28, 188, 70, 2, band, 0.7)
    label(speed, 150, 307, 30, 78, contrast(band))


def tape(name, speed, base, band, accent):
    box(150, 203, 0, 269, 310, 68, BODY, 15)
    box(150, 67, 16, 241, 47, 58, SILVER, 7)
    box(150, 152, 34, 230, 104, 8, INK, 4)
    for x, r in ((95, 47), (205, 34)):
        cyl(x, 152, 39, r, 6, "583F39")
        ring(x, 152, 42, r - 6, 1.5, "806055")
        cyl(x, 152, 43, 24, 5, IVORY)
        cyl(x, 152, 46, 10, 3, INK)
        for i in range(6):
            a = i * pi / 3
            cyl(x + 17 * cos(a), 152 + 17 * sin(a), 46, 3.8, 2, INK)
    box(150, 278, 35, 225, 121, 6, base, 3)
    label(name, 150, 249, 39, 44, contrast(base))
    for i, color in enumerate((band, accent, band)):
        box(150, 283 + 13 * i, 39, 224, 10, 2, color, 0.5)
    label("ISO  " + speed, 150, 325, 39, 17, contrast(base))
    for x in (28, 272):
        for y in (102, 340):
            cyl(x, y, 34, 6, 4, SILVER)
            box(x, y, 36, 8, 2, 1, BLACK, 0.4)


def build(id, film):
    kind = film.get("kind", "negative")
    speed = str(film.get("iso", 400))
    name = film["name"].removesuffix(" " + speed)
    base, band, *extra = film.get("label", ["#D8C7A0", "#3A3A3A"])
    accent = extra[0] if extra else "F45329"
    formats = {"tape": tape, "sensor": card}
    if kind == "instant":
        instant(name, speed, base, band, accent, picnic=id == "picnic-100")
    elif kind in formats:
        formats[kind](name, speed, base, band, accent)
    else:
        roll(id, kind, name, speed, base, band, accent)
