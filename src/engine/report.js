/**
 * Turns a fight result into text: a play-by-play log and a breakdown of why
 * it went the way it did. The breakdown matters more than it looks. In an
 * auto-battler it's the player's only feedback on their build.
 */
import { BAND_LABELS, BANDS } from '../data/constants.js';
import { ITEMS } from '../data/items/index.js';
import { ORDERS } from '../data/orders.js';
import { BATTLE_CRIES, TACTIC_OPTIONS, TACTIC_SWITCHES } from '../data/tactics.js';

const SEV_WORDS = ['a glancing blow', 'a wound', 'a serious wound', 'a grievous wound'];
const other = (side) => (side === 'a' ? 'b' : 'a');
const itemName = (id) => ITEMS[id]?.name ?? id;

export function formatEvent(e, names) {
  const A = names[e.who];
  const B = e.who ? names[other(e.who)] : '';
  switch (e.type) {
    case 'attack':
      return formatAttack(e, A, B);
    case 'move':
      return formatMove(e, names);
    case 'reload':
      return e.done ? `${A} finishes reloading the ${itemName(e.weapon)}.` : `${A} reloads the ${itemName(e.weapon)}…`;
    case 'stagger':
      return `${A} is staggered and can’t act.`;
    case 'exhausted':
      return `${A} is exhausted.`;
    case 'order':
      return `${A} ${ORDERS[e.order].log}.`;
    case 'switch':
      return `${A} ${TACTIC_SWITCHES.find((c) => c.id === e.when)?.log ?? 'changes plan'} and switches tactics: ${tacticsWords(e.tactics)}.`;
    case 'cry':
      return `${A} ${BATTLE_CRIES[e.kind].log}.`;
    case 'crowd':
      return e.with ? `The crowd is with ${A}.` : `The crowd turns from ${A}.`;
    // Horses (data/mounts.js): the horse is the item a rider learned.
    case 'mounted':
      return `${A} rides out on the ${itemName(e.horse)}.`;
    case 'charge':
      return e.braced
        ? `${A} charges with the ${itemName(e.weapon)}, but ${B} braces the ${itemName(e.by)}: the horse shies, and ${A} is thrown (${e.dmg} dmg).`
        : `${A} spurs the ${itemName(e.horse)} into a charge, ${itemName(e.weapon)} leveled!`;
    case 'dismount':
      return `${A} gets down from the ${itemName(e.horse)}.`;
    case 'death':
      if (e.cause === 'yielded') return `${A} yields.`;
      if (e.cause === 'first blood') return `${A} is badly wounded: first blood.`;
      // The munus: the beaten appeal, and the crowd decides.
      if (e.cause === 'missio') return `${A} is beaten and appeals for mercy. The crowd cries “Mitte!”, and ${A} is spared.`;
      if (e.cause === 'iugula') return `${A} is beaten and appeals for mercy, but the crowd cries “Iugula!”, and ${A} is killed.`;
      return e.cause === 'bled out' ? `${A} bleeds out.` : `${A} falls.`;
    case 'end':
      if (e.method === 'decision') return `Time is called. ${names[e.winner]} wins on condition.`;
      if (e.method === 'draw') return 'Time is called. Neither has the edge: draw.';
      if (e.method === 'mutual') return 'Both fighters fall: draw.';
      return `${names[e.winner]} wins.`;
    default:
      return null;
  }
}

function formatAttack(e, A, B) {
  const item = ITEMS[e.weapon];
  const wn = e.grip ? `${item.name} (${e.grip})` : item.name;
  const ranged = item.slot === 'ranged';
  const lead = ranged ? `${A} shoots the ${wn}` : `${A} attacks with the ${wn}`;
  const ammo = e.lastShot ? ' (last shot)' : '';
  if (e.outcome === 'misfire') return `${A}’s ${wn} misfires!${ammo}`;
  if (e.outcome === 'miss') return `${lead}: misses.${ammo}`;
  if (e.outcome === 'blocked') {
    if (e.fouled) return `${lead}: it sticks in ${B}’s shield, and ${B} has to drop it.${ammo}`;
    // A shield split (the holmgang): the next is taken up, if there's one left.
    if (e.split) {
      return e.shieldsLeft > 0
        ? `${lead}: it splits ${B}’s shield, and ${B} takes up another (${e.shieldsLeft} left).${ammo}`
        : `${lead}: it splits ${B}’s last shield.${ammo}`;
    }
    return `${lead}: blocked by ${B}’s shield.${ammo}`;
  }

  const how = ranged ? 'shot' : e.attackType;
  const draw = e.firstStrike ? (item.firstBlow ? 'First blow!' : 'Draw-cut!') : e.riposte ? 'Riposte!' : '';
  const head = `${A}’s ${wn} ${how} hits ${B}’s ${e.loc}${ammo}`;
  const armor = e.armor ? itemName(e.armor) : null;
  const sev = SEV_WORDS[e.sev];
  let line;
  switch (e.outcome) {
    case 'deflected':
      line = e.proof ? `${head}: the ${armor} is proof, and turns it.` : `${head}: turned by the ${armor} (${e.dmg}).`;
      break;
    case 'through':
      line = `${head}: drives through the ${armor}, ${e.dmg} dmg, ${sev}.`;
      break;
    case 'gap':
      line = `${head}: finds a gap in the ${armor}, ${e.dmg} dmg, ${sev}.`;
      break;
    default:
      line = `${head}: ${e.dmg} dmg, ${sev}.`;
  }
  if (e.woundLevel >= 3 && e.woundUp) {
    if (e.loc === 'arms') line += ' Arm disabled.';
    if (e.loc === 'legs') line += ' Leg crippled.';
  }
  if (e.chipped) line += ' The obsidian edge chips.';
  if (e.sundered) line += ` The ${armor} splits.`;
  if (e.bleeding) line += ' It bleeds hard.';
  if (e.steadied) line += ` The ${armor} takes the blow.`;
  if (e.stunned) line += ' Staggered!';
  if (e.knockedDown) line += ' Knocked down!';
  if (e.entangled) line += ' Caught in the net!';
  if (e.thrown) line += ' Thrown to the ground!';
  return draw ? `${draw} ${line}` : line;
}

function formatMove(e, names) {
  const to = BAND_LABELS[e.to];
  const A = names[e.who];
  const B = e.who ? names[other(e.who)] : '';
  switch (e.kind) {
    case 'both-close':
      return `Both close in, now at ${to}.`;
    case 'both-back':
      return `Both step back, now at ${to}.`;
    case 'contest':
      if (e.winner === e.who) return `${A} presses in and ${B} can’t keep away. Now at ${to}.`;
      return e.to === e.from ? `${B} keeps the distance.` : `${B} gives ground faster than ${A} can follow. Now at ${to}.`;
    case 'slip':
      return `${A} slips past the point of ${B}’s ${itemName(e.weapon)}. Now at ${to}.`;
    case 'stopped':
      return `${A} rushes for the clinch, but ${B}’s blow stops the rush.`;
    case 'advance':
      if (!e.ok) return `${A} tries to close but can’t.`;
      return e.to === 3 ? `${A} closes into the clinch.` : `${A} closes to ${to}.`;
    case 'retreat':
      return e.ok ? `${A} falls back to ${to}.` : `${A} tries to back off but can’t.`;
    case 'escape':
      return e.ok ? `${A} breaks free of the clinch.` : `${A} can’t break ${B}’s hold.`;
    default:
      return null;
  }
}

/** "Hold distance, aim anywhere, patient": a set of tactics in words. */
export function tacticsWords(tactics) {
  const name = (key) => TACTIC_OPTIONS[key].find((o) => o.id === tactics[key])?.name ?? tactics[key];
  return `${name('range')}, aim ${tactics.target === 'any' ? 'anywhere' : `at the ${name('target').toLowerCase()}`}, ${name('tempo').toLowerCase()}`;
}

/** @returns {{t: number, text: string, type: string}[]} */
export function logLines(result) {
  const lines = [];
  for (const e of result.events) {
    const text = formatEvent(e, result.names);
    if (text) lines.push({ t: e.t, text, type: e.type });
  }
  return lines;
}

export function formatLog(result) {
  return logLines(result).map((l) => `[${String(l.t).padStart(2, '0')}] ${l.text}`);
}

const METHOD_WORDS = {
  killed: 'killed',
  'bled out': 'bled out',
  yielded: 'yielded',
  'first blood': 'first blood',
  missio: 'the loser spared',
  iugula: 'killed at the crowd’s call',
  decision: 'on condition',
  draw: 'draw',
  mutual: 'both fell',
};

export function breakdown(result) {
  const { names, final } = result;
  const fighters = ['a', 'b'].map((side) => {
    const f = final[side];
    const s = f.stats;
    const weapons = Object.entries(s.byWeapon)
      .sort((x, y) => y[1].damage - x[1].damage)
      .map(([id, w]) => `${itemName(id)} ${w.hits}/${w.attacks} hits, ${w.damage} dmg${w.kills ? ', the kill' : ''}`);
    const wounds = Object.entries(f.wounds)
      .filter(([, v]) => v > 0)
      .map(([loc, v]) => `${loc} ${v}`);
    return {
      side,
      name: names[side],
      blood: f.blood,
      wounds: wounds.length ? wounds.join(', ') : 'none',
      attacks: s.attacks,
      hits: s.hits,
      hitPct: s.attacks ? Math.round((s.hits / s.attacks) * 100) : 0,
      damage: s.damage,
      turned: s.turned,
      gaps: s.gaps,
      blocks: s.blocks,
      misfires: s.misfires,
      weapons,
    };
  });

  const range = BANDS.map((b, i) => `${BAND_LABELS[i]} ${result.ticksAt[i]}`).join(' · ');
  const kill = result.events.find((e) => e.type === 'death');
  let decisive = null;
  if (kill) {
    const blow = [...result.events].reverse().find((e) => e.type === 'attack' && e.dmg > 0 && e.who !== kill.who);
    if (blow) decisive = formatEvent(blow, names);
  }

  return {
    swing: swing(result),
    headline: result.winner
      ? `${names[result.winner]} wins (${METHOD_WORDS[result.method]}, ${result.ticks} ticks)`
      : `Draw (${METHOD_WORDS[result.method]}, ${result.ticks} ticks)`,
    range,
    fighters,
    decisive,
  };
}

export function breakdownLines(result) {
  const b = breakdown(result);
  const out = [b.headline, `Time at range: ${b.range}`];
  for (const f of b.fighters) {
    out.push('');
    out.push(`${f.name}: ${f.blood} blood left · wounds: ${f.wounds}`);
    out.push(`  ${f.attacks} attacks, ${f.hits} hits (${f.hitPct}%), ${f.damage} dmg dealt`);
    out.push(`  blows turned by armor ${f.turned} · gaps found ${f.gaps} · shield blocks ${f.blocks}${f.misfires ? ` · misfires ${f.misfires}` : ''}`);
    for (const w of f.weapons) out.push(`  - ${w}`);
  }
  if (b.decisive) {
    out.push('');
    out.push(`Decisive blow: ${b.decisive}`);
  }
  const s = b.swing;
  if (s && (s.blow !== b.decisive || s.comeback)) {
    out.push('');
    out.push(`${result.names[result.winner]} took the lead for good at tick ${s.t}: ${s.blow}`);
    if (s.comeback) out.push(s.comeback);
  }
  return out;
}

/** A deficit in blood this big, overturned, is called a comeback. */
export const COMEBACK = 15;

/**
 * How the fight swung, from the blood each side had left at every tick: the
 * tick its winner went ahead for good, what did it (their biggest blow since
 * they were last level or behind, or the loser's bleeding), and a comeback
 * if they were well behind first. Null for a draw, and when the winner was
 * never ahead in blood (a decision on condition).
 * Returns { t, blow, comeback } (comeback: a sentence, or null).
 */
export function swing(result) {
  const w = result.winner;
  if (!w) return null;
  const l = other(w);
  const { names } = result;
  const snaps = result.events.filter((e) => e.type === 'tick');
  let last = -1;
  let worst = 0;
  let worstT = 0;
  snaps.forEach((s, i) => {
    const lead = s[w].blood - s[l].blood;
    if (lead <= 0) last = i;
    if (lead < worst) {
      worst = lead;
      worstT = s.t;
    }
  });
  if (last + 1 >= snaps.length) return null;
  const t = snaps[last + 1].t;
  const from = last >= 0 ? snaps[last].t : -1;
  let blow = null;
  for (const e of result.events) {
    if (e.type === 'attack' && e.who === w && e.dmg > 0 && e.t > from && e.t <= t && (!blow || e.dmg > blow.dmg)) blow = e;
  }
  const text = blow ? formatEvent(blow, names) : `${names[l]} lost more blood to wounds than ${names[w]}.`;
  const comeback = -worst >= COMEBACK ? `${names[w]} came back from ${-worst} blood behind (tick ${worstT}).` : null;
  return { t, blow: text, comeback };
}
