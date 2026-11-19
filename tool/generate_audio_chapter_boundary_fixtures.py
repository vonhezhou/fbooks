"""Regenerate boundary samples from the repository's self-generated AAC fixture.

Run from any directory with Python 3 and FFmpeg installed. Neither the app nor
its tests require FFmpeg. Only the small, known 32-bit fixture boxes are handled.
"""
from pathlib import Path
import struct
import subprocess

ROOT = Path(__file__).resolve().parents[1]
FIXTURES = ROOT / "test/fixtures/audio"
SOURCE = FIXTURES / "chapters.m4b"


def boxes(data):
    offset = 0
    while offset < len(data):
        size, kind = struct.unpack_from(">I4s", data, offset)
        if size < 8 or offset + size > len(data):
            raise ValueError("Unexpected source fixture box")
        yield kind, data[offset + 8:offset + size]
        offset += size


def box(kind, data):
    return struct.pack(">I4s", len(data) + 8, kind) + data


def complex_chapter_edits(data, movie_scale, path=()):
    result = []
    for kind, payload in boxes(data):
        if kind == b"trak":
            mdia = next(value for tag, value in boxes(payload) if tag == b"mdia")
            handler = next(value for tag, value in boxes(mdia) if tag == b"hdlr")
            if handler[8:12] != b"soun":
                payload = complex_chapter_edits(payload, movie_scale, path + (b"chapter",))
        elif kind in (b"moov", b"edts", b"udta"):
            payload = complex_chapter_edits(payload, movie_scale, path + (kind,))
        elif kind == b"mvhd" or (kind == b"tkhd" and b"chapter" in path):
            if payload[0] != 0:
                raise ValueError("Unexpected source fixture header version")
            offset = 16 if kind == b"mvhd" else 20
            updated = bytearray(payload)
            duration = struct.unpack_from(">I", payload, offset)[0]
            struct.pack_into(">I", updated, offset, duration + movie_scale)
            payload = bytes(updated)
        elif kind == b"elst" and b"chapter" in path:
            if payload[0] != 0 or struct.unpack_from(">I", payload, 4)[0] != 1:
                raise ValueError("Unexpected source fixture edit list")
            duration = struct.unpack_from(">I", payload, 8)[0]
            # Two valid rate-1 edits: empty lead-in, then the original media.
            payload = (bytes(4) + struct.pack(">I", 2)
                       + struct.pack(">IiI", movie_scale, -1, 0x10000)
                       + struct.pack(">IiI", duration, 0, 0x10000))
        elif kind == b"chpl":
            # Force the unsupported QuickTime path, without a Nero fallback.
            kind = b"free"
        result.append(box(kind, payload))
    return b"".join(result)


def main():
    source = SOURCE.read_bytes()
    # moov follows mdat in this fixture, so enlarging its edit list does not
    # move any media offsets. Refuse a different layout instead of guessing.
    kinds = [kind for kind, _ in boxes(source)]
    if kinds.index(b"moov") < kinds.index(b"mdat"):
        raise ValueError("Source fixture must put moov after mdat")
    moov = next(value for kind, value in boxes(source) if kind == b"moov")
    mvhd = next(value for kind, value in boxes(moov) if kind == b"mvhd")
    if mvhd[0] != 0:
        raise ValueError("Unexpected source fixture movie header")
    movie_scale = struct.unpack_from(">I", mvhd, 12)[0]
    if movie_scale == 0:
        raise ValueError("Invalid source fixture movie timescale")
    (FIXTURES / "chapters-complex-edits.m4b").write_bytes(
        complex_chapter_edits(source, movie_scale))
    subprocess.run([
        "ffmpeg", "-hide_banner", "-loglevel", "error", "-y",
        "-i", str(SOURCE), "-map", "0:a", "-map_chapters", "0", "-c", "copy",
        "-movflags", "+frag_keyframe+empty_moov+default_base_moof",
        str(FIXTURES / "chapters-fragmented.m4b"),
    ], check=True)


if __name__ == "__main__":
    main()
