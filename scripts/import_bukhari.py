#!/usr/bin/env python3
"""
مستورد/مدقّق آمن لبيانات صحيح البخاري لتطبيق «نور».

السلوك الافتراضي **فحص فقط** (dry-run): لا يكتب أي ملف. الكتابة تتطلب `--write`
و`--replace-existing` صراحةً عند استبدال أرشيف موجود.

قواعد غير قابلة للخرق في هذا السكربت:
- لا يُنشأ أي نص ديني ولا تُترجم النصوص آليًا؛ يُنسخ ما ورد في المصدر حرفيًا.
- لا تُخترع درجة: إن لم ترد درجة موثّقة صراحةً في المصدر فالحقل يُحذف تمامًا.
- لا تُفعَّل بيانات الحديث المحلية؛ `kLocalHadithArchiveEnabled` لا يُمسّ.
- تُحفظ حقول `collections.json` الحالية؛ لا تُحذف المصادر أو مصطلحات الدرجات
  أو أعلام التعطيل/التوثيق.
- كل رابط مصدر يجب أن يكون HTTPS، ويُطلب إسناد صريح من سطر الأوامر بدل
   نسب البيانات إلى مصدر غير مؤكد.

مثال استخدام آمن للفحص:

    python scripts/import_bukhari.py bukhari.json \
      --source-url https://sunnah.com/bukhari \
      --dataset-url https://github.com/AhmedBaset/hadith-json \
      --source-name-ar "صحيح البخاري" \
      --source-name-en "Sahih al-Bukhari" \
      --retrieved-at 2026-11-30

ثم، بعد مراجعة التقرير، أضف `--write --replace-existing` للكتابة الفعلية.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import sys
from datetime import date, datetime, timezone
from pathlib import Path
from typing import Any
from urllib.parse import urlparse

DEFAULT_PROJECT_ROOT = Path(r"D:\Noor_App")
MANIFEST_NAME = "collections.json"
SCHEMA_VERSION = 1

LATIN_RE = re.compile(r"[A-Za-z]")
ARABIC_RE = re.compile(r"[\u0600-\u06FF]")
CONTROL_RE = re.compile(r"[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]")


class ImportValidationError(Exception):
    """خطأ يمنع الاستيراد؛ لا تُكتب أي ملفات عند ظهوره."""


def utc_now() -> str:
    return (
        datetime.now(timezone.utc)
        .replace(microsecond=0)
        .isoformat()
        .replace("+00:00", "Z")
    )


def sha256_bytes(payload: bytes) -> str:
    return hashlib.sha256(payload).hexdigest()


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(65536), b""):
            digest.update(chunk)
    return digest.hexdigest()


def read_json(path: Path) -> dict[str, Any]:
    try:
        payload = json.loads(path.read_text(encoding="utf-8-sig"))
    except FileNotFoundError as exc:
        raise ImportValidationError(f"الملف غير موجود: {path}") from exc
    except json.JSONDecodeError as exc:
        raise ImportValidationError(f"JSON غير صالح في {path}: {exc}") from exc
    if not isinstance(payload, dict):
        raise ImportValidationError(f"جذر JSON في {path} ليس كائنًا.")
    return payload


def dumps(payload: dict[str, Any]) -> str:
    return json.dumps(payload, ensure_ascii=False, indent=2) + "\n"


def require_text(value: Any, field: str, *, allow_empty: bool = False) -> str:
    if value is None:
        raise ImportValidationError(f"{field}: القيمة مفقودة.")
    if isinstance(value, bool):
        raise ImportValidationError(f"{field}: القيمة منطقية وليست نصًا.")
    text = str(value).strip()
    if CONTROL_RE.search(text):
        raise ImportValidationError(f"{field}: يحتوي تحكمًا غير مسموح.")
    if not allow_empty and not text:
        raise ImportValidationError(f"{field}: النص فارغ.")
    return text


def require_int(value: Any, field: str) -> int:
    if value is None:
        raise ImportValidationError(f"{field}: القيمة مفقودة.")
    if isinstance(value, bool):
        raise ImportValidationError(f"{field}: القيمة منطقية وليست عددًا.")
    try:
        number = int(value)
    except (TypeError, ValueError) as exc:
        raise ImportValidationError(f"{field}: قيمة عددية غير صالحة: {value!r}") from exc
    if number <= 0:
        raise ImportValidationError(f"{field}: يجب أن يكون موجبًا، والقيمة {number}.")
    return number


def require_https(value: Any, field: str) -> str:
    url = require_text(value, field)
    parsed = urlparse(url)
    if parsed.scheme != "https" or not parsed.netloc:
        raise ImportValidationError(f"{field}: يجب أن يكون رابط HTTPS صالحًا: {url!r}")
    return url


def require_date(value: Any, field: str) -> str:
    text = require_text(value, field)
    try:
        date.fromisoformat(text[:10])
    except ValueError as exc:
        raise ImportValidationError(
            f"{field}: التاريخ يجب أن يبدأ بصيغة YYYY-MM-DD: {text!r}"
        ) from exc
    return text


def check_language_text(text: str, language: str, field: str) -> None:
    if language == "ar":
        if not ARABIC_RE.search(text):
            raise ImportValidationError(f"{field}: لا يحتوي أحرفًا عربية.")
        if LATIN_RE.search(text):
            raise ImportValidationError(
                f"{field}: يحتوي أحرفًا لاتينية في أرشيف عربي."
            )
    else:
        if not LATIN_RE.search(text):
            raise ImportValidationError(f"{field}: لا يحتوي أحرفًا لاتينية.")
        if ARABIC_RE.search(text):
            raise ImportValidationError(
                f"{field}: يحتوي أحرفًا عربية في أرشيف إنجليزي."
            )


def build_grade(raw: Any, where: str) -> tuple[dict[str, str], dict[str, str]]:
    """يُحوّل درجة صريحة فقط؛ يرفض أي درجة	nاقصة أو بلا إسناد HTTPS."""
    if raw is None:
        return {}, {}
    if not isinstance(raw, dict):
        raise ImportValidationError(
            f"{where}: بنية الدرجة غير مدعومة؛ يُسمح بكائن يحمل مصدر الدرجة فقط."
        )

    graded_by = require_text(raw.get("gradedBy") or raw.get("graded_by"), f"{where}.gradedBy")
    source_name = require_text(
        raw.get("sourceName") or raw.get("source_name"), f"{where}.sourceName"
    )
    source_url = require_https(
        raw.get("sourceUrl") or raw.get("source_url"), f"{where}.sourceUrl"
    )
    source_label = require_text(
        raw.get("sourceLabel") or raw.get("source_label"), f"{where}.sourceLabel"
    )
    label_ar = require_text(raw.get("labelAr") or raw.get("label"), f"{where}.labelAr")
    label_en = require_text(raw.get("labelEn") or raw.get("label"), f"{where}.labelEn")

    check_language_text(label_ar, "ar", f"{where}.labelAr")
    check_language_text(label_en, "en", f"{where}.labelEn")
    check_language_text(graded_by, "ar", f"{where}.gradedBy")

    grade_ar = {
        "label": label_ar,
        "gradedBy": graded_by,
        "sourceName": source_name,
        "sourceUrl": source_url,
        "sourceLabel": source_label,
    }
    grade_en = {**grade_ar, "label": label_en}
    return grade_ar, grade_en


def build_archives(
    raw: dict[str, Any],
    *,
    collection_id: str,
    source_id: str,
    source_url: str,
    source_sha256: str,
    source_name_ar: str,
    source_name_en: str,
    retrieved_at: str,
    generated_at: str,
) -> tuple[dict[str, Any], dict[str, Any]]:
    chapters_raw = raw.get("chapters")
    hadiths_raw = raw.get("hadiths")
    if not isinstance(chapters_raw, list) or not chapters_raw:
        raise ImportValidationError("المصدر: list 'chapters' مفقودة أو فارغة.")
    if not isinstance(hadiths_raw, list) or not hadiths_raw:
        raise ImportValidationError("المصدر: list 'hadiths' مفقودة أو فارغة.")

    chapters: list[dict[str, Any]] = []
    chapter_titles: dict[int, tuple[str, str]] = {}
    for index, item in enumerate(chapters_raw, start=1):
        if not isinstance(item, dict):
            raise ImportValidationError(f"chapters[{index}]: ليس كائنًا.")
        number = require_int(item.get("id"), f"chapters[{index}].id")
        if number in chapter_titles:
            raise ImportValidationError(f"رقم باب مكرر: {number}")
        title_ar = require_text(item.get("arabic"), f"chapters[{index}].arabic")
        title_en = require_text(item.get("english"), f"chapters[{index}].english")
        check_language_text(title_ar, "ar", f"chapters[{index}].arabic")
        check_language_text(title_en, "en", f"chapters[{index}].english")
        chapter_titles[number] = (title_ar, title_en)
        chapters.append({"number": number, "titleAr": title_ar, "title": title_en})

    ar_hadiths: dict[int, list[dict[str, Any]]] = {number: [] for number in chapter_titles}
    en_hadiths: dict[int, list[dict[str, Any]]] = {number: [] for number in chapter_titles}
    seen_numbers: dict[int, set[int]] = {number: set() for number in chapter_titles}
    graded_count = 0

    for index, item in enumerate(hadiths_raw, start=1):
        if not isinstance(item, dict):
            raise ImportValidationError(f"hadiths[{index}]: ليس كائنًا.")
        where = f"hadiths[{index}]"
        chapter_number = require_int(item.get("chapterId"), f"{where}.chapterId")
        if chapter_number not in chapter_titles:
            raise ImportValidationError(
                f"{where}: chapterId={chapter_number} غير موجود في الأبواب."
            )
        number = require_int(item.get("idInBook", item.get("id")), f"{where}.idInBook")
        if number in seen_numbers[chapter_number]:
            raise ImportValidationError(
                f"{where}: رقم حديث مكرر {number} داخل الباب {chapter_number}."
            )
        seen_numbers[chapter_number].add(number)

        ar_text = require_text(item.get("arabic"), f"{where}.arabic")
        check_language_text(ar_text, "ar", f"{where}.arabic")

        english_raw = item.get("english")
        if isinstance(english_raw, dict):
            narrator_en = require_text(
                english_raw.get("narrator"), f"{where}.english.narrator", allow_empty=True
            )
            en_text = require_text(english_raw.get("text"), f"{where}.english.text")
        else:
            narrator_en = ""
            en_text = require_text(english_raw, f"{where}.english")
        check_language_text(en_text, "en", f"{where}.english.text")
        if narrator_en:
            check_language_text(narrator_en, "en", f"{where}.english.narrator")
        if ar_text == en_text:
            raise ImportValidationError(f"{where}: النص العربي والإنجليزي متطابقان.")

        grade_ar, grade_en = build_grade(item.get("grade"), where)
        if grade_ar:
            graded_count += 1

        hadith_source = require_https(
            item.get("sourceUrl", source_url), f"{where}.sourceUrl"
        )
        common_ar: dict[str, Any] = {
            "number": number,
            "textAr": ar_text,
            "text": ar_text,
            "sourceUrl": hadith_source,
        }
        common_en: dict[str, Any] = {
            "number": number,
            "textAr": en_text,
            "text": en_text,
            "sourceUrl": hadith_source,
        }
        if narrator_en:
            common_en["narrator"] = narrator_en
        if item.get("arabicNumber") is not None:
            arabic_number = require_text(item["arabicNumber"], f"{where}.arabicNumber")
            common_ar["arabicNumber"] = arabic_number
            common_en["arabicNumber"] = arabic_number
        if grade_ar:
            common_ar["grade"] = grade_ar
            common_en["grade"] = grade_en
        ar_hadiths[chapter_number].append(common_ar)
        en_hadiths[chapter_number].append(common_en)

    total = sum(len(items) for items in ar_hadiths.values())
    if total == 0:
        raise ImportValidationError("لم يُعثر على أي حديث صالح في المصدر.")

    for chapter in chapters:
        number = chapter["number"]
        ar_hadiths[number].sort(key=lambda item: item["number"])
        en_hadiths[number].sort(key=lambda item: item["number"])
        if not ar_hadiths[number]:
            raise ImportValidationError(f"الباب {number} بلا أحاديث؛ يُرفض.")

    def make_archive(language: str, by_chapter: dict[int, list[dict[str, Any]]]) -> dict[str, Any]:
        title = source_name_ar if language == "ar" else source_name_en
        payload_chapters = []
        for chapter in chapters:
            payload_chapters.append(
                {
                    **chapter,
                    "titleAr": chapter["titleAr"] if language == "ar" else chapter["title"],
                    "hadiths": by_chapter[chapter["number"]],
                }
            )
        return {
            "schemaVersion": SCHEMA_VERSION,
            "sourceId": source_id,
            "collectionId": collection_id,
            "collectionTitle": title,
            "titleAr": title,
            "language": language,
            "url": source_url,
            "generatedAt": generated_at,
            "retrievedAt": retrieved_at,
            "sourceSha256": source_sha256,
            "chapters": payload_chapters,
        }

    return make_archive("ar", ar_hadiths), make_archive("en", en_hadiths)


def updated_manifest(
    manifest_path: Path,
    *,
    collection_id: str,
    source_id: str,
    source_url: str,
    dataset_url: str,
    dataset_version: str,
    retrieved_at: str,
    source_name_ar: str,
    source_name_en: str,
    note: str,
    chapter_count: int,
    hadith_count: int,
    ar_sha256: str,
    en_sha256: str,
    source_sha256: str,
) -> dict[str, Any]:
    manifest = read_json(manifest_path)
    manifest.setdefault("schemaVersion", SCHEMA_VERSION)
    manifest.setdefault("generatedAt", utc_now())

    sources = manifest.setdefault("sources", [])
    if not isinstance(sources, list):
        raise ImportValidationError("collections.json: 'sources' ليست قائمة.")
    existing_source = next(
        (item for item in sources if isinstance(item, dict) and item.get("id") == source_id),
        None,
    )
    new_source = {
        "id": source_id,
        "name": source_name_ar,
        "arName": source_name_ar,
        "enName": source_name_en,
        "url": source_url,
        "datasetUrl": dataset_url,
        "datasetVersion": dataset_version,
        "retrievedAt": retrieved_at,
        "note": note,
    }
    if existing_source is None:
        sources.append(new_source)
    else:
        for key in ("url", "datasetUrl", "retrievedAt"):
            if existing_source.get(key) != new_source[key]:
                raise ImportValidationError(
                    f"المصدر '{source_id}' موجود بقيم مختلفة في collections.json "
                    f"({key}={existing_source.get(key)!r}). لا تُغيَّر المنشأ تلقائيًا."
                )

    collections = manifest.setdefault("collections", [])
    if not isinstance(collections, list):
        raise ImportValidationError("collections.json: 'collections' ليست قائمة.")
    entry = next(
        (
            item
            for item in collections
            if isinstance(item, dict) and item.get("id") == collection_id
        ),
        None,
    )
    if entry is None:
        entry = {
            "id": collection_id,
            "sourceId": source_id,
            "titleAr": source_name_ar,
            "titleEn": source_name_en,
            "languages": ["ar", "en"],
            "defaultLanguage": "ar",
            "arAsset": f"assets/data/hadith/ar/{collection_id}.json",
            "enAsset": f"assets/data/hadith/en/{collection_id}.json",
            "sampleDataDisabled": True,
            "verified": False,
            "note": note,
        }
        collections.append(entry)

    entry["chapterCount"] = chapter_count
    entry["hadithCount"] = hadith_count
    entry["arSha256"] = ar_sha256
    entry["enSha256"] = en_sha256
    entry["sourceSha256"] = source_sha256
    # تعطيل صريح دائمًا؛ تفعيل الأرشيف قرار مراجعة منفصل.
    entry["sampleDataDisabled"] = True
    entry["verified"] = False
    return manifest


def atomic_write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_name(f".{path.name}.tmp")
    temporary.write_text(text, encoding="utf-8")
    temporary.replace(path)


def parse_args(argv: list[str]) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="يفحص ويحوّل أرشيف البخاري إلى مخطط نور دون اختراع درجات أو تفعيل الأرشيف.",
    )
    parser.add_argument("source", type=Path, help="مسار ملف المصدر JSON")
    parser.add_argument("--project-root", type=Path, default=DEFAULT_PROJECT_ROOT)
    parser.add_argument("--collection-id", default="bukhari")
    parser.add_argument("--source-id", default="bukhari")
    parser.add_argument("--source-url", required=True, help="رابط HTTPS للمصدر الأساسي")
    parser.add_argument("--dataset-url", required=True, help="رابط HTTPS لمستودع البيانات")
    parser.add_argument("--source-name-ar", required=True)
    parser.add_argument("--source-name-en", required=True)
    parser.add_argument("--retrieved-at", required=True, help="YYYY-MM-DD أو ISO")
    parser.add_argument("--dataset-version", default="")
    parser.add_argument(
        "--note",
        default="مستورد آليًا من المصدر المذكور؛ لا يُعد تحقيقًا علميًا ويجب مراجعته قبل التفعيل.",
    )
    parser.add_argument("--write", action="store_true", help="كتابة الملفات فعليًا (افتراضي: فحص فقط)")
    parser.add_argument(
        "--replace-existing",
        action="store_true",
        help="السماح باستبدال ar/en الموجودين؛ مطلوب مع --write",
    )
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(sys.argv[1:] if argv is None else argv)
    try:
        source_url = require_https(args.source_url, "--source-url")
        dataset_url = require_https(args.dataset_url, "--dataset-url")
        retrieved_at = require_date(args.retrieved_at, "--retrieved-at")
        source_name_ar = require_text(args.source_name_ar, "--source-name-ar")
        source_name_en = require_text(args.source_name_en, "--source-name-en")
        check_language_text(source_name_ar, "ar", "--source-name-ar")
        check_language_text(source_name_en, "en", "--source-name-en")

        hadith_dir = args.project_root / "assets" / "data" / "hadith"
        manifest_path = hadith_dir / MANIFEST_NAME
        ar_out = hadith_dir / "ar" / f"{args.collection_id}.json"
        en_out = hadith_dir / "en" / f"{args.collection_id}.json"
        if not manifest_path.exists():
            raise ImportValidationError(f"بيان الحديث غير موجود: {manifest_path}")

        source_sha256 = sha256_file(args.source)
        raw = read_json(args.source)
        generated_at = utc_now()
        ar_archive, en_archive = build_archives(
            raw,
            collection_id=args.collection_id,
            source_id=args.source_id,
            source_url=source_url,
            source_sha256=source_sha256,
            source_name_ar=source_name_ar,
            source_name_en=source_name_en,
            retrieved_at=retrieved_at,
            generated_at=generated_at,
        )
        ar_text = dumps(ar_archive)
        en_text = dumps(en_archive)
        ar_sha256 = sha256_bytes(ar_text.encode("utf-8"))
        en_sha256 = sha256_bytes(en_text.encode("utf-8"))

        manifest = updated_manifest(
            manifest_path,
            collection_id=args.collection_id,
            source_id=args.source_id,
            source_url=source_url,
            dataset_url=dataset_url,
            dataset_version=args.dataset_version,
            retrieved_at=retrieved_at,
            source_name_ar=source_name_ar,
            source_name_en=source_name_en,
            note=args.note,
            chapter_count=len(ar_archive["chapters"]),
            hadith_count=sum(len(ch["hadiths"]) for ch in ar_archive["chapters"]),
            ar_sha256=ar_sha256,
            en_sha256=en_sha256,
            source_sha256=source_sha256,
        )
        manifest_text = dumps(manifest)

        if args.write and (ar_out.exists() or en_out.exists()) and not args.replace_existing:
            raise ImportValidationError(
                "ملفات الأرشيف موجودة بالفعل؛ أضف --replace-existing بعد مراجعة الفحص."
            )

        graded = sum(
            1
            for chapter in ar_archive["chapters"]
            for hadith in chapter["hadiths"]
            if "grade" in hadith
        )
        print("✅ الفحص ناجح — لم تُكتب أي ملفات بعد." if not args.write else "✅ الفحص ناجح.")
        print(f"   • الأبواب: {len(ar_archive['chapters'])}")
        print(
            "   • الأحاديث: "
            f"{sum(len(ch['hadiths']) for ch in ar_archive['chapters'])}"
        )
        print(f"   • أحاديث بدرجة موثّقة صريحة: {graded}")
        print("   • درجات غير موثّقة: حُذفت بالكامل (لم تُخترع).")
        print(f"   • بصمة المصدر SHA-256: {source_sha256}")
        print(f"   • الملف العربي: {ar_out} ({len(ar_text.encode('utf-8')) / 1024 / 1024:.2f} MB)")
        print(f"   • الملف الإنجليزي: {en_out} ({len(en_text.encode('utf-8')) / 1024 / 1024:.2f} MB)")

        if not args.write:
            print("\nوضع الفحص فقط. أعد التشغيل مع --write للكتابة.")
            return 0

        atomic_write(ar_out, ar_text)
        atomic_write(en_out, en_text)
        atomic_write(manifest_path, manifest_text)

        written_ar = json.loads(ar_out.read_text(encoding="utf-8"))
        written_en = json.loads(en_out.read_text(encoding="utf-8"))
        if len(written_ar["chapters"]) != len(ar_archive["chapters"]) or len(
            written_en["chapters"]
        ) != len(en_archive["chapters"]):
            raise ImportValidationError("فشل التحقق بعد الكتابة: عدد الأبواب مختلف.")

        print(f"\n✅ كُتب: {ar_out}")
        print(f"✅ كُتب: {en_out}")
        print(f"✅ حُدّث: {manifest_path}")
        print("⚠️  لم يُغيَّر kLocalHadithArchiveEnabled؛ الأرشيف يبقى معطّلًا حتى مراجعة علمية.")
        return 0
    except ImportValidationError as exc:
        print(f"⛔ فشل الاستيراد: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
