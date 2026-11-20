#!/usr/bin/env python3
"""用自建 EPUB 核对 calibre CLI 阶段和 OEB 输出，不接触用户书库。"""

import argparse
import base64
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile
import time
import xml.etree.ElementTree as ET
import zipfile
from urllib.parse import unquote, urlsplit


def write_fixture(target):
    pixel = base64.b64decode(
        'R0lGODlhAQABAIAAAP///wAAACH5BAEAAAAALAAAAAABAAEAAAICRAEAOw=='
    )
    files = {
        'mimetype': 'application/epub+zip',
        'META-INF/container.xml': '''<container version="1.0"
          xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles>
          <rootfile full-path="OPS/book.opf" media-type="application/oebps-package+xml"/>
          </rootfiles></container>''',
        'OPS/book.opf': '''<package version="2.0" unique-identifier="id"
          xmlns="http://www.idpf.org/2007/opf"><metadata
          xmlns:dc="http://purl.org/dc/elements/1.1/">
          <dc:identifier id="id">fbooks-calibre-probe-v1</dc:identifier>
          <dc:title>Conversion probe</dc:title><dc:language>en</dc:language>
          <dc:creator>Fbooks</dc:creator></metadata><manifest>
          <item id="a" href="first.xhtml" media-type="application/xhtml+xml"/>
          <item id="b" href="second.xhtml" media-type="application/xhtml+xml"/>
          <item id="css" href="style.css" media-type="text/css"/>
          <item id="image" href="pixel.gif" media-type="image/gif"/>
          <item id="toc" href="toc.ncx" media-type="application/x-dtbncx+xml"/>
          </manifest><spine toc="toc"><itemref idref="a"/><itemref idref="b"/>
          </spine></package>''',
        'OPS/toc.ncx': '''<ncx version="2005-1"
          xmlns="http://www.daisy.org/z3986/2005/ncx/"><head>
          <meta name="dtb:uid" content="fbooks-calibre-probe-v1"/></head>
          <docTitle><text>Conversion probe</text></docTitle><navMap>
          <navPoint id="a" playOrder="1"><navLabel><text>First</text></navLabel>
          <content src="first.xhtml#first"/></navPoint>
          <navPoint id="b" playOrder="2"><navLabel><text>Second</text></navLabel>
          <content src="second.xhtml#target"/></navPoint></navMap></ncx>''',
        'OPS/first.xhtml': '''<html xmlns="http://www.w3.org/1999/xhtml"><head>
          <title>First</title><link rel="stylesheet" href="style.css"/>
          </head><body><h1 id="first">First</h1>
          <p class="ordinary">FIRST_SENTINEL 中文 <strong>bold</strong></p>
          <div class="beyond"><p>BEYOND_SENTINEL</p></div>
          <p><a href="second.xhtml#target">NEXT_SENTINEL</a></p>
          <img src="pixel.gif" alt="Local pixel"/>
          <script type="text/javascript">var probe = 1;</script>
          </body></html>''',
        'OPS/second.xhtml': '''<html xmlns="http://www.w3.org/1999/xhtml"><head>
          <title>Second</title></head><body><h1>Second</h1>
          <p id="target">SECOND_SENTINEL</p>
          <ol start="3"><li>LIST_SENTINEL</li></ol></body></html>''',
        'OPS/style.css': '''.ordinary {font-weight: 700; margin-bottom: 1em}
          .beyond {display: grid; transform: rotate(10deg);
          background-image: linear-gradient(red, blue)}''',
        'OPS/pixel.gif': pixel,
    }
    with zipfile.ZipFile(target, 'w') as archive:
        for name, value in files.items():
            archive.writestr(name, value, compress_type=zipfile.ZIP_STORED
                             if name == 'mimetype' else zipfile.ZIP_DEFLATED)


def sha256(target):
    return hashlib.sha256(target.read_bytes()).hexdigest()


def run(executable, arguments, root, log_name, environment):
    started = time.monotonic()
    # CLI 以参数列表交接，输入输出均为本次新建目录；不使用 shell。
    with (root / log_name).open('wb') as log:
        result = subprocess.run([str(executable), *arguments], cwd=root,
                                stdout=log, stderr=subprocess.STDOUT,
                                env=environment, timeout=120)
    return {'exit_code': result.returncode,
            'seconds': round(time.monotonic() - started, 3), 'log': log_name}


def inspect_oeb(output):
    opfs = list(output.glob('*.opf'))
    if len(opfs) != 1:
        raise ValueError('Expected exactly one OEB package')
    opf = ET.parse(opfs[0]).getroot()
    ns = {'o': 'http://www.idpf.org/2007/opf'}
    manifest = {item.attrib['id']: item.attrib for item in opf.findall('o:manifest/o:item', ns)}
    spine = [manifest[item.attrib['idref']]['href']
             for item in opf.findall('o:spine/o:itemref', ns)]
    text = []
    scripts = 0
    links = []
    for href in spine:
        node = ET.parse(output / href).getroot()
        text.append(''.join(node.itertext()))
        scripts += sum(1 for child in node.iter() if child.tag.endswith('}script'))
        for child in node.iter():
            if not child.tag.endswith('}a') or 'href' not in child.attrib:
                continue
            uri = urlsplit(child.attrib['href'])
            destination = output / href if not uri.path else (output / href).parent / unquote(uri.path)
            target = ET.parse(destination).getroot()
            links.append(not uri.scheme and (not uri.fragment or any(
                item.attrib.get('id') == unquote(uri.fragment) for item in target.iter())))
    joined = '\n'.join(text)
    css = '\n'.join(p.read_text() for p in output.rglob('*.css'))
    return {
        'spine': spine,
        'sentinels': {word: joined.count(word) for word in (
            'FIRST_SENTINEL', 'BEYOND_SENTINEL', 'NEXT_SENTINEL',
            'SECOND_SENTINEL', 'LIST_SENTINEL')},
        'source_order_preserved': joined.find('FIRST_SENTINEL') < joined.find('SECOND_SENTINEL'),
        'image_count': sum(1 for item in manifest.values()
                           if item['media-type'].startswith('image/')),
        'script_count': scripts,
        'internal_link_count': len(links),
        'internal_links_resolve': all(links),
        'unicode_preserved': '中文' in joined,
        'unsupported_css_tokens': {word: word in css for word in (
            'grid', 'rotate(', 'linear-gradient(')},
        'files': sum(1 for p in output.rglob('*') if p.is_file()),
        'bytes': sum(p.stat().st_size for p in output.rglob('*') if p.is_file()),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--executable', type=Path, required=True)
    parser.add_argument('--debug-executable', type=Path)
    parser.add_argument('--output-parent', type=Path, default=Path(tempfile.gettempdir()))
    args = parser.parse_args()
    executable = args.executable.resolve(strict=True)
    root = Path(tempfile.mkdtemp(prefix='fbooks-calibre-', dir=args.output_parent))
    environment = dict(os.environ)
    for variable, directory in (
        ('CALIBRE_CONFIG_DIRECTORY', 'config'),
        ('CALIBRE_CACHE_DIRECTORY', 'cache'),
        ('CALIBRE_TEMP_DIR', 'temporary'),
    ):
        (root / directory).mkdir()
        environment[variable] = str(root / directory)
    environment['QT_QPA_PLATFORM'] = 'offscreen'
    report = {'report_version': 1, 'directory': str(root)}
    try:
        version = subprocess.run([str(executable), '--version'], capture_output=True,
                                 text=True, env=environment, timeout=30, check=True)
        report['engine'] = version.stdout.strip()
        source = root / 'sample.epub'
        write_fixture(source)
        original = sha256(source)
        report['success'] = run(executable, [str(source), str(root / 'oeb'),
            '--debug-pipeline', str(root / 'pipeline'), '--disable-font-rescaling',
            '--chapter', '/', '--page-breaks-before', '/'],
            root, 'success.log', environment)
        if report['success']['exit_code'] != 0:
            raise ValueError('EPUB to OEB conversion failed; inspect success.log')
        report['output'] = inspect_oeb(root / 'oeb')
        report['stages'] = {name: (root / 'pipeline' / name).is_dir()
                            for name in ('input', 'parsed', 'structure', 'processed')}
        damaged = root / 'damaged.epub'
        damaged.write_bytes(b'not an EPUB zip')
        report['error'] = run(executable, [str(damaged), str(root / 'bad-oeb')], root, 'error.log', environment)
        report['source_unchanged'] = original == sha256(source)
        if args.debug_executable:
            report['api_process'] = run(args.debug_executable.resolve(strict=True), [
                str(Path(__file__).with_name('probe_calibre_pipeline_api.py').resolve()),
                str(source), str(root / 'api-oeb'), str(root / 'api-report.json'),
            ], root, 'api.log', environment)
            if report['api_process']['exit_code'] != 0:
                raise ValueError('Plumber API probe failed; inspect api.log')
            report['api'] = json.loads((root / 'api-report.json').read_text())
            if (report['api']['input_plugin'] != 'EPUBInput'
                    or report['api']['output_plugin'] != 'OEBOutput'
                    or report['api']['book_type'] != 'OEBBook'
                    or report['api']['spine'] != report['output']['spine']):
                raise ValueError('Unexpected Plumber API contract')
        report['passed'] = (all(report['stages'].values())
            and all(count == 1 for count in report['output']['sentinels'].values())
            and report['output']['source_order_preserved']
            and report['output']['image_count'] >= 1
            and report['output']['internal_link_count'] == 1
            and report['output']['internal_links_resolve']
            and report['output']['unicode_preserved']
            and report['source_unchanged'] and report['error']['exit_code'] != 0)
    except (OSError, ValueError, ET.ParseError, subprocess.SubprocessError) as error:
        report['passed'] = False
        report['failure'] = f'{type(error).__name__}: {error}'
    (root / 'report.json').write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n')
    print(json.dumps(report, ensure_ascii=False, indent=2))
    return 0 if report['passed'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
