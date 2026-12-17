extends "helpers/recrutement_fm.gd"
## Recrutement : les accès d'avant (offres reçues, marché entre clubs, mission, relève, fins de contrat, comparateur, vue
## détaillée) sont à un clic depuis la Base ; l'ancien tableau garde la rangée d'onglets « façon FM » à côté de son titre.
func marque() -> String: return "RECRUTEMENT_ANCIEN"

func vers_la_base() -> void:
	app.management_ui.market.immersive_tab = 6
	app.management_ui.market.navigation_id = ""
	app._navigate("Recrutement", false)
	await wait_engine()
	await attendre_lecture()

func scenario() -> void:
	await vers_la_base()
	for id: String in ["BaseOffres", "BaseMarcheClubs", "BaseMission", "BaseReleve", "BaseComparer", "BaseVueDetaillee"]:
		var b := node(id)
		check(b != null and b.is_visible_in_tree(), "Accès à un clic depuis la Base · " + id)
	sans_chevauchement(["BaseOffres", "BaseMarcheClubs", "BaseMission", "BaseReleve", "BaseFins", "BaseComparer", "BaseVueDetaillee"], "Accès de la Base")
	await capture("5-base-acces")
	await click_id("BaseOffres")
	check(node("BasePage") == null, "Offres reçues : la liste s'ouvre")
	await vers_la_base()
	await click_id("BaseMarcheClubs")
	check(node("BasePage") == null, "Marché entre clubs : l'écran s'ouvre")
	await vers_la_base()
	await click_id("BaseMission")
	check(node("RechercheFenetre") != null, "Mission : la fenêtre de création s'ouvre sur les Recherches")
	await vers_la_base()
	await click_id("BaseComparer")
	check(app.route == "Comparateur", "Comparer : le comparateur s'ouvre (%s)" % app.route)
	await vers_la_base()
	if node("BaseFins") != null:
		await click_id("BaseFins")
		check(app.route == "Effectif", "Fins de contrat : l'Effectif trié par échéance (%s)" % app.route)
		await vers_la_base()
	await click_id("BaseReleve")
	check(node("BasePage") == null and node("CarnetMarket") != null, "Relève : l'ancien tableau sur la source Relève")
	await vers_la_base()
	await click_id("BaseVueDetaillee")
	await settle(12)
	for onglet: String in ["MarketTabBase", "MarketTabPlan", "MarketTabXV", "MarketTabRecherches"]:
		var b := node(onglet)
		check(b != null and b.is_visible_in_tree(), "Onglet sur l'ancien écran · " + onglet)
	sans_chevauchement(["MarketTabBase", "MarketTabPlan", "MarketTabXV", "MarketTabRecherches"], "Onglets de l'ancien écran")
	# Jamais observé : « — » au Niveau et au Potentiel, plus de « ? » (décision de Léo, 17/12/2026).
	var points := page().find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.is_visible_in_tree() and l.text == "?")
	var tirets := page().find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.is_visible_in_tree() and l.text == "—")
	check(points.is_empty() and tirets.size() >= 4, "Ancien écran : « — » et aucun « ? » (%d « ? », %d « — »)" % [points.size(), tirets.size()])
	await capture("5-ancien-ecran")
	await click_id("MarketTabPlan")
	check(node("PlanEffectifTerrain") != null, "Plan d'effectif depuis l'ancien écran")
