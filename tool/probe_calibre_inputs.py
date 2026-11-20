#!/usr/bin/env python3
"""用自建 RTF／DOCX／ODT 核对输入插件，不开放产品导入入口。"""

import argparse
import json
import os
from pathlib import Path
import subprocess
import tempfile
import zipfile

from probe_calibre_conversion import run, sha256


def write_fixtures(root):
    (root / 'sample.rtf').write_text(
        r'{\rtf1\ansi\ansicpg1252\uc1 '
        r'RTF_FIRST \u20013?\u25991? \b bold\b0\par RTF_SECOND\par}',
        encoding='ascii',
    )
    with zipfile.ZipFile(root / 'sample.docx', 'w', zipfile.ZIP_DEFLATED) as package:
        package.writestr('[Content_Types].xml', '''<Types
          xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
          <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
          <Default Extension="xml" ContentType="application/xml"/>
          <Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
          </Types>''')
        package.writestr('_rels/.rels', '''<Relationships
          xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
          <Relationship Id="document" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>
          </Relationships>''')
        package.writestr('word/document.xml', '''<w:document
          xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
          <w:body><w:p><w:r><w:t>DOCX_FIRST 中文 </w:t></w:r>
          <w:r><w:rPr><w:b/></w:rPr><w:t>bold</w:t></w:r></w:p>
          <w:tbl><w:tblPr/><w:tblGrid><w:gridCol w:w="2400"/><w:gridCol w:w="2400"/></w:tblGrid>
          <w:tr><w:tc><w:tcPr/><w:p><w:r><w:t>DOCX_CELL_A</w:t></w:r></w:p></w:tc>
          <w:tc><w:tcPr/><w:p><w:r><w:t>DOCX_CELL_B</w:t></w:r></w:p></w:tc></w:tr></w:tbl>
          <w:p><w:r><w:t>DOCX_SECOND</w:t></w:r></w:p>
          <w:sectPr><w:pgSz w:w="12240" w:h="15840"/></w:sectPr></w:body></w:document>''')
    with zipfile.ZipFile(root / 'sample.odt', 'w', zipfile.ZIP_DEFLATED) as package:
        package.writestr('mimetype', 'application/vnd.oasis.opendocument.text',
                         compress_type=zipfile.ZIP_STORED)
        package.writestr('META-INF/manifest.xml', '''<manifest:manifest
          xmlns:manifest="urn:oasis:names:tc:opendocument:xmlns:manifest:1.0" manifest:version="1.2">
          <manifest:file-entry manifest:full-path="/" manifest:media-type="application/vnd.oasis.opendocument.text"/>
          <manifest:file-entry manifest:full-path="content.xml" manifest:media-type="text/xml"/>
          <manifest:file-entry manifest:full-path="meta.xml" manifest:media-type="text/xml"/>
          <manifest:file-entry manifest:full-path="styles.xml" manifest:media-type="text/xml"/>
          </manifest:manifest>''')
        package.writestr('meta.xml', '''<office:document-meta
          xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0"
          xmlns:dc="http://purl.org/dc/elements/1.1/" office:version="1.2">
          <office:meta><dc:title>ODT fixture</dc:title><dc:language>en</dc:language>
          </office:meta></office:document-meta>''')
        package.writestr('styles.xml', '''<office:document-styles
          xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" office:version="1.2">
          <office:styles/><office:automatic-styles/><office:master-styles/>
          </office:document-styles>''')
        package.writestr('content.xml', '''<office:document-content
          xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0"
          xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0"
          xmlns:table="urn:oasis:names:tc:opendocument:xmlns:table:1.0"
          xmlns:style="urn:oasis:names:tc:opendocument:xmlns:style:1.0"
          xmlns:fo="urn:oasis:names:tc:opendocument:xmlns:xsl-fo-compatible:1.0" office:version="1.2">
          <office:automatic-styles><style:style style:name="bold" style:family="text">
          <style:text-properties fo:font-weight="bold"/></style:style></office:automatic-styles>
          <office:body><office:text><text:p>ODT_FIRST 中文 <text:span text:style-name="bold">bold</text:span></text:p>
          <table:table table:name="sample"><table:table-column table:number-columns-repeated="2"/>
          <table:table-row><table:table-cell office:value-type="string"><text:p>ODT_CELL_A</text:p></table:table-cell>
          <table:table-cell office:value-type="string"><text:p>ODT_CELL_B</text:p></table:table-cell></table:table-row></table:table>
          <text:p>ODT_SECOND</text:p></office:text></office:body></office:document-content>''')
    return {
        'rtf': ['RTF_FIRST', '中文', 'RTF_SECOND'],
        'docx': ['DOCX_FIRST', '中文', 'DOCX_CELL_A', 'DOCX_CELL_B', 'DOCX_SECOND'],
        'odt': ['ODT_FIRST', '中文', 'ODT_CELL_A', 'ODT_CELL_B', 'ODT_SECOND'],
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--executable', required=True, type=Path)
    parser.add_argument('--debug-executable', type=Path)
    parser.add_argument('--output-parent', type=Path, default=Path(tempfile.gettempdir()))
    args = parser.parse_args()
    executable = args.executable.resolve(strict=True)
    root = Path(tempfile.mkdtemp(prefix='fbooks-calibre-inputs-', dir=args.output_parent))
    environment = dict(os.environ)
    for variable, name in (
        ('CALIBRE_CONFIG_DIRECTORY', 'config'),
        ('CALIBRE_CACHE_DIRECTORY', 'cache'),
        ('CALIBRE_TEMP_DIR', 'temporary'),
    ):
        (root / name).mkdir()
        environment[variable] = str(root / name)
    environment['QT_QPA_PLATFORM'] = 'offscreen'
    report = {'report_version': 1, 'directory': str(root), 'samples': []}
    try:
        version = subprocess.run([str(executable), '--version'], capture_output=True,
                                 text=True, env=environment, timeout=30, check=True)
        report['engine'] = version.stdout.strip()
        if args.debug_executable:
            inventory = subprocess.run([
                str(args.debug_executable.resolve(strict=True)), '-c',
                'import json; from calibre.customize.ui import available_input_formats; '
                'print(json.dumps(sorted(available_input_formats())))',
            ], capture_output=True, text=True, env=environment, timeout=30, check=True)
            report['available_inputs'] = json.loads(inventory.stdout.strip().splitlines()[-1])
        for extension, markers in write_fixtures(root).items():
            source = root / f'sample.{extension}'
            output = root / f'{extension}.epub'
            digest = sha256(source)
            process = run(executable, [str(source), str(output), '--disable-font-rescaling',
                '--chapter', '/', '--page-breaks-before', '/'],
                root, f'{extension}.log', environment)
            report['samples'].append({
                'format': extension, 'source': source.name, 'output': output.name,
                'source_digest': digest, 'source_unchanged': sha256(source) == digest,
                'expected_markers': markers, 'process': process,
            })
            if process['exit_code'] != 0 or not output.is_file():
                raise ValueError(f'{extension} conversion failed; inspect its log')
        damaged = root / 'damaged.docx'
        damaged.write_bytes(b'not a ZIP package')
        report['error'] = run(executable, [str(damaged), str(root / 'damaged.epub')],
                              root, 'error.log', environment)
        report['passed'] = (all(item['source_unchanged'] for item in report['samples'])
                            and report['error']['exit_code'] != 0)
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        report['passed'] = False
        report['failure'] = f'{type(error).__name__}: {error}'
    (root / 'report.json').write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n')
    print(json.dumps(report, ensure_ascii=False, indent=2))
    return 0 if report['passed'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
