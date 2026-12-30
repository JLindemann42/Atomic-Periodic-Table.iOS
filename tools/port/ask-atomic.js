// The assistant as the app calls it: one conversation over the engine's modules, with JSON going in and out. This
// file is the last part of ask-atomic-engine.js (tools/port/ai.mjs). The app gives it two functions, `readShared(path)`
// for a file of Atomic-Shared-Data and `readData(name)` for one of this folder's, which return null for a missing file.
const { RetrievalService, ChatOrchestrator, Strings } = modules.chat;
const { Entitlements } = modules.plan;
const cards = modules.cards;
const { FIELD_BY_ID, UnitConverter, recValue } = modules.data;
const { AGAIN, GOOD, REVIEW_SIZE, SKILLS, cardKey, review } = modules.study;

const OVERLAY_KEYS = ['element', 'description', 'element_group', 'element_appearance', 'element_phase', 'electrical_type', 'magnetic_type'];
const DAY = 86400000;
// JavaScriptCore gives undefined for a file that is not there, and the engine asks for null.
const shared = (path) => readShared(path) ?? null;

let texts, service, chat, home;
let tier = 'free', bonus = 0, gained = 0, study = {};
const stringsBy = new Map();

const stringsFor = (code) => {
  if (!stringsBy.has(code)) stringsBy.set(code, new Strings(code, texts[code] ?? {}, texts.en));
  return stringsBy.get(code);
};

/** An answer comes in the language of its question, so each language is loaded when it is first met. */
function loadLanguage(code) {
  if (service.overlays.has(code)) return;
  const elements = shared(`elements/elements_${code}.json`);
  if (elements == null) return;
  const rows = Object.fromEntries(Object.entries(JSON.parse(elements)).map(([key, row]) =>
    [key, Object.fromEntries(OVERLAY_KEYS.map((k) => [k, row[k] ?? '']))]));
  service.addOverlay(code, {
    rows, titles: shared(`datasets/titles_${code}.tsv`), explanations: shared(`datasets/explanations_${code}.tsv`),
  });
}

/** The cards that are due, the most overdue for their interval first. */
function due() {
  const now = Date.now();
  const overdue = ([, c]) => (now - c.due) / Math.max(c.due - c.last, DAY);
  return Object.entries(study).filter(([, c]) => c.due <= now).sort((a, b) => overdue(b) - overdue(a))
    .slice(0, REVIEW_SIZE).map(([key]) => key);
}

function record(skill, element, right) {
  if (!SKILLS.has(skill) || !element) return;
  const key = cardKey(skill, element);
  study[key] = review(study[key], right ? GOOD : AGAIN, Date.now());
}

// ---------- What a card draws ----------
const format = (value) => UnitConverter.formatValue(value);

/** Seen a little from the side and above, as on the web and in the Windows app. */
function project([x, y, z]) {
  const yaw = 0.62, pitch = 0.42;
  const depth = x * Math.sin(yaw) + z * Math.cos(yaw);
  return [x * Math.cos(yaw) - z * Math.sin(yaw), y * Math.cos(pitch) - depth * Math.sin(pitch)];
}

const CHARTS = {
  ElectronShell(element) {
    const value = recValue(element, 'electron_shells');
    const shells = cards.ElectronShells.parse(value.kind === 'text' ? value.raw : null);
    return shells.length ? { symbol: element.symbol, shells } : null;
  },
  CrystalStructure(element) {
    const value = recValue(element, 'crystal_structure');
    const system = cards.CrystalSystemResolver.resolve(value.kind === 'enum' ? value.localized : value.kind === 'text' ? value.raw : null);
    const lattice = modules.lattices.default[system];
    return lattice ? { system, points: lattice.vertices.map(project), edges: lattice.edges } : null;
  },
  NfpaDiamond: (element, strings) => (element.nfpa ? cards.NfpaLabeller.labels(element.nfpa, strings) : null),
  PoissonBand(element) {
    const band = cards.PoissonBandReducer.of(element, service.store);
    if (!band) return null;
    return {
      min: band.axisMin, max: band.axisMax,
      rows: [{ label: band.elementDisplay, low: band.elementLow, high: band.elementHigh },
        ...band.references.map(({ label, low, high }) => ({ label, low, high }))],
    };
  },
  IonizationSeries(element) {
    const series = cards.IonizationSeriesReducer.of(element);
    if (!series) return null;
    return {
      isLogarithmic: series.suggestedScale === 'Log10', closedShells: [...series.shellClosureAfter],
      steps: series.steps.map((s) => ({ order: s.order, value: s.electronVolts, label: s.display })),
    };
  },
  IsotopeDecay(element) {
    const series = cards.IsotopeSeriesReducer.of(element);
    if (!series) return null;
    const low = Math.floor(series.minLogSeconds);
    const high = Math.max(Math.ceil(series.maxLogSeconds), low + 1);
    const step = Math.max(1, Math.round((high - low) / 5));
    const ticks = [];
    for (let at = low; at <= high; at += step) ticks.push({ at, label: cards.DecadeLabels.timeLabel(at) });
    return {
      low, high, ticks,
      isotopes: series.points.filter((p) => p.stable || p.logSeconds != null)
        .map((p) => ({ name: p.name, mass: p.massNumber, halfLife: p.stable ? null : p.logSeconds, decay: p.decayGroup, label: p.halfLifeDisplay ?? '' })),
    };
  },
  Abundance(element, strings) {
    const profile = cards.AbundanceReducer.of(element, strings);
    if (!profile) return null;
    const share = (bar) => (bar.trace || bar.logMgPerKg == null ? null : (bar.logMgPerKg - profile.floorLog) / (profile.maxLog - profile.floorLog));
    return {
      groups: profile.groups.map((g) => ({ unit: g.unitLabel, bars: g.bars.map((b) => ({ label: b.label, value: b.display, share: share(b) })) })),
    };
  },
  TrendLine(element, strings, card) {
    const series = cards.TrendSeriesReducer.ofCard(card, service.store);
    if (!series) return null;
    return {
      isLogarithmic: series.suggestedScale === 'Log10',
      points: series.points.map((p) => ({ symbol: p.symbol, value: p.value, label: format(p.value) })),
    };
  },
  HeatMap(element, strings, card) {
    const map = cards.HeatMapReducer.ofCard(card, service.store);
    if (!map) return null;
    return {
      min: format(map.min), max: format(map.max),
      cells: map.cells.map((c) => ({ key: c.key, symbol: c.symbol, row: c.row, column: c.column, share: c.fraction, label: c.value == null ? '' : format(c.value) })),
    };
  },
  EmissionSpectrum: (element) => ({ symbol: element.symbol }),
};

function drawing(card, strings) {
  const element = card && service.store.element(card.elementKey);
  const chart = element && CHARTS[card.kind]?.(element, strings, card);
  return chart ? { kind: card.kind, title: card.title, at: cards.placeOf(card), chart } : null;
}
const drawings = (list, strings) => list.map((card) => drawing(card, strings)).filter(Boolean);

// ---------- The conversation ----------
const run = {
  /** `{ language, interests, study }`: the app's language, and what an earlier session's `memory` was. */
  start({ language, interests, study: deck }) {
    home = language;
    study = deck ?? {};
    texts = JSON.parse(readData('ask-atomic-strings'));
    const data = JSON.parse(readData('ask-atomic-data'));
    cards.setPoissonTable(data.tables.poisson);
    service = new RetrievalService({
      elements: JSON.parse(shared('elements/elements_en.json')), aliases: data.aliases, tables: data.tables,
      trigrams: shared('language/trigrams.tsv'), explanations: shared('datasets/explanations.tsv'),
      explanationsEn: shared('datasets/explanations_en.tsv'), screenChips: shared('datasets/screen_chips.tsv'),
    });
    loadLanguage('en');
    loadLanguage(language);
    const guides = new modules.guides.GuideAnswers(data.guides);
    chat = new ChatOrchestrator(service, stringsFor, () => new Entitlements(tier !== 'free', tier === 'pro+'), {
      language, guides: () => guides, study: { due, record },
      withXpBonus: (xp) => Math.floor((xp * (100 + bonus) + 50) / 100),
      onXp: (xp) => { gained += xp; },
    });
    chat.profile.load(interests);
    return {};
  },

  /** What the user has bought, and the bonus on XP in percent. */
  setPlan(plan) { [tier, bonus] = [plan.tier, plan.bonus]; return {}; },

  /** The cards after a sync. */
  setStudy(deck) { study = deck.study; return {}; },

  /** The cards of a message from another device, from their code. */
  draw({ code, language }) {
    loadLanguage(language);
    return { cards: drawings(cards.ChatCardCodec.decodeAll(code), stringsFor(language)) };
  },

  /** Where the chat is opened: the screen, and the element that is on it. */
  open({ screen, element }) {
    chat.openedFrom(screen ?? null, element ?? null);
    return run.suggestions();
  },

  suggestions() {
    const strings = stringsFor(chat.language);
    // The first of the tools' questions belongs with the general ones, which there are too many of to show them all.
    return chat.screen || chat.state.focusElement ? chat.openingSuggestions()
      : [...strings.array('ai_suggest_general'), ...strings.array('ai_suggest_tools').slice(0, 1)];
  },

  reset({ language }) {
    chat.reset();
    chat.state.activeLanguage = language ?? home;
    loadLanguage(chat.state.activeLanguage);
    return {};
  },

  greeting: () => chat.personalGreeting(stringsFor(home)) ?? stringsFor(home).get('ai_greeting'),

  ask({ question }) {
    gained = 0;
    loadLanguage(service.detectLanguage(question, chat.state.activeLanguage));
    const reply = chat.ask(question);
    const language = chat.language;
    const strings = stringsFor(language);
    const quiz = reply.quiz;
    const isAsking = quiz && quiz.summary == null;
    return {
      text: reply.text, language,
      declined: reply.source !== 'Declined' ? null
        : (reply.declineReason ?? 'Unknown').replace(/(?<!^)([A-Z])/g, '_$1').toLowerCase(),
      actions: reply.actions.map((a) => ({ label: a.label, target: a.target, args: Object.fromEntries(Object.entries(a.args ?? {}).map(([k, v]) => [k, String(v)])) })),
      cards: drawings(reply.cards, strings), cardCode: cards.ChatCardCodec.encodeAll(reply.cards),
      tiles: reply.tiles,
      quiz: quiz && {
        lead: quiz.lead, verdict: quiz.verdictText, isRight: quiz.verdict === 'RIGHT',
        done: isAsking ? quiz.index : quiz.answered, total: quiz.total, correct: quiz.correct, xp: quiz.xp,
        question: isAsking ? quiz.question : null, options: isAsking ? quiz.options : [], answer: quiz.answer,
      },
      // An open question's answers are buttons of their own, so what is left to offer is a way out.
      suggestions: isAsking ? [strings.get('ai_quiz_stop_chip')] : reply.suggestions,
      gainedXP: gained,
      memory: { interests: chat.profile.toJSON(), study },
    };
  },
};

globalThis.askAtomic = (name, json) => JSON.stringify(run[name](JSON.parse(json)));
