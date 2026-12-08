/**
 * Text-first UI with a minimal fight HUD. All game logic lives in
 * src/engine; this file only renders and dispatches.
 */
import { ARENAS } from '../data/arenas.js';
import { CHAMPION_RULES, CHAMPIONS } from '../data/champions.js';
import { EVENTS } from '../data/events.js';
import { BAND_LABELS, GEAR_SLOTS, SLOT_LABELS } from '../data/constants.js';
import { ITEMS } from '../data/items/index.js';
import { ORDER_IDS, ORDERS } from '../data/orders.js';
import { SYNERGIES } from '../data/synergies.js';
import { TACTIC_OPTIONS, TACTIC_SWITCHES } from '../data/tactics.js';
import { WARRIORS, WARRIOR_IDS } from '../data/warriors.js';
import { arenaForRun, fightRulesForRun } from '../engine/arena.js';
import { opponentForRun } from '../engine/bot.js';
import { iconicBuild } from '../engine/builds.js';
import { simulateFight } from '../engine/combat.js';
import { describeItem, stars } from '../engine/describe.js';
import { buildSynergies, deriveFighter } from '../engine/fighter.js';
import { buildValue, runDraftedMatchup, runMatchup } from '../engine/matchup.js';
import { breakdown, logLines } from '../engine/report.js';
import * as Lobby from '../engine/lobby.js';
import * as Run from '../engine/run.js';

const SAVE_KEY = 'fight-or-die.run.v1';
/** An unfinished draft, so reloading can't buy a better pick position. */
const DRAFT_KEY = 'fight-or-die.draft.v1';
const TICK_MS = 420;
const LAB_ROUND = 6;
const app = document.getElementById('app');

const state = {
  screen: 'title',
  run: loadRun(),
  draft: loadDraft(),
  fight: null, // { result, opponent, outcome, round }
  lab: { a: 'samurai', b: 'knight', n: 1000, mode: 'iconic', result: null, running: false },
  flash: null,
};
let playback = null;

// ── Persistence (per-browser convenience only) ───────────
function loadRun() {
  try {
    const run = JSON.parse(localStorage.getItem(SAVE_KEY) ?? 'null');
    return run?.version === 1 && WARRIORS[run.warriorId] ? Run.migrate(run) : null;
  } catch {
    return null;
  }
}
function loadDraft() {
  try {
    const d = JSON.parse(localStorage.getItem(DRAFT_KEY) ?? 'null');
    return d?.version === 1 && Array.isArray(d.order) && Array.isArray(d.offered) ? d : null;
  } catch {
    return null;
  }
}
function saveDraft() {
  try {
    if (state.draft) localStorage.setItem(DRAFT_KEY, JSON.stringify(state.draft));
    else localStorage.removeItem(DRAFT_KEY);
  } catch {
    /* storage unavailable */
  }
}
function saveRun() {
  try {
    if (state.run) localStorage.setItem(SAVE_KEY, JSON.stringify(state.run));
    else localStorage.removeItem(SAVE_KEY);
  } catch {
    /* storage unavailable: the run just won't survive a reload */
  }
}

// ── Helpers ──────────────────────────────────────────────
const esc = (s) =>
  String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);
const pct = (x, n) => (n ? Math.round((100 * x) / n) : 0);
const newSeed = () => Date.now().toString(36) + Math.floor(Math.random() * 1e9).toString(36);
const synergyName = (id) => SYNERGIES.find((s) => s.id === id)?.name ?? id;
const initial = (warriorId) => WARRIORS[warriorId].name[0];

/** "When badly hurt: Hold distance · Patient": a tactics switch in words. */
function switchText(sw) {
  const when = TACTIC_SWITCHES.find((c) => c.id === sw.when)?.name ?? sw.when;
  const changes = Object.keys(TACTIC_OPTIONS)
    .filter((k) => sw.then[k])
    .map((k) => TACTIC_OPTIONS[k].find((o) => o.id === sw.then[k])?.name);
  return `When ${when.toLowerCase()}: ${changes.length ? changes.join(' · ') : 'no change set'}`;
}

/** The Plan B controls: when the switch fires, and what each tactic changes to. */
function planB(r) {
  const sw = r.tactics.switch;
  const opt = (value, text, on) => `<option value="${value}" ${on ? 'selected' : ''}>${esc(text)}</option>`;
  const when = `<label class="tactic"><span>Plan B: when</span>
    <select data-switch="when">${opt('', 'Never', !sw)}${TACTIC_SWITCHES.map((c) => opt(c.id, c.name, sw?.when === c.id)).join('')}</select>
    <small class="muted">${esc(sw ? TACTIC_SWITCHES.find((c) => c.id === sw.when)?.desc ?? '' : 'Change tactics once, mid-fight, when something happens.')}</small></label>`;
  if (!sw) return when;
  const thens = Object.entries(TACTIC_OPTIONS)
    .map(([key, opts]) => {
      const keep = opts.find((o) => o.id === r.tactics[key])?.name;
      return `<label class="tactic"><span>then ${esc(key)}</span>
        <select data-switch="${key}">${opt('', `Keep (${keep})`, !sw.then[key])}${opts.map((o) => opt(o.id, o.name, sw.then[key] === o.id)).join('')}</select></label>`;
    })
    .join('');
  return when + thens;
}

/** The battle order picker: one fight only, paid now, refunded if changed. */
function orderPicker(r) {
  const held = r.order ? ORDERS[r.order] : null;
  const refund = held?.cost ?? 0;
  const options = ORDER_IDS.map((id) => {
    const o = ORDERS[id];
    const why =
      o.needs === 'ranged' && !r.loadout.ranged ? 'needs a ranged weapon' : id !== r.order && o.cost > r.gold + refund ? 'not enough gold' : '';
    return `<option value="${id}" ${id === r.order ? 'selected' : ''} ${why ? 'disabled' : ''} title="${esc(o.effect)}">${esc(o.name)} · ${o.cost}g${why ? ` (${why})` : ''}</option>`;
  });
  return `<label class="tactic"><span>Battle order</span>
    <select data-order="1"><option value="" ${held ? '' : 'selected'}>None</option>${options.join('')}</select>
    <small class="muted">${held ? `${esc(held.effect)} <em>${esc(held.note)}</em>` : 'For the next fight only. Paid now; changing it refunds the old one.'}</small></label>`;
}

function gearList(build) {
  const gear = GEAR_SLOTS.map((s) => build.loadout[s])
    .filter(Boolean)
    .map((e) => esc(ITEMS[e.id].name) + (e.q > 1 ? ` ${stars(e.q)}` : ''));
  const perks = build.perks.map((p) => esc(ITEMS[p].name));
  const relics = (build.relics ?? []).map((p) => esc(ITEMS[p].name));
  const t = build.tactics;
  const tac = Object.keys(TACTIC_OPTIONS)
    .map((k) => TACTIC_OPTIONS[k].find((o) => o.id === t[k])?.name)
    .join(' · ');
  const syn = buildSynergies(build).filter((s) => s.active).map((s) => esc(s.name));
  return [
    gear.join(', '),
    perks.length ? `<span class="muted">Training:</span> ${perks.join(', ')}` : '',
    relics.length ? `<span class="muted">Relics:</span> ${relics.join(', ')}` : '',
    syn.length ? `<span class="muted">Synergies:</span> ${syn.join(', ')}` : '',
    `<span class="muted">Tactics:</span> ${esc(tac)}`,
    t.switch ? `<span class="muted">Plan B:</span> ${esc(switchText(t.switch))}` : '',
    build.order ? `<span class="muted">Battle order:</span> ${esc(ORDERS[build.order].name)}: ${esc(ORDERS[build.order].effect)}` : '',
  ]
    .filter(Boolean)
    .join('<br>');
}

function statusBar(r) {
  return `<header class="status">
    <strong>Fight or Die</strong>
    <span>${esc(WARRIORS[r.warriorId].name)}</span>
    <span>Round ${r.round}</span>
    <span>Wins ${r.wins}/${Run.RULES.winsToFinish}</span>
    <span>Lives ${r.lives}</span>
    <span class="gold">${r.gold}g</span>
  </header>`;
}

const flash = () => (state.flash ? `<p class="flash" role="alert">${esc(state.flash)}</p>` : '');

/** Which synergies buying shop slot i would switch on or off. */
/** "Jaguar regalia (2)": a synergy at its breakpoint; the count only for tiered ones. */
function synergyLabel(s) {
  return s.tiers.length > 1 && s.tier ? `${s.name} (${s.tiers[s.tier - 1].need})` : s.name;
}

/**
 * What buying shop slot i would do to your synergies: labels of those it
 * switches on or takes up a breakpoint (on), and of those it drops or
 * takes down one (off, as they'd be after).
 */
function synergyDelta(run, i) {
  const tiers = (r) => new Map(buildSynergies(Run.toBuild(r)).map((s) => [s.id, s]));
  const before = tiers(run);
  const trial = structuredClone(run);
  trial.gold = Infinity;
  if (!Run.buy(trial, i).ok) return { on: [], off: [] };
  const after = [...tiers(trial).values()];
  return {
    on: after.filter((s) => s.tier > (before.get(s.id)?.tier ?? 0)).map(synergyLabel),
    off: after.filter((s) => s.tier < (before.get(s.id)?.tier ?? 0)).map((s) => (s.tier ? synergyLabel(s) : s.name)),
  };
}

// ── Views ────────────────────────────────────────────────
function titleView() {
  const r = state.run;
  const cont =
    r && r.status === 'shopping'
      ? `<section><button class="primary" data-act="continue-run">Continue run: ${esc(WARRIORS[r.warriorId].name)}, round ${r.round}, ${r.wins} wins</button></section>`
      : '';
  const cards = WARRIOR_IDS.map((id) => {
    const w = WARRIORS[id];
    const kit = Object.values(w.startingKit).map((i) => esc(ITEMS[i].name)).join(', ');
    return `<article class="card">
      <div class="row"><h3>${esc(w.name)}</h3><span class="token sm" data-w="${id}">${initial(id)}</span></div>
      <p class="tag">${esc(w.era)}</p>
      <p>${esc(w.blurb)}</p>
      <p class="small muted">Passive: ${esc(w.passive.name)}. ${esc(w.passive.desc)}</p>
      <p class="small muted">Starts with: ${kit}</p>
    </article>`;
  }).join('');
  return `
    <header class="top">
      <h1>Fight or Die</h1>
      <p class="muted">Prototype: a loadout auto-battler with historical warriors.</p>
    </header>
    ${cont}
    <section>
      <h2>New run</h2>
      <p><button class="primary" data-act="new-run">${state.draft ? 'Back to the draft' : 'Draft your warrior'} →</button></p>
      <p class="small muted">You and five rivals take turns picking a warrior in a random order. Each warrior goes to one of you, so someone may take yours first.
      The rivals you draft against are the opponents you meet, and their gear grows round by round.</p>
      <div class="grid">${cards}</div>
      <p class="small muted">Buy gear between fights and set your tactics. Your warrior then fights a drafted rival on their own.
      ${Run.RULES.winsToFinish} wins completes a run. Losing ${Run.RULES.lives} times ends it. Buying an item you already own upgrades it.
      Unspent gold earns interest.</p>
    </section>
    <section>
      <h2>Matchup lab</h2>
      <p>Pick any two warriors and run the fight 1,000 times.</p>
      <button data-act="open-lab">Open lab</button>
    </section>`;
}

const seatName = (seat) => (seat === Lobby.PLAYER ? 'You' : `Rival ${seat.slice(1)}`);

function draftView() {
  const d = state.draft;
  const mine = Lobby.onTheClock(d) === Lobby.PLAYER;
  const free = Lobby.available(d);
  const seats = d.order
    .map((seat, i) => {
      const w = d.picks[seat];
      const now = i === d.turn;
      return `<li class="${seat === Lobby.PLAYER ? 'you' : ''}${now ? ' now' : ''}">
        <span class="muted">${i + 1}.</span> <strong>${seatName(seat)}</strong>
        ${w ? `<span class="token sm" data-w="${w}">${initial(w)}</span> ${esc(WARRIORS[w].name)}` : now ? '<em>picking…</em>' : ''}
      </li>`;
    })
    .join('');
  const takenBy = Object.fromEntries(Object.entries(d.picks).map(([seat, w]) => [w, seat]));
  const cards = d.offered.map((id) => {
    const w = WARRIORS[id];
    const by = takenBy[id];
    return `<article class="card${by ? ' sold' : ''}">
      <div class="row"><h3>${esc(w.name)}</h3><span class="token sm" data-w="${id}">${initial(id)}</span></div>
      <p class="small">${esc(w.blurb)}</p>
      ${by ? `<p class="tag">Taken by ${by === Lobby.PLAYER ? 'you' : seatName(by)}</p>` : ''}
      ${mine && free.includes(id) ? `<button class="primary" data-act="draft-pick" data-warrior="${id}">Pick ${esc(w.name)}</button>` : ''}
    </article>`;
  }).join('');
  const done = Lobby.isDone(d);
  return `
    <header class="top"><h1>Warrior draft</h1>
      <p class="muted">${done ? `You drafted the ${esc(WARRIORS[d.picks[Lobby.PLAYER]].name)}. Your rivals, in the order you meet them, are below.` : 'Your pick. The rivals ahead of you have chosen.'}</p>
    </header>
    <section><ol class="draft-order">${seats}</ol></section>
    ${done ? `<p><button class="primary" data-act="draft-start">Start the run →</button></p>` : ''}
    <section><div class="grid">${cards}</div></section>
    <p><button class="ghost" data-act="home">Back</button></p>`;
}

/** " vs Musashi" or " vs the Viking" for the fight button. */
function fightTarget(r) {
  const champ = Run.championRound(r);
  if (champ) return ` vs ${esc(CHAMPIONS[champ.id].name)}`;
  return r.lobby ? ` vs the ${esc(WARRIORS[Lobby.rivalFor(r.lobby, r.round).warriorId].name)}` : '';
}

function shopView() {
  const r = state.run;
  const w = WARRIORS[r.warriorId];
  const build = Run.toBuild(r);
  const fighter = deriveFighter(build);

  const shop = r.shop
    .map((id, i) => {
      if (!id) return `<article class="card sold"><span class="muted">Bought</span></article>`;
      const p = Run.previewBuy(r, i);
      const it = p.item;
      let label = 'Buy';
      if (p.action === 'learn') label = 'Learn';
      if (p.action === 'upgrade') label = `Upgrade to ${stars(p.toQ)}`;
      if (p.action === 'replace') label = `Replace ${ITEMS[p.replaces.id].name} (+${p.refund}g back)`;
      if (p.action === 'perks-full') label = 'Training slots full';
      if (p.action === 'take') label = 'Take';
      if (p.action === 'relics-full') label = 'Relic slots full';
      const disabled = r.gold < p.cost || p.action === 'perks-full' || p.action === 'relics-full';
      const d = synergyDelta(r, i);
      const syn = [
        ...d.on.map((s) => `<span class="pill on">+ ${esc(s)}</span>`),
        ...d.off.map((s) => `<span class="pill off">− ${esc(s)}</span>`),
      ].join(' ');
      return `<article class="card${it.kind === 'relic' ? ' relic' : ''}">
        <div class="row"><h3>${esc(it.name)}</h3><span class="cost">${p.cost}g</span></div>
        <p class="tag">${esc(SLOT_LABELS[it.slot])} · ${it.kind === 'relic' ? 'rare' : `tier ${it.tier}`}</p>
        ${syn ? `<p>${syn}</p>` : ''}
        <p class="stats">${esc(describeItem(it))}</p>
        <p class="note">${esc(it.note)}</p>
        <button data-act="buy" data-i="${i}" ${disabled ? 'disabled' : ''}>${esc(label)}</button>
      </article>`;
    })
    .join('');

  const gear = GEAR_SLOTS.map((slot) => {
    const e = r.loadout[slot];
    if (!e) return `<tr><th>${esc(SLOT_LABELS[slot])}</th><td class="muted">empty</td><td></td></tr>`;
    const it = ITEMS[e.id];
    return `<tr>
      <th>${esc(SLOT_LABELS[slot])}</th>
      <td><strong>${esc(it.name)}</strong> ${stars(e.q)}<div class="stats">${esc(describeItem(it, e.q))}</div></td>
      <td><button class="small" data-act="sell" data-slot="${slot}">Sell +${Run.refundFor(e)}g</button></td>
    </tr>`;
  }).join('');

  const perks = r.perks
    .map((id) => {
      const it = ITEMS[id];
      return `<tr><th>Training</th><td><strong>${esc(it.name)}</strong><div class="stats">${esc(it.effect)}</div></td>
        <td><button class="small" data-act="sell-perk" data-perk="${id}">Sell +${Math.floor(it.cost * Run.RULES.sellRefund)}g</button></td></tr>`;
    })
    .join('');

  const relics = r.relics
    .map((id) => {
      const it = ITEMS[id];
      return `<tr><th>Relic</th><td><strong>${esc(it.name)}</strong><div class="stats">${esc(it.effect)}</div></td>
        <td><button class="small" data-act="sell-relic" data-relic="${id}">Sell +${Math.floor(it.cost * Run.RULES.sellRefund)}g</button></td></tr>`;
    })
    .join('');

  const synergies = buildSynergies(build)
    .map(
      (s) => `<div class="syn ${s.active ? 'on' : ''}">
        <div class="row"><strong>${esc(s.name)}</strong><span class="count">${Math.min(s.have, s.need)}/${s.need}</span></div>
        <div class="small muted">${esc(s.req)}</div>
        <div class="small">${
          s.tiers.length > 1
            ? s.tiers.map((t, k) => `<span class="${k === s.tier - 1 ? 'tier on' : 'tier'}">${t.need}: ${esc(t.effect)}</span>`).join(' · ')
            : esc(s.effect)
        }</div>
      </div>`,
    )
    .join('');

  const tactics = Object.entries(TACTIC_OPTIONS)
    .map(([key, opts]) => {
      const cur = opts.find((o) => o.id === r.tactics[key]);
      return `<label class="tactic"><span>${esc(key)}</span>
        <select data-tactic="${key}">${opts
          .map((o) => `<option value="${o.id}" ${o.id === cur.id ? 'selected' : ''}>${esc(o.name)}</option>`)
          .join('')}</select>
        <small class="muted">${esc(cur.desc)}</small></label>`;
    })
    .join('');

  const interest = Run.interestFor(r.gold, r);
  const streak = Run.streakBonus(r.streak);
  const price = Run.marketPrice(r);
  const rerollCost = Run.rerollCost(r);
  const plunder = Run.relicEcon(r).winGold;
  return `
    ${statusBar(r)}
    ${flash()}
    ${arenaNote(arenaForRun(r))}
    ${championNote(r)}
    ${eventNote(r)}
    <section>
      <div class="row"><h2>Shop</h2>
        <button data-act="reroll" ${r.gold < rerollCost ? 'disabled' : ''}>Reroll (${rerollCost ? `${rerollCost}g` : 'free'})</button>
        <button data-act="freeze" title="Keep these offers for next round">${r.frozen ? 'Unfreeze' : 'Freeze'}</button>
        ${price != null ? `<button data-act="market" ${r.gold < price ? 'disabled' : ''} title="The price drops 1g each round you wait">Market tier ${r.market + 1} (${price}g)</button>` : ''}
      </div>
      <p class="small muted">Market tier ${r.market}${r.frozen ? ', frozen: these offers stay for next round' : ''}.
      Next round: +${Run.RULES.goldPerRound}g income, <strong>+${interest}g interest</strong> if you bank what you have
      (1 per ${Run.RULES.interestPer} banked, max ${Run.interestMax(r)})${streak ? `, <strong>+${streak}g</strong> for your ${Math.abs(r.streak)}-${r.streak > 0 ? 'win' : 'loss'} streak` : ''}${plunder ? `, and <strong>+${plunder}g</strong> if you win` : ''}.
      ${r.market >= Run.RULES.relicMarket ? 'Rare goods: the last offer is a relic.' : `From market tier ${Run.RULES.relicMarket}, a relic is on offer too.`}</p>
      ${discoveryView(r)}
      <div class="grid">${shop}</div>
    </section>
    <section>
      <h2>Your ${esc(w.name)}</h2>
      <p class="small muted">Carrying ${fighter.weight.toFixed(1)} kg, so actions cost ×${fighter.weightMult.toFixed(2)} stamina.
      ${esc(w.passive.name)}: ${esc(w.passive.desc)} Training ${r.perks.length}/${Run.RULES.maxPerks}, relics ${r.relics.length}/${Run.RULES.maxRelics}.</p>
      <table class="loadout">${gear}${perks}${relics}</table>
    </section>
    <section>
      <h2>Synergies</h2>
      <div class="synergies">${synergies}</div>
    </section>
    <section>
      <h2>Tactics</h2>
      <div class="tactics">${tactics}${planB(r)}${orderPicker(r)}</div>
    </section>
    <div class="actions">
      <button class="primary" data-act="fight">Fight round ${r.round}${fightTarget(r)} →</button>
      <button class="ghost" data-act="home">Menu</button>
      <button class="ghost" data-act="abandon">Abandon run</button>
    </div>`;
}

/** A pending discovery (Run.pickDiscovery), from a ★★★ masterwork or a champion: its offers, free, and a skip. */
function discoveryView(r) {
  const d = r.discoveries[0];
  if (!d) return '';
  const options = d.options
    .map((id, i) => {
      const p = Run.previewItem(r, id);
      const it = p.item;
      const full = p.action === 'relics-full' || p.action === 'perks-full';
      return `<article class="card relic">
        <div class="row"><h3>${esc(it.name)}</h3><span class="cost">free</span></div>
        <p class="tag">${esc(SLOT_LABELS[it.slot])} · rare</p>
        <p class="stats">${esc(describeItem(it))}</p>
        <p class="note">${esc(it.note)}</p>
        <button data-act="discover" data-i="${i}" ${full ? 'disabled' : ''}>${full ? 'Relic slots full: sell one' : 'Take'}</button>
      </article>`;
    })
    .join('');
  return `<div class="discovery">
    <div class="row"><h3>${d.reason === 'champion' ? `You beat ${esc(CHAMPIONS[d.from].name)}: their spoils include a relic.` : `Masterwork! Your ${esc(ITEMS[d.from].name)} ${stars(3)} earns a relic.`} Take one, free.</h3>
      <button class="ghost small" data-act="skip-discovery">Skip</button></div>
    <div class="grid">${options}</div>
  </div>`;
}

function fighterCard(f, result) {
  const syn = result.synergies[f.side].map(synergyName);
  return `<article class="card">
    <h3>${esc(f.name)}</h3>
    <p class="small">${f.blood} blood left · wounds: ${esc(f.wounds)}</p>
    <p class="small">${f.attacks} attacks, ${f.hits} hits (${f.hitPct}%), ${f.damage} damage dealt</p>
    <p class="small muted">Blows turned by armor ${f.turned} · gaps found ${f.gaps} · shield blocks ${f.blocks}${f.misfires ? ` · misfires ${f.misfires}` : ''}</p>
    ${syn.length ? `<p class="small muted">Synergies: ${esc(syn.join(', '))}</p>` : ''}
    ${f.weapons.length ? `<ul class="small">${f.weapons.map((w) => `<li>${esc(w)}</li>`).join('')}</ul>` : ''}
  </article>`;
}

/** Placeholder fight stage: two tokens on a range track, blood and stamina bars. */
function stageView(result, aId, bId) {
  const hud = (side, wid) => `
    <div class="hud ${side}">
      <div class="hud-name">${esc(result.names[side])}</div>
      <div class="hud-act" data-stance-label="${side}">&nbsp;</div>
      <div class="meter blood" title="Blood"><i data-bar="${side}-blood" style="width:100%"></i><span data-num="${side}-blood">100</span></div>
      <div class="meter stamina" title="Stamina"><i data-bar="${side}-stamina" style="width:100%"></i></div>
    </div>`;
  return `<div class="stage" aria-hidden="true">
    ${hud('a', aId)}
    <div class="track">
      <div class="lane">
        <span class="token" data-w="${aId}" data-token="a">${initial(aId)}</span>
        <span class="token" data-w="${bId}" data-token="b">${initial(bId)}</span>
      </div>
      <div class="bands">${BAND_LABELS.map((l, i) => `<span data-band="${i}">${esc(l)}</span>`).join('')}</div>
    </div>
    ${hud('b', bId)}
  </div>`;
}

function fightView() {
  const { result, opponent, outcome, round } = state.fight;
  const b = breakdown(result);
  const title = outcome === 'win' ? 'Victory' : outcome === 'loss' ? 'Defeat' : 'Draw';
  const run = state.run;
  const next = run.status === 'shopping' ? 'Back to the shop →' : 'See how the run ended →';
  const income =
    run.status === 'shopping' && run.lastIncome
      ? `<p class="small muted">Next round: +${run.lastIncome.base}g income, +${run.lastIncome.interest}g interest${run.lastIncome.streak ? `, +${run.lastIncome.streak}g streak` : ''}.</p>`
      : '';
  const lines = logLines(result)
    .map((l) => `<li class="ev-${l.type}" data-t="${l.t}" hidden><span class="t">${l.t}</span> ${esc(l.text)}</li>`)
    .join('');
  return `
    ${statusBar(state.fight.revealed ? run : state.fight.before)}
    <section>
      <div class="row"><h2>Round ${round}: you vs. ${opponentTitle(opponent)}</h2>
        <button class="small" data-act="skip" id="skip">Skip to result</button></div>
      <p class="small"><span class="muted">Their build:</span> ${gearList(opponent.build)}</p>
      ${result.arena && result.arena !== 'open-field' ? `<p class="small"><span class="muted">Battlefield:</span> ${esc(ARENAS[result.arena].name)}. ${esc(ARENAS[result.arena].desc)}</p>` : ''}
      ${stageView(result, run.warriorId, opponent.warriorId)}
      <ol class="log" id="log" aria-live="polite">${lines}</ol>
    </section>
    <div id="after" hidden>
      <section class="result ${outcome}">
        <h2>${title}</h2>
        <p>${esc(b.headline)}</p>
        ${b.decisive ? `<p class="small">Decisive blow: ${esc(b.decisive)}</p>` : ''}
        ${opponent.champion ? `<p><strong>${esc(championOutcome(opponent.champion, outcome))}</strong></p>` : ''}
        ${income}
      </section>
      <section>
        <h2>Breakdown</h2>
        <p class="small muted">Ticks spent at each range: ${esc(b.range)}</p>
        <div class="grid">${b.fighters.map((f) => fighterCard(f, result)).join('')}</div>
      </section>
      <div class="actions"><button class="primary" data-act="after-fight">${next}</button></div>
    </div>`;
}

/** What a champion fight's result means for the run. */
function championOutcome(champ, outcome) {
  if (champ.kind === 'final') return outcome === 'win' ? 'You are crowned Champion!' : `No crown, but your ${Run.RULES.winsToFinish} wins stand.`;
  return outcome === 'win' ? 'Champion beaten: choose a relic in the shop.' : 'A champion round: no life lost.';
}

function endView() {
  const r = state.run;
  const won = r.status === 'won';
  const rows = r.history
    .map(
      (h) =>
        `<tr><th>Round ${h.round}</th><td>${esc(h.outcome)}</td><td>vs ${h.champion ? `${esc(CHAMPIONS[h.champion].name)}, champion` : esc(WARRIORS[h.opponent]?.name ?? '?')}</td><td class="muted">${esc(h.method)}, ${h.ticks} ticks</td></tr>`,
    )
    .join('');
  return `
    <header class="top"><h1>${r.crowned ? 'Crowned Champion' : won ? 'Run complete' : 'Run over'}</h1>
      <p>${esc(WARRIORS[r.warriorId].name)}: ${r.wins} wins, ${r.losses} losses, ${r.draws} draws.</p></header>
    <section><h2>Final build</h2><p class="small">${gearList(Run.toBuild(r))}</p></section>
    <section><h2>History</h2><table class="loadout">${rows}</table></section>
    <div class="actions"><button class="primary" data-act="clear-run">New run</button></div>`;
}

function labView() {
  const L = state.lab;
  const select = (key) =>
    `<select data-lab="${key}">${WARRIOR_IDS.map(
      (id) => `<option value="${id}" ${L[key] === id ? 'selected' : ''}>${esc(WARRIORS[id].name)}</option>`,
    ).join('')}</select>`;
  const counts = L.mode === 'drafted' ? [100, 1000] : [100, 1000, 5000];
  const nSel = `<select data-lab="n">${counts
    .map((n) => `<option value="${n}" ${L.n === n ? 'selected' : ''}>${n.toLocaleString()} fights</option>`)
    .join('')}</select>`;
  const modeSel = `<select data-lab="mode">
    <option value="iconic" ${L.mode === 'iconic' ? 'selected' : ''}>Historical kits</option>
    <option value="drafted" ${L.mode === 'drafted' ? 'selected' : ''}>Equal budget (random round-${LAB_ROUND} drafts)</option>
  </select>`;
  const side = (key) => {
    if (L.mode === 'drafted') {
      return `<p class="small muted">A fresh bot-drafted build for every fight, with the same gold as round ${LAB_ROUND} of a run. Measures the warrior, not one kit.</p>`;
    }
    const build = iconicBuild(L[key]);
    return `<p class="small">${gearList(build)}</p><p class="small muted">Kit value: ${buildValue(build)}g</p>`;
  };

  let results = '';
  if (L.running) {
    results = `<section><p class="muted">Running…</p></section>`;
  } else if (L.result) {
    const R = L.result;
    const nameA = WARRIORS[R.a].name + (R.a === R.b ? ' A' : '');
    const nameB = WARRIORS[R.b].name + (R.a === R.b ? ' B' : '');
    const pa = pct(R.wins.a, R.n);
    const pb = pct(R.wins.b, R.n);
    const pd = Math.max(0, 100 - pa - pb);
    const killers = (s) =>
      Object.entries(R.killers[s])
        .sort((x, y) => y[1] - x[1])
        .map(([id, c]) => `${esc(ITEMS[id].name)} ${c}`)
        .join(' · ') || 'none';
    results = `
      <section>
        <h2>${esc(nameA)} ${pa}%, ${esc(nameB)} ${pb}%</h2>
        <p class="small muted">${R.mode === 'drafted' ? 'Equal budget, random drafts' : 'Historical kits'} · ${R.n.toLocaleString()} fights</p>
        <div class="bar"><div class="a" style="width:${pa}%">${pa}%</div><div class="d" style="width:${pd}%"></div><div class="b" style="width:${pb}%">${pb}%</div></div>
        <p class="small">Average fight: ${R.avgTicks.toFixed(1)} ticks. Endings: ${Object.entries(R.methods)
          .map(([m, c]) => `${esc(m)} ${pct(c, R.n)}%`)
          .join(' · ')}</p>
        <p class="small"><span class="muted">${esc(nameA)} kills with:</span> ${killers('a')}</p>
        <p class="small"><span class="muted">${esc(nameB)} kills with:</span> ${killers('b')}</p>
        <details><summary>One sample fight (seed ${esc(R.sample.seed)})</summary>
          <p class="small">${esc(nameA)}: ${gearList(R.sample.builds.a)}</p>
          <p class="small">${esc(nameB)}: ${gearList(R.sample.builds.b)}</p>
          <ol class="log">${logLines(R.sample)
            .map((l) => `<li class="ev-${l.type}"><span class="t">${l.t}</span> ${esc(l.text)}</li>`)
            .join('')}</ol>
        </details>
      </section>`;
  }

  return `
    <header class="top"><h1>Matchup lab</h1>
      <p class="muted">Same engine as the game. Historical kits answer “who wins in their standard gear”. Their gold values differ, so plate-heavy kits have an edge.
      Equal budget answers “which warrior is stronger for the same money”.</p></header>
    <div class="actions">${modeSel}</div>
    <section class="grid">
      <article class="card"><label>A ${select('a')}</label>${side('a')}</article>
      <article class="card"><label>B ${select('b')}</label>${side('b')}</article>
    </section>
    <div class="actions">${nSel}<button class="primary" data-act="run-lab" ${L.running ? 'disabled' : ''}>Run matchup</button></div>
    ${results}
    <div class="actions"><button class="ghost" data-act="home">Menu</button></div>`;
}

// ── Fight playback ───────────────────────────────────────
const TOKEN_POS = [
  [6, 94],
  [22, 78],
  [36, 64],
  [44, 56],
];

const STANCE_LABELS = {
  attack: 'Attacking',
  guard: 'Guarding',
  recover: 'Catching breath',
  advance: 'Closing in',
  retreat: 'Backing off',
  reload: 'Reloading',
  stagger: 'Staggered',
};

function applyTick(snap, hits = []) {
  const max = state.fight.result.staminaMax;
  for (const side of ['a', 'b']) {
    const s = snap[side];
    const blood = app.querySelector(`[data-bar="${side}-blood"]`);
    if (!blood) return;
    blood.style.width = `${s.blood}%`;
    app.querySelector(`[data-num="${side}-blood"]`).textContent = s.blood;
    app.querySelector(`[data-bar="${side}-stamina"]`).style.width = `${pct(s.stamina, max[side])}%`;
    const token = app.querySelector(`[data-token="${side}"]`);
    token.style.left = `${TOKEN_POS[snap.band][side === 'a' ? 0 : 1]}%`;
    token.classList.toggle('down', s.dead);
    token.dataset.stance = s.dead ? '' : s.act;
    const stance = app.querySelector(`[data-stance-label="${side}"]`);
    if (stance) stance.textContent = s.dead ? 'Down' : (STANCE_LABELS[s.act] ?? '');
    if (hits.includes(side)) {
      token.classList.remove('hit');
      void token.offsetWidth; // restart the animation
      token.classList.add('hit');
    }
  }
  app.querySelectorAll('[data-band]').forEach((el) => el.classList.toggle('on', Number(el.dataset.band) === snap.band));
}

function stopPlayback() {
  if (playback) clearInterval(playback);
  playback = null;
}

function finishPlayback() {
  stopPlayback();
  app.querySelectorAll('#log li[hidden]').forEach((li) => (li.hidden = false));
  const last = state.fight?.result.events.filter((e) => e.type === 'tick').at(-1);
  if (last) applyTick(last);
  const after = app.querySelector('#after');
  if (after) after.hidden = false;
  app.querySelector('#skip')?.remove();
  if (state.fight && !state.fight.revealed) {
    state.fight.revealed = true;
    app.querySelector('.status')?.insertAdjacentHTML('afterend', statusBar(state.run));
    app.querySelector('.status')?.remove();
  }
}

function startPlayback() {
  stopPlayback();
  const { events } = state.fight.result;
  const ticks = events.filter((e) => e.type === 'tick');
  const hitsAt = new Map();
  for (const e of events) {
    if (e.type === 'attack' && e.dmg > 0) {
      const target = e.who === 'a' ? 'b' : 'a';
      hitsAt.set(e.t, [...(hitsAt.get(e.t) ?? []), target]);
    }
  }
  const items = [...app.querySelectorAll('#log li')];
  const log = app.querySelector('#log');
  applyTick({ band: 0, a: { blood: 100, stamina: state.fight.result.staminaMax.a }, b: { blood: 100, stamina: state.fight.result.staminaMax.b } });
  if (window.matchMedia?.('(prefers-reduced-motion: reduce)').matches) return finishPlayback();

  let k = 0;
  let i = 0;
  playback = setInterval(() => {
    if (k >= ticks.length) {
      // Reveal the closing lines (end event) and stop.
      return finishPlayback();
    }
    const t = ticks[k].t;
    while (i < items.length && Number(items[i].dataset.t) <= t) items[i++].hidden = false;
    applyTick(ticks[k], hitsAt.get(t));
    log.scrollTop = log.scrollHeight;
    k++;
  }, TICK_MS);
}

// ── Actions ──────────────────────────────────────────────
function apply(res) {
  state.flash = res.ok ? null : res.error;
  saveRun();
}

/** The battlefield of the coming fight, shown above the shop. */
function arenaNote(id) {
  const a = ARENAS[id];
  return `<section class="arena"><p><strong>Next battlefield: ${esc(a.name)}.</strong> ${esc(a.desc)}</p>
    <p class="small muted">${esc(a.note)}</p></section>`;
}

/** What the round's event offers, in words, and the label of the button that takes it. */
function eventText(r) {
  const ev = r.event;
  const it = ev.item ? ITEMS[ev.item] : null;
  if (ev.taken) {
    const q = r.loadout[ev.slot]?.q ?? 1;
    const done = {
      smith: () => `Improved your ${it.name} to ${stars(q)}.`,
      veteran: () => `Taught you ${it.name}.`,
      caravan: () => `Sold you ${it.name}.`,
      spoils: () => `Your beaten rival’s purse: +${ev.gold}g.`,
      wound: () => 'A surgeon treated your wound.',
    };
    return { text: done[ev.id](), take: null };
  }
  switch (ev.id) {
    case 'smith': {
      const q = r.loadout[ev.slot]?.id === ev.item ? r.loadout[ev.slot].q : 1;
      return { text: `Improves your ${it.name} from ${stars(q)} to ${stars(q + 1)} for ${ev.cost}g (the market charges ${it.cost}g).`, take: `Improve it (${ev.cost}g)` };
    }
    case 'veteran':
      return { text: `Teaches you ${it.name} for ${ev.cost}g (the market charges ${it.cost}g): ${it.effect}`, take: `Learn it (${ev.cost}g)` };
    case 'caravan':
      return { text: `Sells ${it.name}, tier ${it.tier}, for ${ev.cost}g: ${describeItem(it, 1)}`, take: `Buy it (${ev.cost}g)` };
    case 'spoils':
      return { text: `Your beaten rival’s purse: +${ev.gold}g.`, take: null };
    case 'wound':
      return {
        text: `Your warrior carries a light wound to the ${ev.location} into the next fight, unless a surgeon treats it for ${ev.cost}g.`,
        take: `Treat it (${ev.cost}g)`,
      };
  }
  return { text: '', take: null };
}

/** The round's event, shown above the shop. */
/**
 * This round's champion: who, and what's at stake. Other rounds list the
 * champions still to come, so a build can be aimed at them.
 */
function championNote(r) {
  const champ = Run.championRound(r);
  if (champ) {
    const c = CHAMPIONS[champ.id];
    const who = `${esc(c.name)} (${esc(WARRIORS[c.warriorId].name)})`;
    const stake =
      champ.kind === 'final'
        ? `<strong>The final champion.</strong> ${who} stands between you and the crown. Win to be crowned Champion; your ${Run.RULES.winsToFinish} wins stand either way.`
        : `<strong>Champion round.</strong> Instead of a rival you face ${who}. Win and you choose a relic; lose and it costs no life.`;
    return `<section class="arena champion"><p>${stake}</p><p class="small muted">${esc(c.note)}</p></section>`;
  }
  const picks = Run.championsForRun(r);
  const ahead = CHAMPION_RULES.lootRounds
    .map((round, i) => (round > r.round ? `round ${round}, ${esc(CHAMPIONS[picks.loot[i]].name)}` : null))
    .filter(Boolean);
  ahead.push(`after ${Run.RULES.winsToFinish} wins, ${esc(CHAMPIONS[picks.final].name)}`);
  return `<p class="small muted">Champions ahead: ${ahead.join('; ')}.</p>`;
}

/** "Musashi, the final champion" or "a rival Viking", for headings. */
function opponentTitle(o) {
  if (!o.champion) return `a rival ${esc(WARRIORS[o.warriorId].name)}`;
  return `${esc(o.champion.name)}, ${o.champion.kind === 'final' ? 'the final champion' : 'a champion'} (${esc(WARRIORS[o.warriorId].name)})`;
}

function eventNote(r) {
  if (!r.event) return '';
  const ev = EVENTS[r.event.id];
  const { text, take } = eventText(r);
  const done = r.event.taken
    ? ''
    : `<button data-act="take-event" ${r.gold < r.event.cost ? 'disabled' : ''}>${esc(take)}</button>`;
  return `<section class="arena"><div class="row"><p><strong>${esc(ev.name)}.</strong> ${esc(text)}</p>${done}</div>
    <p class="small muted">${esc(ev.note)}</p></section>`;
}

function doFight() {
  const r = state.run;
  const opponent = opponentForRun(r);
  const you = WARRIORS[r.warriorId].name;
  const them = WARRIORS[opponent.warriorId].name;
  const result = simulateFight(Run.toBuild(r), opponent.build, `${r.seed}:fight:${r.round}`, {
    names: { a: `Your ${you}`, b: opponent.champion ? opponent.champion.name : `Rival ${them}` },
    ...fightRulesForRun(r),
  });
  const outcome = result.winner === 'a' ? 'win' : result.winner === 'b' ? 'loss' : 'draw';
  const round = r.round;
  // The result is recorded now so closing the tab mid-playback can't undo a loss,
  // but the header shows the pre-fight numbers until the result is revealed.
  const before = { warriorId: r.warriorId, round: r.round, wins: r.wins, lives: r.lives, gold: r.gold };
  Run.recordResult(r, outcome, { opponent: opponent.warriorId, method: result.method, ticks: result.ticks });
  saveRun();
  state.fight = { result, opponent, outcome, round, before, revealed: false };
  state.flash = null;
  state.screen = 'fight';
}

function runLab() {
  const L = state.lab;
  L.running = true;
  render();
  // Let the "Running…" state paint before the synchronous batch.
  setTimeout(() => {
    const seed = `lab:${newSeed()}`;
    const res =
      L.mode === 'drafted'
        ? runDraftedMatchup(L.a, L.b, { n: L.n, round: LAB_ROUND, seed })
        : runMatchup(iconicBuild(L.a), iconicBuild(L.b), { n: L.n, seed });
    L.result = { ...res, a: L.a, b: L.b, mode: L.mode };
    L.running = false;
    render();
  }, 30);
}

const actions = {
  'new-run': () => {
    if (!state.draft) {
      if (state.run?.status === 'shopping' && !confirm('Abandon your current run?')) return;
      state.draft = Lobby.createDraft(newSeed());
      saveDraft();
    }
    state.flash = null;
    state.screen = 'draft';
  },
  'draft-pick': ({ warrior }) => {
    const res = Lobby.pick(state.draft, warrior);
    state.flash = res.ok ? null : res.error;
    saveDraft();
  },
  'draft-start': () => {
    state.run = Lobby.startRun(state.draft);
    state.draft = null;
    saveDraft();
    saveRun();
    state.screen = 'shop';
  },
  'continue-run': () => (state.screen = 'shop'),
  buy: ({ i }) => apply(Run.buy(state.run, Number(i))),
  sell: ({ slot }) => apply(Run.sellSlot(state.run, slot)),
  'sell-perk': ({ perk }) => apply(Run.sellPerk(state.run, perk)),
  'sell-relic': ({ relic }) => apply(Run.sellRelic(state.run, relic)),
  discover: ({ i }) => apply(Run.pickDiscovery(state.run, Number(i))),
  'skip-discovery': () => apply(Run.skipDiscovery(state.run)),
  reroll: () => apply(Run.reroll(state.run)),
  freeze: () => apply(Run.toggleFreeze(state.run)),
  market: () => apply(Run.upgradeMarket(state.run)),
  'take-event': () => apply(Run.takeEvent(state.run)),
  fight: doFight,
  'after-fight': () => (state.screen = state.run.status === 'shopping' ? 'shop' : 'end'),
  abandon: () => {
    if (!confirm('Abandon this run?')) return;
    state.run = null;
    saveRun();
    state.screen = 'title';
  },
  'clear-run': () => {
    state.run = null;
    saveRun();
    state.screen = 'title';
  },
  home: () => (state.screen = 'title'),
  'open-lab': () => (state.screen = 'lab'),
};

const views = { title: titleView, draft: draftView, shop: shopView, fight: fightView, end: endView, lab: labView };

function render() {
  stopPlayback();
  app.innerHTML = views[state.screen]();
  if (state.screen === 'fight') startPlayback();
}

app.addEventListener('click', (e) => {
  const el = e.target.closest('[data-act]');
  if (!el || el.disabled) return;
  if (el.dataset.act === 'skip') return finishPlayback();
  if (el.dataset.act === 'run-lab') return runLab();
  const fn = actions[el.dataset.act];
  if (!fn) return;
  const before = state.screen;
  fn(el.dataset);
  render();
  if (state.screen !== before) window.scrollTo(0, 0);
});

app.addEventListener('change', (e) => {
  const el = e.target;
  if (el.dataset.tactic) {
    apply(Run.setTactic(state.run, el.dataset.tactic, el.value));
    render();
  } else if (el.dataset.switch) {
    apply(Run.setSwitch(state.run, el.dataset.switch, el.value || null));
    render();
  } else if (el.dataset.order) {
    apply(Run.setOrder(state.run, el.value || null));
    render();
  } else if (el.dataset.lab) {
    const key = el.dataset.lab;
    state.lab[key] = key === 'n' ? Number(el.value) : el.value;
    if (key === 'mode' && el.value === 'drafted' && state.lab.n > 1000) state.lab.n = 1000;
    state.lab.result = null;
    render();
  }
});

render();
