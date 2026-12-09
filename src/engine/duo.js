/**
 * The Duo run: you and an AI partner against a pair of bots each round
 * (src/data/duo.js). Offline, no server: the run is a solo run (run.js)
 * with `duo: { partner }`, and each round's two duels decide one result,
 * recorded as the team's (recordResult), so lives, wins, spoils and the
 * champions work as they do alone.
 *
 * The partner is a smart bot drafting round after round from a seed of its
 * own (draftBot), so it grows from the build you saw. The pair: the round's
 * opponent (a champion in their rounds, opponentFor otherwise) and a second
 * bot of another warrior. You choose which of them you face, except a
 * champion, who's yours.
 */
import { DUO_RULES } from '../data/duo.js';
import { WARRIOR_IDS } from '../data/warriors.js';
import { fightRulesForRun } from './arena.js';
import { championOpponent, draftBot, opponentFor } from './bot.js';
import { simulateFight } from './combat.js';
import { createRng } from './rng.js';
import * as Run from './run.js';

/** Ways out of a fight alive (data/customs.js), with blood left. */
const OUT_ALIVE = new Set(['yielded', 'first blood', 'missio']);

function shuffled(rng, arr) {
  const out = [...arr];
  for (let i = out.length - 1; i > 0; i--) {
    const j = rng.int(0, i + 1);
    [out[i], out[j]] = [out[j], out[i]];
  }
  return out;
}

/**
 * The warriors a Duo run offers, in roster order: DUO_RULES.offered from the
 * seed, at least minOpen of them in `unlocked` (null: all), swapped in from
 * further down the shuffle as Lobby's draft does.
 */
export function duoOffer(seed, unlocked = null) {
  const pool = shuffled(createRng(`${seed}:duo`), WARRIOR_IDS);
  const field = pool.slice(0, DUO_RULES.offered);
  const open = new Set(unlocked ?? WARRIOR_IDS);
  const need = Math.min(DUO_RULES.minOpen, open.size);
  const extra = pool.slice(DUO_RULES.offered).filter((w) => open.has(w));
  for (let i = field.length - 1; i >= 0 && field.filter((w) => open.has(w)).length < need && extra.length; i--) {
    if (!open.has(field[i])) field[i] = extra.shift();
  }
  const drawn = new Set(field);
  return WARRIOR_IDS.filter((w) => drawn.has(w));
}

/** A Duo run: you as `warriorId`, with `partner` (another warrior). */
export function createDuoRun(warriorId, partner, seed, kit = null) {
  if (partner === warriorId || !WARRIOR_IDS.includes(partner)) throw new Error(`bad partner ${partner}`);
  const run = Run.createRun(warriorId, seed, null, 0, null, kit);
  run.duo = { partner };
  return run;
}

/** Your partner this round: { warriorId, personality, build }. */
export function partnerOf(run) {
  return draftBot(run.duo.partner, run.round, `${run.seed}:partner`, DUO_RULES.partner);
}

/**
 * This round's pair: [first, second] opponents ({ warriorId, personality,
 * build }, a champion with `champion`). The first is a champion in their
 * rounds; the second is a bot of another warrior.
 */
export function pairFor(run) {
  const champ = Run.championRound(run);
  const first = champ ? championOpponent(run.seed, run.round, champ) : opponentFor(run.seed, run.round);
  let second = null;
  for (let i = 0; i < DUO_RULES.pairTries; i++) {
    second = opponentFor(`${run.seed}:pair${i || ''}`, run.round);
    if (second.warriorId !== first.warriorId) break;
  }
  return [first, second];
}

/** Whether you choose your foe this round: not against a champion. */
export function canChoose(run) {
  return !Run.championRound(run);
}

/**
 * The round's two duels, set up: [yours, your partner's], each { who,
 * build, opponent, seed }. face: the pair's index of the foe you face (0
 * or 1; a champion is always yours).
 */
export function duoFights(run, face = 0, pair = pairFor(run), partner = partnerOf(run)) {
  const f = canChoose(run) && face === 1 ? 1 : 0;
  return [
    { who: 'you', build: Run.toBuild(run), opponent: pair[f], seed: `${run.seed}:fight:${run.round}` },
    { who: 'partner', build: partner.build, opponent: pair[1 - f], seed: `${run.seed}:fight:${run.round}:partner` },
  ];
}

/** Blood a fight's side `s` ends with: none if they were killed. */
export function bloodLeft(result, s) {
  const died = result.events.some((e) => e.type === 'death' && e.who === s && !OUT_ALIVE.has(e.cause));
  return died ? 0 : result.final[s].blood;
}

/**
 * The round's result from two fights (your side a in each): 'win' 2-0,
 * 'loss' 0-2; a draw counts half; level, the pair with more blood left wins,
 * and equal blood is a draw. Returns { outcome, score: [us, them], blood:
 * [us, them] }.
 */
export function teamOutcome(results) {
  let us = 0;
  let them = 0;
  for (const r of results) {
    if (r.winner === 'a') us += 1;
    else if (r.winner === 'b') them += 1;
    else {
      us += 0.5;
      them += 0.5;
    }
  }
  const blood = [0, 0];
  for (const r of results) {
    blood[0] += bloodLeft(r, 'a');
    blood[1] += bloodLeft(r, 'b');
  }
  let outcome = us > them ? 'win' : us < them ? 'loss' : blood[0] > blood[1] ? 'win' : blood[0] < blood[1] ? 'loss' : 'draw';
  return { outcome, score: [us, them], blood };
}

/** A duel's outcome from your side. */
export function outcomeOf(result) {
  return result.winner === 'a' ? 'win' : result.winner === 'b' ? 'loss' : 'draw';
}

/**
 * Fights the round's two duels and records the team's result, as the game
 * does. Returns { fights: [{ ...duoFights entry, result, outcome }], team }.
 */
export function playDuoRound(run, face = 0) {
  const rules = fightRulesForRun(run);
  const fights = duoFights(run, face).map((f) => {
    const result = simulateFight(f.build, f.opponent.build, f.seed, rules);
    return { ...f, result, outcome: outcomeOf(result) };
  });
  const team = teamOutcome(fights.map((f) => f.result));
  Run.recordResult(run, team.outcome, duoSummary(fights, team), fights[0].opponent.build);
  return { fights, team };
}

/**
 * What a Duo round adds to the run's history: your duel's opponent, method
 * and ticks as a solo round has, and `duo`: your partner, their foe, the
 * two duels' outcomes and the blood each pair had left.
 */
export function duoSummary(fights, team) {
  const [mine, theirs] = fights;
  return {
    opponent: mine.opponent.warriorId,
    method: mine.result.method,
    ticks: mine.result.ticks,
    duo: {
      partner: theirs.build.warriorId,
      foe: theirs.opponent.warriorId,
      you: mine.outcome,
      them: theirs.outcome,
      blood: team.blood,
    },
  };
}
