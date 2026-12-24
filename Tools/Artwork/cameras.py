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


def shutter(x, y, c=RED):
    cyl(x, y, 4, 19, 9, BLACK, "y", 3)
    cyl(x, y - 7, 4, 15, 10, c, "y", 3)


def weekender():
    box(200, 163, 0, 326, 190, 94, "406CA1", 28)
    box(91, 170, 45, 75, 152, 42, "2E507A", 20)
    for y in range(134, 216, 13):
        box(91, y, 66, 40, 5, 5, "254565", 2)
    shutter(99, 67, "FFC433")
    box(235, 103, 43, 218, 64, 28, BLACK, 13)
    window(169, 103, 57, 55, 39)
    flash(289, 103, 57, 91, 37)
    cyl(218, 96, 58, 6, 4, RED)
    cyl(218, 113, 58, 4, 4, GOLD)
    lens(222, 187, 47, 68, IVORY)
    label("35", 319, 217, 47, 28, IVORY)
    box(319, 234, 47, 29, 5, 2, "FFBD32")


def icon():
    enamel = mat("FFEBBE")
    tree = enamel.node_tree
    coords = tree.nodes.new("ShaderNodeTexCoord")
    axes = tree.nodes.new("ShaderNodeSeparateXYZ")
    paint = tree.nodes.new("ShaderNodeValToRGB")
    paint.color_ramp.interpolation = "CONSTANT"
    paint.color_ramp.elements[0].color = (0.017, 0.018, 0.024, 1)
    paint.color_ramp.elements[1].position = 0.70
    paint.color_ramp.elements[1].color = (1, 0.84, 0.58, 1)
    tree.links.new(coords.outputs["Generated"], axes.inputs[0])
    tree.links.new(axes.outputs["Y"], paint.inputs[0])
    tree.links.new(paint.outputs[0], tree.nodes["Principled BSDF"].inputs["Base Color"])
    box(200, 160, 0, 328, 252, 106, enamel, 44)
    shutter(108, 33)
    window(297, 72, 53, 64, 36)
    cyl(100, 74, 54, 11, 5, RED)
    lens(206, 178, 55, 104, mat("F6D7A2", 0.65), "23ADB5", 43)
    for i, c in enumerate(("F14A24", "FFAC2E", "45AD9F")):
        box(78, 147 + i * 15, 53, 45, 15, 3, c, 1)


def classic(name, paint, wrap, w=330, y=84, height=170):
    bottom = y + height
    box(200, y + height / 2, 0, w, height, 90, paint, 16)
    box(200, bottom - 74, 0, w + 2, 110, 93, wrap, 14)
    box(200, bottom - 74, 45, w - 22, 106, 6, wrap, 3)
    dial(200 - w * 0.32, y - 10, 0, 32, 22, paint)
    dial(200 + w * 0.32, y - 8, 0, 26, 18, paint)
    shutter(200 - w * 0.14, y - 1)
    for s in (-1, 1):
        cyl(200 + s * (w / 2 + 2), y + 50, 0, 10, 11, SILVER, "x")
        for v in (y + 18, bottom - 10):
            cyl(200 + s * (w / 2 - 22), v, 45, 3, 2, "545256")
    if name:
        label(name, 200 - w * 0.31, y + 22, 45, 15, IVORY if paint == BLACK else "37271E")


def rangefinder(name):
    paint, wrap, width, rim, glass = {
        "paloma": (mat("F7DAB0", 0.62), "B95752", 315, GOLD, "9A437B"),
        "inkwell": (BLACK, "10141B", 340, "484B50", "2361BB"),
        "longview": (SILVER, "485A39", 404, SILVER, "4B9660"),
    }[name]
    long = name == "longview"
    classic(name.title(), paint, wrap, width, 102 if long else 84, 146 if long else 170)
    if long:
        box(200, 78, 0, 93, 57, 64, paint, 12)
        window(200, 76, 32, 69, 37)
        for i in range(6):
            box(42 + i * 7, 182, 49, 3, 73, 4, "34452D")
    else:
        window(301, 105, 45, 53, 28)
        window(167, 104, 45, 23, 21)
        box(212, 105, 46, 40, 19, 4, IVORY)
    x = 218 if name == "inkwell" else 200
    lens(x, 181, 48, 60 if long else 70, rim, glass, 52)
    cyl(x - 91, 154, 50, 10, 6, paint)
    cyl(x - 91, 154, 54, 6, 4, RED)
    if name == "inkwell":
        box(89, 184, 50, 49, 98, 27, BLACK, 13)
        for i in range(5):
            box(72 + i * 8, 184, 63, 3, 74, 4, "383B41")
    else:
        label("PAN" if long else "P", 308, 202, 48, 22, IVORY)


def slr(name):
    amber = name == "lamplight"
    paint = mat("433730", 0.56) if amber else SILVER
    classic(None, paint, "6A3721" if amber else "354658", 350, 90, 170)
    box(200, 93, 6, 102, 85, 91, paint, 18)
    box(200, 51, 0, 59, 9, 55, BLACK, 3)
    box(200, 85, 52, 83, 25, 6, "251E1A", 3)
    label(name.upper(), 200, 85, 55, 12, IVORY)
    box(74, 185, 46, 63, 126, 52, "302720" if amber else BLACK, 22)
    cyl(314, 159, 49, 12, 8, RED)
    lens(
        200,
        181,
        51,
        89 if amber else 78,
        GOLD if amber else SILVER,
        "ED811B" if amber else "735FB5",
        87 if amber else 60,
    )
    if not amber:
        flash(311, 111, 45, 71, 26)
    else:
        label("1.4", 316, 215, 48, 22, GOLD)


def disposable(name):
    green = name == "greenhouse"
    paint, band = ("21674B", "F0C67C") if green else ("FFB339", "F45931")
    box(200, 163, 0, 328, 185, 82, paint, 24)
    box(200, 183, 0, 329, 116, 84, band, 14)
    shutter(94, 69, IVORY)
    window(190, 97, 41, 63, 40)
    flash(289, 98, 41, 89, 35)
    box(92, 100, 41, 54, 24, 4, BLACK)
    label("27", 92, 100, 44, 20, IVORY)
    if green:
        for x in (99, 300):
            box(x, 187, 43, 4, 81, 1, paint)
            for i in range(3):
                for side in (-1, 1):
                    ball(x + side * 14, 158 + i * 23, 44, 35, 15, 3, paint).rotation_euler.z = side * 0.65
    else:
        cyl(290, 171, 42, 35, 3, "FFD55E")
        for i, c in enumerate(("FFE294", "FFA43C", "D53220", "A32332")):
            box(200, 185 + i * 12, 44, 300, 12, 2, c, 0.4)
        label("SUN", 96, 158, 43, 24, IVORY)
    lens(198, 183, 45, 55, BLACK, TEAL if green else "C76127")
    ring(198, 183, 46, 60, 3, IVORY)


def toy(name):
    if name == "rocker":
        classic(None, IVORY, "972D41", 369)
        box(155, 178, 49, 229, 116, 22, BLACK, 11)
        for x in (101, 209):
            lens(x, 178, 60, 50, SILVER, "3B9284")
        window(152, 104, 45, 52, 30)
        flash(306, 110, 45, 80, 32)
        label("Rocker", 318, 167, 48, 20, IVORY)
        box(316, 204, 50, 64, 24, 9, BLACK, 4)
        box(305, 204, 55, 32, 21, 9, IVORY, 4)
    elif name == "quartet":
        box(200, 155, 0, 268, 218, 96, "FFB312", 31)
        shutter(123, 45)
        for i, glass in enumerate((TEAL, "983F86", "EA7624", "4865B7")):
            lens(143 + i % 2 * 114, 105 + i // 2 * 100, 48, 47, BLACK, glass)
        cyl(200, 155, 49, 12, 9, RED)
        for x in (84, 316):
            for y in (72, 236):
                cyl(x, y, 47, 4, 3, BLACK)
    elif name == "twosome":
        box(200, 154, 0, 243, 211, 96, IVORY, 23)
        box(200, 187, 0, 244, 127, 98, "20604C", 18)
        dial(133, 40, 0, 29, 20)
        shutter(266, 47)
        window(206, 86, 48, 39, 57)
        flash(266, 87, 48, 53, 34)
        label("1/2", 135, 87, 48, 31, RED)
        lens(206, 184, 49, 63, SILVER, "397D62")
        cyl(123, 163, 50, 13, 10, IVORY)
    elif name == "magpie":
        box(200, 161, 0, 300, 200, 99, BLACK, 18)
        box(200, 103, 0, 303, 84, 101, IVORY, 16)
        dial(107, 53, 0, 27, 18, BLACK)
        shutter(291, 60)
        window(200, 92, 51, 63, 41)
        label("MAGPIE", 288, 95, 51, 17, BLACK)
        for i in range(7):
            box(72 + i * 7, 190, 50, 4, 86, 6, "363840")
        cyl(300, 166, 51, 11, 7, RED)
        lens(201, 183, 50, 83, mat("159BA2", 0.55), TEAL, 71)
    elif name == "detour":
        box(200, 158, 0, 318, 198, 94, "07999A", 28)
        box(200, 106, 2, 316, 66, 94, "783378", 18)
        shutter(108, 57, "D3E02D")
        window(206, 102, 49, 69, 40)
        flash(295, 103, 49, 77, 33)
        for i, c in enumerate(("FF6224", "FFBB2C", "D3E02D")):
            box(111, 162 + i * 23, 48, 93, 20, 3, c).rotation_euler.z = 0.24
        lens(208, 184, 50, 71, "FF6423", "C8438A")
        cyl(307, 187, 49, 21, 11, "D3E02D")
        cyl(307, 187, 57, 14, 12, "783378")
    else:
        raise ValueError(name)


def build(name):
    if name == "weekender":
        weekender()
    elif name in ("paloma", "inkwell", "longview"):
        rangefinder(name)
    elif name in ("lamplight", "windowsill"):
        slr(name)
    elif name in ("greenhouse", "sundial"):
        disposable(name)
    else:
        toy(name)
