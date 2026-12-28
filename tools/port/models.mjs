// Generates AtomicCore/Sources/AtomicCore/Resources/reference.json, and the formula images, from the
// reference tables in Android's model/*Model.kt. Those are the source: never edit the output by hand.
//
//   node tools/port/models.mjs [--sync]
import { mkdirSync, rmSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { readMany, ref, root, text } from './android.mjs';

const MODELS = 'app/src/main/java/com/jlindemann/science/model';
const FILES = ['Constants', 'Equation', 'Indicator', 'Poisson', 'Geology', 'Dictionary', 'Series', 'Alloy', 'Solubility']
  .map((name) => `${name}Model`);
const contents = readMany(FILES.map((file) => `${MODELS}/${file}.kt`));
const source = Object.fromEntries(FILES.map((file, i) => [file, text(contents[i])]));

/** Parses the Kotlin expressions the tables are written in: literals, `+` between strings, and calls. */
class Parser {
  constructor(text, at) { this.s = text; this.i = at; }
  fail(what) { throw new Error(`${what} at ${this.i}: ${this.s.slice(this.i, this.i + 60)}`); }
  space() {
    for (;;) {
      const m = /^(\s+|\/\/[^\n]*|\/\*[\s\S]*?\*\/)/.exec(this.s.slice(this.i, this.i + 4000));
      if (!m) return;
      this.i += m[0].length;
    }
  }
  string() {
    let out = '';
    for (this.i++; this.s[this.i] !== '"'; this.i++) {
      const c = this.s[this.i];
      if (c === '$') this.fail('string template');
      if (c !== '\\') { out += c; continue; }
      const e = this.s[++this.i];
      if (e === 'u') { out += String.fromCharCode(parseInt(this.s.slice(this.i + 1, this.i + 5), 16)); this.i += 4; }
      else out += { n: '\n', t: '\t', r: '\r' }[e] ?? e;
    }
    this.i++;
    return out;
  }
  value() {
    this.space();
    let v;
    if (this.s[this.i] === '"') v = this.string();
    else {
      const number = /^[+-]?\d+(\.\d+)?/.exec(this.s.slice(this.i, this.i + 40));
      const name = /^[A-Za-z_][\w.]*/.exec(this.s.slice(this.i, this.i + 200));
      if (number) { this.i += number[0].length; v = Number(number[0]); }
      else if (name) {
        this.i += name[0].length;
        v = this.s[this.i] === '(' ? { call: name[0], args: this.args() } : { name: name[0] };
      } else this.fail('unexpected token');
    }
    this.space();
    if (typeof v === 'string' && this.s[this.i] === '+') { this.i++; return v + this.value(); }
    return v;
  }
  args() {
    const out = [];
    this.i++;
    for (this.space(); this.s[this.i] !== ')'; this.space()) {
      out.push(this.value());
      this.space();
      if (this.s[this.i] === ',') this.i++;
      else if (this.s[this.i] !== ')') this.fail('expected , or )');
    }
    this.i++;
    return out;
  }
}

/** Every `opener(...)` in a file, as its arguments. `after` skips to where the table starts. */
function rows(file, opener, after = '') {
  const kotlin = source[file];
  const out = [];
  let from = after ? kotlin.indexOf(after) : 0;
  if (from < 0) throw new Error(`${file}: no ${after}`);
  for (;;) {
    const at = kotlin.indexOf(opener + '(', from);
    if (at < 0) break;
    const p = new Parser(kotlin, at + opener.length);
    out.push(p.args());
    from = p.i;
  }
  if (!out.length) throw new Error(`${file}: no rows`);
  return out;
}

function table(file, opener, columns, after) {
  return rows(file, opener, after).map((args, i) => {
    if (args.length !== columns.length) throw new Error(`${file} row ${i}: ${args.length} values, ${columns.length} columns`);
    return Object.fromEntries(columns.map((c, n) => [c, typeof args[n] === 'string' ? args[n].trim() : args[n]]));
  });
}

const equations = table('EquationModel', '.add(Equation', ['title', 'category', 'image', 'info'])
  .map((e) => ({ ...e, image: e.image.name.replace('R.drawable.', ''), info: e.info.split('\n').map((l) => l.trim()).join('\n') }));

const solubility = source.SolubilityModel;
const anions = new Parser(solubility, solubility.indexOf('listOf(')).value().args;

const constantColumns = ['name', 'value', 'unit', 'info', 'category'];
const constants = table('ConstantsModel', '.add(Constants', constantColumns);
// Android's committed code gives this one Euler's constant. Its fix is made but not committed; without that value here,
// this line does nothing and can go.
const catalan = constants.find((c) => c.name === 'Catalan constant');
if (catalan?.value === '0.57721566490153286060') catalan.value = '0.91596559417721901505';

const reference = {
  constants: constants.filter((c, i) => constants.findIndex((o) => constantColumns.every((k) => o[k] === c[k])) === i),
  equations,
  indicators: table('IndicatorModel', '.add(Indicator',
    ['id', 'acid', 'acidColor', 'neutral', 'neutralColor', 'alkali', 'alkaliColor']),
  poisson: table('PoissonModel', '.add(Poisson', ['name', 'start', 'end', 'type']),
  geology: table('GeologyModel', '.add(Geology',
    ['name', 'type', 'group', 'color', 'streak', 'crystal', 'hardness', 'luster', 'density', 'magnetism', 'hydrochloride']),
  dictionary: table('DictionaryModel', '.add(Dictionary', ['category', 'heading', 'text', 'wiki']),
  series: table('SeriesModel', 'arrayOf', ['element', 'voltage', 'charge', 'symbol'], 'seriesData = listOf('),
  alloys: table('AlloyModel', '.add(Alloy', ['name', 'base', 'composition', 'info', 'wiki']),
  solubility: {
    anions,
    rows: rows('SolubilityModel', 'SolubilityColumn', 'fun getColumns')
      .map(([cation, values]) => ({ cation, values: values.args })),
  },
};
for (const r of reference.solubility.rows) if (r.values.length !== anions.length) throw new Error(`solubility ${r.cation}`);

writeFileSync(join(root, 'AtomicCore/Sources/AtomicCore/Resources/reference.json'), JSON.stringify(reference, null, 1) + '\n');

const images = join(root, 'Atomic/Assets.xcassets/Formulas');
rmSync(images, { recursive: true, force: true });
mkdirSync(images, { recursive: true });
const info = { author: 'xcode', version: 1 };
const json = (path, value) => writeFileSync(path, JSON.stringify(value, null, 2) + '\n');
json(join(images, 'Contents.json'), { info });
const names = [...new Set(equations.map((e) => e.image))];
const pictures = readMany(names.map((name) => `app/src/main/res/drawable/${name}.png`));
for (const [i, name] of names.entries()) {
  const set = join(images, `${name}.imageset`);
  mkdirSync(set);
  writeFileSync(join(set, `${name}.png`), pictures[i]);
  json(join(set, 'Contents.json'), {
    images: [{ filename: `${name}.png`, idiom: 'universal' }],
    info,
    properties: { 'template-rendering-intent': 'template' },
  });
}

console.log(`from Android ${ref.slice(0, 7)}:`,
  Object.entries(reference).map(([k, v]) => `${k} ${v.length ?? v.rows.length}`).join(', '));
