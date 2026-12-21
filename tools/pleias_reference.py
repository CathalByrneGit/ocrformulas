"""Regenerate comparison data using a trusted local PleIAs/Pleias-OCR checkout.
Run from the package root. The checkout must match the macrox revision
c156e83be3c54dd39a61e2645a4c7bdc9a6da2c3. Only used for development.
"""
import argparse
import hashlib
import json
from pathlib import Path
import sys
import cv2

parser = argparse.ArgumentParser()
parser.add_argument("snapshot", type=Path)
parser.add_argument("output", type=Path)
args = parser.parse_args()
catalogue = Path("../ocr-formulas")
fixtures = catalogue / "fixtures"
args.output.mkdir(parents=True, exist_ok=True)
lock = json.loads((catalogue / "reference/pleias.json").read_text())
for path, digest in lock["sha256"].items():
    if hashlib.sha256((args.snapshot / path).read_bytes()).hexdigest() != digest:
        raise ValueError(f"Wrong snapshot file: {path}")

sys.path.insert(0, str(args.snapshot.resolve()))
from pleias_ocr import PleiasOCR
from pleias_ocr.rec import _hw_prep

def write(name, data):
    (args.output / (name + ".json")).write_text(json.dumps(data, indent=2) + "\n")

engine = PleiasOCR(args.snapshot / "onnx", threads=2, device="cpu")
for path in [fixtures / "line.png", *sorted((fixtures / "invoices").glob("*.png"))]:
    result = engine.predict_file(str(path))
    write(path.stem, dict(markdown=result["markdown"],elements=result["json"]["elements"]))
math = cv2.imread(str(fixtures / "pleias/math.png"), 0)
text, confidence = engine.math_reader.read_crops([math])[0]
write("math", dict(text=text,confidence=confidence))
hw = _hw_prep(cv2.imread(str(fixtures / "line.png"), 0))
cv2.imwrite(str(args.output / "hw.png"), hw)
text, confidence = engine.recognizer._hw_read([hw])[0][0]
write("hw", dict(text=text,confidence=confidence))
page = cv2.imread(str(fixtures / "invoices/invoice.png"), 0)
boxes, _ = engine.linenet.detect_and_crop(page)
write("linenet",dict(boxes=boxes))
