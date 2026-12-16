extends "helpers/recrutement_fm.gd"
## Recrutement › Base des joueurs : tous les joueurs affichés par paquets, recherche libre, panneau « Filtres », puces,
## note « estimé » pour les non observés, « Au recruteur » qui préremplit la recherche, clic = fiche.

func marque() -> String: return "RECRUTEMENT_BASE"

func vue() -> Control:
	return node("BasePage")

func trouves() -> Array:
	return vue().trouves

func saisir(texte: String) -> void:
	var champ := node("BaseRecherche") as LineEdit
	champ.text = texte
	champ.text_changed.emit(texte)
	await settle()

func attendre_lecture() -> void:
	for tour in 40:
		await settle(4)
		if not app.waiting and app.model.get("baseJoueurs") is Dictionary: break
	await wait_engine()

func scenario() -> void:
	app._navigate("Recrutement", false)
	await wait_engine()
	await attendre_lecture()
	check(vue() != null, "La Base des joueurs est l'onglet par défaut")
	if vue() == null: return
	var attendu: int = app.model.squad.size() + app.model.market.size() + app.model.clubLife.interclubMarket.candidates.size()
	check(trouves().size() == attendu and attendu > 1000, "Tous les joueurs : %d sur %d" % [trouves().size(), attendu])
	var lignes := nodes("BaseRang_*").size()
	check(lignes > 0 and lignes <= 60, "Affichage par paquets : %d lignes construites" % lignes)
	check(nodes("BaseEstime").size() > 0, "Les non observés ont une note « estimé »")
	lisible("Base des joueurs")
	await capture("1-base-joueurs")
	var defile := node("BaseDefile") as ScrollContainer
	defile.scroll_vertical = 100000
	await settle()
	check(nodes("BaseRang_*").size() > lignes, "Le paquet suivant arrive en bas de liste")
	defile.scroll_vertical = 0
	await settle()

	var cible: Dictionary = trouves()[5]
	var avant := Time.get_ticks_usec()
	await saisir(str(cible.nom))
	print("MESURE filtrage par le nom ", (Time.get_ticks_usec() - avant) / 1000.0, " ms")
	check(trouves().size() >= 1 and trouves().size() < 20 and str(trouves()[0].nom) == str(cible.nom), "La recherche par nom trouve le joueur")
	await saisir("")
	check(trouves().size() == attendu, "Recherche effacée : tout revient")

	await click_id("BaseFiltres")
	check(node("BaseFiltresPanneau") != null, "Le panneau des filtres s'ouvre")
	for id: String in ["BaseFiltrePoste_8", "BaseFiltreAge", "BaseFiltreNiveau_10", "BaseFiltrePot_10", "BaseFiltreSalaire", "BaseFiltrePrix", "BaseFiltreFin_libre",
			"BaseFiltreChampionnat", "BaseFiltreNation", "BaseFiltre_suivis", "BaseFiltre_observes", "BaseFiltre_apte", "BaseFiltre_jiff", "BaseEffacer", "BaseAuRecruteur", "BaseVoir"]:
		check(node(id) != null, "Filtre présent · " + id)
	await click_id("BaseFiltrePoste_8")
	check(trouves().size() < attendu and trouves().all(func(e: Dictionary): return e.pos == "Ailier"), "Poste : seuls les ailiers")
	await click_id("BaseFiltreNiveau_10")
	check(trouves().all(func(e: Dictionary): return int(e.niveau) >= 10), "Niveau : B au moins")
	check((node("BaseFiltres") as Button).text.ends_with("2"), "Le bouton compte les filtres actifs")
	lisible("Base des joueurs, filtres")
	await capture("1-base-joueurs-filtres")
	await click_id("BaseVoir")
	check(node("BaseFiltresPanneau") == null, "« Voir n joueurs » ferme le panneau")
	var n := trouves().size()
	await click_id("BasePuce_1")
	check(trouves().size() > n, "Retirer une puce élargit la liste")
	await click_id("BasePuce_0")
	check(trouves().size() == attendu, "Plus de puce : tous les joueurs")

	await click_id("BaseFiltres")
	await click_id("BaseFiltrePoste_8")
	await click_id("BaseAuRecruteur")
	check(node("RechercheFenetre") != null, "« Au recruteur » ouvre la nouvelle recherche")
	var poste := node("NouvellePoste_11")
	check(poste != null and bool(poste.get_meta("choisi")), "Poste prérempli : ailier")
	await touche(KEY_ESCAPE)
	await wait_engine()
	await click_id("MarketTabBase")
	await attendre_lecture()
	await click_id("BaseEffacer") if node("BaseEffacer") != null else await settle()
	var premier := nodes("BaseJoueur_*")
	check(not premier.is_empty(), "Des lignes cliquables")
	if not premier.is_empty():
		await click((premier[0] as Control).get_global_rect().get_center())
		await wait_engine()
		check(node("BasePage") == null, "Un clic sur un joueur ouvre sa fiche")
