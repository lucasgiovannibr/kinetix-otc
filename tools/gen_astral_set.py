"""Draws the "Astral" set of the Customise Character window: wings, aura and effect, as animated PNG sheets.

    python tools/gen_astral_set.py [output folder]

Nothing here is copied from an image: the wings are a small 3D model (bones and feathers) projected in the oblique view
of the game, so the four directions are the same pair of wings seen from four sides. Every sheet follows the layout read
by AttachedEffect:setSheet: columns = directions (north, east, south, west), rows = behind and in front of the creature.
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

SS = 6  # drawn this many times bigger, then reduced to hard pixels
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "data", "images", "game", "effects")

# height of the world -> screen: up and to the left, measured on the outfits
UP = np.array([-0.72, -0.86])
# (forward, right) of each direction on the ground
DIRECTIONS = [((0, -1), (1, 0)), ((1, 0), (0, 1)), ((0, 1), (-1, 0)), ((-1, 0), (0, -1))]

RAMP = [(0.00, (9, 8, 30)), (0.10, (22, 17, 62)), (0.21, (40, 30, 108)), (0.33, (62, 46, 158)), (0.45, (82, 76, 208)),
        (0.57, (74, 122, 232)), (0.69, (70, 172, 240)), (0.80, (106, 216, 248)), (0.90, (186, 244, 253)),
        (0.97, (255, 255, 255))]
GOLD = [(0.00, (38, 20, 12)), (0.15, (92, 50, 18)), (0.35, (158, 94, 26)), (0.55, (216, 148, 44)), (0.75, (250, 204, 92)),
        (0.95, (255, 246, 196))]
VIOLET = [(0.00, (18, 8, 34)), (0.12, (52, 20, 82)), (0.28, (92, 36, 134)), (0.45, (142, 62, 186)), (0.62, (190, 104, 226)),
          (0.80, (232, 168, 250)), (0.97, (255, 236, 255))]
RAMPS = [RAMP, GOLD, VIOLET]
G, V = 2.0, 4.0  # added to a value: which ramp paints it
OUTLINE = (8, 6, 22)


def colour(value):
    """Nearest step of the ramp: no in-between colours, as in the sprites of the game."""
    value = np.asarray(value, float)
    out = np.zeros((*value.shape, 3), np.uint8)
    for k, ramp in enumerate(RAMPS):
        steps = np.array([r[0] for r in ramp])
        table = np.array([r[1] for r in ramp], np.uint8)
        mine = (value // 2).astype(int) == k
        out[mine] = table[np.abs(value[mine][:, None] - 2 * k - steps).argmin(-1)]
    return out


def average(a):
    """Samples of each pixel -> (share that is filled, mean value inside the ramp that covers most of it)."""
    votes = np.stack([((a >= 2 * k) & (a < 2 * k + 2)).sum(-1) for k in range(len(RAMPS))])
    best = votes.argmax(0)[..., None]
    mine = (a >= 2 * best) & (a < 2 * best + 2)
    return (a >= 0).mean(-1), np.where(mine, a, 0).sum(-1) / np.maximum(mine.sum(-1), 1)


def rot(v, a):
    c, s = math.cos(a), math.sin(a)
    return np.array([v[0] * c - v[1] * s, v[0] * s + v[1] * c])


def reduce(canvas, size):
    """canvas: float image (SS times bigger, -1 = empty) -> RGBA with hard pixels and a dark outline around."""
    a = canvas.reshape(size, SS, size, SS).transpose(0, 2, 1, 3).reshape(size, size, SS * SS)
    cover, value = average(a)
    solid = cover >= 0.45
    img = np.zeros((size, size, 4), np.uint8)
    img[solid, :3] = colour(value[solid])
    img[solid, 3] = 255
    near = np.zeros_like(solid)
    near[1:] |= solid[:-1]
    near[:-1] |= solid[1:]
    near[:, 1:] |= solid[:, :-1]
    near[:, :-1] |= solid[:, 1:]
    edge = near & ~solid
    img[edge] = (*OUTLINE, 255)
    return img


def save(name, frames, delay):
    path = os.path.join(OUT, name + ".png")
    images = [Image.fromarray(f, "RGBA") for f in frames]
    # every frame is a whole picture that replaces the one before (blend 0), or the glow would pile up
    images[0].save(path, save_all=True, append_images=images[1:], duration=delay, loop=0, disposal=1, blend=0)
    print(path, images[0].size, len(images), "frames", os.path.getsize(path) // 1024, "KB")


# ---------------------------------------------------------------------------------------------------------------- wings

WING = 128
FEET = np.array([84.0, 92.0])  # where the feet of the creature are in the cell
SHOULDER = 18.0


def wing_feathers(beat, lag):
    """One wing in its own plane: (outwards, up, backwards) of the start and of the end of every feather."""
    lift = 0.26 * beat - 0.10
    fold = 0.20 * lag - 0.04
    root = np.array([2.0, SHOULDER])
    elbow = root + rot((9.5, 0), 0.62 + lift)
    wrist = elbow + rot((11.0, 0), 1.18 + lift + fold)
    feathers = []

    def add(base, angle, length, width, tone, bend=0.0, back=0.0):
        feathers.append((base, angle, length, width, tone, bend, back))

    # secondaries: from the body to the wrist, hanging; then primaries: the fan at the wrist
    for i in range(6):
        t = i / 5
        base = root + (elbow - root) * min(t * 2, 1) + (wrist - elbow) * max(t * 2 - 1, 0) * 0.9
        add(base, -0.95 + 0.80 * t + lift * 0.8 + fold * t, 14 + 7 * t, 4.0, 0.03 * (i % 2), -0.22, 0.10)
    for i in range(7):
        t = i / 6
        add(wrist, -0.02 + 1.42 * t + lift + fold * 1.4, 23 + 8 * math.sin(math.pi * (0.25 + 0.62 * t)), 4.0, 0.03 * (i % 2),
            -0.30, 0.16)
    # coverts: two short rows over the bones
    for row, (length, width, tone) in enumerate(((10.5, 3.8, V + 0.02), (6.0, 3.4, V + 0.18))):
        for i in range(7):
            t = i / 6
            base = root + (elbow - root) * min(t * 2, 1) + (wrist - elbow) * max(t * 2 - 1, 0)
            add(base, -0.85 + 1.75 * t + lift + fold * t, length + 3 * t, width, tone, -0.18, 0.05)
    return feathers, (root, elbow, wrist)


def project(outwards, up, back, side, direction):
    forward, right = DIRECTIONS[direction]
    ground = np.array(right) * side * outwards * 0.92 - np.array(forward) * back
    return FEET + ground + UP * up


def draw_wing(canvas, direction, side, beat, lag):
    feathers, (root, elbow, wrist) = wing_feathers(beat, lag)
    draw = ImageDraw.Draw(canvas)
    forward, right = DIRECTIONS[direction]
    # the wing whose outer side looks to the light (above, to the left) is brighter
    light = 0.07 * (-(right[0] + right[1]) * side)

    def spine(feather, n=9):
        base, angle, length, _, _, bend, back = feather
        points, position, step = [], np.array(base, float), length / n
        for k in range(n + 1):
            points.append(project(position[0], position[1], 3.0 + back * length * k / n, side, direction))
            position = position + rot((step, 0), angle + bend * (k / n))
        return np.array(points)

    def blade(points, width, low, high, grow):
        tangent = np.gradient(points, axis=0)
        normal = np.stack([-tangent[:, 1], tangent[:, 0]], 1)
        normal /= np.maximum(np.linalg.norm(normal, axis=1, keepdims=True), 1e-6)
        t = np.linspace(0, 1, len(points))
        half = width * (0.55 + 0.45 * np.sin(np.pi * np.minimum(t * 1.15, 1) * 0.5)) * np.sqrt(np.clip(1.03 - t ** 5, 0, 1)) * 0.62
        half = half + grow
        return points + normal * (half * low)[:, None], points + normal * (half * high)[:, None]

    for feather in feathers:
        _, _, length, width, tone, _, _ = feather
        points = spine(feather)
        a, b = blade(points, width, -1, 1, 0.55)
        draw.polygon([tuple(p * SS) for p in np.concatenate([a, b[::-1]])], fill=(tone // 2) * 2 + 0.07)  # the gap between two feathers
        ramp, tone = (tone // 2) * 2, tone % 2
        tip = length / 31
        for low, high, shade in ((-1, -0.25, -0.13), (-0.25, 0.35, 0.05), (0.35, 1, -0.03)):
            a, b = blade(points, width, low * side, high * side, 0)
            for k in range(len(points) - 1):
                t = (k + 0.5) / (len(points) - 1)
                value = 0.26 + tone + light + shade + (0.30 + 0.36 * tip) * t ** 1.5
                draw.polygon([tuple(p * SS) for p in (a[k], a[k + 1], b[k + 1], b[k])], fill=ramp + float(np.clip(value, 0.10, 0.98)))
    # the arm over the feathers
    for (p, q, w) in ((root, elbow, 3.0), (elbow, wrist, 2.6)):
        p2, q2 = project(*p, 3.0, side, direction), project(*q, 3.0, side, direction)
        for grow, value in ((1.2, G + 0.05), (0, G + 0.50 + light), (-1.4, G + 0.84 + light)):
            r = (w + grow) / 2 * SS
            offset = np.array([-0.35, -0.35]) if grow < 0 else np.zeros(2)
            s, e = (p2 + offset) * SS, (q2 + offset) * SS
            draw.line([tuple(s), tuple(e)], fill=value, width=max(1, round(r * 2)))
            for c in (s, e):
                draw.ellipse([c[0] - r, c[1] - r, c[0] + r, c[1] + r], fill=value)
    return project(*wrist, 3.0, side, direction), [spine(f)[-1] for f in feathers[6:13]]


def sparkle(img, x, y, power):
    """A star of 1, 5 or 9 pixels."""
    h, w = img.shape[:2]
    x, y = int(round(x)), int(round(y))

    def put(px, py, c):
        if 0 <= px < w and 0 <= py < h:
            img[py, px] = (*c, 255)

    if power > 0.75:
        for d in (-2, 2):
            put(x + d, y, (70, 172, 240))
            put(x, y + d, (70, 172, 240))
    if power > 0.4:
        for d in (-1, 1):
            put(x + d, y, (186, 244, 253))
            put(x, y + d, (186, 244, 253))
    if power > 0.1:
        put(x, y, (255, 255, 255))


# which wing goes in front of the creature: north shows the back, so both; sideways only the one nearer to the viewer
IN_FRONT = {0: (-1, 1), 1: (1,), 2: (), 3: (-1,)}


def wings():
    count, frames = 14, []
    for f in range(count):
        phase = 2 * math.pi * f / count
        beat, lag = math.sin(phase), math.sin(phase - 1.0)
        sheet = np.zeros((WING * 2, WING * 4, 4), np.uint8)
        for direction in range(4):
            for layer in (0, 1):
                canvas = Image.new("F", (WING * SS, WING * SS), -1.0)
                stars = []
                for side in (-1, 1):
                    if (side in IN_FRONT[direction]) == bool(layer):
                        _, tips = draw_wing(canvas, direction, side, beat, lag)
                        stars.append((side, tips))
                cell = reduce(np.asarray(canvas), WING)
                for side, tips in stars:
                    for k, tip in enumerate((1, 3, 5)):
                        life = (f / count + k * 0.37 + (0.2 if side > 0 else 0)) % 1
                        x, y = tips[tip]
                        sparkle(cell, x + 3 * side * life, y + 7 * life, math.sin(math.pi * life))
                sheet[layer * WING:(layer + 1) * WING, direction * WING:(direction + 1) * WING] = cell
        frames.append(sheet)
    save("astral-wings", frames, 80)


# ----------------------------------------------------------------------------------------------------------------- aura

AURA = 84


def polyline(draw, points, value, width, closed=True):
    points = [tuple(p) for p in points]
    draw.line(points + (points[:2] if closed else []), fill=value, width=width, joint="curve")


# strokes of the two runes, in a box of -1..1
RUNES = [[[(-0.6, 1), (-0.6, -1), (0.6, -0.2), (-0.6, 0.4)], [(0.1, 0.1), (0.7, 1)]],
         [[(0, 1), (0, -1)], [(-0.8, -0.3), (0, -1), (0.8, -0.3)], [(-0.7, 0.5), (0.7, 0.5)]]]


def aura():
    count, frames, c = 24, [], AURA / 2 * SS
    yy, xx = np.mgrid[0:AURA, 0:AURA]
    radius = np.hypot(xx - AURA / 2 + 0.5, yy - AURA / 2 + 0.5)
    for f in range(count):
        turn = math.pi / 2 * f / count
        pulse = 0.5 + 0.5 * math.sin(2 * math.pi * f / count)
        canvas = Image.new("F", (AURA * SS, AURA * SS), -1.0)
        draw = ImageDraw.Draw(canvas)

        def at(r, a):
            return (c + r * SS * math.cos(a), c + r * SS * math.sin(a))

        def ring(r, value, width):
            draw.ellipse([c - r * SS, c - r * SS, c + r * SS, c + r * SS], outline=value, width=round(width * SS))

        ring(39, 0.57, 1.5)
        ring(25, 0.57, 1.2)
        for k in range(24):  # ticks between the two outer rings
            a = -turn + k * math.pi / 12
            if k % 3:
                polyline(draw, [at(38, a), at(35.8, a)], 0.45, round(1.2 * SS), False)
        for k in range(8):  # runes, turning with the ticks
            a = -turn + k * math.pi / 4
            for stroke in RUNES[k % 2]:
                points = []
                for x, y in stroke:
                    p = rot((x * 3.0, y * 4.0), a + math.pi / 2)
                    o = at(31.6, a)
                    points.append((o[0] + p[0] * SS, o[1] + p[1] * SS))
                polyline(draw, points, G + 0.62 + 0.30 * pulse, round(1.4 * SS), False)
        for shift in (0, math.pi / 4):  # two squares turning the other way: a star of eight points
            polyline(draw, [at(24.5, turn + shift + k * math.pi / 2) for k in range(4)], 0.69, round(1.3 * SS))
        ring(15, V + 0.45, 1.1)
        for k in range(8):
            x, y = at(24.5, turn + k * math.pi / 4)
            r = 1.7 * SS
            draw.ellipse([x - r, y - r, x + r, y + r], fill=0.90)
        a = np.asarray(canvas).reshape(AURA, SS, AURA, SS).transpose(0, 2, 1, 3).reshape(AURA, AURA, SS * SS)
        cover, value = average(a)
        img = np.zeros((AURA, AURA, 4), np.uint8)
        # glow on the ground in three steps, so that it stays pixel art
        glow = np.clip(1 - np.abs(radius - 29) / 11, 0, 1) * 0.8 + np.clip(1 - radius / 28, 0, 1) * 0.35
        level = np.minimum((glow * (0.75 + 0.25 * pulse) * 4).astype(int), 3)
        img[..., :3] = (46, 60, 190)
        img[..., 3] = np.array([0, 26, 48, 72])[level]
        line = cover >= 0.36
        img[line, :3] = colour(value[line])
        img[line, 3] = 235
        frames.append(img)
    save("astral-aura", frames, 90)


# --------------------------------------------------------------------------------------------------------------- effect

ORBIT = 96
CENTRE = np.array([58.0, 60.0])  # the ground under the creature in the cell


def orbit_icon():
    """A still picture for the list: the three rings whole, seen a little closer."""
    img = np.zeros((64, 64, 4), np.uint8)
    marks = []
    for comet in range(3):
        head = 2 * math.pi * comet / 3 + 0.5
        for k in range(75):
            a = head - k * 0.052
            ground = np.array([math.cos(a), math.sin(a)]) * 22
            marks.append((np.array([42.0, 44.0]) + ground + UP * (14 + 11 * math.sin(a + comet * 2 * math.pi / 3)), 1 - k / 75, k == 0, comet))
    for (x, y), life, head, comet in sorted(marks, key=lambda m: m[1]):
        size = 3 if life > 0.6 else 2 if life > 0.25 else 1
        x0, y0 = max(int(round(x - size / 2)), 0), max(int(round(y - size / 2)), 0)
        img[y0:y0 + size, x0:x0 + size] = (*colour(np.array([(0, G, V)[comet] + 0.24 + 0.64 * life]))[0], 255)
        if head:
            sparkle(img, x, y, 1.0)
    Image.fromarray(img, "RGBA").save(os.path.join(OUT, "astral-orbit-icon.png"))


def orbit():
    """Three comets around the body: the half of the turn that is behind it goes to the first row, the other to the second."""
    count, frames, tail = 36, [], 24
    for f in range(count):
        sheet = np.zeros((ORBIT * 2, ORBIT, 4), np.uint8)
        marks = []
        for comet in range(3):
            head = 2 * math.pi * (comet / 3 + f / count)
            for k in range(tail):
                a = head - k * 0.062
                ground = np.array([math.cos(a), math.sin(a)]) * 21
                height = 14 + 11 * math.sin(a + comet * 2 * math.pi / 3)
                marks.append((ground.sum(), CENTRE + ground + UP * height, 1 - k / tail, k == 0, comet))
        for depth, (x, y), life, head, comet in sorted(marks, key=lambda m: m[2]):
            layer = sheet[ORBIT:] if depth > 0 else sheet[:ORBIT]
            size = 3 if life > 0.72 else 2 if life > 0.35 else 1
            x0, y0 = int(round(x - size / 2)), int(round(y - size / 2))
            c = colour(np.array([(0, G, V)[comet] + 0.24 + 0.64 * life]))[0]
            alpha = 255 if life > 0.4 else 200 if life > 0.2 else 130
            box = layer[max(y0, 0):y0 + size, max(x0, 0):x0 + size]
            box[...] = (*c, alpha)
            if head:
                sparkle(layer, x, y, 1.0)
        for k in range(6):  # dust rising around the feet
            life = (f / count + k / 6 * 2.0 + 0.13 * k) % 1
            a = k * math.pi / 3 + 0.4
            ground = np.array([math.cos(a), math.sin(a)]) * 15
            x, y = CENTRE + ground + UP * (24 * life)
            sparkle(sheet[ORBIT:] if ground.sum() > 0 else sheet[:ORBIT], x, y, 0.55 * math.sin(math.pi * life))
        frames.append(sheet)
    save("astral-orbit", frames, 70)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    wings()
    aura()
    orbit()
    orbit_icon()
