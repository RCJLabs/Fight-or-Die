/**
 * Tactics are the player's only input during a fight: set before it starts,
 * then the AI follows them. They're free to change between rounds. A build
 * may also have one switch (TACTIC_SWITCHES) that changes them mid-fight.
 */
export const TACTIC_OPTIONS = {
  range: [
    { id: 'hold', name: 'Hold distance', desc: 'Prefer the farthest band where you can still do damage.' },
    { id: 'balanced', name: 'Balanced', desc: 'Fight wherever the matchup favors you.' },
    { id: 'press', name: 'Press in', desc: 'Prefer closing the distance.' },
  ],
  target: [
    { id: 'any', name: 'Anywhere', desc: 'Take whatever is open.' },
    { id: 'head', name: 'Head', desc: 'Harder to hit. Serious head wounds stagger, and stacked ones kill.' },
    { id: 'torso', name: 'Torso', desc: 'Biggest target. Kills when wounds stack up.' },
    { id: 'arms', name: 'Arms', desc: 'Wounded arms hit weaker and miss more.' },
    { id: 'legs', name: 'Legs', desc: 'Wounded legs dodge worse, hit weaker and lose footwork contests. Disabled ones can’t escape a clinch.' },
  ],
  tempo: [
    {
      id: 'patient',
      name: 'Patient',
      desc: 'Guard when they’re about to swing, then riposte. Keeps a deep stamina reserve. Best in heavy armor behind a shield.',
    },
    { id: 'balanced', name: 'Balanced', desc: 'Trade blows when the exchange favors you, guard when it doesn’t.' },
    {
      id: 'relentless',
      name: 'Relentless',
      desc: 'Keep swinging and spend stamina freely. Pays off against heavily armored opponents.',
    },
  ],
};

export const DEFAULT_TACTICS = { range: 'balanced', target: 'any', tempo: 'balanced' };

/**
 * A tactics switch, "plan B": build.tactics.switch = { when, then }, where
 * `then` holds the tactics to change ({ range?, target?, tempo? }). At the
 * start of each tick, the first time its condition holds, those tactics
 * replace the current ones for the rest of the fight.
 *
 *   log     how the fight log puts it ("Your Viking is badly hurt and switches…")
 *   blood   hurt: below this much blood (out of 100)
 *   margin  ahead: at least this much more blood than the opponent
 */
export const TACTIC_SWITCHES = [
  { id: 'hurt', name: 'Badly hurt', desc: 'Your blood falls below half.', log: 'is badly hurt', blood: 50 },
  { id: 'ahead', name: 'Well ahead', desc: 'You have 20 more blood than they do.', log: 'is well ahead', margin: 20 },
  {
    id: 'their-ammo',
    name: 'Their missiles are spent',
    desc: 'They have no shots left, or never had any.',
    log: 'sees their missiles are spent',
  },
  { id: 'tired', name: 'Exhausted', desc: 'Your stamina runs out.', log: 'is exhausted' },
];
