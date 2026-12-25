"""Unit tests for the official HadeethEnc SQLite download helper."""

from __future__ import annotations

import importlib.util
import io
import sqlite3
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path

_MODULE_PATH = Path(__file__).resolve().parent / "fetch_hadeethenc_sqlite.py"
_SPEC = importlib.util.spec_from_file_location(
    "fetch_hadeethenc_sqlite", _MODULE_PATH
)
assert _SPEC is not None and _SPEC.loader is not None
fetcher = importlib.util.module_from_spec(_SPEC)
sys.modules[_SPEC.name] = fetcher
_SPEC.loader.exec_module(fetcher)


class HadeethEncDownloadTests(unittest.TestCase):
    def test_accepts_direct_sqlite_payload(self) -> None:
        payload = fetcher.SQLITE_HEADER + b"test-database"
        self.assertEqual(fetcher.extract_sqlite(payload, "ar"), payload)

    def test_extracts_sqlite_member_even_without_file_extension(self) -> None:
        payload = fetcher.SQLITE_HEADER + b"test-database"
        stream = io.BytesIO()
        with zipfile.ZipFile(stream, "w", compression=zipfile.ZIP_DEFLATED) as archive:
            archive.writestr("download/content.bin", payload)
            archive.writestr("README.txt", "official download")
        self.assertEqual(fetcher.extract_sqlite(stream.getvalue(), "en"), payload)

    def test_rejects_zip_without_sqlite_database(self) -> None:
        stream = io.BytesIO()
        with zipfile.ZipFile(stream, "w") as archive:
            archive.writestr("README.txt", "not a database")
        with self.assertRaises(fetcher.DownloadError):
            fetcher.extract_sqlite(stream.getvalue(), "ar")

    def test_rejects_html_interstitial(self) -> None:
        with self.assertRaises(fetcher.DownloadError):
            fetcher.extract_sqlite(b"<!doctype html><html>denied</html>", "en")

    def test_validates_sqlite_integrity_and_required_schema(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "fixture.sqlite"
            connection = sqlite3.connect(path)
            try:
                connection.executescript(
                    """
                    CREATE TABLE categories (id INTEGER, title TEXT, parent_id INTEGER, num INTEGER);
                    CREATE TABLE hadeeths (
                      id INTEGER, title TEXT, hadeeth TEXT, explanation TEXT,
                      grade TEXT, attribution TEXT
                    );
                    CREATE TABLE category_hadeeth (
                      id INTEGER, category_id INTEGER, hadeeth_id INTEGER
                    );
                    INSERT INTO categories VALUES (1, 'باب', 0, 1);
                    INSERT INTO hadeeths VALUES (1, NULL, 'نص الحديث', NULL, NULL, NULL);
                    INSERT INTO category_hadeeth VALUES (1, 1, 1);
                    """
                )
                connection.commit()
            finally:
                connection.close()
            counts = fetcher.validate_sqlite(path.read_bytes(), "ar")
        self.assertEqual(counts["hadiths"], 1)
        self.assertEqual(counts["categories"], 1)
        self.assertEqual(counts["categoryMappings"], 1)


if __name__ == "__main__":
    unittest.main()
