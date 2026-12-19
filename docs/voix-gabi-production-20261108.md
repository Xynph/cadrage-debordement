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

## Mise à jour du 19 décembre 2026 — voix « R1 » actives

**Voix R1** : les 74 clips actifs du guide (`r1-<id>.wav`, PCM16 mono 24 kHz) sont des voix 100 % synthétiques, générées en local avec VoxCPM2 (licence Apache-2.0) à partir des textes exacts de `dialogues.json`, avec pour timbre de référence la voix ElevenLabs validée (abonnement Starter). Aucun enregistrement humain. Chaque clip a une retranscription locale fidèle à au moins 92,8 % ; **aucune écoute humaine n'a eu lieu**. Crédits : mention « voix synthétiques ».

**Conditions** : VoxCPM2 est Apache-2.0, mais le timbre de référence vient d'une sortie ElevenLabs : la licence et les conditions ElevenLabs sur cet usage sont **à vérifier avant toute sortie commerciale**.

**Archives** : les 74 WAV `eleven-final-*` (ElevenLabs) et les 38 WAV Qwen restent dans le dépôt, non actifs (le manifeste ne les cite plus). Les sources R1, 28 répliques `extra-*` inventées comprises, sont rangées hors du dépôt dans `E:/Cadrage-Debordement/audio/Gabi-R1-voxcpm2/` ; les `extra-*` ne sont pas branchées (aucun événement du jeu ne lit de clip).

**Lèvres** : `scripts/gabi-lip-sync-r1.py` régénère `lip-sync.json` d'après le son seul (ouverture, arrondi, étirement, fermeture dans les brèves pauses), sans alignement phonétique.

**Voix du guide de carrière activée (19/12/2026)** : `main_demarrage.gd` appelle `coach.setup(m, true)`. Vérifié sur la vraie scène : 74 bulles enregistrées, parole lancée, lèvres animées (pilote audio factice, aucune écoute réelle). La parole reste lancée sur demande (réécoute), jamais à l'ouverture.
