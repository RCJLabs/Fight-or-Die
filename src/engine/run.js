/**
 * Auto-battler run: shop → fight → repeat until enough wins or out of lives.
 *
 * The run object is plain JSON (safe to save to localStorage or send to a
 * server). Functions here mutate it in place and return { ok, error }.
 * Shop rolls are seeded from (run seed, round, reroll count), and a round's
 * event from (run seed, round), so there's no RNG state to serialize.
 */
import { GEAR_SLOTS, MAX_QUALITY } from '../data/constants.js';
import { EVENTS, EVENT_IDS, EVENT_RULES } from '../data/events.js';
import { ITEMS, itemsForCulture } from '../data/items/index.js';
import { DEFAULT_TACTICS, TACTIC_OPTIONS, TACTIC_SWITCHES } from '../data/tactics.js';
import { WARRIORS } from '../data/warriors.js';
import { kitToLoadout } from './builds.js';
import { createRng } from './rng.js';

export const RULES = {
  startGold: 10,
  goldPerRound: 8,
  rerollCost: 1,
  /** +1 gold per this much banked at the end of a round… */
  interestPer: 5,
  /** …up to this much. Creates a spend-now vs. save-for-later choice. */
  interestMax: 3,
  shopSize: 5,
  winsToFinish: 10,
  lives: 5,
  maxPerks: 3,
  sellRefund: 0.5,
  /** [fromRound, highest tier offered] */
  tierUnlocks: [
    [1, 1],
    [3, 2],
    [5, 3],
  ],
  /** Shop weight for items of the newest unlocked tier, so upgrades actually show up. */
  newestTierWeight: 1.4,
};

export function maxTier(round) {
  let tier = 1;
  for (const [from, t] of RULES.tierUnlocks) if (round >= from) tier = t;
  return tier;
}

/**
 * @param {object} [lobby] from lobby.js lobbyOf(draft): the run's rivals.
 *   Runs without one (bots, tests, saves from before the draft) meet a
 *   random bot each round.
 */
export function createRun(warriorId, seed = Date.now(), lobby = null) {
  const w = WARRIORS[warriorId];
  if (!w) throw new Error(`Unknown warrior: ${warriorId}`);
  const run = {
    version: 1,
    warriorId,
    seed: String(seed),
    round: 1,
    wins: 0,
    losses: 0,
    draws: 0,
    lives: RULES.lives,
    gold: RULES.startGold,
    rerolls: 0,
    loadout: kitToLoadout(w.startingKit),
    perks: [],
    tactics: { ...DEFAULT_TACTICS },
    shop: [],
    history: [],
    status: 'shopping', // 'shopping' | 'won' | 'lost'
  };
  if (lobby) run.lobby = structuredClone(lobby);
  rollShop(run);
  return run;
}

/** Can this item still do anything for the run? (Not a maxed duplicate or an owned perk.) */
function stillUseful(run, item) {
  if (item.kind === 'perk') return !run.perks.includes(item.id);
  const cur = run.loadout[item.slot];
  return !(cur && cur.id === item.id && cur.q >= MAX_QUALITY);
}

export function rollShop(run) {
  const rng = createRng(`${run.seed}:shop:${run.round}:${run.rerolls}`);
  const tier = maxTier(run.round);
  const entries = itemsForCulture(WARRIORS[run.warriorId].culture)
    .filter((it) => it.tier <= tier && stillUseful(run, it))
    .map((it) => [it.id, it.tier === tier ? RULES.newestTierWeight : 1]);
  const shop = [];
  while (shop.length < RULES.shopSize && entries.length) {
    const id = rng.weighted(entries);
    shop.push(id);
    entries.splice(
      entries.findIndex((e) => e[0] === id),
      1,
    );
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
  const cur = run.loadout[item.slot];
  if (cur && cur.id === id) return { item, action: 'upgrade', toQ: cur.q + 1, cost: item.cost };
  if (cur) return { item, action: 'replace', replaces: cur, refund: refundFor(cur), cost: item.cost };
  return { item, action: 'equip', cost: item.cost };
}

export function buy(run, i) {
  const p = previewBuy(run, i);
  if (!p) return { ok: false, error: 'Nothing there.' };
  if (run.gold < p.cost) return { ok: false, error: 'Not enough gold.' };
  if (p.action === 'perks-full') return { ok: false, error: `Training slots full (${RULES.maxPerks}). Sell one first.` };
  acquire(run, p);
  run.gold -= p.cost;
  run.shop[i] = null;
  return { ok: true };
}

/** Puts a previewed item in the run (refunding what it replaces); the caller charges for it. */
function acquire(run, p) {
  const { item } = p;
  switch (p.action) {
    case 'learn':
      run.perks.push(item.id);
      break;
    case 'upgrade':
      run.loadout[item.slot].q = Math.min(MAX_QUALITY, p.toQ);
      break;
    case 'replace':
      run.gold += p.refund;
      run.loadout[item.slot] = { id: item.id, q: 1 };
      break;
    case 'equip':
      run.loadout[item.slot] = { id: item.id, q: 1 };
      break;
  }
}

export function sellSlot(run, slot) {
  const cur = run.loadout[slot];
  if (!cur) return { ok: false, error: 'Empty slot.' };
  run.gold += refundFor(cur);
  run.loadout[slot] = null;
  return { ok: true };
}

export function sellPerk(run, perkId) {
  const idx = run.perks.indexOf(perkId);
  if (idx < 0) return { ok: false, error: 'Not learned.' };
  run.perks.splice(idx, 1);
  run.gold += Math.floor(ITEMS[perkId].cost * RULES.sellRefund);
  return { ok: true };
}

export function reroll(run) {
  if (run.gold < RULES.rerollCost) return { ok: false, error: 'Not enough gold.' };
  run.gold -= RULES.rerollCost;
  run.rerolls++;
  rollShop(run);
  return { ok: true };
}

export function setTactic(run, key, value) {
  if (!TACTIC_OPTIONS[key]?.some((o) => o.id === value)) return { ok: false, error: 'Unknown tactic.' };
  run.tactics[key] = value;
  return { ok: true };
}

/**
 * The tactics switch (TACTIC_SWITCHES). key 'when' picks its condition, or
 * null to remove it; a tactic key ('range', 'target', 'tempo') sets what it
 * switches to, or null to leave that tactic as it is.
 */
export function setSwitch(run, key, value) {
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

export function toBuild(run) {
  const build = {
    warriorId: run.warriorId,
    loadout: structuredClone(run.loadout),
    perks: [...run.perks],
    tactics: structuredClone(run.tactics),
  };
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
  const last = run.history.at(-1)?.outcome ?? null;
  const tier = maxTier(run.round);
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
    caravan: culture.filter((it) => it.kind !== 'perk' && it.tier === tier + 1 && stillUseful(run, it)).map((it) => it.id),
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
  return { ok: true };
}

export function interestFor(gold) {
  return Math.min(RULES.interestMax, Math.floor(gold / RULES.interestPer));
}

export function nextRound(run) {
  const interest = interestFor(run.gold);
  run.lastIncome = { base: RULES.goldPerRound, interest };
  run.round++;
  run.gold += RULES.goldPerRound + interest;
  run.rerolls = 0;
  rollShop(run);
  rollEvent(run);
}

/** @param {'win'|'loss'|'draw'} outcome */
export function recordResult(run, outcome, summary = {}) {
  run.history.push({ round: run.round, outcome, ...summary });
  if (outcome === 'win') run.wins++;
  else if (outcome === 'loss') {
    run.losses++;
    run.lives--;
  } else run.draws++;

  if (run.wins >= RULES.winsToFinish) run.status = 'won';
  else if (run.lives <= 0) run.status = 'lost';
  else {
    run.status = 'shopping';
    nextRound(run);
  }
}
