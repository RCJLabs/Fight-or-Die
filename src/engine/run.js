/**
 * Auto-battler run: shop → fight → repeat until enough wins or out of lives.
 *
 * The run object is plain JSON (safe to save to localStorage or send to a
 * server). Functions here mutate it in place and return { ok, error }.
 * Shop rolls are seeded from (run seed, round, reroll count), and a round's
 * event from (run seed, round), so there's no RNG state to serialize.
 *
 * A run with a `log` array records each player action that succeeds, as
 * [name, ...args] (a fight as ['fight', outcome]), so a server can replay
 * the run from its seed and check it (src/engine/verify.js). Runs without
 * one, such as bots', record nothing.
 */
import { CHAMPION_IDS, CHAMPION_RULES, CHAMPIONS } from '../data/champions.js';
import { DRILL, GEAR_SLOTS, MAX_QUALITY } from '../data/constants.js';
import { EVENTS, EVENT_IDS, EVENT_RULES } from '../data/events.js';
import { ITEMS, RELIC_IDS, itemsForCulture } from '../data/items/index.js';
import { ORDERS } from '../data/orders.js';
import { SUPPLIES, SUPPLY_RULES } from '../data/supplies.js';
import { BATTLE_CRIES, DEFAULT_TACTICS, TACTIC_OPTIONS, TACTIC_SWITCHES } from '../data/tactics.js';
import { WARRIORS, WARRIOR_IDS } from '../data/warriors.js';
import { ERAS } from '../data/eras.js';
import { kitToLoadout } from './builds.js';
import { arenaForRun } from './arena.js';
import { ARENAS } from '../data/arenas.js';
import { createRng } from './rng.js';
import { HEROIC_LEVELS, MAX_HEROIC } from '../data/heroic.js';
import { DAILY_DECK_FROM, DAILY_MUTATORS_FROM, MUTATORS, MUTATOR_IDS } from '../data/mutators.js';
import { ALT_KITS } from '../data/kits.js';
import { DUO_RULES } from '../data/duo.js';

export const RULES = {
  /** A battle cry's tick (battleCry): 1 to this (the fight's tick limit). */
  maxCryTick: 60,
  startGold: 10,
  goldPerRound: 8,
  rerollCost: 1,
  /** Spoils of war: every this many regular wins, the beaten warrior's gear is on offer… */
  spoilsEvery: 2,
  /** …this many pieces of it… */
  spoilsChoices: 2,
  /** …at this share of the price, rounded up. Draft bots never fight, so spoils can't be free. */
  spoilsPrice: 0.5,
  /** War council: a quick run of fights against the scouted opponent (the client plays them), paid once a round. */
  councilCost: 1,
  /** +1 gold per this much banked at the end of a round… */
  interestPer: 5,
  /** …up to this much. Creates a spend-now vs. save-for-later choice. */
  interestMax: 3,
  shopSize: 5,
  winsToFinish: 10,
  lives: 5,
  maxPerks: 3,
  sellRefund: 0.5,
  /**
   * The market's tier is bought, as in Battlegrounds: the next tier costs
   * this much when you reach the one before, and 1 less each round you wait,
   * down to marketMinCost.
   */
  marketCosts: { 2: 5, 3: 8, 4: 9 },
  marketMinCost: 1,
  /** Tier 4 is rare goods: from it, every shop also offers a relic. */
  maxMarket: 4,
  relicMarket: 4,
  maxRelics: 2,
  /** A ★★★ masterwork of this tier or above discovers one of discoverChoices relics. */
  masterworkMinTier: 2,
  discoverChoices: 3,
  /** Shop weight for items of the market's own tier, so upgrades actually show up. */
  newestTierWeight: 1.4,
  /** [streak length, bonus gold], as in TFT: a run of wins, or of losses, pays. */
  streakGold: [
    [2, 1],
    [4, 2],
  ],
};

/** The tier a round's market had before tiers were bought: saves from then migrate to it. */
const LEGACY_UNLOCKS = [
  [1, 1],
  [3, 2],
  [5, 3],
];

export function legacyTier(round) {
  let tier = 1;
  for (const [from, t] of LEGACY_UNLOCKS) if (round >= from) tier = t;
  return tier;
}

/** Brings a saved run up to date: fields added since it was saved get their defaults. */
export function migrate(run) {
  if (run.market == null) {
    run.market = legacyTier(run.round);
    run.marketSince = run.round;
  }
  run.frozen ??= false;
  run.crowned ??= false;
  run.relics ??= [];
  run.drill ??= 0;
  run.discoveries ??= [];
  run.discovered ??= 0;
  run.order ??= null;
  if (run.streak == null) {
    let streak = 0;
    for (const h of run.history) if (!h.champion) streak = nextStreak(streak, h.outcome);
    run.streak = streak;
  }
  return run;
}

/** Actions that leave a purchase undoable (undoBuy): more buys, and tactics. */
const KEEPS_UNDO = new Set(['buy', 'undoBuy', 'setTactic', 'setSwitch']);

/** Records a successful player action in the run's log, if it keeps one. */
function note(run, ...op) {
  if (Array.isArray(run.log)) run.log.push(op);
  // Anything else settles the purchases made so far.
  if (!KEEPS_UNDO.has(op[0])) delete run.undo;
}

/** What a purchase can change, to put back on undoBuy. */
function buySnapshot(run) {
  return structuredClone({
    gold: run.gold,
    loadout: run.loadout,
    perks: run.perks,
    relics: run.relics,
    shop: run.shop,
    discovered: run.discovered,
    discoveries: run.discoveries,
  });
}

/** Price of the next market tier now, or null at the top. */
export function marketPrice(run) {
  if (run.market >= RULES.maxMarket) return null;
  const base = RULES.marketCosts[run.market + 1] + heroicRules(run).marketCost;
  return Math.max(RULES.marketMinCost, base - (run.round - run.marketSince));
}

export function upgradeMarket(run) {
  const price = marketPrice(run);
  if (price == null) return { ok: false, error: 'The market is at its top tier.' };
  if (run.gold < price) return { ok: false, error: 'Not enough gold.' };
  run.gold -= price;
  run.market++;
  run.marketSince = run.round;
  // The market restocks from its new tier; a frozen shop keeps its offers.
  rollShop(run, run.frozen ? frozenOffers(run) : []);
  note(run, 'upgradeMarket');
  return { ok: true };
}

const frozenOffers = (run) => run.shop.filter((id) => id && stillUseful(run, ITEMS[id]));

/** Freeze: the offers left in the shop stay for next round. Rerolling unfreezes. */
export function toggleFreeze(run) {
  run.frozen = !run.frozen;
  note(run, 'toggleFreeze');
  return { ok: true };
}

/** Signed: +n after n wins in a row, -n after n losses; a draw resets it. */
function nextStreak(streak, outcome) {
  if (outcome === 'win') return streak > 0 ? streak + 1 : 1;
  if (outcome === 'loss') return streak < 0 ? streak - 1 : -1;
  return 0;
}

export function streakBonus(streak) {
  let gold = 0;
  for (const [n, g] of RULES.streakGold) if (Math.abs(streak) >= n) gold = g;
  return gold;
}

/** No handicaps: Heroic 0. */
const NO_HEROIC = Object.freeze({
  smartRivals: 0, startGold: 0, championLead: 0, marketCost: 0, rerollCost: 0,
  interestMax: 0, finalRelics: 0, lives: 0, rivalLead: 0, goldPerRound: 0,
});

/** A Heroic level as a whole number from 0 to MAX_HEROIC. */
export function heroicLevel(level) {
  const n = Math.floor(Number(level));
  return Number.isFinite(n) ? Math.max(0, Math.min(MAX_HEROIC, n)) : 0;
}

/**
 * The handicaps a run's Heroic level adds up to (src/data/heroic.js), or
 * a level's: { smartRivals, startGold, … }, each 0 when not in play.
 */
export function heroicRules(runOrLevel) {
  const level = heroicLevel(typeof runOrLevel === 'object' ? (runOrLevel?.heroic ?? 0) : runOrLevel);
  if (!level) return NO_HEROIC;
  const out = { ...NO_HEROIC };
  for (const l of HEROIC_LEVELS) if (l.level <= level) for (const [k, v] of Object.entries(l.effect)) out[k] += v;
  return out;
}

/** No mutator: the usual rules. */
const NO_MUTATOR = Object.freeze({ arena: null, quality: 1, noSlots: [], startRanged: false, slotWeight: {}, winGold: 0, noInterest: false, custom: null, era: null });

/** A mutator id, or null for none or one that doesn't exist. */
export function mutatorId(id) {
  return typeof id === 'string' && Object.hasOwn(MUTATORS, id) ? id : null;
}

/**
 * The rule changes of a run's mutator (src/data/mutators.js), or of a
 * mutator id: { arena, quality, noSlots, … }, the usual rules when none.
 */
export function mutatorRules(runOrId) {
  const id = mutatorId(typeof runOrId === 'object' ? (runOrId?.mutator ?? null) : runOrId);
  return id ? { ...NO_MUTATOR, ...MUTATORS[id].effect } : NO_MUTATOR;
}

/**
 * The warriors an era draft (a run's mutator, or a mutator id) keeps to,
 * in roster order (data/eras.js), or null when it's no era draft.
 */
export function eraWarriors(runOrId) {
  const era = mutatorRules(runOrId).era;
  return era ? WARRIOR_IDS.filter((w) => ERAS[era].warriors.includes(w)) : null;
}

/**
 * The daily challenge's mutator for a date ("YYYY-MM-DD"), drawn from the
 * date: every player gets the same. null before DAILY_MUTATORS_FROM.
 */
export function dailyMutator(date) {
  if (typeof date !== 'string' || date < DAILY_MUTATORS_FROM) return null;
  // A mutator joins on its dailyFrom: the days before keep theirs.
  const pool = MUTATOR_IDS.filter((id) => joinedOn(id) <= date);
  if (date < DAILY_DECK_FROM) return createRng(`daily:${date}:mutator`).pick(pool);
  return deckCard(pool, dayNumber(date) - dayNumber(deckFrom(pool)));
}

const joinedOn = (id) => MUTATORS[id].dailyFrom ?? DAILY_MUTATORS_FROM;

/** The day a pool's deals start: DAILY_DECK_FROM, or the day its newest mutator joined. */
const deckFrom = (pool) => pool.map(joinedOn).reduce((a, b) => (b > a ? b : a), DAILY_DECK_FROM);

/**
 * The mutator a pool's deals give on its `day`th day: every one once in each
 * run of pool.length days, and never the same two days running, where one
 * deal meets the next or a mutator joins: there the first two swap.
 */
function deckCard(pool, day) {
  const n = pool.length;
  const deal = (k) => shuffleWith(createRng(`daily:deck:${k}`), pool);
  const k = Math.floor(day / n);
  const deck = deal(k);
  const before = k > 0 ? deal(k - 1)[n - 1] : lastBefore(pool);
  if (n > 2 && deck[0] === before) [deck[0], deck[1]] = [deck[1], deck[0]];
  return deck[day % n];
}

/** The last day's mutator before a pool's deals start: null where the deck itself started. */
function lastBefore(pool) {
  const from = deckFrom(pool);
  if (from === DAILY_DECK_FROM) return null;
  const old = pool.filter((id) => joinedOn(id) < from);
  return deckCard(old, dayNumber(from) - 1 - dayNumber(deckFrom(old)));
}

/** Fisher–Yates with an rng (as lobby.js deals seats). */
function shuffleWith(rng, arr) {
  const a = [...arr];
  for (let i = a.length - 1; i > 0; i--) {
    const j = rng.int(0, i + 1);
    [a[i], a[j]] = [a[j], a[i]];
  }
  return a;
}

/** A "YYYY-MM-DD" date as a count of days (from 1970-01-01), by arithmetic: no Date in the engine. */
export function dayNumber(date) {
  const [Y, m, d] = date.split('-').map(Number);
  const y = m <= 2 ? Y - 1 : Y;
  const era = Math.floor(y / 400);
  const yoe = y - era * 400;
  const doy = Math.floor((153 * (m > 2 ? m - 3 : m + 9) + 2) / 5) + d - 1;
  return era * 146097 + yoe * 365 + Math.floor(yoe / 4) - Math.floor(yoe / 100) + doy - 719468;
}

/**
 * A run's starting kit: 'alt' for the warrior's alternate kit (src/data/
 * kits.js, unlocked by mastery), or null for its usual one.
 */
export function kitId(kit, warriorId) {
  return kit === 'alt' && Object.hasOwn(ALT_KITS, warriorId) ? 'alt' : null;
}

/** The starting loadout under a mutator: its stars, empty slots and ranged weapon. */
function startingLoadout(w, m, kit = null) {
  const loadout = kitToLoadout(kit === 'alt' ? ALT_KITS[w.id].kit : w.startingKit);
  if (m.startRanged && !loadout.ranged) {
    // The culture's first ranged weapon: the lowest tier, then the cheapest.
    const ranged = itemsForCulture(w.culture)
      .filter((it) => it.slot === 'ranged' && it.kind === 'weapon')
      .sort((a, b) => a.tier - b.tier || a.cost - b.cost || (a.id < b.id ? -1 : 1));
    if (ranged.length) loadout.ranged = { id: ranged[0].id, q: 1 };
  }
  for (const slot of m.noSlots) loadout[slot] = null;
  for (const slot of Object.keys(loadout)) if (loadout[slot]) loadout[slot].q = m.quality;
  return loadout;
}

/**
 * @param {object} [lobby] from lobby.js lobbyOf(draft): the run's rivals.
 *   Runs without one (bots, tests, saves from before the draft) meet a
 *   random bot each round.
 * @param {number} [heroic] the Heroic level (src/data/heroic.js); 0 leaves
 *   the run without the field.
 * @param {string} [mutator] a run mutator's id (src/data/mutators.js); null
 *   leaves the run without the field.
 * @param {string} [kit] 'alt' to start with the warrior's alternate kit
 *   (src/data/kits.js); null for its usual one, without the field.
 */
export function createRun(warriorId, seed = Date.now(), lobby = null, heroic = 0, mutator = null, kit = null) {
  const w = WARRIORS[warriorId];
  if (!w) throw new Error(`Unknown warrior: ${warriorId}`);
  const level = heroicLevel(heroic);
  const h = heroicRules(level);
  const mut = mutatorId(mutator);
  const m = mutatorRules(mut);
  const k = kitId(kit, warriorId);
  const run = {
    version: 1,
    warriorId,
    seed: String(seed),
    round: 1,
    wins: 0,
    losses: 0,
    draws: 0,
    lives: RULES.lives + h.lives,
    gold: RULES.startGold + h.startGold,
    rerolls: 0,
    loadout: startingLoadout(w, m, k),
    perks: [],
    tactics: { ...DEFAULT_TACTICS },
    market: 1,
    marketSince: 1,
    frozen: false,
    streak: 0,
    /** Beat the final champion (src/data/champions.js). */
    crowned: false,
    relics: [],
    /** Levels of drill bought (DRILL in src/data/constants.js). */
    drill: 0,
    /** The battle order issued for the next fight (src/data/orders.js), or null. */
    order: null,
    /** Pending choices, oldest first: { reason, from?, options: [itemId] }. */
    discoveries: [],
    discovered: 0,
    shop: [],
    history: [],
    status: 'shopping', // 'shopping' | 'won' | 'lost'
  };
  if (lobby) run.lobby = structuredClone(lobby);
  if (level) run.heroic = level;
  if (mut) run.mutator = mut;
  if (k) run.kit = k;
  rollShop(run);
  return run;
}

/** Run effects of the relics held, and the mutator's win gold: interestMax, winGold, freeRerolls. */
export function relicEcon(run) {
  const econ = { interestMax: 0, winGold: mutatorRules(run).winGold, freeRerolls: 0 };
  for (const id of run.relics ?? []) for (const [k, v] of Object.entries(ITEMS[id].econ ?? {})) econ[k] += v;
  return econ;
}

/** Can this item still do anything for the run? (Not a maxed duplicate, an owned perk or relic.) */
function stillUseful(run, item) {
  if (item.kind === 'perk') return !run.perks.includes(item.id);
  if (item.kind === 'relic') return !run.relics.includes(item.id);
  const cur = run.loadout[item.slot];
  return !(cur && cur.id === item.id && cur.q >= MAX_QUALITY);
}

/** @param {string[]} [keep] offers that stay (a frozen shop); the rest are drawn. */
export function rollShop(run, keep = []) {
  const rng = createRng(`${run.seed}:shop:${run.round}:${run.rerolls}`);
  const tier = run.market;
  const m = mutatorRules(run);
  const entries = itemsForCulture(WARRIORS[run.warriorId].culture)
    .filter((it) => it.tier <= tier && stillUseful(run, it) && !keep.includes(it.id) && !m.noSlots.includes(it.slot))
    .map((it) => [it.id, (it.tier === tier ? RULES.newestTierWeight : 1) * (m.slotWeight[it.slot] ?? 1)]);
  const shop = keep.filter((id) => ITEMS[id].kind !== 'relic');
  while (shop.length < RULES.shopSize && entries.length) {
    const id = rng.weighted(entries);
    shop.push(id);
    entries.splice(
      entries.findIndex((e) => e[0] === id),
      1,
    );
  }
  // Rare goods: one relic offer after the gear.
  if (run.market >= RULES.relicMarket) {
    const kept = keep.find((id) => ITEMS[id].kind === 'relic');
    const open = RELIC_IDS.filter((id) => stillUseful(run, ITEMS[id]));
    const relicId = kept ?? (open.length ? rng.pick(open) : null);
    if (relicId) shop.push(relicId);
  }
  run.shop = shop;
}

export function refundFor(entry) {
  return Math.floor(ITEMS[entry.id].cost * entry.q * RULES.sellRefund);
}

/** What buying shop slot `i` would do, for UI labels and bots. */
export function previewBuy(run, i) {
  const id = run.shop[i];
  if (!id) return null;
  return previewItem(run, id);
}

/** What getting item `id` would do: learn, equip, upgrade or replace. */
export function previewItem(run, id) {
  const item = ITEMS[id];
  if (item.kind === 'perk') {
    return { item, action: run.perks.length >= RULES.maxPerks ? 'perks-full' : 'learn', cost: item.cost };
  }
  if (item.kind === 'relic') {
    return { item, action: run.relics.length >= RULES.maxRelics ? 'relics-full' : 'take', cost: item.cost };
  }
  const cur = run.loadout[item.slot];
  if (cur && cur.id === id) return { item, action: 'upgrade', toQ: cur.q + 1, cost: item.cost };
  if (cur) return { item, action: 'replace', replaces: cur, refund: refundFor(cur), cost: item.cost };
  return { item, action: 'equip', cost: item.cost };
}

export function buy(run, i) {
  const p = previewBuy(run, i);
  if (!p) return { ok: false, error: 'Nothing there.' };
  if (run.gold < p.cost) return { ok: false, error: 'Not enough gold.' };
  const refusal = refuse(p);
  if (refusal) return refusal;
  // A logged run (the player's) can take the purchase back: undoBuy.
  const snap = Array.isArray(run.log) ? buySnapshot(run) : null;
  acquire(run, p);
  run.gold -= p.cost;
  run.shop[i] = null;
  note(run, 'buy', i);
  if (snap) (run.undo ??= []).push({ id: p.item.id, ...snap });
  return { ok: true };
}

/** The purchase undoBuy would take back, {id, gold, ...}, or null. */
export function lastBuy(run) {
  return run.undo?.length ? run.undo[run.undo.length - 1] : null;
}

/**
 * Takes the last purchase back, for its full price: the run as it was
 * before it (what it replaced, its offer in the shop, a masterwork's
 * discovery undone). Only purchases since the last other action (bar
 * tactics): a reroll, a sale, a fight and so on settle them.
 */
export function undoBuy(run) {
  const u = run.undo?.pop();
  if (!u) return { ok: false, error: 'Nothing to undo.' };
  if (!run.undo.length) delete run.undo;
  Object.assign(run, structuredClone({
    gold: u.gold,
    loadout: u.loadout,
    perks: u.perks,
    relics: u.relics,
    shop: u.shop,
    discovered: u.discovered,
    discoveries: u.discoveries,
  }));
  note(run, 'undoBuy');
  return { ok: true, id: u.id };
}

/** Why a previewed item can't be had, or null. */
function refuse(p) {
  if (p.action === 'perks-full') return { ok: false, error: `Training slots full (${RULES.maxPerks}). Sell one first.` };
  if (p.action === 'relics-full') return { ok: false, error: `Relic slots full (${RULES.maxRelics}). Sell one first.` };
  return null;
}

/** Puts a previewed item in the run (refunding what it replaces); the caller charges for it. */
function acquire(run, p) {
  const { item } = p;
  switch (p.action) {
    case 'learn':
      run.perks.push(item.id);
      break;
    case 'take':
      run.relics.push(item.id);
      break;
    case 'upgrade':
      run.loadout[item.slot].q = Math.min(MAX_QUALITY, p.toQ);
      if (run.loadout[item.slot].q === MAX_QUALITY) masterwork(run, item.id);
      break;
    case 'replace':
      run.gold += p.refund;
      run.loadout[item.slot] = { id: item.id, q: mutatorRules(run).quality };
      break;
    case 'equip':
      run.loadout[item.slot] = { id: item.id, q: mutatorRules(run).quality };
      break;
  }
}

export function sellSlot(run, slot) {
  const cur = run.loadout[slot];
  if (!cur) return { ok: false, error: 'Empty slot.' };
  run.gold += refundFor(cur);
  run.loadout[slot] = null;
  note(run, 'sellSlot', slot);
  return { ok: true };
}

/**
 * A ★★★ masterwork, after Battlegrounds' triples: discover one of a few
 * relics, free. Only gear of masterworkMinTier or above earns one: free
 * gear (tried first) or relics from cheap tier-1 triples favored small
 * pools, which triple fastest.
 */
function masterwork(run, fromId) {
  if (ITEMS[fromId].tier < RULES.masterworkMinTier) return;
  discover(run, 'masterwork', fromId);
}

/** A loot champion beaten: discover one of a few relics. from: the champion's id, or null (a rival bot). */
export function championReward(run, from) {
  discover(run, 'champion', from);
}

/** Queues a choice of discoverChoices relics the run doesn't hold. */
function discover(run, reason, from) {
  const rng = createRng(`${run.seed}:discover:${run.discovered}`);
  run.discovered++;
  let pool = RELIC_IDS.filter((id) => stillUseful(run, ITEMS[id]));
  const options = [];
  while (options.length < RULES.discoverChoices && pool.length) {
    const id = rng.pick(pool);
    options.push(id);
    pool = pool.filter((x) => x !== id);
  }
  if (options.length) run.discoveries.push({ reason, from, options });
}

/**
 * The run's champions, drawn from its seed: one for each loot round, then
 * the final one. Never a champion of your own warrior; in an era draft,
 * only champions of its warriors.
 */
export function championsForRun(run) {
  const rng = createRng(`${run.seed}:champions`);
  const era = eraWarriors(run);
  let pool = CHAMPION_IDS.filter((id) => CHAMPIONS[id].warriorId !== run.warriorId && (!era || era.includes(CHAMPIONS[id].warriorId)));
  const picks = [];
  for (let i = 0; i <= CHAMPION_RULES.lootRounds.length; i++) {
    const id = rng.pick(pool);
    picks.push(id);
    pool = pool.filter((x) => x !== id);
  }
  return { loot: picks.slice(0, -1), final: picks.at(-1) };
}

/** This round's champion, or null: { id, kind: 'loot' | 'final' }. The final comes once you have winsToFinish wins. */
export function championRound(run) {
  if (run.status !== 'shopping') return null;
  const c = championsForRun(run);
  if (run.wins >= RULES.winsToFinish) return { id: c.final, kind: 'final' };
  const i = CHAMPION_RULES.lootRounds.indexOf(run.round);
  return i >= 0 ? { id: c.loot[i], kind: 'loot' } : null;
}

/**
 * Spoils of war: spoilsChoices pieces of the beaten opponent's gear (any
 * culture's) on offer at spoilsPrice, as a discovery with prices. Pieces
 * you already carry are left out.
 */
function spoils(run, beaten) {
  const rng = createRng(`${run.seed}:spoils:${run.round}`);
  let pool = GEAR_SLOTS.map((slot) => beaten?.loadout?.[slot]?.id).filter((id) => id && ITEMS[id] && run.loadout[ITEMS[id].slot]?.id !== id);
  const options = [];
  while (options.length < RULES.spoilsChoices && pool.length) {
    const id = rng.pick(pool);
    options.push(id);
    pool = pool.filter((x) => x !== id);
  }
  if (options.length) {
    run.discoveries.push({ reason: 'spoils', from: beaten.warriorId, options, costs: options.map((id) => spoilsCost(id)) });
  }
}

/** What a piece of spoils costs. */
export function spoilsCost(id) {
  return Math.ceil(ITEMS[id].cost * RULES.spoilsPrice);
}

// ── Gifts between Duo partners (data/duo.js gift) ──

/**
 * Whether the run may send its partner a gift now, or why not: a Duo
 * run, shopping, none sent this round; in a Duo lobby, a player partner.
 */
export function giftRefusal(run) {
  if (!run.duo) return 'Only partners send gifts.';
  if (run.status !== 'shopping') return 'The run is over.';
  const lobby = run.duo.lobby;
  if (lobby) {
    const mate = lobby.teams.find((t) => t.includes(lobby.seat))?.find((s) => s !== lobby.seat);
    if (!mate || !lobby.names?.[mate]) return 'Your partner is a bot: gifts go to players.';
  }
  if (run.gifts?.[run.round]) return 'One gift a round: you’ve sent this round’s.';
  return null;
}

/** Sends your partner gold: it reaches them at their next shop. */
export function giftGold(run, n) {
  const why = giftRefusal(run);
  if (why) return { ok: false, error: why };
  if (!Number.isInteger(n) || n < 1 || n > DUO_RULES.gift.maxGold) return { ok: false, error: `From 1 to ${DUO_RULES.gift.maxGold} gold.` };
  if (n > run.gold) return { ok: false, error: 'Not enough gold.' };
  run.gold -= n;
  run.gifts = { ...(run.gifts ?? {}), [run.round]: { gold: n } };
  note(run, 'giftGold', n);
  return { ok: true };
}

/** Sends your partner the gear in a slot, stars and all: it leaves your loadout now. */
export function giftSlot(run, slot) {
  const why = giftRefusal(run);
  if (why) return { ok: false, error: why };
  const cur = GEAR_SLOTS.includes(slot) ? run.loadout[slot] : null;
  if (!cur) return { ok: false, error: 'Empty slot.' };
  run.loadout[slot] = null;
  run.gifts = { ...(run.gifts ?? {}), [run.round]: { item: { id: cur.id, q: cur.q ?? 1 } } };
  note(run, 'giftSlot', slot);
  return { ok: true };
}

/** Whether g is a gift as giftGold or giftSlot leave it. */
export function validGift(g) {
  if (!g || typeof g !== 'object') return false;
  if ('gold' in g) return Number.isInteger(g.gold) && g.gold >= 1 && g.gold <= DUO_RULES.gift.maxGold;
  const it = g.item;
  return !!it && typeof it.id === 'string' && Object.hasOwn(ITEMS, it.id) && GEAR_SLOTS.includes(ITEMS[it.id].slot) &&
    Number.isInteger(it.q) && it.q >= 1 && it.q <= MAX_QUALITY;
}

/**
 * A partner's gift arrives (at the shop after the round it was sent):
 * gold at once; gear as a free choice to take or leave, keeping its stars
 * (a bot's draft, `take`, equips it at once, refunding what it replaces).
 * from: the partner's warrior.
 */
export function receiveGift(run, g, from = null, take = false) {
  if (!validGift(g)) return;
  if ('gold' in g) {
    run.gold += g.gold;
    return;
  }
  if (take) {
    const cur = run.loadout[ITEMS[g.item.id].slot];
    if (cur) run.gold += refundFor(cur);
    run.loadout[ITEMS[g.item.id].slot] = { id: g.item.id, q: g.item.q };
    return;
  }
  run.discoveries.push({ reason: 'gift', from, options: [g.item.id], qs: [g.item.q] });
}

/** Takes option `i` of the oldest pending discovery: free, or at its price (spoils). */
export function pickDiscovery(run, i) {
  const d = run.discoveries[0];
  if (!d) return { ok: false, error: 'Nothing to choose.' };
  const id = d.options[i];
  if (!id) return { ok: false, error: 'Nothing there.' };
  const cost = d.costs?.[i] ?? 0;
  if (run.gold < cost) return { ok: false, error: 'Not enough gold.' };
  const p = previewItem(run, id);
  const refusal = refuse(p);
  if (refusal) return refusal;
  if (p.action === 'upgrade' && run.loadout[p.item.slot].q >= MAX_QUALITY) return { ok: false, error: 'It can’t be improved further.' };
  run.discoveries.shift();
  run.gold -= cost;
  acquire(run, p);
  // A partner's gift keeps its stars (an upgrade still adds one).
  if (d.qs && (p.action === 'equip' || p.action === 'replace')) run.loadout[p.item.slot].q = d.qs[i];
  note(run, 'pickDiscovery', i);
  return { ok: true };
}

/** Lets the oldest pending discovery go. */
export function skipDiscovery(run) {
  if (!run.discoveries.length) return { ok: false, error: 'Nothing to choose.' };
  run.discoveries.shift();
  note(run, 'skipDiscovery');
  return { ok: true };
}

export function sellRelic(run, relicId) {
  const idx = run.relics.indexOf(relicId);
  if (idx < 0) return { ok: false, error: 'Not held.' };
  run.relics.splice(idx, 1);
  run.gold += Math.floor(ITEMS[relicId].cost * RULES.sellRefund);
  note(run, 'sellRelic', relicId);
  return { ok: true };
}

export function sellPerk(run, perkId) {
  const idx = run.perks.indexOf(perkId);
  if (idx < 0) return { ok: false, error: 'Not learned.' };
  run.perks.splice(idx, 1);
  run.gold += Math.floor(ITEMS[perkId].cost * RULES.sellRefund);
  note(run, 'sellPerk', perkId);
  return { ok: true };
}

/** What the next reroll costs: free while the quartermaster's rerolls last. */
export function rerollCost(run) {
  return run.rerolls < relicEcon(run).freeRerolls ? 0 : RULES.rerollCost + heroicRules(run).rerollCost;
}

export function reroll(run) {
  const cost = rerollCost(run);
  if (run.gold < cost) return { ok: false, error: 'Not enough gold.' };
  run.gold -= cost;
  run.rerolls++;
  run.frozen = false;
  rollShop(run);
  note(run, 'reroll');
  return { ok: true };
}

/**
 * Holds a war council this round: pays councilCost once. The fights it
 * shows are the client's (they change nothing), so only the gold is the
 * run's; run.council keeps the round it was paid for.
 */
export function council(run) {
  if (run.council === run.round) return { ok: false, error: 'Already held this round.' };
  if (run.gold < RULES.councilCost) return { ok: false, error: 'Not enough gold.' };
  run.gold -= RULES.councilCost;
  run.council = run.round;
  note(run, 'council');
  return { ok: true };
}

/** Buys a level of drill (DRILL): it stays with the warrior for the rest of the run. */
export function drill(run) {
  if (run.drill >= DRILL.maxLevel) return { ok: false, error: 'Fully drilled.' };
  if (run.gold < DRILL.cost) return { ok: false, error: 'Not enough gold.' };
  run.gold -= DRILL.cost;
  run.drill++;
  note(run, 'drill');
  return { ok: true };
}

export function setTactic(run, key, value) {
  if (!TACTIC_OPTIONS[key]?.some((o) => o.id === value)) return { ok: false, error: 'Unknown tactic.' };
  run.tactics[key] = value;
  note(run, 'setTactic', key, value);
  return { ok: true };
}

/**
 * The tactics switch (TACTIC_SWITCHES). key 'when' picks its condition, or
 * null to remove it; a tactic key ('range', 'target', 'tempo') sets what it
 * switches to, or null to leave that tactic as it is.
 */
export function setSwitch(run, key, value) {
  const res = changeSwitch(run, key, value);
  if (res.ok) note(run, 'setSwitch', key, value);
  return res;
}

function changeSwitch(run, key, value) {
  if (key === 'when') {
    if (value === null) {
      delete run.tactics.switch;
      return { ok: true };
    }
    if (!TACTIC_SWITCHES.some((c) => c.id === value)) return { ok: false, error: 'Unknown condition.' };
    run.tactics.switch = { when: value, then: run.tactics.switch?.then ?? {} };
    return { ok: true };
  }
  if (!TACTIC_OPTIONS[key]) return { ok: false, error: 'Unknown tactic.' };
  if (!run.tactics.switch) return { ok: false, error: 'Choose when to switch first.' };
  if (value === null) delete run.tactics.switch.then[key];
  else if (!TACTIC_OPTIONS[key].some((o) => o.id === value)) return { ok: false, error: 'Unknown tactic.' };
  else run.tactics.switch.then[key] = value;
  return { ok: true };
}

/**
 * Issues a battle order for the next fight (null withdraws it). It's paid
 * now; changing or withdrawing it refunds the old one, as it isn't spent
 * until the fight.
 */
export function setOrder(run, id) {
  if (run.status !== 'shopping') return { ok: false, error: 'The run is over.' };
  const next = id == null ? null : ORDERS[id];
  if (id != null && !next) return { ok: false, error: 'Unknown order.' };
  if ((id ?? null) === run.order) return { ok: true };
  const refund = run.order ? ORDERS[run.order].cost : 0;
  if (next?.needs === 'ranged' && !run.loadout.ranged) return { ok: false, error: 'It needs a ranged weapon.' };
  if (next && run.gold + refund < next.cost) return { ok: false, error: 'Not enough gold.' };
  run.gold += refund - (next?.cost ?? 0);
  run.order = next ? next.id : null;
  note(run, 'setOrder', run.order);
  return { ok: true };
}

/** Whether the run carries what a supply needs (SUPPLIES `needs`). */
export function supplyFits(run, supply) {
  if (supply.needs === 'ranged') return !!run.loadout.ranged;
  if (supply.needs === 'shield') return !!run.loadout.shield;
  if (supply.needs === 'armor') return GEAR_SLOTS.some((slot) => run.loadout[slot] && ITEMS[run.loadout[slot].id].kind === 'armor');
  return true;
}

/** Packs a battle supply (data/supplies.js) for the next fight. */
export function buySupply(run, id) {
  if (run.status !== 'shopping') return { ok: false, error: 'The run is over.' };
  const s = SUPPLIES[id];
  if (!s) return { ok: false, error: 'Unknown supply.' };
  const held = run.supplies ?? [];
  if (held.includes(id)) return { ok: false, error: 'Already packed.' };
  if (held.length >= SUPPLY_RULES.max) return { ok: false, error: `You can carry ${SUPPLY_RULES.max} supplies into a fight.` };
  if (!supplyFits(run, s)) return { ok: false, error: { ranged: 'It needs a ranged weapon.', shield: 'It needs a shield.', armor: 'It needs armor.' }[s.needs] };
  if (s.arena && arenaForRun(run) !== s.arena) return { ok: false, error: `Only for a fight in ${ARENAS[s.arena].name.toLowerCase()}.` };
  if (run.gold < s.cost) return { ok: false, error: 'Not enough gold.' };
  run.gold -= s.cost;
  run.supplies = [...held, id];
  note(run, 'buySupply', id);
  return { ok: true };
}

/** Unpacks a supply before the fight, for its full price back. */
export function dropSupply(run, id) {
  const held = run.supplies ?? [];
  if (!held.includes(id)) return { ok: false, error: 'Not packed.' };
  run.gold += SUPPLIES[id].cost;
  run.supplies = held.filter((x) => x !== id);
  if (!run.supplies.length) delete run.supplies;
  note(run, 'dropSupply', id);
  return { ok: true };
}

/**
 * A battle cry (BATTLE_CRIES) in the next fight, called on its tick t. The
 * fight screen calls it during playback and plays the fight on with it;
 * the fight spends it. Once a fight.
 */
export function battleCry(run, t, kind) {
  if (run.status !== 'shopping') return { ok: false, error: 'The run is over.' };
  if (!Object.hasOwn(BATTLE_CRIES, kind)) return { ok: false, error: 'Unknown battle cry.' };
  if (!Number.isInteger(t) || t < 1 || t > RULES.maxCryTick) return { ok: false, error: 'Not a tick of the fight.' };
  if (run.cry) return { ok: false, error: 'One battle cry a fight.' };
  run.cry = { t, kind };
  note(run, 'battleCry', t, kind);
  return { ok: true };
}

export function toBuild(run) {
  const build = {
    warriorId: run.warriorId,
    loadout: structuredClone(run.loadout),
    perks: [...run.perks],
    relics: [...run.relics],
    tactics: structuredClone(run.tactics),
  };
  if (run.order) build.order = run.order;
  if (run.supplies?.length) build.supplies = [...run.supplies];
  if (run.drill) build.drill = run.drill;
  if (run.cry) build.cry = { ...run.cry };
  const loc = carriedWound(run);
  if (loc) build.wounds = { [loc]: EVENTS.wound.level };
  return build;
}

/** Where the run's warrior carries an untreated lingering wound into the next fight, or null. */
export function carriedWound(run) {
  return run.event?.id === 'wound' && !run.event.taken ? run.event.location : null;
}

/** What each event could offer the run now, in a fixed order; empty = it can't come up. */
function eventOptions(run) {
  // Champion rounds leave no spoils and no wound.
  const prev = run.history.at(-1);
  const last = prev && !prev.champion ? prev.outcome : null;
  const tier = run.market;
  const culture = itemsForCulture(WARRIORS[run.warriorId].culture);
  const opts = {
    // Gear slots holding something that can still improve.
    smith: GEAR_SLOTS.filter((s) => run.loadout[s] && run.loadout[s].q < MAX_QUALITY),
    // Techniques of your culture the market could offer, if a training slot is free.
    veteran:
      run.perks.length < RULES.maxPerks
        ? culture.filter((it) => it.kind === 'perk' && it.tier <= tier && !run.perks.includes(it.id)).map((it) => it.id)
        : [],
    // Gear from the tier the market hasn't unlocked yet.
    caravan: culture
      .filter((it) => it.kind !== 'perk' && it.tier === tier + 1 && stillUseful(run, it) && !mutatorRules(run).noSlots.includes(it.slot))
      .map((it) => it.id),
    spoils: ['purse'],
    wound: ['arms', 'legs'],
  };
  for (const id of EVENT_IDS) if (EVENTS[id].after && EVENTS[id].after !== last) opts[id] = [];
  return opts;
}

/** Shop price of an event's item, after its discount. */
const offerCost = (event, itemId) => Math.max(1, Math.ceil(ITEMS[itemId].cost * (event.discount ?? 1)));

/**
 * Draws the round's event, if any, from (run seed, round). Gifts apply at
 * once; offers wait in `run.event` until taken or the round ends.
 */
export function rollEvent(run) {
  delete run.event;
  const rng = createRng(`${run.seed}:event:${run.round}`);
  if (!rng.chance(EVENT_RULES.chance)) return;
  const opts = eventOptions(run);
  const open = EVENT_IDS.filter((id) => opts[id].length).map((id) => [id, EVENTS[id].weight]);
  if (!open.length) return;
  const id = rng.weighted(open);
  const pick = rng.pick(opts[id]);
  const ev = EVENTS[id];
  switch (id) {
    case 'smith': {
      const cur = run.loadout[pick];
      run.event = { id, slot: pick, item: cur.id, cost: offerCost(ev, cur.id) };
      break;
    }
    case 'veteran':
      run.event = { id, item: pick, cost: offerCost(ev, pick) };
      break;
    case 'caravan':
      run.event = { id, item: pick, cost: offerCost(ev, pick) };
      break;
    case 'spoils':
      run.gold += ev.gold;
      run.event = { id, gold: ev.gold, taken: true };
      break;
    case 'wound':
      run.event = { id, location: pick, cost: ev.cost };
      break;
  }
}

/** Takes the round's offer: pays for it and gets it (an upgrade, a technique, gear, a surgeon). */
export function takeEvent(run) {
  const ev = run.event;
  if (!ev || ev.taken || EVENTS[ev.id].kind !== 'offer') return { ok: false, error: 'Nothing on offer.' };
  if (run.gold < ev.cost) return { ok: false, error: 'Not enough gold.' };
  switch (ev.id) {
    case 'smith': {
      const cur = run.loadout[ev.slot];
      if (!cur || cur.id !== ev.item) return { ok: false, error: `The smith came for your ${ITEMS[ev.item].name}.` };
      if (cur.q >= MAX_QUALITY) return { ok: false, error: 'It can’t be improved further.' };
      cur.q++;
      if (cur.q === MAX_QUALITY) masterwork(run, cur.id);
      break;
    }
    case 'veteran':
    case 'caravan': {
      const p = previewItem(run, ev.item);
      if (p.action === 'perks-full') return { ok: false, error: `Training slots full (${RULES.maxPerks}). Sell one first.` };
      if (p.action === 'upgrade' && run.loadout[p.item.slot].q >= MAX_QUALITY) return { ok: false, error: 'It can’t be improved further.' };
      if (p.item.kind === 'perk' && run.perks.includes(ev.item)) return { ok: false, error: 'Already learned.' };
      acquire(run, p);
      break;
    }
    // wound: the surgeon treats it, so it stays out of the next fight.
  }
  run.gold -= ev.cost;
  ev.taken = true;
  note(run, 'takeEvent');
  return { ok: true };
}

/** @param {object} [run] its relics can raise the cap */
export function interestFor(gold, run = null) {
  return Math.min(interestMax(run), Math.floor(gold / RULES.interestPer));
}

export function interestMax(run = null) {
  if (run && mutatorRules(run).noInterest) return 0;
  return Math.max(0, RULES.interestMax + (run ? relicEcon(run).interestMax + heroicRules(run).interestMax : 0));
}

/** @param {number} [plunder] gold the last fight's win paid (plunder rights) */
export function nextRound(run, plunder = 0) {
  const interest = interestFor(run.gold, run);
  const streak = streakBonus(run.streak);
  const base = RULES.goldPerRound + heroicRules(run).goldPerRound;
  run.lastIncome = { base, interest, streak, plunder };
  run.round++;
  run.gold += base + interest + streak + plunder;
  run.rerolls = 0;
  run.order = null;
  delete run.supplies;
  const keep = run.frozen ? frozenOffers(run) : [];
  run.frozen = false;
  rollShop(run, keep);
  rollEvent(run);
}

/** @param {'win'|'loss'|'draw'} outcome */
/**
 * Records a round's fight. beaten: the opponent's build, for the spoils of
 * war (playRound passes it; without it there are none).
 */
export function recordResult(run, outcome, summary = {}, beaten = null) {
  note(run, 'fight', outcome);
  const champ = championRound(run);
  run.history.push({
    round: run.round,
    outcome,
    // What the lobby saw you fight with: rival bots read it (bot.js styleOf).
    style: run.loadout.ranged ? 'ranged' : 'melee',
    ...(champ ? { champion: champ.id } : {}),
    ...(run.order ? { order: run.order } : {}),
    ...(run.supplies?.length ? { supplies: [...run.supplies] } : {}),
    ...summary,
  });
  // The fight spent the battle order, the supplies and the battle cry.
  run.order = null;
  delete run.supplies;
  delete run.cry;
  if (champ?.kind === 'final') {
    // The run is complete either way; the final decides the crown.
    run.crowned = outcome === 'win';
    run.status = 'won';
    return;
  }
  if (champ) {
    // A loot round: a win earns a relic, and nothing else changes.
    if (outcome === 'win') championReward(run, champ.id);
  } else {
    run.streak = nextStreak(run.streak, outcome);
    if (outcome === 'win') {
      run.wins++;
      if (beaten && run.wins % RULES.spoilsEvery === 0) spoils(run, beaten);
    } else if (outcome === 'loss') {
      run.losses++;
      // Spared by the crowd (the munus, data/customs.js): the life is kept.
      if (summary.method !== 'missio') run.lives--;
    } else run.draws++;
  }

  if (run.lives <= 0) run.status = 'lost';
  else {
    run.status = 'shopping';
    nextRound(run, outcome === 'win' ? relicEcon(run).winGold : 0);
  }
}
