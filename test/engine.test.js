import assert from 'node:assert/strict';
import { test } from 'node:test';

import { DRILL, GEAR_SLOTS, SIGNATURES } from '../src/data/constants.js';
import { ALL_ITEMS, ITEMS } from '../src/data/items/index.js';
import { MATERIALS } from '../src/data/materials.js';
import { WARRIORS, WARRIOR_IDS } from '../src/data/warriors.js';
import { CHAMPION_RULES, CHAMPIONS } from '../src/data/champions.js';
import { championOpponent, draftBot, draftRun, maxedOut, opponentForRun, playRun, rivalOpponent } from '../src/engine/bot.js';
import * as Lobby from '../src/engine/lobby.js';
import * as Unlocks from '../src/engine/unlocks.js';
import { UNLOCK_RULES } from '../src/data/unlocks.js';
import { ACHIEVEMENT_IDS, ACHIEVEMENT_RULES } from '../src/data/achievements.js';
import * as Achievements from '../src/engine/achievements.js';
import { iconicBuild, kitToLoadout } from '../src/engine/builds.js';
import { cloneFight, createFight, fightResult, simulateFight, stepFight } from '../src/engine/combat.js';
import { decide } from '../src/engine/ai.js';
import { createRng } from '../src/engine/rng.js';
import { formatLog } from '../src/engine/report.js';
import * as Run from '../src/engine/run.js';
import { decodeBuild, decodeDebate, decodeFight, duelFight, encodeBuild, encodeDebate, encodeFight } from '../src/engine/replay.js';
import { runDebate, runDraftedMatchup, runMatchup, verdict } from '../src/engine/matchup.js';
import { replayRun } from '../src/engine/verify.js';
import { NEMESIS_RULES, RIVAL_NAMES, RIVAL_STYLES, RIVAL_STYLE_IDS } from '../src/data/rivals.js';
import { ALT_KITS, MASTERY } from '../src/data/kits.js';
import { itemsForCulture } from '../src/data/items/index.js';
import { buildSynergies, deriveFighter } from '../src/engine/fighter.js';
import { gearGain } from '../src/engine/gear-value.js';
import { SYNERGIES, synergiesFor } from '../src/data/synergies.js';
import * as F from '../src/engine/formulas.js';
import { createCombatant } from '../src/engine/combat.js';

test('rng is deterministic per seed', () => {
  const a = createRng('x');
  const b = createRng('x');
  const c = createRng('y');
  const seqA = Array.from({ length: 5 }, a.next);
  assert.deepEqual(seqA, Array.from({ length: 5 }, b.next));
  assert.notDeepEqual(seqA, Array.from({ length: 5 }, c.next));
});

test('item data is well-formed', () => {
  const ids = new Set();
  for (const it of ALL_ITEMS) {
    assert.ok(!ids.has(it.id), `duplicate id ${it.id}`);
    ids.add(it.id);
    if (it.kind === 'relic') {
      assert.ok(it.culture === 'relic' && it.slot === 'relic' && it.tier === 4 && it.cost > 0, `${it.id} relic fields`);
      assert.ok(it.effect && it.note && (it.mods || it.econ), `${it.id} relic effect`);
      continue;
    }
    assert.ok(WARRIOR_IDS.includes(it.culture), `${it.id} culture`);
    assert.ok(it.cost > 0 && [1, 2, 3].includes(it.tier), `${it.id} cost/tier`);
    if (it.kind === 'weapon') {
      assert.ok(it.attacks.length > 0, `${it.id} attacks`);
      assert.ok(Object.values(it.bands).some((v) => v > 0), `${it.id} bands`);
    }
    if (it.kind === 'armor') assert.ok(MATERIALS[it.material], `${it.id} material`);
    if (it.kind !== 'perk') assert.ok(GEAR_SLOTS.includes(it.slot), `${it.id} slot`);
  }
  for (const w of Object.values(WARRIORS)) {
    for (const id of [...Object.values(w.startingKit), ...Object.values(w.iconicKit), ...w.iconicPerks]) {
      assert.ok(ITEMS[id], `${w.id} references unknown item ${id}`);
    }
  }
});

test('same builds + seed → identical fight', () => {
  const A = iconicBuild('samurai');
  const B = iconicBuild('knight');
  const r1 = simulateFight(A, B, 'seed-1');
  const r2 = simulateFight(A, B, 'seed-1');
  assert.deepEqual(r1.events, r2.events);
  assert.equal(r1.winner, r2.winner);
});

test('fights always end within the tick limit with a valid result', () => {
  for (let i = 0; i < 200; i++) {
    const A = draftBot(WARRIOR_IDS[i % 2], 1 + (i % 9), `t${i}a`).build;
    const B = draftBot(WARRIOR_IDS[(i >> 1) % 2], 1 + (i % 9), `t${i}b`).build;
    const r = simulateFight(A, B, `t${i}`);
    assert.ok(r.ticks >= 1 && r.ticks <= 60);
    assert.ok(['a', 'b', null].includes(r.winner));
    assert.ok(['killed', 'bled out', 'decision', 'draw', 'mutual'].includes(r.method));
    assert.equal(r.events.at(-1).type, 'end');
    for (const line of formatLog(r)) assert.ok(!line.includes('undefined'), line);
  }
});

test('mirror matchups are roughly even (no side bias in the engine)', () => {
  for (const id of WARRIOR_IDS) {
    const build = iconicBuild(id);
    let a = 0;
    let b = 0;
    for (let i = 0; i < 600; i++) {
      const r = simulateFight(build, build, `mirror-${id}-${i}`);
      if (r.winner === 'a') a++;
      else if (r.winner === 'b') b++;
    }
    assert.ok(a + b > 400, `${id} mirror mostly draws (${a}/${b})`);
    // Four standard errors (about 16% at 600 fights): with 34 mirrors a
    // tighter bound fails by chance whenever the fights change.
    assert.ok(Math.abs(a - b) / (a + b) < 4 / Math.sqrt(a + b), `${id} mirror skewed ${a}/${b}`);
  }
});

test('plate stops cuts far better than blunt force', () => {
  const plate = MATERIALS.plate;
  assert.ok(plate.cut > plate.blunt);
  // Katana cutting vs. mace smashing against a plate-armored knight: mace should do more.
  const knight = { warriorId: 'knight', loadout: kitToLoadout({ torso: 'plate-cuirass', head: 'bascinet', arms: 'vambraces', legs: 'greaves' }), perks: [], tactics: {} };
  const katana = { warriorId: 'samurai', loadout: kitToLoadout({ main: 'katana' }), perks: [], tactics: {} };
  const mace = { warriorId: 'knight', loadout: kitToLoadout({ main: 'mace' }), perks: [], tactics: {} };
  const avgHit = (attacker) => {
    let dmg = 0;
    let hits = 0;
    for (let i = 0; i < 300; i++) {
      const r = simulateFight(attacker, knight, `armor-${i}`, { startBand: 2, maxTicks: 6 });
      for (const e of r.events) if (e.type === 'attack' && e.who === 'a' && e.dmg !== undefined) (dmg += e.dmg), hits++;
    }
    return dmg / hits;
  };
  assert.ok(avgHit(mace) > avgHit(katana) * 1.5, 'blunt should beat cuts against plate');
});

test('run: buy, upgrade, replace, sell and reroll follow the economy rules', () => {
  const run = Run.createRun('samurai', 'econ');
  assert.equal(run.gold, Run.RULES.startGold);
  assert.equal(run.shop.length, Run.RULES.shopSize);

  // Force a known shop to test each action deterministically.
  run.gold = 100;
  run.shop = ['katana', 'naginata', 'kyujutsu', 'kanabo', 'kabuto'];
  assert.ok(Run.buy(run, 0).ok); // duplicate → upgrade
  assert.equal(run.loadout.main.q, 2);
  assert.equal(run.gold, 96);

  assert.ok(Run.buy(run, 3).ok); // kanabō replaces upgraded katana, refunds half of 4×2
  assert.equal(run.loadout.main.id, 'kanabo');
  assert.equal(run.gold, 96 - 5 + 4);

  assert.ok(Run.buy(run, 2).ok);
  assert.deepEqual(run.perks, ['kyujutsu']);
  assert.equal(Run.buy(run, 2).ok, false, 'slot already bought');

  const goldBefore = run.gold;
  assert.ok(Run.sellSlot(run, 'main').ok);
  assert.equal(run.loadout.main, null);
  assert.equal(run.gold, goldBefore + 2);

  run.gold = 0;
  assert.equal(Run.buy(run, 4).ok, false, 'cannot afford');
  assert.equal(Run.reroll(run).ok, false, 'cannot afford reroll');
});

test('run: shop is deterministic and respects the market tier', () => {
  const r1 = Run.createRun('knight', 'tiers');
  const r2 = Run.createRun('knight', 'tiers');
  assert.deepEqual(r1.shop, r2.shop);
  for (const id of r1.shop) assert.equal(ITEMS[id].tier, 1);
  for (const id of r1.shop) assert.equal(ITEMS[id].culture, 'knight');
});

test('run: the market tier is bought, and gets cheaper each round you wait', () => {
  const run = Run.createRun('knight', 'market');
  assert.equal(Run.marketPrice(run), Run.RULES.marketCosts[2]);
  Run.recordResult(run, 'draw');
  Run.recordResult(run, 'draw');
  assert.equal(Run.marketPrice(run), Run.RULES.marketCosts[2] - 2);
  const gold = run.gold;
  assert.equal(Run.upgradeMarket(run).ok, true);
  assert.equal(run.market, 2);
  assert.equal(run.gold, gold - (Run.RULES.marketCosts[2] - 2));
  assert.equal(Run.marketPrice(run), Run.RULES.marketCosts[3], 'the next tier starts at full price');
  for (let i = 0; i < 20; i++) Run.recordResult(run, 'draw');
  assert.equal(Run.marketPrice(run), Run.RULES.marketMinCost);
  run.gold = 0;
  assert.equal(Run.upgradeMarket(run).ok, false);
  run.gold = 99;
  const expected = structuredClone(run);
  expected.market = 3;
  Run.rollShop(expected);
  Run.upgradeMarket(run);
  assert.deepEqual(run.shop, expected.shop, 'buying a tier restocks the market from it');
  assert.equal(Run.marketPrice(run), Run.RULES.marketCosts[4]);
  Run.upgradeMarket(run);
  assert.equal(Run.marketPrice(run), null);
  assert.equal(Run.upgradeMarket(run).ok, false, 'top tier');
});

test('run: relics come from the top market tier, fill two slots, and work', () => {
  const run = Run.createRun('zulu', 'relics');
  run.gold = 99;
  for (let t = 2; t < Run.RULES.relicMarket; t++) Run.upgradeMarket(run);
  assert.ok(!run.shop.some((id) => ITEMS[id].kind === 'relic'), 'no relic below the top tier');
  Run.upgradeMarket(run);
  assert.equal(run.shop.length, Run.RULES.shopSize + 1);
  const relicAt = () => run.shop.findIndex((id) => id && ITEMS[id].kind === 'relic');
  const take = (id) => {
    run.shop[relicAt()] = id;
    return Run.buy(run, relicAt());
  };
  assert.equal(take('war-chest').ok, true);
  assert.equal(Run.interestFor(50, run), Run.RULES.interestMax + 2);
  assert.equal(take('quartermaster').ok, true);
  run.shop.push('fight-book');
  assert.equal(Run.buy(run, run.shop.length - 1).error, `Relic slots full (${Run.RULES.maxRelics}). Sell one first.`);
  const gold = run.gold;
  assert.equal(Run.rerollCost(run), 0);
  Run.reroll(run);
  assert.equal(run.gold, gold, 'the first reroll is free');
  assert.equal(Run.rerollCost(run), Run.RULES.rerollCost);
  assert.ok(!run.shop.some((id) => id === 'war-chest' || id === 'quartermaster'), 'held relics leave the market');
  assert.equal(Run.sellRelic(run, 'war-chest').ok, true);
  assert.equal(run.gold, gold + Math.floor(ITEMS['war-chest'].cost * Run.RULES.sellRefund));
  run.relics = ['plunder-rights', 'wootz-steel'];
  const before = run.gold;
  Run.recordResult(run, 'win');
  assert.equal(run.lastIncome.plunder, 2);
  assert.equal(run.gold, before + Run.RULES.goldPerRound + run.lastIncome.interest + run.lastIncome.streak + 2);
  const f = deriveFighter(Run.toBuild(run));
  assert.equal(f.mods.power, deriveFighter({ ...Run.toBuild(run), relics: [] }).mods.power + 0.08);
});

test('run: a ★★★ masterwork of tier-2 gear discovers a free relic', () => {
  const run = Run.createRun('viking', 'masterwork');
  run.gold = 99;
  // Tier-1 gear makes no masterwork.
  run.loadout.main.q = 2;
  run.shop[0] = run.loadout.main.id;
  Run.buy(run, 0);
  assert.equal(run.loadout.main.q, 3);
  assert.equal(run.discoveries.length, 0);
  run.loadout.torso = { id: 'byrnie', q: 1 };
  for (let i = 0; i < 2; i++) {
    run.shop[0] = 'byrnie';
    Run.buy(run, 0);
  }
  assert.equal(run.discoveries.length, 1);
  const d = run.discoveries[0];
  assert.equal(d.from, 'byrnie');
  assert.equal(d.options.length, Run.RULES.discoverChoices);
  assert.ok(d.options.every((o) => ITEMS[o].kind === 'relic'));
  const gold = run.gold;
  assert.equal(Run.pickDiscovery(run, 1).ok, true);
  assert.equal(run.gold, gold, 'free');
  assert.deepEqual(run.relics, [d.options[1]]);
  assert.equal(Run.pickDiscovery(run, 0).ok, false);
  // The smith's star counts too; skipping lets it go.
  run.loadout.head = { id: 'gjermundbu', q: 2 };
  run.loadout.legs = { id: 'splint-greaves', q: 2 };
  run.event = { id: 'smith', slot: 'legs', item: 'splint-greaves', cost: 1 };
  assert.equal(Run.takeEvent(run).ok, true);
  assert.equal(run.discoveries.length, 1);
  assert.ok(!run.discoveries[0].options.includes(run.relics[0]), 'held relics are not offered');
  assert.equal(Run.skipDiscovery(run).ok, true);
  assert.equal(run.discoveries.length, 0);
});

test('run: drill costs gold, stops at its cap, lasts the run and works in the fight', () => {
  const run = Run.createRun('zulu', 'drill-test');
  run.gold = DRILL.cost * (DRILL.maxLevel + 1) + 1;
  for (let i = 0; i < DRILL.maxLevel; i++) assert.equal(Run.drill(run).ok, true);
  assert.equal(run.drill, DRILL.maxLevel);
  assert.equal(run.gold, DRILL.cost + 1);
  assert.equal(Run.drill(run).ok, false, 'no level past the cap');
  Run.recordResult(run, 'win');
  assert.equal(run.drill, DRILL.maxLevel, 'kept from round to round');
  const build = Run.toBuild(run);
  assert.equal(build.drill, DRILL.maxLevel);
  const plain = deriveFighter({ ...build, drill: 0 });
  const drilled = deriveFighter(build);
  for (const [k, v] of Object.entries(DRILL.mods)) assert.ok(Math.abs(drilled.mods[k] - plain.mods[k] - v * DRILL.maxLevel) < 1e-9, k);
  const poor = Run.createRun('zulu', 'drill-test:poor');
  poor.gold = DRILL.cost - 1;
  assert.equal(Run.drill(poor).ok, false, 'not enough gold');
  delete poor.drill;
  Run.migrate(poor);
  assert.equal(poor.drill, 0, 'old saves start undrilled');
});

test('signature effects: one on every tier-3 item and on tier-2 items with a tier-1 rival, none elsewhere', () => {
  const gear = (it) => ['weapon', 'armor', 'shield'].includes(it.kind);
  // A tier-2 item needs an effect only to stand against a ★★★ tier-1 item
  // for the same slot; with none in its pool, an effect would only buff it.
  const rival = (it) => ALL_ITEMS.some((x) => gear(x) && x.tier === 1 && x.culture === it.culture && x.slot === it.slot);
  for (const it of ALL_ITEMS) {
    if (!gear(it)) continue;
    const sigs = SIGNATURES.filter((s) => it[s.key] !== undefined).map((s) => s.key);
    const want = it.tier === 3 || (it.tier === 2 && rival(it)) ? 1 : 0;
    assert.equal(sigs.length, want, `${it.id} (tier ${it.tier}): ${sigs.join(', ') || 'none'}`);
  }
  for (const w of WARRIOR_IDS) {
    const c = WARRIORS[w].culture;
    assert.ok(ALL_ITEMS.some((it) => it.culture === c && it.tier === 3 && it.kind !== 'perk'), `${w} has tier-3 gear`);
  }
});

/** Steps fights between two builds, calling see(fight, events of the tick) after each tick. */
function watchFights(A, B, n, tag, see) {
  for (let i = 0; i < n; i++) {
    const fight = createFight(A, B, `${tag}:${i}`);
    while (!fight.over) {
      const from = fight.events.length;
      stepFight(fight);
      see(fight, fight.events.slice(from));
    }
  }
}
const withGear = (id, gear) => {
  const b = iconicBuild(id);
  for (const [slot, itemId] of Object.entries(gear)) b.loadout[slot] = itemId ? { id: itemId, q: 1 } : null;
  return b;
};

test('signature effects work in the fight', () => {
  const seen = {};
  const mark = (k) => (seen[k] = (seen[k] ?? 0) + 1);
  // Knockdown: the knocked-down side staggers next tick. Proof: once per piece.
  let down = null;
  watchFights(withGear('samurai', { ranged: 'tanegashima' }), withGear('knight', {}), 150, 'sig:gun', (f, evs) => {
    if (down) {
      const s = evs.find((e) => e.type === 'stagger');
      assert.ok(s && s.who === down, 'knocked down, then staggers');
      down = null;
    }
    for (const e of evs) {
      if (e.knockedDown) {
        mark('knockdown');
        if (!f.over) down = e.who === 'a' ? 'b' : 'a';
      }
      if (e.proof) mark('proof');
    }
    assert.ok(Object.values(f.b.proofLeft).every((n) => n >= 0));
  });
  // Bleed and sunder leave their mark on the target.
  watchFights(withGear('aztec', { main: 'great-macuahuitl' }), withGear('mamluk', {}), 150, 'sig:bleed', (f, evs) => {
    for (const e of evs) {
      const def = e.who === 'a' ? f.b : f.a;
      if (e.bleeding) assert.ok(def.bleedRate >= 1, 'bleeding adds to the bleed rate'), mark('bleed');
    }
  });
  watchFights(withGear('akali', { main: 'gurj' }), withGear('knight', {}), 150, 'sig:sunder', (f, evs) => {
    for (const e of evs) if (e.sundered) assert.ok((e.who === 'a' ? f.b : f.a).wear[e.loc] > 0), mark('sunder');
  });
  // Steady helmets never stun.
  watchFights(withGear('viking', {}), withGear('persian', { head: 'persian-helm' }), 200, 'sig:steady', (f, evs) => {
    for (const e of evs) {
      if (e.type === 'attack' && e.who === 'a' && e.loc === 'head') assert.ok(!e.stunned, 'a steady helmet keeps him on his feet');
      if (e.steadied) mark('steady');
    }
  });
  // First blow without the training.
  watchFights(withGear('maori', { main: 'mere-pounamu' }), withGear('viking', {}), 100, 'sig:first', (f, evs) => {
    for (const e of evs) if (e.firstStrike && e.weapon === 'mere-pounamu') mark('firstBlow');
  });
  for (const k of ['knockdown', 'proof', 'bleed', 'sunder', 'steady', 'firstBlow']) assert.ok(seen[k] > 0, `${k} happens`);

  // Fitted, rank, shield hook and parry in the derived fighter.
  const legion = deriveFighter(withGear('roman', { torso: 'lorica-segmentata' }));
  const plain = deriveFighter(withGear('roman', { torso: null }));
  assert.ok(Math.abs(legion.weight - plain.weight - ITEMS['lorica-segmentata'].weight * 0.5) < 1e-9, 'fitted: half its weight');
  const koa = deriveFighter(withGear('hawaiian', { torso: 'ahu-ula' }));
  assert.ok(Math.abs(koa.mods.defense - deriveFighter(withGear('hawaiian', { torso: null })).mods.defense - ITEMS['ahu-ula'].rank) < 1e-9, 'rank adds defense');
  const zulu = deriveFighter(withGear('zulu', { shield: 'white-shield' }));
  assert.ok(zulu.weapons.filter((w) => w.slot === 'main').every((w) => w.hooksShield === 0.5), 'the white shield hooks');
  const viking = createCombatant(deriveFighter(withGear('viking', { main: 'ulfberht' })), 'a');
  const ulf = viking.f.weapons.find((w) => w.id === 'ulfberht');
  const sword = { ...ulf, parry: undefined };
  const foe = createCombatant(deriveFighter(iconicBuild('knight')), 'b');
  const w = foe.f.weapons[1];
  assert.ok(Math.abs(F.actionDefenseFor(viking, w, 2, 'guard', ulf) - F.actionDefenseFor(viking, w, 2, 'guard', sword) - ulf.parry) < 1e-9);
  assert.equal(F.actionDefenseFor(viking, w, 2, 'attack', ulf), F.actionDefenseFor(viking, w, 2, 'attack', sword), 'parry is only when guarding');
  // Hold off: in hand at polearm and sword range, whatever the action; not at bow range or in the clinch.
  const doppel = createCombatant(deriveFighter(withGear('landsknecht', { main: 'zweihander' })), 'a');
  const zw = doppel.f.weapons.find((x) => x.id === 'zweihander');
  const plainZw = { ...zw, holdOff: undefined };
  for (const [band, want] of [[0, 0], [1, zw.holdOff], [2, zw.holdOff], [3, 0]]) {
    for (const act of ['attack', 'guard', 'advance']) {
      const d = F.actionDefenseFor(doppel, w, band, act, zw) - F.actionDefenseFor(doppel, w, band, act, plainZw);
      assert.ok(Math.abs(d - want) < 1e-9, `hold off at band ${band}, ${act}: ${d}`);
    }
  }
});

test('bots value gear by what it adds in a fight, not by its price', () => {
  const at = (warriorId, kit) => ({ warriorId, loadout: Object.fromEntries(Object.entries(kit).map(([slot, [id, q]]) => [slot, { id, q }])) });
  // Measured in paired fights at round 9: ★ plate beats ★★★ mail by 9 points,
  // a ★★★ ball-headed club beats a ★ trade hatchet by 16.
  const knight = at('knight', { main: ['arming-sword', 1], shield: ['heater-shield', 1], torso: ['mail-hauberk', 3], head: ['mail-coif', 1] });
  assert.ok(gearGain(knight, 'torso', { id: 'plate-cuirass', q: 1 }) > 0, 'plate over ★★★ mail');
  const hau = at('haudenosaunee', { ranged: ['hau-bow', 1], main: ['ball-club', 3], torso: ['hau-slat-armor', 1] });
  assert.ok(gearGain(hau, 'main', { id: 'hau-hatchet', q: 1 }) < 0, '★★★ club over a ★ hatchet');
  // A star on the main weapon is worth more than one on a mail coif.
  assert.ok(gearGain(knight, 'main', { id: 'arming-sword', q: 2 }) > gearGain(knight, 'head', { id: 'mail-coif', q: 2 }));
  assert.ok(gearGain(knight, 'head', { id: 'mail-coif', q: 2 }) > 0);
  assert.ok(gearGain(knight, 'shield', null) < 0, 'a shield is worth having');
  // A gun's shot counts in full, reload aside: at round 12 a ★★★ tüfek
  // beats a ★★★ Turkish bow by 13 points in paired fights.
  const jan = at('janissary', { ranged: ['turkish-bow', 3], main: ['yatagan', 3], shield: ['kalkan', 3], torso: ['dolama', 3] });
  assert.ok(gearGain(jan, 'ranged', { id: 'tufek', q: 3 }) > 0, '★★★ tüfek over a ★★★ bow');
});

test('bots drill only once nothing is left to buy', () => {
  // A thin pool maxes out by round 14 and drills; a deep one is still buying gear at round 6.
  const thin = draftRun('comanche', 14, 'drill-bot', 'greedy');
  assert.ok(maxedOut(thin) && thin.drill > 0, 'a maxed-out bot drills');
  const early = draftRun('knight', 6, 'drill-bot', 'greedy');
  assert.ok(!maxedOut(early) && !early.drill, 'a bot with gear to buy does not');
});

test('a bot with nothing left to buy swaps to gear that wins once it is ★★★', () => {
  // A ★ isizenze is weaker than a ★★★ iklwa, a ★★★ one stronger (by 7
  // points at round 15 in paired fights): Zulu with nothing else to buy
  // make the swap, where they used to drill and keep the iklwa.
  const zulu = { warriorId: 'zulu', loadout: { main: { id: 'iklwa', q: 3 }, ranged: { id: 'isijula', q: 3 }, shield: { id: 'white-shield', q: 3 } } };
  assert.ok(gearGain(zulu, 'main', { id: 'isizenze', q: 1 }) < 0 && gearGain(zulu, 'main', { id: 'isizenze', q: 3 }) > 0);
  const held = Array.from({ length: 10 }, (_, i) => draftBot('zulu', 15, `path${i}`, 'smart').build.loadout.main.id);
  assert.ok(held.filter((id) => id === 'isizenze').length >= 7, held.join(' '));
});

test('run: a frozen shop keeps its offers for one round; rerolling unfreezes', () => {
  const run = Run.createRun('viking', 'freeze');
  Run.buy(run, 0);
  const left = run.shop.filter(Boolean);
  Run.toggleFreeze(run);
  Run.recordResult(run, 'win');
  assert.deepEqual(run.shop.slice(0, left.length), left);
  assert.equal(run.shop.length, Run.RULES.shopSize);
  assert.equal(run.frozen, false);
  Run.toggleFreeze(run);
  Run.reroll(run);
  assert.equal(run.frozen, false);
});

test('run: win and loss streaks pay gold, and old saves migrate', () => {
  const run = Run.createRun('knight', 'streak');
  const income = () => run.lastIncome.streak;
  Run.recordResult(run, 'win');
  assert.equal(income(), 0);
  Run.recordResult(run, 'win');
  assert.equal(income(), 1);
  Run.recordResult(run, 'win');
  assert.equal(run.round, CHAMPION_RULES.lootRounds[0]);
  Run.recordResult(run, 'loss');
  assert.equal(run.streak, 3, 'a champion round leaves the streak alone');
  Run.recordResult(run, 'win');
  assert.equal(income(), 2);
  Run.recordResult(run, 'loss');
  assert.equal(run.streak, -1);
  Run.recordResult(run, 'loss');
  assert.equal(income(), 1, 'loss streaks pay too');
  assert.equal(run.round, CHAMPION_RULES.lootRounds[1]);
  Run.recordResult(run, 'win');
  assert.equal(run.streak, -2);
  Run.recordResult(run, 'draw');
  assert.equal(income(), 0);

  const old = structuredClone(run);
  for (const k of ['market', 'marketSince', 'frozen', 'streak']) delete old[k];
  old.round = 4;
  old.history.push({ round: 3, outcome: 'loss' });
  Run.migrate(old);
  assert.equal(old.market, 2);
  assert.equal(old.marketSince, 4);
  assert.equal(old.frozen, false);
  assert.equal(old.streak, -1);
});

test('run: lives end it; ten wins bring the final champion, who decides the crown', () => {
  const run = Run.createRun('knight', 'life');
  while (run.status === 'shopping') Run.recordResult(run, 'loss');
  assert.equal(run.status, 'lost');
  assert.equal(run.losses, Run.RULES.lives);

  for (const final of ['win', 'loss']) {
    const r = Run.createRun('knight', `crown:${final}`);
    while (r.wins < Run.RULES.winsToFinish) Run.recordResult(r, 'win');
    assert.equal(r.status, 'shopping', 'one more shop before the final');
    assert.equal(r.round, Run.RULES.winsToFinish + CHAMPION_RULES.lootRounds.length + 1);
    const champ = Run.championRound(r);
    assert.equal(champ.kind, 'final');
    assert.equal(champ.id, Run.championsForRun(r).final);
    Run.recordResult(r, final);
    assert.equal(r.status, 'won', 'a 10-win finish either way');
    assert.equal(r.crowned, final === 'win');
    assert.equal(r.lives, Run.RULES.lives);
    assert.equal(r.history.at(-1).champion, champ.id);
    assert.equal(Run.championRound(r), null);
  }
});

test('run: loot rounds put a champion in the rival’s place; a win earns a relic, a loss costs nothing', () => {
  for (const warriorId of WARRIOR_IDS) {
    const c = Run.championsForRun(Run.createRun(warriorId, 'champs'));
    const all = [...c.loot, c.final];
    assert.equal(new Set(all).size, all.length, 'three different champions');
    assert.ok(all.every((id) => CHAMPIONS[id] && CHAMPIONS[id].warriorId !== warriorId), 'never your own warrior');
  }
  for (const c of Object.values(CHAMPIONS)) {
    assert.ok(WARRIORS[c.warriorId], c.id);
    assert.ok(c.note.length > 40, `${c.id} has a historical note`);
    assert.ok(c.relics.every((id) => ITEMS[id]?.kind === 'relic' && !ITEMS[id].econ), `${c.id}'s relic helps in a fight`);
  }

  const run = Run.createRun('viking', 'loot');
  for (let i = 1; i < CHAMPION_RULES.lootRounds[0]; i++) {
    assert.equal(Run.championRound(run), null);
    Run.recordResult(run, 'win');
  }
  const champ = Run.championRound(run);
  assert.deepEqual(champ, { id: Run.championsForRun(run).loot[0], kind: 'loot' });
  const o = opponentForRun(run);
  assert.equal(o.warriorId, CHAMPIONS[champ.id].warriorId);
  assert.equal(o.champion.name, CHAMPIONS[champ.id].name);
  assert.deepEqual(o.build.relics, CHAMPIONS[champ.id].relics);
  const before = structuredClone(run);
  Run.recordResult(run, 'loss');
  assert.equal(run.round, before.round + 1);
  assert.deepEqual([run.wins, run.losses, run.draws, run.lives, run.streak], [before.wins, before.losses, before.draws, before.lives, before.streak]);
  assert.equal(run.discoveries.length, 0);
  assert.ok(!['spoils', 'wound'].includes(run.event?.id), 'no spoils or wound after a champion');

  // The second loot round, won: a relic to choose.
  while (run.round < CHAMPION_RULES.lootRounds[1]) Run.recordResult(run, 'win');
  const champ2 = Run.championRound(run);
  Run.recordResult(run, 'win');
  assert.deepEqual(run.discoveries.map((d) => [d.reason, d.from]), [['champion', champ2.id]]);
  assert.ok(run.discoveries[0].options.every((id) => ITEMS[id].kind === 'relic'));
  assert.equal(run.wins, CHAMPION_RULES.lootRounds[1] - 2, 'champion wins are not run wins');

  // The final champion is a stronger draft with a war prize.
  const fin = championOpponent('x', 13, { id: 'musashi', kind: 'final' });
  assert.equal(fin.build.relics.length, CHAMPIONS.musashi.finalRelics ?? CHAMPION_RULES.finalRelics);
  assert.equal(fin.build.relics[0], 'fight-book');
  // Each champion's own count, signature relic first, no repeats.
  for (const id of Object.keys(CHAMPIONS)) {
    const f = championOpponent('y', 13, { id, kind: 'final' }).build.relics;
    assert.equal(f.length, CHAMPIONS[id].finalRelics ?? CHAMPION_RULES.finalRelics, id);
    assert.equal(new Set(f).size, f.length, id);
  }
});

test('bot drafts produce valid, affordable builds', () => {
  for (let i = 0; i < 50; i++) {
    const { build } = draftBot(WARRIOR_IDS[i % 2], 1 + (i % 10), `bot${i}`, ['smart', 'greedy', 'random'][i % 3], WARRIOR_IDS[i % 5]);
    for (const [slot, e] of Object.entries(build.loadout)) {
      if (!e) continue;
      assert.equal(ITEMS[e.id].slot, slot);
      assert.ok(e.q >= 1 && e.q <= 3);
    }
    assert.ok(build.perks.length <= Run.RULES.maxPerks);
  }
});

const build = (warriorId, kit, perks = [], tactics = {}) => ({ warriorId, loadout: kitToLoadout(kit), perks, tactics });

test('every warrior has at least three reachable synergies, including a signature', () => {
  for (const id of WARRIOR_IDS) {
    const list = synergiesFor(id, WARRIORS[id].culture);
    assert.ok(list.length >= 3, `${id} has ${list.length}`);
    assert.ok(list.some((s) => s.warriors?.includes(id)), `${id} has no signature synergy`);
  }
  for (const s of SYNERGIES) if (s.warriors) for (const w of s.warriors) assert.ok(WARRIORS[w], s.id);
});

test('synergies activate from gear and apply their mods', () => {
  const plain = build('viking', { long: 'viking-spear' });
  const withShield = build('viking', { long: 'viking-spear', shield: 'round-shield' });
  assert.ok(!buildSynergies(plain).find((s) => s.id === 'shield-and-spear').active);
  assert.ok(buildSynergies(withShield).find((s) => s.id === 'shield-and-spear').active);
  const f = deriveFighter(withShield);
  assert.ok(f.synergies.includes('shield-and-spear'));
  assert.ok(f.mods.accuracy > deriveFighter(plain).mods.accuracy, 'accuracy bonus applied');

  const full = build('knight', { head: 'bascinet', torso: 'plate-cuirass', arms: 'vambraces', legs: 'greaves' });
  const kf = deriveFighter(full);
  assert.ok(kf.synergies.includes('full-harness') && kf.synergies.includes('white-harness'));
  assert.ok(kf.armor.torso.coverage > ITEMS['plate-cuirass'].coverage);
});

test('skirmisher depends on carried weight', () => {
  const light = build('aztec', { ranged: 'atlatl', torso: 'ichcahuipilli' });
  const heavy = build('knight', { ranged: 'crossbow', torso: 'plate-cuirass' });
  assert.ok(deriveFighter(light).synergies.includes('skirmisher'));
  assert.ok(!deriveFighter(heavy).synergies.includes('skirmisher'));
  assert.equal(deriveFighter(light).weapons.find((w) => w.id === 'atlatl').ammo, ITEMS.atlatl.ammo + 2);
});

test('footwork and training in armor make a fighter harder to hit', () => {
  // The same light kit: the Zulu's passive is footwork, the Aztec's isn't.
  const dodge = (w, loadout, perks = []) => F.passiveDefense(createCombatant(deriveFighter(build(w, loadout, perks)), 'a'));
  const zulu = deriveFighter(build('zulu', { main: 'iklwa' }));
  assert.ok(zulu.mods.mobility > 0);
  assert.ok(Math.abs(dodge('zulu', { main: 'iklwa' }) - F.FOOTWORK_DODGE * zulu.mods.mobility - dodge('aztec', { main: 'iklwa' }) + WARRIORS.aztec.passive.mods.defense) < 1e-9);
  // Plate erodes dodge; a knight raised in armor keeps more of it.
  const plate = { main: 'arming-sword', head: 'bascinet', torso: 'plate-cuirass', arms: 'vambraces', legs: 'greaves' };
  assert.ok(dodge('knight', plate, ['conditioning']) > dodge('knight', plate));
});

test('shields do nothing in the clinch', () => {
  const c = createCombatant(deriveFighter(build('roman', { main: 'gladius', shield: 'scutum' })), 'a');
  c.action = { type: 'guard' };
  const sword = ITEMS['arming-sword'];
  assert.ok(F.actionDefense(c, sword, 2) > F.actionDefense(c, sword, 3));
  assert.equal(F.shieldInPlay(c, 3), false);
});

test('in the clinch thrusts find gaps more often, and a blow can throw them', () => {
  const dagger = ITEMS['rondel-dagger'];
  const wrestler = createCombatant(deriveFighter(build('knight', { dagger: 'rondel-dagger' }, ['ringen'])), 'a');
  const plain = createCombatant(deriveFighter(build('knight', { dagger: 'rondel-dagger' })), 'b');
  assert.ok(Math.abs(F.gapChance(wrestler, dagger, 3) - F.gapChance(wrestler, dagger, 2) - F.CLINCH.gap) < 1e-9);
  assert.equal(F.throwChance(plain), F.CLINCH.throw);
  // Wrestling adds to the throw (without a dagger, so no Clinch fighter synergy on top).
  const ringen = createCombatant(deriveFighter(build('knight', { main: 'arming-sword' }, ['ringen'])), 'a');
  assert.ok(Math.abs(F.throwChance(ringen) - F.CLINCH.throw - ITEMS.ringen.mods.takedown) < 1e-9);
  assert.ok(F.throwChance(wrestler) > F.throwChance(ringen), 'the Clinch fighter synergy adds more');
  // A thrown fighter loses their next action, and the log says so.
  let thrown = 0;
  for (let i = 0; i < 200; i++) {
    const a = build('knight', { dagger: 'rondel-dagger' }, ['ringen']);
    const r = simulateFight(a, build('viking', { dagger: 'seax' }), `throw-${i}`, { startBand: 3, maxTicks: 3 });
    const ev = r.events.find((e) => e.thrown);
    if (!ev) continue;
    thrown++;
    assert.equal(ev.band, 3);
    if (r.ticks > ev.t) assert.ok(r.events.some((e) => e.type === 'stagger' && e.t === ev.t + 1 && e.who !== ev.who));
    assert.ok(formatLog(r).some((line) => line.includes('Thrown to the ground!')));
  }
  assert.ok(thrown > 0, 'expected some throws');
});

test('pilum blocked by a shield fouls it', () => {
  const roman = build('roman', { ranged: 'pilum' }, [], { range: 'hold' });
  const viking = build('viking', { long: 'viking-spear', shield: 'round-shield' }, [], { tempo: 'patient' });
  let fouled = 0;
  for (let i = 0; i < 300; i++) {
    const r = simulateFight(roman, viking, `foul-${i}`, { maxTicks: 4 });
    const ev = r.events.find((e) => e.fouled);
    if (ev) {
      fouled++;
      assert.equal(ev.outcome, 'blocked');
      assert.ok(!r.events.some((e) => e.type === 'attack' && e.who === 'b' && e.t > ev.t && e.outcome === 'blocked'));
    }
  }
  assert.ok(fouled > 0, 'expected some fouled shields');
});

test('obsidian chips on metal and loses damage', () => {
  const aztec = build('aztec', { main: 'macuahuitl' }, [], { tempo: 'relentless', range: 'press' });
  const knight = build('knight', { torso: 'plate-cuirass', head: 'bascinet', arms: 'vambraces', legs: 'greaves' });
  const r = simulateFight(aztec, knight, 'chip', { startBand: 2 });
  assert.ok(r.events.some((e) => e.chipped), 'expected chipping');
  const vsCloth = build('samurai', { torso: 'do-maru' });
  assert.equal(MATERIALS.padded.metal, false);
  assert.equal(MATERIALS.plate.metal, true);
  const r2 = simulateFight(aztec, build('aztec', { torso: 'ichcahuipilli' }), 'nochip', { startBand: 2 });
  assert.ok(!r2.events.some((e) => e.chipped), 'cloth should not chip obsidian');
  assert.ok(vsCloth);
});

test('interest rewards banking gold, capped', () => {
  assert.equal(Run.interestFor(4), 0);
  assert.equal(Run.interestFor(10), 2);
  assert.equal(Run.interestFor(99), Run.RULES.interestMax);
  const run = Run.createRun('spartan', 'interest');
  run.gold = 12;
  Run.nextRound(run);
  assert.equal(run.gold, 12 + Run.RULES.goldPerRound + 2);
  assert.deepEqual(run.lastIncome, { base: Run.RULES.goldPerRound, interest: 2, streak: 0, plunder: 0 });
});

test('fights emit one tick snapshot per tick for the HUD', () => {
  const r = simulateFight(iconicBuild('viking'), iconicBuild('aztec'), 'hud');
  const ticks = r.events.filter((e) => e.type === 'tick');
  assert.equal(ticks.length, r.ticks);
  for (const tk of ticks) assert.ok(tk.band >= 0 && tk.band <= 3 && tk.a.blood >= 0 && tk.b.blood >= 0);
});

// ── AI and stepping ──────────────────────────────────────

const drafted = (i, round = 6) => [
  draftBot(WARRIOR_IDS[i % 6], round, `ai:${i}:A`).build,
  draftBot(WARRIOR_IDS[(i * 5 + 1) % 6], round, `ai:${i}:B`).build,
];

test('stepping a fight tick by tick gives the same result as simulateFight', () => {
  for (let i = 0; i < 20; i++) {
    const [A, B] = drafted(i);
    const fight = createFight(A, B, `step:${i}`);
    while (!fight.over) stepFight(fight);
    assert.deepEqual(fightResult(fight), simulateFight(A, B, `step:${i}`));
  }
});

test('a cloned fight plays out without touching the original', () => {
  const [A, B] = drafted(3);
  const fight = createFight(A, B, 'clone');
  for (let t = 0; t < 4 && !fight.over; t++) stepFight(fight);
  const before = JSON.stringify([fight.a, fight.b, fight.band, fight.t]);
  const copy = cloneFight(fight, 'rollout');
  while (!copy.over) stepFight(copy, { a: { type: 'guard' } });
  assert.equal(JSON.stringify([fight.a, fight.b, fight.band, fight.t]), before);
  while (!fight.over) stepFight(fight);
  assert.deepEqual(fightResult(fight).winner, simulateFight(A, B, 'clone').winner);
});

test('the AI decides without mutating either fighter', () => {
  for (let i = 0; i < 10; i++) {
    const [A, B] = drafted(i);
    const fight = createFight(A, B, `pure:${i}`);
    for (let t = 0; t < 3 && !fight.over; t++) stepFight(fight);
    if (fight.over) continue;
    const before = JSON.stringify([fight.a, fight.b]);
    decide(fight.a, fight.b, fight.band, createRng('x'));
    assert.equal(JSON.stringify([fight.a, fight.b]), before);
  }
});

test('fighters build up habits the opponent can read', () => {
  const [A, B] = drafted(1);
  const fight = createFight(A, B, 'habits');
  while (!fight.over) stepFight(fight);
  for (const c of [fight.a, fight.b]) assert.ok(c.habits.attacks <= c.habits.chances);
  assert.ok(fight.a.habits.chances + fight.b.habits.chances > 0);
});

test('two-handed blows beat a shield and parry when guarding', () => {
  const c = createCombatant(deriveFighter(build('viking', { main: 'viking-sword', shield: 'round-shield' })), 'a');
  const oneHand = ITEMS['arming-sword'];
  const twoHand = ITEMS['dane-axe'];
  const close = 2;
  const vs = (w) => F.actionDefenseFor(c, w, close, 'guard', ITEMS['viking-sword']);
  assert.ok(vs(twoHand) < vs(oneHand), 'a shield stops less of a two-handed blow');
  // Holding the two-hander drops the shield, but it parries better than nothing.
  assert.equal(F.shieldInPlay(c, close, twoHand), false);
  const bare = createCombatant(deriveFighter(build('viking', { main: 'viking-sword' })), 'b');
  assert.ok(
    F.actionDefenseFor(bare, oneHand, close, 'guard', twoHand) > F.actionDefenseFor(bare, oneHand, close, 'guard', ITEMS['viking-sword']),
    'two-handed parry applies',
  );
});

test('a fighter with a shield guards with a one-handed weapon in hand', () => {
  let guards = 0;
  for (let i = 0; i < 40; i++) {
    const A = build('knight', { long: 'poleaxe', main: 'arming-sword', shield: 'heater-shield', torso: 'mail-hauberk' });
    const [, B] = drafted(i);
    const fight = createFight(A, B, `guard:${i}`);
    while (!fight.over) {
      // Against a rider (data/mounts.js), a polearm braced for the charge is right too.
      const rider = !!fight.b.mount;
      stepFight(fight);
      // Once a pilum has fouled the shield, keeping the two-hander for its parry is right.
      if (fight.a.action.type === 'guard' && !fight.a.shieldFouled && !rider) {
        guards++;
        assert.equal(fight.a.action.ready.hands, 1);
      }
    }
  }
  assert.ok(guards > 0, 'some guards happened');
});

test('draft: each seat gets a different warrior, deterministic per seed', () => {
  for (let k = 0; k < 40; k++) {
    const d = Lobby.createDraft(`draft-${k}`);
    assert.equal(Lobby.onTheClock(d), Lobby.PLAYER, 'bots pick up to the player');
    assert.equal(Object.keys(d.picks).length, d.order.indexOf(Lobby.PLAYER));
    const free = Lobby.available(d);
    const taken = Object.values(d.picks);
    if (taken.length) assert.deepEqual(Lobby.pick(d, taken[0]), { ok: false, error: 'Already taken.' });
    assert.deepEqual(Lobby.pick(d, free[free.length - 1]), { ok: true });
    assert.ok(Lobby.isDone(d));
    assert.deepEqual(Lobby.pick(d, free[0]), { ok: false, error: 'Not your pick.' });
    assert.equal(new Set(Object.values(d.picks)).size, 6);
    assert.equal(d.offered.length, Math.min(Lobby.OFFERED, WARRIOR_IDS.length));
    for (const w of Object.values(d.picks)) assert.ok(d.offered.includes(w));
    const again = Lobby.createDraft(`draft-${k}`);
    Lobby.pick(again, free[free.length - 1]);
    assert.deepEqual(again, d);
  }
});

test('draft: the player picks at every position over many seeds', () => {
  const seen = new Set();
  for (let k = 0; k < 200; k++) seen.add(Lobby.createDraft(`pos-${k}`).order.indexOf(Lobby.PLAYER));
  assert.equal(seen.size, 6);
});

test("lobby run: rivals cycle in pick order, never the player's warrior, and grow", () => {
  const d = Lobby.createDraft('lobby-run');
  Lobby.pick(d, Lobby.available(d)[0]);
  const run = Lobby.startRun(d);
  assert.equal(run.lobby.rivals.length, 5);
  const met = [];
  for (let round = 1; met.length < 10; round++) {
    run.round = round;
    const o = opponentForRun(run);
    assert.notEqual(o.warriorId, run.warriorId);
    if (CHAMPION_RULES.lootRounds.includes(round)) assert.ok(o.champion, 'a champion at the loot rounds');
    else met.push(o.seat);
  }
  assert.deepEqual(met.slice(0, 5), run.lobby.rivals.map((r) => r.seat));
  assert.deepEqual(met.slice(5), met.slice(0, 5));
  // The same rival later is the same bot with more rounds of shopping.
  const rival = run.lobby.rivals[0];
  const early = rivalOpponent(run.seed, rival, 1);
  const late = rivalOpponent(run.seed, rival, 6);
  assert.equal(early.personality, late.personality);
  assert.deepEqual(early.build.tactics, late.build.tactics);
});

test('runs without a lobby keep random opponents', () => {
  const run = Run.createRun('knight', 'no-lobby');
  assert.equal(run.lobby, undefined);
  assert.ok(WARRIOR_IDS.includes(opponentForRun(run).warriorId));
});

test('arenas: round 1 is the open field, later rounds follow the seed', async () => {
  const { arenaFor } = await import('../src/engine/arena.js');
  const { ARENA_IDS } = await import('../src/data/arenas.js');
  assert.equal(arenaFor('any', 1), 'open-field');
  const picks = Array.from({ length: 40 }, (_, r) => arenaFor('arena-seed', r + 2));
  assert.deepEqual(picks, Array.from({ length: 40 }, (_, r) => arenaFor('arena-seed', r + 2)), 'deterministic');
  const { ARENAS } = await import('../src/data/arenas.js');
  for (const id of ARENA_IDS.filter((a) => a !== 'open-field')) assert.equal(picks.includes(id), ARENAS[id].weight > 0, `${id} comes up only if drawn`);
});

test('arenas change the fighters and are recorded in the result', () => {
  const janissary = build('janissary', { ranged: 'tufek', main: 'kilij' });
  const dry = deriveFighter(janissary).weapons.find((w) => w.id === 'tufek');
  const wet = deriveFighter(janissary, 'rain').weapons.find((w) => w.id === 'tufek');
  assert.ok(wet.misfire > dry.misfire, 'rain raises misfire');
  assert.ok(deriveFighter(janissary, 'mud').weightMult > deriveFighter(janissary).weightMult, 'mud makes weight cost more');
  assert.ok(deriveFighter(janissary, 'heat').staminaMax < deriveFighter(janissary).staminaMax, 'heat lowers stamina');
  const r = simulateFight(janissary, janissary, 'arena-result', { arena: 'night' });
  assert.equal(r.arena, 'night');
  assert.equal(simulateFight(janissary, janissary, 'arena-result').arena, undefined, 'no arena, no field');
  assert.throws(() => deriveFighter(janissary, 'swamp'));
});

test('battle orders: paid when issued, refunded when changed, spent by the fight', async () => {
  const { ORDERS } = await import('../src/data/orders.js');
  const run = Run.createRun('mongol', 'orders');
  run.gold = 10;
  assert.equal(Run.setOrder(run, 'night-raid').ok, true);
  assert.equal(run.gold, 10 - ORDERS['night-raid'].cost);
  assert.equal(Run.toBuild(run).order, 'night-raid');
  // Changing it refunds the old one; withdrawing refunds it too.
  assert.equal(Run.setOrder(run, 'scouts').ok, true);
  assert.equal(run.gold, 10 - ORDERS.scouts.cost);
  assert.equal(Run.setOrder(run, null).ok, true);
  assert.equal(run.gold, 10);
  assert.equal(Run.toBuild(run).order, undefined);
  assert.equal(Run.setOrder(run, 'nonsense').ok, false);
  run.gold = 2;
  assert.equal(Run.setOrder(run, 'ambush').ok, false, 'not enough gold');
  // Stakes need a ranged weapon.
  const melee = Run.createRun('mongol', 'orders-melee');
  melee.loadout.ranged = null;
  assert.match(Run.setOrder(melee, 'stakes').error, /ranged/);
  // The fight spends it, and the round's history records it.
  run.gold = 10;
  Run.setOrder(run, 'scouts');
  Run.recordResult(run, 'win');
  assert.equal(run.order, null);
  assert.equal(run.history.at(-1).order, 'scouts');
  assert.equal(Run.migrate({ ...structuredClone(run), order: undefined }).order, null);
});

test('battle orders change the fight: opening range, the foe, the battlefield, the log', () => {
  const a = iconicBuild('mongol');
  const b = iconicBuild('knight');
  const opening = (fa, fb) => createFight(fa, fb, 's', { arena: 'rain' });
  assert.equal(opening(a, b).band, 0);
  assert.equal(opening({ ...a, order: 'ambush' }, b).band, 2, 'an ambush opens at sword range');
  assert.equal(opening(a, { ...b, order: 'ambush' }).band, 2, 'either side may lay it');
  const raid = opening({ ...a, order: 'night-raid' }, b);
  assert.equal(raid.b.f.staminaMax, opening(a, b).b.f.staminaMax - 20, 'a night raid tires the foe');
  assert.equal(raid.a.f.staminaMax, opening(a, b).a.f.staminaMax);
  const ground = opening(a, { ...b, order: 'choose-ground' });
  assert.equal(ground.arena, 'open-field', 'choosing the ground replaces the battlefield');
  assert.equal(ground.a.f.mods.rangedAccuracy, deriveFighter(a, 'open-field').mods.rangedAccuracy);
  assert.equal(createFight(a, { ...b, order: 'choose-ground' }, 's').arena, null, 'no battlefield to replace in round 1');
  const fury = deriveFighter({ ...a, order: 'battle-fury' });
  assert.ok(Math.abs(fury.mods.power - deriveFighter(a).mods.power - 0.1) < 1e-9);
  assert.throws(() => deriveFighter({ ...a, order: 'nonsense' }), /Unknown order/);
  const r = simulateFight({ ...a, order: 'scouts' }, b, 'log');
  assert.deepEqual(r.events[0], { t: 0, type: 'order', who: 'a', order: 'scouts' });
  assert.match(formatLog(r)[0], /sent scouts ahead/);
  assert.deepEqual(simulateFight({ ...a, order: 'scouts' }, b, 'log'), r, 'still deterministic');
});

test('rival bots issue fitting battle orders when they have the gold', async () => {
  const { ORDERS } = await import('../src/data/orders.js');
  const { styleOf } = await import('../src/engine/bot.js');
  const issued = { greedy: 0, smart: 0 };
  for (let i = 0; i < 300; i++) {
    const foe = WARRIOR_IDS[(i * 7) % WARRIOR_IDS.length];
    for (const personality of ['greedy', 'smart']) {
      const { build } = draftBot(WARRIOR_IDS[i % WARRIOR_IDS.length], 3 + (i % 8), `bot-orders-${i}`, personality, foe);
      if (!build.order) continue;
      issued[personality]++;
      const { bot } = ORDERS[build.order];
      assert.ok(bot, `${build.order} isn't for bots`);
      if (bot.mine !== 'any') assert.equal(bot.mine, build.loadout.ranged ? 'ranged' : 'melee');
      if (personality === 'smart' && bot.foe !== 'any') assert.equal(bot.foe, styleOf(foe), 'smart bots order for the matchup');
    }
  }
  assert.ok(issued.greedy > 30 && issued.smart > issued.greedy, `orders issued: ${JSON.stringify(issued)}`);
});

test('rival bots read the build you last fought with', async () => {
  const { shownBy, styleOf } = await import('../src/engine/bot.js');
  const run = Run.createRun('mongol', 'shown');
  assert.equal(shownBy(run), 'mongol', 'before your first fight, only your warrior');
  assert.equal(styleOf('mongol'), 'ranged', "read from the Mongol's starting kit");
  assert.equal(styleOf('knight'), 'melee');
  assert.ok(Run.sellSlot(run, 'ranged').ok);
  Run.recordResult(run, 'win');
  assert.equal(run.history[0].style, 'melee');
  assert.deepEqual(shownBy(run), { style: 'melee' });
  assert.equal(styleOf(shownBy(run)), 'melee');
});

test('smart bots bank gold for interest, then spend it down', async () => {
  const { BOT_RULES } = await import('../src/data/bots.js');
  const { bankTarget, draftRun } = await import('../src/engine/bot.js');
  const avg = (personality, rounds) => {
    let gold = 0;
    for (let i = 0; i < 60; i++) gold += draftRun(WARRIOR_IDS[i % WARRIOR_IDS.length], rounds, `bank-${i}`, personality).gold;
    return gold / 60;
  };
  const banking = BOT_RULES.spendFrom - 1;
  assert.ok(avg('smart', banking) > 8, `smart bots bank (${avg('smart', banking)}g)`);
  assert.ok(avg('greedy', banking) < 3, 'greedy bots spend it all');
  assert.ok(avg('smart', BOT_RULES.spendFrom) < avg('smart', banking) / 2, 'and smart bots spend the bank down');
  const run = draftRun('viking', BOT_RULES.openRounds, 'bank-open', 'smart');
  assert.equal(bankTarget(run), 0, 'no bank in the opening rounds');
  // A bot's build doesn't depend on whether its last round is played out:
  // the same rival met later has grown from the build you saw.
  const early = draftBot('roman', 6, 'grow', 'smart', 'mongol').build;
  const later = draftBot('roman', 9, 'grow', 'smart', 'mongol').build;
  assert.ok(Object.values(early.loadout).filter(Boolean).length <= Object.values(later.loadout).filter(Boolean).length);
});

test('unlocks: you start with the first twelve and recruit a warrior by beating it twice', () => {
  const p = Unlocks.createProfile();
  assert.deepEqual(p.unlocked, UNLOCK_RULES.starting);
  assert.equal(Unlocks.lockedIds(p).length, WARRIOR_IDS.length - UNLOCK_RULES.starting.length);
  assert.equal(Unlocks.recordFight(p, 'gladiator', 'loss'), null);
  assert.equal(Unlocks.recordFight(p, 'gladiator', 'draw'), null);
  assert.equal(Unlocks.recordFight(p, 'gladiator', 'win', 's1'), null);
  assert.deepEqual(Unlocks.recruitProgress(p, 'gladiator'), { wins: 1, need: 2, recruited: false });
  assert.equal(Unlocks.recordFight(p, 'samurai', 'win'), null, 'already on your roster');
  assert.equal(Unlocks.recordFight(p, 'gladiator', 'win', 's2'), 'gladiator');
  assert.ok(Unlocks.isUnlocked(p, 'gladiator'));
  assert.equal(p.recruitedIn.gladiator, 's2');
  assert.deepEqual(p.unlocked, WARRIOR_IDS.filter((w) => p.unlocked.includes(w)), 'kept in roster order');
  assert.equal(p.wins.gladiator, undefined);
  // Saves: unknown warriors dropped, the starting roster always in.
  const m = Unlocks.migrateProfile({ version: 1, unlocked: ['inca', 'nobody'], wins: { inca: 1, maori: 1.0 } });
  assert.ok(m.unlocked.includes('inca') && !m.unlocked.includes('nobody') && m.unlocked.includes('samurai'));
  assert.deepEqual(m.wins, { maori: 1 });
  assert.deepEqual(Unlocks.migrateProfile('junk'), Unlocks.createProfile());
});

test('unlocks: a draft always leaves you a warrior you have recruited', () => {
  const roster = UNLOCK_RULES.starting;
  let swapped = 0;
  for (let i = 0; i < 400; i++) {
    const d = Lobby.createDraft(`unlock-draft-${i}`, roster);
    const all = Lobby.createDraft(`unlock-draft-${i}`);
    assert.ok(d.offered.filter((w) => roster.includes(w)).length >= UNLOCK_RULES.draftMinOpen);
    assert.deepEqual(d.locked ?? [], d.offered.filter((w) => !roster.includes(w)));
    if (d.offered.join() !== all.offered.join()) swapped++;
    else assert.deepEqual({ ...d, locked: undefined }, { ...all, locked: undefined }, 'unchanged when nothing needs swapping');
    const mine = Lobby.pickable(d);
    assert.ok(mine.length >= 1 && mine.every((w) => roster.includes(w)));
    const locked = Lobby.available(d).find((w) => d.locked?.includes(w));
    if (locked) assert.equal(Lobby.pick(d, locked).ok, false);
    assert.ok(Lobby.pick(d, mine[0]).ok);
  }
  assert.ok(swapped > 0 && swapped < 400, `swapped ${swapped}`);
  assert.equal(Lobby.createDraft('x', WARRIOR_IDS).locked, undefined);
  assert.deepEqual(Lobby.createDraft('x', WARRIOR_IDS), Lobby.createDraft('x'), 'everyone recruited: the draft as before');
});

test('achievements: earned once, in the run where they happen, and kept in the profile', () => {
  const p = Unlocks.createProfile();
  assert.deepEqual([p.achievements, p.finishedWith], [{}, []]);
  const run = Run.createRun('viking', 'ach');
  assert.deepEqual(Achievements.checkAchievements(p, run), [], 'nothing yet');
  // A market rush: the top tier by round 3.
  for (let i = 0; i < 3; i++) {
    assert.ok(Run.upgradeMarket(run).ok);
    Run.recordResult(run, 'win');
  }
  assert.deepEqual(Achievements.checkAchievements(p, run), ['rare-goods']);
  assert.equal(p.achievements['rare-goods'], 'ach');
  // A quick win, and the streak it extends (champion rounds don't count).
  while (run.streak < ACHIEVEMENT_RULES.streak - 1) Run.recordResult(run, 'win');
  const fight = { outcome: 'win', blood: 60, ticks: ACHIEVEMENT_RULES.swiftTicks };
  Run.recordResult(run, 'win');
  run.gold = 0;
  assert.deepEqual(Achievements.checkAchievements(p, run, fight), ['first-blood', 'swift', 'on-a-roll']);
  assert.deepEqual(Achievements.checkAchievements(p, run, fight), [], 'each is earned once');
  // The run ends: the warrior counts towards Five banners.
  run.status = 'won';
  run.daily = '2026-12-03';
  assert.deepEqual(Achievements.checkAchievements(p, run), ['ten-wins', 'flawless', 'days-work']);
  assert.deepEqual(p.finishedWith, ['viking']);
  assert.deepEqual(Achievements.achievementProgress(p, 'five-banners'), { have: 1, need: ACHIEVEMENT_RULES.warriors });
  // Recruiting shows up at the next check.
  Unlocks.recordFight(p, 'gladiator', 'win');
  Unlocks.recordFight(p, 'gladiator', 'win');
  assert.deepEqual(Achievements.checkAchievements(p, Run.createRun('knight', 'ach2')), ['new-blood']);
  // Saved and loaded: known achievements stay, unknown ones go.
  const saved = JSON.parse(JSON.stringify({ ...p, achievements: { ...p.achievements, bogus: 'x' }, finishedWith: ['viking', 'nobody'] }));
  const back = Unlocks.migrateProfile(saved);
  assert.deepEqual(Object.keys(back.achievements), ACHIEVEMENT_IDS.filter((id) => id in p.achievements), 'in list order');
  assert.deepEqual(back.finishedWith, ['viking']);
});

test('achievements: champions, close calls and a whole run played by a bot', () => {
  const p = Unlocks.createProfile();
  const earned = [];
  const run = playRun('ach:bot', 'smart', null, {
    onShop: (r) => earned.push(...Achievements.checkAchievements(p, r)),
    onFight: (r, f) => earned.push(...Achievements.checkAchievements(p, r, f)),
  });
  assert.notEqual(run.status, 'shopping', 'the run ended');
  assert.ok(earned.includes('first-blood'));
  assert.equal(new Set(earned).size, earned.length, 'nothing twice');
  for (const id of earned) assert.equal(p.achievements[id], run.seed);
  // Champions: a win in a champion's round.
  const c = Run.createRun('samurai', 'ach:champ');
  c.round = CHAMPION_RULES.lootRounds[0];
  Run.recordResult(c, 'win');
  const q = Unlocks.createProfile();
  assert.deepEqual(Achievements.checkAchievements(q, c, { outcome: 'win', blood: 100, ticks: 9 }), ['first-blood', 'champions-bane', 'unscathed']);
  assert.deepEqual(Achievements.checkAchievements(Unlocks.createProfile(), c, { outcome: 'win', blood: 4, ticks: 9 }),
    ['first-blood', 'by-a-hair', 'champions-bane']);
});

test('fight codes: a run fight comes back from its code and plays out the same', () => {
  const a = draftBot('viking', 6, 'code-a', 'smart').build;
  a.tactics.switch = { when: 'hurt', then: { range: 'hold' } };
  a.wounds = { arms: 1 };
  const b = draftBot('aztec', 6, 'code-b').build;
  const fight = { a, b, seed: 'code|seed:100%', arena: 'rain', names: { a: 'Your Viking', b: 'Rival Jaguar Warrior' }, round: 6 };
  const code = encodeFight(fight);
  assert.match(code, /^FOD-[A-Za-z0-9_-]+$/);
  const d = decodeFight(` ${code.slice(0, 20)}
${code.slice(20)} `);
  assert.ok(d.ok && d.sameRules);
  assert.deepEqual(d.fight, fight);
  const opts = (f) => ({ arena: f.arena, names: f.names });
  assert.deepEqual(simulateFight(d.fight.a, d.fight.b, d.fight.seed, opts(d.fight)), simulateFight(a, b, fight.seed, opts(fight)));
  assert.equal(decodeFight('FOD-' + code.slice(4, 30)).ok, false);
  assert.equal(decodeFight('nonsense').ok, false);
});

test('build codes: a build comes back from its code, and a duel is the same fight from either side', () => {
  const a = draftBot('viking', 6, 'duel-a', 'smart').build;
  a.tactics.switch = { when: 'hurt', then: { range: 'hold' } };
  const b = draftBot('aztec', 8, 'duel-b').build;
  const codeA = encodeBuild({ build: a, name: 'Ragnar | 100%', round: 6 });
  const codeB = encodeBuild({ build: b, round: 8 });
  assert.match(codeA, /^DUEL-[A-Za-z0-9_-]+$/);
  const d = decodeBuild(`  ${codeA.slice(0, 15)}
${codeA.slice(15)}`);
  assert.ok(d.ok && d.sameRules);
  assert.deepEqual(d.entry, { build: a, name: 'Ragnar | 100%', round: 6 });
  assert.deepEqual(decodeBuild(codeB).entry.name, null);
  const one = duelFight(codeA, codeB);
  const two = duelFight(codeB, ` ${codeA} `);
  assert.ok(one.ok && one.sameRules);
  assert.deepEqual(one, two);
  assert.equal(one.fight.round, 8);
  assert.match(one.fight.seed, /^duel:/);
  assert.notEqual(one.fight.arena, null);
  const names = [one.fight.names.a, one.fight.names.b].sort();
  assert.deepEqual(names, ['Jaguar Warrior', 'Ragnar | 100%'].sort());
  // A duel plays like any fight, so its fight code watches it again.
  assert.deepEqual(decodeFight(encodeFight(one.fight)).fight, one.fight);
  assert.equal(duelFight(codeA, codeA).ok, false);
  assert.equal(duelFight(codeA, 'FOD-abc').ok, false);
  assert.equal(decodeBuild('DUEL-' + codeA.slice(5, 20)).ok, false);
});

test('run: battle supplies last one fight, ride in the build and its codes, and are logged', () => {
  const run = Run.createRun('viking', 'supplies');
  run.log = [];
  const gold = run.gold;
  assert.ok(Run.buySupply(run, 'whetstone').ok);
  assert.equal(Run.buySupply(run, 'whetstone').ok, false, 'one of each');
  assert.ok(Run.buySupply(run, 'hot-meal').ok);
  assert.equal(Run.buySupply(run, 'armor-laces').ok, false, 'two at most');
  assert.equal(run.gold, gold - 2);
  const build = Run.toBuild(run);
  assert.deepEqual(build.supplies, ['whetstone', 'hot-meal']);
  const fight = { a: build, b: Run.toBuild(Run.createRun('aztec', 'x')), seed: 's', arena: null, names: null, round: 1 };
  assert.deepEqual(decodeFight(encodeFight(fight)).fight.a.supplies, ['whetstone', 'hot-meal']);
  assert.equal(decodeFight(encodeFight(fight)).fight.b.supplies, undefined, 'no ninth field without supplies');
  assert.notDeepEqual(simulateFight(build, fight.b, 's'), simulateFight({ ...build, supplies: [] }, fight.b, 's'));
  assert.ok(Run.dropSupply(run, 'whetstone').ok);
  assert.equal(run.gold, gold - 1, 'unpacked for a full refund');
  Run.recordResult(run, 'win');
  assert.equal(run.supplies, undefined, 'the fight spends them');
  assert.deepEqual(run.history.at(-1).supplies, ['hot-meal']);
  assert.deepEqual(run.log.filter((op) => op[0] !== 'fight'), [['buySupply', 'whetstone'], ['buySupply', 'hot-meal'], ['dropSupply', 'whetstone']]);
});

test('run: a war council costs councilCost once a round, and is logged', () => {
  const run = Run.createRun('roman', 'council');
  run.log = [];
  const gold = run.gold;
  assert.ok(Run.council(run).ok);
  assert.equal(run.gold, gold - Run.RULES.councilCost);
  assert.equal(Run.council(run).ok, false, 'twice in a round');
  Run.recordResult(run, 'win');
  assert.ok(Run.council(run).ok, 'a new round, a new council');
  run.gold = 0;
  Run.recordResult(run, 'win');
  if (run.gold < Run.RULES.councilCost) assert.equal(Run.council(run).ok, false);
  assert.deepEqual(run.log.filter((op) => op[0] === 'council'), [['council'], ['council']]);
});

test('run: every spoilsEvery wins, the beaten build’s gear is on offer at spoilsPrice', () => {
  const run = Run.createRun('roman', 'spoils');
  const beaten = { warriorId: 'viking', loadout: { main: { id: 'bearded-axe', q: 2 }, shield: { id: 'round-shield', q: 1 }, head: null }, perks: [] };
  Run.recordResult(run, 'win', {}, beaten);
  assert.equal(run.discoveries.length, 0, 'not after the first win');
  Run.recordResult(run, 'win', {}, beaten);
  const d = run.discoveries[0];
  assert.equal(d.reason, 'spoils');
  assert.equal(d.from, 'viking');
  assert.deepEqual([...d.options].sort(), ['bearded-axe', 'round-shield']);
  assert.deepEqual(d.costs, d.options.map((id) => Math.ceil(ITEMS[id].cost * Run.RULES.spoilsPrice)));
  run.gold = 0;
  assert.equal(Run.pickDiscovery(run, 0).ok, false, 'spoils cost gold');
  run.gold = 20;
  const id = d.options[0];
  assert.ok(Run.pickDiscovery(run, 0).ok);
  assert.equal(run.loadout[ITEMS[id].slot].id, id);
  Run.recordResult(run, 'win');
  Run.recordResult(run, 'win');
  assert.ok(run.discoveries.every((x) => x.reason !== 'spoils'), 'no beaten build, no spoils');
});

test('verify: a logged run replays from its seed to the same run, and a doctored log does not', () => {
  for (const seed of ['verify:1', 'verify:2', 'verify:3']) {
    const run = playRun(seed, 'smart', null, { log: true });
    assert.ok(run.log.length > 20);
    assert.ok(run.log.some((op) => op[0] === 'fight') && run.log.some((op) => op[0] === 'buy'));
    const claim = { seed: run.seed, unlocked: null, warriorId: run.warriorId, log: run.log };
    const r = replayRun(claim);
    assert.ok(r.ok, r.error);
    const { log: _, ...want } = run;
    const { log: __, ...got } = r.run;
    assert.deepEqual(got, want);
  }
  const run = playRun('verify:4', 'smart', null, { log: true });
  const claim = { seed: run.seed, unlocked: null, warriorId: run.warriorId, log: run.log };
  const flip = { win: 'loss', loss: 'win', draw: 'win' };
  const fights = run.log.map((op, i) => [op, i]).filter(([op]) => op[0] === 'fight');
  const [op, at] = fights[1];
  const lie = structuredClone(run.log);
  lie[at] = ['fight', flip[op[1]]];
  assert.equal(replayRun({ ...claim, log: lie }).at, at);
  const rich = structuredClone(run.log);
  rich.splice(fights[0][1], 0, ['drill'], ['drill'], ['drill']);
  assert.equal(replayRun({ ...claim, log: rich }).ok, false);
  assert.equal(replayRun({ ...claim, log: [['cheat']] }).ok, false);
  assert.equal(replayRun({ ...claim, seed: 'other' }).ok, false);
});

test('ghosts: a ghost in the run takes the rival’s place, but never a champion’s', () => {
  const ghostBuild = draftBot('mongol', 3, 'ghost:mongol', 'smart').build;
  const ghosts = { 2: { id: 'g1', name: 'Temujin', code: encodeBuild({ build: ghostBuild, name: 'Temujin', round: 2 }) }, 4: { id: 'g2', code: encodeBuild({ build: ghostBuild }) } };
  const r = Run.createRun('viking', 'ghost:run', { order: ['you', 'r1'], rivals: [{ seat: 'r1', warriorId: 'zulu' }] });
  r.ghosts = ghosts;
  assert.equal(opponentForRun(r).warriorId, 'zulu');
  r.round = 2;
  const g = opponentForRun(r);
  assert.deepEqual([g.warriorId, g.personality, g.ghost.name, g.seat], ['mongol', 'ghost', 'Temujin', 'r1']);
  assert.deepEqual(g.build, ghostBuild);
  r.round = 4;
  assert.equal(opponentForRun(r).personality, 'champion');
  r.ghosts[5] = { id: 'bad', code: 'DUEL-xyz' };
  r.round = 5;
  assert.equal(opponentForRun(r).warriorId, 'zulu');
});

test('heroic: each level adds its handicap, a crown unlocks the next, and runs replay at their level', async () => {
  const { HEROIC_LEVELS, MAX_HEROIC } = await import('../src/data/heroic.js');
  assert.equal(HEROIC_LEVELS.length, MAX_HEROIC);
  const plain = Run.createRun('viking', 'h:1');
  assert.equal(plain.heroic, undefined, 'Heroic 0 leaves runs as they were');
  const top = Run.createRun('viking', 'h:1', null, MAX_HEROIC);
  assert.equal(top.heroic, MAX_HEROIC);
  assert.equal(top.gold, Run.RULES.startGold - 3);
  assert.equal(top.lives, Run.RULES.lives - 1);
  assert.equal(Run.rerollCost(top), Run.RULES.rerollCost + 1);
  assert.equal(Run.marketPrice(top), Run.RULES.marketCosts[2] + 2);
  assert.equal(Run.interestMax(top), Run.RULES.interestMax - 1);
  assert.equal(Run.createRun('viking', 'h:1', null, 99).heroic, MAX_HEROIC, 'levels are clamped');
  // Levels unlock one at a time, from crowns.
  const p = Unlocks.createProfile();
  assert.equal(Unlocks.heroicOf(p), 0);
  assert.equal(Unlocks.recordCrown(p, { crowned: false }), null);
  assert.equal(Unlocks.recordCrown(p, { crowned: true }), 1);
  assert.equal(Unlocks.recordCrown(p, { crowned: true }), null, 'a second Heroic 0 crown unlocks nothing new');
  assert.equal(Unlocks.recordCrown(p, { crowned: true, heroic: 1 }), 2);
  assert.equal(Unlocks.migrateProfile(p).heroic, 2);
  assert.equal(Unlocks.migrateProfile({ ...p, heroic: 50 }).heroic, MAX_HEROIC);
  assert.equal('heroic' in Unlocks.migrateProfile(Unlocks.createProfile()), false);
  // A Heroic run replays only at its own level.
  const run = playRun('heroic:verify', 'smart', null, { log: true, heroic: 6 });
  assert.equal(run.heroic, 6);
  const claim = { seed: run.seed, unlocked: null, warriorId: run.warriorId, log: run.log, heroic: 6 };
  const r = replayRun(claim);
  assert.ok(r.ok, r.error);
  assert.equal(r.run.wins, run.wins);
  assert.equal(replayRun({ ...claim, heroic: 0 }).ok && replayRun({ ...claim, heroic: 0 }).run.wins === run.wins
    && replayRun({ ...claim, heroic: 0 }).run.gold === run.gold, false, 'the same log at Heroic 0 is a different run');
  assert.equal(replayRun({ ...claim, heroic: 11 }).ok, false);
});

test('mutators: each changes the run for you and your rivals, the daily rolls one, and runs replay only under theirs', async () => {
  const { MUTATORS, MUTATOR_IDS } = await import('../src/data/mutators.js');
  const { arenaFor } = await import('../src/engine/arena.js');
  const plain = Run.createRun('viking', 'm:1');
  assert.equal(plain.mutator, undefined, 'no mutator leaves runs as they were');
  assert.equal(Run.createRun('viking', 'm:1', null, 0, 'nonsense').mutator, undefined);
  // Blood moon: every round under it, and wounds bleed faster there.
  assert.equal(arenaFor('m', 1, 'blood-moon'), 'blood-moon');
  assert.equal(arenaFor('m', 5, 'blood-moon'), 'blood-moon');
  assert.equal(arenaFor('m', 5, 'veterans'), arenaFor('m', 5));
  const A = draftBot('viking', 6, 'm:a').build;
  const B = draftBot('zulu', 6, 'm:b').build;
  let bled = 0;
  let open = 0;
  for (let i = 0; i < 60; i++) {
    const seed = `m:bleed:${i}`;
    bled += simulateFight(A, B, seed, { arena: 'blood-moon' }).ticks;
    open += simulateFight(A, B, seed, { arena: 'open-field' }).ticks;
  }
  assert.ok(bled < open, `blood moon fights end sooner (${bled} ticks against ${open})`);
  // Veterans: ★★ kit and buys.
  const vet = Run.createRun('knight', 'm:vet', null, 0, 'veterans');
  assert.ok(Object.values(vet.loadout).filter(Boolean).every((e) => e.q === 2));
  vet.gold = 99;
  const i = vet.shop.findIndex((id, j) => id && Run.previewBuy(vet, j).action === 'equip');
  if (i >= 0) {
    const slot = ITEMS[vet.shop[i]].slot;
    assert.ok(Run.buy(vet, i).ok);
    assert.equal(vet.loadout[slot].q, 2);
  }
  // Unarmored: no armor in the kit, the shop or a rival's build.
  const bare = Run.createRun('knight', 'm:bare', null, 0, 'unarmored');
  for (const slot of MUTATORS.unarmored.effect.noSlots) assert.equal(bare.loadout[slot], null);
  for (let r = 0; r < 20; r++) {
    bare.gold = 99;
    Run.reroll(bare);
    assert.ok(bare.shop.every((id) => !id || !MUTATORS.unarmored.effect.noSlots.includes(ITEMS[id].slot)), 'no armor for sale');
  }
  const rival = draftBot('knight', 12, 'm:rival', 'smart', null, 'unarmored').build;
  assert.ok(['head', 'torso', 'arms', 'legs'].every((s) => !rival.loadout[s]), 'rivals go unarmored too');
  // Missile duel: everyone starts with a ranged weapon.
  for (const w of WARRIOR_IDS) assert.ok(Run.createRun(w, 'm:miss', null, 0, 'missiles').loadout.ranged, `${w} starts with a ranged weapon`);
  // Plunder: no interest, more for a win.
  const pl = Run.createRun('spartan', 'm:pl', null, 0, 'plunder');
  assert.equal(Run.interestMax(pl), 0);
  assert.equal(Run.relicEcon(pl).winGold, MUTATORS.plunder.effect.winGold);
  // The daily: the same for everyone on a day, none before mutators began.
  assert.equal(Run.dailyMutator('2026-12-01'), null);
  assert.ok(MUTATOR_IDS.includes(Run.dailyMutator('2027-03-03')));
  assert.equal(Run.dailyMutator('2027-03-03'), Run.dailyMutator('2027-03-03'));
  assert.ok(new Set(Array.from({ length: 30 }, (_, d) => Run.dailyMutator(`2027-01-${String(d + 1).padStart(2, '0')}`))).size > 2);
  // A mutated run replays only under its mutator.
  for (const mutator of MUTATOR_IDS) {
    const run = playRun(`m:verify:${mutator}`, 'smart', null, { log: true, mutator });
    assert.equal(run.mutator, mutator);
    const claim = { seed: run.seed, unlocked: null, warriorId: run.warriorId, log: run.log, mutator };
    const r = replayRun(claim);
    assert.ok(r.ok, r.error);
    assert.deepEqual([r.run.wins, r.run.gold, r.run.history.length], [run.wins, run.gold, run.history.length]);
    const without = replayRun({ ...claim, mutator: null });
    assert.ok(!without.ok || JSON.stringify(without.run.history) !== JSON.stringify(run.history) || without.run.gold !== run.gold, `${mutator}: the log without it is another run`);
  }
  assert.equal(replayRun({ seed: 's', unlocked: null, warriorId: 'viking', log: [], mutator: 'nope' }).ok, false);
});

test('rivals: each has a name and a style, a nemesis takes a seat with their warrior, and nemesis runs replay', () => {
  for (let i = 0; i < 20; i++) {
    const d = Lobby.createDraft(`rv:${i}`);
    const names = Lobby.RIVAL_SEATS.map((s) => d.rivals[s].name);
    assert.equal(new Set(names).size, 5, 'no two rivals share a name');
    for (const s of Lobby.RIVAL_SEATS) {
      assert.ok(RIVAL_NAMES.includes(d.rivals[s].name));
      assert.ok(RIVAL_STYLE_IDS.includes(d.rivals[s].style));
    }
  }
  // The same rivals shop at random as before styles: the seat's first draw.
  let wild = 0;
  for (let i = 0; i < 200; i++) wild += Object.values(Lobby.rivalsOf(`rv:w:${i}`)).filter((r) => r.style === 'wildcard').length;
  assert.ok(wild > 150 && wild < 350, `about a quarter of rivals are wildcards (${wild} of 1000)`);
  // A style changes how a rival shops, from the same seed.
  const gold = (style) => draftRun('viking', 8, 'rv:style', 'smart', null, null, style).gold;
  assert.ok(gold('hoarder') > gold('gambler'), 'a hoarder banks more than a gambler');
  const turtle = draftRun('viking', 4, 'rv:t', 'smart', null, null, 'turtle');
  assert.equal(turtle.tactics.tempo, RIVAL_STYLES.turtle.tactics.tempo);
  // Heroic levels with smart rivals: a wildcard shops as a steady one.
  const wildSeat = { seat: 'r1', warriorId: 'zulu', style: 'wildcard' };
  assert.equal(rivalOpponent('rv:h', wildSeat, 5, null, 5).personality, 'smart');
  assert.equal(rivalOpponent('rv:h', wildSeat, 5, null, 0).personality, 'random');
  // A nemesis: the third rival you meet, with their warrior, the rest of the draft as it was.
  const nemesis = { name: 'Ulla', style: 'hoarder', warriorId: 'zulu' };
  for (let i = 0; i < 20; i++) {
    const plain = Lobby.createDraft(`rv:n:${i}`);
    const d = Lobby.createDraft(`rv:n:${i}`, null, nemesis);
    assert.deepEqual(d.order, plain.order);
    const seat = d.order.filter((s) => s !== Lobby.PLAYER)[NEMESIS_RULES.seat];
    assert.equal(d.picks[seat], 'zulu');
    assert.ok(d.offered.includes('zulu'));
    assert.deepEqual(d.rivals[seat], { name: 'Ulla', style: 'hoarder', nemesis: true });
    assert.ok(!Object.entries(d.rivals).some(([s, r]) => s !== seat && r.name === 'Ulla'));
    assert.ok(!Lobby.pickable(d).includes('zulu'), 'nobody else can take their warrior');
    Lobby.pick(d, Lobby.pickable(d)[0]);
    const lobby = Lobby.lobbyOf(d);
    assert.equal(Lobby.rivalFor(lobby, NEMESIS_RULES.seat + 1).nemesis, true, 'met in round 3');
    assert.equal(new Set(Object.values(d.picks)).size, 6);
  }
  // No ghost takes the nemesis's place, and they shop a round ahead.
  const d = Lobby.createDraft('rv:g', null, nemesis);
  Lobby.pick(d, Lobby.pickable(d)[0]);
  const run = Lobby.startRun(d);
  const code = encodeBuild({ build: draftBot('knight', 2, 'rv:gh', 'smart').build, name: 'G' });
  run.ghosts = { 2: { id: 'a', code }, 3: { id: 'b', code } };
  run.round = 2;
  assert.equal(opponentForRun(run).personality, 'ghost');
  run.round = 3;
  const opp = opponentForRun(run);
  assert.equal(opp.warriorId, 'zulu');
  assert.equal(opp.style, 'hoarder');
  const rival = Lobby.rivalFor(run.lobby, 3);
  assert.deepEqual(opp.build, rivalOpponent(run.seed, { ...rival, nemesis: false }, 3 + NEMESIS_RULES.lead, run.warriorId).build);
  // A run with a nemesis replays with it, and only with it.
  const played = playRun('rv:verify', 'smart', null, { log: true, nemesis });
  const claim = { seed: played.seed, unlocked: null, warriorId: played.warriorId, log: played.log, nemesis };
  const r = replayRun(claim);
  assert.ok(r.ok, r.error);
  assert.ok(r.fights.some((f) => f.nemesis));
  assert.deepEqual([r.run.wins, r.run.gold], [played.wins, played.gold]);
  const without = replayRun({ ...claim, nemesis: null });
  assert.ok(!without.ok || JSON.stringify(without.run.history) !== JSON.stringify(played.history));
  for (const bad of [{ ...nemesis, style: 'nope' }, { ...nemesis, warriorId: 'nope' }, { ...nemesis, name: '' }, { ...nemesis, name: 'x'.repeat(40) }, 'Ulla']) {
    assert.equal(replayRun({ ...claim, nemesis: bad }).ok, false);
  }
});

test('alternate kits: one per warrior from its own culture, a run starts with it, and kit runs replay', () => {
  for (const w of WARRIOR_IDS) {
    const alt = ALT_KITS[w];
    assert.ok(alt?.name && alt.note, `${w} has an alternate kit with a note`);
    const pool = itemsForCulture(WARRIORS[w].culture);
    for (const [slot, id] of Object.entries(alt.kit)) {
      assert.equal(ITEMS[id]?.slot, slot, `${w}: ${id} goes in ${slot}`);
      assert.ok(pool.includes(ITEMS[id]), `${w}: ${id} is from its culture`);
    }
    const run = Run.createRun(w, `k:${w}`, null, 0, null, 'alt');
    assert.equal(run.kit, 'alt');
    for (const slot of GEAR_SLOTS) assert.equal(run.loadout[slot]?.id ?? null, alt.kit[slot] ?? null, `${w} ${slot}`);
    assert.equal(Run.createRun(w, `k:${w}`, null, 0, null, 'nope').kit, undefined);
  }
  // Under Veterans the alternate kit comes at ★★ too.
  assert.ok(Object.values(Run.createRun('viking', 'k', null, 0, 'veterans', 'alt').loadout).every((e) => !e || e.q === 2));
  assert.deepEqual(MASTERY.levels.map((l) => l.level), [1, 2, 3, 4, 5]);
  assert.ok(MASTERY.levels.every((l, i) => i === 0 || l.xp > MASTERY.levels[i - 1].xp));
  // A run with its alternate kit replays with it, and only with it.
  const played = playRun('k:verify', 'smart', null, { log: true, kit: 'alt' });
  assert.equal(played.kit, 'alt');
  const claim = { seed: played.seed, unlocked: null, warriorId: played.warriorId, log: played.log, kit: 'alt' };
  const r = replayRun(claim);
  assert.ok(r.ok, r.error);
  assert.deepEqual([r.run.wins, r.run.gold], [played.wins, played.gold]);
  const without = replayRun({ ...claim, kit: null });
  assert.ok(!without.ok || JSON.stringify(without.run.history) !== JSON.stringify(played.history));
  assert.equal(replayRun({ ...claim, kit: 'other' }).ok, false);
});

test('historical scenarios: valid data, deterministic fights, stars', async () => {
  const S = await import('../src/engine/scenario.js');
  assert.ok(S.SCENARIOS.length >= 3);
  for (const scn of S.SCENARIOS) {
    assert.deepEqual(S.scenarioProblems(scn), [], scn.id);
    assert.ok(scn.intro && scn.outro && scn.lost && scn.note && scn.goal.text, `${scn.id} has its narration`);
    // The same attempt with the same choices plays out the same; a retry differs.
    const a = S.scenarioFight(scn, 0, {}, {}, 0);
    const b = S.scenarioFight(scn, 0, {}, {}, 0);
    assert.deepEqual(a.entry, b.entry);
    assert.equal(S.scenarioSeed(scn, 0, 1), `scenario:${scn.id}:0:1`);
    // Odd picks and tactics fall back to the defaults.
    const build = S.scenarioBuild(scn, { head: 'katana', [Object.keys(scn.choices)[0]]: 'nope' }, { range: 'sideways' });
    assert.equal(build.tactics.range, 'balanced');
    for (const [slot, id] of Object.entries(S.defaultPicks(scn))) assert.equal(build.loadout[slot]?.id ?? null, id);
  }
  const scn = S.scenarioById('hastings');
  const win = (t = {}) => ({ won: true, blood: 50, ticks: 5, picks: S.defaultPicks(scn), tactics: { range: 'balanced', target: 'any', tempo: 'patient', ...t } });
  const loss = { won: false, blood: 0, ticks: 9, picks: {}, tactics: {} };
  assert.equal(S.scenarioStars(scn, []).stars, 0);
  assert.equal(S.scenarioStars(scn, [[win()], [win()]]).stars, 0, 'two of three fights is no star');
  assert.deepEqual(S.scenarioStars(scn, [[win()], [win()], [win()]]), { stars: 3, done: true, flawless: true, goal: true });
  assert.deepEqual(S.scenarioStars(scn, [[loss, win()], [win()], [win()]]), { stars: 2, done: true, flawless: false, goal: true });
  assert.equal(S.scenarioStars(scn, [[win()], [win({ tempo: 'relentless' })], [win()]]).stars, 2, 'Hastings: every win with Patient');
  const th = S.scenarioById('thermopylae');
  const w2 = (long) => ({ won: true, blood: 5, ticks: 40, picks: { ...S.defaultPicks(th), long }, tactics: {} });
  assert.equal(S.scenarioStars(th, [[w2('dory')], [w2('dory')], [w2(null)]]).goal, true, 'Thermopylae: the last fight without a spear');
  assert.equal(S.scenarioStars(th, [[w2(null)], [w2(null)], [w2('dory')]]).goal, false);
});

test('debates: drafted and kit sides give the fights the older matchups do, and the totals add up', () => {
  const drafted = runDebate({ a: { from: 'drafts', warrior: 'roman' }, b: { from: 'drafts', warrior: 'spartan' }, round: 6, n: 30, seed: 'd' });
  const old = runDraftedMatchup('roman', 'spartan', { n: 30, round: 6, seed: 'd' });
  for (const k of ['wins', 'draws', 'methods', 'killers', 'avgTicks']) assert.deepEqual(drafted[k], old[k], k);
  const kits = runDebate({ a: { from: 'kit', warrior: 'samurai' }, b: { from: 'build', build: iconicBuild('knight') }, n: 40, seed: 'k' });
  assert.deepEqual(kits.wins, runMatchup(iconicBuild('samurai'), iconicBuild('knight'), { n: 40, seed: 'k' }).wins);
  const banded = kits.bands.reduce((x, y) => x + y, 0);
  assert.ok(banded > 0.8 * kits.totalTicks && banded <= kits.totalTicks, 'ticks by range add up to most of the fight');
  for (const side of ['a', 'b']) {
    if (kits.examples[side] != null) {
      const r = simulateFight(iconicBuild('samurai'), iconicBuild('knight'), `k:${kits.examples[side]}`);
      assert.equal(r.winner, side, 'the example is a win for that side');
    }
    assert.ok(kits.comebacks[side] <= kits.wins[side]);
  }
  const rain = runDebate({ a: { from: 'kit', warrior: 'samurai' }, b: { from: 'kit', warrior: 'knight' }, arena: 'rain', n: 40, seed: 'k' });
  assert.equal(rain.sample.arena, 'rain');
  assert.throws(() => runDebate({ a: { from: 'kit', warrior: 'zorro' }, b: { from: 'kit', warrior: 'knight' }, n: 1 }));
  assert.throws(() => runDebate({ a: { from: 'kit', warrior: 'samurai' }, b: { from: 'kit', warrior: 'knight' }, arena: 'moon', n: 1 }));
});

test('debate verdicts call a lead only outside the margin', () => {
  assert.equal(verdict({ wins: { a: 520, b: 480 }, draws: 0 }).leader, null);
  assert.equal(verdict({ wins: { a: 600, b: 400 }, draws: 0 }).leader, 'a');
  assert.equal(verdict({ wins: { a: 30, b: 70 }, draws: 0 }).leader, 'b');
  assert.equal(verdict({ wins: { a: 0, b: 0 }, draws: 10 }).leader, null);
  const v = verdict({ wins: { a: 500, b: 500 }, draws: 0 });
  assert.ok(Math.abs(v.margin - 3.1) < 0.05, `±${v.margin} for 1,000 even fights`);
});

test('debate codes round-trip, and bad ones say why', () => {
  const spec = { a: { from: 'build', build: iconicBuild('knight'), name: 'Sir; Ragnar | 100%' }, b: { from: 'drafts', warrior: 'mongol' }, round: 9, arena: 'night', n: 500, seed: 'lab:x|y' };
  const d = decodeDebate(` ${encodeDebate(spec).replace(/(.{20})/, '$1\n')} `);
  assert.ok(d.ok && d.sameRules);
  assert.deepEqual(d.debate, spec);
  assert.match(decodeDebate('FOD-abc').error, /debate code/);
  assert.match(decodeDebate('DEBATE-!!').error, /damaged/);
});

test('undoBuy: takes purchases back for their full price, last first, until another action settles them', () => {
  const run = Run.createRun('knight', 'undo:1');
  run.log = [];
  run.gold = 40;
  const { log: _l, undo: _u, ...before } = structuredClone(run);
  const buys = [];
  for (let i = 0; i < run.shop.length && buys.length < 2; i++) {
    if (run.shop[i] && Run.previewBuy(run, i).cost <= run.gold && Run.buy(run, i).ok) buys.push(i);
  }
  assert.equal(buys.length, 2);
  assert.equal(Run.lastBuy(run).id, Run.previewItem(run, Run.lastBuy(run).id).item.id);
  assert.equal(run.undo.length, 2);
  // Tactics don't settle a purchase.
  assert.ok(Run.setTactic(run, 'tempo', 'patient').ok);
  assert.ok(Run.undoBuy(run).ok);
  assert.ok(Run.undoBuy(run).ok);
  const { log: _l3, undo: _u3, tactics: t3, ...after } = structuredClone(run);
  const { tactics: t0, ...beforeNoTactics } = before;
  assert.deepEqual(after, beforeNoTactics, 'two undos put the run back as it was');
  assert.equal(Run.undoBuy(run).ok, false, 'nothing left to undo');
  assert.equal(run.undo, undefined);
  // Another action settles them.
  assert.ok(Run.buy(run, buys[0]).ok);
  assert.ok(Run.reroll(run).ok);
  assert.equal(Run.undoBuy(run).ok, false, 'a reroll settles the purchase');
  assert.ok(run.log.some((op) => op[0] === 'undoBuy'));
  // A run without a log keeps no undo (bots).
  const bot = Run.createRun('viking', 'undo:2');
  bot.gold = 40;
  const i = bot.shop.findIndex((id) => id && Run.previewBuy(bot, bot.shop.indexOf(id)).cost <= bot.gold);
  assert.ok(Run.buy(bot, i).ok);
  assert.equal(bot.undo, undefined);
  assert.equal(Run.undoBuy(bot).ok, false);
});

test('verify: a logged run with undone purchases replays to the same run', () => {
  const run = playRun('verify:undo', 'smart', null, {
    log: true,
    onShop: (r) => {
      // Buy what's affordable, then take the last purchase back.
      const i = r.shop.findIndex((id, k) => id && Run.previewBuy(r, k).cost <= r.gold && Run.previewBuy(r, k).action !== 'perks-full');
      if (i >= 0 && Run.buy(r, i).ok) assert.ok(Run.undoBuy(r).ok);
    },
  });
  assert.ok(run.log.some((op) => op[0] === 'undoBuy'));
  const r = replayRun({ seed: run.seed, unlocked: null, warriorId: run.warriorId, log: run.log });
  assert.ok(r.ok, r.error);
  const { log: _, ...want } = run;
  const { log: __, ...got } = r.run;
  assert.deepEqual(got, want);
});

test('battle cry: the fight before the cry plays as it did; after it, the cry’s tactics, stamina and bonus', () => {
  const a = iconicBuild('viking');
  const b = iconicBuild('knight');
  const seed = 'cry:test';
  const plain = simulateFight(a, b, seed);
  for (const kind of ['press', 'fallback']) {
    for (const t of [1, 3, Math.max(1, plain.ticks - 1)]) {
      const r = simulateFight({ ...a, cry: { t, kind } }, b, seed);
      const before = (res) => JSON.stringify(res.events.filter((e) => e.t < t));
      assert.equal(before(r), before(plain), `${kind} at ${t} changed the fight before it`);
      assert.ok(r.events.some((e) => e.type === 'cry' && e.t === t && e.who === 'a' && e.kind === kind));
      // Stamina back at once (the tick's own costs come after).
      const at = (res) => res.events.find((e) => e.type === 'tick' && e.t === t);
      if (at(r) && at(plain)) assert.ok(at(r).a.stamina >= at(plain).a.stamina || r.events.some((e) => e.t === t && e.who === 'a' && e.type === 'attack'));
    }
  }
  // Deterministic: the same cry, the same fight; a cry past the end changes nothing.
  assert.deepEqual(simulateFight({ ...a, cry: { t: 2, kind: 'press' } }, b, seed), simulateFight({ ...a, cry: { t: 2, kind: 'press' } }, b, seed));
  const late = simulateFight({ ...a, cry: { t: plain.ticks + 5, kind: 'press' } }, b, seed);
  assert.deepEqual(late.events, plain.events);
  // A made-up cry is ignored.
  assert.deepEqual(simulateFight({ ...a, cry: { t: 2, kind: 'charge' } }, b, seed).events, plain.events);
  // Its tactics hold for its ticks, then the build's come back.
  const fight = createFight({ ...a, cry: { t: 1, kind: 'press' } }, b, seed);
  stepFight(fight);
  assert.deepEqual([fight.a.tactics.range, fight.a.tactics.tempo, fight.a.cry?.left], ['press', 'relentless', 1]);
  stepFight(fight);
  assert.equal(fight.a.cry, null);
  assert.deepEqual([fight.a.tactics.range, fight.a.tactics.tempo], [a.tactics.range, a.tactics.tempo]);
  // The AI's look-ahead never sees a cry to come.
  assert.deepEqual(cloneFight(createFight({ ...a, cry: { t: 9, kind: 'press' } }, b, seed), 'x').cries, { a: null, b: null });
});

test('battle cry: once a fight, logged, spent by the fight, in fight codes, replayed by verify, never in a live lobby', () => {
  const run = Run.createRun('viking', 'cry:run');
  run.log = [];
  assert.equal(Run.battleCry(run, 0, 'press').ok, false);
  assert.equal(Run.battleCry(run, Run.RULES.maxCryTick + 1, 'press').ok, false);
  assert.equal(Run.battleCry(run, 3, 'charge').ok, false);
  assert.ok(Run.battleCry(run, 3, 'press').ok);
  assert.equal(Run.battleCry(run, 4, 'fallback').error, 'One battle cry a fight.');
  assert.deepEqual(Run.toBuild(run).cry, { t: 3, kind: 'press' });
  // Build codes (ghosts) leave it out; fight codes keep it.
  assert.equal(decodeBuild(encodeBuild({ build: Run.toBuild(run) })).entry.build.cry, undefined);
  const fc = { a: Run.toBuild(run), b: iconicBuild('knight'), seed: 's', arena: null, names: null, round: 1 };
  const back = decodeFight(encodeFight(fc));
  assert.ok(back.ok);
  assert.deepEqual(back.fight.a.cry, { t: 3, kind: 'press' });
  assert.equal(back.fight.b.cry, undefined);
  assert.equal(decodeFight(encodeFight({ ...fc, a: iconicBuild('viking') })).fight.a.cry, undefined);
  Run.recordResult(run, 'win');
  assert.equal(run.cry, undefined);
  assert.equal(Run.toBuild(run).cry, undefined);

  // A run that cries in some fights replays to the same run.
  let n = 0;
  const played = playRun('verify:cry', 'smart', null, {
    log: true,
    onShop: (r) => {
      n++;
      if (n % 2) assert.ok(Run.battleCry(r, 2 + (n % 5), n % 4 === 1 ? 'press' : 'fallback').ok);
    },
  });
  assert.ok(played.log.some((op) => op[0] === 'battleCry'));
  const r = replayRun({ seed: played.seed, unlocked: null, warriorId: played.warriorId, log: played.log });
  assert.ok(r.ok, r.error);
  const { log: _, ...want } = played;
  const { log: __, ...got } = r.run;
  assert.deepEqual(got, want);
  // A live lobby's claim with a cry fails.
  const live = replayRun({ seed: 's', warriorId: 'viking', lobby: { rivals: [] }, log: [['battleCry', 2, 'press']] });
  assert.equal(live.error, 'No battle cries in a live lobby.');
});
