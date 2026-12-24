#!/usr/bin/env python3
"""Download the official HadeethEnc SQLite files into an ignored build directory.

The public Git repository must never contain the downloaded database files.
The official download page is the source of the links and terms; this script
uses the stable SQLite download endpoints linked for Arabic and English.
"""

from __future__ import annotations

import argparse
import hashlib
import io
import os
import sqlite3
import sys
import urllib.error
import urllib.request
import zipfile
from pathlib import Path
from typing import Any

DOWNLOAD_PAGE = "https://hadeethenc.com/en/home#downloads"
DOWNLOAD_URLS = {
    "ar": "https://hadeethenc.com/ar/browse/download/ar/sqlite",
    "en": "https://hadeethenc.com/ar/browse/download/en/sqlite",
}
MAX_DOWNLOAD_BYTES = 128 * 1024 * 1024
SQLITE_HEADER = b"SQLite format 3\x00"
REQUIRED_SCHEMA = {
    "categories": {"id", "title", "parent_id"},
    "hadeeths": {
        "id",
        "title",
        "hadeeth",
        "explanation",
        "grade",
        "attribution",
    },
    "category_hadeeth": {"id", "category_id", "hadeeth_id"},
}


class DownloadError(Exception):
    """A source download is unavailable or fails validation."""


def fetch_bytes(language: str) -> tuple[bytes, str, str]:
    url = DOWNLOAD_URLS[language]
    request = urllib.request.Request(
        url,
        headers={
            "User-Agent": "Noor-Content-Build/1.0 (+https://github.com/Gthruworldwide/noor)",
            "Accept": "application/octet-stream, application/zip, */*",
        },
    )
    try:
        with urllib.request.urlopen(request, timeout=120) as response:
            payload = response.read(MAX_DOWNLOAD_BYTES + 1)
            final_url = response.geturl()
            content_type = response.headers.get("Content-Type", "")
            status = getattr(response, "status", 200)
    except (urllib.error.URLError, TimeoutError, OSError) as exc:
        raise DownloadError(f"{language}: download failed from {url}: {exc}") from exc

    if status != 200:
        raise DownloadError(f"{language}: HTTP {status} from {final_url}")
    if not payload:
        raise DownloadError(f"{language}: source returned an empty file")
    if len(payload) > MAX_DOWNLOAD_BYTES:
        raise DownloadError(
            f"{language}: download exceeded {MAX_DOWNLOAD_BYTES} bytes"
        )
    return payload, final_url, content_type


def extract_sqlite(payload: bytes, language: str) -> bytes:
    if payload.startswith(SQLITE_HEADER):
        return payload

    stream = io.BytesIO(payload)
    if zipfile.is_zipfile(stream):
        with zipfile.ZipFile(stream) as archive:
            candidates = [
                info
                for info in archive.infolist()
                if not info.is_dir()
                and Path(info.filename).suffix.lower() in {".sqlite", ".sqlite3", ".db"}
            ]
            if len(candidates) != 1:
                names = [item.filename for item in candidates]
                raise DownloadError(
                    f"{language}: ZIP must contain exactly one SQLite database; "
                    f"found {names!r}"
                )
            info = candidates[0]
            if info.file_size <= 0 or info.file_size > MAX_DOWNLOAD_BYTES:
                raise DownloadError(
                    f"{language}: invalid SQLite member size {info.file_size}"
                )
            database = archive.read(info)
            if not database.startswith(SQLITE_HEADER):
                raise DownloadError(
                    f"{language}: ZIP member {info.filename!r} is not SQLite"
                )
            return database

    preview = payload[:80].decode("utf-8", errors="replace").replace("\n", " ")
    raise DownloadError(
        f"{language}: expected SQLite or ZIP from official download endpoint; "
        f"content type={preview!r}"
    )


def validate_sqlite(database: bytes, language: str) -> dict[str, Any]:
    import tempfile

    with tempfile.NamedTemporaryFile(suffix=".sqlite", delete=False) as handle:
        handle.write(database)
        temp_path = Path(handle.name)
    try:
        connection = sqlite3.connect(f"file:{temp_path.as_posix()}?mode=ro", uri=True)
        try:
            integrity = connection.execute("PRAGMA integrity_check").fetchone()
            if not integrity or integrity[0] != "ok":
                raise DownloadError(
                    f"{language}: SQLite integrity_check failed: {integrity!r}"
                )
            tables = {
                row[0]
                for row in connection.execute(
                    "SELECT name FROM sqlite_master WHERE type='table'"
                )
            }
            missing_tables = sorted(set(REQUIRED_SCHEMA) - tables)
            if missing_tables:
                raise DownloadError(
                    f"{language}: missing required tables {missing_tables!r}"
                )
            for table, required_columns in REQUIRED_SCHEMA.items():
                columns = {
                    row[1] for row in connection.execute(f"PRAGMA table_info({table})")
                }
                missing_columns = sorted(required_columns - columns)
                if missing_columns:
                    raise DownloadError(
                        f"{language}: {table} is missing columns {missing_columns!r}"
                    )
            counts = {
                "hadiths": connection.execute(
                    "SELECT COUNT(*) FROM hadeeths"
                ).fetchone()[0],
                "categories": connection.execute(
                    "SELECT COUNT(*) FROM categories"
                ).fetchone()[0],
                "categoryMappings": connection.execute(
                    "SELECT COUNT(*) FROM category_hadeeth"
                ).fetchone()[0],
            }
            if counts["hadiths"] <= 0 or counts["categories"] <= 0:
                raise DownloadError(f"{language}: database has no hadiths/categories")
            return counts
        finally:
            connection.close()
    except sqlite3.Error as exc:
        raise DownloadError(f"{language}: invalid SQLite database: {exc}") from exc
    finally:
        temp_path.unlink(missing_ok=True)


def write_atomic(path: Path, payload: bytes) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_name(path.name + ".tmp")
    try:
        temporary.write_bytes(payload)
        os.replace(temporary, path)
    finally:
        temporary.unlink(missing_ok=True)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Fetch official Arabic and English HadeethEnc SQLite downloads."
    )
    parser.add_argument(
        "--out-dir",
        type=Path,
        default=Path("build/hadeethenc"),
        help="Ignored temporary build directory (default: build/hadeethenc)",
    )
    args = parser.parse_args(argv)

    try:
        for language in ("ar", "en"):
            payload, final_url, content_type = fetch_bytes(language)
            database = extract_sqlite(payload, language)
            counts = validate_sqlite(database, language)
            path = args.out_dir / f"{language}.sqlite"
            write_atomic(path, database)
            digest = hashlib.sha256(database).hexdigest()
            print(
                f"{language}: downloaded and validated official SQLite "
                f"({len(database)} bytes, sha256={digest})"
            )
            print(
                f"  source={final_url}; content-type={content_type}; "
                f"hadiths={counts['hadiths']}; categories={counts['categories']}; "
                f"category-mappings={counts['categoryMappings']}"
            )
            print(f"  build-only path={path}")
        print(f"Official download page: {DOWNLOAD_PAGE}")
        print("No database files are written to tracked source paths.")
        return 0
    except DownloadError as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
