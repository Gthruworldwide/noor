# HadeethEnc API archive import

Noor can build its local Arabic and English HadeethEnc archives directly from the official HadeethEnc API. This is an alternative to the existing SQLite importer; it does not replace or modify `scripts/import_hadeethenc.py`.

## Requirements

- Python 3.10 or newer (standard library only).
- Internet access to `https://hadeethenc.com/api/v1`.
- Review of the official HadeethEnc API documentation and reuse conditions before distributing the generated data.

## Safe workflow

Run from the repository root:

```bash
python scripts/import_hadeethenc_api.py
```

The default is a dry run. It fetches both languages, checks category trees, enumerates unique hadith IDs under root categories, retrieves full records in batches, validates category references and exact ID coverage, and prints counts. It writes nothing.

If the source counts have changed since the current manifest, inspect the official source snapshot and the report before explicitly accepting the change:

```bash
python scripts/import_hadeethenc_api.py --allow-count-change
```

After reviewing the report, the release/CI workflow writes the generated Arabic/English archives into ignored build-workspace paths and updates the local HadeethEnc entry in `assets/data/hadith/collections.json`. The generated archives must never be committed to the public repository:

```bash
python scripts/import_hadeethenc_api.py --write --allow-count-change
```

If archive files already exist, replacing them requires both explicit flags:

```bash
python scripts/import_hadeethenc_api.py --write --replace-existing
```

`--allow-count-change` is used by release automation only after the full API snapshot passes exact ID/detail coverage checks. It accepts a changed source count; it does not bypass schema, missing-record, duplicate-ID, or content validation.

## Data integrity decisions

- The API's category hierarchy is retained in the archive's `categories` array.
- The app's current chapter model is flat, so each hadith is assigned once to the root category of its first API-provided category. The original `categoryIds` and category metadata are retained on each record for future richer navigation.
- Hadith IDs are deduplicated across root-category listing results. Full details must be returned for every unique listed ID; missing detail records stop the import.
- Text, grade, attribution, title, explanation, introduction, references, hints, word meanings, and translations are copied from the API without generated content or automatic translation. Search normalization is stored separately in `searchText`.
- Missing optional source fields remain null; the importer does not invent a grade, narrator, attribution, or reference.
- API failures, malformed responses, invalid category trees, unknown category references, duplicate records, and count mismatches stop the import.
- The generated `sourceSha256` identifies a canonical serialization of the retrieved API categories and records. It is an integrity fingerprint for this snapshot, not a checksum published by HadeethEnc. The resulting JSON files are build-time inputs and must remain ignored/untracked in public Git.

## Important release gate

The existing decoder currently displays only the fields represented by its `HadithEntry` model. Extra source fields are retained in JSON but are not automatically displayed. Do not describe those fields as user-visible until the model and UI are deliberately extended.

The existing content-integrity tests expect non-empty strings for some fields that the source may legitimately leave absent. Do not fabricate text to satisfy those assertions. Align the test contract with nullable source fields, then run the full Flutter test suite and content checks before enabling or releasing a newly generated archive.

Always attribute the content to HadeethEnc.com and comply with its current reuse terms. Keep the source snapshot date and provenance with the generated files.
