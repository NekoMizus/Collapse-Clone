"""Export the forest_tiles.aseprite slices as four-entry, 2-bit indexed PNGs."""

from pathlib import Path
import struct
import subprocess
import tempfile
import zlib

ART = Path(__file__).resolve().parents[1]
SOURCE = ART / "source" / "overworld" / "forest_tiles.aseprite"
OUTPUT = ART.parent / "assets" / "overworld" / "alderfall"
ACCENTS = {
    "meadow": "38b818",
    "trail": "c09038",
    "grove": "287000",
    "stone": "686868",
    "flowers": "f39bae",
    "log_cabin": "785018",
    "timber_cottage": "406898",
}


def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))


def encode_slice(path, accent):
    width, height = struct.unpack_from(">II", path.read_bytes(), 16)
    if width % 16 or height % 16:
        raise ValueError(f"{path.stem} must contain whole 16-pixel cells")

    palette = [bytes.fromhex(rgb) for rgb in ("000000", "000001", "f89850", accent)]
    opaque = {rgb + b"\xff": idx for idx, rgb in enumerate(palette) if idx}
    raw = subprocess.check_output(["magick", str(path), "-depth", "8", "rgba:-"])
    indices = bytearray()
    for i in range(0, len(raw), 4):
        pixel = raw[i:i + 4]
        if pixel[3] == 0:
            indices.append(0)
        elif pixel in opaque:
            indices.append(opaque[pixel])
        else:
            x, y = (i // 4) % width, (i // 4) // width
            raise ValueError(f"{path.stem} has an off-palette pixel {pixel.hex()} at ({x}, {y})")

    rows = bytearray()
    for y in range(height):
        rows.append(0)  # PNG filter byte for this scanline.
        for x in range(0, width, 4):
            start = y * width + x
            a, b, c, d = indices[start:start + 4]
            rows.append((a << 6) | (b << 4) | (c << 2) | d)

    header = struct.pack(">IIBBBBB", width, height, 2, 3, 0, 0, 0)
    return b"".join((
        b"\x89PNG\r\n\x1a\n", chunk(b"IHDR", header), chunk(b"PLTE", b"".join(palette)),
        chunk(b"tRNS", b"\0"), chunk(b"IDAT", zlib.compress(rows, 9)), chunk(b"IEND", b""),
    ))


def main():
    exports = {}
    with tempfile.TemporaryDirectory() as work:
        for name, accent in ACCENTS.items():
            path = Path(work) / f"{name}.png"
            subprocess.run(["aseprite", "-b", str(SOURCE), "--slice", name, "--save-as", str(path)], check=True)
            exports[path.name] = encode_slice(path, accent)

    for name, data in exports.items():
        target = OUTPUT / name
        if not target.exists() or target.read_bytes() != data:
            target.write_bytes(data)


if __name__ == "__main__":
    main()
