/**
 * Playable warriors.
 *   startingKit  what a run begins with (slot → item id)
 *   iconicKit    the "standard" historical loadout used by the matchup lab
 *   passive      always-on modifiers
 */
export const WARRIORS = {
  samurai: {
    id: 'samurai',
    name: 'Samurai',
    culture: 'samurai',
    era: 'Japan, c. 1180–1600',
    blurb: 'An archer first and a swordsman second. Light, layered armor and a strong game at every range.',
    passive: { name: 'Way of horse and bow', desc: '+5% ranged accuracy.', mods: { rangedAccuracy: 0.05 } },
    startingKit: { main: 'katana', dagger: 'tanto', torso: 'do-maru' },
    iconicKit: {
      ranged: 'yumi', long: 'yari', main: 'katana', dagger: 'tanto',
      head: 'kabuto', torso: 'do-maru', arms: 'kote', legs: 'suneate-haidate',
    },
    iconicPerks: ['kyujutsu'],
    iconicTactics: { range: 'hold', target: 'any', tempo: 'balanced' },
  },
  knight: {
    id: 'knight',
    name: 'Knight',
    culture: 'knight',
    era: 'Western Europe, c. 1350–1500',
    blurb: 'Heavily armored foot combatant. Weak at range. Wins by closing in and finding the gaps.',
    passive: { name: 'Trained in harness', desc: 'Carried weight costs 15% less stamina.', mods: { weightPenalty: -0.15 } },
    startingKit: { main: 'arming-sword', dagger: 'bollock-dagger', torso: 'mail-hauberk' },
    iconicKit: {
      long: 'poleaxe', main: 'longsword', dagger: 'rondel-dagger',
      head: 'bascinet', torso: 'plate-cuirass', arms: 'vambraces', legs: 'greaves',
    },
    iconicPerks: ['conditioning'],
    iconicTactics: { range: 'press', target: 'any', tempo: 'patient' },
  },
};

export const WARRIOR_IDS = Object.keys(WARRIORS);
