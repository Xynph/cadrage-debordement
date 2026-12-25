'use strict';
// Effets des séances sur une semaine : table par famille, semaine de référence et calcul borné. Sorti de
// calendar-planning.cjs (25/12/2026) pour servir aussi, tel quel, dans la VM du moteur (programme-presaison.cjs) : les
// clubs gérés par l'ordinateur suivent le même programme de pré-saison que le manager, avec les mêmes effets.
// `bareme` ({reference, bornes}) : semaine de référence propre à la pré-saison ; absent, celle de la saison.
function fabrique() {
const EFFETS = Object.freeze({
 strength:{fatigue:3,condition:-1,avants:4,arrieres:2,cohesion:0,blessure:2,moral:-1},
 speed:{fatigue:1,condition:0,avants:1,arrieres:3,cohesion:0,blessure:2,moral:0},
 team:{fatigue:2,condition:-1,avants:4,arrieres:0,cohesion:0,blessure:2,moral:0},
 skills:{fatigue:1,condition:0,avants:2,arrieres:3,cohesion:0,blessure:1,moral:1},
 kicking:{fatigue:1,condition:0,avants:0,arrieres:3,cohesion:0,blessure:0,moral:1},
 tactics:{fatigue:0,condition:0,avants:0,arrieres:0,cohesion:2,blessure:0,moral:0},
 video:{fatigue:-1,condition:1,avants:0,arrieres:0,cohesion:2,blessure:0,moral:0},
 recovery:{fatigue:-4,condition:3,avants:0,arrieres:0,cohesion:0,blessure:-2,moral:1}
});
const AXES = ['fatigue','condition','avants','arrieres','cohesion','blessure','moral'];
const BORNES = Object.freeze({fatigue:8,condition:5,avants:12,arrieres:12,cohesion:6,blessure:4,moral:2});
// Semaine de référence = la semaine moyenne du programme proposé par le staff sur une saison Monde (sonde du 22/11/2026,
// scripts/sonde-programme-entrainement.cjs) : sur une saison au programme par défaut, la simulation reste en moyenne
// celle d'avant. Une semaine type standard en reste à un ou deux points (avec la séance de force du lundi : +1 de
// fatigue, +2 % de progression ; sans elle, quand la récupération d'après-match tombe le lundi : -2 de fatigue, +1 de
// condition, -2 % pour les avants). Risque et moral (23/11/2026) : même méthode (scripts/sonde-seance-effets.cjs).
const REFERENCE = Object.freeze({fatigue:2,condition:2,avants:9,arrieres:9,cohesion:4,blessure:4,moral:1});

const COUTE = new Set(['fatigue','blessure']);
function apport(kind,axe,count,repetition) {
 const effet = EFFETS[kind]?.[axe] ?? 0;
 if (!repetition || !effet || COUTE.has(axe) === effet > 0) return effet*count;
 let part = 0;
 for (let n=0; n < count; n++) part += repetition[Math.min(n,repetition.length-1)];
 return effet*part;
}

// Effets bornés d'une semaine comptée par famille, en écart à la semaine standard. Semaine sans aucune séance au
// programme (avant-saison, trêve sans plan) : zéro, la semaine simulée reste celle d'avant.
function effectsOf(counts, planned = Object.values(counts).some(Boolean), repetition = null, bareme = null) {
 const effects = {}, reference = bareme?.reference ?? REFERENCE, bornes = bareme?.bornes ?? BORNES;
 for (const axe of AXES) {
  if (!planned) { effects[axe] = 0; continue; }
  const total = Object.entries(counts).reduce((n,[kind,count])=>n+apport(kind,axe,count,repetition),0);
  effects[axe] = Math.max(-bornes[axe],Math.min(bornes[axe],repetition ? Math.round(total-reference[axe]) || 0 : total-reference[axe]));
 }
 return effects;
}
return Object.freeze({EFFETS,AXES,BORNES,REFERENCE,apport,effectsOf});
}
module.exports = {...fabrique(),fabrique};
