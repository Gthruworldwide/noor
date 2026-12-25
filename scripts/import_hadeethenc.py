#!/usr/bin/env python3
"""
مستورد/مدقّق حتمي لبيانات HadeethEnc (العربية والإنجليزية) لتطبيق «نور».

السلوك الافتراضي **فحص فقط** (dry-run): لا يكتب أي ملف. الكتابة تتطلب `--write`
صراحةً، واستبدال ملفات موجودة يتطلب `--replace-existing` إضافةً إلى `--write`.

قواعد غير قابلة للخرق في هذا السكربت:
- لا يُنشأ أي نص ديني ولا تُترجم النصوص آليًا؛ يُنسخ `hadeeth` و`title`
  و`explanation` و`grade` و`attribution` حرفيًا كما وردت في SQLite.
- لا تُستنتج درجة ولا يُملأ حقل مفقود: إن كانت `grade` فارغة أو NULL بقيت
  `null`، وكذلك `attribution` و`explanation` و`title`.
- يُرفض أي صف نصه الرئيسي `hadeeth` فارغ، أو معرّفه `id` غير صالح/مكرر، أو أي
  مرجع تصنيف/باب مكسور أو بلا عنوان.
- يُبنى فهرس بحث `searchText` منسوخ من `title + hadeeth` ومطبَّع في حقل مستقل
  للبحث فقط، أما النص المعروض فلا يُعدّل أبدًا.
- كل رابط مصدر HTTPS، والمخرجات تحمل `"source": "HadeethEnc.com"` و
  `"verified": true` صراحةً.
- تُحفظ ملفات `collections.json` الحالية ومصادرها ومصطلحات الدرجات؛ يُضاف/
  يُحدَّث فقط مصدر ومجموعة `hadeethenc`.
- لا يُغيَّر `kLocalHadithArchiveEnabled` من السكربت؛ التفعيل قرار واجهة موثّق في `lib/hadith/data/hadith_repository_impl.dart`.

مثال فحص آمن (الافتراضي):

    py -3 scripts/import_hadeethenc.py \
      --ar-db D:\\Noor_Datasets\\hadeethenc\\ar.sqlite \
      --en-db D:\\Noor_Datasets\\hadeethenc\\en.sqlite

في CI والإصدارات تُجلب الملفات مباشرةً من صفحة التنزيلات الرسمية:

    py -3 scripts/fetch_hadeethenc_sqlite.py --out-dir build/hadeethenc
    py -3 scripts/import_hadeethenc.py --ar-db build/hadeethenc/ar.sqlite \
      --en-db build/hadeethenc/en.sqlite --project-root . --write --replace-existing

يُرفض تغيّر عدد الأحاديث أو التصنيفات أو الأبواب مقارنةً بآخر بيان معتمد.
بعد مراجعة اللقطة الرسمية فقط، يمكن قبول التغيير صراحةً باستخدام
`--allow-count-change`.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import sqlite3
import sys
from dataclasses import dataclass
from datetime import date, datetime, timezone
from pathlib import Path
from typing import Any

SCRIPT_ROOT = Path(__file__).resolve().parents[1]
DEFAULT_PROJECT_ROOT = SCRIPT_ROOT
DEFAULT_AR_DB = Path(r"D:\Noor_Datasets\hadeethenc\ar.sqlite")
DEFAULT_EN_DB = Path(r"D:\Noor_Datasets\hadeethenc\en.sqlite")

SOURCE_NAME = "HadeethEnc.com"
SOURCE_URL = "https://hadeethenc.com"
SNAPSHOT_DATE = datetime.now(timezone.utc).date().isoformat()
SCHEMA_VERSION = 1
COLLECTION_ID = "hadeethenc"

AR_ASSET_RELATIVE = "assets/data/hadith/ar/hadeethenc.json"
EN_ASSET_RELATIVE = "assets/data/hadith/en/hadeethenc.json"
MANIFEST_RELATIVE = "assets/data/hadith/collections.json"

ARABIC_RE = re.compile(r"[\u0600-\u06FF]")
LATIN_RE = re.compile(r"[A-Za-z]")
CONTROL_RE = re.compile(r"[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]")
HARAKAT_RE = re.compile(r"[\u064B-\u065F\u0670\u06D6-\u06ED]")
WHITESPACE_RE = re.compile(r"\s+")
_ARABIC_NORMALIZATION = str.maketrans(
    {
        "آ": "ا",
        "أ": "ا",
        "إ": "ا",
        "ٱ": "ا",
        "ء": "ا",
        "ى": "ي",
        "ئ": "ي",
        "ؤ": "و",
        "ة": "ه",
    }
)

REQUIRED_SCHEMA: dict[str, dict[str, tuple[str, ...]]] = {
    "categories": ("id", "title", "parent_id"),
    "hadeeths": ("id", "title", "hadeeth", "explanation", "grade", "attribution"),
    "category_hadeeth": ("id", "category_id", "hadeeth_id"),
}


class ImportValidationError(Exception):
    """خطأ يمنع الاستيراد؛ لا تُكتب أي ملفات عند ظهوره."""


@dataclass(frozen=True)
class Category:
    id: int
    parent_id: int
    title: str


@dataclass(frozen=True)
class HadithRow:
    id: int
    title: str | None
    text: str
    explanation: str | None
    grade: str | None
    attribution: str | None


@dataclass(frozen=True)
class MappingRow:
    id: int
    category_id: int
    hadeeth_id: int


def utc_date_text(value: str) -> str:
    text = value.strip()
    try:
        parsed = date.fromisoformat(text)
    except ValueError as exc:
        raise ImportValidationError(
            f"--snapshot-date يجب أن يكون بصيغة YYYY-MM-DD: {value!r}"
        ) from exc
    if parsed.isoformat() != text:
        raise ImportValidationError(
            f"--snapshot-date يجب أن يكون بصيغة YYYY-MM-DD: {value!r}"
        )
    return text


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(65536), b""):
            digest.update(chunk)
    return digest.hexdigest()


def sha256_text(text: str) -> str:
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def dumps_json(payload: dict[str, Any]) -> str:
    return json.dumps(payload, ensure_ascii=False, indent=2) + "\n"


def normalize_search(text: str) -> str:
    """تطبيع البحث فقط؛ مطابق لقواعد ArabicText.normalize في Dart.

    لا يُستخدم هذا النص للعرض إطلاقًا، بل لفهرس البحث المحلي.
    """
    value = HARAKAT_RE.sub("", text)
    value = value.replace("\u0640", "")
    value = value.translate(_ARABIC_NORMALIZATION)
    value = value.lower()
    return WHITESPACE_RE.sub(" ", value).strip()


def _require_non_empty_text(value: Any, where: str) -> str:
    if not isinstance(value, str):
        raise ImportValidationError(f"{where}: يجب أن يكون نصًا.")
    if not value.strip():
        raise ImportValidationError(f"{where}: النص فارغ.")
    if CONTROL_RE.search(value):
        raise ImportValidationError(f"{where}: يحتوي محارف تحكم غير مسموحة.")
    return value


def _optional_verbatim(value: Any, where: str) -> str | None:
    """يحافظ على النص حرفيًا إن وُجد؛ الفارغ/المسافات/None تصبح null."""
    if value is None:
        return None
    if not isinstance(value, str):
        raise ImportValidationError(f"{where}: يجب أن يكون نصًا أو NULL.")
    if not value.strip():
        return None
    if CONTROL_RE.search(value):
        raise ImportValidationError(f"{where}: يحتوي محارف تحكم غير مسموحة.")
    return value


def _require_positive_int(value: Any, where: str) -> int:
    if isinstance(value, bool) or not isinstance(value, int):
        raise ImportValidationError(
            f"{where}: يجب أن يكون معرّفًا صحيحًا موجبًا، والقيمة {value!r}."
        )
    if value <= 0:
        raise ImportValidationError(
            f"{where}: يجب أن يكون معرّفًا صحيحًا موجبًا، والقيمة {value!r}."
        )
    return value


def _require_language_text(value: str, language: str, where: str) -> None:
    if language == "ar":
        if not ARABIC_RE.search(value):
            raise ImportValidationError(f"{where}: لا يحتوي أحرفًا عربية.")
    elif not LATIN_RE.search(value):
        raise ImportValidationError(f"{where}: لا يحتوي أحرفًا لاتينية.")


def _connect_read_only(path: Path) -> sqlite3.Connection:
    resolved = path.resolve()
    uri = resolved.as_uri() + "?mode=ro"
    try:
        connection = sqlite3.connect(uri, uri=True)
    except sqlite3.Error as exc:
        raise ImportValidationError(f"تعذّر فتح SQLite: {path}: {exc}") from exc
    connection.row_factory = sqlite3.Row
    return connection


def _validate_source_schema(connection: sqlite3.Connection, label: str) -> None:
    for table, required_columns in REQUIRED_SCHEMA.items():
        raw_columns = connection.execute(f"PRAGMA table_info({table})").fetchall()
        if not raw_columns:
            raise ImportValidationError(
                f"{label}: الجدول المطلوب '{table}' غير موجود."
            )
        columns = {row["name"] for row in raw_columns}
        missing = [column for column in required_columns if column not in columns]
        if missing:
            raise ImportValidationError(
                f"{label}: جدول '{table}' ينقصه الأعمدة: {', '.join(missing)}."
            )


def _load_categories(
    connection: sqlite3.Connection, language: str
) -> tuple[dict[int, Category], list[Category]]:
    rows = connection.execute(
        "SELECT id, title, parent_id FROM categories"
    ).fetchall()
    if not rows:
        raise ImportValidationError(f"{language}: جدول التصنيفات فارغ.")

    categories: dict[int, Category] = {}
    for row in rows:
        category_id = _require_positive_int(row["id"], f"{language}.categories.id")
        where = f"{language}.categories[{category_id}]"
        if category_id in categories:
            raise ImportValidationError(f"{where}: معرّف تصنيف مكرر.")
        title = _require_non_empty_text(row["title"], f"{where}.title")
        _require_language_text(title, language, f"{where}.title")
        parent_raw = row["parent_id"]
        if parent_raw is None:
            parent_id = 0
        else:
            parent_id = _require_positive_int(
                parent_raw, f"{where}.parent_id"
            ) if parent_raw != 0 else 0
        categories[category_id] = Category(
            id=category_id,
            parent_id=parent_id,
            title=title,
        )

    # التحقق من الآباء وعدم وجود دورات أو تصنيفات يتيمة.
    for category in categories.values():
        if category.parent_id == 0:
            continue
        if category.parent_id == category.id:
            raise ImportValidationError(
                f"{language}.categories[{category.id}]: التصنيف أب لنفسه."
            )
        if category.parent_id not in categories:
            raise ImportValidationError(
                f"{language}.categories[{category.id}]: parent_id="
                f"{category.parent_id} غير موجود."
            )

    def root_of(category_id: int) -> int:
        seen: set[int] = set()
        current = category_id
        while categories[current].parent_id != 0:
            if current in seen:
                raise ImportValidationError(
                    f"{language}.categories[{category_id}]: دورة في شجرة التصنيفات."
                )
            seen.add(current)
            current = categories[current].parent_id
        return current

    for category_id in categories:
        root_of(category_id)

    ordered = sorted(categories.values(), key=lambda item: item.id)
    return categories, ordered


def _load_hadiths(
    connection: sqlite3.Connection, language: str
) -> tuple[dict[int, HadithRow], list[HadithRow]]:
    rows = connection.execute(
        "SELECT id, title, hadeeth, explanation, grade, attribution FROM hadeeths"
    ).fetchall()
    if not rows:
        raise ImportValidationError(f"{language}: جدول الأحاديث فارغ.")

    by_id: dict[int, HadithRow] = {}
    for row in rows:
        hadith_id = _require_positive_int(row["id"], f"{language}.hadeeths.id")
        where = f"{language}.hadeeths[{hadith_id}]"
        if hadith_id in by_id:
            raise ImportValidationError(f"{where}: معرّف حديث مكرر.")
        full_text = _require_non_empty_text(row["hadeeth"], f"{where}.hadeeth")
        _require_language_text(full_text, language, f"{where}.hadeeth")
        title = _optional_verbatim(row["title"], f"{where}.title")
        if title is not None:
            _require_language_text(title, language, f"{where}.title")
        explanation = _optional_verbatim(
            row["explanation"], f"{where}.explanation"
        )
        # الحقول المنقولة حرفيًا؛ لا تُستنتج درجة ولا يُملأ تخريج مفقود.
        grade = _optional_verbatim(row["grade"], f"{where}.grade")
        attribution = _optional_verbatim(
            row["attribution"], f"{where}.attribution"
        )
        by_id[hadith_id] = HadithRow(
            id=hadith_id,
            title=title,
            text=full_text,
            explanation=explanation,
            grade=grade,
            attribution=attribution,
        )

    ordered = sorted(by_id.values(), key=lambda item: item.id)
    return by_id, ordered


def _load_mappings(connection: sqlite3.Connection, language: str) -> list[MappingRow]:
    rows = connection.execute(
        "SELECT id, category_id, hadeeth_id FROM category_hadeeth ORDER BY id"
    ).fetchall()
    mappings: list[MappingRow] = []
    seen_ids: set[int] = set()
    seen_pairs: set[tuple[int, int]] = set()
    for row in rows:
        mapping_id = _require_positive_int(
            row["id"], f"{language}.category_hadeeth.id"
        )
        if mapping_id in seen_ids:
            raise ImportValidationError(
                f"{language}.category_hadeeth[{mapping_id}]: معرّف ربط مكرر."
            )
        seen_ids.add(mapping_id)
        category_id = _require_positive_int(
            row["category_id"], f"{language}.category_hadeeth[{mapping_id}].category_id"
        )
        hadith_id = _require_positive_int(
            row["hadeeth_id"], f"{language}.category_hadeeth[{mapping_id}].hadeeth_id"
        )
        pair = (category_id, hadith_id)
        if pair in seen_pairs:
            raise ImportValidationError(
                f"{language}.category_hadeeth[{mapping_id}]: ربط مكرر "
                f"(category_id={category_id}, hadeeth_id={hadith_id})."
            )
        seen_pairs.add(pair)
        mappings.append(
            MappingRow(id=mapping_id, category_id=category_id, hadeeth_id=hadith_id)
        )
    return mappings


def build_language_archive(
    path: Path,
    language: str,
    *,
    snapshot_date: str,
) -> tuple[dict[str, Any], dict[str, Any]]:
    """يقرأ قاعدة لغة واحدة ويتحقق منها ثم يبني تمثيل الأصل الموثّق."""
    if language not in {"ar", "en"}:
        raise ImportValidationError(f"لغة غير مدعومة: {language!r}")
    if not path.exists() or not path.is_file():
        raise ImportValidationError(f"ملف SQLite غير موجود: {path}")

    source_sha256 = sha256_file(path)
    connection = _connect_read_only(path)
    try:
        _validate_source_schema(connection, language)
        categories, ordered_categories = _load_categories(connection, language)
        hadiths_by_id, ordered_hadiths = _load_hadiths(connection, language)
        mappings = _load_mappings(connection, language)
    except sqlite3.Error as exc:
        raise ImportValidationError(
            f"{language}: خطأ قراءة SQLite في {path}: {exc}"
        ) from exc
    finally:
        connection.close()

    mapping_by_hadith: dict[int, list[int]] = {}
    for mapping in mappings:
        if mapping.category_id not in categories:
            raise ImportValidationError(
                f"{language}.category_hadeeth[{mapping.id}]: category_id="
                f"{mapping.category_id} غير موجود في التصنيفات."
            )
        if mapping.hadeeth_id not in hadiths_by_id:
            raise ImportValidationError(
                f"{language}.category_hadeeth[{mapping.id}]: hadeeth_id="
                f"{mapping.hadeeth_id} غير موجود في الأحاديث."
            )
        mapping_by_hadith.setdefault(mapping.hadeeth_id, []).append(
            mapping.category_id
        )

    def root_of(category_id: int) -> int:
        current = category_id
        while categories[current].parent_id != 0:
            current = categories[current].parent_id
        return current

    chapter_buckets: dict[int | None, list[dict[str, Any]]] = {}
    unclassified_count = 0
    for hadith in ordered_hadiths:
        category_ids = mapping_by_hadith.get(hadith.id, [])
        primary_category = category_ids[0] if category_ids else None
        chapter_key: int | None
        if primary_category is None:
            chapter_key = None
            unclassified_count += 1
        else:
            chapter_key = root_of(primary_category)
        search_joined = (
            f"{hadith.title}\n{hadith.text}" if hadith.title is not None else hadith.text
        )
        entry: dict[str, Any] = {
            "id": hadith.id,
            "title": hadith.title,
            "text": hadith.text,
            "explanation": hadith.explanation,
            "grade": hadith.grade,
            "attribution": hadith.attribution,
            "categoryId": primary_category,
            "categoryTitle": (
                categories[primary_category].title
                if primary_category is not None
                else None
            ),
            "categoryIds": category_ids,
            "searchText": normalize_search(search_joined),
        }
        chapter_buckets.setdefault(chapter_key, []).append(entry)

    root_ids = sorted(key for key in chapter_buckets if key is not None)
    unclassified_number = (max(root_ids) if root_ids else 0) + 1
    unclassified_title = "غير مصنّف" if language == "ar" else "Uncategorized"

    chapters: list[dict[str, Any]] = []
    for root_id in root_ids:
        root = categories[root_id]
        entries = chapter_buckets[root_id]
        if not entries:
            continue
        if not root.title.strip():
            raise ImportValidationError(
                f"{language}.categories[{root_id}]: عنوان باب فارغ."
            )
        chapters.append(
            {
                "number": root_id,
                "categoryId": root_id,
                "title": root.title,
                "unclassified": False,
                "hadiths": entries,
            }
        )
    if None in chapter_buckets:
        chapters.append(
            {
                "number": unclassified_number,
                "categoryId": None,
                "title": unclassified_title,
                "unclassified": True,
                "hadiths": chapter_buckets[None],
            }
        )

    # تحقق نهائي من البنية قبل الإرجاع.
    seen_hadith_ids: set[int] = set()
    total_entries = 0
    for chapter in chapters:
        if not chapter["title"].strip():
            raise ImportValidationError(f"{language}: باب بلا عنوان.")
        if not chapter["hadiths"]:
            raise ImportValidationError(
                f"{language}: الباب {chapter['number']} بلا أحاديث."
            )
        for entry in chapter["hadiths"]:
            if entry["id"] in seen_hadith_ids:
                raise ImportValidationError(
                    f"{language}: الحديث {entry['id']} مكرر في المخرج."
                )
            seen_hadith_ids.add(entry["id"])
            if not entry["text"].strip():
                raise ImportValidationError(
                    f"{language}: الحديث {entry['id']} نصه فارغ في المخرج."
                )
            total_entries += 1
    if total_entries != len(ordered_hadiths):
        raise ImportValidationError(
            f"{language}: عدد الأحاديث في المخرج ({total_entries}) "
            f"لا يساوي عدد المصدر ({len(ordered_hadiths)})."
        )

    grade_missing = sum(1 for item in ordered_hadiths if item.grade is None)
    attribution_missing = sum(
        1 for item in ordered_hadiths if item.attribution is None
    )
    explanation_missing = sum(
        1 for item in ordered_hadiths if item.explanation is None
    )
    archive: dict[str, Any] = {
        "schemaVersion": SCHEMA_VERSION,
        "source": SOURCE_NAME,
        "sourceUrl": SOURCE_URL,
        "verified": True,
        "language": language,
        "snapshotDate": snapshot_date,
        "sourceSha256": source_sha256,
        "hadithCount": len(ordered_hadiths),
        "categoryCount": len(ordered_categories),
        "categoryMappingCount": len(mappings),
        "chapterCount": len(chapters),
        "unclassifiedCount": unclassified_count,
        "categories": [
            {
                "id": category.id,
                "parentId": category.parent_id,
                "title": category.title,
            }
            for category in ordered_categories
        ],
        "chapters": chapters,
    }
    stats = {
        "language": language,
        "source_path": str(path),
        "source_sha256": source_sha256,
        "hadith_count": len(ordered_hadiths),
        "category_count": len(ordered_categories),
        "mapping_count": len(mappings),
        "chapter_count": len(chapters),
        "unclassified_count": unclassified_count,
        "grade_missing": grade_missing,
        "attribution_missing": attribution_missing,
        "explanation_missing": explanation_missing,
    }
    return archive, stats


def update_manifest(
    manifest_path: Path,
    ar_archive: dict[str, Any],
    en_archive: dict[str, Any],
    *,
    snapshot_date: str,
) -> dict[str, Any]:
    """يضيف/يحدّث مصدر ومجموعة HadeethEnc في collections.json دون حذف غيرهما."""
    if not manifest_path.exists() or not manifest_path.is_file():
        raise ImportValidationError(f"بيان الحديث غير موجود: {manifest_path}")
    try:
        manifest = json.loads(manifest_path.read_text(encoding="utf-8-sig"))
    except (OSError, json.JSONDecodeError) as exc:
        raise ImportValidationError(
            f"تعذّرت قراءة {manifest_path}: {exc}"
        ) from exc
    if not isinstance(manifest, dict):
        raise ImportValidationError(f"{manifest_path}: الجذر ليس كائن JSON.")

    manifest.setdefault("schemaVersion", SCHEMA_VERSION)
    if not isinstance(manifest.get("gradeGlossary"), dict):
        raise ImportValidationError(
            f"{manifest_path}: gradeGlossary مفقود أو ليس كائنًا."
        )

    sources = manifest.setdefault("sources", [])
    if not isinstance(sources, list):
        raise ImportValidationError(f"{manifest_path}: 'sources' ليست قائمة.")

    source_entry: dict[str, Any] = {
        "id": COLLECTION_ID,
        "name": SOURCE_NAME,
        "arName": "الموسوعة الحديثية",
        "enName": SOURCE_NAME,
        "url": SOURCE_URL,
        "datasetUrl": "https://hadeethenc.com/en/home#downloads",
        "datasetVersion": f"snapshot-{snapshot_date}",
        "retrievedAt": snapshot_date,
        "arSourceSha256": ar_archive["sourceSha256"],
        "enSourceSha256": en_archive["sourceSha256"],
        "arHadithCount": ar_archive["hadithCount"],
        "enHadithCount": en_archive["hadithCount"],
        "verified": True,
        "source": SOURCE_NAME,
        "note": (
            "مستورد من ملفات SQLite الرسمية التي يوفرها HadeethEnc.com؛ "
            "تُحفظ النصوص والتصنيفات والحقول كما وردت، بما فيها الأحاديث "
            "غير المصنفة. تُجلب الملفات أثناء البناء ولا تُحفظ في Git العام."
        ),
    }
    existing_source_index = next(
        (
            index
            for index, item in enumerate(sources)
            if isinstance(item, dict) and item.get("id") == COLLECTION_ID
        ),
        None,
    )
    if existing_source_index is None:
        sources.append(source_entry)
    else:
        existing = sources[existing_source_index]
        if not isinstance(existing, dict):
            raise ImportValidationError(
                f"{manifest_path}: مدخل المصدر {COLLECTION_ID} ليس كائنًا."
            )
        for key, value in source_entry.items():
            existing[key] = value

    collections = manifest.setdefault("collections", [])
    if not isinstance(collections, list):
        raise ImportValidationError(f"{manifest_path}: 'collections' ليست قائمة.")

    collection_entry: dict[str, Any] = {
        "id": COLLECTION_ID,
        "sourceId": COLLECTION_ID,
        "titleAr": "الموسوعة الحديثية",
        "titleEn": SOURCE_NAME,
        "source": SOURCE_NAME,
        "verified": True,
        "arAsset": AR_ASSET_RELATIVE,
        "enAsset": EN_ASSET_RELATIVE,
        "chapterCount": ar_archive["chapterCount"],
        "hadithCount": ar_archive["hadithCount"],
        "enHadithCount": en_archive["hadithCount"],
        "languages": ["ar", "en"],
        "defaultLanguage": "ar",
        "sampleDataDisabled": True,
        "note": (
            "أرشيف HadeethEnc الرسمي؛ النصوص والتخريج والدرجة والتصنيفات "
            "منقولة كما وردت، والمحتوى مجاني للمستخدم ومتاح دون اتصال."
        ),
    }
    existing_collection_index = next(
        (
            index
            for index, item in enumerate(collections)
            if isinstance(item, dict) and item.get("id") == COLLECTION_ID
        ),
        None,
    )
    if existing_collection_index is None:
        collections.append(collection_entry)
    else:
        existing = collections[existing_collection_index]
        if not isinstance(existing, dict):
            raise ImportValidationError(
                f"{manifest_path}: مدخل المجموعة {COLLECTION_ID} ليس كائنًا."
            )
        for key, value in collection_entry.items():
            existing[key] = value

    return manifest


def _verify_written_archive(path: Path, expected_language: str) -> None:
    if not path.exists():
        raise ImportValidationError(f"ملف الأصل لم يُكتب: {path}")
    try:
        payload = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        raise ImportValidationError(
            f"فشل التحقق من الملف المكتوب {path}: {exc}"
        ) from exc
    if not isinstance(payload, dict):
        raise ImportValidationError(f"{path}: الجذر ليس كائن JSON.")
    if payload.get("source") != SOURCE_NAME:
        raise ImportValidationError(f"{path}: source غير صحيح.")
    if payload.get("verified") is not True:
        raise ImportValidationError(f"{path}: verified ليس true.")
    if payload.get("language") != expected_language:
        raise ImportValidationError(f"{path}: language غير متوقعة.")
    if not isinstance(payload.get("chapters"), list) or not payload["chapters"]:
        raise ImportValidationError(f"{path}: chapters فارغة.")


def _verify_written_manifest(path: Path) -> None:
    try:
        manifest = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        raise ImportValidationError(
            f"فشل التحقق من البيان المكتوب {path}: {exc}"
        ) from exc
    sources = manifest.get("sources") if isinstance(manifest, dict) else None
    collections = manifest.get("collections") if isinstance(manifest, dict) else None
    if not isinstance(sources, list) or not isinstance(collections, list):
        raise ImportValidationError(f"{path}: بنية البيان غير صالحة.")
    source_ok = any(
        isinstance(item, dict)
        and item.get("id") == COLLECTION_ID
        and item.get("source") == SOURCE_NAME
        and item.get("verified") is True
        for item in sources
    )
    collection_ok = any(
        isinstance(item, dict)
        and item.get("id") == COLLECTION_ID
        and item.get("source") == SOURCE_NAME
        and item.get("verified") is True
        for item in collections
    )
    if not source_ok or not collection_ok:
        raise ImportValidationError(
            f"{path}: مدخل HadeethEnc أو توثيقه مفقود بعد الكتابة."
        )


def write_outputs_atomically(
    outputs: dict[Path, str],
    *,
    allow_replace: bool,
) -> None:
    """يكتب كل الملفات بعد تجهيزها، ويسترجع النسخ القديمة عند أي فشل."""
    existing = [path for path in outputs if path.exists()]
    if existing and not allow_replace:
        joined = "، ".join(str(path) for path in existing)
        raise ImportValidationError(
            f"ملفات موجودة بالفعل: {joined}. أضف --replace-existing بعد المراجعة."
        )

    temporary: dict[Path, Path] = {}
    backups: dict[Path, Path] = {}
    placed: set[Path] = set()
    try:
        for path, text in outputs.items():
            path.parent.mkdir(parents=True, exist_ok=True)
            tmp = path.with_name(f".{path.name}.tmp")
            tmp.write_text(text, encoding="utf-8", newline="\n")
            temporary[path] = tmp
        for path in outputs:
            if path.exists():
                backup = path.with_name(f".{path.name}.bak")
                if backup.exists():
                    backup.unlink()
                path.replace(backup)
                backups[path] = backup
            temporary[path].replace(path)
            placed.add(path)

        # تحقق لاحق من الملفات الموضوعة قبل إزالة النسخ الاحتياطية.
        for path in outputs:
            if not path.exists():
                raise ImportValidationError(f"لم يُكتب الملف: {path}")
            json.loads(path.read_text(encoding="utf-8"))
    except Exception:
        for path in list(placed):
            try:
                path.unlink(missing_ok=True)
            except OSError:
                pass
        for path, backup in backups.items():
            try:
                if backup.exists():
                    backup.replace(path)
            except OSError:
                pass
        for tmp in temporary.values():
            try:
                tmp.unlink(missing_ok=True)
            except OSError:
                pass
        raise
    else:
        for backup in backups.values():
            backup.unlink(missing_ok=True)


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description=(
            "يفحص ويحوّل بيانات HadeethEnc العربية والإنجليزية إلى أصول JSON "
            "موثّقة. الوضع الافتراضي فحص فقط (dry-run)."
        )
    )
    parser.add_argument(
        "--ar-db",
        type=Path,
        default=DEFAULT_AR_DB,
        help=f"مسار قاعدة HadeethEnc العربية (افتراضي: {DEFAULT_AR_DB})",
    )
    parser.add_argument(
        "--en-db",
        type=Path,
        default=DEFAULT_EN_DB,
        help=f"مسار قاعدة HadeethEnc الإنجليزية (افتراضي: {DEFAULT_EN_DB})",
    )
    parser.add_argument(
        "--project-root",
        type=Path,
        default=DEFAULT_PROJECT_ROOT,
        help="جذر مشروع نور",
    )
    parser.add_argument(
        "--snapshot-date",
        default=SNAPSHOT_DATE,
        help=f"تاريخ لقطة المصدر YYYY-MM-DD (افتراضي: {SNAPSHOT_DATE})",
    )
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument(
        "--dry-run",
        action="store_true",
        help="فحص فقط دون كتابة (الافتراضي)",
    )
    mode.add_argument(
        "--write",
        action="store_true",
        help="كتابة الأصول والبيان فعليًا بعد نجاح الفحص",
    )
    parser.add_argument(
        "--allow-count-change",
        action="store_true",
        help="قبول تغيير عدد الأحاديث بعد مراجعة اللقطة الرسمية",
    )
    parser.add_argument(
        "--replace-existing",
        action="store_true",
        help="السماح باستبدال الملفات الموجودة؛ يتطلب --write",
    )
    return parser.parse_args(argv)


def _check_source_counts(
    manifest_path: Path,
    ar_archive: dict[str, Any],
    en_archive: dict[str, Any],
    *,
    allow_count_change: bool,
) -> None:
    """Require an explicit review when upstream record totals change."""
    if not manifest_path.exists():
        return
    try:
        manifest = json.loads(manifest_path.read_text(encoding="utf-8-sig"))
    except (OSError, json.JSONDecodeError) as exc:
        raise ImportValidationError(
            f"تعذّرت قراءة بيان الأعداد السابق {manifest_path}: {exc}"
        ) from exc
    collections = manifest.get("collections") if isinstance(manifest, dict) else None
    if not isinstance(collections, list):
        raise ImportValidationError(f"{manifest_path}: collections ليست قائمة.")
    previous = next(
        (
            item for item in collections
            if isinstance(item, dict) and item.get("id") == COLLECTION_ID
        ),
        None,
    )
    if previous is None:
        return
    checks = (
        ("hadithCount", ar_archive["hadithCount"]),
        ("enHadithCount", en_archive["hadithCount"]),
        ("chapterCount", ar_archive["chapterCount"]),
        ("enChapterCount", en_archive["chapterCount"]),
        ("categoryCount", ar_archive["categoryCount"]),
        ("enCategoryCount", en_archive["categoryCount"]),
    )
    changes = []
    for field, new_value in checks:
        old_value = previous.get(field)
        if old_value is not None and old_value != new_value:
            changes.append(f"{field} {old_value!r} -> {new_value}")
    if changes and not allow_count_change:
        raise ImportValidationError(
            "تغيّرت أعداد الأحاديث أو التصنيفات أو الأبواب مقارنة باللقطة "
            "المعتمدة: "
            + ", ".join(changes)
            + ". راجع ملفات المصدر الرسمية ثم أعد التشغيل مع "
            "--allow-count-change لقبول التغيير صراحةً."
        )


def run(args: argparse.Namespace) -> int:
    snapshot_date = utc_date_text(args.snapshot_date)
    if args.replace_existing and not args.write:
        raise ImportValidationError("--replace-existing يتطلب --write.")
    write_mode = bool(args.write)

    ar_archive, ar_stats = build_language_archive(
        args.ar_db, "ar", snapshot_date=snapshot_date
    )
    en_archive, en_stats = build_language_archive(
        args.en_db, "en", snapshot_date=snapshot_date
    )

    manifest_path = args.project_root / MANIFEST_RELATIVE
    _check_source_counts(
        manifest_path,
        ar_archive,
        en_archive,
        allow_count_change=bool(args.allow_count_change),
    )
    manifest = update_manifest(
        manifest_path, ar_archive, en_archive, snapshot_date=snapshot_date
    )

    ar_text = dumps_json(ar_archive)
    en_text = dumps_json(en_archive)
    manifest_text = dumps_json(manifest)

    ar_out = args.project_root / AR_ASSET_RELATIVE
    en_out = args.project_root / EN_ASSET_RELATIVE

    print("📊 تقرير فحص HadeethEnc:")
    for stats in (ar_stats, en_stats):
        label = "العربية" if stats["language"] == "ar" else "الإنجليزية"
        print(f"\n[{label}] {stats['source_path']}")
        print(f"  • SHA-256 للمصدر: {stats['source_sha256']}")
        print(
            "  • الأحاديث: "
            f"{stats['hadith_count']} | التصنيفات: {stats['category_count']} "
            f"| الروابط: {stats['mapping_count']}"
        )
        print(
            f"  • الأبواب: {stats['chapter_count']} "
            f"| غير مصنّف في المصدر: {stats['unclassified_count']}"
        )
        print(
            "  • حقول مفقودة: "
            f"درجة={stats['grade_missing']} | "
            f"تخريج={stats['attribution_missing']} | "
            f"شرح={stats['explanation_missing']} (تبقى null بلا استنتاج)"
        )
        size_mb = len((ar_text if stats["language"] == "ar" else en_text).encode("utf-8")) / 1024 / 1024
        out_path = ar_out if stats["language"] == "ar" else en_out
        print(f"  • الأصل: {out_path} ({size_mb:.2f} MB)")

    if not write_mode:
        print(
            "\n✅ الفحص ناجح — لم تُكتب أي ملفات (dry-run). "
            "أعد التشغيل مع --write للكتابة."
        )
        return 0

    outputs = {
        ar_out: ar_text,
        en_out: en_text,
        manifest_path: manifest_text,
    }
    write_outputs_atomically(
        outputs,
        allow_replace=bool(args.replace_existing),
    )

    # تحقق نهائي بعد الكتابة؛ أي خطأ هنا يُظهر فشلًا صريحًا.
    _verify_written_archive(ar_out, "ar")
    _verify_written_archive(en_out, "en")
    _verify_written_manifest(manifest_path)

    print("\n✅ كُتبت الأصول وتم التحقق منها:")
    print(f"  • {ar_out} (SHA-256: {sha256_text(ar_text)})")
    print(f"  • {en_out} (SHA-256: {sha256_text(en_text)})")
    print(f"  • {manifest_path}")
    print(
        "ℹ️  kLocalHadithArchiveEnabled يبقى كما هو في الكود؛ هذا السكربت "
        "لا يغيّر قرار التفعيل في الواجهة."
    )
    return 0


def main(argv: list[str] | None = None) -> int:
    args = parse_args(sys.argv[1:] if argv is None else argv)
    try:
        return run(args)
    except ImportValidationError as exc:
        print(f"⛔ فشل الاستيراد: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
