// Generates Atomic/Assets.xcassets/Icons from Android's drawings: every "ic_…" the Swift sources name, and the same for the
// widgets in AtomicWidgets. They are template images, so they take the colour of the text around them.
//
//   node tools/port/icons.mjs [--sync]
import { mkdirSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { readMany, ref, root, text } from './android.mjs';

const attribute = (tag, name) => new RegExp(`android:${name}="([^"]*)"`).exec(tag)?.[1];

/** One of Android's vector drawings as SVG. Its colours are dropped, less those that say "do not paint". */
export function toSVG(xml, name) {
  if (/<(group|clip-path|aapt:attr)\b/.test(xml)) throw new Error(`${name}: has more than plain paths`);
  const root = /<vector\b[^>]*>/.exec(xml)[0];
  const paints = (colour) => colour && !/transparent|^#00[0-9a-f]{6}$/i.test(colour);
  const paths = [...xml.matchAll(/<path\b[^>]*>/g)].map(([tag]) => {
    const stroke = paints(attribute(tag, 'strokeColor'));
    const fill = paints(attribute(tag, 'fillColor'));
    if (!stroke && !fill) return '';
    const parts = [`d="${attribute(tag, 'pathData')}"`, `fill="${fill ? '#000' : 'none'}"`];
    if (attribute(tag, 'fillType') === 'evenOdd') parts.push('fill-rule="evenodd"');
    if (stroke) {
      parts.push('stroke="#000"', `stroke-width="${attribute(tag, 'strokeWidth') ?? 1}"`);
      for (const side of ['Cap', 'Join']) {
        const value = attribute(tag, `strokeLine${side}`);
        if (value) parts.push(`stroke-line${side.toLowerCase()}="${value}"`);
      }
    }
    return `  <path ${parts.join(' ')}/>\n`;
  });
  const [width, height] = ['viewportWidth', 'viewportHeight'].map((side) => attribute(root, side));
  return `<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 ${width} ${height}">\n${paths.join('')}</svg>\n`;
}

/** The drawings that a target's sources name. */
function named(target) {
  const used = new Set();
  for (const file of readdirSync(join(root, target), { recursive: true })) {
    if (!file.endsWith('.swift')) continue;
    for (const m of readFileSync(join(root, target, file), 'utf8').matchAll(/"(ic_[a-z0-9_]+)"/g)) used.add(m[1]);
  }
  return [...used].sort();
}

const targets = new Map(['Atomic', 'AtomicWidgets'].map((target) => [target, named(target)]));
const names = [...new Set([...targets.values()].flat())];
// Drawings that are not in Android's recorded commit yet are kept here, and go first.
const ownFolder = join(root, 'tools/port/drawable');
const own = new Set(readdirSync(ownFolder).map((file) => file.replace('.xml', '')));
const fromAndroid = names.filter((name) => !own.has(name));
const files = new Map(readMany(fromAndroid.map((name) => `app/src/main/res/drawable/${name}.xml`)).map((file, i) => [fromAndroid[i], file]));
for (const name of own) files.set(name, readFileSync(join(ownFolder, `${name}.xml`)));
const contents = (value) => JSON.stringify({ ...value, info: { author: 'xcode', version: 1 } }, null, 2) + '\n';
for (const [target, icons] of targets) {
  const folder = join(root, target, 'Assets.xcassets/Icons');
  rmSync(folder, { recursive: true, force: true });
  mkdirSync(folder, { recursive: true });
  writeFileSync(join(folder, 'Contents.json'), contents({}));
  for (const name of icons) {
    const set = join(folder, `${name}.imageset`);
    mkdirSync(set);
    writeFileSync(join(set, `${name}.svg`), toSVG(text(files.get(name)), name));
    writeFileSync(join(set, 'Contents.json'), contents({
      images: [{ filename: `${name}.svg`, idiom: 'universal' }],
      properties: { 'preserves-vector-representation': true, 'template-rendering-intent': 'template' },
    }));
  }
}
console.log(`from Android ${ref.slice(0, 7)}: ${names.length} icons`);
