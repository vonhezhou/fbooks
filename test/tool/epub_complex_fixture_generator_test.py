"""分页压力变体必须保留原夹具的规模、内容与所有位图。"""
import collections
import io
from pathlib import Path
import struct
import sys
import unittest
import xml.etree.ElementTree as ET
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'tool'))
from generate_epub_complex_fixture import generate_fixture


class ComplexFixtureGeneratorTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.fixtures = {
            'complex-reading.epub': generate_fixture(False),
            'complex-reading-images.epub': generate_fixture(True),
            'complex-reading-images-paged.epub': generate_fixture(True, True),
        }

    def test_generator_preserves_frozen_originals_and_paged_artifact(self):
        root = Path(__file__).resolve().parents[1] / 'fixtures' / 'epub'
        for name, content in self.fixtures.items():
            with self.subTest(name=name):
                self.assertEqual(content, (root / name).read_bytes())

    def test_paged_variant_moves_content_without_reducing_pressure(self):
        with zipfile.ZipFile(io.BytesIO(self.fixtures['complex-reading-images.epub'])) as old, \
                zipfile.ZipFile(io.BytesIO(self.fixtures['complex-reading-images-paged.epub'])) as new:
            old_root = ET.fromstring(old.read('OPS/chapter.xhtml'))
            new_root = ET.fromstring(new.read('OPS/chapter.xhtml'))
            self.assertEqual(collections.Counter(e.tag for e in old_root.iter()),
                             collections.Counter(e.tag for e in new_root.iter()))
            self.assertEqual(collections.Counter(old_root.itertext()),
                             collections.Counter(new_root.itertext()))
            ns = {'h': 'http://www.w3.org/1999/xhtml'}
            self.assertEqual(len(new_root.findall('.//h:table', ns)), 32)
            self.assertEqual(len(new_root.findall('.//h:tr', ns)), 128)
            self.assertEqual(len(new_root.findall('.//h:td', ns)), 384)
            self.assertEqual(len(new_root.findall('.//h:img', ns)), 32)
            for index in range(32):
                name = f'OPS/chart-{index}.png'
                self.assertEqual(old.read(name), new.read(name))
                self.assertEqual(struct.unpack('>II', new.read(name)[16:24]), (2048, 1024))
            self.assertNotEqual(old.read('OPS/book.opf'), new.read('OPS/book.opf'))


if __name__ == '__main__':
    unittest.main()
