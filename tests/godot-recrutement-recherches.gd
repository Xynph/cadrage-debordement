extends "helpers/recrutement_fm.gd"
## Recrutement › Recherches : créer, voir l'avancement et la date de retour, recevoir des joueurs (aucune note avant observation, note estimée après), les
## écarter, modifier, relancer, supprimer.

func marque() -> String: return "RECRUTEMENT_RECHERCHES"

func liste() -> Array:
	return app.model.get("clubLife", {}).get("rechercheCiblee", {}).get("recherches", [])

func scenario() -> void:
	app._navigate("Recrutement", false)
	await wait_engine()
	await attendre_lecture()
	await click_id("MarketTabRecherches")
	check(node("RechercheNouvelle") != null and node("RechercheResultats") != null, "Page des recherches")
	# Aucune recherche : les postes à renforcer, le coût écrit sur « Lancer », « Régler » qui ouvre la fenêtre au bon poste, les recruteurs.
	var lancer := node("BesoinLancer_0") as Button
	check(liste().is_empty() and lancer != null and lancer.text.contains("5") and lancer.text.contains("€"), "Recherche en un clic : coût sur le bouton (%s)" % (lancer.text if lancer != null else "absent"))
	check(node("RecruteurCarte_0") != null, "Recruteurs montrés en visage")
	lisible("Recherches vides")
	var maillot_vise := int(node("BesoinLigne_0").get_meta("maillot", 0))
	await click_id("BesoinRegler_0")
	check(node("RechercheFenetre") != null and int(app.management_ui.market.recherche_brouillon.maillot) == maillot_vise and liste().is_empty(), "« Régler » : fenêtre ouverte au poste, rien d'envoyé")
	await click_id("RechercheFermer")
	await click_id("RechercheNouvelle")
	for n in range(1, 16): check(node("NouvellePoste_%d" % n) != null, "Maillot %d à choisir" % n)
	for id: String in ["NouvelleRole_0", "NouvelleAge", "NouvelleNiveau_10", "NouvellePot_10", "NouvelleSalaire", "NouvellePrix", "NouvelleType_transfert",
			"NouvelleType_libre", "NouvelleType_pret", "NouvelleType_joker", "NouvelleOrigine_jiff", "NouvellePriorite_prioritaire", "NouvelleRecruteur_0", "NouvelleEnvoyer"]:
		check(node(id) != null, "Fenêtre · " + id)
	await click_id("NouvellePoste_11")
	await click_id("NouvellePriorite_prioritaire")
	check(node("RechercheReponseLe") != null, "La date de réponse est annoncée avant l'envoi")
	lisible("Nouvelle recherche")
	await capture("4-recherche-nouvelle")
	await click_id("NouvelleEnvoyer")
	check(app.bridge.last_response_ok and liste().size() == 1, "Recherche enregistrée")
	check(node("RechercheFenetre") == null and node("RechercheCarte_0") != null, "La recherche apparaît dans la liste")
	if liste().is_empty(): return
	check(int(liste()[0].maillot) == 11, "Au poste choisi")
	var statut := node("RechercheStatut_0") as Label
	check(statut != null and statut.text.contains("Retour le"), "Date de retour affichée")
	var compte := node("RecherchesCompte") as Label
	check(compte != null and compte.text.to_lower().begins_with("en cours") and compte.text.contains("1 / 4"), "Le compteur ne compte que les recherches en cours (%s)" % (compte.text if compte != null else "absent"))
	var jours := 0
	while jours < 24 and (liste().is_empty() or str(liste()[0].statut) != "terminee"):
		app._command("advance_day", {"fromDate": str(app.model.meta.calendarToday)})
		await wait_engine()
		jours += 1
	check(not liste().is_empty() and str(liste()[0].statut) == "terminee", "Rapport reçu après %d jours" % jours)
	app._navigate("Recrutement", false)
	await wait_engine()
	await click_id("MarketTabRecherches")
	compte = node("RecherchesCompte") as Label
	var carte := node("RechercheStatut_0") as Label
	check(compte != null and compte.text.contains("0 / 4") and carte != null and carte.text.contains("Rapport reçu"), "Une carte « Rapport reçu » reste affichée sans compter dans « En cours 0 / 4 » (%s)" % (compte.text if compte != null else "absent"))
	var resultats: Array = liste()[0].resultats
	check(not resultats.is_empty(), "Des joueurs trouvés")
	if resultats.is_empty(): return
	for id: String in ["RechercheResultat_0", "RechercheSansNote_0", "RechercheConseil_0", "RechercheObserver_0", "RechercheApprocher_0", "RechercheSuivre_0", "RechercheEcarter_0", "RechercheModifier", "RechercheRelancer"]:
		check(node(id) != null, "Résultat · " + id)
	# Décision de Léo (17/12/2026, comme FM) : trouvé et jamais observé = aucune note, ni « mieux / moins bien ».
	check(nodes("RechercheNiveau_*").is_empty() and nodes("RechercheMieux_*").is_empty() and nodes("RechercheEstimee_*").is_empty(), "Jamais observés : aucune note sur les cartes")
	check(resultats.all(func(q: Dictionary): return q.get("noteEstimee") == null and q.get("mieux") == null and q.get("conseil") == null), "Moteur : rien de la note pour un jamais observé")
	# Tous sauf le dernier sont observés (commande existante) : leur carte prend la note estimée du staff, le dernier reste sans note.
	var observes := maxi(1, resultats.size() - 1)
	for k in observes:
		var vise := str(resultats[k].playerId)
		var fiche := {}
		for p: Variant in app.model.get("market", []) + app.model.clubLife.get("interclubMarket", {}).get("candidates", []):
			if p is Dictionary and str(p.get("id", "")) == vise: fiche = p
		check(app._command("observe_player", {"playerId": vise, "confirmed": true, "context": fiche.get("scouting", {}).get("context", {})}), "Observation envoyée · " + vise)
		await wait_engine()
	jours = 0
	while jours < 21 and liste()[0].resultats.slice(0, observes).any(func(q: Dictionary): return q.get("suivi") == null):
		app._command("advance_day", {"fromDate": str(app.model.meta.calendarToday)})
		await wait_engine()
		jours += 1
	app._navigate("Recrutement", false)
	await wait_engine()
	await click_id("MarketTabRecherches")
	var vu: Dictionary = liste()[0].resultats[0]
	check(vu.get("suivi") != null and vu.get("noteEstimee") != null, "Observé après %d jours : note estimée du moteur" % jours)
	check(node("RechercheNiveau_0") != null and node("RechercheSansNote_0") == null and node("RechercheMieux_0") != null, "Carte de l'observé : sa note et la comparaison")
	if resultats.size() > 1: check(node("RechercheSansNote_%d" % (resultats.size() - 1)) != null and node("RechercheNiveau_%d" % (resultats.size() - 1)) == null, "Le jamais observé : toujours « — »")
	# Une seule note par joueur : le verdict part de la même base que la lettre montrée (estimation du staff), comparée à la
	# meilleure lettre de nos joueurs confirmés ou naturels à ce maillot (à défaut corrects).
	var Notation: Script = load("res://ui/notation_staff.gd")
	var Familiarite: Script = load("res://ui/familiarite_poste.gd")
	var maillot := int(liste()[0].maillot)
	var reference := -1
	for seuil: int in [Familiarite.CONFIRME, Familiarite.CORRECT]:
		for p: Variant in app.model.get("squad", []):
			if p is Dictionary and Familiarite.niveau(p, maillot) >= seuil: reference = maxi(reference, int(Notation.lettre_niveau(app.model, p, true).bas))
		if reference >= 0: break
	var compares := 0
	for k in observes:
		var pastille := node("RechercheNiveau_%d" % k)
		var verdict := node("RechercheMieux_%d" % k) as Label
		if pastille == null or verdict == null: continue
		var lettre: int = (Notation.LETTRES as Array).find(str(pastille.get_meta("lettre")))
		var attendu: String = "▲ MIEUX" if lettre > reference else "PAREIL" if lettre == reference else "MOINS BIEN"
		check(verdict.text == attendu, "Lettre %s face à notre meilleur %s : « %s » (montré « %s »)" % [pastille.get_meta("lettre"), Notation.texte_lettre(reference), attendu, verdict.text])
		compares += 1
	check(compares == observes, "Lettre et verdict comparés sur %d joueurs observés" % compares)
	lisible("Recherches")
	await capture("4-recherches")
	var nombre := nodes("RechercheResultat_*").size()
	await click_id("RechercheEcarter_0")
	check(nodes("RechercheResultat_*").size() == nombre - 1 and node("RechercheEcartes") != null, "Le joueur écarté quitte la liste")
	await click_id("RechercheModifier")
	var poste := node("NouvellePoste_11")
	check(poste != null and bool(poste.get_meta("choisi")), "Modifier reprend les critères")
	await touche(KEY_ESCAPE)
	await wait_engine()
	await click_id("RechercheRelancer")
	check(liste().size() == 2, "Relancer envoie une nouvelle recherche")
	await click_id("RechercheSupprimer")
	check(liste().size() == 1, "Supprimer retire la recherche")
