/** Human-readable item stats. Shared by the browser UI and the CLI. */
import { QUALITY_BONUS, SIGNATURES } from '../data/constants.js';
import { MATERIALS } from '../data/materials.js';

const pct = (x) => `${Math.round(x * 100)}%`;
export const stars = (q) => '★'.repeat(q);

/** A tier-2 or tier-3 item's signature effect (SIGNATURES), as { name, text }, or null. */
export function signatureOf(item) {
  const sig = SIGNATURES.find((s) => item[s.key] !== undefined);
  if (!sig) return null;
  const v = item[sig.key];
  return { key: sig.key, name: sig.name, text: sig.text.replace('{pct}', pct(Number(v))).replace('{n}', String(v)) };
}

export function describeItem(item, q = 1) {
  const base = describeStats(item, q);
  const sig = signatureOf(item);
  return sig ? `${base} | ${sig.name}: ${sig.text}` : base;
}

function describeStats(item, q) {
  const k = q - 1;
  switch (item.kind) {
    case 'weapon': {
      const bands = Object.entries(item.bands)
        .filter(([, v]) => v > 0)
        .map(([b, v]) => `${b} ${pct(v)}`)
        .join(' · ');
      const atk = item.attacks.map((a) => `${a.type} ${Math.round(a.power * (1 + QUALITY_BONUS.power * k))}`).join(' / ');
      const extra = [];
      if (item.ammo) extra.push(`${item.ammo} shots`);
      if (item.reload) extra.push(`reload ${item.reload}`);
      if (item.misfire) extra.push(`misfire ${pct(item.misfire)}`);
      if (item.gapFinding) extra.push(`gap +${pct(item.gapFinding)}`);
      if (item.penetration) extra.push(`pierce ${pct(item.penetration)}`);
      if (item.brittle) extra.push(`chips on metal −${pct(item.brittle)}`);
      if (item.foulsShield) extra.push('fouls shields');
      if (item.hooksShield) extra.push(`hooks round shields ${pct(item.hooksShield)}`);
      if (item.entangles) extra.push(`entangles ${pct(item.entangles)}`);
      const lines = [
        bands,
        atk,
        `acc ${pct(item.accuracy + QUALITY_BONUS.accuracy * k)} · speed ${item.speed} · stamina ${item.stamina}`,
        `${item.weight} kg · ${item.hands === 2 ? 'two-handed' : 'one-handed'}${extra.length ? ' · ' + extra.join(' · ') : ''}`,
      ];
      // An alternate grip (fighter.js gripWeapon), on a line of its own.
      const g = item.grip;
      if (g) {
        const gb = Object.entries(g.bands)
          .filter(([, v]) => v > 0)
          .map(([b, v]) => `${b} ${pct(v)}`)
          .join(' · ');
        const ga = g.attacks.map((a) => `${a.type} ${Math.round(a.power * (1 + QUALITY_BONUS.power * k))}`).join(' / ');
        lines.push(`Up close, ${g.name}: ${gb} · ${ga}${g.gapFinding ? ` · gap +${pct(g.gapFinding)}` : ''}`);
      }
      return lines.join(' | ');
    }
    case 'armor': {
      const m = MATERIALS[item.material];
      const cov = Math.min(0.98, item.coverage + QUALITY_BONUS.coverage * k);
      return `${m.name}: stops cut ${pct(m.cut)} · thrust ${pct(m.thrust)} · blunt ${pct(m.blunt)} | covers ${pct(cov)} | ${item.weight} kg`;
    }
    case 'shield':
      return `+${pct(item.block + QUALITY_BONUS.block * k)} block when guarding (×1.5 vs missiles) · with a one-handed weapon in hand (a dagger will do) | ${item.weight} kg`;
    case 'perk':
    case 'relic':
      return item.effect;
    default:
      return '';
  }
}
