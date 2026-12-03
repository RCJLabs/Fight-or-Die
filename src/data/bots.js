/**
 * How rival bots shop (src/engine/bot.js).
 *
 * Smart bots run an economy, as a TFT player does: they fill their kit
 * first, then bank toward the interest cap and break the bank only for a
 * strong buy. Gold above the bank goes on rerolls and on a battle order
 * picked for the opponent. Random bots buy at random.
 */
export const BOT_RULES = {
  /** Share of rival bots that are smart; the rest shop at random. */
  smartShare: 0.75,
  /** Smart bots spend freely through this round, while their kit is thin… */
  openRounds: 3,
  /**
   * …then keep this share of the interest cap banked (1 = the whole cap:
   * 15g, or 25g with a war chest)…
   */
  bank: 1,
  /**
   * …and dip below it only for a buy worth at least this much (bot.js
   * worth: a weapon or armor for an empty slot is 3+, a perk 2+, a relic
   * 2.5+; upgrades and swaps wait) or a battle order that suits the fight…
   */
  strongBuy: 2.5,
  /** …until this round, when they spend the bank down (0 = never), as a TFT player rolls down for the late game. */
  spendFrom: 9,
  /** Rerolls a round, paid from gold above the bank (free rerolls don't count). */
  rerolls: 2,
  /**
   * The price at which bots buy the next market tier: the old unlock pace
   * for tiers 2 and 3 (rounds 3 and 5). They also buy one when nothing in
   * the shop is worth their gold (smart bots: gold above the bank), since a
   * new tier restocks the market.
   */
  marketMark: { 2: 3, 3: 6, 4: 5 },
  /** Greedy and random bots issue a battle order this often, if they have the gold. */
  orderChance: 0.5,
};
