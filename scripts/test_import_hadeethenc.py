"""اختبارات وحدة لمستورد HadeethEnc: التحقق، dry-run، وعدم استنتاج الحقول،
والتراجع الآمن عند فشل الكتابة الذرّية.

التشغيل:
    py -3 -m unittest discover -s scripts -p "test_import_hadeethenc.py"
"""

from __future__ import annotations

import importlib.util
import json
import sqlite3
import sys
import tempfile
import unittest
from pathlib import Path
from typing import Any

_MODULE_PATH = Path(__file__).resolve().parent / "import_hadeethenc.py"
_SPEC = importlib.util.spec_from_file_location("import_hadeethenc", _MODULE_PATH)
assert _SPEC is not None and _SPEC.loader is not None
import_hadeethenc = importlib.util.module_from_spec(_SPEC)
sys.modules[_SPEC.name] = import_hadeethenc
_SPEC.loader.exec_module(import_hadeethenc)


def _create_fixture_db(
    path: Path,
    *,
    language: str,
    hadiths: list[tuple[Any, ...]],
    categories: list[tuple[int, str, int]] | None = None,
    mappings: list[tuple[int, int, int]] | None = None,
    enforce_hadith_primary_key: bool = True,
) -> None:
    path.unlink(missing_ok=True)
    connection = sqlite3.connect(path)
    id_definition = "INTEGER PRIMARY KEY" if enforce_hadith_primary_key else "INTEGER"
    try:
        connection.executescript(
            f"""
            CREATE TABLE categories (
                id INTEGER PRIMARY KEY,
                title TEXT,
                num INTEGER,
                parent_id INTEGER
            );
            CREATE TABLE hadeeths (
                id {id_definition},
                title TEXT,
                hadeeth TEXT,
                explanation TEXT,
                grade TEXT,
                attribution TEXT
            );
            CREATE TABLE category_hadeeth (
                id INTEGER PRIMARY KEY,
                category_id INTEGER,
                hadeeth_id INTEGER
            );
            """
        )
        if categories is None:
            categories = [(1, "الفقه" if language == "ar" else "Fiqh", 1, 0)]
        connection.executemany(
            "INSERT INTO categories (id, title, num, parent_id) VALUES (?, ?, ?, ?)",
            categories,
        )
        connection.executemany(
            "INSERT INTO hadeeths "
            "(id, title, hadeeth, explanation, grade, attribution) "
            "VALUES (?, ?, ?, ?, ?, ?)",
            hadiths,
        )
        if mappings is None:
            mappings = [
                (index + 1, categories[0][0], row[0])
                for index, row in enumerate(hadiths)
            ]
        connection.executemany(
            "INSERT INTO category_hadeeth (id, category_id, hadeeth_id) "
            "VALUES (?, ?, ?)",
            mappings,
        )
        connection.commit()
    finally:
        connection.close()


def _write_manifest(project_root: Path) -> Path:
    manifest_path = project_root / "assets/data/hadith/collections.json"
    manifest_path.parent.mkdir(parents=True, exist_ok=True)
    manifest_path.write_text(
        json.dumps(
            {
                "schemaVersion": 1,
                "sources": [
                    {
                        "id": "bukhari",
                        "name": "صحيح البخاري",
                        "url": "https://sunnah.com/bukhari",
                    }
                ],
                "collections": [
                    {
                        "id": "bukhari",
                        "titleAr": "صحيح البخاري",
                        "verified": False,
                    }
                ],
                "gradeGlossary": {"sahih": "صحيح"},
            },
            ensure_ascii=False,
            indent=2,
        )
        + "\n",
        encoding="utf-8",
    )
    return manifest_path


class ImportHadeethEncTests(unittest.TestCase):
    def setUp(self) -> None:
        self._temp = tempfile.TemporaryDirectory()
        self.root = Path(self._temp.name)
        self.ar_db = self.root / "ar.sqlite"
        self.en_db = self.root / "en.sqlite"
        _create_fixture_db(
            self.ar_db,
            language="ar",
            hadiths=[
                (1, "عنوان", "إنما الأعمال بالنيات", "شرح", "صحيح", "رواه البخاري"),
                (2, "عنوان ثان", "الدين النصيحة", "شرح ثان", "صحيح", "رواه مسلم"),
            ],
        )
        _create_fixture_db(
            self.en_db,
            language="en",
            hadiths=[
                (1, "Title", "Actions are but by intentions", "Explanation", "Sahih", "Al-Bukhari"),
            ],
        )
        self.project = self.root / "project"
        self.manifest_path = _write_manifest(self.project)

    def tearDown(self) -> None:
        self._temp.cleanup()

    def test_default_run_is_dry_and_writes_nothing(self) -> None:
        before = self.manifest_path.read_bytes()
        args = import_hadeethenc.parse_args(
            [
                "--ar-db",
                str(self.ar_db),
                "--en-db",
                str(self.en_db),
                "--project-root",
                str(self.project),
                "--snapshot-date",
                "2026-12-23",
            ]
        )
        self.assertEqual(import_hadeethenc.run(args), 0)
        self.assertFalse((self.project / "assets/data/hadith/ar/hadeethenc.json").exists())
        self.assertFalse((self.project / "assets/data/hadith/en/hadeethenc.json").exists())
        self.assertEqual(self.manifest_path.read_bytes(), before)

    def test_write_marks_verified_and_preserves_existing_entries(self) -> None:
        args = import_hadeethenc.parse_args(
            [
                "--ar-db",
                str(self.ar_db),
                "--en-db",
                str(self.en_db),
                "--project-root",
                str(self.project),
                "--snapshot-date",
                "2026-12-23",
                "--write",
                "--replace-existing",
            ]
        )
        self.assertEqual(import_hadeethenc.run(args), 0)

        for language, expected_count in (("ar", 2), ("en", 1)):
            archive = json.loads(
                (self.project / f"assets/data/hadith/{language}/hadeethenc.json").read_text(
                    encoding="utf-8"
                )
            )
            self.assertEqual(archive["source"], "HadeethEnc.com")
            self.assertEqual(archive["verified"], True)
            self.assertEqual(archive["hadithCount"], expected_count)
            self.assertEqual(archive["sourceSha256"], import_hadeethenc.sha256_file(
                self.ar_db if language == "ar" else self.en_db
            ))

        manifest = json.loads(self.manifest_path.read_text(encoding="utf-8"))
        ids = [item["id"] for item in manifest["sources"]]
        self.assertEqual(ids, ["bukhari", "hadeethenc"])
        self.assertEqual(manifest["sources"][1]["source"], "HadeethEnc.com")
        self.assertEqual(manifest["sources"][1]["verified"], True)
        collection_ids = [item["id"] for item in manifest["collections"]]
        self.assertEqual(collection_ids, ["bukhari", "hadeethenc"])
        self.assertEqual(manifest["collections"][1]["hadithCount"], 2)
        # The pre-existing stub remains untouched.
        self.assertEqual(manifest["collections"][0]["verified"], False)

    def test_count_change_requires_explicit_review(self) -> None:
        ar_archive, _ = import_hadeethenc.build_language_archive(
            self.ar_db, "ar", snapshot_date="2026-12-23"
        )
        en_archive, _ = import_hadeethenc.build_language_archive(
            self.en_db, "en", snapshot_date="2026-12-23"
        )
        manifest = json.loads(self.manifest_path.read_text(encoding="utf-8"))
        manifest["collections"].append(
            {"id": "hadeethenc", "hadithCount": 3, "enHadithCount": 1}
        )
        self.manifest_path.write_text(
            json.dumps(manifest, ensure_ascii=False), encoding="utf-8"
        )
        with self.assertRaises(import_hadeethenc.ImportValidationError):
            import_hadeethenc._check_source_counts(
                self.manifest_path,
                ar_archive,
                en_archive,
                allow_count_change=False,
            )
        import_hadeethenc._check_source_counts(
            self.manifest_path,
            ar_archive,
            en_archive,
            allow_count_change=True,
        )

    def test_missing_grade_attribution_and_explanation_stay_null(self) -> None:
        _create_fixture_db(
            self.ar_db,
            language="ar",
            hadiths=[(10, None, "نص الحديث فقط", None, None, None)],
        )
        archive, stats = import_hadeethenc.build_language_archive(
            self.ar_db, "ar", snapshot_date="2026-12-23"
        )
        entry = archive["chapters"][0]["hadiths"][0]
        self.assertEqual(entry["id"], 10)
        self.assertIsNone(entry["title"])
        self.assertIsNone(entry["grade"])
        self.assertIsNone(entry["attribution"])
        self.assertIsNone(entry["explanation"])
        self.assertEqual(stats["grade_missing"], 1)
        self.assertEqual(stats["attribution_missing"], 1)
        self.assertEqual(stats["explanation_missing"], 1)
        self.assertTrue(entry["searchText"])

    def test_rejects_empty_hadith_text(self) -> None:
        _create_fixture_db(
            self.ar_db,
            language="ar",
            hadiths=[(1, "عنوان", "   ", None, None, None)],
        )
        with self.assertRaises(import_hadeethenc.ImportValidationError):
            import_hadeethenc.build_language_archive(
                self.ar_db, "ar", snapshot_date="2026-12-23"
            )

    def test_rejects_broken_category_mapping(self) -> None:
        _create_fixture_db(
            self.ar_db,
            language="ar",
            hadiths=[(1, "عنوان", "نص عربي", None, None, None)],
            mappings=[(1, 999, 1)],
        )
        with self.assertRaises(import_hadeethenc.ImportValidationError):
            import_hadeethenc.build_language_archive(
                self.ar_db, "ar", snapshot_date="2026-12-23"
            )

    def test_rejects_duplicate_hadith_ids(self) -> None:
        _create_fixture_db(
            self.ar_db,
            language="ar",
            hadiths=[
                (1, "عنوان", "نص عربي", None, None, None),
                (1, "عنوان", "نص عربي آخر", None, None, None),
            ],
            mappings=[(1, 1, 1)],
            enforce_hadith_primary_key=False,
        )
        with self.assertRaises(import_hadeethenc.ImportValidationError):
            import_hadeethenc.build_language_archive(
                self.ar_db, "ar", snapshot_date="2026-12-23"
            )


class AtomicWriteRollbackTests(unittest.TestCase):
    def test_existing_outputs_require_replace_flag(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            path = root / "a.json"
            path.write_text('{"old": true}\n', encoding="utf-8")
            with self.assertRaises(import_hadeethenc.ImportValidationError):
                import_hadeethenc.write_outputs_atomically(
                    {path: '{"new": true}\n'}, allow_replace=False
                )
            self.assertEqual(path.read_text(encoding="utf-8"), '{"old": true}\n')

    def test_failed_verification_restores_every_previous_file(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            first = root / "first.json"
            second = root / "second.json"
            first.write_text('{"version": 1}\n', encoding="utf-8")
            second.write_text('{"version": 1}\n', encoding="utf-8")
            with self.assertRaises(ValueError):
                import_hadeethenc.write_outputs_atomically(
                    {
                        first: '{"version": 2}\n',
                        second: "not valid json",
                    },
                    allow_replace=True,
                )
            self.assertEqual(first.read_text(encoding="utf-8"), '{"version": 1}\n')
            self.assertEqual(second.read_text(encoding="utf-8"), '{"version": 1}\n')
            self.assertEqual(
                sorted(path.name for path in root.iterdir()),
                ["first.json", "second.json"],
            )

    def test_new_files_are_removed_when_rollback_happens(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            created = root / "created.json"
            broken = root / "broken.json"
            with self.assertRaises(ValueError):
                import_hadeethenc.write_outputs_atomically(
                    {created: '{"ok": true}\n', broken: "[broken"},
                    allow_replace=True,
                )
            self.assertFalse(created.exists())
            self.assertFalse(broken.exists())
            self.assertEqual(list(root.iterdir()), [])


if __name__ == "__main__":
    unittest.main()
