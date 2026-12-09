/**
 * Fight codes: a fight as a short string that can be copied, pasted and
 * played again. Fights are deterministic, so the two builds, the seed, the
 * battlefield and the names are all a replay needs.
 *
 *   encodeFight({ a, b, seed, arena, names, round }) → "FOD-…"
 *   decodeFight(code) → { ok: true, fight, sameRules } | { ok: false, error }
 *
 * The code is "FOD-" and the base64url (UTF-8) of a text payload:
 *
 *   1|stamp|round|seed|arena|nameA|nameB|buildA|buildB
 *
 * Free text (seed, names) escapes "%" and "|" as %25 and %7C. A build is
 *
 *   warrior;loadout;perks;relics;tactics;order;drill;wounds[;supplies]
 *
 *   loadout  GEAR_SLOTS in order, "," between: "" empty, "id", or "id*q"
 *   perks    ids, "," between
 *   relics   ids, "," between, or "-" if the build has no relics list
 *   tactics  range/target/tempo, then "~when~range/target/tempo" for a
 *            switch (an empty part is a tactic the switch leaves alone)
 *   order    battle order id, or ""
 *   drill    a number, or ""
 *   wounds   loc:level, "," between, or ""
 *   supplies battle supply ids, "," between: only when the build carries
 *            some, so builds without write what they always did
 *
 * stamp is rulesStamp(): a hash of the data and AI tuning, and of the rules
 * a run is replayed by (how bots and rivals shop, twists, Heroic levels), so
 * the online server can turn away a build whose runs it would replay
 * differently. A code from other rules still plays, but may not play out
 * the same; decodeFight says so.
 * godot/engine/replay.gd is the port; tests/golden/replays.json checks both
 * write the same codes.
 *
 * Build codes carry one build, for duels between friends:
 *
 *   encodeBuild({ build, name, round }) → "DUEL-…"
 *   decodeBuild(code) → { ok: true, entry: { build, name, round }, sameRules } | { ok: false, error }
 *   duelFight(codeA, codeB) → { ok: true, fight, sameRules } | { ok: false, error }
 *
 * The payload is "1|stamp|round|name|build". A duel puts the two codes in
 * a fixed order and seeds the fight from both, so each side gets the same
 * fight whichever code they paste first.
 */
import { STAND_RULES } from '../data/laststand.js';
import { ARENAS } from '../data/arenas.js';
import { BOT_RULES } from '../data/bots.js';
import { CHAMPION_RULES, CHAMPIONS } from '../data/champions.js';
import { CUSTOMS } from '../data/customs.js';
import { HEROIC_LEVELS } from '../data/heroic.js';
import { MUTATORS } from '../data/mutators.js';
import { ALT_KITS } from '../data/kits.js';
import { NEMESIS_RULES, RIVAL_NAMES, RIVAL_STYLES } from '../data/rivals.js';
import * as CONSTANTS from '../data/constants.js';
import { ALL_ITEMS, ITEMS } from '../data/items/index.js';
import { MATERIALS } from '../data/materials.js';
import { ORDERS } from '../data/orders.js';
import { SUPPLIES } from '../data/supplies.js';
import { SYNERGIES } from '../data/synergies.js';
import { ALLIES, TEAM_BY_ID, TEAM_SYNERGIES, TEAM_WEIGHTS } from '../data/teams.js';
import { BATTLE_CRIES, DEFAULT_TACTICS, TACTIC_OPTIONS, TACTIC_SWITCHES } from '../data/tactics.js';
import { WARRIORS } from '../data/warriors.js';
import { AI_TUNING } from './ai.js';
import { arenaFor } from './arena.js';
import { hashSeed } from './rng.js';
import { RULES } from './run.js';

export const CODE_PREFIX = 'FOD-';
export const CODE_VERSION = 1;
export const BUILD_PREFIX = 'DUEL-';
const { GEAR_SLOTS } = CONSTANTS;
const TACTIC_KEYS = ['range', 'target', 'tempo'];

let stamp = null;

/** A short hash of everything that decides a fight (data and AI tuning) or how a run replays (bots, rivals, twists, Heroic levels). */
export function rulesStamp() {
  stamp ??= hashSeed(
    JSON.stringify([
      ALL_ITEMS,
      WARRIORS,
      CONSTANTS,
      MATERIALS,
      SYNERGIES,
      ARENAS,
      ORDERS,
      SUPPLIES,
      CHAMPIONS,
      TACTIC_OPTIONS,
      TACTIC_SWITCHES,
      DEFAULT_TACTICS,
      BATTLE_CRIES,
      AI_TUNING,
      BOT_RULES,
      RIVAL_STYLES,
      RIVAL_NAMES,
      NEMESIS_RULES,
      MUTATORS,
      CUSTOMS,
      HEROIC_LEVELS,
      CHAMPION_RULES,
      ALT_KITS,
      TEAM_SYNERGIES,
      TEAM_WEIGHTS,
      ALLIES,
      STAND_RULES,
      RULES,
    ]),
  ).toString(36);
  return stamp;
}

const esc = (s) => String(s).replaceAll('%', '%25').replaceAll('|', '%7C');
const unesc = (s) => s.replaceAll('%7C', '|').replaceAll('%25', '%');

function tacticsText(t) {
  return TACTIC_KEYS.map((k) => t[k] ?? '').join('/');
}

function tacticsFrom(s) {
  const out = {};
  s.split('/').forEach((v, i) => {
    if (v !== '' && i < TACTIC_KEYS.length) out[TACTIC_KEYS[i]] = v;
  });
  return out;
}

function buildText(b) {
  const loadout = GEAR_SLOTS.map((slot) => {
    const e = b.loadout?.[slot];
    return !e ? '' : e.q > 1 ? `${e.id}*${e.q}` : e.id;
  }).join(',');
  let tactics = tacticsText(b.tactics ?? {});
  if (b.tactics?.switch) tactics += `~${b.tactics.switch.when}~${tacticsText(b.tactics.switch.then ?? {})}`;
  // Wounds by location, and blood if the build starts short of it (a Last
  // stand's), in one field: "arms:1,blood:62".
  const wounds = [...Object.entries(b.wounds ?? {}), ...(b.blood != null ? [['blood', b.blood]] : [])]
    .map(([loc, lvl]) => `${loc}:${lvl}`)
    .join(',');
  return [
    b.warriorId,
    loadout,
    (b.perks ?? []).join(','),
    b.relics ? b.relics.join(',') : '-',
    tactics,
    b.order ?? '',
    b.drill != null ? String(b.drill) : '',
    wounds,
    // Supplies, then team synergies (Duo), each only when there are some
    // (supplies empty before team synergies when there are none).
    ...(b.supplies?.length || b.team?.length ? [(b.supplies ?? []).join(',')] : []),
    ...(b.team?.length ? [b.team.join(',')] : []),
  ].join(';');
}

const list = (s) => (s === '' ? [] : s.split(','));

/** The fight's battle cries as a code's field: "a:12:press,b:20:fallback". */
function cryText(fight) {
  return ['a', 'b']
    .filter((side) => fight[side].cry)
    .map((side) => `${side}:${fight[side].cry.t}:${fight[side].cry.kind}`)
    .join(',');
}

function buildFrom(s) {
  const p = s.split(';');
  if (p.length < 8 || p.length > 10) throw new Error('build');
  const [warriorId, loadoutText, perks, relics, tactics, order, drill, wounds, supplies, team] = p;
  if (!WARRIORS[warriorId]) throw new Error(`warrior ${warriorId}`);
  const parts = loadoutText.split(',');
  if (parts.length !== GEAR_SLOTS.length) throw new Error('loadout');
  const loadout = {};
  GEAR_SLOTS.forEach((slot, i) => {
    if (parts[i] === '') return void (loadout[slot] = null);
    const [id, q] = parts[i].split('*');
    if (!ITEMS[id]) throw new Error(`item ${id}`);
    loadout[slot] = { id, q: q ? Number(q) : 1 };
  });
  const [main, when, then] = tactics.split('~');
  const build = { warriorId, loadout, perks: list(perks), tactics: tacticsFrom(main) };
  if (when !== undefined) build.tactics.switch = { when, then: tacticsFrom(then ?? '') };
  if (relics !== '-') build.relics = list(relics);
  if (order !== '') {
    if (!ORDERS[order]) throw new Error(`order ${order}`);
    build.order = order;
  }
  if (drill !== '') build.drill = Number(drill);
  if (wounds !== '') {
    const all = list(wounds).map((w) => {
      const [loc, lvl] = w.split(':');
      return [loc, Number(lvl)];
    });
    const locs = all.filter(([loc]) => loc !== 'blood');
    if (locs.length) build.wounds = Object.fromEntries(locs);
    const blood = all.find(([loc]) => loc === 'blood');
    if (blood) build.blood = blood[1];
  }
  if (supplies !== undefined && supplies !== '') {
    build.supplies = list(supplies);
    for (const id of build.supplies) if (!SUPPLIES[id]) throw new Error(`supply ${id}`);
  }
  if (team !== undefined) {
    build.team = list(team);
    for (const id of build.team) if (!TEAM_BY_ID[id]) throw new Error(`team ${id}`);
  }
  return build;
}

/**
 * @param {{a: object, b: object, seed: string|number, arena?: string|null,
 *   names?: {a: string, b: string}|null, round?: number|null}} fight
 */
export function encodeFight(fight) {
  const text = [
    CODE_VERSION,
    rulesStamp(),
    fight.round ?? '',
    esc(fight.seed),
    fight.arena ?? '',
    esc(fight.names?.a ?? ''),
    esc(fight.names?.b ?? ''),
    buildText(fight.a),
    buildText(fight.b),
    // Battle cries, only when there was one: "a:12:press" (codes from before
    // cries have none); empty before a custom if there was none.
    ...(fight.a.cry || fight.b.cry || fight.custom ? [fight.a.cry || fight.b.cry ? cryText(fight) : ''] : []),
    // The duel custom (data/customs.js), only when there was one.
    ...(fight.custom ? [fight.custom] : []),
  ].join('|');
  return CODE_PREFIX + toBase64Url(new TextEncoder().encode(text));
}

/** The fight a code holds. Spaces and line breaks around and inside it are ignored. */
export function decodeFight(code) {
  const s = String(code ?? '').replace(/\s+/g, '');
  if (!s.startsWith(CODE_PREFIX)) return { ok: false, error: 'That isn’t a fight code. They start with FOD-.' };
  let text;
  try {
    text = new TextDecoder('utf-8', { fatal: true }).decode(fromBase64Url(s.slice(CODE_PREFIX.length)));
  } catch {
    return { ok: false, error: 'That fight code is damaged. Copy the whole code and try again.' };
  }
  const p = text.split('|');
  if (p[0] !== String(CODE_VERSION)) return { ok: false, error: 'That fight code is from another version of the game.' };
  if (p.length < 9 || p.length > 11) return { ok: false, error: 'That fight code is damaged. Copy the whole code and try again.' };
  const [, codeStamp, round, seed, arena, nameA, nameB, a, b, cries, custom] = p;
  try {
    if (arena !== '' && !ARENAS[arena]) throw new Error(`arena ${arena}`);
    if (custom !== undefined && !Object.hasOwn(CUSTOMS, custom)) throw new Error(`custom ${custom}`);
    const fight = {
      a: buildFrom(a),
      b: buildFrom(b),
      seed: unesc(seed),
      arena: arena === '' ? null : arena,
      names: nameA === '' && nameB === '' ? null : { a: unesc(nameA), b: unesc(nameB) },
      round: round === '' ? null : Number(round),
    };
    if (custom !== undefined) fight.custom = custom;
    for (const c of list(cries ?? '')) {
      const [side, t, kind] = c.split(':');
      if ((side !== 'a' && side !== 'b') || !Object.hasOwn(BATTLE_CRIES, kind)) throw new Error(`cry ${c}`);
      fight[side].cry = { t: Number(t), kind };
    }
    return { ok: true, fight, sameRules: codeStamp === rulesStamp() };
  } catch {
    return { ok: false, error: 'That fight code uses gear or warriors this version of the game doesn’t have.' };
  }
}

/** Text with every space and line break taken out, as codes are pasted. */
const squeeze = (code) => String(code ?? '').replace(/\s+/g, '');

/** @param {{build: object, name?: string|null, round?: number|null}} entry */
export function encodeBuild(entry) {
  const text = [CODE_VERSION, rulesStamp(), entry.round ?? '', esc(entry.name ?? ''), buildText(entry.build)].join('|');
  return BUILD_PREFIX + toBase64Url(new TextEncoder().encode(text));
}

/** The build a code holds. Spaces and line breaks around and inside it are ignored. */
export function decodeBuild(code) {
  const s = squeeze(code);
  if (!s.startsWith(BUILD_PREFIX)) return { ok: false, error: 'That isn’t a build code. They start with DUEL-.' };
  let text;
  try {
    text = new TextDecoder('utf-8', { fatal: true }).decode(fromBase64Url(s.slice(BUILD_PREFIX.length)));
  } catch {
    return { ok: false, error: 'That build code is damaged. Copy the whole code and try again.' };
  }
  const p = text.split('|');
  if (p[0] !== String(CODE_VERSION)) return { ok: false, error: 'That build code is from another version of the game.' };
  if (p.length !== 5) return { ok: false, error: 'That build code is damaged. Copy the whole code and try again.' };
  const [, codeStamp, round, name, build] = p;
  try {
    const entry = { build: buildFrom(build), name: name === '' ? null : unesc(name), round: round === '' ? null : Number(round) };
    return { ok: true, entry, sameRules: codeStamp === rulesStamp() };
  } catch {
    return { ok: false, error: 'That build code uses gear or warriors this version of the game doesn’t have.' };
  }
}

/**
 * The duel between two build codes. The codes are put in order (the
 * smaller first, as side a) and the seed and battlefield come from both,
 * so the same two codes give the same fight on every machine. Names
 * default to the warrior's; the round is the later of the two.
 */
export function duelFight(codeA, codeB) {
  const codes = [squeeze(codeA), squeeze(codeB)];
  const decoded = codes.map(decodeBuild);
  const bad = decoded.find((d) => !d.ok);
  if (bad) return bad;
  if (codes[0] === codes[1]) return { ok: false, error: 'Those are the same build. Paste your friend’s code as the second one.' };
  const order = codes[0] < codes[1] ? [0, 1] : [1, 0];
  const [a, b] = order.map((i) => decoded[i].entry);
  const seed = `duel:${hashSeed(`${codes[order[0]]}|${codes[order[1]]}`).toString(36)}`;
  const nameOf = (e) => e.name ?? WARRIORS[e.build.warriorId].name;
  const rounds = [a.round, b.round].filter((r) => r != null);
  const fight = {
    a: a.build,
    b: b.build,
    seed,
    // Never round 1's open field: any battlefield can come up.
    arena: arenaFor(seed, 2),
    names: { a: nameOf(a), b: nameOf(b) },
    round: rounds.length ? Math.max(...rounds) : null,
  };
  return { ok: true, fight, sameRules: decoded.every((d) => d.sameRules) };
}

/**
 * Debate codes carry a debate (matchup.js runDebate): the two sides, the
 * round drafts come from, the battlefield, the number of fights and the
 * seed, so anyone who opens one gets the same fights and the same answer.
 *
 *   encodeDebate(spec) → "DEBATE-…"
 *   decodeDebate(code) → { ok: true, debate: spec, sameRules } | { ok: false, error }
 *
 * The payload is "1|stamp|n|round|arena|seed|sideA|sideB", where a side is
 * "kit;warrior", "drafts;warrior" or "build;name;" and a build as fight
 * codes write it.
 */
export const DEBATE_PREFIX = 'DEBATE-';
const DEBATE_SOURCES = ['kit', 'drafts', 'build'];

function sideText(s) {
  return s.from === 'build' ? `build;${esc(s.name ?? '').replaceAll(';', '%3B')};${buildText(s.build)}` : `${s.from};${s.warrior}`;
}

function sideFrom(text) {
  const i = text.indexOf(';');
  const from = text.slice(0, i);
  if (i < 0 || !DEBATE_SOURCES.includes(from)) throw new Error('side');
  const rest = text.slice(i + 1);
  if (from !== 'build') {
    if (!WARRIORS[rest]) throw new Error(`warrior ${rest}`);
    return { from, warrior: rest };
  }
  const j = rest.indexOf(';');
  if (j < 0) throw new Error('side');
  const name = unesc(rest.slice(0, j).replaceAll('%3B', ';'));
  const side = { from, build: buildFrom(rest.slice(j + 1)) };
  if (name !== '') side.name = name;
  return side;
}

/** @param {{a: object, b: object, round: number, arena: string|null, n: number, seed: string}} spec */
export function encodeDebate(spec) {
  const text = [CODE_VERSION, rulesStamp(), spec.n, spec.round, spec.arena ?? '', esc(spec.seed), sideText(spec.a), sideText(spec.b)].join('|');
  return DEBATE_PREFIX + toBase64Url(new TextEncoder().encode(text));
}

/** The debate a code holds. Spaces and line breaks around and inside it are ignored. */
export function decodeDebate(code) {
  const s = squeeze(code);
  if (!s.startsWith(DEBATE_PREFIX)) return { ok: false, error: 'That isn’t a debate code. They start with DEBATE-.' };
  let text;
  try {
    text = new TextDecoder('utf-8', { fatal: true }).decode(fromBase64Url(s.slice(DEBATE_PREFIX.length)));
  } catch {
    return { ok: false, error: 'That debate code is damaged. Copy the whole code and try again.' };
  }
  const p = text.split('|');
  if (p[0] !== String(CODE_VERSION)) return { ok: false, error: 'That debate code is from another version of the game.' };
  const [, codeStamp, n, round, arena, seed, a, b] = p;
  if (p.length !== 8 || !/^\d+$/.test(n) || !/^\d+$/.test(round) || Number(n) < 1)
    return { ok: false, error: 'That debate code is damaged. Copy the whole code and try again.' };
  try {
    if (arena !== '' && !ARENAS[arena]) throw new Error(`arena ${arena}`);
    const debate = {
      a: sideFrom(a),
      b: sideFrom(b),
      round: Number(round),
      arena: arena === '' ? null : arena,
      n: Number(n),
      seed: unesc(seed),
    };
    return { ok: true, debate, sameRules: codeStamp === rulesStamp() };
  } catch {
    return { ok: false, error: 'That debate code uses gear or warriors this version of the game doesn’t have.' };
  }
}

const B64 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';

/** base64url without padding. */
export function toBase64Url(bytes) {
  let out = '';
  for (let i = 0; i < bytes.length; i += 3) {
    const n = (bytes[i] << 16) | ((bytes[i + 1] ?? 0) << 8) | (bytes[i + 2] ?? 0);
    const chars = Math.min(4, Math.ceil(((bytes.length - i) * 8) / 6));
    for (let k = 0; k < chars; k++) out += B64[(n >> (18 - 6 * k)) & 63];
  }
  return out;
}

export function fromBase64Url(s) {
  if (s.length % 4 === 1) throw new Error('length');
  const bytes = [];
  let n = 0;
  let bits = 0;
  for (const ch of s) {
    const v = B64.indexOf(ch);
    if (v < 0) throw new Error('char');
    n = (n << 6) | v;
    bits += 6;
    if (bits >= 8) {
      bits -= 8;
      bytes.push((n >> bits) & 255);
    }
  }
  return new Uint8Array(bytes);
}
