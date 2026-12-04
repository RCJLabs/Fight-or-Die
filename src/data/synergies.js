/**
 * Synergies reward committing to a style instead of just filling slots.
 * Each one reports progress (have/need) so the shop can show what's close.
 *
 *   warriors   null = any warrior (if their item pool can satisfy it), else a list
 *   progress   (ctx) → { have, need }   ctx = { warriorId, loadout, perks, weight }
 *   possible   (pool) → bool           whether a warrior's item pool can ever satisfy it
 *   mods       added to the fighter while active (same keys as perk mods)
 *   partial    TFT-style breakpoints below the full set: [{ need, mods,
 *              effect }], lowest first. The highest breakpoint reached
 *              applies; the full set (progress' need) gives mods/effect.
 *              The strongest warriors' sets have none, like TFT's
 *              unique traits.
 *   parts      a signature's pieces, { slot: [item ids] }, in place of
 *              progress: each slot holding one of its ids counts one.
 *              `perks` counts a training from its list.
 */
import { ARMOR_SLOTS } from './constants.js';
import { ITEMS } from './items/index.js';

const item = (ctx, slot) => (ctx.loadout[slot] ? ITEMS[ctx.loadout[slot].id] : null);
const isOneOf = (ctx, slot, ids) => ids.includes(ctx.loadout[slot]?.id);
const n = (...conds) => conds.filter(Boolean).length;
const poolHas = (pool, pred) => pool.some(pred);
const grapplePerk = (it) => it.kind === 'perk' && (it.mods?.grapple ?? 0) > 0;

export const SKIRMISHER_MAX_WEIGHT = 12;

export const SYNERGIES = [
  // ── Any warrior ─────────────────────────────────────────
  {
    id: 'full-harness',
    name: 'Full harness',
    warriors: null,
    req: 'Armor on all four locations.',
    effect: '+4% armor coverage everywhere.',
    mods: { coverage: 0.04 },
    progress: (ctx) => ({ have: ARMOR_SLOTS.filter((s) => ctx.loadout[s]).length, need: 4 }),
    possible: (pool) => ARMOR_SLOTS.every((s) => poolHas(pool, (it) => it.kind === 'armor' && it.slot === s)),
  },
  {
    id: 'sword-and-board',
    name: 'Sword and board',
    warriors: null,
    req: 'One-handed main weapon and a shield.',
    effect: '+2% defense.',
    mods: { defense: 0.02 },
    progress: (ctx) => ({ have: n(item(ctx, 'main')?.hands === 1, item(ctx, 'shield')), need: 2 }),
    possible: (pool) =>
      poolHas(pool, (it) => it.slot === 'main' && it.hands === 1) && poolHas(pool, (it) => it.kind === 'shield'),
  },
  {
    id: 'skirmisher',
    name: 'Skirmisher',
    warriors: null,
    req: `A ranged weapon and ${SKIRMISHER_MAX_WEIGHT} kg or less carried.`,
    effect: 'Better footwork (+2% dodge), +2 ammunition.',
    mods: { mobility: 0.05, ammo: 2 },
    progress: (ctx) => ({ have: n(item(ctx, 'ranged'), ctx.weight <= SKIRMISHER_MAX_WEIGHT), need: 2 }),
    possible: (pool) => poolHas(pool, (it) => it.slot === 'ranged'),
  },
  {
    id: 'clinch-fighter',
    name: 'Clinch fighter',
    warriors: null,
    req: 'A dagger and grappling training.',
    effect: 'Clinch: +6% accuracy, +15% throw chance.',
    mods: { grapple: 0.06, takedown: 0.15 },
    progress: (ctx) => ({ have: n(item(ctx, 'dagger'), ctx.perks.some((p) => grapplePerk(ITEMS[p]))), need: 2 }),
    possible: (pool) => poolHas(pool, (it) => it.slot === 'dagger') && poolHas(pool, grapplePerk),
  },

  // ── Signatures ──────────────────────────────────────────
  {
    id: 'bushi-arsenal',
    name: 'Bow, spear and sword',
    warriors: ['samurai'],
    req: 'Ranged weapon, polearm and main weapon all equipped.',
    effect: '+4% accuracy, +3% defense.',
    mods: { accuracy: 0.04, defense: 0.03 },
    partial: [{ need: 2, mods: { accuracy: 0.02 }, effect: '+2% accuracy.' }],
    progress: (ctx) => ({ have: n(item(ctx, 'ranged'), item(ctx, 'long'), item(ctx, 'main')), need: 3 }),
  },
  {
    id: 'white-harness',
    name: 'White harness',
    warriors: ['knight'],
    req: 'Plate on all four locations.',
    effect: 'Fitted plate: carried weight costs 10% less stamina and dodge, +2% coverage.',
    mods: { weightPenalty: -0.1, coverage: 0.02 },
    partial: [{ need: 3, mods: { weightPenalty: -0.05 }, effect: 'Carried weight costs 5% less stamina and dodge.' }],
    progress: (ctx) => ({ have: ARMOR_SLOTS.filter((s) => item(ctx, s)?.material === 'plate').length, need: 4 }),
  },
  {
    id: 'shield-and-spear',
    name: 'Shield and spear',
    warriors: ['viking'],
    req: 'Spear and round shield.',
    effect: '+3% accuracy, +3% defense.',
    mods: { accuracy: 0.03, defense: 0.03 },
    progress: (ctx) => ({ have: n(isOneOf(ctx, 'long', ['viking-spear']), isOneOf(ctx, 'shield', ['round-shield'])), need: 2 }),
  },
  {
    id: 'legionary-kit',
    name: 'Legionary kit',
    warriors: ['roman'],
    req: 'Pilum, gladius or spatha, and scutum.',
    effect: '+2% accuracy.',
    mods: { accuracy: 0.02 },
    progress: (ctx) => ({
      have: n(isOneOf(ctx, 'ranged', ['pilum']), isOneOf(ctx, 'main', ['gladius', 'spatha']), isOneOf(ctx, 'shield', ['scutum'])),
      need: 3,
    }),
  },
  {
    id: 'hoplite-panoply',
    name: 'Hoplite panoply',
    warriors: ['spartan'],
    req: 'Dory, aspis, a cuirass and a Corinthian helmet.',
    effect: '+3% defense.',
    mods: { defense: 0.03 },
    partial: [{ need: 2, mods: { defense: 0.01 }, effect: '+1% defense.' }],
    progress: (ctx) => ({
      have: n(
        isOneOf(ctx, 'long', ['dory']),
        isOneOf(ctx, 'shield', ['aspis']),
        isOneOf(ctx, 'torso', ['linothorax', 'bronze-cuirass']),
        isOneOf(ctx, 'head', ['corinthian-helm']),
      ),
      need: 4,
    }),
  },
  {
    id: 'jaguar-regalia',
    name: 'Jaguar regalia',
    warriors: ['aztec'],
    req: 'A macuahuitl, chimalli and jaguar helmet.',
    effect: '+6% damage, +3% defense.',
    mods: { power: 0.06, defense: 0.03 },
    partial: [{ need: 2, mods: { power: 0.03 }, effect: '+3% damage.' }],
    progress: (ctx) => ({
      have: n(
        isOneOf(ctx, 'main', ['macuahuitl', 'great-macuahuitl']),
        isOneOf(ctx, 'shield', ['chimalli']),
        isOneOf(ctx, 'head', ['jaguar-helm']),
      ),
      need: 3,
    }),
  },
  // Declarative signatures: `parts` lists, per slot, the items that count.
  // progress() is built from it below, and the Godot port reads it directly.
  {
    id: 'bow-and-saber',
    name: 'Bow and saber',
    warriors: ['mongol'],
    req: 'A Mongol bow and a saber or mace.',
    effect: '+4% ranged accuracy, +2 arrows.',
    mods: { rangedAccuracy: 0.04, ammo: 2 },
    parts: { ranged: ['mongol-bow', 'mongol-heavy-bow'], main: ['mongol-saber', 'mongol-mace'] },
  },
  {
    id: 'shield-and-iklwa',
    name: 'Shield and iklwa',
    warriors: ['zulu'],
    req: 'An iklwa or isizenze, and an isihlangu or white war shield.',
    effect: 'Hook the shield aside: +4% accuracy, +3% defense.',
    mods: { accuracy: 0.04, defense: 0.03 },
    parts: { main: ['iklwa', 'isizenze'], shield: ['isihlangu', 'white-shield'] },
  },
  {
    id: 'noble-war-gear',
    name: 'Noble war gear',
    warriors: ['celt'],
    req: 'A La Tène or champion’s sword, oval shield and mail.',
    effect: '+5% damage, +2% defense.',
    mods: { power: 0.05, defense: 0.02 },
    partial: [{ need: 2, mods: { power: 0.02 }, effect: '+2% damage.' }],
    parts: { main: ['la-tene-sword', 'champion-sword'], shield: ['celt-shield'], torso: ['celt-mail'] },
  },
  {
    id: 'fire-and-steel',
    name: 'Fire and steel',
    warriors: ['janissary'],
    req: 'Tüfek, and a yatağan or kılıç.',
    effect: '+3% ranged accuracy, +2% accuracy.',
    mods: { rangedAccuracy: 0.03, accuracy: 0.02 },
    parts: { ranged: ['tufek'], main: ['yatagan', 'kilij'] },
  },
  {
    id: 'khanda-and-dhal',
    name: 'Khanda and dhal',
    warriors: ['rajput'],
    req: 'A khanda or talwar, a dhal and a katar.',
    effect: '+5% damage, +2% defense.',
    mods: { power: 0.05, defense: 0.02 },
    partial: [{ need: 2, mods: { power: 0.02 }, effect: '+2% damage.' }],
    parts: { main: ['khanda', 'talwar'], shield: ['dhal'], dagger: ['katar'] },
  },
  {
    id: 'shield-and-saber',
    name: 'Rattan shield and saber',
    warriors: ['ming'],
    req: 'A rattan shield and a dāo.',
    effect: '+2% accuracy, +2% defense.',
    mods: { accuracy: 0.02, defense: 0.02 },
    parts: { shield: ['tengpai'], main: ['dao'] },
  },
  {
    id: 'bow-and-khopesh',
    name: 'Bow and khopesh',
    warriors: ['egyptian'],
    req: 'A bow and a khopesh.',
    effect: '+4% ranged accuracy, +3% accuracy.',
    mods: { rangedAccuracy: 0.04, accuracy: 0.03 },
    parts: { ranged: ['egypt-self-bow', 'egypt-composite-bow'], main: ['khopesh', 'royal-khopesh'] },
  },
  {
    id: 'spara-and-bow',
    name: 'Spara and bow',
    warriors: ['persian'],
    req: 'A bow, a spara and a short spear.',
    effect: '+4% ranged accuracy, +2% defense.',
    mods: { rangedAccuracy: 0.04, defense: 0.02 },
    partial: [{ need: 2, mods: { rangedAccuracy: 0.02 }, effect: '+2% ranged accuracy.' }],
    parts: { ranged: ['persian-bow'], shield: ['spara'], long: ['persian-spear'] },
  },
  {
    id: 'mamluk-panoply',
    name: 'Mamluk panoply',
    warriors: ['mamluk'],
    req: 'Bow, a sword, dabbūs or ṭabarzīn, and a kazaghand or jawshan.',
    effect: '+3% accuracy, +3% ranged accuracy.',
    mods: { accuracy: 0.03, rangedAccuracy: 0.03 },
    parts: { ranged: ['mamluk-bow'], main: ['mamluk-sword', 'dabbus', 'tabarzin'], torso: ['kazaghand', 'jawshan'] },
  },
  {
    id: 'pike-and-shot',
    name: 'Pike and shot',
    warriors: ['landsknecht'],
    req: 'Arquebus, and a pike or halberd.',
    effect: '+3% accuracy, +4% ranged accuracy.',
    mods: { accuracy: 0.03, rangedAccuracy: 0.04 },
    parts: { ranged: ['arquebus'], long: ['pike', 'ls-halberd'] },
  },
  {
    id: 'retiarius',
    name: 'Retiarius',
    warriors: ['gladiator'],
    req: 'Net, trident and dagger.',
    effect: '+4% accuracy, better footwork (+2% dodge).',
    mods: { accuracy: 0.04, mobility: 0.05 },
    parts: { ranged: ['rete'], long: ['fuscina'], dagger: ['glad-pugio'] },
  },
  {
    id: 'murmillo',
    name: 'Murmillo',
    warriors: ['gladiator'],
    req: 'Gladius, murmillo shield and helmet.',
    effect: '+3% shield block.',
    mods: { block: 0.03 },
    parts: { main: ['glad-gladius'], shield: ['glad-scutum'], head: ['murmillo-helm'] },
  },
  {
    id: 'wagon-fort-gunner',
    name: 'Pavise and gun',
    warriors: ['hussite'],
    req: 'A pavise and a crossbow or gun.',
    effect: '+5% ranged accuracy, +2% defense.',
    mods: { rangedAccuracy: 0.05, defense: 0.02 },
    parts: { ranged: ['hussite-crossbow', 'pistala', 'hakovnice'], shield: ['pavise'] },
  },
  {
    id: 'staff-and-club',
    name: 'Taiaha and patu',
    warriors: ['maori'],
    req: 'A taiaha or tewhatewha, and a patu, wahaika or mere.',
    effect: '+4% accuracy.',
    mods: { accuracy: 0.04 },
    parts: { long: ['taiaha', 'tewhatewha'], main: ['patu', 'wahaika', 'mere-pounamu'] },
  },
  {
    id: 'musket-wars',
    name: 'Musket Wars',
    warriors: ['maori'],
    req: 'A musket and a patu, wahaika or mere.',
    effect: '+4% ranged accuracy, +3% damage.',
    mods: { rangedAccuracy: 0.04, power: 0.03 },
    parts: { ranged: ['maori-musket'], main: ['patu', 'wahaika', 'mere-pounamu'] },
  },
  {
    id: 'bow-and-hide',
    name: 'Bow and hide shield',
    warriors: ['comanche'],
    req: 'Short bow and buffalo-hide shield.',
    effect: '+3% ranged accuracy, +2% defense.',
    mods: { rangedAccuracy: 0.03, defense: 0.02 },
    parts: { ranged: ['comanche-bow'], shield: ['buffalo-shield'] },
  },
  {
    id: 'sling-and-mace',
    name: 'Sling and champi',
    warriors: ['inca'],
    req: 'Warak’a sling and champi.',
    effect: '+5% ranged accuracy, +3% accuracy.',
    mods: { rangedAccuracy: 0.05, accuracy: 0.03 },
    parts: { ranged: ['waraka'], main: ['champi'] },
  },
  {
    id: 'desert-raider',
    name: 'Desert raider',
    warriors: ['apache'],
    req: 'A bow or rifle and a knife.',
    effect: '+3% accuracy.',
    mods: { accuracy: 0.03 },
    parts: { ranged: ['apache-bow', 'apache-rifle'], dagger: ['apache-knife'] },
  },
  {
    id: 'axe-bearers',
    name: 'Axe-bearers',
    warriors: ['varangian'],
    req: 'Broad axe, a mail shirt or klibanion, and a conical helmet.',
    effect: '+5% damage, +2% defense.',
    mods: { power: 0.05, defense: 0.02 },
    partial: [{ need: 2, mods: { power: 0.03 }, effect: '+3% damage.' }],
    parts: { long: ['varangian-axe'], torso: ['lorikion', 'klibanion'], head: ['varangian-helm'] },
  },
  {
    id: 'staff-and-fist',
    name: 'Staff and fist',
    warriors: ['shaolin'],
    req: 'A staff and Shaolin boxing.',
    effect: '+4% accuracy, +3% defense.',
    mods: { accuracy: 0.04, defense: 0.03 },
    parts: { long: ['shaolin-staff', 'iron-staff'], dagger: ['shaolin-quan'] },
  },
  {
    id: 'rodelero',
    name: 'Rodelero',
    warriors: ['conquistador'],
    req: 'Sword or Toledo blade, and rodela.',
    effect: '+3% defense, +2% accuracy.',
    mods: { defense: 0.03, accuracy: 0.02 },
    parts: { main: ['conq-sword', 'toledo-blade'], shield: ['rodela'] },
  },
  {
    id: 'kris-and-kalasag',
    name: 'Kris and kalasag',
    warriors: ['moro'],
    req: 'Kris and kalasag.',
    effect: '+4% damage, +2% defense.',
    mods: { power: 0.04, defense: 0.02 },
    parts: { main: ['kris'], shield: ['kalasag'] },
  },
  {
    id: 'shotel-and-gasha',
    name: 'Shotel and gasha',
    warriors: ['ethiopian'],
    req: 'Shotel, and a gasha or silver-mounted shield.',
    effect: '+3% accuracy, +3% defense.',
    mods: { accuracy: 0.03, defense: 0.03 },
    parts: { main: ['shotel'], shield: ['gasha', 'silver-gasha'] },
  },
  {
    id: 'bow-and-trident',
    name: 'Bow and trident',
    warriors: ['joseon'],
    req: 'Gakgung or pyeonjeon, and dangpa.',
    effect: '+4% ranged accuracy, +2% defense.',
    mods: { rangedAccuracy: 0.04, defense: 0.02 },
    parts: { ranged: ['gakgung', 'pyeonjeon'], long: ['dangpa'] },
  },
  {
    id: 'musket-and-cutlass',
    name: 'Musket and cutlass',
    warriors: ['agojie'],
    req: 'Trade musket or rifle, and cutlass or razor.',
    effect: '+4% damage, +4% ranged accuracy.',
    mods: { power: 0.04, rangedAccuracy: 0.04 },
    parts: { ranged: ['agojie-musket', 'agojie-rifle'], main: ['agojie-cutlass', 'agojie-razor'] },
  },
  {
    id: 'akali-array',
    name: 'Quoits and steel',
    warriors: ['akali'],
    req: 'Chakram, tulwar or khanda, and dastar bunga.',
    effect: '+4% damage, +3% accuracy.',
    mods: { power: 0.04, accuracy: 0.03 },
    partial: [{ need: 2, mods: { power: 0.02 }, effect: '+2% damage.' }],
    parts: { ranged: ['chakram'], main: ['tulwar', 'akali-khanda'], head: ['dastar-bunga'] },
  },
  {
    id: 'war-garb',
    name: 'War garb',
    warriors: ['tlingit'],
    req: 'Slat armor and war helmet.',
    effect: '+5% armor coverage.',
    mods: { coverage: 0.05 },
    parts: { torso: ['slat-armor'], head: ['war-helmet'] },
  },
  {
    id: 'dagger-and-club',
    name: 'Dagger and club',
    warriors: ['tlingit'],
    req: 'Double dagger, and a war club or whalebone club.',
    effect: '+3% accuracy. Clinch: +4% accuracy.',
    mods: { accuracy: 0.03, grapple: 0.04 },
    parts: { main: ['tlingit-club', 'whalebone-club'], dagger: ['double-dagger'] },
  },
  {
    id: 'leiomano-and-lua',
    name: 'Leiomano and lua',
    warriors: ['hawaiian'],
    req: 'Leiomano and lua training.',
    effect: '+4% damage. Clinch: +4% accuracy.',
    mods: { power: 0.04, grapple: 0.04 },
    parts: { main: ['leiomano'], perks: ['lua'] },
  },
  {
    id: 'targe-and-dirk',
    name: 'Broadsword, targe and dirk',
    warriors: ['highlander'],
    req: 'Broadsword, targe and dirk.',
    effect: '+3% accuracy, +3% defense.',
    mods: { accuracy: 0.03, defense: 0.03 },
    partial: [{ need: 2, mods: { accuracy: 0.02 }, effect: '+2% accuracy.' }],
    parts: { main: ['broadsword'], shield: ['targe'], dagger: ['dirk'] },
  },
  {
    id: 'club-shield-slats',
    name: 'Club, shield and slats',
    warriors: ['haudenosaunee'],
    req: 'Ball-headed or gunstock club, shield and slat armor.',
    effect: '+3% damage, +4% defense.',
    mods: { power: 0.03, defense: 0.04 },
    partial: [{ need: 2, mods: { defense: 0.02 }, effect: '+2% defense.' }],
    parts: { main: ['ball-club', 'gunstock-club'], shield: ['hau-shield'], torso: ['hau-slat-armor'] },
  },
];

for (const s of SYNERGIES) {
  if (!s.parts) continue;
  const parts = Object.entries(s.parts);
  const holds = (ctx, slot, ids) => (slot === 'perks' ? ctx.perks.some((p) => ids.includes(p)) : isOneOf(ctx, slot, ids));
  s.progress = (ctx) => ({ have: parts.filter(([slot, ids]) => holds(ctx, slot, ids)).length, need: parts.length });
}

const possibleCache = new Map();

/** Synergies a warrior could ever activate. */
export function synergiesFor(warriorId, culture) {
  if (!possibleCache.has(warriorId)) {
    const pool = Object.values(ITEMS).filter((it) => it.culture === culture);
    possibleCache.set(
      warriorId,
      SYNERGIES.filter((s) => (s.warriors ? s.warriors.includes(warriorId) : s.possible(pool))),
    );
  }
  return possibleCache.get(warriorId);
}

/** A synergy's breakpoints, lowest first: its partial sets, then the full set. */
export function synergyTiers(s, need) {
  return [...(s.partial ?? []), { need, mods: s.mods, effect: s.effect }];
}

/**
 * Every relevant synergy with progress and whether it's active. tier: how
 * many breakpoints are reached (0 = none); effect and mods are that
 * breakpoint's (the full set's while none is). need: the full set's.
 */
export function synergyStatus(ctx, culture) {
  return synergiesFor(ctx.warriorId, culture).map((s) => {
    const { have, need } = s.progress(ctx);
    const tiers = synergyTiers(s, need);
    const tier = tiers.filter((t) => have >= t.need).length;
    const at = tiers[Math.max(0, tier - 1)];
    return {
      id: s.id,
      name: s.name,
      req: s.req,
      effect: tier ? at.effect : s.effect,
      mods: tier ? at.mods : s.mods,
      have,
      need,
      active: tier > 0,
      tier,
      tiers: tiers.map((t) => ({ need: t.need, effect: t.effect })),
    };
  });
}
