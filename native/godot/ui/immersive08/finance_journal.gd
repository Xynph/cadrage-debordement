extends RefCounted
## Finances : catégories, pagination et journal des mouvements (Transferts) ; la Trésorerie est dans finance_tresorerie.gd.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const U = preload("res://ui/immersive08/club_ui.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const F = preload("res://ui/immersive08/finance_canvas.gd")
const Brique = preload("res://ui/immersive08/finance_briques.gd")

# Titre affiché d'une écriture : le journal garde le texte écrit à l'époque (rejeu à l'identique) ; seul l'affichage change.
# Le dernier segment est reconnu par son empreinte, pour que le texte d'origine n'apparaisse pas dans le dépôt.
const TITRES_AFFICHES := {"db552b79d3017a1d7387acc219eda99620765189dd1be187ff7bef9085703c3f": "Aides de la Ligue et de la région à la formation"}

static func titre_affiche(title: String) -> String:
	var parts := title.split(" · ")
	var dernier := parts.size() - 1
	if dernier >= 0 and TITRES_AFFICHES.has(parts[dernier].sha256_text()):
		parts[dernier] = TITRES_AFFICHES[parts[dernier].sha256_text()]
		return " · ".join(parts)
	return title

static func _category(title: String) -> Array:
	var key := title.to_lower()
	if key.begins_with("vente :") or key.begins_with("signature :") or key.begins_with("prolongation") or key.begins_with("signature agent"):
		return ["Contrat","people",C.BLUE]
	if key.contains("salaires"): return ["Salaires","people",C.ALERT]
	if key.ends_with("investissements : staff"): return ["Staff","people",C.AMBER]
	# Primes et frais payés sur les recettes de guichet imprévues (club-budget.cjs, fraisDeMatch) : une charge, pas une prime reçue.
	if key.contains("frais de match"): return ["Matchs","home",C.AMBER]
	if key.contains("billetterie"): return ["Billetterie","home",C.MINT]
	if key.contains("partenaire") or key.contains("sponsor"): return ["Partenaire","shield",C.MINT]
	if key.contains("installations"): return ["Installations","settings",C.AMBER]
	if key.contains("formation"): return ["Formation","school",C.AMBER]
	if key.contains("prime"): return ["Prime","star",C.MINT]
	return ["Autre","money",C.GOLD]

## Écran qui explique une catégorie de mouvement : contrats, installations, salaires, sinon le budget.
static func _destination_categorie(app: Control, categorie: String) -> Array:
	match categorie:
		"Contrat": return ["Salaires et contrats", func(): F._open_wages(app, false)]
		"Salaires", "Staff": return ["Salaires", func(): F._open_wages(app, false)]
		"Installations": return ["Infrastructures", func(): F._strategy(app)]
		"Billetterie", "Partenaire", "Matchs", "Prime": return ["Budget", func(): F._ouvrir_onglet(app, "budget")]
	return ["Budget", func(): F._ouvrir_onglet(app, "budget")]

static func _pagination(app: Control, card: Panel, total: int, limit: int, key: String, largeur: float) -> int:
	var state_key := F.PAGE_KEY_PREFIX + key
	var page_count := maxi(1,ceili(float(total)/limit))
	var page := clampi(int(app.management_ui.get(state_key,0)),0,page_count-1)
	var previous_id := "FinancePrev_" + key
	var next_id := "FinanceNext_" + key
	# Largeurs prévues pour le plancher de 12 px (1280 × 720) : « Préc. » ne chevauche plus le compteur.
	var previous := Brique._bouton(card, Rect2(largeur - 410, 10, 130, 36), "Préc.", func(): _page(app, state_key, page-1, previous_id, next_id), "lien", "", previous_id)
	var next := Brique._bouton(card, Rect2(largeur - 150, 10, 130, 36), "Suiv.", func(): _page(app, state_key, page+1, next_id, previous_id), "lien", "", next_id)
	previous.disabled = page == 0
	next.disabled = page + 1 >= page_count
	Brique._texte(card, largeur - 215, 36, "%d / %d" % [page+1,page_count], 17, Charte.IVOIRE_2, 130, HORIZONTAL_ALIGNMENT_CENTER)
	return page*limit

static func _page(app: Control, key: String, page: int, focus_id: String, alternate_id: String) -> void:
	app.management_ui[key] = page
	app._render()
	U.focus(app, focus_id, alternate_id)

## Journal des mouvements : chaque ligne ouvre l'écran de sa catégorie ; le mouvement visé depuis la courbe est surligné.
static func _ledger(card: Panel, app: Control, ledger: Array, limit: int, key: String, largeur: float) -> void:
	var first := _pagination(app, card, ledger.size(), limit, key, largeur)
	var droite_sorties := largeur - 30.0
	var droite_entrees := largeur - 250.0
	var chip_x := largeur - (600.0 if largeur < 1700.0 else 900.0)
	Brique._bloc(card, Rect2(10, 60, largeur - 20, 36), Charte.PANNEAU_2)
	Brique._etiquette(card, 24, 84, "N°", 60)
	# Compétition et journée dites une seule fois : en-tête pour la 1re ligne de la page, puis à chaque changement de journée.
	var groupe_entete := ""
	if not ledger.is_empty() and first < ledger.size():
		var parts_tete := str(ledger[first].get("title","")).split(" · ")
		if parts_tete.size() >= 3 and parts_tete[1].begins_with("Journée"): groupe_entete = parts_tete[0] + " · " + parts_tete[1]
	Brique._etiquette(card, 113, 84, "Mouvement" if groupe_entete.is_empty() else "Mouvement · " + groupe_entete, 440)
	var groupe_courant := groupe_entete
	Brique._etiquette(card, chip_x, 84, "Catégorie", 200)
	Brique._etiquette(card, droite_entrees, 84, "Entrées", 160, HORIZONTAL_ALIGNMENT_RIGHT)
	Brique._etiquette(card, droite_sorties, 84, "Sorties", 160, HORIZONTAL_ALIGNMENT_RIGHT)
	if ledger.is_empty():
		Brique._titre(card, 23, 160, "Aucune opération enregistrée", 30, Charte.IVOIRE, largeur - 46)
	var selected_index := F.ledger_index(app,app.management_ui.get(F.LEDGER_SELECTION_KEY,"")) if key == "cash" else -1
	for i in mini(limit,ledger.size()-first):
		var entry: Dictionary = ledger[first+i]
		var title := str(entry.get("title","Opération"))
		var category := _category(title)
		title = titre_affiche(title)
		var amount := float(entry.get("amount",0))
		var y := 100.0 + i * 33.0
		var selected := selected_index == first+i
		if selected: Brique._bloc(card, Rect2(12, y, largeur - 24, 32), Charte.PANNEAU_3, Charte.IVOIRE).name = "FinanceLedgerSelection"
		var destination := _destination_categorie(app, str(category[0]))
		Brique._zone(card, Rect2(12, y, largeur - 24, 32), destination[1], "FinanceLedgerRow_%d" % (first+i), "Ouvrir · %s : %s" % [destination[0], title], true)
		Brique._texte(card, 24, y + 22, "%02d" % (first+i+1), 17, Charte.IVOIRE_2, 60).mouse_filter = Control.MOUSE_FILTER_IGNORE
		var libelle := title
		var parts := title.split(" · ")
		if parts.size() >= 3 and parts[1].begins_with("Journée"):
			var groupe := parts[0] + " · " + parts[1]
			libelle = " · ".join(parts.slice(2))
			if groupe != groupe_courant:
				libelle = groupe + " · " + libelle
				groupe_courant = groupe
		var title_label := Brique._texte(card, 113, y + 22, libelle, 19, Charte.IVOIRE, chip_x - 130)
		title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if selected:
			title_label.name = "FinanceLedgerTarget"
			title_label.focus_mode = Control.FOCUS_ALL
			title_label.set_meta("ledger_index",selected_index)
			title_label.set_meta("ledger_entry",entry.duplicate(true))
			title_label.accessibility_name = "Mouvement n° %d · %s · %s" % [selected_index+1,title,G.euros(amount)]
		U.icon(card, category[1], Vector2(chip_x, y + 5), Charte.IVOIRE_2, 21)
		Brique._texte(card, chip_x + 30, y + 22, category[0], 17, Charte.IVOIRE_2, 170).mouse_filter = Control.MOUSE_FILTER_IGNORE
		Brique._texte(card, droite_entrees, y + 22, "+"+G.euros(amount) if amount > 0 else G.euros(amount) if amount == 0 else "—", 18, Charte.GAIN if amount > 0 else Charte.IVOIRE_3, 190, HORIZONTAL_ALIGNMENT_RIGHT).mouse_filter = Control.MOUSE_FILTER_IGNORE
		Brique._texte(card, droite_sorties, y + 22, "−"+G.euros(absf(amount)) if amount < 0 else "—", 18, Charte.PERTE if amount < 0 else Charte.IVOIRE_3, 190, HORIZONTAL_ALIGNMENT_RIGHT).mouse_filter = Control.MOUSE_FILTER_IGNORE

## Onglet Trésorerie (maquette « courbe de la saison »).
static func _cash(app: Control, canvas: Control, zone: Rect2, ledger: Array, v: Dictionary) -> void:
	load("res://ui/immersive08/finance_tresorerie.gd").construire(app, canvas, zone, ledger, v)
