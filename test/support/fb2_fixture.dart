import 'dart:convert';
import 'dart:typed_data';

Uint8List fb2Fixture({int paragraphs = 3}) => Uint8List.fromList(
  utf8.encode('''<?xml version="1.0" encoding="utf-8"?>
<FictionBook xmlns="http://www.gribuser.ru/xml/fictionbook/2.0" xmlns:l="http://www.w3.org/1999/xlink">
<description><title-info><genre>fiction</genre><author><first-name>Ada</first-name><last-name>Reader</last-name></author>
<book-title>FB2 Fixture 中文</book-title><annotation><p>A test book.</p></annotation><date value="2026-11-13">2026</date>
<coverpage><image l:href="#pixel"/></coverpage></title-info></description>
<body><title><p>Front matter</p></title><section id="first"><title><p>First section</p></title>
<p id="reference">中文 😀 Привет <strong>bold</strong> <emphasis>italic</emphasis> <a type="note" l:href="#note">Note</a></p>
<image l:href="#pixel" alt="Pixel"/>
${List.generate(paragraphs, (index) => '<p>Paragraph $index. Stable FB2 reading across layout changes. 中文正文保持稳定位置。</p>').join()}
<section id="nested"><title><p>Nested section</p></title><p>Nested content.</p></section></section>
<section id="second"><title><p>Second section</p></title><p>Second body. <a l:href="#first">Return</a></p>
<table><tr><td>A</td><td>B</td></tr></table><p id="duplicate">One</p><p id="duplicate">Two</p>
<p><a l:href="#duplicate">Ambiguous</a><a l:href="https://example.org">External</a></p></section></body>
<body name="notes"><section id="note"><title><p>Note one</p></title><p>Footnote text. <a l:href="#reference">Back</a></p></section></body>
<binary id="pixel" content-type="image/gif">R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7</binary>
</FictionBook>'''),
);
