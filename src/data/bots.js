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
  /**
   * How bots value gear (gear-value.js): by what it adds in a fight, not by
   * its price. valueBands: how much of a fight happens at each range (far,
   * polearm, sword, clinch), from the share of damage dealt there in drafted
   * fights at round 6 (16%, 40%, 31% and 14%). Missile weapons count fully
   * with valueAmmo shots, less with fewer. A melee weapon counts valueSpeed
   * more for each point of speed above 8, less below: fitted, with 0.05–0.06
   * best, to which of two items wins more in drafted fights. A swap or
   * upgrade that makes the build valueScale × gain stronger is worth 1 +
   * that (gain 0.05 = 5%).
   */
  valueBands: [0.15, 0.4, 0.3, 0.15],
  valueAmmo: 3,
  valueSpeed: 0.05,
  valueScale: 10,
  /**
   * Signature effects that a build's damage dealt and taken don't count,
   * as the share of strength each adds per unit of the item's field (a
   * boolean counts 1): hold off 0.12 makes a build 8.8% stronger. Measured
   * in paired fights, each effect's items at ★ with and without it in their
   * warriors' drafted builds at rounds 9 and 12, then converted at 36 points
   * of win rate per unit of log strength, the slope of win rate on strength
   * over the other items measured there.
   */
  signatureValue: { holdOff: 0.74, parry: 0.3, firstBlow: 0.075, proof: 0.07, steady: 0.035, shieldHook: 0.24 },
  /**
   * A bot with nothing left to buy (bot.js maxedOut) values a swap by this
   * share of what the new item would add at ★★★ less the drill its gold
   * would have bought (bot.js pathGain), if that's more than what it adds
   * now. Without it, a ★★★ iklwa never makes way for an isizenze, which
   * starts weaker at ★. Against a fixed field: Zulu +1.5 points at round
   * 12 and +6.8 at 15, everyone +0.0/+0.1/+0.6 at rounds 9/12/15.
   */
  pathShare: 1,
  /**
   * A bot still buying gear looks ahead too, but its gold could buy other
   * gear, so the drill it gives up counts this many times over (bot.js
   * pathGain; 0 = only maxed-out bots look ahead). At 1.5, 58% of Māori
   * hold the tewhatewha at round 9, from 41%, and score 0.4–1.4 points
   * more at rounds 6–15; the whole field moves −0.05 to +0.17 (±0.2). At
   * 1 the Māori gained more but the field lost 0.1–0.3; at 3 nothing moved.
   */
  pathEarly: 1.5,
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
