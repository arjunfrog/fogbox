"""Instant cameras and the phones and compacts from the digital shelf."""

from studio import (
    BLACK,
    GOLD,
    IVORY,
    RED,
    SILVER,
    TEAL,
    ball,
    box,
    cyl,
    dial,
    flash,
    label,
    lens,
    mat,
    ring,
    window,
)


def coast(x, y, z, w, h):
    """The sunset shared by the instant prints and the flip phone's display."""
    box(x, y, z, w, h, 1, "FFAD75", 0.4)
    cyl(x + w * 0.22, y - h * 0.12, z + 0.8, h * 0.22, 0.8, "FFF1AF", bevel=0.2)
    ball(x - w * 0.22, y + h * 0.11, z + 1.3, w * 0.55, h * 0.46, 0.8, "A44948")
    ball(x - w * 0.10, y + h * 0.15, z + 1.8, w * 0.50, h * 0.35, 0.8, "592B41")
    box(x, y + h * 0.28, z + 2.5, w, h * 0.44, 0.8, "21717F", 0.3)
    for i, length in enumerate([0.23, 0.13, 0.07]):
        box(x + w * 0.22, y + h * (0.11 + i * 0.09), z + 3.1, w * length, 1.4, 0.6, "FFE2A2", 0.3)


def postcard(width, top):
    box(200, top, 0, width + 18, 7, 15, BLACK, 3)
    box(200, top - 29, 0, width, 68, 3, "FFF6E5", 1.4)
    coast(200, top - 29, 2, width - 14, 54)


def release(x, y, z, size, color):
    cyl(x, y, z + 1, size + 2, 5, BLACK)
    cyl(x, y, z + 4, size, 8, color, bevel=3)


def pip():
    tomato = mat("EA4636", 0.06, 0.25)
    box(200, 177, -25, 196, 224, 81, "A42B23", 39)
    box(200, 177, 10, 198, 226, 104, tomato, 45)
    postcard(106, 64)
    box(200, 115, 61, 149, 46, 17, "2E2025", 8)
    flash(180, 115, 69, 83, 29)
    window(247, 115, 69, 34, 29)
    cyl(200, 202, 61, 61, 14, "B12E23", bevel=5)
    cyl(200, 202, 69, 59, 20, IVORY, bevel=8)
    lens(200, 202, 78, 48, rim=IVORY, glass="7543A9")
    release(267, 158, 59, 12, IVORY)
    for y in [150, 161]:
        cyl(138, y, 62, 4, 2, BLACK)
    box(200, 270, 53, 48, 20, 14, "B12E23", 6)
    label("pip", 200, 269, 60.5, 19, IVORY)


def pip_square():
    sky = mat("70BCCF", 0.09, 0.26)
    box(200, 172, -23, 273, 209, 86, "32667E", 40)
    box(200, 172, 12, 276, 212, 108, sky, 45)
    postcard(134, 66)
    box(104, 174, 57, 44, 147, 46, "347E9D", 20)
    for i in range(7):
        box(104, 154 + i * 12, 80, 23, 5, 4, "609BB0", 2)
    release(104, 129, 79, 11, IVORY)
    cyl(201, 177, 65, 70, 16, "397A92", bevel=6)
    cyl(201, 177, 77, 67, 23, IVORY, bevel=10)
    lens(201, 177, 87, 55, rim=IVORY, glass=TEAL)
    box(292, 137, 66, 44, 86, 12, "235169", 6)
    flash(292, 118, 72, 34, 31)
    window(292, 158, 72, 31, 24)
    release(291, 209, 65, 16, RED)
    box(284, 244, 62, 45, 30, 11, sky, 5)
    label("pip", 284, 239, 68, 19, "153B4C")
    label("SQUARE", 284, 252, 68, 8, "153B4C")


def attic():
    walnut, coffee, biscuit = "80422A", "362527", "E3BD82"
    box(200, 218, 9, 288, 73, 171, coffee, 17)
    box(200, 158, -4, 240, 151, 127, biscuit, 21)
    box(200, 144, 61, 213, 109, 19, walnut, 9)
    box(200, 208, 12, 288, 12, 170, "BD5324", 5)
    box(200, 216, 12, 288, 6, 170, "F5A921", 3)
    box(200, 236, 94, 223, 15, 7, BLACK, 3)
    box(200, 237, 124, 162, 3, 66, IVORY, 1)
    box(200, 235, 118, 146, 1.2, 44, "B3653B", 0.5)
    box(143, 85, -2, 64, 32, 77, coffee, 9)
    box(143, 76, -2, 60, 19, 75, "DE5B28", 8)
    box(263, 80, 0, 75, 16, 56, coffee, 5)
    box(263, 46, 0, 63, 58, 47, SILVER, 6)
    for x in [249, 277]:
        for y in [34, 58]:
            box(x, y, 24, 25, 22, 4, "6995A8", 2)
            ball(x, y, 26, 20, 18, 5, "E2F2F2")
    cyl(163, 145, 70, 51, 10, coffee, bevel=4)
    lens(163, 145, 75, 47, rim=GOLD, glass="C88235")
    window(266, 122, 70, 46, 32)
    release(266, 164, 70, 16, RED)
    label("ATTIC", 229, 154, 71, 11, IVORY)


def plain():
    stone = mat("E5DCC8", 0.21, 0.31)
    titanium = mat("AB9985", 0.82, 0.24)
    box(200, 150, 0, 152, 284, 34, titanium, 16)
    box(200, 150, 9, 148, 280, 22, stone, 11)
    box(200, 65, 20, 132, 86, 24, "CEBEA8", 12)
    lens(181, 65, 31, 36, rim=titanium, glass="3A70C8", depth=13)
    cyl(240, 52, 32, 11, 3, titanium)
    cyl(240, 52, 34, 8.5, 2, "FFF4CD")
    cyl(240, 78, 32, 3, 2, BLACK)
    for x, y, h in [(276, 111, 43), (124, 75, 18), (124, 114, 33)]:
        box(x, y, 0, 6, h, 10, SILVER, 3)
    for y in [47, 248]:
        box(275, y, 0, 3, 3, 23, "655A55", 1)
    ring(200, 179, 20, 14, 2, titanium)
    cyl(200, 179, 20, 5, 1.7, titanium)
    label("PLAIN", 200, 254, 20.3, 10, "927F6A")


def skyline():
    alloy = mat("BCCDD9", 0.72, 0.28)
    blue = mat("284579", 0.3, 0.29)
    box(205, 161, -15, 303, 180, 63, blue, 21)
    box(205, 161, 10, 306, 183, 73, alloy, 24)
    box(98, 161, 18, 95, 186, 109, alloy, 32)
    box(98, 165, 70, 65, 133, 10, blue, 5)
    label("SKYLINE", 98, 119, 76, 12, IVORY)
    label("5", 98, 149, 76, 39, IVORY)
    for i, height in enumerate([21, 33, 24, 47, 35, 40, 23]):
        x = 74 + i * 8
        box(x, 221 - height / 2, 76, 8, height, 2, "111E34", 0.8)
        for y in range(226 - height, 218, 12):
            box(x, y, 77.5, 3, 4, 1, "F8C46D", 0.4)
    cyl(97, 68, 6, 21, 7, BLACK, axis="y")
    cyl(97, 63, 6, 18, 9, SILVER, axis="y", bevel=3)
    dial(251, 65, -2, 29, 15, SILVER)
    cyl(224, 166, 46, 74, 11, blue, bevel=4)
    lens(224, 166, 51, 67, rim=SILVER, glass="325FCC")
    flash(316, 106, 46, 53, 27)
    cyl(316, 138, 47, 6, 3, RED)
    for i in range(4):
        box(320, 193 + i * 8, 46.5, 26, 3, 1.5, BLACK, 0.7)
    box(357, 138, -6, 14, 35, 21, SILVER, 6)
    ring(380, 171, -6, 36, 4, blue)
    box(367, 139, -6, 17, 15, 13, BLACK, 4)


def afterparty():
    berry = mat("D42A70", 0.34, 0.22)
    blush = mat("FF9995", 0.18, 0.26)
    box(200, 161, -11, 324, 166, 53, berry, 23)
    box(200, 161, 9, 324, 168, 49, blush, 23)
    box(105, 161, 13, 134, 168, 55, berry, 26)
    box(104, 117, 40, 98, 43, 10, "681939", 5)
    flash(104, 117, 45, 86, 32)
    box(108, 77, 1, 60, 15, 32, SILVER, 7)
    cyl(175, 77, 0, 12, 9, SILVER, axis="y")
    cyl(250, 161, 34, 73, 8, berry, bevel=3)
    lens(250, 161, 38, 67, rim=SILVER, glass="9B3C89", depth=30)
    cyl(332, 111, 34, 6, 4, "842247")
    ball(332, 111, 36, 8, 8, 4, "FFA340")
    label("Afterparty", 105, 161, 41, 18, IVORY)
    for x, y, radius, ink in [(85, 199, 19, GOLD), (118, 208, 10, "93F9E6"), (135, 187, 7, IVORY)]:
        ball(x, y, 42, radius * 0.54, radius * 2, 4, ink)
        ball(x, y, 42, radius * 1.65, radius * 0.54, 4, ink)
        cyl(x, y, 42.5, radius * 0.38, 4, ink)


def flipper():
    lilac = mat("B2A0E2", 0.34, 0.29)
    ink = "362D54"
    box(200, 80, 0, 146, 139, 41, lilac, 20)
    box(200, 79, 20, 127, 116, 10, ink, 5)
    box(200, 31, 25, 34, 4, 2, SILVER, 1)
    cyl(247, 11, -4, 9, 28, ink, axis="y", bevel=4)
    coast(200, 81, 26, 109, 83)
    box(200, 224, 0, 146, 145, 44, lilac, 21)
    cyl(200, 148, 8, 17, 143, ink, axis="x", bevel=4)
    for x in [144, 256]:
        cyl(x, 148, 8, 18, 36, SILVER, axis="x", bevel=4)
    lens(200, 148, 24, 14, rim=lilac, glass="8B45BE")
    cyl(200, 190, 22, 22, 6, SILVER, bevel=2)
    cyl(200, 190, 26, 13, 6, ink, bevel=2)
    label("OK", 200, 190, 29.5, 10, IVORY)
    for x, color in [(155, "4FE3A4"), (245, "FF634F")]:
        box(x, 190, 22, 31, 18, 8, ink, 4)
        box(x, 190, 26, 16, 5, 2, color, 1)
    for i, key in enumerate("123456789*0#"):
        x, y = 200 + (i % 3 - 1) * 39, 222 + i // 3 * 18
        box(x, y, 22, 35, 15, 8, "EEE5FC", 4)
        label(key, x, y, 26.5, 11, ink)


def build(id):
    models = {
        "plain": plain,
        "skyline-5": skyline,
        "afterparty": afterparty,
        "flipper": flipper,
        "pip": pip,
        "pip-square": pip_square,
        "attic": attic,
    }
    models[id]()
