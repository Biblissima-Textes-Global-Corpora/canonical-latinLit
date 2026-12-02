"""Convert the remaining Perseus TEI P4 (`<TEI.2>`, DOCTYPE + PersProse DTD) files to TEI P5 / EpiDoc.

Follows the shape of the files Perseus already migrated (e.g. phi0959.phi006.perseus-lat2):
    <TEI xmlns="http://www.tei-c.org/ns/1.0"> ... <body xml:base="urn:cts:..">
      <div type="edition" xml:lang="lat"><div type="textpart" subtype="book" n="1"> ...

What it does
  * drops the DOCTYPE and replaces the named entities (&mdash; ...) by characters
  * TEI.2 -> TEI in the TEI namespace, with the EpiDoc xml-model PI
  * div1/div2/div3 @type -> nested div[@type=textpart][@subtype=@type], wrapped in div[@type=edition]
  * P4-only attributes: id -> xml:id, lang -> xml:lang, language/@id -> @ident, date/@value -> @when,
    date/@certainty -> @cert; note/@anchored, teiHeader/@type|@status dropped
  * drops the P4 `<refsDecl doctype="TEI.2"><state/></refsDecl>` and rewrites every citeStructure/@match
    so that div1/div2/div3[@type=..] points at the new div[@subtype=..] (nothing else in the tree changes)

    python scripts/p4_to_p5.py data/phi2003/phi001/phi2003.phi001.perseus-lat1.xml ...
    python scripts/p4_to_p5.py data            # every <TEI.2> file below data
"""
import html.entities
import re
import sys
from pathlib import Path

from lxml import etree

TEI = "http://www.tei-c.org/ns/1.0"
XML = "http://www.w3.org/XML/1998/namespace"
KEEP = {"amp", "lt", "gt", "quot", "apos"}
TRANSLATION = re.compile(r"-(?!lat|grc)[a-z]{3}\d")  # translations are out of scope, left as upstream has them
DOCTYPE = re.compile(r"<!DOCTYPE\b.*?\]>\s*", re.S)
ENTITY = re.compile(r"&([A-Za-z][A-Za-z0-9]*);")
ATTR_RENAME = {"id": f"{{{XML}}}id", "lang": f"{{{XML}}}lang"}
DIVN = re.compile(r"^div[1-9]$")
XML_MODEL = ('<?xml-model href="https://epidoc.stoa.org/schema/latest/tei-epidoc.rng" '
             'schematypens="http://relaxng.org/ns/structure/1.0"?>')


def entity(m):
    name = m.group(1)
    if name in KEEP:
        return m.group(0)
    cp = html.entities.name2codepoint.get(name)
    if cp is None:
        raise ValueError(f"unknown entity &{name};")
    return chr(cp)


def retype_match(match):
    """citeStructure/@match: div1[@type='x'] -> div[@subtype='x'] (+ the edition wrapper at the top)."""
    def fix(step):
        if re.search(r"\bdiv[1-9]\b", step):
            step = re.sub(r"@type\b", "@subtype", step)
            step = re.sub(r"\bdiv[1-9]\b", "div", step)
        return step
    out = fix(match)
    out = re.sub(r"^(/TEI/text/body)/div\b", r"\1/div/div", out)
    return out


def convert_tree(root):
    # 1. namespace + names
    for el in root.iter():
        if not isinstance(el.tag, str):
            continue
        local = etree.QName(el).localname
        el.tag = f"{{{TEI}}}{'TEI' if local == 'TEI.2' else local}"
    # 2. attributes
    for el in root.iter(f"{{{TEI}}}*"):
        local = etree.QName(el).localname
        for old, new in ATTR_RENAME.items():
            if old in el.attrib:
                if local == "language" and old == "id":
                    continue
                el.set(new, el.attrib.pop(old))
        if local == "language" and "id" in el.attrib:
            el.set("ident", el.attrib.pop("id"))
        if local == "date":
            if "value" in el.attrib:
                el.set("when", el.attrib.pop("value"))
            if "certainty" in el.attrib:
                el.set("cert", el.attrib.pop("certainty"))
        if local == "note":
            el.attrib.pop("anchored", None)
        if local == "teiHeader":
            el.attrib.pop("type", None)
            el.attrib.pop("status", None)
        if local == "refsDecl" and el.get("doctype") is not None:
            el.getparent().remove(el)  # P4 <state> declarations; citeStructure supersedes them
    for el in root.iter(f"{{{TEI}}}state"):
        el.tag = f"{{{TEI}}}refState"
    # embedded texts (letters quoted inside a chapter) are floatingText in P5
    outer = root.find(f"{{{TEI}}}text")
    for el in outer.iter(f"{{{TEI}}}text"):
        if el is not outer:
            el.tag = f"{{{TEI}}}floatingText"
    for cs in root.iter(f"{{{TEI}}}citeStructure"):
        cs.set("match", retype_match(cs.get("match", "")))
    # 3. body: divN -> div textpart, wrapped in an edition div
    body = root.find(f".//{{{TEI}}}text/{{{TEI}}}body")
    for el in body.iter(f"{{{TEI}}}*"):
        if DIVN.match(etree.QName(el).localname):
            el.tag = f"{{{TEI}}}div"
            sub = el.attrib.pop("type", None)
            for a in ("org", "sample", "part"):
                el.attrib.pop(a, None)
            new = {}
            new["type"] = "textpart"
            if sub:
                new["subtype"] = sub
            n = el.attrib.pop("n", None)
            if n is not None:
                new["n"] = n
            rest = dict(el.attrib)
            el.attrib.clear()
            for k, v in {**new, **rest}.items():
                el.set(k, v)
    lang = root.find(f".//{{{TEI}}}text").get(f"{{{XML}}}lang", "lat")
    wrapper = etree.Element(f"{{{TEI}}}div", type="edition")
    wrapper.set(f"{{{XML}}}lang", lang)
    wrapper.text = body.text
    body.text = "\n"
    for child in list(body):
        wrapper.append(child)
    wrapper.tail = "\n"
    body.append(wrapper)
    return root


def convert_text(text):
    text = DOCTYPE.sub("", text)
    text = re.sub(r"^<\?xml[^>]*\?>\s*", "", text)
    text = ENTITY.sub(entity, text)
    root = etree.fromstring(text.encode("utf-8"), etree.XMLParser(remove_blank_text=False))
    root = convert_tree(root)
    clean = etree.Element(root.tag, nsmap={None: TEI}, attrib=dict(root.attrib))
    clean.text = root.text
    clean.extend(list(root))
    out = etree.tostring(clean, encoding="unicode")
    return f'<?xml version="1.0" encoding="UTF-8"?>\n{XML_MODEL}\n{out}\n'


def is_p4(path):
    with open(path, encoding="utf-8") as fh:
        return "<TEI.2" in fh.read(4000)


def main():
    files = []
    for p in map(Path, sys.argv[1:]):
        files += [p] if p.is_file() else sorted(f for f in p.rglob("*.xml") if f.name not in ("__cts__.xml", "metadata.xml"))
    n, failed = 0, []
    for f in files:
        if TRANSLATION.search(f.name) or not is_p4(f):
            continue
        try:
            f.write_text(convert_text(f.read_text(encoding="utf-8")), encoding="utf-8")
        except Exception as e:  # report and go on: check_catalog.py will flag the file that stays P4
            failed.append(f"{f}\t{e}")
            continue
        print("p5:", f)
        n += 1
    print(f"{n} files converted, {len(failed)} failed")
    for line in failed:
        print("FAILED", line, file=sys.stderr)
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
