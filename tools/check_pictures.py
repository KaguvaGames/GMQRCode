"""Reads the pictures the autotest saved, with two decoders that share nothing with GMQRCode: zxing-cpp and OpenCV.

    pip install zxing-cpp opencv-python-headless numpy
    python tools/check_pictures.py <folder with gmqrcode_autotest_pictures.txt>

zxing-cpp has to read every picture. OpenCV reads no Micro QR, Structured Append or raw bytes, and it is weaker with odd shapes, so what it
makes of the rest is only counted."""
import base64, json, os, sys
import cv2, numpy as np, zxingcpp

folder = sys.argv[1]
lines = [json.loads(l) for l in open(os.path.join(folder, "gmqrcode_autotest_pictures.txt"), encoding="utf-8-sig") if l.strip()]
good = bad = cv_good = cv_bad = 0
pieces, notes, cv_missed = {}, [], []


def load(p):
    path = os.path.join(folder, p["file"])
    w, h = int(p["width"]), int(p["height"])
    if path.endswith(".b64"):
        data = np.frombuffer(base64.b64decode(open(path, encoding="ascii").read()), np.uint8).reshape(h, w, 4)
        return cv2.cvtColor(data, cv2.COLOR_RGBA2BGR)
    return cv2.imread(path, cv2.IMREAD_COLOR)


def opencv(picture):
    try: return cv2.QRCodeDetector().detectAndDecode(picture)[0]
    except (cv2.error, UnicodeDecodeError): return ""


def report(name, ok, detail=""):
    global good, bad
    if ok: good += 1
    else:
        bad += 1
        print("FAIL", name, detail)


for p in lines:
    picture = load(p)
    found = zxingcpp.read_barcodes(picture, formats=zxingcpp.BarcodeFormat.MicroQRCode if p.get("micro") else zxingcpp.BarcodeFormat.QRCode, try_downscale=True)
    if "texts" in p:
        got = sorted(r.text for r in found)
        report(p["name"], got == sorted(p["texts"]), f"{len(got)} of {len(p['texts'])}: {got}")
        continue
    r = found[0] if len(found) == 1 else None
    if "whole" in p:
        if r is None: report(p["name"], False, "not read"); continue
        report(p["name"], True)
        pieces.setdefault(p["whole"], {})[p["index"]] = r.text
        continue
    if "bytes" in p:
        report(p["name"], r is not None and r.bytes == base64.b64decode(p["bytes"]), "other bytes" if r else "not read")
        continue
    ok = r is not None and r.text == p["text"]
    if p.get("optional"):
        notes.append(f"{p['name']}: zxing-cpp {'reads it' if ok else 'does not'}, OpenCV {'reads it' if opencv(picture) == p['text'] else 'does not'}")
        continue
    report(p["name"], ok, (("reads " + repr(r.text[:80])) if r else "not read") + (f", damage {p['damage']:.2f}" if "damage" in p else ""))
    if not p.get("micro"):
        if opencv(picture) == p["text"]: cv_good += 1
        else:
            cv_bad += 1
            cv_missed.append(p["name"])
for whole, parts in pieces.items():
    # zxing-cpp's Python module does not give the place in the sequence. The autotest compares those bits with segno's
    report("split joined", "".join(parts[i] for i in sorted(parts)) == whole, f"{len(parts)} pieces")
for n in notes: print("note", n)
if cv_missed: print("OpenCV missed:", ", ".join(cv_missed))
print(f"pictures pass={good} fail={bad}; OpenCV reads {cv_good} of {cv_good + cv_bad}")
sys.exit(1 if bad else 0)
