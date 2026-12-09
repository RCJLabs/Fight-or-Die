# Multiplayer

How Fight or Die plays against other people: friend duels, ghost rivals in
online runs, live six-seat lobbies, and the daily challenge's leaderboard
(December 2026). A ranked ladder is not built yet (see the end).

## Why it works

Fights are deterministic: two builds and a seed decide a fight completely
(CLAUDE.md). So only builds ever cross the network, never a fight, and a
server can check anything a client claims by playing it again with the same
engine. The JS engine is the reference, runs headless in Node, and the
Godot client is a line-for-line port held to it by golden fixtures, so the
server and every client agree to the tick.

## Friend duels (no server)

- A **build code** (`DUEL-…`, `src/engine/replay.js` `encodeBuild`) carries
  one build, a name and a round. Copy build code is in the shop and on the
  end screen.
- **Duel a friend** on the main menu takes two codes, yours (filled in from
  the run) and your friend's (from the clipboard). `duelFight` puts the two
  codes in order and seeds the fight and its battlefield from both, so both
  friends see the same fight whichever code they paste first.
- A duel is shown like a fight code: nothing in the run changes.

## Online runs and ghosts

An online run is a normal drafted run whose seed the server dealt. Each
round's rival is a **ghost** where one exists: the build another player took
into the same round, battle order and wounds included, exactly as they
fought with it. Champion rounds stay champions. With no ghost to give, the
rival bot fights as offline.

Now and then the ghost is **your own best crowned run** instead (server
`selfGhost`): rounds 4 to 9 but a champion's, an 8% chance a round, once a
run, no mutators. It's that run's build from the same round, from any rules
version whose code still decodes, named "Your Knight of 12 March" (the day
that run began) and served with `self: true`. It checks like any ghost and
sends you no ghost news.

- **Action log.** A drafted run keeps `run.log`: every action that succeeded
  (`['buy', 2]`, `['setTactic', 'tempo', 'aggressive']`, …) and each round's
  fight (`['fight', 'win']`), written by `run.js` (`note`) and its port
  (`Run._note`). Bots' runs have no log and record nothing.
- **Replay.** `src/engine/verify.js` `replayRun({ seed, unlocked, warriorId,
  log, ghosts })` redoes the draft from the seed and roster, then every
  action and fight. An action that fails, or a fight that doesn't come out as
  logged, makes the claim false. The replayed run is the truth: the server
  stores its builds, not the client's.
- **Ghosts** live in `run.ghosts` by round (`{ id, name, code }`).
  `bot.js` `opponentForRun` meets a champion first, then the round's ghost,
  then the rival bot (`ghostOpponent`, ported in `bot.gd`).
- **Matching.** `POST /v1/runs/:id/ghost` picks a build from the same round
  and rules, with a win more or fewer, never your own. It prefers the run
  this seat met before (a rival who grows), then the drafted rival's warrior,
  then the same wins, and avoids a run already met in another seat. A run
  with a twist (a run mutator, `src/data/mutators.js`) sends it as
  `mutator` and draws from that twist's own pool: its builds are kept under
  `<stamp>:<mutator>`, so an unarmored run never meets an armored ghost.
- A run with a nemesis (a rival bot who beat the player twice before,
  `src/data/rivals.js`) sends it as `nemesis` (`{ name, style, warriorId }`)
  with each check, and the replay puts them in the draft. The client asks
  for no ghost in the nemesis's rounds: the nemesis fights in person.
- **No dodging a ghost.** The server remembers the ghost it gave for each
  round and asking again returns the same one. A check fails if a round that
  was fought didn't meet its ghost. So the client won't fight a round until
  the server has answered for it (`Main.ghost_ready`). That covers the Fight
  button, the shop's timer and the rounds played while you're away. Three
  failed tries in a row, or an error from the server, and the run carries on
  offline.
- **Checks.** After each fight the client sends the whole run so far
  (`POST /v1/runs/:id/check`), one check at a time. Each round checked
  becomes a ghost for others. A round once checked is pinned: a later claim
  that played it with another build fails, which stops rewinding a lost
  fight. A run that fails a check leaves the ghost pool and plays on offline.

## Live lobbies

Up to six players draft together and play their runs on one clock
(`server/lobbies.js`). **Live lobby** on the main menu (M, when online):

- **Quick match** joins an open quick match or opens one; it starts 30
  seconds after a second player joins (at once with six). **New lobby**
  gives a five-character code to send to friends, and its host starts the
  draft. Bots take every empty seat.
- **The draft:** the six seats pick in a seeded order from ten warriors,
  every warrior open, 25 seconds a pick; time up, the server picks the
  seat's favourite. The game's draft screen shows it, with players' names.
- **Rounds:** every run in the lobby shares one seed, so each round's
  battlefield and fight seed are the same for all. Everyone shops at once;
  **Fight** (or the clock) says you're ready, sending the run so far. When
  everyone is ready, or the round's time is up (90 seconds for round 1, then
  120 from one round's pairing to the next, watching included), the server
  pairs the round.
- **Pairing** is a round robin over the seats in draft order, so in five
  rival rounds every seat meets every other once. Each run's lobby lists its
  rivals in that order, so the run's rival for a round (`rivalFor`) is the
  seat the server pairs it with. Two players who are both ready meet each
  other: each is served the other's build, the earlier seat fighting as
  side a. A player paired with a bot seat, or with someone not ready, meets
  that seat's rival bot. Champion rounds are everyone's own.
- **One fight, two screens.** A served opponent with `side: 'b'` makes the
  run fight as side b: `bot.js` `fightOpponent` simulates the fight that way
  round and mirrors the result (`combat.js` `mirrorResult`), so both players
  see the same fight, each as side a on their own screen, with opposite
  results. The golden fixtures cover the side-b fight in both engines.
- **Cheating:** ready replays the run like a check and pins the round's
  build, so a build can't change after ready, and a run can't fight a round
  its lobby hasn't paired. Every round is checked as in any online run.
- **Leaving:** a player not ready by the deadline drops out of the lobby, and
  one who leaves hands their seat to a bot. Either way their run plays on as
  an ordinary online run against ghosts. A run that ends leaves the lobby.
- **Watching after you're out:** a run that ends leaves the lobby's play,
  but its player can still look: the lobby view lists every round's fights
  (`fights`: round, seat labels, names, result from side a, method), kept
  on the lobby as each run is checked (two players who met share one
  entry, side a's). `GET /v1/lobbies/:code/fights/:round` gives that
  round's with fight codes, which the client plays as a spectator (the
  winner named, not Victory or Defeat). The end screen of a live run says
  Watch your lobby; the client polls the lobby while that screen is open.
- Lobbies live in the server's memory: a restart ends them, and their runs
  play on as ordinary online runs. The client polls the lobby each second or
  two (no sockets), which also keeps Fly's machine awake.
- Tests: `test/lobby.test.js` (pairings, a three-player lobby where paired
  players see one fight, quick match, timeouts, lies), and
  `godot/tests/live_e2e.gd`, three Godot clients against a running server.

### Duo lobbies (teams of two)

A live lobby with **Teams of two** chosen (`{ duo: true }` on create or
quick match; quick matches only join their own kind): eight seats, s1–s8, as
four pairs (s1+s2, s3+s4, …). It plays as the offline Duo run does, two
duels a round (README, Duo run), against the other pairs
(`src/engine/duo.js`, the lobby half).

- **Seats:** players fill s1, s3, s5, s7 first, so each has a pair of their
  own; before the draft **Sit here** (`POST …/sit { seat }`) moves you to an
  empty seat, beside a friend. Empty seats are bots: a bot partner, or a bot
  pair. The draft offers twelve warriors to the eight seats.
- **Meetings:** the four pairs meet in a round robin (`teamMeetings`, the
  rival rounds in turn: three rounds meet everyone, then again with home and
  away swapped). The home pair chooses the matchup (`POST …/face { round,
  face }`, either partner, the last choice standing): their first seat
  faces the other pair's first or second. The view's `meeting` says whom
  yours meets, whether you choose and the choice so far. Champion rounds:
  each player faces a champion, drawn for their own warrior (a run's
  champions leave its warrior out), so both partners' runs see the same
  two duels.
- **Gifts** (README, Duo run): a run logs its gift (`giftGold`,
  `giftSlot`); ready replays the run, so the server reads the gift from
  the checked run and keeps it on the seat. When the round is paired, a
  ready player's gift is served to their ready partner with the round
  (`duo_served.gift`, the view's `ghosts[round].gift`), and the partner's
  run takes it after that round's fights (`receiveServedGift`), so its
  check replays it from the server's record. A gift whose sender wasn't
  ready is lost with their round; a bot partner takes none.
- **Quick pings:** `POST …/ping { ping }`, an id from PINGS (data/duo.js),
  from the waiting room until the lobby is done. The pair keeps its last
  six, one a seat every 1.5 s (429 otherwise); the view's `pings` are your
  pair's: `{ seat, ping, you, name, at, ago }`. The client toasts a
  partner's new ones (if under 15 s old).
- **Team synergies** (README, Duo run) ride on the builds: each run works
  out both pairs' from the four builds it has, and fight codes carry them.
- **Builds:** a seat's build in a round is the one its player readied, or its
  bot's (each seat's bot drafts from its own seed, so every run sees the
  same one). Duel seeds are keyed by round and the earlier seat in draft
  order, so all four runs of a meeting replay the same two duels, sides and
  all. When the round is paired the server serves each run its partner's
  and the meeting's ready builds with the matchup (`duo_served`); the lobby
  view gives them as `ghosts` (`{ round: { face, builds: { seat: …} } }`).
- **One result for both:** partners' runs record the same team result
  (`playLobbyRound`). The server checks a Duo run from its own record of
  what it served, not from ghosts the client sends.
- **Relay lobbies:** `{ duo: true, relay: true }` on create or quick match
  (quick matches join only their own kind) plays each meeting as a relay
  (README, Duo run; `duo.js` `lobbyRelay`). Each pair chooses its own lead,
  every round: `POST …/face { round, face }` from either partner, where
  face is the index in the pair's team of who goes first (the last choice
  standing; no home pair). The view says `relay: true` and your pair's
  `lead` so far; the other pair's isn't shown until the round is paired,
  when both are served with the round (`duo_served.leads`, the view's
  `ghosts[round].leads: { team: 0|1 }`). The relay is fought from the home
  pair's side (seed `…:fight:<round>:relay:<home team>`) and mirrored for
  the away pair's runs, so all four see the same duels. Champion rounds: a
  pair relays against the champion (drawn for its first seat's warrior)
  and a second foe (`lobbyChampionPair`). Ready records your own duel as
  fought (its seed and your build with team synergies and wounds), so
  watchers' fight codes replay it; a relay your partner held without you
  has no duel of yours to watch.
- Tests: `test/duo.test.js` (meetings, duels, four runs of one lobby
  agreeing, the final), `test/lobby.test.js` (a Duo lobby played through,
  and a relay lobby: leads served, four runs agreeing, watchers' codes
  replaying) and `godot/tests/duo_e2e.gd`: three Godot clients, two of them
  partners, matchups and leads chosen, every round checked.

## Your ghosts

When someone's checked run fights your ghost, the server keeps the result
from your ghost's side, with a fight code (`ghost_fights`). **Your ghosts**
on the main menu (G, when online) lists the last 50, each with Watch, and
your ghosts' record against other players. The game asks for news on the
main menu at most once a minute; new fights get a toast and a "2 new"
badge until you open the list. A fight is recorded once, however often the
run that fought it is checked.

## Friend challenges

A duel (above) needs both build codes and shows the fight to whoever
pastes them. A challenge goes through the server instead: you send your
run's build (**Challenges** on the main menu, K, then Send), the server
keeps it under a six-letter code (`FOD-CH-K7QX2M`; no 0, O, 1, I or L)
and the game copies a message with it to send. A friend pastes it under
Challenges, sees whose it is, the warrior and the gear (never the
tactics or the build code), and answers with their own build: their
run's, or a build code they paste. The sender may name a duel custom
(`src/data/customs.js`: Trial by combat, To first blood, Holmgang, Munus;
the picker starts on the run twist's, if it brings one): the server keeps
it with the challenge (`challenges.custom`, a column added to older
databases on start), the friend sees the rules before answering, and the
fight is fought by them, its code carrying the custom. Challenges sent
before customs, or without one, are fought as usual. The server plays the fight (side a is
the friend; the seed is the challenge's and the friend's), keeps it
(`challenge_answers`) and returns its fight code, which the game plays.
Only a friend's first answer counts: answering again shows that fight
again, so nobody can try builds against it until one wins.

The answers come back to you with your ghost news: a toast, a "1 new" on
Challenges, and the list in the dialog with Watch, from your side. A
challenge stays open 30 days; a player sends at most 30 a day, and one
takes 100 answers. Both builds must be from the server's rules (a
challenge sent before an update can't be answered after it: send a new
one).

A build code can be written by hand, so a challenge's build isn't proof
of a run (unlike a ghost, which comes from a checked run). Challenges are
between friends; nothing ranks them.

## Another device

Online, **Copy a link code** gives `FODP-` and your secret token. On another
device, Online takes the code instead of a name and plays as the same
player (`GET /v1/players/me`): ghosts, name and leaderboards come along.
Anyone with the code plays as you, so the game shows it only on request.

## Last stand board

When a Last stand ends, the client sends its log to `POST /v1/stand/:date`
(`{ stamp, log }`). The server plays it back with `laststand.js`
`replayStand`, using the day's warrior and foes, and refuses one that isn't
over. It ranks by foes beaten, then by fewest ticks fought. One stand per
player per day, with the same date window as the daily.
`GET /v1/stand/:date` lists the top 100 and your place. The stand screen
shows them when the stand ends.

## Daily leaderboard

When a daily run ends, the client sends its log to
`POST /v1/daily/:date`. The server replays it from `daily:<date>` with every
warrior open and the day's twist (`run.js` `dailyMutator`, from 7 December
2026), as the game does, and ranks it by the crown, then wins, lives
left, losses and rounds. One result per player per day; dates from two days
back to a day ahead of the server's UTC date are open, for time zones. The
title screen shows your rank beside the day's result, and Leaderboard (B)
lists the top 100. Its other tab, **Online runs this week**, ranks finished
online runs from the last seven days, checked by the server, by the crown,
wins and fewer losses (`GET /v1/runs/week`).

## Pick the winner

Five fights a day between real players' builds (`server/picks.js`), the
same for everyone. The first request for a day deals them from the ghost
pool: snapshots under the current rules from round 5 on, from the last 21
days, two different players' builds within two rounds of each other, and
other warriors where the pool allows. A bot's build fills a side when the
pool is thin. The server fights each one when it deals the day and keeps
the results, so a later rules change doesn't change them.

Until you call, the client gets only the two builds (codes, rounds, names)
and the battlefield, not the seed, so the result can't be worked out. You
call all five (a winner each, and optionally killed, bled out or on
points) in one `POST`; the server scores them, once a player a day, and
answers with each result, its fight code to watch, your score, your days
in a row and the day's callers (best first: most right, then most hows,
then who called first). The calls also count in your stats' calls record
(`godot/ui/calls.gd`), the same one lobby calls use. The callers' board
has two tabs: today, and **All time** (`GET /v1/picks/alltime`): every
day's calls together, ranked by calls right, then hows, then fewer days.

In a live lobby, the round robin says who meets whom before a round is
paired, so the lobby view lists the round's other fights as `next`
(seat labels and names; a fight with at least one player in it, none on a
loot round or for a seat at the final). While you wait in the shop for
the others to be ready, you can call them. Each call is scored when its
fight shows up in the lobby's `fights`, and counts in your calls record.

## The server

`server/` is plain Node with no dependencies: `node:http` and
`node:sqlite` (Node 22.13+).

```sh
npm run server                       # http://localhost:8787, data in server/data/
PORT=9000 DB_PATH=/var/fod.db npm run server
DB_PATH=:memory: npm run server      # keeps nothing
```

| | |
|---|---|
| `GET /v1/health` | `{ ok, stamp }` |
| `POST /v1/players` | `{ name }` → `{ id, token, name }` |
| `GET /v1/players/me` | `{ id, name }` |
| `PATCH /v1/players/me` | `{ name }` → `{ id, name }` |
| `GET /v1/players/me/ghosts` | `?since=<id>` → `{ fights, record }` |
| `GET /v1/players/me/challenges` | `{ challenges, answers }`: yours, newest first, with the answers from your side |
| `POST /v1/challenges` | `{ build, custom? }` (a build code; a duel custom's id, or none) → `{ id, warriorId, round, custom }` |
| `GET /v1/challenges/:id` | `{ id, from, warriorId, round, custom, gear, yours, answered }`; no player needed |
| `POST /v1/challenges/:id/answer` | `{ build }` → `{ outcome, code, counted }`: the fight from your side; `counted: false` when you'd answered before |
| `GET /v1/players/me/save` | → `{ save, updated }`: your save code (`FODS1-…`), or `save: null` |
| `POST /v1/players/me/save` | `{ save }` → `{ ok, updated }`: replaces it (64 KB at most). The game merges before it sends (`SaveSync`), so devices never lose each other's progress |
| `GET /v1/runs/week` | `{ entries }` |
| `POST /v1/runs` | `{ stamp }` → `{ id, seed }` |
| `POST /v1/runs/:id/ghost` | `{ round, seat, warriorId, wins, mutator }` → `{ ghost }` |
| `POST /v1/runs/:id/check` | `{ warriorId, roster, heroic, mutator, nemesis, kit, log, ghosts }` → `{ fights, wins, losses, status, crowned }` |
| `POST /v1/daily/:date` | `{ stamp, warriorId, log }` → `{ rank, players, entry }` |
| `GET /v1/daily/:date` | `{ date, entries, players, you }` |
| `POST /v1/stand/:date` | `{ stamp, log }` → `{ rank, players, entry }` |
| `GET /v1/stand/:date` | `{ date, entries, players, you }` |
| `POST /v1/lobbies` | `{ stamp, quick }` → lobby |
| `GET /v1/lobbies/:code` | lobby: seats, draft, round, time left, your run and opponents |
| `POST /v1/lobbies/:code/join` | `{ stamp }` → lobby |
| `POST /v1/lobbies/:code/start` | host only → lobby |
| `POST /v1/lobbies/:code/pick` | `{ warriorId }` → lobby |
| `POST /v1/lobbies/:code/ready` | `{ round, log, ghosts }` → lobby |
| `POST /v1/lobbies/:code/leave` | `{ left }` |
| `POST /v1/lobbies/:code/sit` | Duo lobby, before the draft: `{ seat }` → lobby |
| `POST /v1/lobbies/:code/face` | Duo lobby, the home pair: `{ round, face }` → lobby; a relay lobby, either pair: its lead |
| `POST /v1/lobbies/:code/ping` | Duo lobby: `{ ping }` (data/duo.js PINGS) → lobby |
| `GET /v1/lobbies/:code/fights/:round` | the round's fights, each with its fight code, for watching |
| `GET /v1/picks/:date` | `{ date, count, hows, matchups, you }` (`you` once you've called) |
| `POST /v1/picks/:date` | `{ calls: [{ w, how }] }` → `{ right, hows, verdicts, results, streak, board }` |
| `GET /v1/picks/:date/board` | `{ date, players, top, you }` |
| `GET /v1/picks/alltime` | `{ players, top, you }`, each with `right`, `hows` and `days` |

- **Who you are:** registering returns a secret token, sent as
  `Authorization: Bearer …`; the server keeps only its hash. No accounts or
  passwords yet. A lost token is a new player.
- **Rules must match.** Clients send `rulesStamp()`, a hash of the data and
  AI tuning, and the server refuses other rules (409). Runs and ghosts are
  per stamp, so a balance patch starts a fresh ghost pool and the bots fill
  in until it refills. **Deploy the server from the same commit as the
  builds.**
- **Limits:** 512 KB a request, 240 requests a minute per address, 200
  online runs a day per player. Names: 2–20 letters, digits, spaces and
  `- _ ' .`.
- **Tests:** `test/server.test.js` (in `npm test`) runs the server in memory
  against bot-played runs: checks, lies, rewinds, ghost runs, the daily.
  `godot/tests/online_e2e.gd` plays two Godot clients and a daily against a
  running server (see its header).

## The client

- `godot/ui/online.gd` (`Online`) is the HTTP client: `HTTPRequest`, which
  works in the exe, the apk and the web build (the server allows any
  origin).
- **Online** on the main menu (O): the server's address, your name, and
  whether new runs go online. Saved in `user://online.json`.
- The server's address ships with the game: the project setting
  `fight_or_die/online/server` (https://fight-or-die.fly.dev). A player
  still connects once, with a name, from Online; another address can be
  entered there.
- New drafted runs ask the server for a seed when you're online. If it can't
  be reached, the run is offline (a toast says so). Runs started from the
  Warriors screen and the daily stay as they were; the daily's result goes to
  the leaderboard whenever you're registered.

## Hosting

The server runs on **Fly.io** at **https://fight-or-die.fly.dev** (app
`fight-or-die`, region `sjc`, one `shared-cpu-1x` 256 MB machine), and the
builds ship with that address (`fight_or_die/online/server` in
`godot/project.godot`).

- `Dockerfile` copies only `package.json`, `src/` and `server/`;
  `fly.toml` mounts the volume `fod_data` (1 GB, daily snapshots) at `/data`
  for the SQLite database.
- One machine only: the database lives on its volume. It stops when idle
  and wakes on the next request (a second or two).
- **Deploy with every rules change**, from the same commit as the builds,
  or online play refuses the new builds (409):

```sh
fly deploy --ha=false --remote-only
fly logs -a fight-or-die
```

  On a PC whose antivirus scans HTTPS (Norton does), the default Depot
  builder fails its TLS check; add `--depot=false`.
- Use HTTPS: the web build served over HTTPS can't call an HTTP server, and
  Android blocks plain HTTP by default. `http://localhost` is fine for
  testing on a PC.
- Godot checks certificates against its own bundle, not Windows'. Antivirus
  that re-signs HTTPS (Norton's SSL/TLS scanning) makes every request fail
  on that PC, and exe exclusions don't stop it. Norton's root can't even be
  trusted as is: it has an empty Authority Key Identifier, which Godot's
  mbedtls refuses to parse. The fix on one PC: `user://trusted_certs.crt`
  (`Online.TRUSTED_CERTS`), a PEM file the client trusts instead of its
  bundle when it's there, holding a copy of Norton's root with that empty
  extension removed (same name and key; trusted roots' own signatures
  aren't checked) and ISRG Root X1, which signs fly.dev's real certificate.
  Or turn off HTTPS scanning in Norton (Advanced Security → Web → Safe
  Web).

## Not built yet

- **Ranked ladder** (M): ratings and seasons on top of ghosts, matching by
  rating instead of record.
- **Accounts** (S–M): a way back to your player if every device is lost.
  Link codes cover moving between devices you still have.
- **Ghost pool seeding**: bot snapshots in an empty pool, so the first
  players meet "ghosts" too. Today the rival bots stand in, which is the
  same thing in practice.
