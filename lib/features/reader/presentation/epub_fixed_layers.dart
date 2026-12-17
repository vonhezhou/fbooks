part of 'epub_fixed_page.dart';

typedef _Layer = ({Rect frame, Uint8List bytes});

FlowBlock? _layerImage(FlowBlock block) {
  if (block.kind == FlowBlockKind.group &&
      block.children.length == 1 &&
      block.background == null &&
      block.decoration == null &&
      !block.isListContainer) {
    block = block.children.single;
  }
  return block.kind == FlowBlockKind.image ? block : null;
}

// 仅匹配同一转换会话中按源码顺序生成的图片块。绝不按 src 再次打开文件。
Future<FixedPageLayout?> _prepareLayers(FlowChapter chapter) async {
  final source = chapter.fixedLayoutHtml;
  if (source == null ||
      source.length > fixedLayerMarkupLimit ||
      chapter.layoutFeatures.length != 1 ||
      !chapter.layoutFeatures.contains(FlowLayoutFeature.fixedLayout) ||
      chapter.text.trim().isNotEmpty) {
    return null;
  }
  var bytes = 0;
  var pixels = 0;
  final images = chapter.blocks.map((b) => _layerImage(b)!).toList();
  for (final block in images) {
    final data = block.imageBytes;
    if (data == null ||
        data.length < 45 ||
        block.imageMediaType != null && block.imageMediaType != 'image/png') {
      return null;
    }
    bytes += data.length;
    if (bytes > 20 * 1024 * 1024) {
      return null;
    }
    final header = ByteData.sublistView(data);
    final w = header.getUint32(16);
    final h = header.getUint32(20);
    if (w == 0 ||
        h == 0 ||
        w > 8192 ||
        h > 8192 ||
        !image.PngDecoder().isValidFile(data) ||
        header.getUint32(8) != 13 ||
        String.fromCharCodes(data, 12, 16) != 'IHDR' ||
        data[24] != 8 ||
        !_staticPng(data, header)) {
      return null;
    }
    pixels += w * h;
    if (pixels > 12000000) {
      return null;
    }
  }
  try {
    final page = await compute(_layerFrames, source);
    if (page == null || page.frames.length != chapter.blocks.length) {
      return null;
    }
    return FixedPageLayout._layered(chapter, page.size, [
      for (final (i, frame) in page.frames.indexed)
        (frame: frame, bytes: images[i].imageBytes!),
    ]);
  } catch (_) {
    return null;
  }
}

// 禁止动画、方向元数据和截断文件，完整解码留到打开预览时。
bool _staticPng(Uint8List bytes, ByteData header) {
  var offset = 33;
  var content = false;
  for (var n = 0; n < 1024 && offset + 12 <= bytes.length; n++) {
    final length = header.getUint32(offset);
    final type = String.fromCharCodes(bytes, offset + 4, offset + 8);
    offset += 12 + length;
    if (type == 'acTL' || type == 'eXIf' || type == 'IHDR') return false;
    if (type == 'IDAT' && length > 0) content = true;
    if (type == 'IEND') {
      return content && length == 0 && offset == bytes.length;
    }
  }
  return false;
}

({Size size, List<Rect> frames})? _layerFrames(String source) {
  final doc = html.parse(source);
  final body = doc.body;
  final head = doc.head;
  if (doc.querySelectorAll('*').length > 64 ||
      body == null ||
      head == null ||
      head.attributes.isNotEmpty ||
      body.children.length < 2 ||
      body.children.length > fixedLayerLimit ||
      body.text.trim().isNotEmpty ||
      doc.documentElement!.attributes.keys.any(
        (k) => !const {
          'xmlns',
          'xmlns:epub',
          'lang',
          'xml:lang',
        }.contains(k.toString()),
      ) ||
      body.attributes.keys.any((k) => k != 'id' && k != 'style') ||
      head.children.any(
        (e) => !const {'meta', 'title', 'style'}.contains(e.localName),
      ) ||
      head
          .querySelectorAll('*')
          .any(
            (e) => e.attributes.keys.any(
              (k) => !const {'name', 'content', 'charset'}.contains(k),
            ),
          )) {
    return null;
  }
  final meta = head.querySelectorAll('meta[name="viewport"]').singleOrNull;
  final viewport = _pairs(meta?.attributes['content'], ',', '=');
  final w = int.tryParse(viewport?['width'] ?? '');
  final h = int.tryParse(viewport?['height'] ?? '');
  final style = _pairs(body.attributes['style'], ';', ':');
  if (viewport?.length != 2 ||
      w == null ||
      h == null ||
      w <= 0 ||
      h <= 0 ||
      w > 4096 ||
      h > 4096 ||
      w * h > 4000000 ||
      style?.length != 2 ||
      style?['width'] != '${w}px' ||
      style?['height'] != '${h}px') {
    return null;
  }
  final ids = <String>{};
  final idPattern = RegExp(r'^[a-zA-Z_][\w-]*$');
  final localPng = RegExp(r'^(?:[\w-]+/)*[\w.-]+\.png$', caseSensitive: false);
  for (final box in body.children) {
    final img = box.children.singleOrNull;
    if (box.localName != 'div' ||
        box.attributes.length != 1 ||
        !idPattern.hasMatch(box.id) ||
        !ids.add(box.id) ||
        box.id == body.id ||
        img == null ||
        img.localName != 'img' ||
        img.attributes.keys.any(
          (k) => !const {'src', 'alt', 'class'}.contains(k),
        ) ||
        !localPng.hasMatch(img.attributes['src'] ?? '')) {
      return null;
    }
  }
  final styles = fixedLayerStyles(doc);
  if (styles == null) {
    return null;
  }
  final frames = <Rect>[];
  var pixels = 0;
  for (final box in body.children) {
    final frame = _layerRect(styles[box]);
    if (frame == null || frame.right > w || frame.bottom > h) {
      return null;
    }
    pixels += frame.width.ceil() * frame.height.ceil();
    if (pixels > 4000000) {
      return null;
    }
    frames.add(frame);
  }
  return (size: Size(w.toDouble(), h.toDouble()), frames: frames);
}

Rect? _layerRect(Map<String, String>? values) {
  if (values == null) {
    return null;
  }
  final props = Map.of(values);
  final width = _coordinate(props.remove('width'));
  final height = _coordinate(props.remove('height'));
  if (width == null ||
      height == null ||
      width <= 0 ||
      height <= 0 ||
      props.remove('position') != 'absolute') {
    return null;
  }
  var x = _coordinate(props.remove('left'));
  var y = _coordinate(props.remove('top'));
  if (x == null || y == null) {
    return null;
  }
  final transform = props.remove('transform');
  if (transform != null) {
    if (x != 0 ||
        y != 0 ||
        props.remove('transform-origin') != '0% 0%' ||
        props.containsKey('-webkit-transform') &&
            props.remove('-webkit-transform') != transform ||
        props.containsKey('-webkit-transform-origin') &&
            props.remove('-webkit-transform-origin') != '0% 0%') {
      return null;
    }
    final match = RegExp(
      r'^translate\((\d+(?:\.\d+)?)px,\s*(\d+(?:\.\d+)?)px\)(?: rotate\(0(?:\.0+)?deg\) skew\(0(?:\.0+)?deg\) scale\(1(?:\.0+)?,1(?:\.0+)?\))?$',
    ).firstMatch(transform);
    if (match == null) {
      return null;
    }
    x = double.parse(match[1]!);
    y = double.parse(match[2]!);
  }
  if (props.isNotEmpty || x < 0 || y < 0) {
    return null;
  }
  return Rect.fromLTWH(x, y, width, height);
}

// 使用预览路由独占的图像句柄，绕过全局 ImageCache。全部解码后一次显示，防止缺层。
class _LayerCanvas extends StatefulWidget {
  // 每次打开只创建一次画布。缩放容器因复位或旋转重建时，沿用同一组已解码图像。
  _LayerCanvas(this.layers) : super(key: GlobalKey());
  final List<_Layer> layers;

  @override
  State<_LayerCanvas> createState() => _LayerCanvasState();
}

class _LayerCanvasState extends State<_LayerCanvas> {
  final _images = <ui.Image>[];
  late final Future<bool> _ready = _load();

  Future<bool> _load() async {
    try {
      for (final layer in widget.layers) {
        final buffer = await ui.ImmutableBuffer.fromUint8List(layer.bytes);
        ui.ImageDescriptor? descriptor;
        ui.Codec? codec;
        try {
          if (!mounted) return false;
          descriptor = await ui.ImageDescriptor.encoded(buffer);
          if (!mounted) return false;
          codec = await descriptor.instantiateCodec(
            targetWidth: layer.frame.width.ceil().clamp(1, descriptor.width),
            targetHeight: layer.frame.height.ceil().clamp(1, descriptor.height),
          );
          if (!mounted) return false;
          final frame = await codec.getNextFrame();
          if (!mounted) {
            frame.image.dispose();
            return false;
          }
          _images.add(frame.image);
        } finally {
          // 按层释放原始输入，避免描述符持有压缩数据直到下一次垃圾回收。
          codec?.dispose();
          descriptor?.dispose();
          buffer.dispose();
        }
      }
      return true;
    } catch (_) {
      _release();
      return false;
    }
  }

  void _release() {
    for (final bitmap in _images) {
      bitmap.dispose();
    }
    _images.clear();
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: _ready,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.data != true) {
        return const Center(child: Icon(Icons.broken_image_outlined));
      }
      return Stack(
        children: [
          for (final (i, bitmap) in _images.indexed)
            Positioned.fromRect(
              rect: widget.layers[i].frame,
              child: RawImage(image: bitmap, fit: BoxFit.fill),
            ),
        ],
      );
    },
  );
}
