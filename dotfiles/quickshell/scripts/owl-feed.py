#!/usr/bin/env python3
"""Turns what was dropped on the owl (quickshell/Owl.qml) into text for Ask
athena: a file (text, code, PDF, Word/ODT, HTML), a folder, a web link, or
plain text. Prints one JSON line: {name, kind, text} or {error}. The text is
cut to what athena's model takes comfortably (Ask sends the same 8000 chars
for a selection)."""

import html
import json
import os
import re
import subprocess
import sys
import tempfile
import urllib.parse
import urllib.request
import zipfile
from html.parser import HTMLParser

LIMIT = 8000
PICTURES = {".png", ".jpg", ".jpeg", ".gif", ".webp", ".svg", ".bmp", ".heic", ".avif"}
SOUNDS = {".mp3", ".flac", ".ogg", ".oga", ".wav", ".m4a", ".opus", ".mkv", ".mp4", ".webm", ".avi", ".mov"}


def out(**kw):
    print(json.dumps(kw, ensure_ascii=False))
    sys.exit(0)


def fed(name, kind, text):
    text = re.sub(r"\n{3,}", "\n\n", text).strip()
    if not text:
        out(error="Hoo. " + name + " is empty, nothing to chew on.")
    if len(text) > LIMIT:
        text = text[:LIMIT]
        kind += " (the first part)"
    out(name=name, kind=kind, text=text)


class Page(HTMLParser):
    SKIP = {"script", "style", "noscript", "svg", "nav", "footer", "header", "form"}

    def __init__(self):
        super().__init__()
        self.parts, self.title, self.skip, self.in_title = [], "", 0, False

    def handle_starttag(self, tag, attrs):
        if tag in self.SKIP:
            self.skip += 1
        elif tag == "title":
            self.in_title = True
        elif tag in ("p", "br", "li", "h1", "h2", "h3", "h4", "tr", "div"):
            self.parts.append("\n")

    def handle_endtag(self, tag):
        if tag in self.SKIP and self.skip:
            self.skip -= 1
        elif tag == "title":
            self.in_title = False

    def handle_data(self, data):
        if self.in_title:
            self.title += data
        elif not self.skip:
            self.parts.append(data)


def from_html(raw):
    page = Page()
    page.feed(raw)
    text = re.sub(r"[ \t]+", " ", "".join(page.parts))
    return page.title.strip(), re.sub(r"\n\s*\n+", "\n\n", text)


def pdf(path, name):
    try:
        res = subprocess.run(["pdftotext", "-l", "20", "-q", path, "-"], capture_output=True, text=True, timeout=60)
    except FileNotFoundError:
        out(error="Reading PDFs needs pdftotext (poppler-utils, nixOS/home-desktop.nix).")
    if not res.stdout.strip():
        out(error="Hoo. " + name + " has no text I can read (a scan?).")
    fed(name, "a PDF", res.stdout)


def office(path, name, member, para):
    try:
        with zipfile.ZipFile(path) as z:
            xml = z.read(member).decode("utf-8", "replace")
    except (KeyError, zipfile.BadZipFile):
        out(error="Hoo. " + name + " looks broken.")
    xml = re.sub(para, "\n", xml)
    fed(name, "a document", html.unescape(re.sub(r"<[^>]+>", "", xml)))


def file(path):
    name = os.path.basename(path.rstrip("/")) or path
    ext = os.path.splitext(name)[1].lower()
    if os.path.isdir(path):
        entries = sorted(os.listdir(path))
        lines = [e + ("/" if os.path.isdir(os.path.join(path, e)) else "") for e in entries[:300]]
        fed(name, "a folder listing", "\n".join(lines))
    if not os.path.isfile(path):
        out(error="Hoo. I can't find " + name + ".")
    if ext in PICTURES:
        out(error="I can't read pictures yet. Words only, please.")
    if ext in SOUNDS:
        out(error="Owls hear well, but I can't digest " + ext[1:] + " files.")
    if ext == ".pdf":
        pdf(path, name)
    if ext == ".docx":
        office(path, name, "word/document.xml", r"</w:p>")
    if ext in (".odt", ".ods", ".odp"):
        office(path, name, "content.xml", r"</text:p>|</text:h>")
    with open(path, "rb") as f:
        raw = f.read(400_000)
    if b"\0" in raw[:4096]:
        out(error="Hoo. I can't digest that kind of file.")
    text = raw.decode("utf-8", "replace")
    if ext in (".html", ".htm"):
        title, text = from_html(text)
        fed(title or name, "a web page", text)
    fed(name, "a file", text)


def link(url):
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 (owl-feed)"})
    try:
        with urllib.request.urlopen(req, timeout=15) as res:
            kind = res.headers.get_content_type()
            raw = res.read(3_000_000)
    except Exception as e:  # noqa: BLE001 - any failure is told to the user the same way
        out(error="Hoo. I couldn't fetch that link (" + str(e)[:80] + ").")
    host = urllib.parse.urlparse(url).netloc
    if kind == "application/pdf":
        with tempfile.NamedTemporaryFile(suffix=".pdf") as tmp:
            tmp.write(raw)
            tmp.flush()
            pdf(tmp.name, host)
    if kind.startswith("image/"):
        out(error="I can't read pictures yet. Words only, please.")
    text = raw.decode("utf-8", "replace")
    if "html" in kind:
        title, text = from_html(text)
        fed(title or host, "a web page", text)
    fed(host, "a web page", text)


def main():
    what = (sys.argv[1] if len(sys.argv) > 1 else "").strip()
    # Several dropped URLs arrive one per line: the first is eaten.
    first = what.splitlines()[0].strip() if what else ""
    if first.startswith("file://"):
        file(urllib.parse.unquote(urllib.parse.urlparse(first).path))
    if re.match(r"https?://\S+$", first):
        link(first)
    if first.startswith("/") and os.path.exists(first):
        file(first)
    fed("the text you gave me", "some text", what)


main()
