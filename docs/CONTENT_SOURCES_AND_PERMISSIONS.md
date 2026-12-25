# External content permissions and release controls

**Status:** Maintainer policy based on written permission received from the QuranEnc.com / HadeethEnc.com team on 2026-12-25. Retain the original email with project records. This file records the conditions; it does not replace the source owners' terms or grant rights beyond their written permission.

## 1. QuranEnc and HadeethEnc written permission

The source team expressly confirmed permission to use QuranEnc and HadeethEnc content in Noor, including offline use, under these conditions:

1. Display each text in full exactly as published. Do not alter, abridge, rewrite, translate, merge, or silently normalize displayed source text.
2. Clearly display the relevant source beside the content: `QuranEnc.com` or `HadeethEnc.com`.
3. Keep the source content free to users. Do not put QuranEnc/HadeethEnc text, translations, tafsir, hadith, or explanations behind a paywall or paid feature.
4. Fetch the latest available version before every Noor release.
5. Report any content error found to the source team using the contact address in the original permission email.
6. The written permission itself constitutes the partnership; no contract or fee is required. There is no partner list or partner badge.
7. Written attribution is sufficient. If source logos are used, take them from the official sites and do not modify them.
8. Check the official source pages before every release because the providers do not offer update notifications:
   - QuranEnc: https://quranenc.com/en/home#devs_api
   - HadeethEnc: https://hadeethenc.com/en/home#downloads
9. The permission does not include Quran recitations. The source team explicitly stated it does not own or license those recordings.
10. The content remains subject to the providers' terms and is not relicensed under Noor's code license.

The permission does not mean the providers reviewed, endorsed, certified, or published Noor. Do not imply endorsement.

## 2. Repository and build separation

The source team specifically requested that complete QuranEnc/HadeethEnc data files not remain downloadable files in Noor's public GitHub repository. The application may still bundle the data inside its built application package for offline use.

Required arrangement:

- Public Git repository: importer code, validators, source metadata, documentation, tests, and workflows only. Do not commit complete QuranEnc/HadeethEnc datasets or generated archives.
- Release build workspace: fetch the latest source data into ignored local asset paths, validate it, and package it into the APK/desktop app.
- Built application: may contain the permitted content for offline use, with clear source attribution and no paywall.
- CI/release logs: report source version/date and validation counts, not full source text.

The following generated files are excluded by `.gitignore` and must remain untracked:
- `assets/data/hadith/ar/hadeethenc.json`
- `assets/data/hadith/en/hadeethenc.json`
- `assets/data/quran/quranenc_english_saheeh.json`

Do not add these files with `git add -f`. A release build must fail if required data cannot be fetched and validated; it must never silently produce an offline release with missing content.

Existing Quran text and tafsir files from other providers are separate datasets and must retain their own provenance and permissions. Do not label them as QuranEnc content. In particular, the current `tafsir_muyassar.json` identifies its source as Quran.com API v4; this QuranEnc permission does not alter its separate rights or attribution.

## 3. Build-time refresh procedure

Before each release:

1. Check the QuranEnc developer/download page and HadeethEnc download page for current content and terms.
2. Fetch the current QuranEnc translation metadata and all 114 surahs using `scripts/fetch_quranenc.py`.
3. Download the latest Arabic and English SQLite files from the official HadeethEnc downloads page using `scripts/fetch_hadeethenc_sqlite.py`, then import them with `scripts/import_hadeethenc.py`.
4. Validate SQLite integrity, required schema, complete hadith records, all category mappings (including unclassified records), source hashes, and app invariants. A changed record count is a release gate and requires explicit review with `--allow-count-change`.
5. Compare changed counts/versions with the last accepted snapshot. A changed count is a review gate, not a reason to invent or drop records.
6. Run content-integrity tests, Flutter analyze, and the full Flutter test suite.
7. Bundle the freshly fetched files into the release package. Do not commit generated datasets.
8. Record the retrieved version/date and checksums in the build log or release provenance.

If a source endpoint or format changes, stop the release and update the importer after review. Do not fall back to stale data without an explicit maintainer decision.

## 4. QuranEnc-specific content

For every translation/tafsir item, preserve and display available source metadata, including the translation title, version, translator/publisher, and source. Preserve footnotes and all source text exactly. Do not infer an author or publisher when the source does not provide one.

The existing English translation key `english_saheeh` is fetched by `scripts/fetch_quranenc.py`. Verify that the key still exists and that its current version is fetched before each release. A version change must be reflected in the packaged metadata and visible attribution.

The source team also identified these Arabic tafsir resources:
- Al-Yaseer in At-Tafseer, version 1.0.22: https://quranenc.com/en/browse/arabic_yaseer
- Tafsir As-Saadi, version 1.0.0: https://quranenc.com/en/browse/arabic_saadi
- At-Tafsir Al-Muyassar, version 1.0.1: https://quranenc.com/en/browse/arabic_moyassar

Only add these resources after implementing source-specific import, version tracking, full-text preservation, and attribution. Credit the named author or publisher as specified by QuranEnc. Do not assume the existing Quran.com tafsir asset is one of these QuranEnc editions.

## 5. HadeethEnc-specific content

Preserve the full published text and available metadata verbatim. Keep source IDs, grades, attribution/references, explanations, and categories only as returned by the source. Missing fields remain missing; do not infer a grade, narrator, chain, attribution, or reference.

The official HadeethEnc download page provides SQLite, CSV, Excel, and PDF formats. Noor uses the official Arabic and English SQLite downloads as its canonical complete dataset. The build-only downloader `scripts/fetch_hadeethenc_sqlite.py` follows the official download links, validates the SQLite header, integrity check, required tables and columns, and writes only to the ignored `build/hadeethenc/` directory. `scripts/import_hadeethenc.py` then preserves all hadith records and category mappings, including records without a category, and creates the local JSON assets for app packaging.

The archive decoder currently displays only a subset of the available source fields. Retaining extra JSON fields does not mean they are currently displayed. Any UI expansion must preserve source text and identify the source clearly. The category-based API listing is not used as the canonical full archive because it does not guarantee inclusion of records without category mappings.

## 6. Audio rights boundary

MP3Quran recitation streams and downloads are not covered by the QuranEnc/HadeethEnc permission. Verify the reciter/provider's own terms independently. The permission for recorded translations of meanings applies only to the recordings published by the source team, without modification or mixing, and with the translation name and source. It does not authorize Quran recitations.

## 7. Error reporting and audit trail

When a content error is found:
- Preserve the exact affected source ID, language, version/snapshot date, and source URL.
- Do not silently correct the source text in Noor.
- Report the issue to the source team through the contact channel in the original permission email.
- Keep the source response and the resolution in the project's private maintainer records.

## 8. Release checklist

- [ ] QuranEnc and HadeethEnc official pages checked for current terms/data.
- [ ] Latest QuranEnc translation version fetched and validated.
- [ ] Latest HadeethEnc Arabic and English data fetched and validated.
- [ ] Source text is complete and unchanged.
- [ ] Source attribution is visible wherever content is shown.
- [ ] Content remains free; no paywall or paid-feature restriction.
- [ ] No complete QuranEnc/HadeethEnc data files are tracked in public Git.
- [ ] App package includes the validated data for offline use.
- [ ] Audio assets have separate rights clearance.
- [ ] Content-integrity, analyzer, and full test suite pass.
