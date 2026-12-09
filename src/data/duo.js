/**
 * The Duo run (src/engine/duo.js): you and an AI partner against a pair of
 * bots each round. Two duels a round, everyone fights: 2-0 wins, 0-2
 * loses, a split goes to the pair with more blood left (a fighter killed
 * has none). Lives, wins and gold are the team's, as in a solo run.
 */
export const DUO_RULES = {
  // Warriors offered at the start: you pick yours, then your partner from
  // the rest. Your partner may be one you haven't recruited (it's the AI's
  // to play), but you pick from those you have.
  offered: 6,
  // Of the offer, at least this many you can pick (Lobby's draftMinOpen).
  minOpen: 3,
  // How your partner shops (bot.js personalities): it drafts round after
  // round from a seed of its own, so it grows like a lobby rival.
  partner: 'smart',
  // Tries for a second foe of a different warrior from the first.
  pairTries: 8,
  // Gifts to your partner: one a round, gold (up to maxGold) or the gear
  // in one of your slots. A gift reaches your partner at their next shop.
  // In a Duo lobby only a player partner takes gifts (a bot's build is
  // the same in every run, so it can't take one run's gift).
  gift: { maxGold: 10 },
  // The relay (a Duo run's other format, chosen at its start): the pairs
  // send their fighters out one at a time, and a duel's winner stays in,
  // blood and wounds as the duel left them, against the other pair's next.
  // A draw takes both out. The pair with a fighter standing wins the round.
  // You choose who of you leads; the pair you meet leads with its first (a
  // champion in their rounds, with a second foe behind). Against two duels
  // a round, for the same pairs (npm run sim -- relay): the relay wins
  // 1-3 points more often at rounds 3-12, champions' rounds within noise;
  // about 2.7 duels a relay.
  // Between their duels, a fighter who stays in gets this much blood back.
  relay: { heal: 0 },
  // Quick pings between partners in a Duo lobby (server/lobbies.js ping):
  // the last `kept` a pair has sent, one a seat every `everyMs`.
  pings: { kept: 6, everyMs: 1500 },
};

/**
 * Quick pings: what partners in a Duo lobby can say to each other, from a
 * fixed list (no free text, so nothing to moderate). Several plan the
 * team synergies (data/teams.js) and gifts.
 */
export const PINGS = [
  { id: 'heavy', text: 'I’ll go heavy.' },
  { id: 'light', text: 'I’ll go light.' },
  { id: 'shield', text: 'I’ll carry the shield, no bow.' },
  { id: 'bow', text: 'I’ll keep the bow.' },
  { id: 'gold', text: 'Could you spare some gold?' },
  { id: 'gift', text: 'A gift’s on its way.' },
  { id: 'thanks', text: 'Thanks!' },
  { id: 'ready', text: 'Ready when you are.' },
  { id: 'hurry', text: 'The clock’s running!' },
  { id: 'gg', text: 'Well fought!' },
];
