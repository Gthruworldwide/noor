/**
 * Dev-only generator for the proper-name attachment used by every LLM prompt.
 * Names are copied verbatim from the source fields; no meaning/translation
 * field is read and no spelling is edited by hand.
 *
 * Run: npm run generate:names
 */
import { writeFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const SURAH_URL = 'https://api.quran.com/api/v4/chapters';
const RECITER_URL = 'https://www.mp3quran.net/api/v3/reciters?language=eng';
const HADITH_URL =
  'https://cdn.jsdelivr.net/gh/fawazahmed0/hadith-api@1/editions.json';
const OUTPUT = join(
  dirname(fileURLToPath(import.meta.url)),
  '..',
  'src',
  'llm',
  'proper_names.ts',
);
const DART_OUTPUT = join(
  dirname(fileURLToPath(import.meta.url)),
  '..',
  '..',
  '..',
  'lib',
  'services',
  'ai',
  'ai_proper_names.dart',
);

async function getJson<T>(url: string): Promise<T> {
  const response = await fetch(url);
  if (!response.ok) throw new Error(`${url} returned ${response.status}`);
  return (await response.json()) as T;
}

const unique = (names: string[]): string[] =>
  [...new Set(names.map((n) => n.trim()).filter(Boolean))].sort();

const chapters = await getJson<{
  chapters: Array<{ id: number; name_simple: string }>;
}>(SURAH_URL);
if (chapters.chapters.length !== 114) {
  throw new Error('Surah source did not return 114 chapters');
}
const surahs = unique(chapters.chapters.map((c) => c.name_simple));
if (surahs.some((n) => !n)) throw new Error('Empty surah name in source');

const reciters = await getJson<{ reciters: Array<{ name: string }> }>(
  RECITER_URL,
);
const reciterNames = unique(reciters.reciters.map((r) => r.name));
if (reciterNames.length === 0) throw new Error('No reciter names in source');

const editions = await getJson<Record<string, { name: string }>>(HADITH_URL);
const hadithNames = unique(Object.values(editions).map((e) => e.name));
if (hadithNames.length === 0) throw new Error('No hadith names in source');

const generatedAt = new Date().toISOString();
const quote = (value: string) =>
  `'${value.replace(/\\/g, '\\\\').replace(/'/g, "\\'")}'`;

const body = `// Generated file — do not edit by hand.
// Surahs: ${SURAH_URL} (name_simple)
// Reciters: ${RECITER_URL} (name)
// Hadith books: ${HADITH_URL} (name)
// Generated at: ${generatedAt}
// These are proper names only; never translate and never use them as religious text.

export const PROPER_NAMES_GENERATED_AT = ${quote(generatedAt)};

/** Source-backed Latin proper names attached verbatim to every LLM prompt. */
export const PROPER_NAMES: readonly string[] = [
${surahs.map((n) => `  ${quote(n)},`).join('\n')}
  // Reciters (mp3quran language=eng)
${reciterNames.map((n) => `  ${quote(n)},`).join('\n')}
  // Hadith books (hadith-api editions.json)
${hadithNames.map((n) => `  ${quote(n)},`).join('\n')}
];
`;

await writeFile(OUTPUT, body, 'utf8');

// Keep the Flutter prompt list byte-for-byte aligned with the Worker list.
const allNames = [...surahs, ...reciterNames, ...hadithNames];
const dartBody = `// Generated from server/cloudflare-worker/src/llm/proper_names.ts.
// Source generated at: ${generatedAt}
// Proper names only; never translate them and never use them as religious text.
// Regenerate with: cd server/cloudflare-worker && npm run generate:names

const kAiProperNames = <String>[
${allNames.map((name) => `  ${JSON.stringify(name)},`).join('\n')}
];
`;
await writeFile(DART_OUTPUT, dartBody, 'utf8');

console.log(
  `Generated ${OUTPUT} (${surahs.length} surahs, ${reciterNames.length} reciters, ${hadithNames.length} books)`,
);
console.log(`Generated ${DART_OUTPUT} (${allNames.length} names)`);
