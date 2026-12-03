/**
 * Phase 1 text UI. Deliberately plain: the goal is to find out whether
 * drafting produces interesting choices before spending anything on art.
 * All game logic lives in src/engine; this file only renders and dispatches.
 */
import { GEAR_SLOTS, SLOT_LABELS } from '../data/constants.js';
import { ITEMS } from '../data/items/index.js';
import { TACTIC_OPTIONS } from '../data/tactics.js';
import { WARRIORS, WARRIOR_IDS } from '../data/warriors.js';
import { opponentFor } from '../engine/bot.js';
import { iconicBuild } from '../engine/builds.js';
import { simulateFight } from '../engine/combat.js';
import { describeItem, stars } from '../engine/describe.js';
import { deriveFighter } from '../engine/fighter.js';
import { runMatchup } from '../engine/matchup.js';
import { breakdown, logLines } from '../engine/report.js';
import * as Run from '../engine/run.js';

const SAVE_KEY = 'fight-or-die.run.v1';
const TICK_MS = 380;
const app = document.getElementById('app');

const state = {
  screen: 'title',
  run: loadRun(),
  fight: null, // { result, opponent, outcome, round }
  lab: { a: 'samurai', b: 'knight', n: 1000, result: null, sample: null },
  flash: null,
};
let playback = null;

// ── Persistence (per-browser convenience only) ───────────
function loadRun() {
  try {
    const run = JSON.parse(localStorage.getItem(SAVE_KEY) ?? 'null');
    return run?.version === 1 ? run : null;
  } catch {
    return null;
  }
}
function saveRun() {
  try {
    if (state.run) localStorage.setItem(SAVE_KEY, JSON.stringify(state.run));
    else localStorage.removeItem(SAVE_KEY);
  } catch {
    /* storage unavailable: run just won't survive a reload */
  }
}

// ── Helpers ──────────────────────────────────────────────
const esc = (s) =>
  String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);
const pct = (x, n) => (n ? Math.round((100 * x) / n) : 0);
const newSeed = () => Date.now().toString(36) + Math.floor(Math.random() * 1e9).toString(36);

function gearList(build) {
  const gear = GEAR_SLOTS.map((s) => build.loadout[s])
    .filter(Boolean)
    .map((e) => esc(ITEMS[e.id].name) + (e.q > 1 ? ` ${stars(e.q)}` : ''));
  const perks = build.perks.map((p) => esc(ITEMS[p].name));
  const t = build.tactics;
  const tac = Object.keys(TACTIC_OPTIONS)
    .map((k) => TACTIC_OPTIONS[k].find((o) => o.id === t[k])?.name)
    .join(' · ');
  return `${gear.join(', ')}${perks.length ? `<br><span class="muted">Training:</span> ${perks.join(', ')}` : ''}<br><span class="muted">Tactics:</span> ${esc(tac)}`;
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
      <h3>${esc(w.name)}</h3>
      <p class="tag">${esc(w.era)}</p>
      <p>${esc(w.blurb)}</p>
      <p class="small muted">Passive: ${esc(w.passive.name)}. ${esc(w.passive.desc)}</p>
      <p class="small muted">Starts with: ${kit}</p>
      <button data-act="new-run" data-warrior="${id}">Start run as ${esc(w.name)}</button>
    </article>`;
  }).join('');
  return `
    <header class="top">
      <h1>Fight or Die</h1>
      <p class="muted">Phase 1 prototype: a text-only loadout auto-battler.</p>
    </header>
    ${cont}
    <section>
      <h2>New run</h2>
      <div class="grid">${cards}</div>
      <p class="small muted">Buy gear between fights and set your tactics. Your warrior then fights a drafted rival on their own.
      ${Run.RULES.winsToFinish} wins completes a run. Losing ${Run.RULES.lives} times ends it. Buying an item you already own upgrades it.</p>
    </section>
    <section>
      <h2>Matchup lab</h2>
      <p>Run a matchup with historical loadouts 1,000 times and see who wins.</p>
      <button data-act="open-lab">Open lab</button>
    </section>`;
}

function shopView() {
  const r = state.run;
  const w = WARRIORS[r.warriorId];
  const fighter = deriveFighter(Run.toBuild(r));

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
      const disabled = r.gold < p.cost || p.action === 'perks-full';
      return `<article class="card">
        <div class="row"><h3>${esc(it.name)}</h3><span class="cost">${p.cost}g</span></div>
        <p class="tag">${esc(SLOT_LABELS[it.slot])} · tier ${it.tier}</p>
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

  const perks = r.perks.length
    ? r.perks
        .map((id) => {
          const it = ITEMS[id];
          return `<tr><th>Training</th><td><strong>${esc(it.name)}</strong><div class="stats">${esc(it.effect)}</div></td>
          <td><button class="small" data-act="sell-perk" data-perk="${id}">Sell +${Math.floor(it.cost * Run.RULES.sellRefund)}g</button></td></tr>`;
        })
        .join('')
    : '';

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

  return `
    ${statusBar(r)}
    ${flash()}
    <section>
      <div class="row"><h2>Shop</h2>
        <button data-act="reroll" ${r.gold < Run.RULES.rerollCost ? 'disabled' : ''}>Reroll (${Run.RULES.rerollCost}g)</button>
      </div>
      <p class="small muted">Tier ${Run.maxTier(r.round)} unlocked. Higher tiers open at rounds ${Run.RULES.tierUnlocks.slice(1).map(([rd]) => rd).join(' and ')}.</p>
      <div class="grid">${shop}</div>
    </section>
    <section>
      <h2>Your ${esc(w.name)}</h2>
      <p class="small muted">Carrying ${fighter.weight.toFixed(1)} kg, so actions cost ×${fighter.weightMult.toFixed(2)} stamina.
      ${esc(w.passive.name)}: ${esc(w.passive.desc)} Training ${r.perks.length}/${Run.RULES.maxPerks}.</p>
      <table class="loadout">${gear}${perks}</table>
    </section>
    <section>
      <h2>Tactics</h2>
      <div class="tactics">${tactics}</div>
    </section>
    <div class="actions">
      <button class="primary" data-act="fight">Fight round ${r.round} →</button>
      <button class="ghost" data-act="home">Menu</button>
      <button class="ghost" data-act="abandon">Abandon run</button>
    </div>`;
}

function fighterCard(f) {
  return `<article class="card">
    <h3>${esc(f.name)}</h3>
    <p class="small">${f.blood} blood left · wounds: ${esc(f.wounds)}</p>
    <p class="small">${f.attacks} attacks, ${f.hits} hits (${f.hitPct}%), ${f.damage} damage dealt</p>
    <p class="small muted">Blows turned by armor ${f.turned} · gaps found ${f.gaps} · shield blocks ${f.blocks}${f.misfires ? ` · misfires ${f.misfires}` : ''}</p>
    ${f.weapons.length ? `<ul class="small">${f.weapons.map((w) => `<li>${esc(w)}</li>`).join('')}</ul>` : ''}
  </article>`;
}

function fightView() {
  const { result, opponent, outcome, round } = state.fight;
  const b = breakdown(result);
  const title = outcome === 'win' ? 'Victory' : outcome === 'loss' ? 'Defeat' : 'Draw';
  const next = state.run.status === 'shopping' ? 'Back to the shop →' : 'See how the run ended →';
  const lines = logLines(result)
    .map((l) => `<li class="ev-${l.type}" data-t="${l.t}" hidden><span class="t">${l.t}</span> ${esc(l.text)}</li>`)
    .join('');
  return `
    ${statusBar(state.run)}
    <section>
      <div class="row"><h2>Round ${round}: you vs. a rival ${esc(WARRIORS[opponent.warriorId].name)}</h2>
        <button class="small" data-act="skip" id="skip">Skip to result</button></div>
      <p class="small"><span class="muted">Rival build:</span> ${gearList(opponent.build)}</p>
      <ol class="log" id="log" aria-live="polite">${lines}</ol>
    </section>
    <div id="after" hidden>
      <section class="result ${outcome}">
        <h2>${title}</h2>
        <p>${esc(b.headline)}</p>
        ${b.decisive ? `<p class="small">Decisive blow: ${esc(b.decisive)}</p>` : ''}
      </section>
      <section>
        <h2>Breakdown</h2>
        <p class="small muted">Ticks spent at each range: ${esc(b.range)}</p>
        <div class="grid">${b.fighters.map(fighterCard).join('')}</div>
      </section>
      <div class="actions"><button class="primary" data-act="after-fight">${next}</button></div>
    </div>`;
}

function endView() {
  const r = state.run;
  const won = r.status === 'won';
  const rows = r.history
    .map(
      (h) =>
        `<tr><th>Round ${h.round}</th><td>${esc(h.outcome)}</td><td>vs ${esc(WARRIORS[h.opponent]?.name ?? '?')}</td><td class="muted">${esc(h.method)}, ${h.ticks} ticks</td></tr>`,
    )
    .join('');
  return `
    <header class="top"><h1>${won ? 'Run complete' : 'Run over'}</h1>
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
  const nSel = `<select data-lab="n">${[100, 1000, 5000]
    .map((n) => `<option value="${n}" ${L.n === n ? 'selected' : ''}>${n.toLocaleString()} fights</option>`)
    .join('')}</select>`;

  let results = '';
  if (L.result) {
    const R = L.result;
    const nameA = WARRIORS[L.a].name + (L.a === L.b ? ' A' : '');
    const nameB = WARRIORS[L.b].name + (L.a === L.b ? ' B' : '');
    const pa = pct(R.wins.a, R.n);
    const pb = pct(R.wins.b, R.n);
    const pd = Math.max(0, 100 - pa - pb);
    const killers = (side) =>
      Object.entries(R.killers[side])
        .sort((x, y) => y[1] - x[1])
        .map(([id, c]) => `${esc(ITEMS[id].name)} ${c}`)
        .join(' · ') || 'none';
    results = `
      <section>
        <h2>${esc(nameA)} ${pa}%, ${esc(nameB)} ${pb}%</h2>
        <div class="bar"><div class="a" style="width:${pa}%">${pa}%</div><div class="d" style="width:${pd}%"></div><div class="b" style="width:${pb}%">${pb}%</div></div>
        <p class="small">Average fight: ${R.avgTicks.toFixed(1)} ticks. Endings: ${Object.entries(R.methods)
          .map(([m, c]) => `${esc(m)} ${pct(c, R.n)}%`)
          .join(' · ')}</p>
        <p class="small"><span class="muted">${esc(nameA)} kills with:</span> ${killers('a')}</p>
        <p class="small"><span class="muted">${esc(nameB)} kills with:</span> ${killers('b')}</p>
        <details><summary>One sample fight (seed ${esc(L.sample.seed)})</summary>
          <ol class="log">${logLines(L.sample)
            .map((l) => `<li class="ev-${l.type}"><span class="t">${l.t}</span> ${esc(l.text)}</li>`)
            .join('')}</ol>
        </details>
      </section>`;
  }

  return `
    <header class="top"><h1>Matchup lab</h1>
      <p class="muted">Each side uses its warrior’s historical loadout. Results come from the same engine as the game.</p></header>
    <section class="grid">
      <article class="card"><label>A ${select('a')}</label><p class="small">${gearList(iconicBuild(L.a))}</p></article>
      <article class="card"><label>B ${select('b')}</label><p class="small">${gearList(iconicBuild(L.b))}</p></article>
    </section>
    <div class="actions">${nSel}<button class="primary" data-act="run-lab">Run matchup</button></div>
    ${results}
    <div class="actions"><button class="ghost" data-act="home">Menu</button></div>`;
}

// ── Fight playback ───────────────────────────────────────
function stopPlayback() {
  if (playback) clearInterval(playback);
  playback = null;
}

function finishPlayback() {
  stopPlayback();
  app.querySelectorAll('#log li[hidden]').forEach((li) => (li.hidden = false));
  const after = app.querySelector('#after');
  if (after) after.hidden = false;
  app.querySelector('#skip')?.remove();
}

function startPlayback() {
  stopPlayback();
  const items = [...app.querySelectorAll('#log li')];
  const log = app.querySelector('#log');
  const reduce = window.matchMedia?.('(prefers-reduced-motion: reduce)').matches;
  if (reduce || !items.length) return finishPlayback();
  let i = 0;
  playback = setInterval(() => {
    if (i >= items.length) return finishPlayback();
    const t = items[i].dataset.t;
    while (i < items.length && items[i].dataset.t === t) items[i++].hidden = false;
    log.scrollTop = log.scrollHeight;
  }, TICK_MS);
}

// ── Actions ──────────────────────────────────────────────
function apply(res) {
  state.flash = res.ok ? null : res.error;
  saveRun();
}

function doFight() {
  const r = state.run;
  const opponent = opponentFor(r.seed, r.round);
  const you = WARRIORS[r.warriorId].name;
  const them = WARRIORS[opponent.warriorId].name;
  const result = simulateFight(Run.toBuild(r), opponent.build, `${r.seed}:fight:${r.round}`, {
    names: { a: `Your ${you}`, b: `Rival ${them}` },
  });
  const outcome = result.winner === 'a' ? 'win' : result.winner === 'b' ? 'loss' : 'draw';
  const round = r.round;
  Run.recordResult(r, outcome, { opponent: opponent.warriorId, method: result.method, ticks: result.ticks });
  saveRun();
  state.fight = { result, opponent, outcome, round };
  state.flash = null;
  state.screen = 'fight';
}

function runLab() {
  const L = state.lab;
  const A = iconicBuild(L.a);
  const B = iconicBuild(L.b);
  const seed = `lab:${newSeed()}`;
  L.result = runMatchup(A, B, { n: L.n, seed });
  L.sample = simulateFight(A, B, L.result.sampleSeed);
}

const actions = {
  'new-run': ({ warrior }) => {
    if (state.run?.status === 'shopping' && !confirm('Abandon your current run?')) return;
    state.run = Run.createRun(warrior, newSeed());
    state.flash = null;
    saveRun();
    state.screen = 'shop';
  },
  'continue-run': () => (state.screen = 'shop'),
  buy: ({ i }) => apply(Run.buy(state.run, Number(i))),
  sell: ({ slot }) => apply(Run.sellSlot(state.run, slot)),
  'sell-perk': ({ perk }) => apply(Run.sellPerk(state.run, perk)),
  reroll: () => apply(Run.reroll(state.run)),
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
  'run-lab': runLab,
};

const views = { title: titleView, shop: shopView, fight: fightView, end: endView, lab: labView };

function render() {
  stopPlayback();
  app.innerHTML = views[state.screen]();
  if (state.screen === 'fight') startPlayback();
}

app.addEventListener('click', (e) => {
  const el = e.target.closest('[data-act]');
  if (!el || el.disabled) return;
  if (el.dataset.act === 'skip') return finishPlayback();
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
  } else if (el.dataset.lab) {
    state.lab[el.dataset.lab] = el.dataset.lab === 'n' ? Number(el.value) : el.value;
    state.lab.result = null;
    render();
  }
});

render();
