/// Curated reference texts. Each file lives in `docs/astro_reference/` and is
/// bundled as a Text module by Wrangler; the Worker never reads the filesystem.
import angularSeparation from '../../docs/astro_reference/angular-separation.md';
import bodyPosition from '../../docs/astro_reference/body-position.md';
import constellations from '../../docs/astro_reference/constellations.md';
import eclipses from '../../docs/astro_reference/eclipses.md';
import elongation from '../../docs/astro_reference/elongation.md';
import greatestElongation from '../../docs/astro_reference/greatest-elongation.md';
import illuminationMagnitude from '../../docs/astro_reference/illumination-magnitude.md';
import moonPhase from '../../docs/astro_reference/moon-phase.md';
import orb from '../../docs/astro_reference/orb.md';
import pairLongitude from '../../docs/astro_reference/pair-longitude.md';
import riseSetTransit from '../../docs/astro_reference/rise-set-transit.md';
import seasons from '../../docs/astro_reference/seasons.md';
import type { ReferenceStore } from './types';

export const REFERENCES: ReferenceStore = Object.freeze({
  'angular-separation': angularSeparation,
  'body-position': bodyPosition,
  constellations,
  eclipses,
  elongation,
  'greatest-elongation': greatestElongation,
  'illumination-magnitude': illuminationMagnitude,
  'moon-phase': moonPhase,
  orb,
  'pair-longitude': pairLongitude,
  'rise-set-transit': riseSetTransit,
  seasons,
});
