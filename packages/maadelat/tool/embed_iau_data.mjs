// Dev-only: mirror the reviewed NOOR IAU JSON assets into Dart string constants
// so maadelat is self-contained when published on pub.dev.
// Usage: node tool/embed_iau_data.mjs
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(here, '..', '..', '..');
const sourceDir = path.join(repoRoot, 'assets', 'astronomy');
const outputDir = path.join(here, '..', 'lib', 'src', 'astronomy', 'data');

const inputs = [
  ['iau_constellation_bounds.json', 'iauBoundsJson', 'iau_bounds_data.dart'],
  ['iau_constellation_names.json', 'iauNamesJson', 'iau_names_data.dart'],
];

fs.mkdirSync(outputDir, { recursive: true });

for (const [file, constant, output] of inputs) {
  const object = JSON.parse(fs.readFileSync(path.join(sourceDir, file), 'utf8'));
  const compact = JSON.stringify(object);
  if (compact.includes("'''")) {
    throw new Error(`${file} contains a Dart raw-string terminator`);
  }
  const description = file.includes('bounds')
    ? 'Embedded IAU 88-constellation boundary GeoJSON.'
    : 'Embedded IAU 88-constellation label and name GeoJSON.';
  const contents = [
    '// GENERATED FILE — do not edit by hand.',
    '// Source: NOOR assets/astronomy/' + file,
    '// Reviewed snapshot fetched 2026-11-27 from https://github.com/ofrohn/d3-celestial',
    '// License: BSD-3-Clause; see THIRD_PARTY_NOTICES.md.',
    `/// ${description}`,
    `const String ${constant} = r'''${compact}''';`,
    '',
  ].join('\n');
  fs.writeFileSync(path.join(outputDir, output), contents, 'utf8');
  console.log(`wrote ${output} (${compact.length} bytes of JSON)`);
}
