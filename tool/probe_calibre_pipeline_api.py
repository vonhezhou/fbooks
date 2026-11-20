"""在 calibre-debug 的完整运行时内核对输入／输出插件和 OEB API。"""

import json
from pathlib import Path
import sys

from calibre.constants import __version__
from calibre.ebooks.conversion.plumber import Plumber
from calibre.utils.logging import Log


def main():
    source, output, report = map(Path, sys.argv[1:])
    pipeline = Plumber(str(source), str(output), Log())
    pipeline.merge_ui_recommendations([
        ('disable_font_rescaling', True, 3),
        ('chapter', '/', 3),
        ('page_breaks_before', '/', 3),
    ])
    pipeline.run()
    result = {
        'engine': __version__,
        'input_plugin': type(pipeline.input_plugin).__name__,
        'output_plugin': type(pipeline.output_plugin).__name__,
        'book_type': type(pipeline.oeb).__name__,
        'spine': [item.href for item in pipeline.oeb.spine],
        'webengine_modules_loaded': [name for name in sys.modules if 'WebEngine' in name],
    }
    report.write_text(json.dumps(result, indent=2) + '\n')


if __name__ == '__main__':
    main()
