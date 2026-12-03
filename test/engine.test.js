import assert from 'node:assert/strict';
import { test } from 'node:test';

import { GEAR_SLOTS } from '../src/data/constants.js';
import { ALL_ITEMS, ITEMS } from '../src/data/items/index.js';
import { MATERIALS } from '../src/data/materials.js';
import { WARRIORS, WARRIOR_IDS } from '../src/data/warriors.js';
import { draftBot } from '../src/engine/bot.js';
import { iconicBuild, kitToLoadout } from '../src/engine/builds.js';
import { simulateFight } from '../src/engine/combat.js';
import { createRng } from '../src/engine/rng.js';
import { formatLog } from '../src/engine/report.js';
import * as Run from '../src/engine/run.js';
import { buildSynergies, deriveFighter } from '../src/engine/fighter.js';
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
    assert.ok(Math.abs(a - b) / (a + b) < 0.12, `${id} mirror skewed ${a}/${b}`);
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

test('run: shop is deterministic and respects tier unlocks', () => {
  const r1 = Run.createRun('knight', 'tiers');
  const r2 = Run.createRun('knight', 'tiers');
  assert.deepEqual(r1.shop, r2.shop);
  for (const id of r1.shop) assert.equal(ITEMS[id].tier, 1);
  for (const id of r1.shop) assert.equal(ITEMS[id].culture, 'knight');
});

test('run: wins finish the run, lives end it', () => {
  const run = Run.createRun('knight', 'life');
  for (let i = 0; i < Run.RULES.lives; i++) Run.recordResult(run, 'loss');
  assert.equal(run.status, 'lost');

  const run2 = Run.createRun('knight', 'win');
  for (let i = 0; i < Run.RULES.winsToFinish; i++) Run.recordResult(run2, 'win');
  assert.equal(run2.status, 'won');
  assert.equal(run2.round, Run.RULES.winsToFinish);
});

test('bot drafts produce valid, affordable builds', () => {
  for (let i = 0; i < 50; i++) {
    const { build } = draftBot(WARRIOR_IDS[i % 2], 1 + (i % 10), `bot${i}`, i % 3 ? 'greedy' : 'random');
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
  assert.ok(f.shield.block > ITEMS['round-shield'].block, 'block bonus applied');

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

test('shields do nothing in the clinch', () => {
  const c = createCombatant(deriveFighter(build('roman', { main: 'gladius', shield: 'scutum' })), 'a');
  c.action = { type: 'guard' };
  const sword = ITEMS['arming-sword'];
  assert.ok(F.actionDefense(c, sword, 2) > F.actionDefense(c, sword, 3));
  assert.equal(F.shieldInPlay(c, 3), false);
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
  assert.deepEqual(run.lastIncome, { base: Run.RULES.goldPerRound, interest: 2 });
});

test('fights emit one tick snapshot per tick for the HUD', () => {
  const r = simulateFight(iconicBuild('viking'), iconicBuild('aztec'), 'hud');
  const ticks = r.events.filter((e) => e.type === 'tick');
  assert.equal(ticks.length, r.ticks);
  for (const tk of ticks) assert.ok(tk.band >= 0 && tk.band <= 3 && tk.a.blood >= 0 && tk.b.blood >= 0);
});
