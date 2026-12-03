/**
 * Tactics are the player's only input during a fight: set before it starts,
 * then the AI follows them. They're free to change between rounds.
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
