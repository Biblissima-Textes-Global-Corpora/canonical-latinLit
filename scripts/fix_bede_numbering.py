"""Bede, Historia ecclesiastica (stoa0054.stoa006): number chapters by the *bracketed* numbers.

The source heads read `XIV [XVI]. Ut Uecta insula ...`: the number in brackets is the traditional chapter
number and the other one the manuscript's. Upstream took the first, so book 4 had two chapters 14 and 15 and
every later chapter was two too low. `n` is rewritten from the bracketed number; chapters headed `[CAP. XIV.`
(numbers the editor supplies in brackets) already carry it. Idempotent.
"""
import re
import sys
from pathlib import Path

F = Path(__file__).resolve().parent.parent / "data/stoa0054/stoa006/stoa0054.stoa006.perseus-lat1.xml"
ROMAN = {"I": 1, "V": 5, "X": 10, "L": 50, "C": 100}


def roman(s):
    n = 0
    for a, b in zip(s, s[1:] + " "):
        n += -ROMAN[a] if ROMAN.get(b, 0) > ROMAN[a] else ROMAN[a]
    return n


def main():
    text = F.read_text(encoding="utf-8")
    pat = re.compile(r'(<div type="textpart" subtype="chapter" n=")([^"]*)(">\s*<head[^>]*>\s*)([IVXL]+)\.?\s*\[([IVXL]+)\]')
    changed = []

    def fix(m):
        new = str(roman(m.group(5)))
        if new != m.group(2):
            changed.append((m.group(2), new))
        return m.group(1) + new + m.group(3) + m.group(4) + " [" + m.group(5) + "]"

    out = pat.sub(fix, text)
    F.write_text(out, encoding="utf-8")
    print(f"{len(changed)} chapters renumbered", changed[:3], "...")


if __name__ == "__main__":
    sys.exit(main())
