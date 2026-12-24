#!/usr/bin/env python3
"""Build Noor's verified HadeethEnc archives from the official HadeethEnc API.

Safe by default: this script only downloads, validates, and reports. It writes
files only with --write; replacing existing archives additionally requires
--replace-existing. Count changes versus collections.json require the explicit
--allow-count-change flag.

The displayed hadith text, grade, attribution, explanation, and title are copied
verbatim from the API. No religious text is generated, translated, or graded.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request
from collections import defaultdict
from datetime import date
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[1]
API_BASE = "https://hadeethenc.com/api/v1"
SOURCE_NAME = "HadeethEnc.com"
SOURCE_URL = "https://hadeethenc.com"
COLLECTION_ID = "hadeethenc"
SCHEMA_VERSION = 1
LANGUAGES = ("ar", "en")
DEFAULT_PER_PAGE = 100
DETAIL_BATCH_SIZE = 40
USER_AGENT = "Noor-HadeethEnc-Importer/1.0 (+https://github.com/Gthruworldwide/noor)"

AR_ASSET = ROOT / "assets/data/hadith/ar/hadeethenc.json"
EN_ASSET = ROOT / "assets/data/hadith/en/hadeethenc.json"
MANIFEST = ROOT / "assets/data/hadith/collections.json"


class ImportErrorWithContext(RuntimeError):
    """A source or validation error that must stop archive generation."""


def require_object(value: Any, where: str) -> dict[str, Any]:
    if not isinstance(value, dict):
        raise ImportErrorWithContext(f"{where}: expected a JSON object")
    return value


def positive_int(value: Any, where: str) -> int:
    if isinstance(value, bool):
        raise ImportErrorWithContext(f"{where}: invalid integer {value!r}")
    try:
        parsed = int(value)
    except (TypeError, ValueError) as exc:
        raise ImportErrorWithContext(f"{where}: invalid integer {value!r}") from exc
    if parsed <= 0:
        raise ImportErrorWithContext(f"{where}: value must be positive")
    return parsed


def optional_text(value: Any, where: str) -> str | None:
    if value is None or value == "":
        return None
    if not isinstance(value, str):
        raise ImportErrorWithContext(f"{where}: expected text or null")
    if not value.strip():
        return None
    if re.search(r"[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]", value):
        raise ImportErrorWithContext(f"{where}: contains control characters")
    return value


def required_text(value: Any, where: str) -> str:
    result = optional_text(value, where)
    if result is None:
        raise ImportErrorWithContext(f"{where}: required text is empty")
    return result


def normalize_search(value: str) -> str:
    """Search-only normalization; never used for displayed religious text."""
    marks = re.compile(r"[\u064b-\u065f\u0670\u06d6-\u06ed]")
    value = marks.sub("", value).replace("\u0640", "")
    value = value.translate(str.maketrans({
        "آ": "ا", "أ": "ا", "إ": "ا", "ٱ": "ا", "ء": "ا",
        "ى": "ي", "ئ": "ي", "ؤ": "و", "ة": "ه",
    })).lower()
    return re.sub(r"\s+", " ", value).strip()


def request_json(
    path: str,
    params: dict[str, Any] | None = None,
    *,
    allow_not_found: bool = False,
) -> Any:
    query = urllib.parse.urlencode(params or {})
    url = f"{API_BASE}/{path.lstrip('/')}"
    if query:
        url += "?" + query
    last_error: Exception | None = None
    for attempt in range(5):
        request = urllib.request.Request(
            url,
            headers={"Accept": "application/json", "User-Agent": USER_AGENT},
        )
        try:
            with urllib.request.urlopen(request, timeout=45) as response:
                if response.status != 200:
                    raise ImportErrorWithContext(
                        f"HTTP {response.status} from {url}"
                    )
                raw = response.read()
            try:
                return json.loads(raw.decode("utf-8-sig"))
            except (UnicodeDecodeError, json.JSONDecodeError) as exc:
                raise ImportErrorWithContext(
                    f"Invalid JSON response from {url}: {exc}"
                ) from exc
        except urllib.error.HTTPError as exc:
            if exc.code == 404:
                if allow_not_found:
                    return None
                raise ImportErrorWithContext(f"HTTP 404 from {url}") from exc
            if exc.code not in (408, 425, 429, 500, 502, 503, 504):
                raise ImportErrorWithContext(
                    f"HTTP {exc.code} from {url}"
                ) from exc
            last_error = exc
            retry_after = exc.headers.get("Retry-After")
            delay = min(float(retry_after), 30.0) if retry_after and retry_after.isdigit() else min(2 ** attempt, 20)
        except (urllib.error.URLError, TimeoutError, OSError) as exc:
            last_error = exc
            delay = min(2 ** attempt, 20)
        if attempt < 4:
            time.sleep(delay)
    raise ImportErrorWithContext(f"Request failed after retries: {url}: {last_error}")


def unwrap_list(payload: Any, where: str) -> list[dict[str, Any]]:
    if isinstance(payload, list):
        raw = payload
    elif isinstance(payload, dict) and isinstance(payload.get("data"), list):
        raw = payload["data"]
    else:
        raise ImportErrorWithContext(f"{where}: expected a list or an object with data[]")
    return [require_object(item, f"{where}[{index}]") for index, item in enumerate(raw)]


def fetch_categories(language: str) -> tuple[dict[int, dict[str, Any]], list[int]]:
    payload = request_json("categories/list/", {"language": language})
    records = unwrap_list(payload, f"{language} categories")
    categories: dict[int, dict[str, Any]] = {}
    for index, row in enumerate(records):
        category_id = positive_int(row.get("id"), f"{language}.categories[{index}].id")
        if category_id in categories:
            raise ImportErrorWithContext(f"{language}: duplicate category id {category_id}")
        title = required_text(row.get("title"), f"{language}.categories[{category_id}].title")
        raw_parent = row.get("parent_id")
        parent_id = 0 if raw_parent in (None, 0, "0", "") else positive_int(
            raw_parent, f"{language}.categories[{category_id}].parent_id"
        )
        categories[category_id] = {
            "id": category_id,
            "parentId": parent_id,
            "title": title,
        }
    if not categories:
        raise ImportErrorWithContext(f"{language}: categories endpoint returned no categories")

    for category_id, category in categories.items():
        parent_id = category["parentId"]
        if parent_id and parent_id not in categories:
            raise ImportErrorWithContext(
                f"{language}: category {category_id} references missing parent {parent_id}"
            )

    def root_of(category_id: int) -> int:
        seen: set[int] = set()
        current = category_id
        while categories[current]["parentId"]:
            if current in seen:
                raise ImportErrorWithContext(f"{language}: cycle in category tree at {current}")
            seen.add(current)
            current = categories[current]["parentId"]
        return current

    for category_id in categories:
        root_of(category_id)
    roots = sorted(
        category_id for category_id, category in categories.items()
        if category["parentId"] == 0
    )
    if not roots:
        raise ImportErrorWithContext(f"{language}: category tree has no roots")
    return categories, roots


def fetch_category_hadith_ids(language: str, root_id: int, per_page: int) -> set[int]:
    first = request_json("hadeeths/list/", {
        "language": language,
        "category_id": root_id,
        "page": 1,
        "per_page": per_page,
    }, allow_not_found=True)
    # HadeethEnc documents HTTP 404 with an empty body for a category
    # that has no records in the requested language. Treat only this
    # first-page condition as an empty category; later-page 404s remain fatal.
    if first is None:
        print(f"  {language}: root {root_id} has no records (HTTP 404)")
        return set()
    if not isinstance(first, dict):
        raise ImportErrorWithContext(f"{language}: list response for root {root_id} is not an object")
    meta = require_object(first.get("meta"), f"{language}.list.meta")
    first_records = unwrap_list(first, f"{language} list root={root_id} page=1")
    try:
        last_page = int(meta.get("last_page", 1))
    except (TypeError, ValueError) as exc:
        raise ImportErrorWithContext(
            f"{language}.list.meta.last_page: invalid value {meta.get('last_page')!r}"
        ) from exc
    if last_page == 0 and not first_records:
        return set()
    if last_page < 1:
        raise ImportErrorWithContext(
            f"{language}.list.meta.last_page: must be positive for a non-empty result"
        )
    ids: set[int] = set()
    listed_rows = 0
    for page in range(1, last_page + 1):
        payload = first if page == 1 else request_json("hadeeths/list/", {
            "language": language,
            "category_id": root_id,
            "page": page,
            "per_page": per_page,
        })
        records = first_records if page == 1 else unwrap_list(
            payload, f"{language} list root={root_id} page={page}"
        )
        listed_rows += len(records)
        for index, row in enumerate(records):
            hadith_id = positive_int(
                row.get("id"), f"{language}.list[{root_id}][{page}][{index}].id"
            )
            if hadith_id in ids:
                raise ImportErrorWithContext(
                    f"{language}: duplicate hadith ID {hadith_id} within root {root_id}"
                )
            ids.add(hadith_id)
        if page > 1:
            page_meta = require_object(payload.get("meta"), f"{language}.list.meta")
            reported_last = positive_int(page_meta.get("last_page", 1), f"{language}.list.meta.last_page")
            if reported_last != last_page:
                raise ImportErrorWithContext(
                    f"{language}: pagination changed while reading root {root_id}"
                )
    total_items = meta.get("total_items")
    if total_items is not None:
        try:
            expected_rows = int(total_items)
        except (TypeError, ValueError) as exc:
            raise ImportErrorWithContext(
                f"{language}.list.meta.total_items: invalid value {total_items!r}"
            ) from exc
        if listed_rows != expected_rows:
            raise ImportErrorWithContext(
                f"{language}: root {root_id} returned {listed_rows} rows, "
                f"but API metadata reports {expected_rows}"
            )
    return ids


def fetch_all_hadith_ids(language: str, roots: list[int], per_page: int) -> set[int]:
    result: set[int] = set()
    for index, root_id in enumerate(roots, 1):
        ids = fetch_category_hadith_ids(language, root_id, per_page)
        print(f"  {language}: root {root_id} ({index}/{len(roots)}): {len(ids)} unique IDs")
        result.update(ids)
    if not result:
        raise ImportErrorWithContext(f"{language}: no hadith IDs found in root categories")
    return result


def extract_category_ids(raw: Any, where: str) -> list[int]:
    if raw is None:
        return []
    if not isinstance(raw, list):
        raise ImportErrorWithContext(f"{where}: categories must be a list")
    result: list[int] = []
    seen: set[int] = set()
    for index, item in enumerate(raw):
        if isinstance(item, dict):
            value = item.get("id")
        else:
            value = item
        category_id = positive_int(value, f"{where}[{index}]")
        if category_id not in seen:
            result.append(category_id)
            seen.add(category_id)
    return result


def fetch_details(language: str, hadith_ids: list[int]) -> dict[int, dict[str, Any]]:
    result: dict[int, dict[str, Any]] = {}
    for offset in range(0, len(hadith_ids), DETAIL_BATCH_SIZE):
        batch = hadith_ids[offset:offset + DETAIL_BATCH_SIZE]
        payload = request_json("hadeeths/multiple/", {
            "ids": ",".join(str(item) for item in batch),
            "language": language,
        })
        records = unwrap_list(payload, f"{language} multiple details")
        for index, row in enumerate(records):
            hadith_id = positive_int(row.get("id"), f"{language}.details[{index}].id")
            if hadith_id in result:
                raise ImportErrorWithContext(f"{language}: duplicate detail for hadith {hadith_id}")
            result[hadith_id] = row
        missing = set(batch) - set(result)
        if missing:
            preview = ", ".join(str(item) for item in sorted(missing)[:10])
            raise ImportErrorWithContext(
                f"{language}: API omitted {len(missing)} requested detail records "
                f"(e.g. {preview}); refusing an incomplete archive"
            )
        print(f"  {language}: detailed {min(offset + len(batch), len(hadith_ids))}/{len(hadith_ids)}")
    return result


def build_archive(language: str, categories: dict[int, dict[str, Any]],
                  hadith_ids: set[int], details: dict[int, dict[str, Any]],
                  snapshot_date: str) -> tuple[dict[str, Any], dict[str, Any]]:
    if set(details) != hadith_ids:
        raise ImportErrorWithContext(f"{language}: detail IDs do not exactly match list IDs")

    def root_of(category_id: int) -> int:
        if category_id not in categories:
            raise ImportErrorWithContext(
                f"{language}: hadith references unknown category {category_id}"
            )
        current = category_id
        seen: set[int] = set()
        while categories[current]["parentId"]:
            if current in seen:
                raise ImportErrorWithContext(f"{language}: category cycle at {current}")
            seen.add(current)
            current = categories[current]["parentId"]
        return current

    buckets: dict[int | None, list[dict[str, Any]]] = defaultdict(list)
    canonical_records: list[dict[str, Any]] = []
    for hadith_id in sorted(hadith_ids):
        row = details[hadith_id]
        text = required_text(row.get("hadeeth"), f"{language}.hadith[{hadith_id}].hadeeth")
        title = optional_text(row.get("title"), f"{language}.hadith[{hadith_id}].title")
        explanation = optional_text(row.get("explanation"), f"{language}.hadith[{hadith_id}].explanation")
        grade = optional_text(row.get("grade"), f"{language}.hadith[{hadith_id}].grade")
        attribution = optional_text(row.get("attribution"), f"{language}.hadith[{hadith_id}].attribution")
        category_ids = extract_category_ids(row.get("categories"), f"{language}.hadith[{hadith_id}].categories")
        for category_id in category_ids:
            if category_id not in categories:
                raise ImportErrorWithContext(
                    f"{language}: hadith {hadith_id} references unknown category {category_id}"
                )
        primary_category = category_ids[0] if category_ids else None
        chapter_id = root_of(primary_category) if primary_category is not None else None
        search_source = f"{title}\n{text}" if title else text
        entry: dict[str, Any] = {
            "id": hadith_id,
            "title": title,
            "text": text,
            "explanation": explanation,
            "grade": grade,
            "attribution": attribution,
            "categoryId": primary_category,
            "categoryTitle": categories[primary_category]["title"] if primary_category is not None else None,
            "categoryIds": category_ids,
            "searchText": normalize_search(search_source),
            # Preserve useful source fields even though the current reader does
            # not yet render them. Never reinterpret these fields.
            "hadeethIntro": optional_text(row.get("hadeeth_intro"), f"{language}.hadith[{hadith_id}].hadeeth_intro"),
            "reference": optional_text(row.get("reference"), f"{language}.hadith[{hadith_id}].reference"),
            "hints": row.get("hints"),
            "wordsMeanings": row.get("words_meanings"),
            "translations": row.get("translations"),
        }
        buckets[chapter_id].append(entry)
        canonical_records.append(row)

    root_ids = sorted(key for key in buckets if key is not None)
    unclassified_number = (max(root_ids) if root_ids else 0) + 1
    chapters: list[dict[str, Any]] = []
    for root_id in root_ids:
        entries = buckets[root_id]
        if not entries:
            continue
        chapters.append({
            "number": root_id,
            "categoryId": root_id,
            "title": categories[root_id]["title"],
            "unclassified": False,
            "hadiths": entries,
        })
    if None in buckets:
        chapters.append({
            "number": unclassified_number,
            "categoryId": None,
            "title": "غير مصنّف" if language == "ar" else "Uncategorized",
            "unclassified": True,
            "hadiths": buckets[None],
        })

    emitted_ids = [
        item["id"] for chapter in chapters for item in chapter["hadiths"]
    ]
    if len(emitted_ids) != len(set(emitted_ids)) or set(emitted_ids) != hadith_ids:
        raise ImportErrorWithContext(f"{language}: archive lost or duplicated hadith IDs")
    if not chapters or any(not chapter["hadiths"] for chapter in chapters):
        raise ImportErrorWithContext(f"{language}: archive contains an empty chapter")

    canonical = json.dumps(
        {"categories": categories, "hadiths": canonical_records},
        ensure_ascii=False, sort_keys=True, separators=(",", ":"),
    ).encode("utf-8")
    archive = {
        "schemaVersion": SCHEMA_VERSION,
        "source": SOURCE_NAME,
        "sourceUrl": SOURCE_URL,
        "verified": True,
        "language": language,
        "snapshotDate": snapshot_date,
        "sourceSha256": hashlib.sha256(canonical).hexdigest(),
        "hadithCount": len(emitted_ids),
        "categoryCount": len(categories),
        "chapterCount": len(chapters),
        "categories": [categories[key] for key in sorted(categories)],
        "chapters": chapters,
    }
    stats = {
        "language": language,
        "hadithCount": len(emitted_ids),
        "categoryCount": len(categories),
        "chapterCount": len(chapters),
        "unclassifiedCount": len(buckets.get(None, [])),
        "missingGrade": sum(1 for row in canonical_records if not optional_text(row.get("grade"), "grade")),
        "missingAttribution": sum(1 for row in canonical_records if not optional_text(row.get("attribution"), "attribution")),
    }
    return archive, stats


def update_manifest(manifest: dict[str, Any], ar: dict[str, Any],
                    en: dict[str, Any], snapshot_date: str) -> dict[str, Any]:
    result = json.loads(json.dumps(manifest, ensure_ascii=False))
    sources = result.get("sources")
    collections = result.get("collections")
    if not isinstance(sources, list) or not isinstance(collections, list):
        raise ImportErrorWithContext("collections.json must contain sources[] and collections[]")
    source = next((item for item in sources if isinstance(item, dict) and item.get("id") == COLLECTION_ID), None)
    collection = next((item for item in collections if isinstance(item, dict) and item.get("id") == COLLECTION_ID), None)
    if source is None or collection is None:
        raise ImportErrorWithContext("collections.json is missing the HadeethEnc source or collection")
    source.update({
        "name": SOURCE_NAME,
        "arName": "الموسوعة الحديثية",
        "enName": SOURCE_NAME,
        "url": SOURCE_URL,
        "datasetUrl": "https://hadeethenc.com/en/home#downloads",
        "datasetVersion": f"snapshot-{snapshot_date}",
        "retrievedAt": snapshot_date,
        "verified": True,
        "quarantined": False,
        "source": SOURCE_NAME,
        "note": "مستورد من واجهة HadeethEnc API الرسمية؛ النصوص والدرجات والحقول المنقولة محفوظة كما وردت دون توليد أو ترجمة آلية.",
    })
    collection.update({
        "sourceId": COLLECTION_ID,
        "source": SOURCE_NAME,
        "verified": True,
        "quarantined": False,
        "chapterCount": ar["chapterCount"],
        "hadithCount": ar["hadithCount"],
        "enHadithCount": en["hadithCount"],
        "languages": list(LANGUAGES),
        "datasetVersion": f"snapshot-{snapshot_date}",
        "note": "أرشيف مولّد من HadeethEnc API الرسمي؛ التصنيفات محفوظة، والأحاديث غير مكررة، والنصوص والدرجات منقولة حرفيًا.",
    })
    return result


def write_staged(files: dict[Path, str]) -> None:
    staged: list[tuple[Path, Path]] = []
    try:
        for destination, content in files.items():
            destination.parent.mkdir(parents=True, exist_ok=True)
            handle = tempfile.NamedTemporaryFile(
                mode="w", encoding="utf-8", newline="\n",
                dir=destination.parent, prefix=destination.name + ".",
                suffix=".tmp", delete=False,
            )
            temporary = Path(handle.name)
            with handle:
                handle.write(content)
            staged.append((temporary, destination))
        for temporary, destination in staged:
            os.replace(temporary, destination)
    finally:
        for temporary, _ in staged:
            if temporary.exists():
                temporary.unlink()


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write", action="store_true", help="write validated archives; default is dry-run")
    parser.add_argument("--replace-existing", action="store_true", help="allow replacing existing language archives")
    parser.add_argument("--allow-count-change", action="store_true", help="accept counts that differ from the current manifest")
    parser.add_argument("--snapshot-date", default=date.today().isoformat(), help="snapshot date in YYYY-MM-DD (default: today)")
    parser.add_argument("--per-page", type=int, default=DEFAULT_PER_PAGE, help=argparse.SUPPRESS)
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    try:
        parsed_date = date.fromisoformat(args.snapshot_date)
        if parsed_date.isoformat() != args.snapshot_date:
            raise ValueError("not canonical")
        if args.replace_existing and not args.write:
            raise ImportErrorWithContext("--replace-existing requires --write")
        if args.per_page < 1 or args.per_page > 500:
            raise ImportErrorWithContext("--per-page must be between 1 and 500")
        if not MANIFEST.is_file():
            raise ImportErrorWithContext(f"Manifest not found: {MANIFEST}")
        manifest = json.loads(MANIFEST.read_text(encoding="utf-8-sig"))
        collection = next(
            (item for item in manifest.get("collections", [])
             if isinstance(item, dict) and item.get("id") == COLLECTION_ID),
            None,
        )
        if collection is None:
            raise ImportErrorWithContext("HadeethEnc collection missing from collections.json")

        built: dict[str, dict[str, Any]] = {}
        stats: list[dict[str, Any]] = []
        for language in LANGUAGES:
            print(f"[{language}] Fetching official categories...")
            categories, roots = fetch_categories(language)
            print(f"[{language}] Fetching hadith IDs across {len(roots)} root categories...")
            hadith_ids = fetch_all_hadith_ids(language, roots, args.per_page)
            print(f"[{language}] Fetching full details for {len(hadith_ids)} unique hadiths...")
            details = fetch_details(language, sorted(hadith_ids))
            archive, language_stats = build_archive(
                language, categories, hadith_ids, details, args.snapshot_date
            )
            expected = collection.get("hadithCount") if language == "ar" else collection.get("enHadithCount")
            if isinstance(expected, int) and archive["hadithCount"] != expected:
                message = (
                    f"{language}: API count {archive['hadithCount']} differs from "
                    f"manifest count {expected}"
                )
                if not args.allow_count_change:
                    raise ImportErrorWithContext(message + "; review the source snapshot, then use --allow-count-change if intended")
                print("WARNING: " + message, file=sys.stderr)
            built[language] = archive
            stats.append(language_stats)

        updated_manifest = update_manifest(
            manifest, built["ar"], built["en"], args.snapshot_date
        )
        print("\nValidated API snapshot:")
        for item in stats:
            print(
                f"  {item['language']}: {item['hadithCount']} hadiths, "
                f"{item['categoryCount']} categories, {item['chapterCount']} chapters, "
                f"{item['unclassifiedCount']} unclassified"
            )

        destinations = {AR_ASSET, EN_ASSET}
        existing = [str(path.relative_to(ROOT)) for path in destinations if path.exists()]
        if args.write and existing and not args.replace_existing:
            raise ImportErrorWithContext(
                "Archive files already exist; pass --replace-existing to replace: "
                + ", ".join(existing)
            )
        if args.write:
            files = {
                AR_ASSET: json.dumps(built["ar"], ensure_ascii=False, indent=2) + "\n",
                EN_ASSET: json.dumps(built["en"], ensure_ascii=False, indent=2) + "\n",
                MANIFEST: json.dumps(updated_manifest, ensure_ascii=False, indent=2) + "\n",
            }
            write_staged(files)
            print("\nWrote both language archives and updated collections.json.")
        else:
            print("\nDry-run only: no files were written. Re-run with --write after reviewing the report.")
        return 0
    except (ImportErrorWithContext, OSError, json.JSONDecodeError, ValueError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
