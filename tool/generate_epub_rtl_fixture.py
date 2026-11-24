#!/usr/bin/env python3
"""生成固定 ZIP 元数据的合成 RTL 选文夹具，不包含外部书籍正文。"""
from pathlib import Path
import hashlib
import io
import zipfile

files = {
    'mimetype': 'application/epub+zip',
    'META-INF/container.xml': '<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="OPS/book.opf"/></rootfiles></container>',
    'OPS/book.opf': '<package xmlns="http://www.idpf.org/2007/opf" version="2.0" unique-identifier="id"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:identifier id="id">fbooks-synthetic-rtl-selection-v1</dc:identifier><dc:title>RTL selection acceptance</dc:title><dc:language>ar</dc:language></metadata><manifest><item id="body" href="body.xhtml" media-type="application/xhtml+xml"/><item id="toc" href="toc.ncx" media-type="application/x-dtbncx+xml"/></manifest><spine toc="toc" page-progression-direction="rtl"><itemref idref="body"/></spine></package>',
    'OPS/toc.ncx': '<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/"><head/><docTitle><text>RTL selection</text></docTitle><navMap><navPoint id="body" playOrder="1"><navLabel><text>RTL</text></navLabel><content src="body.xhtml#first"/></navPoint></navMap></ncx>',
    'OPS/body.xhtml': '<html xmlns="http://www.w3.org/1999/xhtml"><head><title>RTL selection</title></head><body><h1>RTL selection</h1>' + ''.join(('<p id="' + ('first' if i == 0 else 'p' + str(i)) + '" dir="rtl">' + 'مرحبا بكم في القراءة العربية الجميلة اليوم نحفظ موضع النص بدقة ونختار الكلمات بعناية. ' * 4 + '</p><p dir="ltr">English LTR paragraph ' + str(i) + '. Stable source text.</p>' for i in range(80))) + '</body></html>',
}
buf = io.BytesIO()
with zipfile.ZipFile(buf, 'w') as z:
    for (name, value) in files.items():
        entry = zipfile.ZipInfo(name, (2026, 1, 1, 0, 0, 0))
        entry.compress_type = zipfile.ZIP_STORED if name == 'mimetype' else zipfile.ZIP_DEFLATED
        entry.external_attr = 0o100644 << 16
        z.writestr(entry, value.encode())
p = Path(__file__).resolve().parent.parent / 'test/fixtures/epub/rtl-selection.epub'
p.parent.mkdir(exist_ok=True)
p.write_bytes(buf.getvalue())
print(hashlib.sha256(buf.getvalue()).hexdigest(), len(buf.getvalue()))
