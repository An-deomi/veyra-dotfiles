#!/usr/bin/env python3
"""Generate starter indie pixel-art sprite sheets, 9-slice border, and subtle 8-bit SFX for Veyra."""

from __future__ import annotations

import argparse
import math
import struct
import wave
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ASSETS_DIR = Path(__file__).resolve().parents[2] / "assets" / "pixel"
SFX_DIR = ASSETS_DIR / "sfx"

# ── Shared ASCII-grid helper ────────────────────────────────────────────────────

def render_grid(rows: list[str], palette: dict[str, tuple[int, int, int, int]]) -> Image.Image:
    h = len(rows)
    w = len(rows[0])
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    for y, row in enumerate(rows):
        if len(row) != w:
            raise ValueError(f"Row {y} length {len(row)} != {w}")
        for x, ch in enumerate(row):
            if ch != ".":
                px[x, y] = palette[ch]
    return img


# ── Milestone 1: Companion Cats — Shiero & Kuro (24x24 x 16 frames = 384x24) ────

SHIERO_PALETTE: dict[str, tuple[int, int, int, int]] = {
    "O": (28, 20, 17, 255),       # Crisp dark espresso outline
    "S": (184, 106, 40, 255),     # Dark tabby stripe / shading
    "F": (232, 152, 68, 255),     # Warm ginger tabby fur
    "H": (247, 192, 118, 255),    # Soft warm highlight
    "C": (255, 240, 214, 255),    # Cream muzzle / belly / paws
    "P": (240, 148, 166, 255),    # Pink inner ear / nose / blush
    "E": (118, 224, 96, 255),     # Bright green eyes
    "W": (255, 255, 255, 255),    # White highlight / reflection
    "Z": (146, 214, 255, 255),    # Soft sky pixel zZz / note
    "B": (40, 56, 82, 255),       # Dark accent outline for Z/note
    "M": (118, 178, 232, 255),    # Ceramic mug body
    "D": (68, 108, 158, 255),     # Mug shading
    "K": (102, 62, 38, 255),      # Coffee splash
    "R": (245, 92, 134, 255),     # Rose-pink heart / yawn mouth
    "Y": (92, 206, 245, 255),     # Sky-cyan yarn ball
    "U": (46, 138, 196, 255),     # Yarn ball shading
    "T": (156, 212, 240, 255),    # Silver-blue fish treat
    "G": (255, 232, 112, 255),    # Golden sparkle
}

KURO_PALETTE: dict[str, tuple[int, int, int, int]] = {
    "O": (14, 14, 22, 255),       # Deep obsidian outline
    "S": (36, 38, 58, 255),       # Deep indigo-charcoal shading
    "F": (56, 58, 86, 255),       # Velvety midnight slate-black coat
    "H": (92, 96, 136, 255),      # Moonlit lavender-slate highlight
    "C": (244, 246, 255, 255),    # Crisp snow-white tuxedo bib / muzzle / paws
    "P": (238, 142, 178, 255),    # Rosy pink inner ear / nose / blush
    "E": (255, 206, 72, 255),     # Glowing golden-amber eyes
    "W": (255, 255, 255, 255),    # Pure white catchlight
    "Z": (182, 156, 255, 255),    # Soft lavender pixel zZz / note
    "B": (40, 36, 68, 255),       # Dark indigo accent
    "M": (186, 138, 242, 255),    # Lavender ceramic mug
    "D": (118, 78, 172, 255),     # Mug shading
    "K": (102, 62, 38, 255),      # Coffee splash
    "R": (255, 108, 168, 255),    # Neon-rose heart / yawn mouth
    "Y": (255, 194, 88, 255),     # Golden-amber yarn ball
    "U": (204, 128, 36, 255),     # Yarn ball shading
    "T": (132, 226, 208, 255),    # Minty fish treat
    "G": (255, 238, 126, 255),    # Golden sparkle
}

# Frame 0: Idle sitting fluffy tabby cat (24x24, symmetric face centered at x=10)
SHIERO_IDLE = [
    "........................",
    "........................",
    "....OO..........OO......",
    "...OPPO........OPPO.....",
    "...OPFOO......OOFPO.....",
    "...OFFFOOOOOOOOFFFO.....",
    "...OFHFFSFSFSFFHFFO.....",
    "..OOFFHFFSFSFFHFFFOO....",
    "..OFHFFFFFFFFFFFFFFO....",
    "..OFFWEFFFFFFFEWFFO.....",
    "..OFFOEFFFFFFFEOFFO.....",
    "..OOFFCCCPCCCCFFFOO.....",
    "...OOFFCCCCCCFFFOO......",
    ".....OOFFFFFFFOOO.......",
    "....OFFCCFFFCCFFO...OO..",
    "....OSFCCFFFCCFSO..OFO..",
    "....OFFCCCCCCFFFO.OSFO..",
    "....OSFCCCCCCFSFO.OFO...",
    "....OFFCCCCCCFFFOOSFO...",
    ".....OFCFCCFCFCFOFFO....",
    ".....OOCOOCCOOCCOOO.....",
    "......OOO.OO.OOOO.......",
    "........................",
    "........................",
]

# Frame 1: Idle blink (eyes closed in clean slits, tail shifted 1px)
SHIERO_BLINK = [
    "........................",
    "........................",
    "....OO..........OO......",
    "...OPPO........OPPO.....",
    "...OPFOO......OOFPO.....",
    "...OFFFOOOOOOOOFFFO.....",
    "...OFHFFSFSFSFFHFFO.....",
    "..OOFFHFFSFSFFHFFFOO....",
    "..OFHFFFFFFFFFFFFFFO....",
    "..OFFFFFFFFFFFFFFFO.....",
    "..OFFOOFFFFFFFOOFFO.....",
    "..OOFFCCCPCCCCFFFOO.....",
    "...OOFFCCCCCCFFFOO......",
    ".....OOFFFFFFFOOO.......",
    "....OFFCCFFFCCFFO....OO.",
    "....OSFCCFFFCCFSO...OFO.",
    "....OFFCCCCCCFFFO..OSFO.",
    "....OSFCCCCCCFSFO..OFO..",
    "....OFFCCCCCCFFFO.OSFO..",
    ".....OFCFCCFCFCFOOFFO...",
    ".....OOCOOCCOOCCOOOO....",
    "......OOO.OO.OOOO.......",
    "........................",
    "........................",
]

# Frame 2: Sleepy loaf A (curled loaf + crisp diagonal pixel 'z')
SHIERO_LOAF_A = [
    "........................",
    "........................",
    "...............ZZZZ.....",
    ".................Z......",
    "................Z.......",
    "...............ZZZZ.....",
    "........................",
    "....OO.......OO.........",
    "...OPPO.....OPPO........",
    "...OPFOOOOOOOFPO........",
    "...OFFHSFSFSFHFFO.......",
    "..OOFFFFFFFFFFFFFOOOO...",
    "..OFFOOFFFFFOOFFFSFFFO..",
    "..OFFFCCCPCCCCFFFHFFFO..",
    "..OOFFCCCCCCFFFFSFFFFO..",
    "..OFFHFFFFFFFFFFHFFFSFO.",
    "..OSFFFFFFFFFFFFFFHFFFO.",
    "..OFFFCCCCCFFFFSFFFFFOO.",
    "..OOFFCCCCCOOOOOOOOFO...",
    "...OOOOOOOO.......OO....",
    "........................",
    "........................",
    "........................",
    "........................",
]

# Frame 3: Sleepy loaf B (1px breathing rise + staggered diagonal 'z Z')
SHIERO_LOAF_B = [
    "..................ZZZZ..",
    "....................Z...",
    "............ZZZ....Z....",
    "..............Z...ZZZZ..",
    ".............Z..........",
    "............ZZZ.........",
    "....OO.......OO.........",
    "...OPPO.....OPPO........",
    "...OPFOOOOOOOFPO........",
    "...OFFHSFSFSFHFFO.......",
    "..OOFFFFFFFFFFFFFOOOO...",
    "..OFFOOFFFFFOOFFFSFFFO..",
    "..OFFFCCCPCCCCFFFHFFFO..",
    "..OOFFCCCCCCFFFFSFFFFO..",
    "..OFFHFFFFFFFFFFHFFFSFO.",
    "..OSFFFFFFFFFFFFFFHFFFO.",
    "..OFFFCCCCCFFFFSFFFFFOO.",
    "..OOFFCCCCCOOOOOOOOFO...",
    "...OOOOOOOO.......OO....",
    "........................",
    "........................",
    "........................",
    "........................",
    "........................",
]

# Frame 4: Music head-bob A (head up + crisp eighth note ♪)
SHIERO_MUSIC_A = [
    "....................ZZ..",
    "....................Z.Z.",
    "....OO..........OO..Z...",
    "...OPPO........OPPOZZZ..",
    "...OPFOO......OOFPOZZ...",
    "...OFFFOOOOOOOOFFFO.....",
    "...OFHFFSFSFSFFHFFO.....",
    "..OOFFHFFSFSFFHFFFOO....",
    "..OFHFFFFFFFFFFFFFFO....",
    "..OFFWEFFFFFFFEWFFO.....",
    "..OFFOEFFFFFFFEOFFO.....",
    "..OOFFCCCPCCCCFFFOO.....",
    "...OOFFCCCCCCFFFOO......",
    ".....OOFFFFFFFOOO.......",
    "....OFFCCFFFCCFFO..OO...",
    "....OSFCCFFFCCFSO.OFO...",
    "....OFFCCCCCCFFFO.OSFO..",
    "....OSFCCCCCCFSFO..OFO..",
    "....OFFCCCCCCFFFO.OSFO..",
    ".....OFCFCCFCFCFOOFFO...",
    ".....OOCOOCCOOCCOOOO....",
    "......OOO.OO.OOOO.......",
    "........................",
    "........................",
]

# Frame 5: Music head-bob B (head bobbed down 1px + happy ^ ^ eyes + lifted ♪)
SHIERO_MUSIC_B = [
    "...................ZZ...",
    "...................Z.Z..",
    "...................Z....",
    "....OO..........OOZZZ...",
    "...OPPO........OPPOZZ...",
    "...OPFOO......OOFPO.....",
    "...OFFFOOOOOOOOFFFO.....",
    "...OFHFFSFSFSFFHFFO.....",
    "..OOFFHFFSFSFFHFFFOO....",
    "..OFHFOFFFFFFFOFFFO.....",
    "..OFFOFOFFFFFOFOFFO.....",
    "..OOFFCCCPCCCCFFFOO.....",
    "...OOFFCCCCCCFFFOO......",
    ".....OOFFFFFFFOOO...OO..",
    "....OFFCCFFFCCFFO..OFO..",
    "....OSFCCFFFCCFSO.OSFO..",
    "....OFFCCCCCCFFFO.OFO...",
    "....OSFCCCCCCFSFOOSFO...",
    "....OFFCCCCCCFFFOFFO....",
    ".....OFCFCCFCFCFOOO.....",
    ".....OOCOOCCOOCCOO......",
    "......OOO.OO.OOOO.......",
    "........................",
    "........................",
]

# Frame 6: Stress A (CPU/RAM > 85% - wide startled eyes, paw swatting mug!)
SHIERO_STRESS_A = [
    "........................",
    "........................",
    "....OO.....OO...........",
    "...OPPO...OPPO..........",
    "..OOPFOOOOOOFPO.........",
    "..OFFHSFSFSFHFFO..OOOO..",
    ".OOFFFFFFFFFFFFFOOKKKOO.",
    ".OFFWWEFFFFEWWFFOOMWWOO.",
    ".OFFWOEFFFFEOWFFOOMMDOO.",
    ".OOFFCCCPCCCCFFFOOMMDO..",
    "..OOFFCCCCCCFFFOOOMMDO..",
    "...OFFCCCCCCFOCCCOMDO...",
    "..OSFFCCCCCCFOOOOOOO....",
    "..OFFHFFFFFFFO..........",
    "..OSFFFFFFFSFFO.........",
    "..OOFFCCCCCCFFO.........",
    "...OOCOOCCCOOOCOO.......",
    "....OOO.OOO..OOO........",
    "........................",
    "........................",
    "........................",
    "........................",
    "........................",
    "........................",
]

# Frame 7: Stress B (dramatic flat-cat pancake sploot + tipped mug + spilled coffee puddle)
SHIERO_STRESS_B = [
    "........................",
    "........................",
    "........................",
    "........................",
    "........................",
    "........................",
    "........................",
    "........................",
    "...OO......OO...........",
    "..OPPO....OPPO..........",
    "..OPFOOOOOOFPO..........",
    ".OOFFHSFSFHFFFO.........",
    ".OFFOFFFFFFFOFFO..OOOO..",
    ".OFFFOFFFFFOFFFO..OMWOO.",
    ".OOFFCCCPCCCFFFOOOMMDOO.",
    ".OFFHFFFFFFFSFFFOOMMDO..",
    ".OSFFFFFFFFFFHFFOOMMDO..",
    ".OOFFCCCCCCFFFFFOOOOO...",
    "..OOOOOOOOOOOOOOOOKKKK..",
    "................KKKKKKK.",
    "........................",
    "........................",
    "........................",
    "........................",
]

# Frame 8: Happy Purr / Pet A (closed ^ ^ eyes, rosy cheeks, floating pixel heart)
SHIERO_PURR_A = [
    ".........R.R............",
    "........RRRRR...........",
    "....OO...RRR....OO......",
    "...OPPO...R....OPPO.....",
    "...OPFOO......OOFPO.....",
    "...OFFFOOOOOOOOFFFO.....",
    "...OFHFFSFSFSFFHFFO.....",
    "..OOFFHFFSFSFFHFFFOO....",
    "..OFHFOFFFFFFFOFFFO.....",
    "..OFFOFOFFFFFOFOFFO.....",
    "..OFPFFCCCPCCCCFFPFO....",
    "..OOFFCCCCCCCCFFFFOO....",
    "...OOFFCCCCCCFFFOO......",
    ".....OOFFFFFFFOOO..OO...",
    "....OFFCCFFFCCFFO.OFO...",
    "....OSFCCFFFCCFSO.OSFO..",
    "....OFFCCCCCCFFFO..OFO..",
    "....OSFCCCCCCFSFO.OSFO..",
    "....OFFCCCCCCFFFOOFFO...",
    ".....OFCFCCFCFCFOOO.....",
    ".....OOCOOCCOOCCOO......",
    "......OOO.OO.OOOO.......",
    "........................",
    "........................",
]

# Frame 9: Happy Purr / Pet B (1px joyful bounce + double floating hearts)
SHIERO_PURR_B = [
    "........R.R.............",
    "...OO..RRRRR..OO...R.R..",
    "..OPPO..RRR..OPPO..RRR..",
    "..OPFOO..R...OOFPO..R...",
    "..OFFFOOOOOOOOFFFO......",
    "..OFHFFSFSFSFFHFFO......",
    ".OOFFHFFSFSFFHFFFOO.....",
    ".OFHFOFFFFFFFOFFFO......",
    ".OFFOFOFFFFFOFOFFO......",
    ".OFPFFCCCPCCCCFFPFO.....",
    ".OOFFCCCCCCCCFFFFOO.....",
    "..OOFFCCCCCCFFFOO..OO...",
    "....OOFFFFFFFOOO..OFO...",
    "...OFFCCFFFCCFFO.OSFO...",
    "...OSFCCFFFCCFSO.OFO....",
    "...OFFCCCCCCFFFOOSFO....",
    "...OSFCCCCCCFSFOFFO.....",
    "...OFFCCCCCCFFFOOO......",
    "....OFCFCCFCFCFO........",
    "....OOCOOCCOOCCOO.......",
    ".....OOO.OO.OOOO........",
    "........................",
    "........................",
    "........................",
]

# Frame 10: Big Cat Stretch (front paws extended low left, rump & tail curved high right)
SHIERO_STRETCH = [
    "........................",
    "........................",
    "........................",
    "........................",
    "..................OO....",
    ".................OFO....",
    "................OSFO....",
    "................OFO.....",
    "...............OSFO.....",
    "..............OOFFOO....",
    "....OO...OO..OFFFFFSO...",
    "...OPPO.OPPOOFFHFFFFO...",
    "...OPFOOOFPOFFFSFFFFO...",
    "..OOFFHSFSFFHFFFFFFFO...",
    "..OFFOOFFOOFFFFFFFFFO...",
    "..OFFFCCPCCCFFFFFFSO....",
    "..OOFFCCCCCFFFFHFFFO....",
    "...OOFFFFFFFSO..OFFO....",
    "..OOCCFFFFFFO....OFO....",
    ".OCCCCOFFFFFO....OCFO...",
    ".OOOOO.OOOOO.....OOCO...",
    "..................OO....",
    "........................",
    "........................",
]

# Frame 11: Cozy Big Yawn (squinted eyes, open pink yawn mouth, curled tail)
SHIERO_YAWN = [
    "........................",
    "........................",
    "....OO..........OO......",
    "...OPPO........OPPO.....",
    "...OPFOO......OOFPO.....",
    "...OFFFOOOOOOOOFFFO.....",
    "...OFHFFSFSFSFFHFFO.....",
    "..OOFFHFFSFSFFHFFFOO....",
    "..OFHFOFFFFFFFOFFFO.....",
    "..OFFFOOFFFFFOOFFFO.....",
    "..OOFFCCCPCCCCFFFOO.....",
    "..OOFFCCORROCCFFFOO.....",
    "...OOFFCCOOCCFFFOO......",
    ".....OOFFFFFFFOOO.......",
    "....OFFCCFFFCCFFO...OO..",
    "....OSFCCFFFCCFSO..OFO..",
    "....OFFCCCCCCFFFO.OSFO..",
    "....OSFCCCCCCFSFO.OFO...",
    "....OFFCCCCCCFFFOOSFO...",
    ".....OFCFCCFCFCFOFFO....",
    ".....OOCOOCCOOCCOOO.....",
    "......OOO.OO.OOOO.......",
    "........................",
    "........................",
]

# Frame 12: Play / Yarn Bat A (paw raised swatting a bouncy yarn ball)
SHIERO_PLAY_A = [
    "........................",
    "........................",
    "...OO........OO.........",
    "..OPPO......OPPO........",
    "..OPFOO....OOFPO........",
    "..OFFFOOOOOOFFFO........",
    "..OFHFFSFSFFHFFO........",
    ".OOFFHFFSFFHFFFOO.......",
    ".OFHFFFFFFFFFFFFO.......",
    ".OFFWEFFFFFEWFFO........",
    ".OFFOEFFFFFEOFFO........",
    ".OOFFCCCPCCCFFFOO.......",
    "..OOFFCCCCCFFFOO........",
    "....OOFFFFFFOOO.........",
    ".OOOFFCCFFCCFFOO..OOO...",
    "OFOOSFCCFFCCFFCCO.OYYO..",
    "OSFOOFFCCCCCCFOCO.OUUYO.",
    ".OO.OSFCCCCCCFOOO.OYYUO.",
    "....OFFCCCCCCFO...OUUYO.",
    ".....OFCFCCFCFO....OOO..",
    ".....OOCOOCCOO..........",
    "......OOO.OOO...........",
    "........................",
    "........................",
]

# Frame 13: Play / Pounce B (mid-hop airborne batting bouncing yarn + golden sparkle)
SHIERO_PLAY_B = [
    "..................G.....",
    "...OO........OO..GGG....",
    "..OPPO......OPPO..G.....",
    "..OPFOO....OOFPO........",
    "..OFFFOOOOOOFFFO........",
    "..OFHFFSFSFFHFFO........",
    ".OOFFHFFSFFHFFFOO.......",
    ".OFHFFFFFFFFFFFFO.......",
    ".OFFWWEFFFFEWWFFO.......",
    ".OFFWOEFFFFEOWFFO..OOO..",
    ".OOFFCCCPCCCFFFOO.OYYO..",
    "..OOFFCCCCCFFFOO..OUUYO.",
    "....OOFFFFFFOOOCCOOYYUO.",
    "..OOOFFCCFFCCFFCCOOOUYO.",
    ".OFOOSFCCFFCCFFOOO.OOO..",
    ".OSFOFFCCCCCCFO.........",
    "..OOOSFCCCCCCFO.........",
    "....OFFCCCCCCFO.........",
    ".....OOCOOCCOO..........",
    "......OOO.OOO...........",
    "........................",
    "........................",
    "........................",
    "........................",
]

# Frame 14: Groom / Lick Paw (cute paw raised to face with happy squint + sparkle)
SHIERO_GROOM = [
    "........................",
    "....................G...",
    "....OO..........OO.GGG..",
    "...OPPO........OPPO.G...",
    "...OPFOO......OOFPO.....",
    "...OFFFOOOOOOOOFFFO.....",
    "...OFHFFSFSFSFFHFFO.....",
    "..OOFFHFFSFSFFHFFFOO....",
    "..OFHFOFFFFFFFOFFFO.....",
    "..OFFOFOFFFFFOFOFFO.....",
    "..OOFFCCCPCCCCFFFOO.....",
    "...OOFFCCCOOOCFFOO......",
    ".....OOFFOCCCOOOO.......",
    "....OFFCCOCCCOFFO...OO..",
    "....OSFCCFOOOFFSO..OFO..",
    "....OFFCCCCCCFFFO.OSFO..",
    "....OSFCCCCCCFSFO.OFO...",
    "....OFFCCCCCCFFFOOSFO...",
    ".....OFCFCCFCFCFOFFO....",
    ".....OOCOOCCOOCCOOO.....",
    "......OOO.OO.OOOO.......",
    "........................",
    "........................",
    "........................",
]

# Frame 15: Treat / Fish Snack (holding a pixel fish snack with starry happy eyes)
SHIERO_TREAT = [
    "..........G.............",
    ".........GGG............",
    "....OO....G.....OO......",
    "...OPPO........OPPO.....",
    "...OPFOO......OOFPO.....",
    "...OFFFOOOOOOOOFFFO..G..",
    "...OFHFFSFSFSFFHFFO.GGG.",
    "..OOFFHFFSFSFFHFFFOO.G..",
    "..OFHFOFFFFFFFOFFFO.....",
    "..OFFOFOFFFFFOFOFFO.....",
    "..OFPFFCCCPCCCCFFPFO....",
    "...OOFFCCCCCCFFFOO......",
    ".....OOFFFFFFFOOO.......",
    "....OFFCCOOOCCFFO...OO..",
    "....OSFCOTTTCOFSO..OFO..",
    "....OFFCOTWTTOTTO.OSFO..",
    "....OSFCOTTTCOFTO.OFO...",
    "....OFFCCOOOCCFFOOSFO...",
    ".....OFCFCCFCFCFOFFO....",
    ".....OOCOOCCOOCCOOO.....",
    "......OOO.OO.OOOO.......",
    "........................",
    "........................",
    "........................",
]

# Normalize frame width check by keeping 24x24 exact row lengths
def _check_frames(frames: list[tuple[str, list[str]]]) -> list[tuple[str, list[str]]]:
    checked = []
    for label, rows in frames:
        if len(rows) != 24:
            raise ValueError(f"{label} has {len(rows)} rows, expected 24")
        fixed = [r.ljust(24, ".")[:24] for r in rows]
        checked.append((label, fixed))
    return checked


SHIERO_FRAMES = _check_frames([
    ("0: Idle", SHIERO_IDLE),
    ("1: Blink", SHIERO_BLINK),
    ("2: Loaf A", SHIERO_LOAF_A),
    ("3: Loaf zZz", SHIERO_LOAF_B),
    ("4: Music A", SHIERO_MUSIC_A),
    ("5: Music B", SHIERO_MUSIC_B),
    ("6: Stress A", SHIERO_STRESS_A),
    ("7: Stress B", SHIERO_STRESS_B),
    ("8: Purr A", SHIERO_PURR_A),
    ("9: Purr B", SHIERO_PURR_B),
    ("10: Stretch", SHIERO_STRETCH),
    ("11: Yawn", SHIERO_YAWN),
    ("12: Play A", SHIERO_PLAY_A),
    ("13: Play B", SHIERO_PLAY_B),
    ("14: Groom", SHIERO_GROOM),
    ("15: Treat", SHIERO_TREAT),
])


# ── Milestone 3: Launcher Clerk NPC (24x24 x 4 frames = 96x24) ──────────────────

NPC_PALETTE: dict[str, tuple[int, int, int, int]] = {
    "O": (26, 22, 28, 255),       # Crisp dark outline
    "H": (58, 46, 72, 255),       # Dark plum-slate hair
    "L": (94, 78, 114, 255),      # Hair highlight
    "S": (244, 206, 174, 255),    # Warm skin
    "D": (214, 166, 134, 255),    # Skin shadow / blush
    "W": (244, 246, 250, 255),    # Crisp collar / eye shine
    "V": (66, 86, 128, 255),      # Clerk vest
    "T": (224, 92, 108, 255),     # Tiny bow tie / tongue
    "G": (166, 234, 255, 255),    # Spectacles glint / sweatdrop
    "B": (62, 148, 224, 255),     # Sweatdrop rim
    "M": (132, 68, 78, 255),      # Open yawn mouth interior
}

NPC_NEUTRAL = [
    "........................",
    ".......OOOOOOOO.........",
    ".....OOHHLLHHHHOO.......",
    "....OHHLLHHHHHHHHO......",
    "....OHHHHHHHHHHHHO......",
    "...OOHHSSSSSSSSHOO......",
    "...OHHSSSSSSSSSSHO......",
    "..OOHSSOOSSSSOOSSOO.....",
    "..OSHSSOWSSSSWOSSSO.....",
    "..OOHSSSSSDDSSSSSOO.....",
    "....OSSSSSSSSSSSO.......",
    "....OSSSSOOOOSSSO.......",
    ".....OOSSSSSSSOO........",
    "......OOWWWWWOO.........",
    "...OOVVOWTTTWOVVOO......",
    "...OVVVOWWWWWOVVVO......",
    "...OVVVVVVVVVVVVVO......",
    "...OVVVVVVVVVVVVVO......",
    "...OVVVVVVVVVVVVVO......",
    "...OOOOOOOOOOOOOOO......",
    "........................",
    "........................",
    "........................",
    "........................",
]

NPC_GLASSES = [
    "........................",
    ".......OOOOOOOO.........",
    ".....OOHHLLHHHHOO.......",
    "....OHHLLHHHHHHHHO......",
    "....OHHHHHHHHHHHHO......",
    "...OOHHSSSSSSSSHOO......",
    "...OHHSSSSSSSSSSHO......",
    "..OOHOOOOOSSOOOOOHO.....",
    "..OSHOGWGGOSOGGWGGO.....",
    "..OOHOGGGGOOOGGGGGO.....",
    "....OSSSSSDDSSSSO.......",
    "....OSSSSOOOOSSSO.......",
    ".....OOSSSSSSSOO........",
    "......OOWWWWWOO.........",
    "...OOVVOWTTTWOVVOO......",
    "...OVVVOWWWWWOVVVO......",
    "...OVVVVVVVVVVVVVO......",
    "...OVVVVVVVVVVVVVO......",
    "...OVVVVVVVVVVVVVO......",
    "...OOOOOOOOOOOOOOO......",
    "........................",
    "........................",
    "........................",
    "........................",
]

NPC_NERVOUS = [
    "........................",
    ".......OOOOOOOO.........",
    ".....OOHHLLHHHHOO.......",
    "....OHHLLHHHHHHHHO..B...",
    "....OHHHHHHHHHHHHO.BGB..",
    "...OOHHSSSSSSSSHOO.BGB..",
    "...OHHSOOSSSSOOSHO..B...",
    "..OOHSOOOSSSSOOOSOO.....",
    "..OSHSOWOSSSSOWOSSO.....",
    "..OOHSOOOSSSSOOOSOO.....",
    "....OSSDSSOOSSDSSO......",
    "....OSSSOSSSSOSSSO......",
    ".....OOSSSSSSSOO........",
    "......OOWWWWWOO.........",
    "...OOVVOWTTTWOVVOO......",
    "...OVVVOWWWWWOVVVO......",
    "...OVVVVVVVVVVVVVO......",
    "...OVVVVVVVVVVVVVO......",
    "...OVVVVVVVVVVVVVO......",
    "...OOOOOOOOOOOOOOO......",
    "........................",
    "........................",
    "........................",
    "........................",
]

NPC_YAWNING = [
    "........................",
    "........................",
    ".......OOOOOOOO.........",
    ".....OOHHLLHHHHOO.......",
    "....OHHLLHHHHHHHHO......",
    "....OHHHHHHHHHHHHO......",
    "...OOHHSSSSSSSSHOO......",
    "...OHHSSSSSSSSSSHO......",
    "..OOHSOOSSSSSSOOSOO.....",
    "..OSHSSSSSSSSSSSSSO.....",
    "....OSSSDDDDDSSSO.......",
    "....OSSSOOOOOSSSO.......",
    "....OSSSOMMMOSSSO.......",
    ".....OOSOMTMOSSOO.......",
    "......OOWWWWWOO.........",
    "...OOVVOWTTTWOVVOO......",
    "...OVVVOWWWWWOVVVO......",
    "...OVVVVVVVVVVVVVO......",
    "...OVVVVVVVVVVVVVO......",
    "...OOOOOOOOOOOOOOO......",
    "........................",
    "........................",
    "........................",
    "........................",
]

NPC_FRAMES = _check_frames([
    ("0: Neutral", NPC_NEUTRAL),
    ("1: Glasses", NPC_GLASSES),
    ("2: Nervous", NPC_NERVOUS),
    ("3: Yawning", NPC_YAWNING),
])


# ── Milestone 4: 9-Slice Pixel Border (24x24, 8px border slices) ────────────────

def build_pixel_border() -> Image.Image:
    """Build a crisp 24x24 RGBA 9-slice stepped pixel border template in white/gray for tinting."""
    img = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    px = img.load()
    hi = (255, 255, 255, 255)
    lo = (172, 172, 172, 255)

    for y in range(24):
        for x in range(24):
            dx = min(x, 23 - x)
            dy = min(y, 23 - y)
            # Stepped pixel chamfered corners:
            # (0,0), (1,0), (0,1) transparent -> crisp notch
            if dx + dy <= 1:
                continue
            # Outer stepped ring (2px crisp edge with 1px stepped corner bevel)
            if dx == 0 or dy == 0:
                px[x, y] = hi
            elif dx == 1 or dy == 1:
                px[x, y] = hi if (dx == 1 and dy == 1) else lo
            elif dx == 2 and dy == 2:
                # Tiny inner pixel corner tick for classic RPG window framing
                px[x, y] = hi
    return img


# ── Subtle retro 8-bit WAV SFX generator ────────────────────────────────────────

def write_wav(path: Path, samples: list[float], sample_rate: int = 22050) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sample_rate)
        frames = bytearray()
        for s in samples:
            clamped = max(-0.95, min(0.95, s))
            frames.extend(struct.pack("<h", int(clamped * 32767)))
        wf.writeframes(bytes(frames))


def generate_sfx() -> None:
    sr = 22050
    # 1) Shiero chirp: gentle two-note warm triangle/soft-square meow-chirp (~115ms)
    chirp: list[float] = []
    notes = [(660.0, 0.055), (880.0, 0.065)]
    for freq, dur in notes:
        n = int(sr * dur)
        for i in range(n):
            t = i / sr
            env = math.sin(math.pi * (i / n)) ** 0.7
            # Softened square + fundamental triangle for warm non-harsh pixel blip
            tri = 2.0 * abs(2.0 * ((t * freq) % 1.0) - 1.0) - 1.0
            sq = 1.0 if math.sin(2.0 * math.pi * freq * t) >= 0 else -1.0
            chirp.append(0.16 * env * (0.7 * tri + 0.3 * sq))
    write_wav(SFX_DIR / "shiero_chirp.wav", chirp, sr)

    # 2) Boss Arena chime: crisp 3-note ascending retro HUD arpeggio (~220ms)
    chime: list[float] = []
    arpeggio = [(523.25, 0.065), (659.25, 0.065), (783.99, 0.095)]
    for freq, dur in arpeggio:
        n = int(sr * dur)
        for i in range(n):
            t = i / sr
            env = min(1.0, i / (sr * 0.006)) * ((1.0 - i / n) ** 0.6)
            sq = 1.0 if math.sin(2.0 * math.pi * freq * t) >= 0 else -1.0
            tri = 2.0 * abs(2.0 * ((t * freq * 0.5) % 1.0) - 1.0) - 1.0
            chime.append(0.17 * env * (0.65 * sq + 0.35 * tri))
    write_wav(SFX_DIR / "arena_chime.wav", chime, sr)


# ── Sprite sheet & 8x contact sheet preview builders ────────────────────────────

def build_sprite_sheet(frames: list[tuple[str, list[str]]], palette: dict[str, tuple[int, int, int, int]]) -> Image.Image:
    sheet = Image.new("RGBA", (24 * len(frames), 24), (0, 0, 0, 0))
    for idx, (_, rows) in enumerate(frames):
        tile = render_grid(rows, palette)
        sheet.paste(tile, (idx * 24, 0))
    return sheet


def _draw_checkerboard(w: int, h: int, cell: int = 16) -> Image.Image:
    bg = Image.new("RGBA", (w, h), (26, 29, 38, 255))
    draw = ImageDraw.Draw(bg)
    c1 = (28, 31, 40, 255)
    c2 = (38, 42, 54, 255)
    for y in range(0, h, cell):
        for x in range(0, w, cell):
            col = c1 if ((x // cell + y // cell) % 2 == 0) else c2
            draw.rectangle([x, y, x + cell - 1, y + cell - 1], fill=col)
    return bg


def make_contact_sheet(
    sheet: Image.Image,
    labels: list[str],
    out_path: Path,
    cols: int = 4,
    zoom: int = 8,
) -> None:
    count = len(labels)
    rows = math.ceil(count / cols)
    tile_sz = 24 * zoom
    pad = 16
    label_h = 26
    canvas_w = pad + cols * (tile_sz + pad)
    canvas_h = pad + rows * (tile_sz + label_h + pad)
    canvas = _draw_checkerboard(canvas_w, canvas_h)
    draw = ImageDraw.Draw(canvas)
    font = ImageFont.load_default()

    for idx, label in enumerate(labels):
        r = idx // cols
        c = idx % cols
        x0 = pad + c * (tile_sz + pad)
        y0 = pad + r * (tile_sz + label_h + pad)
        draw.rectangle([x0, y0, x0 + tile_sz - 1, y0 + label_h - 4], fill=(18, 20, 26, 235), outline=(92, 102, 128, 255))
        draw.text((x0 + 6, y0 + 5), label, fill=(238, 242, 250, 255), font=font)
        frame = sheet.crop((idx * 24, 0, (idx + 1) * 24, 24))
        zoomed = frame.resize((tile_sz, tile_sz), Image.Resampling.NEAREST)
        draw.rectangle([x0 - 1, y0 + label_h - 1, x0 + tile_sz, y0 + label_h + tile_sz], outline=(80, 90, 114, 255))
        canvas.paste(zoomed, (x0, y0 + label_h), zoomed)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_path)


def make_border_preview(border_img: Image.Image, out_path: Path, zoom: int = 8) -> None:
    tile_sz = 24 * zoom
    pad = 16
    label_h = 26
    panel_w = 240
    panel_h = tile_sz
    canvas_w = pad * 3 + tile_sz + panel_w
    canvas_h = pad * 2 + label_h + tile_sz
    canvas = _draw_checkerboard(canvas_w, canvas_h)
    draw = ImageDraw.Draw(canvas)
    font = ImageFont.load_default()

    # Left: 8x nearest-neighbor zoomed 24x24 border + slice lines at 8px and 16px
    x0, y0 = pad, pad
    draw.rectangle([x0, y0, x0 + tile_sz - 1, y0 + label_h - 4], fill=(18, 20, 26, 235), outline=(92, 102, 128, 255))
    draw.text((x0 + 6, y0 + 5), "24x24 9-slice (8x)", fill=(238, 242, 250, 255), font=font)
    zoomed = border_img.resize((tile_sz, tile_sz), Image.Resampling.NEAREST)
    canvas.paste(zoomed, (x0, y0 + label_h), zoomed)
    for g in (8 * zoom, 16 * zoom):
        draw.line([(x0 + g, y0 + label_h), (x0 + g, y0 + label_h + tile_sz - 1)], fill=(255, 110, 110, 180), width=1)
        draw.line([(x0, y0 + label_h + g), (x0 + tile_sz - 1, y0 + label_h + g)], fill=(255, 110, 110, 180), width=1)

    # Right: Simulated stretched 9-slice frame tinted accent cyan (#7AD7F0)
    x1 = pad * 2 + tile_sz
    draw.rectangle([x1, y0, x1 + panel_w - 1, y0 + label_h - 4], fill=(18, 20, 26, 235), outline=(92, 102, 128, 255))
    draw.text((x1 + 6, y0 + 5), "Tinted 9-slice stretch", fill=(238, 242, 250, 255), font=font)
    panel = Image.new("RGBA", (panel_w, panel_h), (24, 26, 34, 255))
    # Tint border_img
    tinted = border_img.copy()
    tpx = tinted.load()
    accent = (122, 215, 240)
    for py in range(24):
        for px_i in range(24):
            r, _, _, a = tpx[px_i, py]
            if a > 0:
                lum = r / 255.0
                tpx[px_i, py] = (int(accent[0] * lum), int(accent[1] * lum), int(accent[2] * lum), a)
    # 9-slice paste (8px corners, stretched edges)
    corners = [
        ((0, 0, 8, 8), (0, 0)),
        ((16, 0, 24, 8), (panel_w - 8, 0)),
        ((0, 16, 8, 24), (0, panel_h - 8)),
        ((16, 16, 24, 24), (panel_w - 8, panel_h - 8)),
    ]
    for box, dst in corners:
        part = tinted.crop(box)
        panel.paste(part, dst, part)
    top_edge = tinted.crop((8, 0, 16, 8)).resize((panel_w - 16, 8), Image.Resampling.NEAREST)
    bot_edge = tinted.crop((8, 16, 16, 24)).resize((panel_w - 16, 8), Image.Resampling.NEAREST)
    left_edge = tinted.crop((0, 8, 8, 16)).resize((8, panel_h - 16), Image.Resampling.NEAREST)
    right_edge = tinted.crop((16, 8, 24, 16)).resize((8, panel_h - 16), Image.Resampling.NEAREST)
    panel.paste(top_edge, (8, 0), top_edge)
    panel.paste(bot_edge, (8, panel_h - 8), bot_edge)
    panel.paste(left_edge, (0, 8), left_edge)
    panel.paste(right_edge, (panel_w - 8, 8), right_edge)
    canvas.paste(panel, (x1, y0 + label_h), panel)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_path)


def generate_all() -> None:
    ASSETS_DIR.mkdir(parents=True, exist_ok=True)
    shiero = build_sprite_sheet(SHIERO_FRAMES, SHIERO_PALETTE)
    shiero.save(ASSETS_DIR / "shiero.png")

    kuro = build_sprite_sheet(SHIERO_FRAMES, KURO_PALETTE)
    kuro.save(ASSETS_DIR / "kuro.png")

    npc = build_sprite_sheet(NPC_FRAMES, NPC_PALETTE)
    npc.save(ASSETS_DIR / "launcher_npc.png")

    border = build_pixel_border()
    border.save(ASSETS_DIR / "pixel_border.png")

    generate_sfx()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--preview", choices=["shiero", "kuro", "npc", "border"], help="Render 8x nearest-neighbor contact sheet")
    parser.add_argument("--out", default="/tmp/veyra_sprite_preview.png", help="Preview PNG output path")
    args = parser.parse_args()

    generate_all()

    if args.preview == "shiero":
        sheet = Image.open(ASSETS_DIR / "shiero.png")
        make_contact_sheet(sheet, [label for label, _ in SHIERO_FRAMES], Path(args.out), cols=4, zoom=8)
    elif args.preview == "kuro":
        sheet = Image.open(ASSETS_DIR / "kuro.png")
        make_contact_sheet(sheet, [label for label, _ in SHIERO_FRAMES], Path(args.out), cols=4, zoom=8)
    elif args.preview == "npc":
        sheet = Image.open(ASSETS_DIR / "launcher_npc.png")
        make_contact_sheet(sheet, [label for label, _ in NPC_FRAMES], Path(args.out), cols=4, zoom=8)
    elif args.preview == "border":
        border = Image.open(ASSETS_DIR / "pixel_border.png")
        make_border_preview(border, Path(args.out), zoom=8)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
