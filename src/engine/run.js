/**
 * Auto-battler run: shop → fight → repeat until enough wins or out of lives.
 *
 * The run object is plain JSON (safe to save to localStorage or send to a
 * server). Functions here mutate it in place and return { ok, error }.
 * Shop rolls are seeded from (run seed, round, reroll count), so there's
 * no RNG state to serialize.
 */
import { MAX_QUALITY } from '../data/constants.js';
import { ITEMS, itemsForCulture } from '../data/items/index.js';
import { DEFAULT_TACTICS, TACTIC_OPTIONS } from '../data/tactics.js';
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
  const { item } = p;
  switch (p.action) {
    case 'perks-full':
      return { ok: false, error: `Training slots full (${RULES.maxPerks}). Sell one first.` };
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
  run.gold -= p.cost;
  run.shop[i] = null;
  return { ok: true };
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

export function toBuild(run) {
  return {
    warriorId: run.warriorId,
    loadout: structuredClone(run.loadout),
    perks: [...run.perks],
    tactics: { ...run.tactics },
  };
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
