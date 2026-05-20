#!/usr/bin/env python3
"""Generate cute pixel-art dog walking GIFs procedurally.

Renders each frame on a small native canvas, then nearest-neighbor upscales
to 256x256 for crisp pixels. Saves as animated GIF with transparency.
"""
import math
import os
from PIL import Image, ImageDraw

OUT_BASE = os.path.join(
    os.path.dirname(os.path.abspath(__file__)),
    "..", "Sources", "displayDog", "Resources", "dogs"
)
NATIVE = 64        # native pixel canvas
TARGET = 256       # output size
FRAMES = 4
FRAME_MS = 130     # ~7.5 fps walk cycle

# ------------- breed palettes / features -------------
BREEDS = {
    "shiba": {
        "body":   "#D88840",
        "belly":  "#F5E6C8",
        "line":   "#3D2014",
        "ear":    "pointy",
        "tail":   "curl",
        "short_legs": False,
    },
    "golden": {
        "body":   "#E5C078",
        "belly":  "#F2DCA8",
        "line":   "#4A2D14",
        "ear":    "floppy",
        "tail":   "feather",
        "short_legs": False,
    },
    "pomeranian": {
        "body":   "#E89545",
        "belly":  "#F5D89F",
        "line":   "#3D2014",
        "ear":    "pointy_small",
        "tail":   "pompom",
        "fluffy": True,
        "short_legs": False,
    },
    "beagle": {
        "body":   "#F2F0EA",
        "belly":  "#FFFFFF",
        "patch":  "#7A4A1F",
        "line":   "#2A1810",
        "ear":    "floppy_long",
        "tail":   "straight",
        "short_legs": False,
    },
    "corgi": {
        "body":   "#D88840",
        "belly":  "#FFFFFF",
        "line":   "#3D2014",
        "ear":    "pointy_big",
        "tail":   "stub",
        "short_legs": True,
    },
    "poodle": {
        "body":   "#3A3A3A",
        "belly":  "#5A5A5A",
        "line":   "#161616",
        "ear":    "floppy_curly",
        "tail":   "pompom",
        "fluffy": True,
        "short_legs": False,
    },
}

STAGES = {
    "baby":  {"head_d": 28, "body_w": 24, "body_h": 15, "leg_h": 5},
    "young": {"head_d": 24, "body_w": 32, "body_h": 17, "leg_h": 9},
    "adult": {"head_d": 22, "body_w": 40, "body_h": 20, "leg_h": 12},
}

# Walking leg phase: (front-near, front-far, back-near, back-far) offsets per frame
LEG_PHASES = [
    [(-2, 0), (2, 0), (2, 0), (-2, 0)],   # f0: diagonal pair forward
    [(0, -1), (0, -1), (0, -1), (0, -1)], # f1: passing, body up
    [(2, 0), (-2, 0), (-2, 0), (2, 0)],   # f2: other diagonal pair
    [(0, -1), (0, -1), (0, -1), (0, -1)], # f3: passing, body up
]
BODY_BOB = [0, -1, 0, -1]

def hex_rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i+2], 16) for i in (0, 2, 4))

def draw_frame(breed_id, stage_id, frame_idx):
    p = BREEDS[breed_id]
    sp = STAGES[stage_id]

    body_c  = hex_rgb(p["body"])
    belly_c = hex_rgb(p["belly"])
    line_c  = hex_rgb(p["line"])
    patch_c = hex_rgb(p["patch"]) if "patch" in p else None

    img = Image.new("RGBA", (NATIVE, NATIVE), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    body_w = sp["body_w"]
    body_h = sp["body_h"]
    head_d = sp["head_d"]
    leg_h = sp["leg_h"]
    if p.get("short_legs"):
        leg_h = max(2, leg_h // 2)

    bob = BODY_BOB[frame_idx]
    floor_y = NATIVE - 3
    body_bot = floor_y - leg_h + bob
    body_top = body_bot - body_h
    # Place body, reserving canvas left for tail (curl/feather need room)
    tail_room = body_h // 2 + 4
    head_room = head_d // 2
    natural_left = (NATIVE - body_w - head_room + tail_room) // 2
    body_left = max(tail_room, natural_left)
    body_right = body_left + body_w

    # ----- Tail (drawn first so body covers root) -----
    tail_style = p["tail"]
    tx = body_left
    ty = body_top + body_h // 3
    if tail_style == "curl":
        # Pillow arc: thick C-shape spiral
        cx = tx - 2
        cy = ty - 2
        r = max(4, body_h // 2 + 1)
        d.arc([cx - r, cy - r, cx + r, cy + r],
              start=20, end=320, fill=body_c, width=3)
        # outline tint
        d.arc([cx - r, cy - r, cx + r, cy + r],
              start=20, end=320, fill=line_c, width=1)
        # tip ball
        d.ellipse([cx + r - 3, cy - 2, cx + r + 1, cy + 2],
                  fill=body_c, outline=line_c)
    elif tail_style == "feather":
        end_x = tx - 9
        end_y = ty - 4
        d.line([(tx, ty), (end_x, end_y)], fill=body_c, width=4)
        d.line([(tx, ty), (end_x, end_y)], fill=line_c, width=1)
        d.ellipse([end_x - 2, end_y - 2, end_x + 2, end_y + 2],
                  fill=body_c, outline=line_c)
    elif tail_style == "pompom":
        cx = tx - 4
        cy = ty - 1
        rr = 3
        d.ellipse([cx - rr, cy - rr, cx + rr, cy + rr],
                  fill=body_c, outline=line_c)
    elif tail_style == "straight":
        d.line([(tx, ty), (tx - 9, ty - 2)], fill=body_c, width=3)
        d.line([(tx, ty), (tx - 9, ty - 2)], fill=line_c, width=1)
    elif tail_style == "stub":
        d.ellipse([tx - 3, ty - 2, tx, ty + 1],
                  fill=body_c, outline=line_c)

    # ----- Back legs (draw first so front legs overlap) -----
    leg_w = 3
    front_x = body_right - 5
    back_x = body_left + 5
    phases = LEG_PHASES[frame_idx]

    def leg(x, lift, behind=False):
        col = body_c
        if behind:
            # darken slightly to suggest depth
            col = tuple(max(0, c - 30) for c in body_c)
        d.rectangle([x - leg_w // 2, body_bot - 1,
                     x + leg_w // 2, body_bot + leg_h + lift],
                    fill=col, outline=line_c)

    leg(back_x + phases[3][0], phases[3][1], behind=True)
    leg(front_x + phases[1][0], phases[1][1], behind=True)

    # ----- Body (ellipse) -----
    d.ellipse([body_left, body_top, body_right, body_bot],
              fill=body_c, outline=line_c, width=1)

    # Beagle brown patch on back
    if patch_c is not None:
        d.chord([body_left + 2, body_top - 1,
                 body_right - 6, body_top + body_h - 8],
                start=180, end=360, fill=patch_c)

    # Belly (lighter underside)
    belly_top = body_top + int(body_h * 0.55)
    d.ellipse([body_left + 3, belly_top, body_right - 3, body_bot - 1],
              fill=belly_c)

    # Fluffy texture
    if p.get("fluffy"):
        for i in range(0, body_w, 3):
            for j in range(0, body_h, 3):
                x = body_left + i + (j % 2)
                y = body_top + j
                if (i + j) % 6 == 0 and body_left + 1 < x < body_right - 1 and body_top + 1 < y < belly_top:
                    d.point((x, y), fill=line_c)

    # ----- Front legs (in front) -----
    leg(back_x + phases[2][0], phases[2][1])
    leg(front_x + phases[0][0], phases[0][1])

    # ----- Head -----
    head_cx = body_right + head_d // 3 - 2
    head_cy = body_top - head_d // 3 + 2
    d.ellipse([head_cx - head_d // 2, head_cy - head_d // 2,
               head_cx + head_d // 2, head_cy + head_d // 2],
              fill=body_c, outline=line_c, width=1)

    # Face mask: shiba/golden/corgi have white face mask
    if breed_id in ("shiba", "corgi"):
        mask_top = head_cy - 1
        d.chord([head_cx - head_d // 2 + 1, mask_top,
                 head_cx + head_d // 2 - 1, head_cy + head_d // 2 - 1],
                start=0, end=180, fill=belly_c)

    # ----- Snout -----
    snout_w = max(6, head_d // 2 + 1)
    snout_h = max(4, head_d // 3)
    snout_cx = head_cx + head_d // 4
    snout_cy = head_cy + head_d // 6 + 1
    d.ellipse([snout_cx - snout_w // 2, snout_cy - snout_h // 2,
               snout_cx + snout_w // 2, snout_cy + snout_h // 2],
              fill=belly_c, outline=line_c, width=1)

    # ----- Nose (black) -----
    nx = snout_cx + snout_w // 2 - 1
    ny = snout_cy - 1
    nr = max(1, snout_h // 4)
    d.ellipse([nx - nr, ny - nr, nx + nr + 1, ny + nr + 1], fill=line_c)

    # ----- Mouth -----
    mx = snout_cx + snout_w // 2 - 2
    my = snout_cy + snout_h // 3
    d.line([(mx, my), (mx - 2, my + 1)], fill=line_c, width=1)

    # ----- Eyes (two, slightly offset for cuteness) -----
    er = max(1, head_d // 10)
    eye1_x = head_cx + head_d // 8
    eye1_y = head_cy - head_d // 8
    eye2_x = head_cx - head_d // 6
    eye2_y = eye1_y
    for (ex, ey) in [(eye1_x, eye1_y), (eye2_x, eye2_y)]:
        d.ellipse([ex - er, ey - er, ex + er, ey + er], fill=line_c)
        # shine
        d.point((ex - er // 2 - 1, ey - er // 2 - 1), fill=(255, 255, 255, 255))

    # Cheek blush (baby only)
    if stage_id == "baby":
        for cx_b in (head_cx - head_d // 4, head_cx + head_d // 4):
            cy_b = head_cy + head_d // 8
            d.ellipse([cx_b - 1, cy_b, cx_b + 1, cy_b + 1],
                      fill=(245, 160, 160, 220))

    # ----- Ears -----
    ear_style = p["ear"]
    ear_top_y = head_cy - head_d // 2
    if ear_style in ("pointy", "pointy_small", "pointy_big"):
        ear_h = {"pointy": head_d // 2, "pointy_small": head_d // 3,
                 "pointy_big": int(head_d * 0.6)}[ear_style]
        base_w = max(3, ear_h // 2)
        for side, off in [(-1, 0), (1, 1)]:
            base_cx = head_cx + side * (head_d // 3)
            d.polygon([
                (base_cx - base_w, ear_top_y + 1),
                (base_cx + base_w, ear_top_y + 1),
                (base_cx + side, ear_top_y - ear_h + 1),
            ], fill=body_c, outline=line_c)
            # inner ear (pink hint)
            d.polygon([
                (base_cx - base_w // 2, ear_top_y),
                (base_cx + base_w // 2, ear_top_y),
                (base_cx + side, ear_top_y - ear_h // 2),
            ], fill=(240, 180, 160))
    elif ear_style in ("floppy", "floppy_long", "floppy_curly"):
        ear_w = max(4, head_d // 4 + 1)
        ear_h = {"floppy": int(head_d * 0.7),
                 "floppy_long": int(head_d * 0.95),
                 "floppy_curly": int(head_d * 0.7)}[ear_style]
        for side in (-1, 1):
            # Hang from the SIDE of the head, droop below it
            base_cx = head_cx + side * (head_d // 2 - 1)
            top_y = head_cy - head_d // 4
            if ear_style == "floppy_long" and patch_c is not None:
                ear_color = patch_c
            else:
                # darken body color for ear contrast
                ear_color = tuple(max(0, c - 28) for c in body_c)
            d.ellipse([base_cx - ear_w // 2, top_y,
                       base_cx + ear_w // 2, top_y + ear_h],
                      fill=ear_color, outline=line_c, width=1)

    return img

def make_gif(breed_id, stage_id):
    frames = [draw_frame(breed_id, stage_id, i) for i in range(FRAMES)]
    upscaled = [f.resize((TARGET, TARGET), Image.NEAREST) for f in frames]

    out_dir = os.path.join(OUT_BASE, breed_id)
    os.makedirs(out_dir, exist_ok=True)
    out_path = os.path.join(out_dir, f"walk_{stage_id}.gif")

    upscaled[0].save(
        out_path,
        save_all=True,
        append_images=upscaled[1:],
        duration=FRAME_MS,
        loop=0,
        disposal=2,
        optimize=False,
    )
    print(f"wrote {out_path}")

def main():
    import sys
    args = sys.argv[1:]
    if args:
        # e.g. python make_dogs.py shiba baby
        breed, stage = args[0], args[1]
        make_gif(breed, stage)
    else:
        for b in BREEDS:
            for s in STAGES:
                make_gif(b, s)

if __name__ == "__main__":
    main()
