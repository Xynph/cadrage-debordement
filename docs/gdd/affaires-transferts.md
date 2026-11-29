# Affaires de transfert : un écran par offre

> **Statut** : implémenté (29/11/2026). Décision de Léo : option 1 « Étape par étape » (maquettes `temp/maquettes-transferts/opt-1`), fil des échanges de l'option 2, réaction de l'agent en trois mots de l'option 3.
> **Mode** : carrière Monde uniquement. **Liés** : `budget-transferts.md`, `vente-joueurs.md`, `calendrier-mutations.md`.
> **Code** : moteur `native/engine/affaires-transferts.cjs` (+ `.json`, suite `tests/affaires-transferts.cjs`) ; interface `native/godot/ui/immersive08/transfert_*.gd` (suite `tests/godot-transferts-ecrans`).

## 1. Principe

Une négociation = une **affaire**, suivie d'un écran plein par étape, dans le Recrutement. Aucun bouton « Confirmer » : un clic choisit et envoie. Aucune phrase d'aide : chiffres, pastilles (couleur + forme + mot), icônes. Le staff n'annonce que des estimations en pastilles (indemnité Prudent / Équitable / Généreux, accueil Bon accueil / Incertain / Mal parti) ; le résultat réel se découvre après coup en ▲/▼ dans le fil des échanges. Seuls sont exacts : le budget, ce que dit le club ou l'agent, et les montants de nos propres propositions.

## 2. États d'une affaire

`sens` achat | vente ; `etape` 1 à 4 (vente : 1 à 3) ; `statut` a_traiter, en_attente (réponse différée, prévue), reserve, conclu, refuse, abandonne. Sauvegarde : `S.affairesTransferts` (affaires + échanges datés, `delta` up/down). Vue : `model.clubLife.affairesTransferts`.

| Achat | Écran (page du Recrutement) | Commande |
|---|---|---|
| ① Offre | `offre_club` (A1) : 5 paliers d'indemnité cliquables | `affaire_devis`, `affaire_offre` |
| ② Réponse | `reponse_club` (A2) : « demande au moins X », Accepter sa demande / Revoir l'offre | `affaire_accepter_demande` |
| ③ Contrat | `contrat_agent` (A3) : grille 1-3 saisons × 5 salaires, propositions n/3, réaction Satisfait / Réservé / Agacé, masse salariale | `affaire_devis_contrat`, `affaire_contrat` |
| ④ Accord | `accord` (A4) : récapitulatif de l'enjeu, un clic « Signer », puis « Accord conclu » | `affaire_signer` |

Sorties : `affaire_abandonner` (toujours présent tant que l'affaire est ouverte). Rupture avec l'agent (3 propositions sans accord ou patience épuisée) et offre insultante du club : statut refuse, état lisible, sortie par Retour.

| Vente | Écran | Commande |
|---|---|---|
| ① Offre reçue | `offre_recue` (V1) : acheteur, montant, ce qui revient au budget, effectif après, vestiaire / supporters / président, période ; Accepter, Demander plus (+5 / +10 / +15 % avec accueil estimé), Refuser | `sale_answer` (accept, counter, decline) |
| ② Réponse | même page : « Il relève à X » (Accepter / Refuser) ou « Il se retire » | idem |
| ③ Vente conclue | même page : ▲/▼ réels du budget, de l'effectif, de la masse | idem |

La vente garde `sale_answer` comme vérité ; l'affaire `v:<offre>` en est le reflet (virtuelle avant la réponse).

## 3. Entrées

- Dossier d'un joueur d'un autre club, ligne du marché entre clubs, rapport du recruteur, discussion avec l'agent : « Faire une offre » / « Approcher le joueur » ouvre A1 (`transfert_kit.approcher`) ; un joueur libre garde la négociation « Offre au joueur ».
- Fiche joueur : bandeau « Affaire · étape » vers la page de l'étape. Entête du Recrutement : « Affaires en cours » (liste, filtres achats / ventes, états).
- Courrier : un courrier portant `affaireId` (offre reçue, joueur signé) a un bouton « Ouvrir l'offre » / « Ouvrir l'affaire » qui mène à la page de l'étape où en est l'affaire.
- Compatibilité : les anciennes fenêtres (marché entre clubs « Proposer l'accord », « Offres reçues ») restent appelables par le même code ; l'ancienne page `offres` offre en plus « Ouvrir l'offre » vers V1.

## 4. À venir (PR suivante)

Réponse différée du club (1 à 3 jours, `reponseJour`, statut en_attente), prolongation et pré-contrat sous le même modèle d'affaire.
