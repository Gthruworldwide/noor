#!/usr/bin/env python3
"""جلب ترجمة معاني القرآن الكريم من QuranEnc.com وحفظها كأصل محلي موثّق.

المصدر الرسمي: https://quranenc.com/api/v1
- قائمة الترجمات: /translations/list/en
- سورة كاملة:  /translation/sura/{translation_key}/{sura_number}

القواعد المطبَّقة:
- لا يُعدَّل نص الترجمة ولا يُختصر ولا تُترجم الحواشي آليًا؛ يُنسخ `translation`
  حرفيًا كما يعيده المصدر في الحقل `text`.
- تُحفظ بيانات النسخة كاملة (`translation_key`, `title`, `version`, `description`,
  `language_iso_code`, `direction`, `last_update`, `audio_path`) لإظهارها بجوار
  النص ولتحديث النسخة عند صدور إصدار أحدث.
- لا تُستبدل النسخة القديمة إلا بعد اكتمال الجلب والتحقق من 114 سورة.

الاستخدام:
    py -3 scripts/fetch_quranenc.py --key english_saheeh --out \
        assets/data/quran/quranenc_english_saheeh.json
"""
from __future__ import annotations

import argparse
import datetime as _dt
import json
import os
import sys
import tempfile
import time
import urllib.request

BASE = "https://quranenc.com/api/v1"
USER_AGENT = "NoorApp/1.0 (+https://github.com/Gthruworldwide/maadelat)"


def _get_json(path: str, timeout: int = 40):
    url = path if path.startswith("https://") else f"{BASE}{path}"
    req = urllib.request.Request(
        url,
        headers={"User-Agent": USER_AGENT, "Accept": "application/json"},
    )
    last_error: Exception | None = None
    for attempt in range(3):
        try:
            with urllib.request.urlopen(req, timeout=timeout) as response:
                raw = response.read()
            return json.loads(raw.decode("utf-8"))
        except Exception as exc:  # noqa: BLE001 - retry network errors
            last_error = exc
            if attempt < 2:
                time.sleep(1.5 * (attempt + 1))
    raise RuntimeError(f"تعذّر جلب {url}: {last_error}")


def _find_translation(key: str) -> dict:
    data = _get_json("/translations/list")
    translations = data.get("translations")
    if not isinstance(translations, list):
        raise RuntimeError("استجابة قائمة الترجمات لا تحتوي على translations")
    for item in translations:
        if isinstance(item, dict) and item.get("key") == key:
            return item
    available = [
        item.get("key")
        for item in translations
        if isinstance(item, dict) and item.get("key")
    ]
    raise RuntimeError(f"مفتاح الترجمة {key!r} غير موجود. المتاح: {available}")


def fetch_translation(key: str) -> dict:
    meta = _find_translation(key)
    version = str(meta.get("version") or "").strip()
    if not version:
        raise RuntimeError("بيانات الترجمة لا تحتوي على version")
    if not str(meta.get("title") or "").strip():
        raise RuntimeError("بيانات الترجمة لا تحتوي على title")

    surahs = []
    ayah_count = 0
    for surah_number in range(1, 115):
        data = _get_json(
            f"/translation/sura/{key}/{surah_number}", timeout=50
        )
        result = data.get("result")
        if not isinstance(result, list) or not result:
            raise RuntimeError(f"السورة {surah_number}: لا توجد نتيجة صالحة")
        seen_ayat: set[int] = set()
        ayahs = []
        for item in result:
            if not isinstance(item, dict):
                raise RuntimeError(f"السورة {surah_number}: عنصر آية غير صالح")
            if str(item.get("sura")) != str(surah_number):
                raise RuntimeError(
                    f"السورة {surah_number}: رد يخص السورة {item.get('sura')}"
                )
            try:
                aya = int(str(item.get("aya")))
            except (TypeError, ValueError) as exc:
                raise RuntimeError(
                    f"السورة {surah_number}: رقم آية غير صالح {item.get('aya')!r}"
                ) from exc
            if aya <= 0 or aya in seen_ayat:
                raise RuntimeError(
                    f"السورة {surah_number}: رقم آية مكرر أو غير صالح {aya}"
                )
            seen_ayat.add(aya)
            translation = item.get("translation")
            if not isinstance(translation, str) or not translation.strip():
                raise RuntimeError(
                    f"السورة {surah_number} الآية {aya}: نص الترجمة فارغ"
                )
            ayah = {
                "numberInSurah": aya,
                "text": translation,
            }
            footnotes = item.get("footnotes")
            if isinstance(footnotes, str) and footnotes.strip():
                ayah["footnotes"] = footnotes
            arabic_text = item.get("arabic_text")
            if isinstance(arabic_text, str) and arabic_text.strip():
                ayah["arabic_text"] = arabic_text
            ayahs.append(ayah)
        ayahs.sort(key=lambda item: item["numberInSurah"])
        expected = len(ayahs)
        if [item["numberInSurah"] for item in ayahs] != list(
            range(1, expected + 1)
        ):
            raise RuntimeError(
                f"السورة {surah_number}: أرقام الآيات غير متسلسلة"
            )
        ayah_count += expected
        surahs.append({"number": surah_number, "ayahs": ayahs})
        if surah_number % 10 == 0:
            print(
                f"  تم جلب {surah_number}/114 سورة ({ayah_count} آية)",
                flush=True,
            )

    if len(surahs) != 114:
        raise RuntimeError(f"عدد السور {len(surahs)} وليس 114")
    if ayah_count != 6236:
        raise RuntimeError(f"عدد الآيات {ayah_count} وليس 6236")

    return {
        "schema_version": 1,
        "source": "QuranEnc.com",
        "source_url": "https://quranenc.com",
        "translation_key": key,
        "title": str(meta.get("title") or "").strip(),
        "version": version,
        "description": str(meta.get("description") or "").strip(),
        "translator_name": str(meta.get("translator_name") or "").strip()
        or str(meta.get("description") or "").strip(),
        "language_code": str(meta.get("language_iso_code") or "").strip(),
        "direction": str(meta.get("direction") or "").strip(),
        "last_update": int(meta.get("last_update") or 0),
        "audio_path": meta.get("audio_path"),
        "fetched_at": _dt.datetime.now(_dt.timezone.utc)
        .replace(microsecond=0)
        .isoformat()
        .replace("+00:00", "Z"),
        "ayah_count": ayah_count,
        "surahs": surahs,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--key", default="english_saheeh")
    parser.add_argument(
        "--out",
        default="assets/data/quran/quranenc_english_saheeh.json",
    )
    parser.add_argument(
        "--metadata-out",
        default=None,
        help="ملف metadata صغير للواجهة؛ افتراضيًا بجوار أصل JSON الكامل",
    )
    args = parser.parse_args()

    archive = fetch_translation(args.key)
    out_path = os.path.abspath(args.out)
    metadata_out = os.path.abspath(
        args.metadata_out
        or os.path.join(
            os.path.dirname(out_path),
            os.path.splitext(os.path.basename(out_path))[0] + ".meta.json",
        )
    )
    metadata_keys = (
        "schema_version",
        "source",
        "source_url",
        "translation_key",
        "title",
        "version",
        "description",
        "translator_name",
        "language_code",
        "direction",
        "last_update",
        "audio_path",
        "fetched_at",
        "ayah_count",
    )
    metadata = {key: archive[key] for key in metadata_keys}

    outputs = {
        out_path: archive,
        metadata_out: metadata,
    }
    temporary_paths = {}
    try:
        for target, payload in outputs.items():
            os.makedirs(os.path.dirname(target), exist_ok=True)
            fd, tmp_path = tempfile.mkstemp(
                prefix="quranenc-", suffix=".json", dir=os.path.dirname(target)
            )
            temporary_paths[target] = tmp_path
            with os.fdopen(fd, "w", encoding="utf-8", newline="\n") as handle:
                json.dump(payload, handle, ensure_ascii=False, indent=1)
                handle.write("\n")
        for target, tmp_path in temporary_paths.items():
            os.replace(tmp_path, target)
    finally:
        for tmp_path in temporary_paths.values():
            if os.path.exists(tmp_path):
                os.remove(tmp_path)
    print(
        f"حُفظت الترجمة {archive['translation_key']} "
        f"v{archive['version']} في {out_path} "
        f"({archive['ayah_count']} آية)"
    )
    print(f"حُفظت بيانات الواجهة المختصرة في {metadata_out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
