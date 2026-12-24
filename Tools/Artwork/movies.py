"""Cine cameras, tape decks and a projector for the Fogbox shelf."""

from math import cos, sin, tau

from studio import (
    BLACK,
    GOLD,
    IVORY,
    RED,
    SILVER,
    ball,
    box,
    cyl,
    flash,
    label,
    lens,
    mat,
    ring,
)

RUBBER = "292731"
INK = "13141A"


def barrel(x, y, radius, width, color, z=0):
    return cyl(x, y, z, radius, width, color, axis="x", bevel=min(width * 0.28, 3))


def zoom(start, y, r, length, trim, glass="265778"):
    """The exposed end faces right, towards the key reflection."""
    end = start + length
    barrel(start + length / 2, y, r * 0.77, length, BLACK)
    barrel(start + length * 0.18, y, r * 0.85, length * 0.30, trim)
    barrel(start + length * 0.52, y, r * 0.91, length * 0.36, RUBBER)
    for i in range(5):
        barrel(start + length * (0.37 + i * 0.075), y, r * 0.93, length * 0.035, BLACK)
    barrel(end - length * 0.245, y, r * 0.88, length * 0.06, trim)
    barrel(end - length * 0.10, y, r, length * 0.20, RUBBER)
    barrel(end, y, r * 0.88, 2, INK)
    barrel(end + 1, y, r * 0.72, 2, mat(glass, 0.65, 0.16))
    barrel(end + 2, y, r * 0.47, 2, INK)
    ball(end + 3, y - r * 0.34, r * 0.12, 2, r * 0.23, r * 0.48, "9FC8DD")


def eyepiece(x, y, r):
    barrel(x - 20, y, 0.67 * r, 52, BLACK)
    barrel(x - 34, y, 0.76 * r, 10, SILVER)
    barrel(x - 46, y, r, 17, RUBBER)


def reel(x, y, z, r, color, count):
    cyl(x, y, z, r, 7, color, bevel=2)
    ring(x, y, z + 3, r * 0.91, 1.2, color)
    for i in range(count):
        a = tau * i / count
        cyl(x + r * 0.58 * sin(a), y - r * 0.58 * cos(a), z + 3.6, r * 0.216, 1.3, INK)
    cyl(x, y, z + 4, r * 0.19, 4, BLACK)
    cyl(x, y, z + 6, r * 0.10, 3, color)


def button(x, y, z, r, color):
    cyl(x, y, z + 1, r + 2, 4, BLACK)
    cyl(x, y, z + 4, r, 6, color, bevel=2)


def reel8():
    cream = mat("EBD8AB", 0.21)
    saddle = mat("A4522A", 0, 0.52)
    box(176, 221, 0, 67, 143, 60, RUBBER, 15).rotation_euler.z = -0.18
    box(176, 222, 27, 53, 122, 12, "483930", 6).rotation_euler.z = -0.18
    for i in range(6):
        box(182 - i * 2, 193 + i * 11, 33, 38, 4, 4, BLACK).rotation_euler.z = -0.18
    box(211, 188, 0, 30, 35, 34, RED, 7).rotation_euler.z = -0.18
    box(190, 120, 0, 206, 124, 94, cream, 19)
    box(174, 63, 0, 159, 47, 62, cream, 12)
    box(169, 47, 0, 89, 19, 68, RUBBER, 7)
    box(175, 46, 34, 54, 8, 2, "88A2A5")
    eyepiece(93, 81, 23)
    zoom(286, 119, 53, 102, SILVER, "965733")
    box(190, 135, 45, 185, 75, 12, "5C3728", 6)
    box(190, 135, 51, 180, 70, 6, saddle, 3)
    reel(158, 135, 57, 29, SILVER, 5)
    for i in range(5):
        box(233, 117 + i * 9, 54, 53, 3.6, 2, "552E21")
    label("REEL 8", 230, 81, 48, 20, "392C24")
    button(114, 81, 47, 8, RED)
    box(160, 81, 47, 48, 17, 5, BLACK)
    box(160, 81, 50, 41, 11, 2, "DFD2A9")
    box(167, 81, 51, 4, 11, 2, RED)


def reel16():
    moss = mat("426653", 0.23, 0.37)
    hide = mat("874325", 0, 0.47)
    box(200, 165, 0, 213, 197, 103, moss, 35)
    box(201, 165, 48, 186, 171, 14, "213B30", 7)
    box(201, 165, 54, 180, 165, 10, moss, 5)
    box(200, 263, 0, 152, 14, 86, BLACK, 5)
    for x in (132, 254):
        box(x, 57, 0, 17, 44, 27, hide, 7)
        box(x, 68, 0, 33, 19, 39, SILVER, 6)
        button(x, 231, 59, 4, SILVER)
    box(193, 35, 0, 139, 22, 29, hide, 10)
    box(193, 33, 14, 115, 3, 2, "C17245")
    eyepiece(109, 110, 20)
    box(302, 164, 0, 25, 156, 86, SILVER, 11)
    zoom(312, 122, 36, 82, SILVER)
    zoom(312, 207, 31, 57, GOLD, "56376F")
    label("REEL 16", 225, 105, 60, 20, IVORY)
    cyl(197, 171, 61, 52, 10, BLACK, bevel=4)
    cyl(197, 171, 68, 48, 11, SILVER, bevel=4)
    ring(197, 171, 73, 39, 2, BLACK)
    cyl(197, 171, 74, 33, 3, mat("A6A798", 0.78))
    box(159, 145, 81, 112, 20, 12, SILVER, 6).rotation_euler.z = -0.6
    button(197, 171, 87, 8, BLACK)
    cyl(121, 119, 96, 8, 28, SILVER)
    ball(121, 119, 111, 30, 30, 32, hide)
    button(265, 165, 59, 8, RED)
    for i in range(3):
        box(265, 187 + i * 7, 59, 20, 3, 2, INK)


def balcony():
    ocean = mat("185061", 0.32)
    dark = mat("102D37", 0.35)
    box(184, 118, 0, 176, 76, 72, ocean, 15)
    for x, y, r in [(126, 82, 56), (237, 74, 63)]:
        cyl(x, y, 0, r, 86, ocean, bevel=8)
        cyl(x, y, 43, r * 0.85, 5, dark)
        ring(x, y, 46, r * 0.80, 2, GOLD)
        reel(x, y, 49, r * 0.66, GOLD, 6)
    box(182, 190, 0, 188, 113, 101, ocean, 15)
    box(182, 207, 49, 169, 56, 11, dark, 5)
    eyepiece(94, 161, 21)
    label("BALCONY", 167, 158, 51, 20, "FFD588")
    for x in (228, 250):
        button(x, 158, 51, 8, GOLD)
    button(121, 207, 55, 8, RED)
    for i in range(4):
        box(166, 193 + 9 * i, 55, 39, 4, 2, INK)
    box(227, 207, 56, 48, 31, 5, GOLD)
    box(227, 207, 59, 41, 24, 3, BLACK)
    label("24", 227, 207, 61, 19, IVORY)
    zoom(270, 192, 42, 78, GOLD)
    # A square matte box and top flag shield the taking lens.
    box(350, 192, 0, 28, 113, 115, RUBBER, 7)
    box(365, 192, 0, 8, 125, 130, BLACK, 4)
    barrel(370, 192, 49, 5, INK)
    barrel(373, 192, 40, 3, mat("195669", 0.7, 0.11))
    barrel(375, 192, 24, 3, INK)
    box(376, 115, 0, 73, 7, 131, RUBBER, 3).rotation_euler.z = 0.63
    box(185, 259, 0, 89, 39, 78, BLACK, 6)
    for z in (-32, 32):
        barrel(207, 262, 5, 321, SILVER, z)
        box(311, 252, z, 11, 32, 13, BLACK)


def cassette():
    pewter = mat("ABB1B3", 0.38)
    graphite = mat("34363D", 0.18)
    box(182, 163, 0, 280, 136, 115, pewter, 16)
    box(49, 162, 0, 46, 124, 107, graphite, 10)
    for y in range(128, 203, 12):
        box(42, y, 53, 25, 5, 4, INK)
    box(100, 238, 0, 134, 31, 92, RUBBER, 14).rotation_euler.z = 0.10
    for x in (91, 201):
        box(x, 79, 0, 20, 50, 29, graphite, 7)
    box(146, 57, 0, 157, 24, 36, RUBBER, 11)
    box(145, 49, 0, 84, 11, 31, graphite, 5)
    box(279, 84, 0, 41, 54, 30, graphite, 8)
    barrel(274, 59, 21, 85, graphite)
    barrel(233, 59, 27, 18, RUBBER)
    barrel(313, 59, 19, 11, RED)
    barrel(338, 74, 13, 86, BLACK, -16)
    for x in range(332, 381, 6):
        barrel(x, 74, 14, 3, graphite, -16)
    zoom(315, 162, 55, 87, RED, "58466D")
    box(189, 211, 57, 245, 6, 3, RED)
    button(286, 129, 57, 12, RED)
    for y in range(154, 195, 9):
        box(286, y, 57, 35, 5, 5, BLACK)
    box(165, 155, 58, 177, 94, 8, BLACK, 4)
    box(165, 155, 63, 172, 89, 7, SILVER, 3)
    box(165, 146, 66, 150, 56, 6, graphite)
    box(165, 146, 69, 144, 49, 3, INK)
    for x, r in ((127, 21), (203, 17)):
        cyl(x, 146, 71, r, 3, "503934")
        ring(x, 146, 73, r - 3, 1, "745541")
        cyl(x, 146, 74, 10, 3, IVORY)
        cyl(x, 146, 76, 5, 2, INK)
    label("CASSETTE", 147, 185, 67, 15, INK)
    box(221, 185, 67, 35, 15, 2, "B5221D")
    label("SP", 221, 185, 69, 12, IVORY)


def sunset(x, y, z, w, h):
    """The same seascape in the camcorder and on the projector slide."""
    box(x, y, z, w, h, 2, "F28050", 1)
    cyl(x + w * 0.19, y - h * 0.06, z + 1.3, h * 0.25, 0.8, "FFEAA0")
    box(x, y + h * 0.27, z + 2, w, h * 0.46, 1, "245870", 0)
    for i, width in enumerate([0.35, 0.24, 0.15, 0.09]):
        box(x + w * 0.19, y + h * (0.09 + 0.1 * i), z + 3, w * width, h * 0.038, 1, "FFD28B")
    for i, width in enumerate([0.25, 0.12]):
        box(x - w * (0.26 - i * 0.09), y - h * (0.19 + i * 0.12), z + 2, w * width, h * 0.045, 1, IVORY)


def handout():
    navy = mat("254574", 0.24)
    box(128, 155, 0, 142, 235, 132, SILVER, 44)
    graphite = mat("394250", 0.24)
    box(129, 36, 0, 96, 43, 98, graphite, 16)
    flash(129, 36, 49, 70, 22)
    box(129, 209, 58, 111, 93, 23, navy, 11)
    lens(129, 112, 65, 62, rim=BLACK, glass="61569F")
    label("HANDOUT", 129, 204, 70, 16, IVORY)
    for x in range(101, 158, 8):
        box(x, 230, 70, 3, 16, 2, BLACK)
    box(47, 161, 0, 20, 142, 52, RUBBER, 9)
    for y in (101, 221):
        box(62, y, 0, 47, 25, 48, BLACK, 10)
    cyl(209, 143, 14, 20, 116, graphite, axis="y", bevel=5)
    for y in (104, 183):
        cyl(209, y, 14, 21, 6, SILVER, axis="y")
    box(306, 143, 14, 173, 141, 28, SILVER, 11)
    box(306, 143, 27, 162, 130, 9, INK, 4)
    sunset(306, 138, 32, 144, 95)
    for x in range(282, 331, 16):
        box(x, 197, 32, 10, 4, 3, SILVER)
    cyl(243, 197, 32, 3, 2, RED)


def lantern():
    cream = mat("F4DEAB", 0.12)
    clay = mat("BA4A26", 0.19)
    for x in (91, 309):
        for z in (-50, 50):
            cyl(x, 262, z, 19, 23, RUBBER, axis="y", bevel=5)
    box(200, 169, 0, 310, 120, 165, cream, 17)
    box(200, 236, 0, 310, 48, 165, clay, 13)
    box(200, 216, 0, 312, 7, 167, GOLD, 3)
    box(200, 108, 0, 185, 41, 76, BLACK, 9)
    box(200, 88, 0, 158, 14, 36, RUBBER, 6)
    box(200, 85, 0, 136, 10, 18, INK, 4)
    box(200, 47, 0, 121, 91, 10, IVORY, 4)
    sunset(200, 44, 5, 97, 57)
    for x in (85, 315):
        for i in range(5):
            box(x, 143 + i * 13, 82, 43, 7, 4, "492E23")
    label("LANTERN", 302, 234, 83, 15, IVORY)
    button(83, 234, 82, 8, GOLD)
    button(108, 234, 82, 5, BLACK)
    lens(200, 184, 83, 74, rim=GOLD, glass="F49021", depth=57)


def build(id):
    models = {
        "reel-8": reel8,
        "reel-16": reel16,
        "balcony": balcony,
        "cassette": cassette,
        "handout": handout,
        "lantern": lantern,
    }
    models[id]()
