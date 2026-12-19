# Voix de Gabi — production et limites au 8 novembre 2026

La direction retenue par Léo est Algenib, âgée, éraillée et énergique, avec un accent du Sud-Ouest et des R français non roulés. La référence approuvée est une création synthétique ; aucun enregistrement humain ni imitation d'une personne n'est utilisé. Les 74 textes de Gabi restent exacts.

## Production effectivement obtenue

Après l'arrêt initial à10clips, un essai du même projet gratuit a réussi à14:59UTC. La reprise a produit deux nouveaux fragments puis s'est arrêtée au premier HTTP429, à15:05:27UTC. **13fichiers sur74 sont préparés hors du jeu,61 restent absents.** Les appels sont uniques et espacés d'au moins25secondes après leur réponse ; aucun changement de clé, de projet, de modèle ou de facturation.

Les13WAV ont leurs empreintes, textes, provenance et formatPCM16mono24kHz validés. Une transcription locale Whisper est disponible pour chacun ; trois écarts dépassent le seuil de rapprochement et doivent être écoutés. Une transcription automatique ne certifie ni l'exactitude audible ni le naturel de l'interprétation. Les originaux ne sont ni tronqués ni modifiés.

Le lot partiel reste dans `E:/Cadrage-Debordement/audio/Gabi-Algenib-lot-complet-20261108`, hors du dépôt et de la distribution. **Aucun mélange Google/Qwen n'est introduit dans le jeu.** La version0.5 conserve ses38clips provisoires et36textes explicitement en attente ; un ancien enregistrement n'accompagne jamais un autre texte. La clé locale n'est ni enregistrée dans les journaux ni incluse dans le programme.

## Conditions vérifiées et portée

La [page tarifaire officielle](https://ai.google.dev/gemini-api/docs/pricing#gemini-3.8-flash-lite-tts), relue le8novembre2026, présente `gemini-3.8-flash-lite-tts` avec entrée et sortie gratuites au niveau Free Tier. Cela qualifie ces générations dans le projet sans facturation ; cela ne garantit pas l'accès futur ni des quotas illimités.

Les [conditions Gemini effectives au23mars2026](https://ai.google.dev/gemini-api/terms) distinguent services gratuits et payants, la mise à disposition de clientsAPI et l'utilisation de contenu généré. Google ne revendique pas la propriété des créations originales produites ; l'utilisateur conserve la responsabilité de leur usage et des attributions requises. Le contenu soumis gratuitement peut être utilisé pour améliorer les services. Les textes envoyés ici concernent uniquement notre personnage fictif.

L'architecture retenue est une **préproduction de WAV**, sans clientGoogle ni clé distribués aux joueurs. L'application Windows ne dépend pas d'une synthèse distante pendant la partie. L'application de cette distinction aux fichiers préproduits est une interprétation de ces conditions, pas une garantie générale de droits exclusifs ni un certificat «libre de droit». Les sorties originales sont conservées, y compris tout marquage d'origine ; aucune suppression de filigrane n'est prévue.

Preuves locales : plan74textes, `production.json`, arrêt durable, QC et transcriptions dans le dossier externe ; rapport de réception `task-21-voice-production-report.md` du workspace de mission. Aucune écoute humaine complète, couverture74/74 ou voix finale livrée n'est revendiquée.

## Mise à jour du 19 décembre 2026 — voix « R1 » (synthèse locale), non branchées

**État réel du jeu** : depuis le 8 novembre, `manifest.json` du guide porte 74 clips ElevenLabs finaux (`eleven-final-*`), tous accordés au texte actuel de `dialogues.json` ; les clips Qwen ne sont plus actifs. Le paragraphe « 13 fichiers sur 74 » ci-dessus est historique.

**Voix R1** : 102 WAV mono 24 kHz PCM16 générés en local avec VoxCPM2 (licence Apache-2.0), avec pour timbre de référence la voix ElevenLabs validée (abonnement Starter). Voix 100 % synthétique, aucun enregistrement humain. Rangés hors du dépôt dans `E:/Cadrage-Debordement/audio/Gabi-R1-voxcpm2/` (74 du plan + 28 répliques `extra-*`, avec `_rapport.json`). Chaque clip a une retranscription locale fidèle à au moins 90 % ; aucune écoute humaine.

**Pourquoi ils ne sont pas branchés** : le plan `plan-74.json` porte les anciens textes. Seuls 15 ids ont le texte exact du jeu actuel (club-01, effectif-01, composition-02, entrainement-01, entrainement-03, tactique-01, resultat-01, calendrier-01, classements-01, classements-03, finances-01, recrutement-01, recrutement-02, territoire-01, formation-03) ; les 59 autres diraient un autre texte que celui affiché. Remplacer seulement ces 15 mélangerait deux voix dans le guide. Le lecteur joue par texte exact et empreinte ; aucun événement du jeu (défaite, blessure, transfert…) ne lit de clip, donc les 28 `extra-*` n'ont pas d'emplacement.

**Suite possible** : régénérer les 74 clips R1 depuis les textes actuels de `dialogues.json`, les écouter, puis remplacer en bloc (manifeste, empreintes, `lip-sync.json`).

**Crédits** : mention « voix synthétiques » à prévoir. Avant toute sortie commerciale, vérifier la licence et les conditions ElevenLabs sur l'usage d'une voix ElevenLabs comme timbre de référence ; VoxCPM2 (Apache-2.0) n'impose pas cette condition, mais le timbre en dérive.
