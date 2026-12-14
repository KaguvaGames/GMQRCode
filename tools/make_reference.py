"""Writes the answers the autotest compares with: codes made by two encoders that have nothing to do with GMQRCode, segno and
Nayuki's qrcodegen, module by module. Run it only to change the test:

    pip install segno qrcodegen
    python tools/make_reference.py

Output: source/GMQRCode_gml/datafiles/qrcode_reference.txt, one JSON object per line."""
import base64, json, os, random, string
import segno, segno.consts, segno.encoder
import qrcodegen as ng

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "source", "GMQRCode_gml", "datafiles", "qrcode_reference.txt")
rnd = random.Random(20261211)
ALNUM = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ $%*+-./:"
KANJI = "日本語漢字東京大阪仮面騎士剣道忍者桜花火山川海空風雷電光闇勇者魔法冒険世界地図鍵扉城塔竜王妃姫神殿森林湖島ひらがなカタカナ"
LEVELS = "LMQH"
lines = []


# segno 1.6.6 adds eight bits too many when the data already ends with a whole codeword. Readers don't mind, but ISO/IEC 18004 7.4.10
# only fills up to the next codeword, and qrcodegen agrees. Fixed here; by_segno then compares every normal code with qrcodegen
def write_padding_bits(buff, version, length):
    if version not in (segno.consts.VERSION_M1, segno.consts.VERSION_M3): buff.extend([0] * (-length % 8))


segno.encoder.write_padding_bits = write_padding_bits
agreed = 0


def pack(rows):
    bits = "".join("1" if v else "0" for row in rows for v in row)
    bits += "0" * (-len(bits) % 8)
    return base64.b64encode(bytes(int(bits[i:i + 8], 2) for i in range(0, len(bits), 8))).decode()


def case(kind, name, options, rows, **more):
    size = len(rows)
    lines.append(json.dumps(dict(kind=kind, name=name, options=options, size=size, modules=pack(rows), **more), ensure_ascii=False, separators=(",", ":")))


def make(mode, n):
    if mode == "numeric": return "".join(rnd.choice(string.digits) for _ in range(n))
    if mode == "alphanumeric": return "A" + "".join(rnd.choice(ALNUM) for _ in range(n - 1)) if n else ""
    if mode == "byte": return "".join(rnd.choice(string.ascii_lowercase + "?&=_#é¿ñß") if i else "a" for i in range(n))
    return "".join(rnd.choice(KANJI) for _ in range(n))


def capacity(version, level, mode):
    bits = segno.consts.SYMBOL_CAPACITY[version][level] - 4
    c = 0 if version < 10 else 1 if version < 27 else 2
    if mode == "numeric": return (bits - (10, 12, 14)[c]) * 3 // 10
    if mode == "alphanumeric": return (bits - (9, 11, 13)[c]) * 2 // 11
    if mode == "kanji": return (bits - (8, 10, 12)[c]) // 13
    return (bits - (8, 16, 16)[c]) // 8


modes = ["numeric", "alphanumeric", "byte", "kanji"]
M = ng.QrSegment.Mode
ECC = [ng.QrCode.Ecc.LOW, ng.QrCode.Ecc.MEDIUM, ng.QrCode.Ecc.QUARTILE, ng.QrCode.Ecc.HIGH]


def ng_segment(mode, text):
    if mode == 0: return ng.QrSegment.make_numeric(text)
    if mode == 1: return ng.QrSegment.make_alphanumeric(text)
    if mode == 2: return ng.QrSegment.make_bytes(text.encode("utf-8"))
    if mode == 4: return ng.QrSegment.make_eci(text)
    bits = []
    for ch in text:
        hi, lo = ch.encode("shift_jis")
        v = (hi * 256 + lo) - (0x8140 if hi < 0xA0 else 0xC140)
        v = (v >> 8) * 0xC0 + (v & 0xFF)
        bits += [(v >> i) & 1 for i in range(12, -1, -1)]
    return ng.QrSegment(M.KANJI, len(text), bits)


def by_segno(kind, name, text, mode, version, level, mask=None, micro=False, **more):
    q = segno.make(text, error=level, version=version, mode=mode, mask=mask, micro=micro, boost_error=False,
                   encoding="utf-8" if mode == "byte" else None, eci=False)
    o = dict(level=-1 if level is None else LEVELS.index(level), boost_level=False, mask=-1 if mask is None else mask, micro=2 if micro else 0)
    if not micro: o.update(version_min=version, version_max=version)
    if not micro:
        global agreed
        c = ng.QrCode.encode_segments([ng_segment(modes.index(mode), text)], ECC[o["level"]], version, version, q.mask, False)
        assert [[int(c.get_module(x, y)) for x in range(c.get_size())] for y in range(c.get_size())] == [list(map(int, row)) for row in q.matrix], name
        agreed += 1
    case(kind, name, o, q.matrix, text=text, mask=q.mask, version=int(str(q.version).replace("M", "")), **more)


# Every version at every level, filled from half to the last bit, in every mode, with the mask the encoder picks itself
for version in range(1, 41):
    for li, level in enumerate(LEVELS):
        mode = modes[(version + li) % 4]
        most = capacity(version, getattr(segno.consts, "ERROR_LEVEL_" + level), mode)
        n = most if version % 3 == 0 else rnd.randint(max(1, most // 2), most)
        text = make(mode, n)
        while len(text.encode("utf-8")) > most and mode == "byte": text = text[:-1]
        by_segno("code", f"{version}-{level} {mode}", text, mode, version, level)
# Every mask by force
for version in (1, 2, 6, 7, 14, 21, 32, 40):
    for mask in range(8):
        text = make("byte", 12 * version)
        by_segno("code", f"{version}-L mask {mask}", text, "byte", version, "L", mask=mask)
# Short and empty texts
by_segno("code", "one digit", "7", "numeric", 1, "H")
by_segno("code", "one letter", "x", "byte", 1, "M")
by_segno("code", "emoji", "🎮🕹️ ok", "byte", 2, "M")

# Micro QR: every version, level, mode and mask. Lengths chosen so that no smaller one fits
micro = {"M1": [(None, "numeric", 5), (None, "numeric", 1)],
         "M2": [("L", "numeric", 10), ("M", "numeric", 8), ("L", "alphanumeric", 6), ("M", "alphanumeric", 5), ("L", "alphanumeric", 1)],
         "M3": [("L", "numeric", 23), ("M", "numeric", 18), ("L", "alphanumeric", 14), ("M", "alphanumeric", 11), ("L", "byte", 9), ("M", "byte", 7), ("L", "kanji", 6), ("M", "kanji", 4)],
         "M4": [("L", "numeric", 35), ("M", "numeric", 30), ("Q", "numeric", 21), ("L", "alphanumeric", 21), ("M", "alphanumeric", 18), ("Q", "alphanumeric", 13),
                ("L", "byte", 15), ("M", "byte", 13), ("Q", "byte", 9), ("L", "kanji", 9), ("M", "kanji", 8), ("Q", "kanji", 5)]}
for version, list_ in micro.items():
    for level, mode, n in list_:
        for mask in (None, 0, 1, 2, 3):
            text = "".join(rnd.choice(string.ascii_lowercase) for _ in range(n)) if mode == "byte" else make(mode, n)
            by_segno("code", f"{version}-{level} {mode} mask {mask}", text, mode, version, level, mask=mask, micro=True)

# Mixed modes, ECI and raw bytes, against qrcodegen (with a fixed mask: it scores masks in its own way)
for i in range(60):
    version = rnd.choice([3, 5, 9, 10, 15, 26, 27, 33])
    segments = [[4, rnd.choice([3, 20, 26, 200, 20000])]] if i % 4 == 0 else []
    for _ in range(rnd.randint(1, 5)):
        mode = rnd.randint(0, 3)
        segments.append([mode, make(modes[mode], rnd.randint(1, 12))])
    level, mask, boost = rnd.randint(0, 3), rnd.randint(0, 7), i % 2 == 0
    q = ng.QrCode.encode_segments([ng_segment(*s) for s in segments], ECC[level], version, 40, mask, boost)
    case("segments", f"segments {i}", dict(level=level, boost_level=boost, mask=mask, version_min=version, version_max=40, micro=0),
         [[q.get_module(x, y) for x in range(q.get_size())] for y in range(q.get_size())], segments=segments, mask=mask, version=q.get_version())
for i in range(12):
    data = bytes(rnd.randrange(256) for _ in range(rnd.choice([1, 17, 100, 255, 256, 900])))
    mask = i % 8
    q = ng.QrCode.encode_segments([ng.QrSegment.make_bytes(data)], ECC[i % 4], 1, 40, mask, True)
    case("bytes", f"{len(data)} bytes", dict(level=i % 4, boost_level=True, mask=mask, micro=0),
         [[q.get_module(x, y) for x in range(q.get_size())] for y in range(q.get_size())], bytes=list(data), mask=mask, version=q.get_version())

# Structured Append, against segno (it needs one mode and equal pieces to cut where we cut)
for text, count, level in ((make("numeric", 1200), 4, "L"), (make("alphanumeric", 640), 16, "M"), ("".join(rnd.choice(string.ascii_lowercase) for _ in range(300)), 2, "Q"), (make("kanji", 300), 3, "H")):
    for i, q in enumerate(segno.make_sequence(text, error=level, symbol_count=count, boost_error=False)):
        case("split", f"split {count} {level}", dict(level=LEVELS.index(level), boost_level=False, micro=0), q.matrix, text=text, count=count, index=i, mask=q.mask, version=q.version)


# The fewest bits a text can take, found by trying every way to cut it
def best_bits(text, widths, mode_bits):
    n = len(text)
    best = [0] + [10 ** 9] * n
    for j in range(1, n + 1):
        for i in range(j):
            part = text[i:j]
            k = len(part)
            options = []
            if widths[0] and all(c in string.digits for c in part): options.append(mode_bits + widths[0] + k // 3 * 10 + (0, 4, 7)[k % 3])
            if widths[1] and all(c in ALNUM for c in part): options.append(mode_bits + widths[1] + k // 2 * 11 + k % 2 * 6)
            if widths[2]: options.append(mode_bits + widths[2] + 8 * len(part.encode("utf-8")))
            if widths[3] and all(c in KANJI for c in part): options.append(mode_bits + widths[3] + 13 * k)
            if options: best[j] = min(best[j], best[i] + min(options))
    return best[n]


CLASSES = {1: (10, 9, 8, 8), 10: (12, 11, 16, 10), 27: (14, 13, 16, 12)}
for i in range(150):
    text = ""
    for _ in range(rnd.randint(1, 7)):
        kind = rnd.choice([string.digits, string.digits, ALNUM, string.ascii_lowercase, KANJI if i % 3 == 0 else ALNUM])
        text += "".join(rnd.choice(kind) for _ in range(rnd.randint(1, 14)))
    version = rnd.choice([1, 10, 27])
    lines.append(json.dumps(dict(kind="best", name=f"best {i}", text=text, version=version, bits=best_bits(text, CLASSES[version], 4)), ensure_ascii=False, separators=(",", ":")))
for i in range(60):
    text = "".join(rnd.choice(string.digits if rnd.random() < .6 else ALNUM) for _ in range(rnd.randint(2, 9)))
    version = rnd.choice([2, 3, 4])
    w = {2: (4, 3, 0, 0), 3: (5, 4, 4, 3), 4: (6, 5, 5, 4)}[version]
    lines.append(json.dumps(dict(kind="best_micro", name=f"best micro {i}", text=text, version=version, bits=best_bits(text, w, version - 1)), ensure_ascii=False, separators=(",", ":")))

# Capacity of every version and level, in characters
table = []
for version in range(1, 41):
    for level in LEVELS:
        table.append([version, LEVELS.index(level)] + [capacity(version, getattr(segno.consts, "ERROR_LEVEL_" + level), m) for m in modes])
lines.append(json.dumps(dict(kind="capacity", name="capacities", table=table), separators=(",", ":")))

with open(OUT, "w", encoding="utf-8", newline="\n") as f: f.write("\n".join(lines) + "\n")
print(agreed, "codes are the same from both encoders")
print(len(lines), "cases,", os.path.getsize(OUT) // 1024, "KB")
