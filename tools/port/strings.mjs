// Generates Atomic/Resources/Localizable.xcstrings from Android's strings.xml files: every key the Swift
// sources name, in every language Android has it in. Text that only the iOS app needs is in ios-strings.json.
//
//   node tools/port/strings.mjs [--sync]
import { readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { readMany, ref, root, text } from './android.mjs';

/** Android's resource folder for each language the iOS app has. */
const LANGUAGES = {
  en: 'values', af: 'values-af', de: 'values-de', es: 'values-es', 'es-AR': 'values-es-rAR', 'es-MX': 'values-es-rMX',
  fil: 'values-b+fil', fr: 'values-fr', hi: 'values-hi', it: 'values-it-rIT', 'pt-BR': 'values-pt-rBR', sv: 'values-sv-rSE',
  ur: 'values-ur', 'zh-Hans': 'values-zh-rCN',
};

const ENTITIES = { amp: '&', lt: '<', gt: '>', quot: '"', apos: "'" };

function decode(raw) {
  let s = raw.replace(/<!\[CDATA\[([\s\S]*?)\]\]>/g, '$1').replace(/<\/?[a-z][^>]*>/gi, '')
    .replace(/&(#x?[0-9a-f]+|\w+);/gi, (all, name) => name[0] !== '#' ? ENTITIES[name] ?? all
      : String.fromCodePoint(name[1] === 'x' ? parseInt(name.slice(2), 16) : Number(name.slice(1))));
  s = s.trim();
  // Quotes around the whole text keep its spaces; without them Android collapses runs of white space.
  if (s.length > 1 && s.startsWith('"') && s.endsWith('"') && !s.endsWith('\\"')) s = s.slice(1, -1);
  else s = s.replace(/\s+/g, ' ');
  s = s.replace(/\\(u[0-9a-f]{4}|.)/gi, (_, e) =>
    e.length > 1 ? String.fromCharCode(parseInt(e.slice(1), 16)) : { n: '\n', t: '\t' }[e] ?? e);
  return s.replace(/%(\d+\$)?([sd])/g, (_, position, kind) => `%${position ?? ''}${kind === 's' ? '@' : 'ld'}`);
}

function parse(xml) {
  const out = new Map();
  xml = xml.replace(/<!--[\s\S]*?-->/g, '');
  for (const m of xml.matchAll(/<string\s+name="([^"]+)"[^>]*>([\s\S]*?)<\/string>/g)) out.set(m[1], decode(m[2]));
  for (const m of xml.matchAll(/<plurals\s+name="([^"]+)"[^>]*>([\s\S]*?)<\/plurals>/g)) {
    const forms = Object.fromEntries(
      [...m[2].matchAll(/<item\s+quantity="(\w+)"[^>]*>([\s\S]*?)<\/item>/g)].map((item) => [item[1], decode(item[2])]));
    // The catalog can only choose by a text's one number, so with two there is only the general form.
    out.set(m[1], forms.other.split('%').length > 2 ? forms.other : forms);
  }
  return out;
}

const files = readMany(Object.values(LANGUAGES).map((folder) => `app/src/main/res/${folder}/strings.xml`));
const strings = Object.fromEntries(Object.keys(LANGUAGES).map((language, i) => [language, parse(text(files[i]))]));
const own = JSON.parse(readFileSync(join(root, 'tools/port/ios-strings.json'), 'utf8'));

const used = new Set();
const missing = new Set();
for (const folder of ['Atomic', 'AtomicCore/Sources', 'AtomicWidgets']) {
  for (const file of readdirSync(join(root, folder), { recursive: true })) {
    if (!file.endsWith('.swift')) continue;
    const swift = readFileSync(join(root, folder, file), 'utf8');
    for (const m of swift.matchAll(/"([A-Za-z][A-Za-z0-9_]*)"/g))
      if (strings.en.has(m[1]) || m[1] in own) used.add(m[1]);
    for (const m of swift.matchAll(/(?:\b(?:L|label|plural|row|section|described|web|person|feature|DirectoryEntry)\(|\b(?:titleKey|labelKey|promptKey): )"([^"\\]*)"(?:, "([A-Za-z_]*)")?/g))
      for (const key of m.slice(1))
        if (key && !strings.en.has(key) && !(key in own)) missing.add(`${file}: ${key}`);
  }
}
if (missing.size) {
  console.error('No such string:\n ' + [...missing].join('\n '));
  process.exit(1);
}

/**
 * Where a language looks for a text it lacks, as Android does. The catalog gets the text that is found, because iOS
 * shows the bare key for one that is missing from the language it has chosen.
 */
const parent = (language) => language === 'es-AR' || language === 'es-MX' ? 'es' : 'en';
const translated = Object.fromEntries(Object.keys(LANGUAGES).map((language) => [language, 0]));

const unit = (value) => typeof value === 'string' ? { stringUnit: { state: 'translated', value } }
  : { variations: { plural: Object.fromEntries(Object.entries(value).map(([form, text]) => [form, unit(text)])) } };
const catalog = { sourceLanguage: 'en', strings: {}, version: '1.0' };
for (const key of [...used].sort()) {
  const localizations = {};
  for (const language of Object.keys(LANGUAGES)) {
    const find = (from) => key in own ? own[key][from] : strings[from].get(key);
    if (find(language) !== undefined) translated[language]++;
    localizations[language] = unit(find(language) ?? find(parent(language)) ?? find('en'));
  }
  catalog.strings[key] = { extractionState: 'manual', localizations };
}
writeFileSync(join(root, 'Atomic/Resources/Localizable.xcstrings'), JSON.stringify(catalog, null, 2) + '\n');

console.log(`from Android ${ref.slice(0, 7)}: ${used.size} strings; translated:`,
  Object.keys(LANGUAGES).map((l) => `${l} ${translated[l]}`).join(', '));
