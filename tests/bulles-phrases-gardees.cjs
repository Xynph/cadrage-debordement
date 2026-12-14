'use strict';
// Garde « pas de phrase explicative, pas de bulle » (Léo, 14/12/2026) : les infobulles et phrases de consigne retirées
// des écrans traités ne reviennent pas. Lecture du code seulement, sans Godot.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');

const lire = f => fs.readFileSync(path.join(__dirname, '../native/godot/ui', f), 'utf8');

// Fichier -> phrases qui ne doivent plus figurer (la phrase de consigne ou l'infobulle qui expliquait au lieu d'agir).
const RETIREES = {
  'immersive08/player_canvas.gd': ['Il n’est pas proposé aux autres clubs', 'Confie une mission d’observation', 'Changer d’axe remet à zéro', 'Liste élite du XV de France', 'FullPlayerNoteMatches\"\n\tlegende.tooltip_text'],
  'socle/ecran_effectif.gd': ['Par nom ou par poste, sans tenir compte'],
  'squad_views_fiche.gd': ['Deux joueurs maximum', 'extend.tooltip_text'],
  'squad_views_composition.gd': ['Liste de 33 joueurs du XV de France', 'Remplaçant proposé par le staff au même poste', 'Indisponible ou qualification incompatible'],
  'youth_development_view.gd': ['enjeu.tooltip_text', 'sans.tooltip_text'],
  'entry_screens.gd': ['Rang à ce poste dans le championnat'],
  'reprise_view.gd': ['Gabi retient le choix prudent'],
  'immersive08/squad_tableau.gd': ['Moyenne de la saison en cours (notes de match', 'Cinq dernières notes de match'],
  'immersive08/match_avant_adversaire.gd': ['La causerie se tient au vestiaire'],
  'immersive08/reception_canvas.gd': ['Tout marquer comme lu'],
  'immersive08/reception_liste.gd': ['Déplier ou réduire les courriers', 'choisir · Entrée ouvrir le courrier'],
  'immersive08/travail_semaine.gd': ['Lecture du staff : nos avants face aux leurs'],
};

test('Les phrases explicatives et infobulles retirées ne reviennent pas', () => {
  for (const [fichier, phrases] of Object.entries(RETIREES)) {
    const code = lire(fichier);
    for (const phrase of phrases) assert.ok(!code.includes(phrase), `${fichier} : « ${phrase} » est revenu`);
  }
});

test('Fiche joueur : le bouton « Disponibilité » grisé reste muet et le statut de vente se limite à la valeur', () => {
  const code = lire('immersive08/player_canvas.gd');
  const vente = code.match(/static func _sale\([\s\S]*?\n\n/)?.[0] ?? '';
  assert.ok(vente.includes('PlayerSaleToggle'), 'bloc de vente trouvé');
  assert.ok(!/(toggle|offers)\.tooltip_text/.test(vente), 'ni le bouton « Disponibilité » ni « Offres reçues » n’ont d’infobulle');
  assert.match(vente, /"Valeur estimée %s" %/);
});
