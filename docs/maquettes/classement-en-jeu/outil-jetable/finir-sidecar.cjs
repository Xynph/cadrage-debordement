'use strict';
// Jetable : ajoute au fichier de certitudes l'article de presse (variante C) pour le club demandé.
const fs = require('node:fs');
const [fichier, clubId] = [process.argv[2], Number(process.argv[3])];
const c = JSON.parse(fs.readFileSync(fichier, 'utf8'));
const e = c.evalue.find(x => x.clubId === clubId), nom = c.noms[clubId];
const rang = n => (n === 1 ? '1er' : n + 'e');
const classe = [...c.evalue].sort((a, b) => b.points - a.points).findIndex(x => x.clubId === clubId) + 1;
const jour = e.restants;
const reste = jour === 1 ? 'une journée' : jour + ' journées';
const articles = {
  qualifie: {
    sujet: `${nom} est en phase finale`,
    corps: `${nom} connaît sa destination. Avec ${e.points} points au classement, il ne peut plus sortir des six premiers : sa place en phase finale est acquise, quoi qu’il arrive sur les ${reste} qui restent à disputer.\n\nIl se classe ${rang(classe)} et finira entre la ${rang(e.rangMin)} et la ${rang(e.rangMax)} place. Reste à savoir s’il ira chercher une demi-finale directe ou passera par les barrages.\n\nDans le vestiaire, on assure vouloir terminer le travail : la deuxième place se joue encore.`,
  },
  relegue: {
    sujet: `${nom} est relégué`,
    corps: `${nom} descendra. Avec ${e.points} points et ${reste} à jouer, le club ne peut plus rattraper ses poursuivants : la relégation est actée.\n\nIl finira entre la ${rang(e.rangMin)} et la ${rang(e.rangMax)} place.`,
  },
  maintenu: {
    sujet: `${nom} est maintenu`,
    corps: `${nom} respire. Avec ${e.points} points au classement, le club ne peut plus descendre : son maintien est assuré, quoi qu’il arrive sur les ${reste} qui restent à disputer.\n\nIl finira entre la ${rang(e.rangMin)} et la ${rang(e.rangMax)} place.`,
  },
  elimine: {
    sujet: `${nom} ne jouera pas la phase finale`,
    corps: `${nom} n’ira pas en phase finale. Avec ${e.points} points, le club ne peut plus rejoindre les six premiers, quoi qu’il arrive sur les ${reste} qui restent à disputer.\n\nIl finira entre la ${rang(e.rangMin)} et la ${rang(e.rangMax)} place.`,
  },
};
const a = articles[e.statut];
if (!a) throw new Error('pas de certitude pour ' + nom);
c.article = { clubId, statut: e.statut, ...a };
fs.writeFileSync(fichier, JSON.stringify(c, null, 1));
console.log(nom, e.statut, '\n' + a.sujet + '\n' + a.corps);
