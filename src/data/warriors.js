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
    passive: {
      name: 'Way of horse and bow',
      desc: '+5% ranged accuracy, +3% defense, +10 max stamina.',
      mods: { rangedAccuracy: 0.05, defense: 0.03, staminaMax: 10 },
    },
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
  viking: {
    id: 'viking',
    name: 'Viking',
    culture: 'viking',
    era: 'Scandinavia, c. 793–1066',
    blurb: 'Spear, shield and axe. Lightly armored and flexible at every range, at its best behind a shield.',
    passive: { name: 'Seafarer', desc: '+10 max stamina, better footwork.', mods: { staminaMax: 10, mobility: 0.05 } },
    startingKit: { long: 'viking-spear', main: 'bearded-axe', shield: 'round-shield' },
    iconicKit: {
      ranged: 'viking-javelins', long: 'viking-spear', main: 'viking-sword', dagger: 'seax',
      shield: 'round-shield', head: 'gjermundbu', torso: 'byrnie',
    },
    iconicPerks: ['shield-drill'],
    iconicTactics: { range: 'balanced', target: 'any', tempo: 'balanced' },
  },
  roman: {
    id: 'roman',
    name: 'Legionary',
    culture: 'roman',
    era: 'Rome, c. 100 BC–AD 200',
    blurb: 'A pilum volley, then shield and short sword up close. A drilled professional built for formation fighting.',
    passive: { name: 'Professional soldier', desc: 'Carried weight costs 10% less stamina.', mods: { weightPenalty: -0.1 } },
    startingKit: { main: 'gladius', dagger: 'pugio', shield: 'scutum' },
    iconicKit: {
      ranged: 'pilum', main: 'gladius', dagger: 'pugio', shield: 'scutum',
      head: 'galea', torso: 'lorica-segmentata', arms: 'manica',
    },
    iconicPerks: ['palus-drill'],
    iconicTactics: { range: 'press', target: 'torso', tempo: 'balanced' },
  },
  spartan: {
    id: 'spartan',
    name: 'Spartan',
    culture: 'spartan',
    era: 'Sparta, c. 650–371 BC',
    blurb: 'Hoplite with spear and great shield, strongest at polearm range behind the aspis. The short sword is a backup.',
    passive: { name: 'Agoge', desc: '+10 max stamina.', mods: { staminaMax: 10 } },
    startingKit: { long: 'dory', main: 'xiphos', shield: 'aspis' },
    iconicKit: {
      long: 'dory', main: 'xiphos', dagger: 'encheiridion', shield: 'aspis',
      head: 'corinthian-helm', torso: 'bronze-cuirass', legs: 'knemides',
    },
    iconicPerks: ['phalanx-drill'],
    iconicTactics: { range: 'balanced', target: 'any', tempo: 'patient' },
  },
  aztec: {
    id: 'aztec',
    name: 'Jaguar Warrior',
    culture: 'aztec',
    era: 'Mexica Empire, c. 1428–1521',
    blurb: 'Light, fast and deadly against cloth. Obsidian chips on metal, so against armor bring a club or go for the clinch.',
    passive: {
      name: 'Taker of captives',
      desc: '+8% accuracy in the clinch, +4% defense.',
      mods: { grapple: 0.08, defense: 0.04 },
    },
    startingKit: { main: 'macuahuitl', shield: 'chimalli', torso: 'ichcahuipilli' },
    iconicKit: {
      ranged: 'atlatl', long: 'tepoztopilli', main: 'macuahuitl', dagger: 'tecpatl',
      shield: 'chimalli', head: 'jaguar-helm', torso: 'jaguar-tlahuiztli',
    },
    iconicPerks: ['seizing-captives'],
    iconicTactics: { range: 'press', target: 'legs', tempo: 'balanced' },
  },
};

export const WARRIOR_IDS = Object.keys(WARRIORS);
