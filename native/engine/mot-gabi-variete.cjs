'use strict';
// « Le mot de Gabi » avant un match : mêmes clés, mêmes chiffres, mots qui tournent (31/12/2026, demande de Léo).
// AFFICHAGE SEULEMENT : `titre`, `detail` et `phrase` du moteur (avant-match.cjs) ne changent pas ; on joint `titreDit`,
// `detailDit` et `phraseDite`, lus par ui/immersive08/match_avant_adversaire.gd. Rang du match : aucun tirage, même partie
// rechargée, mêmes mots. Un titre inconnu (plan adverse, joueur nommé, arbitre) reste tel quel. Titres : 40 signes au plus.
const { numeroDuMatch } = require('./causeries-variete.cjs');

const TITRES = {
  'Pas de relâchement': ['Pas de relâchement', 'Respecter l’adversaire', 'Aucun ballon à moitié joué', 'Se méfier de nous-mêmes'],
  'Gagner les collisions': ['Gagner les collisions', 'Avancer à chaque contact', 'Être les plus durs au ruck', 'Marquer le premier impact'],
  'Respecter le plan de jeu': ['Respecter le plan de jeu', 'Rester dans notre jeu', 'Ne pas s’éparpiller', 'Tenir notre idée jusqu’au bout'],
  'Réussir les 20 premières minutes': ['Réussir les 20 premières minutes', 'Bien entrer dans le match', 'Prendre le match par le bon bout', 'Ne rien donner d’entrée'],
  'Fermer les extérieurs': ['Fermer les extérieurs', 'Monter ensemble au large', 'Ne rien laisser dans les couloirs', 'Garder du monde sur la largeur'],
  'Mettre du rythme': ['Mettre du rythme', 'Jouer vite sur chaque ruck', 'Les faire courir', 'Ne pas les laisser souffler'],
  'Zéro pénalité dans nos 40': ['Zéro pénalité dans nos 40', 'Pas de faute à portée de tir', 'Priver leur buteur de tirs', 'Discipline devant nos poteaux'],
  'Jouer sur notre touche': ['Jouer sur notre touche', 'Taper en touche sans hésiter', 'Lancer le jeu depuis l’alignement', 'S’appuyer sur nos sauteurs'],
  'Sécuriser nos lancers': ['Sécuriser nos lancers', 'Assurer en touche', 'Des annonces simples en touche', 'Lancer court quand ça chauffe'],
  'Pousser en mêlée': ['Pousser en mêlée', 'Garder le ballon en mêlée', 'Chercher la pénalité en mêlée', 'Insister en mêlée'],
  'Tenir en mêlée': ['Tenir en mêlée', 'Sortir vite le ballon de mêlée', 'Rester stables en mêlée', 'Ne pas reculer en mêlée'],
  'Casser leur dynamique': ['Casser leur dynamique', 'Les faire douter tôt', 'Arrêter leur bonne passe', 'Leur gâcher la série'],
  'Jouer simple sous la pluie': ['Jouer simple sous la pluie', 'Mains sûres, ballon mouillé', 'Peu de passes, beaucoup de pied', 'Laisser les en-avant à l’autre camp'],
  'Avancer devant sur une pelouse lourde': ['Avancer devant sur une pelouse lourde', 'Un match pour les avants', 'Garder le ballon au chaud', 'Du pied et du ballon porté'],
  'Gérer l’effort dans la chaleur': ['Gérer l’effort dans la chaleur', 'Faire vivre le banc plus tôt', 'Courir juste, pas courir plus', 'Garder des jambes pour la fin'],
  'Marquer tôt avec le vent': ['Marquer tôt avec le vent', 'Profiter du vent avant la pause', 'Prendre de l’avance tant qu’il souffle'],
  'Tenir le score face au vent': ['Tenir le score face au vent', 'Rester au contact avant la pause', 'Garder le ballon face au vent'],
};
const DETAILS = {
  'avancer sur chaque impact': ['avancer sur chaque impact', 'le soutien arrive en même temps que le porteur', 'le premier qui recule perd le ruck'],
  'patience et discipline': ['patience et discipline', 'même si le score ne vient pas tout de suite', 'une idée, et tout le monde la suit'],
  'le premier temps fort donne le ton': ['le premier temps fort donne le ton', 'les premiers points pèsent toujours lourd', 'des sorties de camp propres, pas de cadeau'],
  'on est favoris : causerie exigeante avant le coup d’envoi': ['on est favoris : causerie exigeante avant le coup d’envoi', 'favoris, donc attendus : une causerie exigeante s’impose', 'notre niveau ne suffira pas seul : secoue-les avant'],
};
const FINS = ['Trois clés pour moi :', 'Voilà ce que je surveillerais :', 'Trois choses à garder en tête :', 'Si je devais n’en garder que trois :', 'Mon carnet dit ceci :', 'Pour les gêner, je vois ça :', 'Ce que je dirais aux gars :', 'Trois priorités :'];
const FIN = 'Trois clés pour moi :';
const tour = (n, l) => l[((n % l.length) + l.length) % l.length];

function varier(model) {
  const am = model?.clubLife?.avantMatch, g = am?.gabi;
  if (!g || !Array.isArray(g.cles) || model.club?.id == null) return model;
  const n = numeroDuMatch(model, model.club.id, am.fixtureId);
  const cles = g.cles.map(c => ({ ...c, ...(TITRES[c.titre] ? { titreDit: tour(n, TITRES[c.titre]) } : {}), ...(DETAILS[c.detail] ? { detailDit: tour(n, DETAILS[c.detail]) } : {}) }));
  const phrase = String(g.phrase || ''), phraseDite = phrase.endsWith(FIN) && cles.length === 3 ? phrase.slice(0, -FIN.length) + tour(n, FINS) : phrase;
  model.clubLife = { ...model.clubLife, avantMatch: { ...am, gabi: { ...g, cles, phraseDite } } };
  return model;
}

module.exports = Object.freeze({ varier, TITRES, DETAILS, FINS });
