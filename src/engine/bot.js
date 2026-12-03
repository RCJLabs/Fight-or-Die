/**
 * Bot drafters. They shop through the same run rules as the player.
 *
 * Phase 1 uses these as opponents. Later they seed the pool of opponent
 * snapshots before there are enough real players.
 */
import { ITEMS } from '../data/items/index.js';
import { TACTIC_OPTIONS } from '../data/tactics.js';
import { WARRIOR_IDS } from '../data/warriors.js';
import { rivalFor } from './lobby.js';
import { createRng } from './rng.js';
import * as Run from './run.js';

export function randomTactics(rng) {
  return {
    range: rng.pick(TACTIC_OPTIONS.range).id,
    target: rng.pick(TACTIC_OPTIONS.target).id,
    tempo: rng.pick(TACTIC_OPTIONS.tempo).id,
  };
}

/** How much a bot wants shop slot `i`. Above 1 = worth buying. */
function valueOf(run, i, rng, personality) {
  const p = Run.previewBuy(run, i);
  if (!p || p.cost > run.gold || p.action === 'perks-full' || p.action === 'relics-full') return 0;
  if (personality === 'random') return rng.next() * 3;
  return worth(run, p, rng);
}

/** A greedy bot's value for getting a previewed item (see valueOf). */
function worth(run, p, rng) {
  const { item } = p;
  switch (p.action) {
    case 'learn':
      return 2 + rng.next();
    case 'take':
      return relicWorth(run, item) + rng.next();
    case 'equip':
      // Shields are dead weight if every weapon is two-handed.
      if (item.kind === 'shield' && !Object.values(run.loadout).some((e) => e && ITEMS[e.id].hands === 1 && ITEMS[e.id].slot !== 'dagger'))
        return 0.5 * rng.next();
      return 3 + item.tier * 0.3 + rng.next();
    case 'upgrade':
      return 1.4 + rng.next() * 0.6;
    case 'replace': {
      const cur = ITEMS[p.replaces.id];
      const delta = item.cost - cur.cost * p.replaces.q * 0.8;
      return delta > 0 ? 1 + delta * 0.4 + rng.next() * 0.5 : 0.3 * rng.next();
    }
    default:
      return 0;
  }
}

/**
 * Bots shop one round at a time, so a relic that pays over many fights
 * (econ) is worth little to them, and missiles only to a build with a
 * missile weapon.
 */
function relicWorth(run, item) {
  if (item.econ) return 1.2;
  if (item.mods?.ammo && !run.loadout.ranged) return 0.5;
  return 2.5;
}

/** Should the bot take the round's event offer? Greedy bots take the good deals; random ones flip a coin. */
function wantsEvent(run, rng, personality) {
  const ev = run.event;
  if (!ev || ev.taken || ev.cost > run.gold) return false;
  if (personality === 'random') return rng.chance(0.5);
  if (ev.id !== 'caravan') return true;
  const p = Run.previewItem(run, ev.item);
  if (p.action !== 'replace') return true;
  return p.item.cost > ITEMS[p.replaces.id].cost * p.replaces.q * 0.8;
}

/**
 * The price at which greedy bots buy the next market tier: the old unlock
 * pace for tiers 2 and 3 (rounds 3 and 5). They also buy it when nothing
 * in the shop is worth their gold, since a new tier restocks the market.
 */
const MARKET_MARK = { 2: 3, 3: 6, 4: 5 };

/**
 * Takes the best of each pending discovery (a masterwork's free offers).
 * Greedy bots score the options like shop items; random ones pick any.
 */
function resolveDiscoveries(run, rng, personality) {
  for (let guard = 0; guard < 10 && run.discoveries.length; guard++) {
    const { options } = run.discoveries[0];
    const ok = options.map((id, i) => [i, Run.previewItem(run, id)]).filter(([, p]) => p.action !== 'perks-full' && p.action !== 'relics-full');
    if (!ok.length) {
      Run.skipDiscovery(run);
      continue;
    }
    let best = ok[0][0];
    if (personality === 'random') best = rng.pick(ok)[0];
    else {
      let bestV = -1;
      for (const [i, p] of ok) {
        const v = worth(run, p, rng);
        if (v > bestV) {
          best = i;
          bestV = v;
        }
      }
    }
    if (!Run.pickDiscovery(run, best).ok) Run.skipDiscovery(run);
  }
}

function wantsMarket(run, rng, personality) {
  const price = Run.marketPrice(run);
  if (price == null || price > run.gold) return false;
  if (personality === 'random') return rng.chance(0.3);
  return price <= MARKET_MARK[run.market + 1];
}

function shopRound(run, rng, personality) {
  if (wantsMarket(run, rng, personality)) Run.upgradeMarket(run);
  if (wantsEvent(run, rng, personality)) Run.takeEvent(run);
  resolveDiscoveries(run, rng, personality);
  let rerollsLeft = 2;
  for (let guard = 0; guard < 30; guard++) {
    let best = -1;
    let bestV = 1;
    for (let i = 0; i < run.shop.length; i++) {
      const v = valueOf(run, i, rng, personality);
      if (v > bestV) {
        best = i;
        bestV = v;
      }
    }
    if (best >= 0) {
      Run.buy(run, best);
      resolveDiscoveries(run, rng, personality);
      continue;
    }
    // Nothing worth buying: a new market tier restocks the shop.
    const price = Run.marketPrice(run);
    if (personality !== 'random' && price != null && price <= run.gold) {
      Run.upgradeMarket(run);
      continue;
    }
    if (rerollsLeft > 0 && run.gold >= Run.rerollCost(run) + 3) {
      Run.reroll(run);
      rerollsLeft--;
      continue;
    }
    break;
  }
}

/**
 * Draft a build by shopping for `rounds` rounds.
 * @param {'greedy'|'random'} personality
 */
export function draftBot(warriorId, rounds, seed, personality = 'greedy') {
  const rng = createRng(`${seed}:brain`);
  const run = Run.createRun(warriorId, `${seed}:bot`);
  run.tactics = randomTactics(rng);
  for (let r = 1; r <= rounds; r++) {
    if (r > 1) Run.nextRound(run);
    shopRound(run, rng, personality);
  }
  return { warriorId, personality, build: Run.toBuild(run) };
}

/** The opponent a run faces in a given round. Deterministic per (seed, round). */
export function opponentFor(seed, round) {
  const key = `${seed}:opp:${round}`;
  const rng = createRng(key);
  const warriorId = rng.pick(WARRIOR_IDS);
  const personality = rng.chance(0.75) ? 'greedy' : 'random';
  return draftBot(warriorId, round, key, personality);
}

/**
 * A lobby rival's build in a given round. The same bot shops round after
 * round (one seed per rival), so a rival met again later has grown from
 * the build you saw before.
 */
export function rivalOpponent(seed, rival, round) {
  const key = `${seed}:rival:${rival.seat}`;
  const personality = createRng(key).chance(0.75) ? 'greedy' : 'random';
  return { seat: rival.seat, ...draftBot(rival.warriorId, round, key, personality) };
}

/** The opponent for a run's current round: its lobby rival, or a random bot for runs without a lobby. */
export function opponentForRun(run) {
  if (!run.lobby) return opponentFor(run.seed, run.round);
  return rivalOpponent(run.seed, rivalFor(run.lobby, run.round), run.round);
}
