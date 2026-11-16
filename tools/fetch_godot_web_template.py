"""Fetch only the official Godot 4.6.3 single-threaded Web release template.

The complete export-template archive is over 1 GB. HTTP ranges avoid downloading
unrelated platforms; the selected archive member is checked against its ZIP CRC.
Interrupted member downloads can be resumed by rerunning this script.
"""
import binascii
import hashlib
import json
from pathlib import Path
import struct
import urllib.request
import zlib

URL = "https://github.com/godotengine/godot-builds/releases/download/4.6.3-stable/Godot_v4.6.3-stable_export_templates.tpz"
ARCHIVE_SIZE = 1255918323
MEMBER = "templates/web_nothreads_release.zip"
OUT = Path(__file__).resolve().parents[1] / "artifacts" / "web-build" / "templates"
CHUNK = 4 * 1024 * 1024
download_url = URL


def read_range(start, end):
    global download_url
    request = urllib.request.Request(download_url, headers={
        "Range": f"bytes={start}-{end}", "User-Agent": "Godot-Web-export"
    })
    with urllib.request.urlopen(request, timeout=90) as response:
        expected = f"bytes {start}-{end}/{ARCHIVE_SIZE}"
        if response.status != 206 or response.headers.get("Content-Range") != expected:
            raise RuntimeError(f"Unexpected range: {response.status} {response.headers.get('Content-Range')}")
        download_url = response.url
        data = response.read(end - start + 2)
    if len(data) != end - start + 1:
        raise RuntimeError("Incomplete range")
    return data


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    target = OUT / Path(MEMBER).name
    provenance = OUT / "provenance.json"
    if target.is_file() and provenance.is_file():
        record = json.loads(provenance.read_text(encoding="utf-8"))
        data = target.read_bytes()
        if (record.get("source") == URL and record.get("member") == MEMBER
                and record.get("size") == len(data)
                and record.get("sha256") == hashlib.sha256(data).hexdigest()):
            print(f"Using verified cached template: {target}")
            return
    tail = read_range(ARCHIVE_SIZE - 65557, ARCHIVE_SIZE - 1)
    offset = tail.rfind(b"PK\x05\x06")
    if offset < 0:
        raise RuntimeError("ZIP central directory not found")
    _, disk, central_disk, disk_count, total, size, start, _ = struct.unpack_from("<4s4H2IH", tail, offset)
    if disk or central_disk or disk_count != total:
        raise RuntimeError("Unsupported multipart ZIP")
    directory = read_range(start, start + size - 1)
    offset = 0
    entry = None
    for _ in range(total):
        header = struct.unpack_from("<4s6H3I5H2I", directory, offset)
        if header[0] != b"PK\x01\x02":
            raise RuntimeError("Invalid ZIP directory entry")
        name_size, extra_size, comment_size = header[10:13]
        name = directory[offset + 46:offset + 46 + name_size].decode("utf-8")
        offset += 46 + name_size + extra_size + comment_size
        if name == MEMBER:
            entry = header
            break
    if entry is None:
        raise RuntimeError(f"Template not found: {MEMBER}")
    flags, method, crc, compressed_size, uncompressed_size, local_start = entry[3], entry[4], entry[7], entry[8], entry[9], entry[16]
    if flags & 1 or method not in (0, 8):
        raise RuntimeError("Unsupported ZIP compression")
    if target.exists():
        data = target.read_bytes()
        if len(data) == uncompressed_size and binascii.crc32(data) == crc:
            print(f"Using cached template: {target}")
            return
        raise RuntimeError(f"Existing template failed ZIP integrity check: {target}")
    local = struct.unpack("<4s5H3I2H", read_range(local_start, local_start + 29))
    if local[0] != b"PK\x03\x04":
        raise RuntimeError("Invalid local ZIP entry")
    start = local_start + 30 + local[-2] + local[-1]
    partial = OUT / "web_nothreads_release.compressed.part"
    done = partial.stat().st_size if partial.exists() else 0
    if done > compressed_size:
        raise RuntimeError(f"Unexpected partial file size: {partial}")
    print(f"Fetching {MEMBER}: {compressed_size:,} bytes; resuming at {done:,}", flush=True)
    with partial.open("ab") as stream:
        while done < compressed_size:
            end = min(done + CHUNK, compressed_size)
            stream.write(read_range(start + done, start + end - 1))
            stream.flush()
            done = end
            print(f"Downloaded {done:,} / {compressed_size:,}", flush=True)
    compressed = partial.read_bytes()
    data = zlib.decompress(compressed, -15) if method == 8 else compressed
    if len(data) != uncompressed_size or binascii.crc32(data) != crc:
        raise RuntimeError("Template ZIP integrity check failed; partial file retained")
    target.write_bytes(data)
    partial.unlink()
    record = {"source": URL, "member": MEMBER, "version": "4.6.3.stable", "size": len(data),
              "crc32": f"{crc:08x}", "sha256": hashlib.sha256(data).hexdigest()}
    (OUT / "provenance.json").write_text(json.dumps(record, indent=2), encoding="utf-8")
    print(json.dumps(record), flush=True)


if __name__ == "__main__":
    main()
