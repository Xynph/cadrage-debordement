extends "res://ui/immersive08/squad_lignes.gd"
## Écran Effectif : colonnes, en-têtes triables, tri, remplissage des lignes par groupe et tuiles des totaux (découpe de squad_canvas.gd, sans changement).

# ---------------------------------------------------------------- tableau

## Début des colonnes qui suivent JOUEUR et INFO.
const LF = preload("res://ui/libelles_finance.gd")
const SUITE := 640.0

## Colonnes de la vue : {k : genre de cellule, t : titre, s : clé de tri, x, w : position et largeur (unités), a : alignement}.
func _colonnes(vue: int, etroit: bool, surveillance: bool) -> Array:
	var gauche := HORIZONTAL_ALIGNMENT_LEFT
	var centre := HORIZONTAL_ALIGNMENT_CENTER
	var droite := HORIZONTAL_ALIGNMENT_RIGHT
	var num := {"k": "num", "t": "N°", "s": "Numéro", "x": 14.0, "w": 90.0, "a": gauche}
	var joueur := {"k": "joueur", "t": "JOUEUR", "s": "Nom", "x": 176.0 + ETOILE_NOM, "w": (360.0 if not etroit else 440.0) - ETOILE_NOM, "a": gauche}
	var motif := {"k": "motif", "t": "MOTIF DE SURVEILLANCE", "s": "Motif", "x": 1560.0, "w": 330.0, "a": gauche}
	var colonnes: Array = []
	match vue:
		1:
			if etroit:
				colonnes = [num, joueur, {"k": "cond", "t": "CONDITION", "s": "Condition", "x": 700.0, "w": 330.0, "a": gauche}, {"k": "fat", "t": "FAT.", "s": "Fatigue", "x": 1080.0, "w": 120.0, "a": droite}, {"k": "moy", "t": "MOY.", "s": "Moyenne", "x": 1260.0, "w": 130.0, "a": centre}, {"k": "statut", "t": "STATUT", "s": "Statut", "x": 1500.0, "w": 730.0, "a": gauche}]
			else:
				colonnes = [num, joueur, {"k": "poste", "t": "POSTE", "s": "Poste", "x": 560.0, "w": 200.0, "a": gauche}, {"k": "autres", "t": "AUTRES", "s": "Autres postes", "x": 775.0, "w": 140.0, "a": gauche}, {"k": "cond", "t": "CONDITION", "s": "Condition", "x": 930.0, "w": 260.0, "a": gauche}, {"k": "fat", "t": "FAT.", "s": "Fatigue", "x": 1200.0, "w": 90.0, "a": droite}, {"k": "min", "t": "MIN.", "s": "Minutes", "x": 1310.0, "w": 110.0, "a": droite}, {"k": "moy", "t": "MOY.", "s": "Moyenne", "x": 1470.0, "w": 110.0, "a": centre}, {"k": "forme", "t": "FORME", "s": "Forme", "x": 1620.0, "w": 260.0, "a": gauche}, {"k": "statut", "t": "STATUT", "s": "Statut", "x": 1890.0, "w": 280.0, "a": gauche}]
		3:
			if etroit:
				colonnes = [num, joueur, {"k": "age", "t": "ÂGE", "s": "Âge", "x": 700.0, "w": 90.0, "a": droite}, {"k": "niveau", "t": "NIV.", "s": "Niveau", "x": 910.0, "w": 150.0, "a": centre}, {"k": "pot", "t": "POT.", "s": "Potentiel", "x": 1110.0, "w": 150.0, "a": centre}, {"k": "min", "t": "MIN.", "s": "Minutes", "x": 1300.0, "w": 120.0, "a": droite}, {"k": "evolution", "t": "ÉVOLUTION", "s": "Évolution", "x": 1490.0, "w": 260.0, "a": gauche}]
			else:
				colonnes = [num, joueur, {"k": "poste", "t": "POSTE", "s": "Poste", "x": 560.0, "w": 200.0, "a": gauche}, {"k": "autres", "t": "AUTRES", "s": "Autres postes", "x": 775.0, "w": 140.0, "a": gauche}, {"k": "age", "t": "ÂGE", "s": "Âge", "x": 930.0, "w": 70.0, "a": droite}, {"k": "niveau", "t": "NIV.", "s": "Niveau", "x": 1130.0, "w": 150.0, "a": centre}, {"k": "pot", "t": "POT.", "s": "Potentiel", "x": 1300.0, "w": 110.0, "a": centre}, {"k": "min", "t": "MIN.", "s": "Minutes", "x": 1420.0, "w": 100.0, "a": droite}, {"k": "moy", "t": "MOY.", "s": "Moyenne", "x": 1540.0, "w": 100.0, "a": centre}, {"k": "forme", "t": "FORME", "s": "Forme", "x": 1670.0, "w": 240.0, "a": gauche}, {"k": "evolution", "t": "ÉVOLUTION", "s": "Évolution", "x": 1930.0, "w": 260.0, "a": gauche}]
		_:
			if etroit:
				colonnes = [num, joueur, {"k": "poste", "t": "POSTE", "s": "Poste", "x": 600.0, "w": 235.0, "a": gauche}, {"k": "autres", "t": "AUTRES", "s": "Autres postes", "x": 850.0, "w": 160.0, "a": gauche}, {"k": "niveau", "t": "NIV.", "s": "Niveau", "x": 1130.0, "w": 80.0, "a": centre}, {"k": "cond", "t": "CONDITION", "s": "Condition", "x": 1240.0, "w": 260.0, "a": gauche}, {"k": "contrat", "t": "FIN DE CONTRAT", "s": "Échéance", "x": 1530.0, "w": 310.0, "a": gauche}, {"k": "statut", "t": "STATUT", "s": "Statut", "x": 1860.0, "w": 370.0, "a": gauche}]
			else:
				# Forme récente dans la vue d'ensemble (choix de Léo du 21/11/2026).
				colonnes = [num, joueur, {"k": "poste", "t": "POSTE", "s": "Poste", "x": 560.0, "w": 200.0, "a": gauche}, {"k": "autres", "t": "AUTRES", "s": "Autres postes", "x": 775.0, "w": 140.0, "a": gauche}, {"k": "niveau", "t": "NIV.", "s": "Niveau", "x": 1022.0, "w": 70.0, "a": centre}, {"k": "pot", "t": "POT.", "s": "Potentiel", "x": 1105.0, "w": 80.0, "a": centre}, {"k": "cond", "t": "CONDITION", "s": "Condition", "x": 1195.0, "w": 165.0, "a": gauche}, {"k": "forme", "t": "FORME", "s": "Forme", "x": 1375.0, "w": 200.0, "a": gauche}, {"k": "age", "t": "ÂGE", "s": "Âge", "x": 1582.0, "w": 55.0, "a": droite}, {"k": "salaire", "t": "SAL. " + G.salary_period(true).to_upper(), "s": "Salaire", "x": 1645.0, "w": 150.0, "a": droite, "periode_en_tete": true}, {"k": "contrat", "t": "CONTRAT", "id": "FIN DE CONTRAT", "s": "Échéance", "x": 1820.0, "w": 160.0, "a": gauche}, {"k": "statut", "t": "STATUT", "s": "Statut", "x": 1992.0, "w": 235.0, "a": gauche}]
	if surveillance:
		var sans: Array = colonnes.filter(func(c: Dictionary): return c.k not in ["age", "contrat", "salaire", "forme", "min", "moy"])
		var index := 0
		for i in sans.size():
			if sans[i].k == "statut": index = i
		if etroit: motif = motif.merged({"x": 1500.0, "w": 330.0})
		sans.insert(index, motif)
		if etroit:
			for c: Dictionary in sans:
				if c.k == "statut": c.x = 1860.0; c.w = 310.0
		else:
			for c: Dictionary in sans:
				if c.k == "statut": c.x = 1890.0; c.w = 280.0
		colonnes = sans
	# Poste choisi sur le terrain XV : la colonne POSTE devient « CENTRE 12 » (note au poste + familiarité + poste du
	# joueur en petit) ; elle prend 110 unités à la colonne CONDITION quand elle la suit.
	if _poste > 0:
		for i in colonnes.size():
			if colonnes[i].k == "poste":
				var cond := -1
				for j in range(i + 1, colonnes.size()):
					if colonnes[j].k == "cond": cond = j; break
				var extra := 110.0 if cond > 0 else 0.0
				colonnes[i] = (colonnes[i] as Dictionary).merged({"k": "etoiles", "t": "%s %d" % [Etoiles.nom_poste(_poste).to_upper(), _poste], "s": "Note au poste", "w": float(colonnes[i].w) + extra}, true)
				if extra > 0.0:
					for j in range(i + 1, cond + 1):
						colonnes[j] = (colonnes[j] as Dictionary).merged({"x": float(colonnes[j].x) + extra}, true)
					colonnes[cond] = (colonnes[cond] as Dictionary).merged({"w": float(colonnes[cond].w) - extra}, true)
				break
	# Colonne INFO (santé lisible, maquette E1) : après le nom ; les colonnes suivantes se resserrent pour lui faire place.
	var serrer := (LARGEUR - SUITE) / (LARGEUR - 560.0)
	for i in colonnes.size():
		if float(colonnes[i].x) >= 540.0:
			colonnes[i] = (colonnes[i] as Dictionary).merged({"x": SUITE + (float(colonnes[i].x) - 560.0) * serrer, "w": float(colonnes[i].w) * serrer}, true)
	colonnes.insert(2, {"k": "info", "t": "INFO", "s": "Info", "x": SUITE - 90.0, "w": 76.0, "a": centre})
	return colonnes

# ---------------------------------------------------------------- vue composée (colonnes_vue.gd)

## Colonnes qu'on peut composer : clé → [nom de la tuile, en-tête, en-tête court, clé de tri, alignement, largeur,
## largeur minimale]. « joueur » (le nom) est toujours là ; sa largeur comprend le portrait et le drapeau (RETRAIT_NOM).
const CATALOGUE := {
	"num": ["Numéro", "N°", "N°", "Numéro", 0, 90.0, 70.0],
	"joueur": ["Nom", "JOUEUR", "JOUEUR", "Nom", 0, 440.0 + ETOILE_NOM, 360.0 + ETOILE_NOM],
	"info": ["Info", "INFO", "INFO", "Info", 1, 76.0, 56.0],
	"poste": ["Poste", "POSTE", "POSTE", "Poste", 0, 220.0, 140.0],
	"autres": ["Autres postes", "AUTRES POSTES", "AUTRES", "Autres postes", 0, 130.0, 76.0],
	"niveau": ["Niveau", "NIV.", "NIV.", "Niveau", 1, 80.0, 70.0],
	"evolution": ["Évolution", "ÉVOLUTION", "ÉVOL.", "Évolution", 0, 150.0, 110.0],
	"pot": ["Potentiel", "POT.", "POT.", "Potentiel", 1, 90.0, 60.0],
	"cond": ["Condition", "CONDITION", "COND.", "Condition", 0, 240.0, 150.0],
	"fat": ["Fatigue", "FAT.", "FAT.", "Fatigue", 2, 80.0, 60.0],
	"forme": ["Forme", "FORME", "FORME", "Forme", 0, 220.0, 130.0],
	"moy": ["Moyenne", "MOY.", "MOY.", "Moyenne", 1, 90.0, 70.0],
	"min": ["Minutes", "MIN.", "MIN.", "Minutes", 2, 90.0, 70.0],
	"age": ["Âge", "ÂGE", "ÂGE", "Âge", 2, 60.0, 44.0],
	"contrat": ["Fin de contrat", "FIN DE CONTRAT", "CONTRAT", "Échéance", 0, 190.0, 116.0],
	"salaire": ["Salaire", "SALAIRE", "SAL.", "Salaire", 2, 180.0, 150.0],
	"moral": ["Moral", "MORAL", "MORAL", "Moral", 0, 150.0, 70.0],
	"taille": ["Taille", "TAILLE", "TAILLE", "Taille", 2, 90.0, 80.0],
	"poids": ["Poids", "POIDS", "POIDS", "Poids", 2, 90.0, 80.0],
	"selections": ["Sélections", "SÉLECTIONS", "SÉL.", "Sélections", 2, 90.0, 60.0],
	"statut": ["Statut", "STATUT", "STATUT", "Statut", 0, 180.0, 130.0],
}
const ECART_COLONNES := 8.0
## Écart d'une vue composée qui n'est pas pleine : un salaire calé à droite ne colle pas au texte suivant.
const ECART_AISE := 16.0
## Du début de la colonne « joueur » à son nom : étoile de suivi (ETOILE_NOM), portrait et drapeau.
const RETRAIT_NOM := 80.0 + ETOILE_NOM

func _cle_vue() -> String:
	return "effectif_%d" % int(state.get("immersive_tab", 0))

## Bande des colonnes composées : le repère du comparateur garde le bout de la ligne.
func _bande_colonnes() -> Vector2:
	return Vector2(14.0, _lt - 90.0)

func _tailles_colonnes() -> Dictionary:
	var tailles := {}
	for cle: String in CATALOGUE: tailles[cle] = [CATALOGUE[cle][5], CATALOGUE[cle][6]]
	# Poste choisi sur le terrain XV : note au poste, familiarité et poste du joueur dans la même colonne.
	if _poste > 0: tailles.poste = [340.0, 290.0]
	tailles.motif = [330.0, 220.0]
	# Une valeur n'est jamais coupée : aux petites fenêtres le plancher de police élargit le texte, la colonne suit.
	var largeur := func(texte: String, corps_police: int) -> float:
		return ceilf(C.BODY.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(corps_police)).x / C.density) + 4.0
	var salaire := 0.0
	for joueur: Dictionary in app.model.get("squad", []):
		var montant: Variant = joueur.get("salary")
		if montant is float or montant is int: salaire = maxf(salaire, largeur.call(G.salary_amount(montant) + " " + G.salary_period(true), 18))
	var besoins := {"salaire": salaire, "taille": largeur.call("200 cm", 19), "poids": largeur.call("150 kg", 19), "statut": largeur.call("Hors groupe", 19)}
	for cle: String in besoins:
		tailles[cle] = [maxf(tailles[cle][0], besoins[cle]), maxf(tailles[cle][1], besoins[cle])]
	return tailles

## Vue composée de cet onglet, sinon les colonnes d'origine montrées (point de départ d'un premier changement).
func _ordre_vue() -> Array:
	var vue := ColonnesVue.lire(app, _cle_vue(), CATALOGUE.keys(), "joueur")
	if not vue.is_empty(): return vue
	for colonne: Dictionary in _colonnes(int(state.get("immersive_tab", 0)), _etroit(), false):
		var cle := "poste" if colonne.k == "etoiles" else str(colonne.k)
		if CATALOGUE.has(cle): vue.append(cle)
	return vue

func _colonnes_composees(vue: Array, surveillance: bool) -> Array:
	var cles := vue.duplicate()
	if surveillance:
		cles = cles.filter(func(c: String): return c not in ["age", "contrat", "forme", "min", "moy"])
		cles.insert(cles.find("statut") if "statut" in cles else cles.size(), "motif")
	var tailles := _tailles_colonnes()
	var bande := _bande_colonnes()
	cles = ColonnesVue.qui_tiennent(cles, tailles, bande.y - bande.x, ECART_COLONNES, "joueur")
	var ecart := ECART_AISE if ColonnesVue.largeur_mini(cles, tailles, ECART_AISE) <= bande.y - bande.x else ECART_COLONNES
	var places := ColonnesVue.disposer(cles, tailles, bande.x, bande.y, ecart)
	var sortie: Array = []
	for cle: String in cles:
		var x: float = places[cle][0]
		var w: float = places[cle][1]
		if cle == "motif":
			sortie.append({"k": "motif", "t": "MOTIF DE SURVEILLANCE" if w >= 300.0 else "MOTIF", "s": "Motif", "x": x, "w": w, "a": HORIZONTAL_ALIGNMENT_LEFT, "compose": true})
			continue
		var d: Array = CATALOGUE[cle]
		var titre: String = d[1] if _largeur(str(d[1]) + " ▼", 17, true, 700) <= w + 12.0 else str(d[2])
		var colonne := {"k": cle, "cle": cle, "t": titre, "s": d[3], "x": x, "w": w, "a": [HORIZONTAL_ALIGNMENT_LEFT, HORIZONTAL_ALIGNMENT_CENTER, HORIZONTAL_ALIGNMENT_RIGHT][d[4]], "compose": true}
		if cle == "joueur":
			colonne.x = x + RETRAIT_NOM
			colonne.w = w - RETRAIT_NOM
		if cle == "poste" and _poste > 0:
			colonne.k = "etoiles"
			colonne.t = "%s %d" % [Etoiles.nom_poste(_poste).to_upper(), _poste]
			colonne.s = "Note au poste"
		sortie.append(colonne)
	return sortie

func _deplacer_colonne(source: String, cible: String) -> void:
	ColonnesVue.enregistrer(app, _cle_vue(), ColonnesVue.deplacer(_ordre_vue(), source, cible))
	app._render(false)

func _basculer_colonne(cle: String) -> void:
	var ordre := _ordre_vue()
	if cle in ordre:
		ordre.erase(cle)
		if state.sort == CATALOGUE[cle][3]:
			state.sort = "Poste"
			state.descending = false
			app.roster_sort = "Poste"
	# Les autres postes arrivent juste à côté du poste (Léo, 10/12/2026), le reste avant le statut, qui ferme la ligne.
	elif cle == "autres" and "poste" in ordre: ordre.insert(ordre.find("poste") + 1, cle)
	else: ordre.insert(ordre.find("statut") if "statut" in ordre else ordre.size(), cle)
	ColonnesVue.enregistrer(app, _cle_vue(), ordre)
	_rouvrir_colonnes("ColonnesTuile_" + cle)

func _colonnes_d_origine() -> void:
	ColonnesVue.oublier(app, _cle_vue())
	_rouvrir_colonnes("ColonnesDefaut")

## L'écran est reconstruit avec la nouvelle vue, la fenêtre reste ouverte sur la tuile cliquée.
func _rouvrir_colonnes(focus: String) -> void:
	var application := app
	application._render(false)
	var page: Node = application.root_content.find_child("ImmersiveRosterTable", true, false)
	if page == null: return
	page.get_parent()._fenetre_colonnes()
	var cible := page.get_parent().find_child(focus, true, false) as Control
	if cible != null and cible.is_inside_tree(): cible.grab_focus()

func _fenetre_colonnes() -> void:
	var ordre := _ordre_vue()
	var tailles := _tailles_colonnes()
	var bande := _bande_colonnes()
	var entrees: Array = []
	for cle: String in CATALOGUE:
		var coche: bool = cle in ordre
		var plein: bool = not coche and ColonnesVue.largeur_mini(ordre + [cle], tailles, ECART_COLONNES) > bande.y - bande.x
		entrees.append({"cle": cle, "titre": CATALOGUE[cle][0], "coche": coche, "bloque": cle == "joueur" or plein})
	ColonnesVue.ouvrir(self, entrees, ColonnesVue.largeur_mini(ordre, tailles, ECART_COLONNES) / (bande.y - bande.x), _basculer_colonne, _colonnes_d_origine)

func _tableau() -> void:
	var table := Control.new()
	table.name = "ImmersiveRosterTable"
	table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(table)
	D.place(table, Rect2(_x0, Y_ENTETE + _dy, _lt, haut_page - Y_ENTETE - _dy))
	var vue := ColonnesVue.lire(app, _cle_vue(), CATALOGUE.keys(), "joueur")
	if vue.is_empty():
		_colonnes_actives = _colonnes(int(state.get("immersive_tab", 0)), _etroit(), state.family == U.WATCH_FILTER)
		if _lt < LARGEUR: _colonnes_actives = _resserrer(_colonnes_actives)
	else: _colonnes_actives = _colonnes_composees(vue, state.family == U.WATCH_FILTER)
	_air_du_niveau(_colonnes_actives)
	var entete := Control.new()
	entete.name = "RosterHeader"
	entete.mouse_filter = Control.MOUSE_FILTER_IGNORE
	table.add_child(entete)
	D.place(entete, Rect2(0, 0, _lt, 36))
	D.line(entete, Vector2(0, 35), Vector2(_lt, 35), Charte.FILET)
	var noms := {"Salaire": "RosterColumnSalary", "Potentiel": "RosterColumnPotential", "Poste": "RosterColumn_POSTE", "Autres postes": "RosterColumnSecondaryPositions", "Moyenne": "RosterColumnNote", "Forme": "RosterColumnForm", "Fatigue": "RosterColumnFatigue"}
	for colonne: Dictionary in _colonnes_actives:
		var cle := str(colonne.s)
		var x: float = colonne.x
		var largeur: float = colonne.w
		var cle_colonne := "poste" if colonne.k == "etoiles" else ("" if not CATALOGUE.has(colonne.k) else str(colonne.k))
		var titre_glisse := str(CATALOGUE[cle_colonne][0]) if not cle_colonne.is_empty() else ""
		# Toute la largeur de la colonne se glisse et reçoit une colonne glissée ; le bouton de tri reste au-dessus.
		if not cle_colonne.is_empty():
			var gauche := x - (RETRAIT_NOM if cle_colonne == "joueur" else 6.0)
			ColonnesVue.poignee(entete, Rect2(gauche, 2, x + largeur - gauche + 4.0, 32), "ColonnePoignee_" + cle_colonne, _cle_vue(), cle_colonne, titre_glisse, _deplacer_colonne, _fenetre_colonnes)
		# L'ancre de D.text suit l'alignement : l'en-tête reste au-dessus de sa colonne, là où on la prend et la dépose.
		var ancre: float = x + largeur if colonne.a == HORIZONTAL_ALIGNMENT_RIGHT else (x + largeur / 2.0 if colonne.a == HORIZONTAL_ALIGNMENT_CENTER else x)
		var legende := D.text(entete, ancre, 26, colonne.t, 17, C.MUTED, 700, largeur, colonne.a)
		legende.name = noms.get(cle, "RosterColumn_" + str(colonne.get("id", colonne.t)))
		legende.tooltip_text = ""
		var tri := ColonnesVue.Entete.new()
		tri.brancher(_cle_vue(), cle_colonne, titre_glisse, _deplacer_colonne, _fenetre_colonnes)
		tri.name = "Sort_" + cle
		tri.flat = true
		tri.focus_mode = Control.FOCUS_ALL
		tri.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tri.add_theme_stylebox_override("hover", _plat(Color(Charte.PANNEAU_2, .7)))
		tri.add_theme_stylebox_override("focus", _plat(Color.TRANSPARENT, Charte.IVOIRE, 1))
		entete.add_child(tri)
		# En-tête souligné à la largeur de son texte, derrière la légende (choix de Léo du 21/11/2026).
		var lt := _largeur(str(colonne.t) + " ▼", 17, true, 700) + 26.0
		var x0: float = x - 13.0 if colonne.a == HORIZONTAL_ALIGNMENT_LEFT else (x + largeur - lt + 13.0 if colonne.a == HORIZONTAL_ALIGNMENT_RIGHT else x + largeur / 2.0 - lt / 2.0)
		D.place(tri, C.reach_rect(Rect2(x0, 2, lt, 32)))
		entete.move_child(tri, legende.get_index())
		sort_headers[cle] = {"label": legende, "caption": str(colonne.t), "button": tri}
		tri.pressed.connect(_toggle_sort.bind(cle))
		if cle == "Info": tri.tooltip_text = "Trier par gravité"
	var defile := ScrollContainer.new()
	defile.name = "SquadScroll"
	Commun.fond_liste(defile)
	defile.follow_focus = true
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defile.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	table.add_child(defile)
	D.place(defile, Rect2(0, Y_LIGNES - Y_ENTETE + Bandeau.ECART_LIGNES, _lt, y_pied() - Y_LIGNES - 8 - _dy - Bandeau.ECART_LIGNES))
	rows = C.v(2)
	rows.add_theme_constant_override("separation", C.px(2))
	rows.name = "ImmersiveRosterRows"
	rows.custom_minimum_size.x = C.px(_lt)
	C.fill(rows)
	defile.add_child(rows)
	count = D.text(table, 0, y_pied() - Y_ENTETE - _dy + 26, "", 18, C.MUTED, 500, 180 if not _etroit() else 600, HORIZONTAL_ALIGNMENT_LEFT, true)
	count.name = "RosterCount"
	if _etroit(): ColonnesVue.bouton(table, Rect2(_lt - 236, y_pied() - Y_ENTETE - _dy, 168, _h_pied()), "RosterColumnsOpen", _fenetre_colonnes)
	# Raccourcis clavier derrière un « ? » (21/11) : plus de ligne de mode d'emploi au pied du tableau.
	var aide := "Raccourcis\n↑↓ : choisir un joueur\nEntrée : fiche complète\nMaj Espace : comparer\n/ : chercher dans le tableau\nCtrl Tab : onglet suivant\nÉchap : Menu\nSurvol d'un nom : aperçu · clic : fiche"
	R.rond(table, _lt - 30, y_pied() - Y_ENTETE - _dy + 18, aide, "?", "RosterScrollHint", 28)


## Panneaux dépliés : colonnes après « Joueur » resserrées dans la largeur restante.
func _resserrer(colonnes: Array) -> Array:
	var k := (_lt - SUITE) / (LARGEUR - SUITE)
	var sortie: Array = []
	for c: Dictionary in colonnes:
		var d := c.duplicate()
		if float(d.x) >= SUITE - 20.0:
			d.x = SUITE + (float(d.x) - SUITE) * k
			d.w = float(d.w) * k
		sortie.append(d)
	return sortie

## La lettre du Niveau et sa tendance (jusqu'à 40 unités à droite du milieu) ne rétrécissent pas avec la colonne. Quand
## ce qui suit (potentiel, jauge de condition, texte calé à gauche, portrait) est trop près, la tendance s'affine puis
## l'ensemble recule dans le blanc de gauche. Aucune colonne ne bouge : rien d'autre n'est rétréci ni recouvert.
func _air_du_niveau(colonnes: Array) -> void:
	_niveau_rogne = 0.0
	_niveau_recul = 0.0
	for i in colonnes.size() - 1:
		if colonnes[i].k != "niveau": continue
		var suivante: Dictionary = colonnes[i + 1]
		var debut: float = float(suivante.x)
		if suivante.k == "pot": debut += float(suivante.w) / 2.0 - 19.0
		elif suivante.k == "joueur": debut -= RETRAIT_NOM
		elif suivante.a != HORIZONTAL_ALIGNMENT_LEFT: continue
		var manque := maxf(float(colonnes[i].x) + float(colonnes[i].w) / 2.0 + 55.0 - debut, 0.0)
		_niveau_rogne = minf(manque, 12.0)
		_niveau_recul = manque - _niveau_rogne

func _players() -> Array:
	# Les notes de match (clubLife.matchNotes) accompagnent chaque joueur pour le tri.
	var source: Array = []
	for player: Variant in app.model.get("squad",[]):
		if player is Dictionary:
			var copie: Dictionary = player.duplicate()
			copie.matchNotes = Notes.joueur(app.model,str(player.get("id","")))
			copie.notePoste = Notation.rang_lettre(Notation.lettre_poste(app.model, player, _poste, true)) if _poste > 0 else -1.0
			copie.familiarite = Familiarite.niveau(player, _poste)
			# Tri INFO : rang de l'état le plus grave (les joueurs sans pastille restent en bas).
			var infos := Sante.etats(app, player)
			copie.gravite = Sante.ETATS.keys().find(infos[0]) if not infos.is_empty() else null
			copie.palierMoral = _palier_moral(str(player.get("id", "")))
			source.append(copie)
	source = Listes.filtrer_groupe(source, str(state.get("poste_groupe", "")))
	return ordered_players(source,state,int(app.model.meta.get("season",1)))


func _toggle_sort(key: String) -> void:
	state.descending = not state.descending if state.sort == key else key in ["Niveau","Potentiel","Condition","Fatigue","Minutes","Moyenne","Forme","Note au poste","Salaire","Moral","Taille","Poids","Sélections","Évolution"]
	state.sort = key
	app.roster_sort = key
	state.scroll = 0
	state.focus = "Sort_"+key
	var scroll := find_child("SquadScroll",true,false) as ScrollContainer
	if scroll != null: scroll.scroll_vertical = 0
	_refresh(false)
	var button := find_child("Sort_"+key,true,false) as Button
	if button != null: button.grab_focus()

func _sort_header_state() -> void:
	for key: String in sort_headers:
		var header: Dictionary = sort_headers[key]
		var active: bool = state.sort == key
		var direction := "décroissant" if state.descending else "croissant"
		header.label.text = header.caption + (" ▼" if state.descending else " ▲") if active else header.caption
		header.label.add_theme_color_override("font_color",C.IVORY if active else C.MUTED)
		var detail := "par famille puis poste" if key == "Poste" else "par "+key
		header.button.tooltip_text = "Tri "+direction+" "+detail+" · cliquer pour inverser" if active else "Trier "+detail+" · valeurs inconnues en dernier"

		header.button.accessibility_name = str(header.caption)+" · "+("tri "+direction if active else "trier")
		Listes.styler_entete(header.button, header.label, active, state.descending, header.caption)

func _refresh(reveal: bool) -> void:
	_sort_header_state()
	for child in rows.get_children():rows.remove_child(child);child.queue_free()
	var players := _players()
	if app.selected_player.is_empty() and not players.is_empty():app.selected_player=str(players[0].id)
	state.visible_player=app.selected_player
	count.text="%d / %d joueurs" % [players.size(),app.model.get("squad",[]).size()]
	_totaux(players)
	_maj_gardees()
	if compare != null: compare.text="Comparer %d/2 →" % app.management_ui.compare.size()
	# Construction progressive : les lignes visibles sont créées tout de suite, le reste sur les
	# images suivantes (60 lignes d'un coup coûtaient plus de 100 ms avant la première image).
	_generation += 1
	_group = ""
	var built := mini(players.size(),FIRST_ROWS)
	if reveal:
		for i in players.size():
			if str(players[i].id) == app.selected_player:
				built = maxi(built,mini(players.size(),i+VISIBLE_MARGIN))
				break
	_build_rows(players,0,built)
	if built < players.size(): _build_remaining(players,built,_generation)
	if players.is_empty():
		var nobody_watched: bool = state.family==U.WATCH_FILTER and str(state.search).strip_edges().is_empty()
		var empty:=C.wrap("Personne à surveiller cette semaine." if nobody_watched else "Aucun joueur ne correspond. Modifie les filtres ou réinitialise la recherche.",22,C.IVORY if nobody_watched else C.MUTED)
		empty.name = "RosterEmpty"
		rows.add_child(empty)
	if reveal:
		var scroll := find_child("SquadScroll",true,false) as ScrollContainer
		for row: Control in rows.get_children():
			if row.get_meta("player_id","") == app.selected_player and scroll != null:
				scroll.ensure_control_visible.call_deferred(row)
				break

func _build_rows(players: Array,from: int,to: int) -> void:
	for i in range(from,to):
		var player:Dictionary=players[i]
		var group := "AVANTS" if float(player.get("fam",0))<=3 else "ARRIÈRES"
		if state.sort=="Poste" and group!=_group:
			_group=group
			_bandeau_groupe(players, group)
		_row(player,i)

func _bandeau_groupe(players: Array, group: String) -> void:
	var banner:=Control.new()
	banner.name = "RosterGroup" + ("Avants" if group == "AVANTS" else "Arrieres")
	banner.custom_minimum_size=Vector2(C.px(_lt),C.px(C.reach(GROUP_HEIGHT)))
	rows.add_child(banner)
	var source: Array = players if state.family==U.WATCH_FILTER else app.model.get("squad",[])
	var membres: Array = source.filter(func(p:Dictionary):return (float(p.get("fam",0))<=3)==(group=="AVANTS"))
	var titulaires: Array[int] = []
	for p: Dictionary in membres:
		if p.get("shirtNumber") is int or p.get("shirtNumber") is float:
			if int(p.shirtNumber) <= 15: titulaires.append(int(p.shirtNumber))
	# Bandeau de groupe : « AVANTS 19 » (chiffre de tuile) et un « i » pour les numéros de la feuille (21/11).
	var h := C.reach(GROUP_HEIGHT)
	var filtre := "avants" if group == "AVANTS" else "arrieres"
	var ouvrir := Button.new()
	ouvrir.name = "RosterGroupFiltre" + ("Avants" if group == "AVANTS" else "Arrieres")
	ouvrir.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ouvrir.focus_mode = Control.FOCUS_NONE
	ouvrir.tooltip_text = "Ne garder que les " + group.to_lower()
	ouvrir.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	ouvrir.add_theme_stylebox_override("hover", _plat(Color(Charte.IVOIRE, .06)))
	ouvrir.add_theme_stylebox_override("pressed", _plat(Color(Charte.IVOIRE, .10)))
	banner.add_child(ouvrir)
	ouvrir.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ouvrir.pressed.connect(func(): _appliquer_puce(filtre))
	var titre := _italique(D.text(banner, 14, h / 2.0 + 8, group, 22, C.IVORY, 700, 200), false)
	var l := _largeur(group, 22, false, 700)
	var chiffre := _italique(D.text(banner, 14 + l + 14, h / 2.0 + 9, str(membres.size()), 26, C.IVORY, 800, 80), false)
	chiffre.name = "RosterGroupNombre"
	chiffre.tooltip_text = "%d joueur%s" % [membres.size(), "s" if membres.size() > 1 else ""]
	if not titulaires.is_empty():
		var lc := _largeur(str(membres.size()), 26, false, 800)
		R.rond(banner, 14 + l + 14 + lc + 14, h / 2.0, "N° %d à %d · ordre de la feuille" % [titulaires.min(), titulaires.max()], "i", "RosterGroupNumeros", 22)
	titre.name = "RosterGroupTitre"

func _build_remaining(players: Array,from: int,generation: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var next := from
	while next < players.size():
		await tree.process_frame
		if not is_instance_valid(self) or generation != _generation or not is_inside_tree(): return
		var upto := mini(players.size(),next+ROWS_PER_FRAME)
		_build_rows(players,next,upto)
		next = upto
	# Le défilement mémorisé n'existait pas tant que la liste était incomplète.
	var scroll := find_child("SquadScroll",true,false) as ScrollContainer
	if scroll != null and int(state.get("scroll",0)) > 0:
		await tree.process_frame
		if is_instance_valid(self) and generation == _generation and is_instance_valid(scroll): scroll.scroll_vertical = int(state.scroll)

## Chiffres de la liste filtrée : {id, v, cap, c (couleur), act}. Pas de tuile « fins de contrat » : la tuile du haut
## de l'écran la donne déjà.
func _definitions_totaux(players: Array) -> Array:
	var t := Listes.calculer(players)
	var masse := LF.montant_somme(t.masse) + " " + G.salary_period(true)
	return [
		{"id": "Joueurs", "v": str(t.n), "cap": "joueurs", "c": Charte.IVOIRE, "act": func(): _tous_les_joueurs()},
		{"id": "Lignes", "v": "%d · %d" % [t.avants, t.arrieres], "cap": "av. · arr.", "c": Charte.IVOIRE, "act": func(): _toggle_sort("Poste")},
		# Notation façon FM : lettre moyenne de la liste, relative à notre effectif (jamais la moyenne chiffrée).
		{"id": "Niveau", "v": "—" if t.niveau == null else Notation.texte_lettre(Notation.indice(t.niveau, Notation.reference_effectif(app.model))), "cap": "niveau moyen", "c": Notation.couleur(Notation.indice(t.niveau, Notation.reference_effectif(app.model))).lightened(.15) if t.niveau != null else Charte.IVOIRE, "act": func(): _toggle_sort("Niveau")},
		{"id": "Condition", "v": "—" if t.condition == null else "%d %%" % roundi(float(t.condition)), "cap": "condition moy.", "c": Charte.CONDITION, "act": func(): _toggle_sort("Condition")},
		{"id": "Moral", "v": str(roundi(float(app.model.get("meta", {}).get("morale", 0)))) if app.model.get("meta", {}).get("morale") != null else "—", "cap": "moral", "c": Charte.MORAL, "act": func(): app._navigate("Vestiaire")},
		{"id": "Age", "v": Listes.decimal(t.age), "cap": "âge moyen", "c": Charte.IVOIRE, "act": func(): _toggle_sort("Âge")},
		{"id": "Masse", "v": masse, "cap": LF.libelle("salaires_joueurs").to_lower(), "c": R.BLEU, "act": func(): app._navigate("Finances")},
	]

func _largeur_total(d: Dictionary, reglage: Array) -> float:
	return maxf(R.largeur(str(d.v), int(reglage[0]), 800) + R.largeur(str(d.cap).to_upper(), 17) + float(reglage[1]), float(reglage[2]))

func _totaux(players: Array) -> void:
	if _bandeau_totaux == null: return
	for enfant in _bandeau_totaux.get_children():
		_bandeau_totaux.remove_child(enfant)
		enfant.queue_free()
	var x := 0.0
	var h := _h_pied()
	var definitions := _definitions_totaux(players)
	# [corps du chiffre, marge, largeur minimale, écart] : le premier réglage qui tient dans la rangée (1280 × 720, montants à l'an).
	var place := _bandeau_totaux.size.x / C.density
	var reglage: Array = []
	for essai: Array in [[24, 48.0, 0.0, 10.0], [24, 38.0, 0.0, 6.0], [22, 36.0, 0.0, 4.0]]:
		reglage = essai
		var total := -float(essai[3])
		for d: Dictionary in definitions: total += _largeur_total(d, essai) + float(essai[3])
		if total <= place: break
	for d: Dictionary in definitions:
		var l := _largeur_total(d, reglage)
		var tuile := R.tuile(_bandeau_totaux, Rect2(x, 0, l, h), str(d.v), str(d.cap), d.c, "TotalTuile_" + str(d.id), int(reglage[0]))
		var bouton := R.cliquable(tuile, d.act, "TotalTuileOuvrir_" + str(d.id), str(d.cap))
		# Mini-courbe au survol (relevé hebdomadaire du moteur, mêmes bulles que le Bureau et l'Entraînement).
		if str(d.id) == "Condition": Courbe.lier(app, bouton, "condition", "Condition du groupe")
		elif str(d.id) == "Moral": Courbe.lier(app, bouton, "morale", "Moral du vestiaire")
		x += l + float(reglage[3])
