#!/usr/bin/env python3
"""生成固定元数据的合成图表混排 EPUB；不包含外部书籍内容。"""
import hashlib
import io
from pathlib import Path
import struct
import zipfile
import zlib


def _png(seed=0, large=False):
    def chunk(kind, data):
        return struct.pack('>I', len(data)) + kind + data + struct.pack('>I', zlib.crc32(kind + data))
    width, height = (2048, 1024) if large else (64, 32)
    patterns = [bytes(v for x in range(64) for v in (
        32 + (x // 8 % 2) * 160, 48 + (y // 8 % 2) * 128,
        96 + (x + y + seed * 7) % 96)) * (width // 64) for y in range(32)]
    rows = b''.join(b'\0' + patterns[y % 32] for y in range(height))
    return b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', width, height, 8, 2, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(rows, 9)) + chunk(b'IEND', b'')



def generate_fixture(image_stress=False, table_first=False):
    pattern = 'Reading a complex chapter keeps tables, illustrations, and stable source positions together. '
    sections = []
    for i in range(32):
        paragraphs = [f'<p>Section {i} paragraph {j}. {pattern * 8}</p>' for j in range(8)]
        table = '<table><tbody>' + ''.join('<tr>' + ''.join(f'<td>Cell {i}-{r}-{c}. Stable table text.</td>' for c in range(3)) + '</tr>' for r in range(4)) + '</tbody></table>'
        image = f'chart-{i}.png' if image_stress else 'chart.png'
        illustration = f'<p>Illustration {i} caption.</p><img src="{image}" width="160" height="80" alt=""/>'
        # 分页档仅移动原有段落；表格、图像与所有文字均保留，不减少压力规模。
        content = (table + illustration + ''.join(paragraphs)) if table_first else (''.join(paragraphs[:2]) + table + illustration + ''.join(paragraphs[2:]))
        sections.append(f'<div class="panel"><h2>Section {i}</h2>' + content + '</div>')
    files = {
        'mimetype': b'application/epub+zip',
        'META-INF/container.xml': b'<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="OPS/book.opf"/></rootfiles></container>',
        'OPS/book.opf': b'<package xmlns="http://www.idpf.org/2007/opf" version="2.0" unique-identifier="id"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:identifier id="id">fbooks-complex-reading-v1</dc:identifier><dc:title>Complex reading</dc:title><dc:language>en</dc:language></metadata><manifest><item id="body" href="chapter.xhtml" media-type="application/xhtml+xml"/><item id="chart" href="chart.png" media-type="image/png"/><item id="toc" href="toc.ncx" media-type="application/x-dtbncx+xml"/></manifest><spine toc="toc"><itemref idref="body"/></spine></package>',
        'OPS/toc.ncx': b'<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/"><head/><docTitle><text>Complex reading</text></docTitle><navMap><navPoint id="body" playOrder="1"><navLabel><text>Complex reading</text></navLabel><content src="chapter.xhtml"/></navPoint></navMap></ncx>',
        'OPS/chapter.xhtml': ('<html xmlns="http://www.w3.org/1999/xhtml"><head><title>Complex reading</title><style>.panel{margin:12px 0;padding:8px;border:1px solid #64748b}table{border-collapse:collapse;width:100%}td{border:1px solid #64748b;padding:4px}</style></head><body><h1>Complex reading</h1>' + ''.join(sections) + '</body></html>').encode(),
        'OPS/chart.png': _png(),
    }
    if image_stress:
        del files['OPS/chart.png']
        files['OPS/book.opf'] = files['OPS/book.opf'].replace(b'fbooks-complex-reading-v1', b'fbooks-complex-images-v1').replace(
            b'<item id="chart" href="chart.png" media-type="image/png"/>',
            b''.join(f'<item id="chart{i}" href="chart-{i}.png" media-type="image/png"/>'.encode() for i in range(32)))
        for i in range(32):
            files[f'OPS/chart-{i}.png'] = _png(i, large=True)
        if table_first:
            files['OPS/book.opf'] = files['OPS/book.opf'].replace(b'fbooks-complex-images-v1', b'fbooks-complex-images-paged-v1')
    out = io.BytesIO()
    with zipfile.ZipFile(out, 'w') as archive:
        for name, data in files.items():
            entry = zipfile.ZipInfo(name, (2026, 1, 1, 0, 0, 0))
            entry.create_system = 3
            entry.compress_type = zipfile.ZIP_STORED if name == 'mimetype' else zipfile.ZIP_DEFLATED
            entry.external_attr = 0o100644 << 16
            archive.writestr(entry, data, compresslevel=9)
    return out.getvalue()


if __name__ == '__main__':
    for name, stress, table_first in [('complex-reading.epub', False, False), ('complex-reading-images.epub', True, False), ('complex-reading-images-paged.epub', True, True)]:
        data = generate_fixture(stress, table_first)
        target = Path(__file__).resolve().parent.parent / 'test/fixtures/epub' / name
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
        print(name, hashlib.sha256(data).hexdigest(), len(data))
