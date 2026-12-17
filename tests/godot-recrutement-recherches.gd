extends "helpers/recrutement_fm.gd"
## Recrutement › Recherches : créer, voir l'avancement et la date de retour, recevoir des joueurs (note estimée), les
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
	for id: String in ["RechercheResultat_0", "RechercheNiveau_0", "RechercheEstimee_0", "RechercheConseil_0", "RechercheObserver_0", "RechercheApprocher_0", "RechercheSuivre_0", "RechercheEcarter_0", "RechercheModifier", "RechercheRelancer"]:
		check(node(id) != null, "Résultat · " + id)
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
