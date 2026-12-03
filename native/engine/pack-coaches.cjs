'use strict';
const { norm, hash } = require('./staff-completion.cjs');

// Titres de l'équipe première. Un libellé spécialisé (« Head of Rugby Operations »,
// « Assistant Head Coach »…) désigne une autre fonction.
const PRINCIPAUX = new Set([
  'head coach', "men's head coach", 'head of rugby', 'director of rugby', 'rugby manager', 'first team coach',
  'entraineur principal', 'entraineur general', 'entraineur en chef', 'directeur du rugby', 'capo allenatore',
  'manager', 'manager-entraineur', 'manager sportif', 'manager general', 'manager general sportif', "manager de l'equipe premiere",
]);
const GENERIQUE = /^(?:senior coach|coach|entraineur)$/;
const SPECIALITE = /\b(?:academ\w*|school|university|junior|youth|development|transition|reserve|u-?\d{2}|forwards?|backs?|defen[cs]e|attack|skills|scrum|kicking|lineout|conditioning|operations)\b/;
function rang(role) {
  const titre = norm(role).trim().replace(/’/g, "'").replace(/\s*-\s*/g, '-').replace(/\s+/g, ' ');
  if (titre.split(/\s*\/\s*/).every(poste => PRINCIPAUX.has(poste))) return 2;
  if (titre.startsWith('head coach of ') && !SPECIALITE.test(titre)) return 2;
  if (/^entraineur principal et en charge (?:du |des |de la |de l')/.test(titre)) return 2;
  return GENERIQUE.test(titre) ? 1 : 0;
}

function staffCoachNames(packStaff, registry, pages) {
  const names = new Map();
  if (!packStaff || !Object.keys(packStaff).length) return names;
  const employees = pages && new Map(pages.flat().map(p => [p.sourceStaffId, p]));
  for (const club of registry.clubs) {
    let best = null, concerne = false;
    for (const member of club.members) {
      const custom = packStaff[member.id];
      const identifie = custom && (custom.name || custom.role);
      if (member.historical && !identifie) continue;
      const employee = employees?.get(member.id);
      if (employees && !member.historical && employee?.clubId !== club.id) continue;
      const rank = rang(custom?.role ?? member.role);
      if (identifie && (rank || rang(member.role))) concerne = true;
      if (!rank) continue;
      // Même départage initial que la carrière pour deux personnes de même rang.
      const level = employee?.level ?? member.level ?? 45 + hash(member.id + ':level') % 31;
      if (!best || rank > best.rank || (rank === best.rank &&
          (level > best.level || (level === best.level && member.id < best.id)))) {
        best = { id: member.id, rank, level, name: custom?.name ?? employee?.name ?? member.name,
          coachId: employee?.id ?? null };
      }
    }
    if (concerne && best) names.set(club.id, { name: best.name, coachId: best.coachId });
  }
  return names;
}

module.exports = { staffCoachNames };
