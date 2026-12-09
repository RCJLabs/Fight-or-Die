/**
 * Bot drafters. They shop through the same run rules as the player.
 *
 * Phase 1 uses these as opponents. Later they seed the pool of opponent
 * snapshots before there are enough real players.
 */
import { BOT_RULES } from '../data/bots.js';
import { CHAMPION_RULES, CHAMPIONS } from '../data/champions.js';
import { DRILL, MAX_QUALITY } from '../data/constants.js';
import { ITEMS, RELIC_IDS } from '../data/items/index.js';
import { ORDER_IDS, ORDERS } from '../data/orders.js';
import { NEMESIS_RULES, RIVAL_STYLES } from '../data/rivals.js';
import { TACTIC_OPTIONS } from '../data/tactics.js';
import { WARRIORS, WARRIOR_IDS } from '../data/warriors.js';
import { fightRulesForRun } from './arena.js';
import { kitToLoadout } from './builds.js';
import { mirrorResult, simulateFight } from './combat.js';
import { buildSynergies } from './fighter.js';
import { gearGain, strength } from './gear-value.js';
import { createDraft, pick, pickable, rivalFor, startRun } from './lobby.js';
import { decodeBuild } from './replay.js';
import { createRng } from './rng.js';
import * as Run from './run.js';

export function randomTactics(rng) {
  return {
    range: rng.pick(TACTIC_OPTIONS.range).id,
    target: rng.pick(TACTIC_OPTIONS.target).id,
    tempo: rng.pick(TACTIC_OPTIONS.tempo).id,
  };
}

/** The rival style a bot's run shops by (src/data/rivals.js), or {} for plain BOT_RULES. */
function styleRules(run) {
  return RIVAL_STYLES[run.botStyle] ?? {};
}

const ARMOR_SLOTS = ['head', 'torso', 'arms', 'legs', 'shield'];

/** A style's gearBias for a gain in `slot`: armor or weapon, else 1. */
function slotBias(run, slot) {
  const b = styleRules(run).gearBias;
  if (!b) return 1;
  return (ARMOR_SLOTS.includes(slot) ? b.armor : b.weapon) ?? 1;
}

/** How much a bot wants shop slot `i`. Above 1 = worth buying. `now`: the run's strength (gear-value.js). */
function valueOf(run, i, rng, personality, now) {
  const p = Run.previewBuy(run, i);
  if (!p || p.cost > run.gold || p.action === 'perks-full' || p.action === 'relics-full') return 0;
  // A copy of an item it has just made ★★★ can't be bought.
  if (p.action === 'upgrade' && p.toQ > MAX_QUALITY) return 0;
  if (personality === 'random') return rng.next() * 3;
  return worth(run, p, rng, personality, now);
}

/**
 * Gold a smart bot keeps banked for interest (BOT_RULES): none in the
 * opening or the spend-down, else its share of the interest cap.
 */
export function bankTarget(run) {
  const st = styleRules(run);
  if (run.round <= (st.openRounds ?? BOT_RULES.openRounds)) return 0;
  const spendFrom = st.spendFrom ?? BOT_RULES.spendFrom;
  if (spendFrom && run.round >= spendFrom) return 0;
  return Math.floor((st.bank ?? BOT_RULES.bank) * Run.interestMax(run) * Run.RULES.interestPer);
}

/** May a bot spend `cost` on something worth `v`? Smart bots keep their bank, unless it's a strong buy. */
function canSpend(run, personality, cost, v) {
  if (personality !== 'smart') return true;
  return run.gold - cost >= bankTarget(run) || v >= BOT_RULES.strongBuy;
}

/**
 * How a bot reads its opponent: 'ranged' or 'melee', or null if unknown.
 * foe: what it knows of them, either
 *   { style }    the build they last fought with ('ranged' or 'melee'),
 *                which the whole lobby saw (a run's history records it)
 *   warriorId    only who they are: read from the warrior's starting kit,
 *                as before their first fight
 */
export function styleOf(foe) {
  if (!foe) return null;
  if (typeof foe === 'object') return foe.style ?? null;
  return kitToLoadout(WARRIORS[foe].startingKit).ranged ? 'ranged' : 'melee';
}

/** What a run shows its rivals: the style of the build it last fought with, else just its warrior. */
export function shownBy(run) {
  for (let i = run.history.length - 1; i >= 0; i--) if (run.history[i].style) return { style: run.history[i].style };
  return run.warriorId;
}

/**
 * Whether the loadout, with `item` in its slot, has a one-handed melee
 * weapon to hold a shield with. A dagger will do: fighters guard with one
 * in hand to free the shield (ai.js guardReady).
 */
function shieldHand(run, item) {
  return Object.entries(run.loadout).some(([slot, e]) => {
    const it = slot === item.slot ? item : e && ITEMS[e.id];
    return it && it.hands === 1 && it.slot !== 'ranged';
  });
}

/** Synergy breakpoints the build reaches, summed over its synergies. */
function synergyTiers(run, loadout = run.loadout) {
  return buildSynergies({ ...Run.toBuild(run), loadout }).reduce((s, x) => s + x.tier, 0);
}

/**
 * Whether swapping `item` in would cost the build more than its price says:
 * it leaves a held shield with no one-handed weapon to pair with, or it
 * steps down a synergy the build has.
 */
function badSwap(run, item) {
  if (run.loadout.shield && !shieldHand(run, item)) return true;
  return synergyTiers(run, { ...run.loadout, [item.slot]: { id: item.id, q: 1 } }) < synergyTiers(run);
}

/**
 * A bot's value for getting a previewed item (see valueOf). Gear is valued
 * by what it adds in a fight (gear-value.js), not by its price: an empty
 * slot filled is worth 3–4, enough to break the bank (BOT_RULES.strongBuy);
 * an upgrade or a swap 1 + valueScale × the gain, or nothing if it makes
 * the build weaker.
 */
function worth(run, p, rng, personality = 'greedy', now = undefined) {
  const { item } = p;
  switch (p.action) {
    case 'learn':
      return 2 + rng.next();
    case 'take':
      return relicWorth(run, item, personality) + rng.next();
    case 'equip':
      // Shields are dead weight if every weapon is two-handed.
      if (item.kind === 'shield' && !shieldHand(run, item)) return 0.5 * rng.next();
      return 3 + Math.min(1, Math.max(0, slotBias(run, item.slot) * gearGain(run, item.slot, { id: item.id, q: 1 }, now))) + rng.next();
    case 'upgrade':
      return gainWorth(slotBias(run, item.slot) * gearGain(run, item.slot, { id: item.id, q: p.toQ }, now), rng, 0.6);
    case 'replace': {
      if (badSwap(run, item)) return 0.3 * rng.next();
      let gain = gearGain(run, item.slot, { id: item.id, q: 1 }, now);
      if (BOT_RULES.pathShare) {
        const maxed = maxedOut(run);
        if (maxed || BOT_RULES.pathEarly) gain = Math.max(gain, BOT_RULES.pathShare * pathGain(run, item, p, now, maxed ? 1 : BOT_RULES.pathEarly));
      }
      return gainWorth(slotBias(run, item.slot) * gain, rng, 0.5);
    }
    default:
      return 0;
  }
}

/**
 * A bot looks a step further than the shop in front of it: what `item`
 * would add once it's ★★★, less the drill that the gold for three copies
 * (less the refund for what it replaces) would otherwise buy. A swap that
 * loses now can win by then. dear: for a bot still buying gear, its gold
 * could buy other gear, so the drill counts this many times over, with no
 * cap at the drill's top level (BOT_RULES.pathEarly).
 */
function pathGain(run, item, p, now, dear = 1) {
  now ??= strength(run.loadout, run.warriorId);
  const g3 = gearGain(run, item.slot, { id: item.id, q: MAX_QUALITY }, now);
  const gold = (MAX_QUALITY * item.cost - p.refund) / DRILL.cost;
  const levels = dear === 1 ? Math.min(DRILL.maxLevel - run.drill, gold) : dear * gold;
  if (levels <= 0) return g3;
  const drilled = strength(run.loadout, run.warriorId, DRILL.mods);
  return g3 - levels * ((drilled.dealt * now.taken) / (now.dealt * drilled.taken) - 1);
}

/** Worth of a change that makes the build `gain` stronger: none if it doesn't (bot.js worth). */
function gainWorth(gain, rng, noise) {
  return gain > 0 ? 1 + BOT_RULES.valueScale * gain + rng.next() * noise : 0.3 * rng.next();
}

/**
 * Greedy bots shop one round at a time, so a relic that pays over many
 * fights (econ) is worth little to them, and missiles only to a build with
 * a missile weapon. Smart bots bank, so a war chest pays them while they
 * do, and they reroll, so a quartermaster does too. Bots never earn
 * plunder: their fights aren't played out.
 */
function relicWorth(run, item, personality) {
  if (item.econ && personality === 'smart') {
    if (item.econ.interestMax) return bankTarget(run) > 0 ? 2.6 : 1.2;
    if (item.econ.freeRerolls) return 1.6;
    return 0.3;
  }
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
  return !badSwap(run, p.item) && gearGain(run, p.item.slot, { id: p.item.id, q: 1 }) > 0;
}

/**
 * Takes the best of each pending discovery (a masterwork's free offers).
 * Greedy bots score the options like shop items; random ones pick any.
 */
function resolveDiscoveries(run, rng, personality) {
  for (let guard = 0; guard < 10 && run.discoveries.length; guard++) {
    const { options, reason, costs } = run.discoveries[0];
    let ok = options.map((id, i) => [i, Run.previewItem(run, id)]).filter(([, p]) => p.action !== 'perks-full' && p.action !== 'relics-full');
    // Spoils of war cost gold and replace what they land on: only an affordable gain.
    if (reason === 'spoils') {
      ok = ok.filter(([i, p]) => costs[i] <= run.gold && (p.action !== 'replace' || (!badSwap(run, p.item) && gearGain(run, p.item.slot, { id: p.item.id, q: 1 }) > 0)));
    }
    if (!ok.length) {
      Run.skipDiscovery(run);
      continue;
    }
    let best = ok[0][0];
    if (personality === 'random') best = rng.pick(ok)[0];
    else {
      let bestV = -1;
      for (const [i, p] of ok) {
        const v = worth(run, p, rng, personality);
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
  return price <= BOT_RULES.marketMark[run.market + 1];
}

function shopRound(run, rng, personality) {
  if (wantsMarket(run, rng, personality)) Run.upgradeMarket(run);
  if (wantsEvent(run, rng, personality)) Run.takeEvent(run);
  resolveDiscoveries(run, rng, personality);
  const smart = personality === 'smart';
  let rerollsLeft = smart ? (styleRules(run).rerolls ?? BOT_RULES.rerolls) : 2;
  for (let guard = 0; guard < 30; guard++) {
    let best = -1;
    let bestV = 1;
    const now = personality === 'random' ? null : strength(run.loadout, run.warriorId);
    for (let i = 0; i < run.shop.length; i++) {
      const v = valueOf(run, i, rng, personality, now);
      if (v <= 1) continue;
      // What it really costs: a swap refunds what it replaces.
      const p = Run.previewBuy(run, i);
      const cost = p.cost - (p.refund ?? 0);
      if (!canSpend(run, personality, cost, v)) continue;
      // Smart bots buy the most value for their gold, not the most value.
      const score = smart ? 1 + (v - 1) / Math.max(1, cost) : v;
      if (score > bestV) {
        best = i;
        bestV = score;
      }
    }
    if (best >= 0) {
      Run.buy(run, best);
      resolveDiscoveries(run, rng, personality);
      continue;
    }
    // Nothing worth buying: a new market tier restocks the shop.
    const price = Run.marketPrice(run);
    if (personality !== 'random' && price != null && price <= run.gold && canSpend(run, personality, price, 0)) {
      Run.upgradeMarket(run);
      continue;
    }
    // Rerolls, keeping 3g to buy with: smart bots pay from above their
    // bank, and a free one (quartermaster) doesn't count.
    const cost = Run.rerollCost(run);
    if ((smart && cost === 0) || (rerollsLeft > 0 && run.gold - cost >= (smart ? bankTarget(run) : 0) + 3)) {
      Run.reroll(run);
      if (cost > 0 || !smart) rerollsLeft--;
      continue;
    }
    break;
  }
  // Nothing left to buy: spare gold goes into drill. Smart bots keep their bank.
  if (maxedOut(run)) while (run.gold - DRILL.cost >= (smart ? bankTarget(run) : 0) && Run.drill(run).ok);
}

/**
 * Nothing left to buy: the top market, every training slot full and every
 * item held ★★★. Warriors with thin pools get here by about round 10.
 */
export function maxedOut(run) {
  if (run.market < Run.RULES.maxMarket || run.perks.length < Run.RULES.maxPerks) return false;
  return Object.values(run.loadout).every((e) => !e || e.q >= MAX_QUALITY);
}

/**
 * A battle order for the coming fight. Its own rng, so orders leave the
 * rest of a draft's draws alone.
 *   greedy, random  BOT_RULES.orderChance of the time, any affordable order
 *           their build suits (the order's bot.mine)
 *   smart   the order that suits the matchup best: one whose `bot` rule
 *           names both sides beats one naming one, beats a general one.
 *           A general order only comes from gold above its bank. foe: the
 *           opponent's style (styleOf), or null if unknown.
 */
function issueOrder(run, rng, personality, foe) {
  const mine = run.loadout.ranged ? 'ranged' : 'melee';
  const usable = ORDER_IDS.filter((id) => {
    const b = ORDERS[id].bot;
    return b && ORDERS[id].cost <= run.gold && (b.mine === 'any' || b.mine === mine);
  });
  if (personality !== 'smart') {
    if (!rng.chance(BOT_RULES.orderChance)) return;
    if (usable.length) Run.setOrder(run, rng.pick(usable));
    return;
  }
  let best = [];
  let bestFit = -1;
  for (const id of usable) {
    const b = ORDERS[id].bot;
    if (b.foe !== 'any' && b.foe !== foe) continue;
    const fit = (b.mine !== 'any') + (b.foe !== 'any');
    if (fit > bestFit) [best, bestFit] = [[id], fit];
    else if (fit === bestFit) best.push(id);
  }
  if (!best.length) return;
  const id = rng.pick(best);
  if (bestFit === 0 && run.gold - ORDERS[id].cost < bankTarget(run)) return;
  Run.setOrder(run, id);
}

/**
 * Draft a build by shopping for `rounds` rounds.
 * @param {'smart'|'greedy'|'random'} personality
 * @param {string|{style: string}|null} [foe] what it knows of whom it
 *   fights in the last round (styleOf). Smart bots issue a battle order
 *   only for that fight, the one played out, and pick it for the matchup
 *   (orderFor). The rounds before are
 *   notional fights (bots' fights aren't simulated), so the gold stays
 *   in the bank; the build is the same either way, as orders end with
 *   the fight, so a rival met again has still grown from the build you
 *   saw before.
 */
export function draftBot(warriorId, rounds, seed, personality = 'greedy', foe = null, mutator = null, style = null, kit = null, gifts = null) {
  return { warriorId, personality, build: Run.toBuild(draftRun(warriorId, rounds, seed, personality, foe, mutator, style, kit, gifts)) };
}

/**
 * The run behind draftBot, as it stands after its last round's shopping.
 * mutator: the rules of the run it's met in (src/data/mutators.js).
 * style: a rival's style (src/data/rivals.js), or null for BOT_RULES as they are.
 * kit: 'alt' for the warrior's alternate starting kit (src/data/kits.js).
 * gifts: a Duo partner's gifts by the round they were sent ({ gold } or
 * { item: { id, q } }), each arriving at the next round's shop, equipped.
 */
export function draftRun(warriorId, rounds, seed, personality = 'greedy', foe = null, mutator = null, style = null, kit = null, gifts = null) {
  const rng = createRng(`${seed}:brain`);
  const run = Run.createRun(warriorId, `${seed}:bot`, null, 0, mutator, kit);
  run.tactics = randomTactics(rng);
  if (style) {
    run.botStyle = style;
    Object.assign(run.tactics, RIVAL_STYLES[style].tactics ?? {});
  }
  for (let r = 1; r <= rounds; r++) {
    if (r > 1) {
      // Rival bots meet the loot champions too, and sometimes win a relic.
      if (CHAMPION_RULES.lootRounds.includes(r - 1) && rng.chance(CHAMPION_RULES.botWinChance)) Run.championReward(run, null);
      Run.nextRound(run);
      const g = gifts?.[r - 1];
      if (g) Run.receiveGift(run, g, null, true);
    }
    shopRound(run, rng, personality);
    if (personality !== 'smart') issueOrder(run, createRng(`${seed}:order:${r}`), personality, null);
  }
  if (personality === 'smart') orderFor(run, seed, foe);
  return run;
}

/**
 * A smart bot's battle order for the fight a draftRun ends on, read from
 * foe (styleOf). It replaces any order the bot held, so a sim can draft
 * both sides first and then order each for the other's build.
 */
export function orderFor(run, seed, foe) {
  Run.setOrder(run, null);
  issueOrder(run, createRng(`${seed}:order:${run.round}`), 'smart', styleOf(foe));
}

/**
 * A champion met in `round`: a greedy draft lootLead or finalLead rounds
 * ahead, carrying the champion's relic instead of whatever the draft held;
 * the final champion also carries war prizes, fight relics drawn from the
 * seed, up to the champion's finalRelics, or CHAMPION_RULES.finalRelics.
 */
export function championOpponent(seed, round, champ, heroic = 0, mutator = null) {
  const c = CHAMPIONS[champ.id];
  const h = Run.heroicRules(heroic);
  const final = champ.kind === 'final';
  const key = `${seed}:champion:${champ.id}`;
  const lead = (final ? CHAMPION_RULES.finalLead : CHAMPION_RULES.lootLead) + h.championLead;
  const { build } = draftBot(c.warriorId, round + lead, key, 'greedy', null, mutator);
  const relics = [...c.relics];
  if (final) {
    const rng = createRng(`${key}:prize`);
    let prizes = RELIC_IDS.filter((id) => !ITEMS[id].econ && !relics.includes(id));
    while (relics.length < (c.finalRelics ?? CHAMPION_RULES.finalRelics) + h.finalRelics && prizes.length) {
      const id = rng.pick(prizes);
      relics.push(id);
      prizes = prizes.filter((x) => x !== id);
    }
  }
  build.relics = relics;
  return { warriorId: c.warriorId, personality: 'champion', champion: { ...champ, name: c.name }, build };
}

/**
 * The opponent a run faces in a given round, deterministic per (seed,
 * round): a smart bot (BOT_RULES.smartShare) or a random one. foe: the
 * run's shown build (shownBy), for the smart bot's battle order.
 */
export function opponentFor(seed, round, foe = null, heroic = 0, mutator = null) {
  const h = Run.heroicRules(heroic);
  const key = `${seed}:opp:${round}`;
  const rng = createRng(key);
  const warriorId = rng.pick(Run.eraWarriors(mutator) ?? WARRIOR_IDS);
  const personality = rng.chance(BOT_RULES.smartShare) || h.smartRivals ? 'smart' : 'random';
  return draftBot(warriorId, round + h.rivalLead, key, personality, foe, mutator);
}

/**
 * A lobby rival's build in a given round. The same bot shops round after
 * round (one seed per rival), so a rival met again later has grown from
 * the build you saw before. It shops by its style (src/data/rivals.js); a
 * rival from before styles (an old save) is smart or random as it was. A
 * nemesis shops NEMESIS_RULES.lead rounds ahead.
 */
export function rivalOpponent(seed, rival, round, foe = null, heroic = 0, mutator = null) {
  const h = Run.heroicRules(heroic);
  const key = `${seed}:rival:${rival.seat}`;
  let style = Object.hasOwn(RIVAL_STYLES, rival.style ?? '') ? rival.style : null;
  if (style === 'wildcard' && h.smartRivals) style = 'steady';
  const personality = style ? RIVAL_STYLES[style].personality : createRng(key).chance(BOT_RULES.smartShare) || h.smartRivals ? 'smart' : 'random';
  const lead = h.rivalLead + (rival.nemesis ? NEMESIS_RULES.lead : 0);
  return { seat: rival.seat, ...(style ? { style } : {}), ...draftBot(rival.warriorId, round + lead, key, personality, foe, mutator, style) };
}

/**
 * A whole run with a bot in your seat, for sims and fixtures (tools/sim.js
 * achievements, export-godot.js). It drafts from `unlocked` (null: any
 * warrior), then shops and fights each round the way the UI does, until
 * the run ends. hooks:
 *   onShop(run)          after each round's shopping
 *   onFight(run, fight)  after each result: { outcome, blood, ticks, opponent }
 *   log                  true: the run keeps an action log (run.js)
 *   heroic               the run's Heroic level (src/data/heroic.js)
 *   mutator              the run's mutator (src/data/mutators.js)
 *   nemesis              a nemesis in the draft (lobby.js createDraft)
 *   kit                  'alt': the player's alternate starting kit
 */
export function playRun(seed, personality = 'smart', unlocked = null, hooks = {}) {
  const draft = createDraft(seed, unlocked, hooks.nemesis ?? null, hooks.mutator ?? null);
  if (hooks.heroic) draft.heroic = hooks.heroic;
  if (hooks.mutator) draft.mutator = hooks.mutator;
  if (hooks.kit) draft.kit = hooks.kit;
  const brain = createRng(`${seed}:player`);
  pick(draft, brain.pick(pickable(draft)));
  const run = startRun(draft);
  const tactics = randomTactics(brain);
  if (hooks.log) {
    // A logged run, as the game keeps them (verify.js): tactics set through the rules.
    run.log = [];
    for (const [key, value] of Object.entries(tactics)) Run.setTactic(run, key, value);
  } else run.tactics = tactics;
  for (let guard = 0; run.status === 'shopping' && guard < 60; guard++) {
    shopRound(run, brain, personality);
    const opp = opponentForRun(run);
    if (personality === 'smart') orderFor(run, `${seed}:player`, { style: opp.build.loadout.ranged ? 'ranged' : 'melee' });
    hooks.onShop?.(run);
    const result = simulateFight(Run.toBuild(run), opp.build, `${run.seed}:fight:${run.round}`, fightRulesForRun(run));
    const outcome = result.winner === 'a' ? 'win' : result.winner === 'b' ? 'loss' : 'draw';
    Run.recordResult(run, outcome, { opponent: opp.warriorId, method: result.method, ticks: result.ticks }, opp.build);
    hooks.onFight?.(run, { outcome, blood: result.final.a.blood, ticks: result.ticks, opponent: opp.warriorId });
  }
  return run;
}

/**
 * The opponent for a run's current round: a champion, a ghost (another
 * player's build, see ghostOpponent), its lobby rival, or a random bot for
 * runs without a lobby.
 */
export function opponentForRun(run) {
  const champ = Run.championRound(run);
  const mut = run.mutator ?? null;
  if (champ) return championOpponent(run.seed, run.round, champ, run.heroic ?? 0, mut);
  // A nemesis comes in person: no ghost takes their place.
  const rival = run.lobby ? rivalFor(run.lobby, run.round) : null;
  const ghost = rival?.nemesis ? null : ghostOpponent(run.ghosts?.[String(run.round)]);
  if (ghost) return rival ? { seat: rival.seat, ...ghost } : ghost;
  if (!run.lobby) return opponentFor(run.seed, run.round, shownBy(run), run.heroic ?? 0, mut);
  return rivalOpponent(run.seed, rivalFor(run.lobby, run.round), run.round, shownBy(run), run.heroic ?? 0, mut);
}

/**
 * A ghost: the build another player took into their fight in the same
 * round, served by the online server and kept in the run's `ghosts` by
 * round ({ id, name, code }: a build code, replay.js). It fights exactly as
 * they did, battle order included. Null if there's none or its code
 * doesn't decode, and the rival bot fights instead.
 */
export function ghostOpponent(ghost) {
  if (!ghost?.code) return null;
  const d = decodeBuild(ghost.code);
  if (!d.ok) return null;
  const out = { warriorId: d.entry.build.warriorId, personality: 'ghost', ghost: { id: ghost.id ?? null, name: ghost.name ?? d.entry.name ?? null }, build: d.entry.build };
  // A live opponent (a lobby, server/lobbies.js): both players fight the
  // same fight, one of them as side b.
  if (ghost.side === 'b') out.side = 'b';
  return out;
}

/**
 * A round's fight from the run's side: `build` against the opponent. An
 * opponent with side 'b' means the run fights as side b (a live lobby, where
 * both players must see one fight): the fight is simulated that way round
 * and mirrored, so the run is still side a in the result. opts.names are
 * from the run's side too.
 */
export function fightOpponent(build, opponent, seed, opts = {}) {
  if (opponent.side !== 'b') return simulateFight(build, opponent.build, seed, opts);
  const o = { ...opts };
  if (opts.names) o.names = { a: opts.names.b, b: opts.names.a };
  return mirrorResult(simulateFight(opponent.build, build, seed, o));
}

/**
 * Fights the run's current round and records the result, as the game does:
 * the opponent (opponentForRun), the fight's seed and battlefield.
 * Returns { opponent, result, outcome }.
 */
export function playRound(run) {
  const opponent = opponentForRun(run);
  const result = fightOpponent(Run.toBuild(run), opponent, `${run.seed}:fight:${run.round}`, fightRulesForRun(run));
  const outcome = result.winner === 'a' ? 'win' : result.winner === 'b' ? 'loss' : 'draw';
  Run.recordResult(run, outcome, { opponent: opponent.warriorId, method: result.method, ticks: result.ticks }, opponent.build);
  return { opponent, result, outcome };
}
