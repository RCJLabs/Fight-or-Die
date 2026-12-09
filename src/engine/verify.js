/**
 * Replays a run from its start and its action log, to check it: what an
 * online server does before it trusts a run's build or result.
 *
 *   replayRun(claim) → { ok: true, run } | { ok: false, error, at }
 *
 * claim: { seed, unlocked, warriorId, log, ghosts }
 *   seed       the draft's seed (the run's seed)
 *   unlocked   the roster the draft was made for (lobby.js createDraft), or
 *              null for every warrior (the daily challenge)
 *   warriorId  your pick
 *   log        the run's `log` (run.js): [name, ...args] for each action that
 *              succeeded, and ['fight', outcome] for each round's fight
 *   ghosts     the run's `ghosts` by round, as served (bot.js ghostOpponent)
 *   heroic     the run's Heroic level (src/data/heroic.js), 0–10; 0 if left out
 *   mutator    the run's mutator id (src/data/mutators.js), or null
 *   kit        'alt' for the warrior's alternate starting kit (src/data/kits.js),
 *              or null
 *   nemesis    the nemesis in the run's draft ({ name, style, warriorId },
 *              lobby.js createDraft), or null
 *   lobby      a live lobby's run: its rivals ({ order, rivals }, as
 *              server/lobbies.js deals them). The draft happened on the
 *              server, so the run starts from warriorId and this lobby, and
 *              unlocked is ignored.
 *   duo        a Duo lobby's run (duo.js createLobbyRun): the lobby as dealt
 *              ({ seat, order, teams, picks }); its ghosts by round are what
 *              the server served ({ face, builds }), and each round's two
 *              duels decide the pair's result (duo.js playLobbyRound).
 *
 * Everything else follows from those: shops, events, rivals, champions and
 * each fight are replayed with the same rules. An action that fails, or a
 * fight whose outcome isn't the one logged, makes the claim false. The
 * replayed run is the truth: its build and record are what count.
 *
 * fights: one per round fought, { round, build, wins, losses, outcome,
 * champion, ghost, nemesis }: the build taken into it and the record before
 * it (what the server keeps as a ghost), the champion's id or null, the id
 * of the ghost met, or null, and whether it was the nemesis (who no ghost
 * replaces).
 */
import { playRound } from './bot.js';
import { createLobbyRun, playLobbyRound } from './duo.js';
import { createDraft, pick, rivalFor, startRun } from './lobby.js';
import { MAX_HEROIC } from '../data/heroic.js';
import { MUTATORS } from '../data/mutators.js';
import { NEMESIS_RULES, RIVAL_STYLES } from '../data/rivals.js';
import { WARRIORS } from '../data/warriors.js';
import * as Run from './run.js';

/** Log actions the replay may apply, with how many arguments each takes. */
const ACTIONS = {
  buy: [Run.buy, 1],
  undoBuy: [Run.undoBuy, 0],
  battleCry: [Run.battleCry, 2],
  sellSlot: [Run.sellSlot, 1],
  sellPerk: [Run.sellPerk, 1],
  sellRelic: [Run.sellRelic, 1],
  reroll: [Run.reroll, 0],
  upgradeMarket: [Run.upgradeMarket, 0],
  toggleFreeze: [Run.toggleFreeze, 0],
  pickDiscovery: [Run.pickDiscovery, 1],
  skipDiscovery: [Run.skipDiscovery, 0],
  drill: [Run.drill, 0],
  council: [Run.council, 0],
  buySupply: [Run.buySupply, 1],
  dropSupply: [Run.dropSupply, 1],
  setTactic: [Run.setTactic, 2],
  setSwitch: [Run.setSwitch, 2],
  setOrder: [Run.setOrder, 1],
  takeEvent: [Run.takeEvent, 0],
  giftGold: [Run.giftGold, 1],
  giftSlot: [Run.giftSlot, 1],
};

/** The most log entries a run may have: far more than any real run. */
export const MAX_LOG = 5000;

export function replayRun(claim) {
  const fail = (error, at = null) => ({ ok: false, error, at });
  const { seed, warriorId, log } = claim ?? {};
  if (typeof seed !== 'string' || seed === '') return fail('No seed.');
  if (!Array.isArray(log)) return fail('No log.');
  if (log.length > MAX_LOG) return fail('The log is too long.');
  const unlocked = claim.unlocked ?? null;
  if (unlocked !== null && !(Array.isArray(unlocked) && unlocked.every((w) => typeof w === 'string'))) return fail('Bad roster.');
  const heroic = claim.heroic ?? 0;
  if (!Number.isInteger(heroic) || heroic < 0 || heroic > MAX_HEROIC) return fail('Bad Heroic level.');
  const mutator = claim.mutator ?? null;
  if (mutator !== null && !(typeof mutator === 'string' && Object.hasOwn(MUTATORS, mutator))) return fail('Unknown mutator.');
  const kit = claim.kit ?? null;
  if (kit !== null && kit !== 'alt') return fail('Unknown kit.');
  const nemesis = claim.nemesis ?? null;
  if (nemesis !== null && !validNemesis(nemesis)) return fail('Bad nemesis.');
  let run;
  if (claim.duo != null) {
    if (typeof warriorId !== 'string' || !Object.hasOwn(WARRIORS, warriorId)) return fail('Unknown warrior.');
    try {
      run = createLobbyRun(warriorId, seed, claim.duo);
    } catch {
      return fail('Bad Duo lobby.');
    }
  } else if (claim.lobby != null) {
    if (typeof warriorId !== 'string' || !Object.hasOwn(WARRIORS, warriorId)) return fail('Unknown warrior.');
    run = Run.createRun(warriorId, seed, structuredClone(claim.lobby), heroic, mutator, kit);
  } else {
    const draft = createDraft(seed, unlocked, nemesis && { name: nemesis.name, style: nemesis.style, warriorId: nemesis.warriorId }, mutator);
    if (heroic) draft.heroic = heroic;
    if (mutator) draft.mutator = mutator;
    if (kit) draft.kit = kit;
    const picked = pick(draft, warriorId);
    if (!picked.ok) return fail(`The draft: ${picked.error}`);
    run = startRun(draft);
  }
  if (claim.ghosts != null) {
    if (typeof claim.ghosts !== 'object' || Array.isArray(claim.ghosts)) return fail('Bad ghosts.');
    run.ghosts = structuredClone(claim.ghosts);
  }
  // Logged as the client's run is: a logged run keeps undoable purchases (Run.undoBuy).
  run.log = [];
  const fights = [];
  for (let i = 0; i < log.length; i++) {
    const op = log[i];
    if (!Array.isArray(op) || typeof op[0] !== 'string') return fail('Bad log entry.', i);
    if (run.status !== 'shopping') return fail('Actions after the run ended.', i);
    if (op[0] === 'fight') {
      const before = { round: run.round, build: Run.toBuild(run), wins: run.wins, losses: run.losses };
      const champion = Run.championRound(run)?.id ?? null;
      const nemesis = !champion && !!run.lobby && !!rivalFor(run.lobby, run.round).nemesis;
      let outcome;
      let opponent;
      let result;
      // A Duo lobby's duel as fought (its seed, both builds), for the
      // lobby's watchers: yours, the first of yours in a relay; none in a
      // relay your partner held without you.
      let duel = null;
      if (run.duo?.lobby) {
        const played = playLobbyRound(run);
        const f = played.fights.find((x) => x.who === 'you') ?? null;
        ({ opponent, result } = f ?? played.fights[0]);
        outcome = played.team.outcome;
        duel = f && { seed: f.seed, build: f.build };
      } else ({ outcome, opponent, result } = playRound(run));
      if (outcome !== op[1]) return fail(`Round ${before.round} was a ${outcome}, not a ${op[1]}.`, i);
      // foe and side: the fight as it was simulated, for a live lobby's
      // spectators (server/app.js).
      fights.push({ ...before, outcome, champion, ghost: opponent.ghost?.id ?? null, nemesis, foe: opponent.build, side: opponent.side ?? 'a', method: result.method,
        ...(run.duo?.lobby
          ? { against: duel ? opponent.seat ?? null : null, duel: duel ? (result.winner === 'a' ? 'win' : result.winner === 'b' ? 'loss' : 'draw') : null,
              seed: duel?.seed ?? null, fought: duel?.build ?? null }
          : {}) });
      continue;
    }
    // Both players in a live lobby must see one fight: no cries there.
    if (op[0] === 'battleCry' && (claim.lobby != null || claim.duo != null)) return fail('No battle cries in a live lobby.', i);
    const action = ACTIONS[op[0]];
    if (!action || op.length !== action[1] + 1) return fail(`Unknown action ${op[0]}.`, i);
    const res = action[0](run, ...op.slice(1));
    if (!res?.ok) return fail(`${op[0]} failed: ${res?.error ?? 'no result'}`, i);
  }
  return { ok: true, run, fights };
}

/** A claim's nemesis: a name, a rival style and a warrior. */
function validNemesis(n) {
  return (
    typeof n === 'object' &&
    typeof n.name === 'string' &&
    n.name.length > 0 &&
    n.name.length <= NEMESIS_RULES.maxName &&
    typeof n.style === 'string' &&
    Object.hasOwn(RIVAL_STYLES, n.style) &&
    typeof n.warriorId === 'string' &&
    Object.hasOwn(WARRIORS, n.warriorId)
  );
}
