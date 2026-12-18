extends "helpers/recrutement_fm.gd"
## Recrutement › Plan d'effectif : onglets communs, trois saisons, un joueur placé une seule fois, liste du poste,
## « Chercher un joueur à ce poste » qui préremplit la recherche.
const Plan = preload("res://ui/immersive08/planificateur.gd")

func marque() -> String: return "RECRUTEMENT_PLAN"

func scenario() -> void:
	var avant := Time.get_ticks_usec()
	app._navigate("Recrutement", false)
	print("MESURE ouverture du Recrutement ", (Time.get_ticks_usec() - avant) / 1000.0, " ms")
	await wait_engine()
	await attendre_lecture()
	for onglet: String in ["MarketTabBase", "MarketTabPlan", "MarketTabXV", "MarketTabRecherches", "MarketFollowed", "MarketTabEnCours", "MarketTabPrets"]:
		check(node(onglet) != null, "Onglet · " + onglet)
	await click_id("MarketTabPlan")
	check(node("PlanEffectifTerrain") != null and node("PlanEffectifListe") != null, "Terrain et liste du poste")
	var places := {}
	for n in range(1, 16):
		check(node("PlanPoste_%d" % n) != null, "Maillot %d sur le terrain" % n)
		var nom := node("PlanNomPoste_%d" % n)
		if nom == null: continue
		var id := str(nom.get_meta("joueur"))
		check(not places.has(id), "Un joueur n'est placé qu'une fois (%s aux maillots %s et %d)" % [id, str(places.get(id)), n])
		places[id] = n
	check(places.size() == 15, "Quinze joueurs placés (%d)" % places.size())
	await click_id("PlanPoste_1")
	var titre := node("PlanEffectifPoste") as Label
	check(titre != null and titre.text == "PILIER GAUCHE", "Un clic choisit le poste")
	var ordre := Plan.ordre(Plan.projection(app.model, 0), 0)
	check(nodes("PlanRang_*").size() == ordre.liste.size(), "Liste du poste : %d lignes pour %d joueurs" % [nodes("PlanRang_*").size(), ordre.liste.size()])
	var premier := node("PlanRang_0")
	check(premier != null and str(premier.get_meta("joueur")) == str(ordre.liste[0].e.p.id), "Même ordre que le Planificateur")
	await click_id("PlanPoste_12")
	lisible("Plan d’effectif")
	await capture("2-plan-effectif")
	await click_id("PlanEffectifSaison1")
	check(int(app.management_ui.market.get("plan_saison", 0)) == 1 and node("PlanEffectifTerrain") != null, "Saison prochaine en un clic")
	lisible("Plan d’effectif, saison prochaine")
	await click_id("PlanEffectifSaison0")
	await click_id("PlanRang_0")
	check(node("PlanEffectifTerrain") == null, "Un clic sur un joueur ouvre sa fiche")
	app._navigate("Recrutement", false)
	await wait_engine()
	await click_id("MarketTabPlan")
	await click_id("PlanEffectifChercher")
	await verifier_recherche()
	await touche(KEY_ESCAPE)

func verifier_recherche() -> void:
	check(node("RechercheFenetre") != null and node("RechercheFenetre").is_visible_in_tree(), "Recherche ouverte en un clic")
	var poste := node("NouvellePoste_12")
	check(poste != null and bool(poste.get_meta("choisi")), "Poste prérempli : centre")
	check(node("RechercheDepuis") != null, "La recherche dit d'où elle vient")
