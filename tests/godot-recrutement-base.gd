extends "helpers/recrutement_fm.gd"
## Recrutement › Base des joueurs : tous les joueurs affichés par paquets, recherche libre, panneau « Filtres », puces,
## aucune note pour les jamais observés (rangés en fin au tri), note estimée une fois observé, « Au recruteur » qui préremplit la recherche, clic = fiche.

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

## Haut et bas de chaque ligne construite, dans la fenêtre de la liste : aucun trou, jusqu'au pied.
func liste_pleine(geste: String) -> void:
	await settle(3)
	var cadre := node("BaseDefile").get_global_rect()
	var bords: Array = nodes("BaseRang_*").map(func(c: Control): return c.get_global_rect()).filter(func(r: Rect2): return r.end.y > cadre.position.y and r.position.y < cadre.end.y)
	bords.sort_custom(func(a: Rect2, b: Rect2): return a.position.y < b.position.y)
	var y := cadre.position.y
	for r: Rect2 in bords:
		if r.position.y > y + 2.0: break
		y = maxf(y, r.end.y)
	check(y >= cadre.end.y - 2.0, "Liste pleine · %d×%d · %s : lignes jusqu'à %d sur %d" % [root.size.x, root.size.y, geste, int(y - cadre.position.y), int(cadre.size.y)])

func molette(crans: int) -> void:
	var centre := node("BaseDefile").get_global_rect().get_center()
	for cran in crans:
		for appui: bool in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_WHEEL_DOWN
			e.pressed = appui
			e.position = centre
			e.global_position = centre
			Input.parse_input_event(e)

## Aucun grand saut ne laisse un bas de liste vide : barre tirée, piste cliquée (une page), fin, retour en arrière,
## molette rapide, retour sur l'écran à la même place.
func grands_sauts() -> void:
	var taille_avant: Vector2i = root.size
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.size = taille
		await settle()
		app.management_ui.market.base_scroll = 0
		app._navigate("Recrutement", false)
		await wait_engine()
		await attendre_lecture()
		var barre := (node("BaseDefile") as ScrollContainer).get_v_scroll_bar()
		await liste_pleine("ouverture")
		barre.value = 1500
		await liste_pleine("saut de 1500")
		barre.value += barre.page * 3.0
		await liste_pleine("trois pages d'un coup")
		barre.value = barre.max_value * 0.5
		await liste_pleine("barre tirée au milieu")
		barre.value = barre.max_value
		await liste_pleine("fin de liste")
		check(nodes("BaseRang_*").size() < 600, "Un saut à la fin ne construit pas toute la liste (%d lignes)" % nodes("BaseRang_*").size())
		barre.value = barre.max_value * 0.25
		await liste_pleine("retour en arrière")
		molette(60)
		await liste_pleine("molette rapide")
		var rangs: Array = nodes("BaseRang_*").map(func(c: Control): return int(str(c.name).trim_prefix("BaseRang_")))
		var ordonnes := rangs.duplicate()
		ordonnes.sort()
		check(rangs == ordonnes, "Clavier : les lignes se suivent dans l'ordre de la liste")
		var place := int(barre.value)
		app._navigate("Recrutement", false)
		await wait_engine()
		await attendre_lecture()
		check(absi((node("BaseDefile") as ScrollContainer).scroll_vertical - place) <= 2, "Retour sur l'écran : même place dans la liste")
		await liste_pleine("retour sur l'écran")
	app.management_ui.market.base_scroll = 0
	root.size = taille_avant
	await settle()
	app._navigate("Recrutement", false)
	await wait_engine()
	await attendre_lecture()

## Carte « Budgets » : chaque libellé et chaque montant entiers, 12 px au moins, sans se toucher, dans leur ligne et leur carte,
## avec les montants de la carrière puis avec une masse salariale très longue.
func budgets_entiers() -> void:
	var taille_avant: Vector2i = root.size
	var saison: Dictionary = app.model.clubLife.jauges.seasons[0]
	var vrais := [saison.wageBill, saison.cap]
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.size = taille
		await settle()
		for montants: Array in [vrais, [112400000, 115000000]]:
			var cas := "%d×%d · %s" % [taille.x, taille.y, "montant long" if montants != vrais else "montant de la carrière"]
			saison = app.model.clubLife.jauges.seasons[0]
			saison.wageBill = montants[0]
			saison.cap = montants[1]
			app._render(false)
			await settle()
			var carte := node("BaseBudgets")
			check(carte != null and node("BaseMassePlafond") != null, "Carte Budgets avec la masse salariale · " + cas)
			if carte == null or node("BaseMassePlafond") == null: continue
			var bas_precedent := carte.get_global_rect().position.y
			for id: String in ["BaseTresorerie", "BaseSalairesLibres", "BaseMassePlafond"]:
				var ligne := node(id)
				if ligne == null: continue
				var cadre := ligne.get_global_rect()
				check(cadre.position.y >= bas_precedent - 1.0 and carte.get_global_rect().grow(1).encloses(cadre), "%s : ligne à sa place dans la carte · %s" % [id, cas])
				bas_precedent = cadre.end.y
				var zones: Array[Rect2] = []
				for l: Label in [ligne.get_meta("mot"), ligne.get_meta("valeur")]:
					var corps := l.get_theme_font_size("font_size")
					var voulu := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, corps)
					check(voulu.x <= l.size.x + .5 and voulu.y <= l.size.y + .5, "« %s » entier (%d×%d pour %d×%d) · %s" % [l.text, voulu.x, voulu.y, l.size.x, l.size.y, cas])
					check(corps * l.get_global_transform_with_canvas().get_scale().y >= 11.99, "« %s » : 12 px au moins · %s" % [l.text, cas])
					check(cadre.grow(1).encloses(l.get_global_rect()), "« %s » dans sa ligne · %s" % [l.text, cas])
					zones.append(l.get_global_rect())
				check(not zones[0].intersects(zones[1]), "%s : libellé et montant ne se touchent pas · %s" % [id, cas])
			check(node("BaseCartes").get_global_rect().end.y <= node("BasePage").get_global_rect().end.y + 1.0, "Colonne de gauche dans la page · " + cas)
			if taille == resolution: await capture("0-budgets-%s" % ("long" if montants != vrais else "carriere"))
	saison = app.model.clubLife.jauges.seasons[0]
	saison.wageBill = vrais[0]
	saison.cap = vrais[1]
	root.size = taille_avant
	app._render(false)
	await settle()

func scenario() -> void:
	app._navigate("Recrutement", false)
	await wait_engine()
	await attendre_lecture()
	check(vue() != null, "La Base des joueurs est l'onglet par défaut")
	if vue() == null: return
	await budgets_entiers()
	var attendu: int = app.model.squad.size() + app.model.market.size() + app.model.clubLife.interclubMarket.candidates.size()
	check(trouves().size() == attendu and attendu > 1000, "Tous les joueurs : %d sur %d" % [trouves().size(), attendu])
	var lignes := nodes("BaseRang_*").size()
	check(lignes > 0 and lignes <= 60, "Affichage par paquets : %d lignes construites" % lignes)
	# Décision de Léo (17/12/2026, comme FM) : jamais observé = aucune note ; observé = l'estimation du staff.
	var jamais := trouves().filter(func(e: Dictionary): return not e.notre and not e.observe)
	check(jamais.size() > 1000 and jamais.all(func(e: Dictionary): return int(e.niveau) == -1 and int(e.pot) == -1), "Jamais observés : ni note ni potentiel (%d)" % jamais.size())
	check(nodes("BaseEstime").is_empty(), "Plus de note « estimé »")
	var vise: Dictionary = jamais[jamais.size() / 2]
	var scouting: Dictionary = vise.p.get("scouting", {})
	check(app._command("observe_player", {"playerId": vise.id, "confirmed": true, "context": scouting.get("context", {})}), "Observation envoyée · " + str(vise.nom))
	await wait_engine()
	var jours := 0
	var vu := {}
	while jours < 21:
		app._command("advance_day", {"fromDate": str(app.model.meta.calendarToday)})
		await wait_engine()
		jours += 1
		app._navigate("Recrutement", false)
		await wait_engine()
		await attendre_lecture()
		for e: Dictionary in trouves():
			if e.id == vise.id: vu = e
		if bool(vu.get("observe", false)): break
	check(bool(vu.get("observe", false)) and int(vu.get("niveau", -1)) >= 0, "Observé après %d jours : note estimée" % jours)
	# Tri par note, dans les deux sens : les jamais observés restent en fin, entre eux par nom (l'ordre ne trahit rien).
	for sens in 2:
		var tries := trouves()
		var premier_sans := tries.find_custom(func(e: Dictionary): return int(e.niveau) < 0)
		var fin := tries.slice(premier_sans)
		check(premier_sans > 0 and fin.all(func(e: Dictionary): return int(e.niveau) < 0), "Tri %s : les sans note en fin" % ("décroissant" if sens == 0 else "croissant"))
		var noms_ok := true
		for k in range(1, mini(fin.size(), 400)):
			if str(fin[k - 1].cle) > str(fin[k].cle): noms_ok = false
		check(noms_ok, "Sans note : par nom, jamais par la vraie note")
		await click_id("BaseTri_niveau")
	await saisir(str(vu.get("club", "")))
	check(nodes("BaseSansNote").size() > 0 and nodes("BaseNiveau").size() > 0, "Club du joueur observé : sa note, et « — » pour les autres")
	lisible("Base des joueurs")
	await capture("1-base-joueurs")
	await saisir("")
	# Des jours ont passé (observation) : le marché a pu bouger.
	attendu = app.model.squad.size() + app.model.market.size() + app.model.clubLife.interclubMarket.candidates.size()
	var defile := node("BaseDefile") as ScrollContainer
	defile.scroll_vertical = 100000
	await settle()
	check(nodes("BaseRang_*").size() > lignes, "Le paquet suivant arrive en bas de liste")
	defile.scroll_vertical = 0
	await settle()
	await grands_sauts()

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
	await click_id("BaseFiltreNiveau_7")
	# C au moins (B au moins avant le 17/12 : sans les estimations des jamais observés, la liste des ailiers était vide).
	check(not trouves().is_empty() and trouves().all(func(e: Dictionary): return int(e.niveau) >= 7), "Niveau : C au moins, jamais observés exclus")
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
