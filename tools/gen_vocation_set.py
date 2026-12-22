"""Draws the medieval set of the Customise Character window: dragon wings and, for each vocation, an aura and an effect.

    python tools/gen_vocation_set.py [output folder]

Everything is drawn here from shapes, nothing is copied from an image. The sheets follow AttachedEffect:setSheet, as in
gen_astral_set.py, whose helpers are used: rows = behind and in front of the creature, columns (wings) = directions.

The character comes first, so the sizes follow the sprites of the game: an outfit covers about 600 pixels, the shaft of an
arrow is 1 pixel wide and a spark of fire about 6 pixels big. An aura or an effect covers less than the outfit, with lines
of 1 or 2 pixels.
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw

import gen_astral_set as base
from gen_astral_set import CENTRE, G, IN_FRONT, ORBIT, SS, UP, WING, average, colour, project, rot, save

FIRE, STEEL, LEATHER, BONE, ICE, LEAF, WOOD, HIDE = 6.0, 8.0, 10.0, 12.0, 14.0, 16.0, 18.0, 20.0
base.RAMPS += [
    [(0.0, (62, 10, 6)), (0.18, (120, 20, 8)), (0.36, (184, 42, 8)), (0.54, (232, 88, 12)), (0.70, (250, 146, 28)),
     (0.84, (254, 208, 78)), (0.96, (255, 248, 200))],
    [(0.0, (22, 24, 30)), (0.2, (54, 58, 68)), (0.4, (92, 98, 110)), (0.6, (138, 146, 158)), (0.8, (190, 198, 206)),
     (0.96, (242, 246, 250))],
    [(0.0, (22, 7, 9)), (0.16, (50, 13, 15)), (0.32, (84, 20, 19)), (0.50, (122, 31, 24)), (0.68, (160, 50, 31)),
     (0.86, (200, 84, 46)), (0.98, (228, 126, 70))],
    [(0.0, (40, 30, 24)), (0.25, (92, 74, 54)), (0.5, (150, 128, 94)), (0.75, (206, 188, 146)), (0.96, (246, 236, 206))],
    [(0.0, (14, 36, 66)), (0.2, (28, 76, 122)), (0.4, (54, 126, 176)), (0.6, (104, 180, 214)), (0.8, (170, 224, 240)),
     (0.96, (244, 254, 255))],
    [(0.0, (12, 28, 12)), (0.2, (26, 56, 20)), (0.4, (46, 90, 28)), (0.6, (78, 130, 38)), (0.8, (126, 172, 56)),
     (0.96, (196, 222, 112))],
    [(0.0, (26, 16, 10)), (0.25, (58, 36, 20)), (0.5, (98, 64, 34)), (0.75, (142, 98, 54)), (0.96, (190, 144, 88))],
    [(0.0, (8, 18, 30)), (0.16, (16, 36, 58)), (0.32, (26, 58, 86)), (0.50, (42, 86, 118)), (0.68, (70, 124, 154)),
     (0.86, (118, 174, 196)), (0.98, (180, 222, 234))],
]
DARK = (14, 9, 10)
TAU = 2 * math.pi
RING = 19.0  # radius of the auras: a little more than one tile
TURN = 21.0  # radius of the effects


def v(ramp, value):
    return ramp + float(np.clip(value, 0.01, 0.99))


def canvas(size):
    image = Image.new("F", (size * SS, size * SS), -1.0)
    return image, ImageDraw.Draw(image)


def bake(image, size, outline=DARK, share=0.42, alpha=255):
    a = np.asarray(image).reshape(size, SS, size, SS).transpose(0, 2, 1, 3).reshape(size, size, SS * SS)
    cover, value = average(a)
    solid = cover >= share
    img = np.zeros((size, size, 4), np.uint8)
    img[solid, :3] = colour(value[solid])
    img[solid, 3] = alpha
    if outline:
        near = np.zeros_like(solid)
        near[1:] |= solid[:-1]
        near[:-1] |= solid[1:]
        near[:, 1:] |= solid[:, :-1]
        near[:, :-1] |= solid[:, 1:]
        img[near & ~solid] = (*outline, alpha)
    return img


def over(under, top):
    mask = top[..., 3] > 0
    under[mask] = top[mask]


def poly(draw, points, value):
    draw.polygon([(p[0] * SS, p[1] * SS) for p in points], fill=value)


def line(draw, a, b, width, value):
    draw.line([(a[0] * SS, a[1] * SS), (b[0] * SS, b[1] * SS)], fill=value, width=max(1, round(width * SS)))


def disc(draw, c, r, value):
    draw.ellipse([(c[0] - r) * SS, (c[1] - r) * SS, (c[0] + r) * SS, (c[1] + r) * SS], fill=value)


def dot(img, p, c, size=1, alpha=255):
    x, y = int(round(p[0])), int(round(p[1]))
    img[max(y, 0):max(y + size, 0), max(x, 0):max(x + size, 0)] = (*c, alpha)


def on_ground(a, r):
    return np.array([math.cos(a), math.sin(a)]) * r


def glow(img, tint, r, spread, power, inner=0.3):
    """Light on the ground, in three steps, so that it stays pixel art."""
    yy, xx = np.mgrid[0:img.shape[0], 0:img.shape[1]]
    d = np.hypot(xx - CENTRE[0] + 0.5, yy - CENTRE[1] + 0.5)
    level = (np.clip(1 - np.abs(d - r) / spread, 0, 1) * 0.8 + np.clip(1 - d / r, 0, 1) * inner) * power * 4
    img[..., :3] = tint
    img[..., 3] = np.array([0, 28, 52, 78])[np.minimum(level.astype(int), 3)]


def layered(name, count, delay, paint):
    """paint(frame 0..1, behind, front): each one is ORBIT x ORBIT."""
    frames = []
    for f in range(count):
        sheet = np.zeros((ORBIT * 2, ORBIT, 4), np.uint8)
        paint(f / count, sheet[:ORBIT], sheet[ORBIT:])
        frames.append(sheet)
    save(name, frames, delay)
    return frames


def icon(name, frame, box=(23, 23, 64)):
    """The two rows of a frame together: the picture of the lists."""
    whole = Image.fromarray(frame[:ORBIT].copy(), "RGBA")
    whole.alpha_composite(Image.fromarray(frame[ORBIT:].copy(), "RGBA"))
    whole.crop((box[0], box[1], box[0] + box[2], box[1] + box[2])).save(os.path.join(base.OUT, name + "-icon.png"))


# --------------------------------------------------------------------------------------------------------- dragon wings


def dragon_wing(draw, direction, side, beat, lag, skin):
    right = base.DIRECTIONS[direction][1]
    light = 0.06 * (-(right[0] + right[1]) * side)
    lift, fold = 0.18 * beat - 0.04, 0.16 * lag
    root = np.array([2.0, 18.0])
    elbow = root + rot((6.5, 0), 0.72 + lift)
    wrist = elbow + rot((7.0, 0), 0.95 + lift + fold)

    def at(p, back=3.0):
        return project(p[0], p[1], back, side, direction)

    # the fingers open from the wrist, the last panel closes on the body
    fingers = []
    for angle, length, bend in ((1.02, 13, -0.42), (0.38, 15, -0.50), (-0.28, 14, -0.50), (-0.98, 11, -0.36)):
        points, p = [wrist], wrist
        for k in range(8):
            p = p + rot((length / 8, 0), angle + lift + fold * 1.3 + bend * k / 8)
            points.append(p)
        fingers.append(points)
    body = [root + (np.array([2.5, 8.0]) - root) * k / 8 for k in range(9)]
    arm = [wrist + (elbow - wrist) * min(k / 4, 1) + (root - elbow) * max(k / 4 - 1, 0) for k in range(9)]
    spans = [(fingers[0], fingers[1]), (fingers[1], fingers[2]), (fingers[2], fingers[3]), (fingers[3], None)]

    for n, (a, b) in enumerate(spans):
        rows = 10
        for k in range(rows):
            for j in range(10):
                quad = []
                for t, u in ((k, j), (k + 1, j), (k + 1, j + 1), (k, j + 1)):
                    t, u = t / rows, u / 10
                    sag = 1 - 0.30 * math.sin(math.pi * u) * t  # the edge between two fingers is hollow

                    def along(points, t):
                        x = min(t * 8, 7.999)
                        i = int(x)
                        return points[i] + (points[i + 1] - points[i]) * (x - i)

                    if b is not None:
                        p = along(a, t * sag) * (1 - u) + along(b, t * sag) * u
                    else:  # from the last finger to the body, hanging from the arm
                        top = along(arm, u)
                        low = a[8] * (1 - u) + body[8] * u + np.array([0, 3.5 * math.sin(math.pi * u)])
                        p = top + (low - top) * t
                    quad.append(at(p, 3.0 + 1.5 * t))
                t, u = (k + 0.5) / rows, (j + 0.5) / 10
                fold_shade = 0.17 * math.sin(math.pi * u) - (0.12 if u > 0.72 else 0)
                shade = 0.20 + 0.26 * t + fold_shade + light - 0.03 * (n == 3)
                if (k * 7 + j * 3 + n) % 17 == 0:
                    shade -= 0.08  # wear of the leather
                poly(draw, quad, v(skin, shade))
    bone = BONE
    for points in fingers:
        for k in range(8):
            line(draw, at(points[k]), at(points[k + 1]), 1.7 - 0.8 * k / 8, v(skin, 0.06))
        for k in range(8):
            line(draw, at(points[k]) - 0.35, at(points[k + 1]) - 0.35, 0.9 - 0.3 * k / 8, v(skin, 0.74 + light - 0.02 * k))
        tip, before = at(points[8]), at(points[7])
        line(draw, tip, tip + (tip - before) * 0.6, 1.0, v(bone, 0.85))
    for p, q, w in ((root, elbow, 3.2), (elbow, wrist, 2.7)):
        p, q = at(p), at(q)
        for grow, shift, value in ((0.8, 0, 0.05), (0, 0, 0.40 + light), (-1.5, -0.4, 0.72 + light)):
            line(draw, p + shift, q + shift, w + grow, v(skin, value))
            disc(draw, p + shift, (w + grow) / 2, v(skin, value))
            disc(draw, q + shift, (w + grow) / 2, v(skin, value))
    # the claw of the wrist
    out = at(wrist + rot((3.5, 0), 1.75 + lift)) - at(wrist)
    c, across = at(wrist), np.array([-out[1], out[0]]) / max(np.linalg.norm(out), 1) * 1.0
    poly(draw, [c - across, c + out * 0.55 - across * 0.2, c + out + across * 0.8, c + across], v(bone, 0.86))


def dragon_wings(name, skin):
    count, frames = 14, []
    for f in range(count):
        phase = TAU * f / count
        beat, lag = math.sin(phase), math.sin(phase - 1.0)
        sheet = np.zeros((WING * 2, WING * 4, 4), np.uint8)
        for direction in range(4):
            for layer in (0, 1):
                image, draw = canvas(WING)
                for side in (-1, 1):
                    if (side in IN_FRONT[direction]) == bool(layer):
                        dragon_wing(draw, direction, side, beat, lag, skin)
                sheet[layer * WING:(layer + 1) * WING, direction * WING:(direction + 1) * WING] = bake(image, WING)
        frames.append(sheet)
    save(name, frames, 90)


# ------------------------------------------------------------------------------------------------------------- sorcerer


def tongue(draw, foot, height, width, sway, heat=1.0):
    """A flame: tongues one inside the other, thin at the tip, leaning with the wind."""
    side = np.array([0.77, -0.64])
    for scale, value in ((1.0, 0.22), (0.80, 0.42), (0.60, 0.60), (0.40, 0.80), (0.20, 0.95)):
        left, right = [], []
        for k in range(9):
            t = k / 8
            w = width * scale * (0.55 + 0.75 * t - 1.3 * t ** 2.2) if t < 1 else 0
            c = foot + UP * height * (0.35 + 0.65 * scale) * t + side * sway * t * t * height * 0.3
            left.append(c - side * max(w, 0))
            right.append(c + side * max(w, 0))
        poly(draw, left + right[::-1], v(FIRE, value * heat))


def fire_ring(t, behind, front):
    glow(behind, (150, 36, 8), RING, 7, 0.60 + 0.12 * math.sin(TAU * t), 0.2)
    layers = [canvas(ORBIT), canvas(ORBIT)]
    flames = []
    for i in range(22):
        a = TAU * i / 22 + 0.10 * math.sin(i * 5.1)
        seed = i * 2.399
        flick = 0.5 + 0.28 * math.sin(TAU * t * 2 + seed) + 0.22 * math.sin(TAU * t * 3 + seed * 3.7)
        ground = on_ground(a, RING + 0.8 * math.sin(seed * 7))
        flames.append((ground.sum(), ground, 3.5 + 6 * flick * (0.7 + 0.3 * math.sin(seed)), 1.7 + 0.4 * math.sin(seed * 5), math.sin(TAU * t + seed)))
    for depth, ground, height, width, sway in sorted(flames, key=lambda x: x[0]):
        tongue(layers[int(depth > 0)][1], CENTRE + ground, height, width, sway)
    for img, (image, _) in zip((behind, front), layers):
        over(img, bake(image, ORBIT, None, 0.34, 230))
    for k in range(5):  # sparks
        life = (t + k * 0.377) % 1
        ground = on_ground(k * 2.1, RING - 1)
        p = CENTRE + ground + UP * (5 + 16 * life) + np.array([math.sin(TAU * life + k), 0])
        dot(front if ground.sum() > 0 else behind, p, (255, 208, 100) if life < 0.4 else (240, 110, 20), 1, 230 if life < 0.7 else 130)


def fireballs(t, behind, front):
    marks = []
    for ball in range(3):
        head = TAU * (ball / 3 + t)
        for k in range(10):
            a = head - 0.075 * k
            ground = on_ground(a, TURN - 1)
            p = CENTRE + ground + UP * (14 + 5 * math.sin(a + ball * TAU / 3))
            marks.append((ground.sum() - 0.01 * k, p, k, ball))
    layers = [canvas(ORBIT), canvas(ORBIT)]
    for depth, p, k, ball in sorted(marks, key=lambda m: (-m[2], m[0])):
        draw = layers[int(depth > 0)][1]
        if k:
            life = 1 - k / 10
            wave = math.sin(TAU * t * 9 + k * 1.3 + ball)
            q = p + np.array([0.7, -0.7]) * wave * (1 - life) * 0.8
            tongue(draw, q, 2 + 3 * life, 0.6 + 1.2 * life, wave, 0.6 + 0.4 * life)
        else:
            for r, value in ((2.5, 0.50), (1.8, 0.80), (1.0, 0.98)):
                disc(draw, p - (2.5 - r) * 0.15, r, v(FIRE, value))
    for img, (image, _) in zip((behind, front), layers):
        over(img, bake(image, ORBIT, None, 0.40))


# ---------------------------------------------------------------------------------------------------------------- druid


def thorn_ring(t, behind, front):
    turn = TAU / 7 * t
    image, draw = canvas(ORBIT)
    steps = 180
    for strand, tone in ((0, 0.34), (1, 0.58)):  # two thin twigs, one around the other
        for k in range(steps):
            p, q = (CENTRE + on_ground(x + turn, RING + 1.2 * math.sin(7 * x + strand * math.pi)) for x in (TAU * k / steps, TAU * (k + 1.4) / steps))
            line(draw, p, q, 1.0, v(WOOD, tone + 0.10 * math.sin(7 * TAU * k / steps)))
    for k in range(14):  # thorns
        a = TAU * k / 14 + turn + 0.1
        s = 1 if k % 2 else -1
        p = CENTRE + on_ground(a, RING + 0.8 * s)
        line(draw, p, p + on_ground(a + 0.6, 2.0 * s), 0.9, v(BONE, 0.42))
    for k in range(7):  # small leaves, moved by the wind
        a = TAU * k / 7 + turn + 0.35
        p, d = CENTRE + on_ground(a, RING + 1), on_ground(a - 0.8 + 0.25 * math.sin(TAU * t), 1)
        n = np.array([-d[1], d[0]])
        poly(draw, [p, p + d * 1.8 + n * 1.3, p + d * 4.4, p + d * 1.8 - n * 1.3], v(LEAF, 0.46))
        poly(draw, [p, p + d * 1.8 + n * 1.3, p + d * 4.4], v(LEAF, 0.72))
    over(behind, bake(image, ORBIT, None, 0.40, 240))
    for k in range(5):  # spores rising
        life = (t + k * 0.283) % 1
        ground = on_ground(k * 2.4 + 0.5, 14 + 3 * (k % 2))
        p = CENTRE + ground + UP * 20 * life + np.array([math.sin(TAU * life + k), 0])
        dot(front if ground.sum() > 0 else behind, p, (196, 226, 112), 1, 220 if life < 0.7 else 120)


def crystal(draw, c, size, lean):
    axis = rot(UP / np.linalg.norm(UP), lean)
    side = np.array([-axis[1], axis[0]])
    top, low = c + axis * size, c - axis * size * 0.72
    a, b = c + axis * size * 0.30 + side * size * 0.40, c + axis * size * 0.30 - side * size * 0.40
    a2, b2 = c - axis * size * 0.30 + side * size * 0.32, c - axis * size * 0.30 - side * size * 0.32
    mid, mid2 = c + axis * size * 0.18 - side * size * 0.06, c - axis * size * 0.36 - side * size * 0.04
    poly(draw, [top, a, a2, low, b2, b], v(ICE, 0.42))
    poly(draw, [top, a, mid], v(ICE, 0.62))
    poly(draw, [top, b, mid], v(ICE, 0.97))
    poly(draw, [b, mid, mid2, b2], v(ICE, 0.78))
    poly(draw, [a, mid, mid2, a2], v(ICE, 0.40))
    poly(draw, [a2, mid2, low], v(ICE, 0.18))


def ice_shards(t, behind, front):
    layers = [canvas(ORBIT), canvas(ORBIT)]
    marks = []
    for k in range(5):  # all of the same size, so that a fifth of a turn closes the loop
        a = TAU * (k + t) / 5
        ground = on_ground(a, TURN)
        marks.append((ground.sum(), CENTRE + ground + UP * (13 + 3 * math.sin(5 * a)), 4.2, 0.35 * math.sin(2 * a)))
    for depth, p, size, lean in sorted(marks, key=lambda m: m[0]):
        crystal(layers[int(depth > 0)][1], p, size, lean)
    for img, (image, _) in zip((behind, front), layers):
        over(img, bake(image, ORBIT, None, 0.40))
    for k in range(6):  # snow falling
        life = (t + k * 0.417) % 1
        ground = on_ground(k * 2.4, 10 + 12 * ((k * 0.37) % 1))
        p = CENTRE + ground + UP * 28 * (1 - life) + np.array([math.sin(TAU * life + k) * 2, 0])
        dot(front if ground.sum() > 0 else behind, p, (214, 240, 250), 1, 230 if life < 0.8 else 130)


# --------------------------------------------------------------------------------------------------------------- knight


def chain_ring(t, behind, front):
    links = 24
    turn = TAU / links * 2 * t  # two links further on, the picture is the same again
    image, draw = canvas(ORBIT)
    for kind in (1, 0):
        for k in range(kind, links, 2):
            a = TAU * k / links + turn
            along, out = on_ground(a + math.pi / 2, 1), on_ground(a, 1)
            c = CENTRE + out * RING
            shine = 0.16 * math.cos(a + 2.4)
            if kind:  # seen from the side
                line(draw, c - along * 2.4, c + along * 2.4, 1.3, v(STEEL, 0.30 + shine))
            else:  # seen from above: a ring with a hole
                points = [c + along * math.cos(x) * 2.7 + out * math.sin(x) * 1.5 for x in np.linspace(0, TAU, 14)]
                for p, q in zip(points, points[1:]):
                    line(draw, p, q, 1.0, v(STEEL, 0.62 + shine))
    img = bake(image, ORBIT, None, 0.38, 240)
    solid = img[..., 3] > 0
    shadow = np.zeros_like(solid)
    shadow[1:, 1:] = solid[:-1, :-1]
    behind[shadow] = (12, 12, 14, 90)
    over(behind, img)
    glint = CENTRE + on_ground(TAU * (0.62 + 0.10 * t), RING)  # the light on the steel
    if t < 0.4:
        dot(behind, glint, (250, 252, 255))


def weapon(draw, kind, c, lean):
    """Hanging in the air, the point up. c is the middle of the weapon; it is drawn at half of the size of the item."""
    axis = rot(UP / np.linalg.norm(UP), lean)
    side = np.array([-axis[1], axis[0]])

    def at(x, y):
        return c + side * x + axis * y

    if kind == 0:  # sword
        line(draw, at(0, -2), at(0, 7), 1.7, v(STEEL, 0.62))
        line(draw, at(-0.5, -2), at(-0.5, 6.4), 0.8, v(STEEL, 0.96))
        line(draw, at(0, -5.4), at(0, -2), 1.1, v(LEATHER, 0.55))
        line(draw, at(-2.3, -2), at(2.3, -2), 1.1, v(G, 0.66))
    elif kind == 1:  # axe
        line(draw, at(0, -6), at(0, 6), 1.1, v(WOOD, 0.62))
        poly(draw, [at(0.4, 5.4), at(3.4, 6.6), at(4.0, 3.4), at(3.2, 0.6), at(0.4, 2.2)], v(STEEL, 0.62))
        line(draw, at(3.3, 6.0), at(3.3, 1.2), 0.9, v(STEEL, 0.96))
        line(draw, at(-1.6, 3.8), at(0, 3.8), 1.4, v(STEEL, 0.44))
    else:  # mace
        line(draw, at(0, -6), at(0, 3), 1.1, v(WOOD, 0.50))
        disc(draw, at(0, 4.6), 2.3, v(STEEL, 0.46))
        disc(draw, at(-0.6, 5.0), 1.2, v(STEEL, 0.90))
        for x, y in ((-2.8, 4.6), (2.8, 4.6), (0, 7.4)):
            disc(draw, at(x, y), 0.6, v(STEEL, 0.70))


def weapons(t, behind, front):
    layers = [canvas(ORBIT), canvas(ORBIT)]
    marks = []
    for k in range(3):
        a = TAU * (k / 3 + t)
        ground = on_ground(a, TURN)
        marks.append((ground.sum(), k, CENTRE + ground + UP * (14 + 2.5 * math.sin(2 * a)), 0.22 * math.sin(a)))
    for depth, kind, p, lean in sorted(marks):
        weapon(layers[int(depth > 0)][1], kind, p, lean)
    for img, (image, _) in zip((behind, front), layers):
        over(img, bake(image, ORBIT))


# -------------------------------------------------------------------------------------------------------------- paladin


def holy_sun(t, behind, front):
    pulse = 0.5 + 0.5 * math.sin(TAU * t)
    glow(behind, (214, 150, 40), 15, 8, 0.52 + 0.16 * pulse, 0.3)
    image, draw = canvas(ORBIT)
    turn = TAU / 8 * t
    points = [CENTRE + on_ground(x, 14.5) for x in np.linspace(0, TAU, 90)]
    for a, b in zip(points, points[1:]):
        line(draw, a, b, 1.1, v(G, 0.62 + 0.14 * pulse))
    for k in range(16):  # the sun of the coats of arms: long and short rays
        a = TAU * k / 16 + turn
        side, tip = on_ground(a + math.pi / 2, 0.6 if k % 2 else 1.2), CENTRE + on_ground(a, 18.0 if k % 2 else 21.5)
        foot = CENTRE + on_ground(a, 15.5)
        poly(draw, [foot - side, tip, foot + side], v(G, 0.46 if k % 2 else 0.76))
    over(behind, bake(image, ORBIT, None, 0.34, 225))
    for k in range(5):  # light rising
        life = (t + k * 0.311) % 1
        ground = on_ground(k * 2.2, 14)
        p = CENTRE + ground + UP * 22 * life
        img = front if ground.sum() > 0 else behind
        for j in range(2):
            dot(img, p + UP * j, (255, 236, 160), 1, 220 if life < 0.7 else 120)


def arrows(t, behind, front):
    layers = [canvas(ORBIT), canvas(ORBIT)]
    trails = []
    marks = []

    def place(a, k):
        ground = on_ground(a, TURN)
        return ground, CENTRE + ground + UP * (14 + 5 * math.sin(a))

    for k in range(3):
        a = TAU * (k + t) / 3
        ground, p = place(a, k)
        _, ahead = place(a + 0.12, k)
        d = (ahead - p) / np.linalg.norm(ahead - p)
        marks.append((ground.sum(), k, p, d))
        for j in range(7, 16):  # a thin trail of light
            g, q = place(a - 0.050 * j, k)
            trails.append((g.sum(), q, 1 - j / 16))
    for depth, q, life in trails:
        dot(front if depth > 0 else behind, q, (250, 204, 92), 1, 190 if life > 0.3 else 100)
    for depth, k, p, d in sorted(marks, key=lambda m: m[0]):
        draw = layers[int(depth > 0)][1]
        n = np.array([-d[1], d[0]])
        line(draw, p - d * 5.5, p + d * 4.5, 1.0, v(WOOD, 0.85))
        poly(draw, [p + d * 7, p + d * 3.6 + n * 1.6, p + d * 3.6 - n * 1.6], v(STEEL, 0.88))
        for side in (-1, 1):
            line(draw, p - d * 3.8, p - d * 6.2 + n * side * 1.5, 1.0, v(LEATHER, 0.86))
    for img, (image, _) in zip((behind, front), layers):
        over(img, bake(image, ORBIT, DARK, 0.38))


if __name__ == "__main__":
    os.makedirs(base.OUT, exist_ok=True)
    dragon_wings("dragon-wings", LEATHER)
    dragon_wings("frost-dragon-wings", HIDE)
    for name, count, delay, paint in (
            ("fire-ring", 20, 70, fire_ring), ("fireballs", 36, 60, fireballs), ("thorn-ring", 24, 100, thorn_ring),
            ("ice-shards", 24, 80, ice_shards), ("chain-ring", 30, 90, chain_ring), ("weapons", 40, 80, weapons),
            ("holy-sun", 24, 90, holy_sun), ("holy-arrows", 20, 70, arrows)):
        icon(name, layered(name, count, delay, paint)[0])
