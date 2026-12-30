// Writes what the widgets show, one file per language: AtomicWidgets/Daily/daily-<language>.json. A widget may use about
// 30 MB of memory, too little for all the element data and Ask Atomic's engine, so its texts are made here: the elements'
// names and descriptions from the shared data, and the facts as the web version's port of Android's DataFacts words them.
//
//   node tools/port/widgets.mjs
//
// Run it again after the shared data has changed, and after ai.mjs.
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import { root } from './android.mjs';

const web = resolve(process.env.ATOMIC_WEB ?? join(root, '../Atomic-Periodic-Table.Web'));
const engine = (name) => import(pathToFileURL(join(web, 'src/static/ai', `${name}.js`)).href);
const { DataFacts, KnowledgeStore } = await engine('data');
const { Strings } = await engine('chat');
const json = (path) => JSON.parse(readFileSync(join(root, path), 'utf8'));

const texts = json('AtomicCore/Sources/AtomicCore/Resources/ask-atomic-strings.json');
const english = json('shared/elements/elements_en.json');
const facts = new DataFacts(KnowledgeStore.build(english));
const capitalised = (name) => name.charAt(0).toUpperCase() + name.slice(1);
const keys = Object.keys(english).sort((a, b) => english[a].element_atomic_number - english[b].element_atomic_number);

mkdirSync(join(root, 'AtomicWidgets/Daily'), { recursive: true });
for (const language of Object.keys(texts)) {
  const rows = json(`shared/elements/elements_${language}.json`);
  const strings = new Strings(language, texts[language], texts.en);
  const value = (key, field) => rows[key]?.[field] || english[key][field] || '';
  const name = (key) => capitalised(value(key, 'element'));
  // A widget shows no bold, which the chat's Markdown has.
  const say = (fact) => fact && DataFacts.render(fact, strings, { name }).replaceAll('**', '');
  const content = {
    elements: keys.map((key) => ({
      key, symbol: english[key].short, name: name(key), group: value(key, 'element_group'),
      description: value(key, 'description'), fact: say(facts.forElement(key)) ?? undefined,
    })),
    facts: strings.array('ai_facts'),
    dataFacts: facts.extremes().map(say),
  };
  writeFileSync(join(root, `AtomicWidgets/Daily/daily-${language}.json`), JSON.stringify(content, null, 1) + '\n');
  console.log(`${language}: ${content.elements.length} elements, ${content.facts.length} + ${content.dataFacts.length} facts`);
}
