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
    { id: 'legs', name: 'Legs', desc: 'Wounded legs lose footwork contests and can’t escape a clinch.' },
  ],
  tempo: [
    { id: 'patient', name: 'Patient', desc: 'Guard until stamina is high or the opponent tires.' },
    { id: 'balanced', name: 'Balanced', desc: 'Attack while stamina is comfortable.' },
    { id: 'relentless', name: 'Relentless', desc: 'Attack whenever stamina allows.' },
  ],
};

export const DEFAULT_TACTICS = { range: 'balanced', target: 'any', tempo: 'balanced' };
