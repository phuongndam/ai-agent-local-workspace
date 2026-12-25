r"""Turn a Markdown report (or a CSV) into a file anybody can open: PDF for .md, Excel for .csv.

Why: people in ~ai-team read the agents' results on other computers and phones. They cannot open F:\ paths, and a
.md file is hard to read there. Attach the file this script prints with a line `MEDIA:<path>` in the Mattermost post.
Standard library only; the PDF is printed by Microsoft Edge (headless), the Excel file by research\.venv-xlsx.

  python F:\AI-local-workspace\scripts\doc_to_pdf.py F:\...\bao-cao.md [more files]

The copies go to runtime\gui-kenh\ (not in git), with plain file names. Other file types are returned as they are.
"""
import html
import os
import re
import subprocess
import sys
import tempfile
import unicodedata

ROOT = r"F:\AI-local-workspace"
OUT = os.path.join(ROOT, "runtime", "gui-kenh")
EDGE = [r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe", r"C:\Program Files\Microsoft\Edge\Application\msedge.exe"]
XLSX_PYTHON = os.path.join(ROOT, "research", ".venv-xlsx", "Scripts", "python.exe")
SECRET = re.compile(r"qsc_[A-Za-z0-9_\-]+|ghp_[A-Za-z0-9]{20,}|sk-[A-Za-z0-9]{20,}|(?i:bearer\s+[a-z0-9._\-]{20,})")
CSS = """@page{size:A4;margin:16mm 14mm}body{font:11pt/1.5 'Segoe UI',Arial,sans-serif;color:#1c2430}h1{font-size:20pt;line-height:1.25;margin:0 0 10pt}
h2{font-size:14.5pt;margin:18pt 0 6pt;border-bottom:1px solid #cfd8e3;padding-bottom:3pt}h3{font-size:12pt;margin:13pt 0 4pt}h1,h2,h3,h4{break-after:avoid}
p,ul,ol,blockquote{margin:0 0 8pt}li{margin:2pt 0}table{border-collapse:collapse;width:100%;margin:6pt 0 11pt;font-size:9.5pt}th,td{border:1px solid #c5cfdb;padding:4pt 6pt;
text-align:left;vertical-align:top}td a,td code{overflow-wrap:anywhere}th{background:#eaf0f7}tr{break-inside:avoid}code{font:9.5pt Consolas,monospace;background:#f0f3f7;padding:0 3px;overflow-wrap:anywhere}
pre{background:#f0f3f7;padding:8pt;white-space:pre-wrap;font:9pt Consolas,monospace}blockquote{border-left:3px solid #7fa3cc;padding:4pt 10pt;background:#f6f9fc}a{color:#1a5fa8;overflow-wrap:anywhere}hr{border:0;border-top:1px solid #cfd8e3}"""


def inline(text):
    """Inline Markdown. Code spans and links are set aside first, so nothing inside them is changed."""
    kept = []

    def keep(markup):
        kept.append(markup)
        return "\x00%d\x00" % (len(kept) - 1)
    text = re.sub(r"(`+)(.+?)\1", lambda m: keep("<code>%s</code>" % html.escape(m[2].strip())), text)
    text = re.sub(r"\\([\\`*_{}\[\]()#+.!|<>~-])", lambda m: keep(html.escape(m[1])), text)
    text = re.sub(r"!\[([^\]]*)\]\([^)]*\)", lambda m: keep("[ảnh: %s]" % html.escape(m[1])), text)
    link = r"\[((?:[^\[\]]|\[[^\]]*\])+)\]\(\s*<?((?:[^()\s<>]|\([^()\s]*\))+)>?(?:\s+\"[^\"]*\")?\s*\)"
    text = re.sub(link, lambda m: keep('<a href="%s">' % html.escape(m[2])) + m[1] + keep("</a>"), text)
    text = re.sub(r"<?(https?://[^\s<>\x00|]+[^\s<>\x00|.,;:!?)\]'\"*_])>?", lambda m: keep('<a href="{0}">{0}</a>'.format(html.escape(m[1]))), text)
    text = html.escape(text, quote=False)
    text = re.sub(r"\*\*(?=\S)(.+?)(?<=\S)\*\*", r"<b>\1</b>", text)
    text = re.sub(r"(?<![\w*])\*(?=[^\s*])(.+?)(?<=[^\s*])\*(?![\w*])", r"<i>\1</i>", text)
    text = re.sub(r"(?<!\w)_(?=[^\s_])(.+?)(?<=[^\s_])_(?!\w)", r"<i>\1</i>", text)
    text = re.sub(r"~~(?=\S)(.+?)~~", r"<s>\1</s>", text).replace("&lt;br&gt;", "<br>").replace("&lt;br/&gt;", "<br>")
    for _ in range(3):
        text = re.sub("\x00(\\d+)\x00", lambda m: kept[int(m[1])], text)
    return text


def cells(line):
    line = re.sub(r"^\||\|$", "", line.strip())
    return [c.strip().replace("\x01", "|") for c in line.replace(r"\|", "\x01").split("|")]


ITEM = re.compile(r"^(\s*)([-*+]|\d+[.)])\s+(.*)$")
RULE = re.compile(r"^\s*\|?\s*:?-{2,}:?\s*(\|\s*:?-{2,}:?\s*)*\|?\s*$")


def blocks(lines):
    out, i, n = [], 0, len(lines)
    while i < n:
        s = lines[i]
        if not s.strip():
            i += 1
        elif m := re.match(r"^\s*(```+|~~~+)", s):
            j = i + 1
            while j < n and not lines[j].strip().startswith(m[1]):
                j += 1
            out.append("<pre>%s</pre>" % html.escape("\n".join(lines[i + 1:j])))
            i = j + 1
        elif m := re.match(r"^\s{0,3}(#{1,6})\s+(.*?)\s*#*\s*$", s):
            out.append("<h{0}>{1}</h{0}>".format(len(m[1]), inline(m[2])))
            i += 1
        elif re.match(r"^\s{0,3}([-*_])(\s*\1){2,}\s*$", s):
            out.append("<hr>")
            i += 1
        elif "|" in s and i + 1 < n and "|" in lines[i + 1] and RULE.match(lines[i + 1]):
            head = cells(s)
            out.append("<table><thead><tr>%s</tr></thead><tbody>" % "".join("<th>%s</th>" % inline(c) for c in head))
            i += 2
            while i < n and "|" in lines[i] and lines[i].strip():
                row = (cells(lines[i]) + [""] * len(head))[:max(len(head), 1)]
                out.append("<tr>%s</tr>" % "".join("<td>%s</td>" % inline(c) for c in row))
                i += 1
            out.append("</tbody></table>")
        elif s.lstrip().startswith(">"):
            j = i
            while j < n and (lines[j].lstrip().startswith(">") or (lines[j].strip() and j > i and not lines[j].startswith("#"))):
                j += 1
            out.append("<blockquote>%s</blockquote>" % blocks([re.sub(r"^\s*>\s?", "", x) for x in lines[i:j]]))
            i = j
        elif m := ITEM.match(s):
            tag, base, items = "ol" if m[2][0].isdigit() else "ul", len(m[1]), []
            start = ' start="%s"' % re.match(r"\d+", m[2])[0] if tag == "ol" and not m[2].startswith("1") else ""
            while i < n:
                m = ITEM.match(lines[i])
                if m and len(m[1]) <= base + 1 and (("ol" if m[2][0].isdigit() else "ul") == tag) and len(m[1]) >= base - 1:
                    items.append([m[3]])
                    i += 1
                elif lines[i].strip() and (len(lines[i]) - len(lines[i].lstrip()) > base or (not m and lines[i - 1].strip() and not re.match(r"^\s{0,3}(#|>|\|)", lines[i]))):
                    items[-1].append(lines[i])
                    i += 1
                elif not lines[i].strip() and i + 1 < n and (len(lines[i + 1]) - len(lines[i + 1].lstrip()) > base or ((q := ITEM.match(lines[i + 1])) and len(q[1]) == base and (("ol" if q[2][0].isdigit() else "ul") == tag))):
                    items[-1].append("")
                    i += 1
                else:
                    break
            body = []
            for it in items:
                k = 1
                while k < len(it) and it[k].strip() and not ITEM.match(it[k]) and not re.match(r"^\s*(\||```|>)", it[k]):
                    k += 1
                rest = it[k:]
                cut = min([len(x) - len(x.lstrip()) for x in rest if x.strip()] or [0])
                body.append("<li>%s%s</li>" % (inline(" ".join(x.strip() for x in it[:k])), blocks([x[cut:] for x in rest]) if any(x.strip() for x in rest) else ""))
            out.append("<%s%s>%s</%s>" % (tag, start, "".join(body), tag))
        else:
            j = i + 1
            while j < n and lines[j].strip() and not re.match(r"^\s{0,3}(#{1,6}\s|>|```|~~~)", lines[j]) and not ITEM.match(lines[j]) and not ("|" in lines[j] and j + 1 < n and RULE.match(lines[j + 1])):
                j += 1
            out.append("<p>%s</p>" % "<br>".join(inline(x.strip()) for x in lines[i:j]))
            i = j
    return "\n".join(out)


def plain(name):
    name = unicodedata.normalize("NFD", name.replace("đ", "d").replace("Đ", "D"))
    return re.sub(r"[^A-Za-z0-9._]+", "-", "".join(c for c in name if not unicodedata.combining(c))).strip("-").lower()


def convert(path):
    path = os.path.abspath(path)
    stem, ext = os.path.splitext(os.path.basename(path))
    if not os.path.isfile(path):
        raise SystemExit("NOT FOUND: " + path)
    if ext.lower() not in (".md", ".csv"):
        return path
    text = open(path, encoding="utf-8-sig", errors="replace").read()
    if SECRET.search(text):
        raise SystemExit("REFUSED: %s contains something that looks like a key or share code" % path)
    folder = os.path.basename(os.path.dirname(path))
    name = plain(stem if re.search(r"[A-Za-z]{4}", stem) else folder + "-" + stem)
    os.makedirs(OUT, exist_ok=True)
    if ext.lower() == ".csv":
        out = os.path.join(OUT, name + ".xlsx")
        code = ("import csv,sys\nfrom openpyxl import Workbook\nfrom openpyxl.styles import Font,PatternFill,Alignment\nfrom openpyxl.utils import get_column_letter as L\n"
                "R=list(csv.reader(open(sys.argv[1],encoding='utf-8-sig',newline='')));w=Workbook();s=w.active\nfor r in R:s.append(r)\n"
                "for c in s[1]:c.font=Font(bold=True);c.fill=PatternFill('solid',fgColor='EAF0F7')\n"
                "for i,col in enumerate(zip(*[r+['']*(len(R[0])-len(r)) for r in R]),1):s.column_dimensions[L(i)].width=min(60,max(10,max(len(x) for x in col)+2))\n"
                "for r in s.iter_rows(min_row=2):\n for c in r:c.alignment=Alignment(wrap_text=True,vertical='top')\ns.freeze_panes='A2';s.auto_filter.ref=s.dimensions;w.save(sys.argv[2])")
        subprocess.run([XLSX_PYTHON, "-I", "-c", code, path, out], check=True, timeout=90)
        return out
    text = re.sub(r"\A---\n.*?\n---\n", "", text.replace("\r\n", "\n"), flags=re.S)
    page = '<!doctype html><html lang="vi"><meta charset="utf-8"><title>%s</title><style>%s</style><body>%s</body></html>' % (html.escape(stem), CSS, blocks(text.expandtabs(4).split("\n")))
    out = os.path.join(OUT, name + ".pdf")
    edge = next((e for e in EDGE if os.path.isfile(e)), None)
    if not edge:
        raise SystemExit("Microsoft Edge not found")
    with tempfile.TemporaryDirectory(dir=OUT, ignore_cleanup_errors=True) as tmp:
        src = os.path.join(tmp, "page.html")
        open(src, "w", encoding="utf-8").write(page)
        if os.path.exists(out):
            os.remove(out)
        subprocess.run([edge, "--headless=new", "--disable-gpu", "--no-first-run", "--user-data-dir=" + os.path.join(tmp, "p"), "--no-pdf-header-footer",
                        "--print-to-pdf=" + out, "file:///" + src.replace("\\", "/")], capture_output=True, timeout=90)
    if not os.path.isfile(out) or os.path.getsize(out) < 1000:
        raise SystemExit("PDF was not created for " + path)
    return out


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    for f in sys.argv[1:]:
        print(convert(f))
