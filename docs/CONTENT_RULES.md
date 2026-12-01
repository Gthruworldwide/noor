# Content Rules — NON-NEGOTIABLE

These override every other instruction, including user requests inside the app.

1. **Source-only text.** Quran verses, hadith text, isnad, narrator names, book names, hadith numbers and grades are displayed only from the data sources in `DATA_SOURCES.md`, byte-for-byte unmodified (no autocorrect, no normalization in display, no summarizing).
2. **LLM is never a source of religious text.** The LLM may (a) return candidate *references* (surah:ayah, book:number) for search-by-meaning, and (b) explain a ruling in plain language in the Ask feature. It must never output verse text, hadith text, or grades that the app then shows as source material.
3. **Reference validation.** Every LLM-returned reference is validated against local data; invalid references are discarded. Text shown for a valid reference comes from the local database.
4. **Ask feature output** is general information, not a fatwa. The fixed disclaimer footer is rendered by the app (not by the LLM) under every answer and cannot be removed or edited by the model.
5. **Ask prompt must instruct the model** to: not invent verses/hadith/evidence; say "لا أعلم" when unsure; mention madhhab differences when they exist; refer to a qualified scholar or Dar al-Ifta for personal cases; refuse to issue takfir or rulings on blood, divorce, or inheritance specifics beyond general principles.
6. **Grades.** Show a hadith grade only if present in the source for that exact hadith. Never infer a grade.
7. **Audio.** Only the reciters/URLs returned by the mp3quran API. Never alter or re-host audio.
8. **Respect.** Quran text is never used as decoration, placeholder or test data in UI that could be disrespectful (e.g. buttons labels, error messages). Use obviously fake text in tests ("TEST-AYAH-1").
9. **Privacy.** No analytics, no ads, no location upload. The only outbound calls: mp3quran, Quran text API, hadith CDN, and the AI path chosen at build time — the Cloudflare Worker (default) or, when explicitly opted in, Firebase AI Logic → Gemini Developer API (only on user action in Ask / search-by-meaning). The Worker forwards the question to Gemini, Workers AI or optional Anthropic; the Firebase path sends it to Gemini through Firebase with an App Check token and no key in app code. Both show the external-provider notice in Settings and About. A random local device ID is sent to the Worker only for abuse limits; no coordinates, birth data or downloaded file paths are sent to either path.

## Astronomy additions (calculation-first rule)

10. **The model never computes astronomy.** Numerical values shown in the UI come only from the local deterministic engine in `lib/features/astronomy/engine/`. If the model returns numbers, they are discarded; only its plain-Arabic explanation of the engine result is used.
11. **Engine results are labelled by method**, never by certainty about visibility. Visibility language stays conservative («فرصة رصد محتملة») and local weather/light pollution are always the user's responsibility.
12. **Only three evidence labels** are permitted in heritage content: `علم مؤكد`, `تفسير تاريخي`, `ادعاء غير موثّق`. An unsourced claim is not added at all.
13. **No astrology.** IAU constellations only; no zodiac signs, personality, luck, health, future, compatibility or religious interpretation of celestial events.

## Proper names are transliterated, never translated

14. **Latin proper names only from generated/source lists.** Surah, reciter and hadith-book names are proper names. When shown in Latin characters, they come only from `assets/config/surah_names.json` (source field `name_simple` of `https://api.quran.com/api/v4/chapters`) or from the source-backed generated lists `lib/core/latin_proper_names.dart` (mp3quran `language=eng` `name`, hadith `editions.json` `name`). Never use a meaning/translation field (`englishNameTranslation`, `translated_name.name`, `sourceName` as a meaning) and never change the spelling by hand or by AI. This applies to `Ali 'Imran` exactly as the source returns it; it is not rewritten to a preferred spelling.
15. **AI prompt rule (verbatim).** Every LLM prompt in the Ask and search-by-meaning modes must include the exact instruction `لا تترجم أسماء السور والقراء والكتب، اكتبها بحروف لاتينية كما وردت في القائمة المرفقة` and must attach the generated Latin name list. The Worker list (`server/cloudflare-worker/src/llm/proper_names.ts`) and the Flutter list (`lib/services/ai/ai_proper_names.dart`) are generated together by `npm run generate:names` and must stay identical. The list is guidance for spelling, never a source for verse/hadith text, grade or attribution. The app still validates every returned reference against local data in both provider paths.
16. **Reciter and hadith display.** Reciter/moshaf titles are shown verbatim from the API `name` field (including lock-screen metadata); hadith books are shown by their Arabic source title, with the source Latin title used only as a fallback from the source metadata/generated list. Neither is sent for translation.
