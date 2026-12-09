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
};
