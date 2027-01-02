extends RefCounted
## Sélections › vue d'ensemble (onglet Convocations), choix de Léo du 30/11/2026 : cartes de chiffres en couleur
## (maquette option 1) et liste des sélections en lignes (option 2, style Effectif). Aucune phrase d'aide ; une donnée
## absente s'écrit « — » et les blocs qui en dépendent (rang, pressentis, saison) restent masqués tant que le moteur
## ne les fournit pas. Deux mises en page : voir International.MISE_EN_PAGE.
const C = preload("res://ui/immersive08/components.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const PastillesClub = preload("res://ui/immersive08/pastilles_club.gd")
const SurvolLigne = preload("res://ui/survol_ligne.gd")
const Availability = preload("res://ui/international_availability.gd")
const Groupes = preload("res://ui/selections_groupes.gd")

const MOIS := ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]
const MOIS_LONGS := ["JANVIER", "FÉVRIER", "MARS", "AVRIL", "MAI", "JUIN", "JUILLET", "AOÛT", "SEPTEMBRE", "OCTOBRE", "NOVEMBRE", "DÉCEMBRE"]
## Colonnes de la liste : clé de tri, titre, poids de largeur.
const COLONNES := [["rang", "N°", 1.0], ["nation", "SÉLECTION", 2.8], ["competition", "COMPÉTITION", 3.4], ["fenetre", "FENÊTRE", 1.65], ["retour", "RETOUR", 1.25], ["match", "PROCHAIN MATCH", 3.45], ["joueurs", "JOUEURS", 1.2]]

static func _iv() -> GDScript: return load("res://ui/international_view.gd")

# ---------------------------------------------------------------- dates

static func _jours(iso: String) -> float:
	return Time.get_unix_time_from_datetime_string(iso + "T00:00:00") / 86400.0

static func _jour_mois(iso: String) -> String:
	var p := iso.split("-")
	if p.size() != 3 or not p[1].is_valid_int(): return "—"
	return "%d %s" % [int(p[2]), MOIS[clampi(int(p[1]) - 1, 0, 11)]]

static func _jj_mm(iso: String) -> String:
	var p := iso.split("-")
	return "%s/%s" % [p[2], p[1]] if p.size() == 3 else "—"

static func _plage(from: String, through: String) -> String:
	if from.is_empty(): return "—"
	var a := from.split("-")
	var b := through.split("-")
	if through.is_empty() or from == through: return _jour_mois(from)
	if a.size() == 3 and b.size() == 3 and a[1] == b[1]: return "%d-%d %s" % [int(a[2]), int(b[2]), MOIS[clampi(int(a[1]) - 1, 0, 11)]]
	return "%s-%s" % [_jour_mois(from), _jour_mois(through)]

static func _lendemain(iso: String) -> String:
	if iso.is_empty(): return ""
	return Time.get_date_string_from_unix_time(int((_jours(iso) + 1.0) * 86400.0))

static func _etat_texte(valeur: Variant) -> String:
	var s := str(valeur).to_lower()
	if s.contains("termin") or s.contains("pass"): return "terminee"
	if s.contains("cours"): return "encours"
	if s.contains("venir") or s.contains("futur"): return "avenir"
	return ""

# ---------------------------------------------------------------- petites pièces

static func _ignorer(noeud: Node) -> void:
	if noeud is Control and not noeud is BaseButton: (noeud as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for enfant in noeud.get_children(): _ignorer(enfant)

static func _anton(texte: String, taille: int, couleur: Color) -> Label:
	var l := C.label(texte, taille, couleur, true, 800)
	l.add_theme_font_override("font", Charte.TITRE_FICHE)
	return l

static func _plat(cadre: Control, action: Callable, id: String, libelle: String) -> Button:
	var b := Button.new()
	b.name = id
	b.flat = true
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var survol := C.box(Color(Charte.IVOIRE, .07), Color.TRANSPARENT, Charte.RAYON_PETIT, 0)
	survol = survol.duplicate()
	survol.shadow_size = 0
	var vide := StyleBoxEmpty.new()
	b.add_theme_stylebox_override("normal", vide)
	b.add_theme_stylebox_override("hover", survol)
	b.add_theme_stylebox_override("pressed", survol)
	b.add_theme_stylebox_override("focus", SurvolLigne.style_focus(Charte.RAYON_PETIT))
	b.accessibility_name = libelle
	b.tooltip_text = libelle
	b.pressed.connect(action)
	cadre.add_child(b)
	b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return b

static func _pastille(texte: String, couleur: Color, icone: String, taille: int = 17, id: String = "") -> Control:
	var p := PastillesClub.pastille(texte, couleur, icone, "", taille, id)
	_ignorer(p)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p

## Même pastille, au-dessus de 12 px à l'écran même en 720p (la fenêtre y réduit encore un peu la page : 12 s'affichait à 11,7).
static func _pastille_lisible(texte: String, couleur: Color, icone: String, taille: int) -> Control:
	var p := _pastille(texte, couleur, icone, taille)
	for l: Label in p.find_children("*", "Label", true, false):
		if l.get_theme_font_size("font_size") < 13: l.add_theme_font_size_override("font_size", 13)
	return p

static func _drapeau(app: Control, nation_id: Variant, largeur: int) -> Control:
	var iv := _iv()
	var d: Control = iv.nation_badge(iv.team_by_id(app.model, str(nation_id)), largeur)
	d.custom_minimum_size = Vector2(C.px(largeur), C.px(largeur * .7))
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return d

static func _fiche(squad: Array, id: String) -> Dictionary:
	for person: Variant in squad:
		if person is Dictionary and str(person.get("id", "")) == id: return person
	return {}

## `ligne` : la ligne du joueur, pour l'apparence d'un sélectionné qui n'est pas du club.
static func _portrait(squad: Array, id: String, nom: String, taille: int, ligne: Dictionary = {}) -> Control:
	var fiche := _fiche(squad, id)
	var visage := G.portrait(posmod(id.hash(), 32), C.px(taille), fiche if not fiche.is_empty() else {"id": id, "name": nom}.merged(ligne))
	visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visage.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return visage

static func _panneau(nom: String, marge: int = 18) -> PanelContainer:
	var p := PanelContainer.new()
	p.name = nom
	p.set_meta("immersive_style_applied", true)
	p.add_theme_stylebox_override("panel", C.box(Charte.PANNEAU, Color.TRANSPARENT, Charte.RAYON_PANNEAU, marge))
	return p

static func _titre(texte: String) -> Label:
	var l := C.label(texte, 30, Charte.IVOIRE, true, 800)
	l.add_theme_font_override("font", Charte.TITRE_FICHE)
	return l

# ---------------------------------------------------------------- données

## Tout ce que la page lit du modèle, calculé une fois. Aucune donnée inventée : absent = vide.
static func donnees(app: Control, international: Dictionary, names: Dictionary) -> Dictionary:
	var iv := _iv()
	var today: String = iv._today(app.model)
	var dispo: Dictionary = international.get("availability", {}) if international.get("availability") is Dictionary else {}
	var windows: Array = dispo.get("windows", []) if dispo.get("windows") is Array else []
	var saison: Array = dispo.get("seasonWindows", []) if dispo.get("seasonWindows") is Array else []
	var fenetres_nation: Dictionary = dispo.get("nationWindows", {}) if dispo.get("nationWindows") is Dictionary else {}
	var classement := {}
	var rankings: Variant = international.get("rankings")
	if rankings is Array:
		for entree: Variant in rankings:
			if entree is Dictionary and entree.has("nation") and entree.has("rank"): classement[str(entree.nation)] = int(entree.rank)
	var infos := {}
	var avenir: Array = []
	for edition: Dictionary in international.get("editions", []):
		var eid := str(edition.get("id", ""))
		for fixture: Dictionary in edition.get("fixtures", []):
			var date := str(fixture.get("date", ""))
			var en_attente: bool = not date.is_empty() and date >= today and not fixture.get("result") is Dictionary
			if en_attente: avenir.append({"fixture": fixture, "edition": edition})
			for cote: String in ["homeId", "awayId"]:
				var nid: Variant = fixture.get(cote)
				if not nid is String: continue
				if not infos.has(nid): infos[nid] = {}
				var par_edition: Dictionary = infos[nid]
				if not par_edition.has(eid): par_edition[eid] = {"edition": edition, "attente": 0, "debut": "", "fin": "", "dernier": ""}
				var e: Dictionary = par_edition[eid]
				if not date.is_empty() and date > str(e.dernier): e.dernier = date
				if en_attente:
					e.attente += 1
					if str(e.debut).is_empty() or date < str(e.debut): e.debut = date
					if date > str(e.fin): e.fin = date
	avenir.sort_custom(func(a: Dictionary, b: Dictionary): return str(a.fixture.get("date", "")) < str(b.fixture.get("date", "")))
	var familles := {}
	var lignes: Array = []
	var joueurs: Array = dispo.get("players", []) if dispo.get("players") is Array else []
	for team: Dictionary in international.get("teams", []):
		var id := str(team.get("id", ""))
		var choisi := {}
		var par_edition: Dictionary = infos.get(id, {})
		for eid: Variant in par_edition:
			var e: Dictionary = par_edition[eid]
			if choisi.is_empty(): choisi = e
			elif int(e.attente) > 0 and (int(choisi.attente) == 0 or str(e.debut) < str(choisi.debut)): choisi = e
			elif int(e.attente) == 0 and int(choisi.attente) == 0 and str(e.dernier) > str(choisi.dernier): choisi = e
		var ligne := {"id": id, "name": str(team.get("name", id)), "rank": int(classement.get(id, 0)), "competition": "", "cle": "", "etat": "", "debut": "", "fin": "", "retour": "", "prochain": {}, "joueurs": []}
		# Une fenêtre EN COURS prime sur la suivante : début/fin du moteur, RETOUR = fin de la fenêtre en cours + 1 jour.
		var proche_fenetre: Variant = fenetres_nation.get(id)
		var fenetre := {}
		if proche_fenetre is Dictionary and not str(proche_fenetre.get("through", "")).is_empty() and str(proche_fenetre.get("from", "")) <= today and str(proche_fenetre.through) >= today:
			fenetre = proche_fenetre
		else:
			for w: Dictionary in windows:
				var membre := false
				for n: Variant in w.get("nations", []):
					if n is Dictionary and str(n.get("id", "")) == id: membre = true
				if membre and str(w.get("from", "")) <= today and str(w.get("through", "")) >= today:
					fenetre = w
					break
		for w: Dictionary in (windows if fenetre.is_empty() else []):
			var inclus := false
			for n: Variant in w.get("nations", []):
				if n is Dictionary and str(n.get("id", "")) == id: inclus = true
			if inclus and str(w.get("from", "")) > today:
				fenetre = w
				break
		# Fenêtres au-delà des 90 jours (juillet, etc.) : début et fin viennent du moteur (availability.nationWindows).
		if fenetre.is_empty() and proche_fenetre is Dictionary and str(proche_fenetre.get("through", "")) >= today:
			fenetre = proche_fenetre
		if not fenetre.is_empty():
			choisi = par_edition.get(str(fenetre.get("competitionId", "")), {})
			ligne.debut = str(fenetre.get("from", ""))
			ligne.fin = str(fenetre.get("through", ""))
			ligne.retour = _lendemain(str(ligne.fin))
			ligne.etat = "encours" if str(ligne.debut) <= today else "avenir"
		elif not choisi.is_empty():
			if int(choisi.attente) == 0: ligne.etat = "terminee"
			else:
				ligne.debut = choisi.debut
				ligne.fin = choisi.fin
				ligne.etat = "encours" if str(choisi.debut) <= today else "avenir"
		if not choisi.is_empty():
			var edition: Dictionary = choisi.edition
			var annee := str(iv._edition_year(edition))
			ligne.competition = iv._edition_title(edition, int(annee))
			ligne.cle = famille(edition)
			if not familles.has(ligne.cle): familles[ligne.cle] = {"cle": ligne.cle, "titre": _sans_annee(str(edition.get("name", edition.get("id", "")))), "n": 0, "edition": str(edition.get("id", ""))}
			familles[ligne.cle].n += 1
		for entree: Dictionary in avenir:
			var f: Dictionary = entree.fixture
			if str(f.get("homeId", "")) == id or str(f.get("awayId", "")) == id:
				ligne.prochain = f
				break
		for p: Variant in joueurs:
			if p is Dictionary and str(p.get("nation", "")) == id: ligne.joueurs.append(p)
		lignes.append(ligne)
	var liste_familles: Array = familles.values()
	liste_familles.sort_custom(func(a: Dictionary, b: Dictionary): return str(a.titre) < str(b.titre))
	# Convoqués (format B, 05/12/2026) : groupés par sélection, compte juste (une fois par joueur, sans la tournée d'été).
	return {"today": today, "dispo": dispo, "windows": windows, "saison": saison, "lignes": lignes, "familles": liste_familles, "avenir": avenir, "classement": not classement.is_empty(), "names": names,
		"convoques": Groupes.convoques(app, international), "compte": Groupes.compte(international)}

static func famille(edition: Dictionary) -> String:
	var id := str(edition.get("id", ""))
	var re := RegEx.create_from_string("[-_ ]?\\d{4}(-\\d{2,4})?$")
	return re.sub(id, "") if not id.is_empty() else _sans_annee(str(edition.get("name", "")))

static func _sans_annee(titre: String) -> String:
	return RegEx.create_from_string("\\s*[·-]?\\s*\\d{4}([-/]\\d{2,4})?\\s*$").sub(titre, "")

# ---------------------------------------------------------------- en-tête : onglets en pastilles

static func pastilles_onglets(onglets: TabContainer, sections: Array, titres: Array) -> Control:
	var rangee := C.h(10)
	rangee.name = "InternationalTabPastilles"
	var boutons: Array[Button] = []
	var styler := func():
		for i in boutons.size():
			var actif: bool = i == onglets.current_tab
			var b := boutons[i]
			var fond := Charte.CREME if actif else Charte.PANNEAU_3
			var encre := Charte.ENCRE if actif else Charte.IVOIRE
			for etat in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
				var s := C.box(fond if etat != "hover" or actif else Charte.PANNEAU_3.lerp(Charte.CREME, .14), Color.TRANSPARENT, Charte.RAYON_PILULE, 8)
				s.content_margin_left = C.px(24); s.content_margin_right = C.px(24)
				s.content_margin_top = C.px(6); s.content_margin_bottom = C.px(6)
				if etat == "focus":
					s.draw_center = false
					s.border_color = Charte.IVOIRE
					s.set_border_width_all(2)
				b.add_theme_stylebox_override(etat, s)
			for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: b.add_theme_color_override(etat, encre)
	for i in sections.size():
		var b := Button.new()
		b.name = "InternationalTab_" + str(sections[i])
		b.text = str(titres[i])
		b.custom_minimum_size.y = maxi(25, C.px(C.reach(42)))
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_font_override("font", C.BOLD)
		b.add_theme_font_size_override("font_size", maxi(14, C.px(24)))
		b.accessibility_name = str(titres[i])
		b.pressed.connect(func(): onglets.current_tab = i)
		boutons.append(b)
		rangee.add_child(b)
	onglets.tab_changed.connect(func(_i: int): styler.call())
	rangee.set_meta("styler", styler)
	styler.call()
	return rangee

# ---------------------------------------------------------------- page

static func apercu(app: Control, international: Dictionary, names: Dictionary, _mise_en_page: String, aller: Callable) -> Control:
	var donnees := donnees(app, international, names)
	# Page fixe (règle du 30/11/2026) : rien ne défile sauf la liste des sélections, dans son propre cadre.
	var page := C.v(C.px(10))
	page.name = "InternationalVueEnsemble"
	C.fill(page, true)
	page.add_child(_cartes(app, international, donnees, aller))
	var groupe := _groupe(app, international, donnees, aller)
	var frise := _frise(app, donnees, aller)
	var pressentis := _pressentis(app, donnees)
	var calendrier := _calendrier(app, donnees, 6)
	var liste := _liste(app, donnees, true)
	var corps := C.h(14)
	corps.name = "InternationalBody"
	C.fill(corps, true)
	page.add_child(corps)
	var gauche := C.v(C.px(6 if C.dense() else 10))  # petite fenêtre : les blocs se serrent pour que « Pressentis » reste
	gauche.add_child(groupe)
	if frise != null: gauche.add_child(frise)
	if pressentis != null: gauche.add_child(pressentis)
	gauche.add_child(calendrier)
	corps.add_child(_colonne_ajustee(gauche))
	C.fill(liste, true, 1.7)
	corps.add_child(liste)
	return page

const MARGE_OMBRE := 8

## Colonne de gauche à hauteur imposée : on masque, du moins important au plus important, les éléments marqués
## `opt` (priorité haute = masqué d'abord) jusqu'à ce que tout tienne ; rien n'est jamais coupé à mi-ligne.
static func _optionnel(noeud: Control, priorite: float) -> Control:
	noeud.set_meta("opt", priorite)
	return noeud

static func _colonne_ajustee(colonne: VBoxContainer) -> Control:
	var cadre := Control.new()
	cadre.name = "InternationalColonneGauche"
	cadre.clip_contents = true
	C.fill(cadre, true, 1.0)
	cadre.add_child(colonne)
	colonne.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	# Le cadre rogne ce qui dépasse : la colonne est en retrait de la taille de l'ombre des panneaux (jamais d'ombre rognée).
	var marge := float(MARGE_OMBRE)
	colonne.offset_left = marge
	colonne.offset_right = -marge
	colonne.offset_top = marge
	var ajuster := func():
		if not is_instance_valid(colonne) or cadre.size.y <= 0 or not cadre.is_inside_tree(): return
		# Les hauteurs minimales des conteneurs imbriqués ne sont à jour qu'à l'image suivante : on masque un
		# élément à la fois et on relit après chaque image ; un numéro d'essai annule les passes périmées.
		var essai: int = int(cadre.get_meta("essai", 0)) + 1
		cadre.set_meta("essai", essai)
		var optionnels: Array = []
		for n: Node in colonne.find_children("*", "Control", true, false):
			if n.has_meta("opt"):
				(n as Control).visible = true
				optionnels.append(n)
		optionnels.sort_custom(func(x: Control, y: Control): return float(x.get_meta("opt")) > float(y.get_meta("opt")))
		await cadre.get_tree().process_frame
		for n: Variant in optionnels:
			# Un élément peut avoir été libéré pendant l'image attendue (écran quitté entre-temps) : on s'arrête sans y toucher.
			if not is_instance_valid(n) or not is_instance_valid(cadre) or int(cadre.get_meta("essai", 0)) != essai or not cadre.is_inside_tree(): return
			colonne.size = Vector2(cadre.size.x - marge * 2.0, 0)
			if colonne.get_combined_minimum_size().y <= cadre.size.y - marge * 2.0: break
			n.visible = false
			await cadre.get_tree().process_frame
		if is_instance_valid(colonne):
			colonne.size = Vector2(cadre.size.x - marge * 2.0, 0)
			_maj_plus_frise(colonne)
	cadre.resized.connect(ajuster)
	ajuster.call_deferred()
	return cadre

# ---------------------------------------------------------------- 4 cartes de chiffres

static func _cartes(app: Control, international: Dictionary, donnees: Dictionary, aller: Callable) -> Control:
	var rangee := C.h(14)
	rangee.name = "InternationalKeyFigures"
	var dispo: Dictionary = donnees.dispo
	# Joueurs uniques convoqués (clubCallupCounts), jamais absentCount qui compte aussi la tournée d'été.
	var appeles: int = donnees.compte
	var today: String = donnees.today
	var proche: Dictionary = Availability.prochaine_fenetre(dispo, today)
	var valeur_fenetre := _jour_mois(str(proche.debut)) if not proche.is_empty() else "—"
	var delai := ""
	if not proche.is_empty():
		var jours := int(ceil(_jours(str(proche.debut)) - _jours(today)))
		delai = "demain" if jours <= 1 else "dans %d j" % jours if jours < 14 else "dans %d sem." % int(round(jours / 7.0))
	var postes: Array = international.get("jobs", []) if international.get("jobs") is Array else []
	var offres := 0
	for job: Variant in postes:
		if job is Dictionary and (str(job.get("status", "")) == "offre" or job.get("offerReceived", false) == true): offres += 1
	# Liste annoncée avant le rassemblement : le chiffre est celui de la liste, pas « 0 · Groupe au complet ».
	var annonces: int = Array(load("res://ui/selections_echange.gd").annonce(international).get("playerIds", [])).size()
	var cartes := [
		["JOUEURS CONVOQUÉS", G.n(annonces if annonces > 0 else appeles), Charte.REPOS, "Ma liste" if annonces > 0 else "" if appeles > 0 else "Groupe au complet", "people", "InternationalFigureCalled", "availability"],
		["PROCHAINE FENÊTRE", valeur_fenetre, Charte.INTENSIF, delai, "hourglass", "InternationalFigureReturn", "availability"],
		["COMPÉTITIONS SUIVIES", G.n(international.get("editions", []).size()), Charte.MORAL, "", "trophy", "InternationalFigureEditions", "editions"],
		["POSTES DE SÉLECTIONNEUR", G.n(postes.size()), Charte.CONFIANCE, "%d %s" % [offres, "offre reçue" if offres == 1 else "offres reçues"] if offres > 0 else "", "mail", "InternationalFigureJobs", "offers"],
	]
	# Sans club : les convoqués sont déjà listés à côté, et les fenêtres se lisent au Calendrier.
	if _iv().nation_only(app.model):
		cartes[0][6] = ""
		cartes[1][6] = "Calendrier"
	for c: Array in cartes:
		var couleur: Color = c[2]
		var carte := PanelContainer.new()
		carte.name = c[5]
		carte.set_meta("immersive_style_applied", true)
		carte.add_theme_stylebox_override("panel", C.box(Charte.PANNEAU.lerp(couleur, .2), Color.TRANSPARENT, Charte.RAYON_CARTE, 16))
		C.fill(carte)
		var col := C.v(2)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		carte.add_child(col)
		var haut := C.h(8)
		col.add_child(haut)
		var legende := C.label(c[0], 17, couleur.lerp(Charte.IVOIRE, .2), true, 700)
		C.fill(legende)
		legende.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		haut.add_child(legende)
		if not str(c[3]).is_empty(): haut.add_child(_pastille_lisible(c[3], couleur.lerp(Charte.IVOIRE, .3), c[4], 16))
		var chiffre := _anton(c[1], 46, Charte.IVOIRE)
		chiffre.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		col.add_child(chiffre)
		if not str(c[6]).is_empty(): _plat(carte, aller.bind(c[6]), c[5] + "Lien", "%s · %s" % [c[0], c[1]])
		rangee.add_child(carte)
	return rangee

# ---------------------------------------------------------------- groupe au complet / convoqués

static func _groupe(app: Control, international: Dictionary, donnees: Dictionary, aller: Callable) -> Control:
	var dispo: Dictionary = donnees.dispo
	var joueurs: Array = []
	for g: Dictionary in donnees.convoques:
		if str(g.etat) != "revenu": joueurs.append_array(g.joueurs)
	if joueurs.is_empty() and dispo.get("players") is Array: joueurs = (dispo.players as Array).filter(func(p: Variant): return p is Dictionary and str(p.get("competitionId", "")) != "tournee-ete")
	var appeles: int = donnees.compte
	var squad: Array = app.model.get("squad", []) if app.model.get("squad") is Array else []
	var cadre := PanelContainer.new()
	cadre.name = "InternationalGroupe"
	cadre.set_meta("immersive_style_applied", true)
	# Liste annoncée avant le rassemblement (22/12/2026) : le pavé la porte et ouvre la fenêtre « Groupe ».
	var Echange: Script = load("res://ui/selections_echange.gd")
	var liste: Dictionary = Echange.annonce(international)
	var annoncee := not liste.is_empty()
	var vert := appeles == 0 and not annoncee
	cadre.add_theme_stylebox_override("panel", C.box(Charte.PANNEAU.lerp(Charte.CONDITION if vert else Charte.REPOS, .2), Color.TRANSPARENT, Charte.RAYON_PANNEAU, 12))
	var rangee := C.h(18)
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(rangee)
	var coche := PanelContainer.new()
	var rond := C.box(Charte.CONDITION if vert else Charte.REPOS, Color.TRANSPARENT, Charte.RAYON_PILULE, 10)
	rond.shadow_size = 0
	coche.add_theme_stylebox_override("panel", rond)
	coche.custom_minimum_size = Vector2(C.px(68), C.px(68))
	coche.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var signe := C.icon("check" if vert else "people", 40, Charte.ENCRE)
	signe.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	signe.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coche.add_child(signe)
	rangee.add_child(coche)
	var mots := C.v(4)
	C.fill(mots)
	mots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rangee.add_child(mots)
	mots.add_child(_anton("MA LISTE · %d" % Array(liste.get("playerIds", [])).size() if annoncee else "GROUPE AU COMPLET" if vert else "%d CONVOQUÉ%s" % [appeles, "" if appeles == 1 else "S"], 38, Charte.IVOIRE))
	var pastilles := HFlowContainer.new()
	pastilles.add_theme_constant_override("h_separation", C.px(8))
	pastilles.add_theme_constant_override("v_separation", C.px(6))
	mots.add_child(pastilles)
	# Une pastille drapeau + nombre par sélection (format B) ; sinon le nombre seul.
	var par_nation: Array = (donnees.convoques as Array).filter(func(g: Dictionary): return str(g.etat) != "revenu")
	if annoncee: pastilles.add_child(_pastille_lisible("Rassemblement " + _jour_mois(str(liste.get("from", ""))), Charte.REPOS, "people", 18))
	elif par_nation.is_empty(): pastilles.add_child(_pastille("%d convoqué%s" % [appeles, "" if appeles < 2 else "s"], Charte.REPOS, "people", 18))
	for g: Dictionary in par_nation:
		var puce := C.h(C.px(6))
		puce.name = "InternationalGroupeNation_" + str(g.nation).validate_node_name()
		puce.mouse_filter = Control.MOUSE_FILTER_IGNORE
		puce.add_child(_drapeau(app, g.nation, 30))
		puce.add_child(_texte_ligne(str((g.joueurs as Array).size()), Charte.IVOIRE, 21))
		pastilles.add_child(puce)
	var today: String = donnees.today
	var proche: Dictionary = Availability.prochaine_fenetre(donnees.dispo, today)
	if not proche.is_empty() and not annoncee: pastilles.add_child(_pastille("Prochaine fenêtre %s → %s" % [_jour_mois(str(proche.debut)), _jour_mois(str(proche.fin))], PastillesClub.ORANGE, "hourglass", 18))
	if not vert:
		var visages := C.h(6)
		mots.add_child(_optionnel(visages, 6.0))
		for i in mini(8, joueurs.size()):
			var p: Dictionary = joueurs[i]
			visages.add_child(_portrait(squad, str(p.get("id", "")), str(p.get("name", "")), 40, p))
	# Le pavé entier est un bouton : il ouvre les disponibilités (le test des phrases l'exige).
	var bouton: Button
	if annoncee:
		# Même geste que la carte « Groupe » de la feuille de match : rond ivoire aux deux flèches.
		var rond_geste := PanelContainer.new()
		rond_geste.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var disque := C.box(Charte.IVOIRE, Color.TRANSPARENT, Charte.RAYON_PILULE, 10)
		disque.shadow_size = 0
		rond_geste.add_theme_stylebox_override("panel", disque)
		rond_geste.custom_minimum_size = Vector2(C.px(60), C.px(60))
		rond_geste.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rond_geste.add_child(C.icon("echange", 36, Charte.PANNEAU))
		rangee.add_child(rond_geste)
		bouton = _plat(cadre, func(): Echange.ouvrir(app), "NationalAnnounceGroup", "Ma liste, %d joueurs" % Array(liste.get("playerIds", [])).size())
	else:
		# Sans club : la feuille de match, ou le Bureau hors rassemblement (menu_selection.gd).
		var ouvrir := func(): Availability.open(app)
		if _iv().nation_only(app.model):
			var menu: Script = load("res://ui/menu_selection.gd")
			ouvrir = func(): aller.call("sheet" if menu.feuille(app) else "fiche")
		bouton = _plat(cadre, ouvrir, "InternationalCallupsNone" if vert else "InternationalCallupsSome", "Groupe au complet" if vert else "%d convoqués" % appeles)
	bouton.flat = true
	# Le détail des convoqués vit dans la liste de droite (« Mes convoqués », groupée par sélection, format B).
	return cadre

# ---------------------------------------------------------------- frise des fenêtres internationales

## Bandes à dessiner : [{libelle, couleur, from, through, matchs[], etat}] ; seasonWindows si le moteur les donne, sinon
## les fenêtres des 90 jours de availability.windows. Rien d'autre.
static func _bandes(donnees: Dictionary) -> Array:
	var iv := _iv()
	var bandes: Array = []
	var saison: Array = donnees.saison
	var source: Array = saison if not saison.is_empty() else donnees.windows
	for w: Variant in source:
		if not w is Dictionary: continue
		var nom := str(w.get("competitionName", w.get("competition", "")))
		var cle := str(w.get("competitionId", w.get("competition", nom)))
		var du := str(w.get("from", ""))
		if nom.is_empty() or du.is_empty(): continue
		var matchs: Array = []
		bandes.append({"libelle": _sans_annee(nom), "couleur": iv.couleur_competition(cle + " " + nom), "from": du, "through": str(w.get("through", du)), "matchs": matchs, "etat": _etat_texte(w.get("status", "")), "cle": cle, "nations": w.get("nations", [])})
	return bandes

static func _frise(app: Control, donnees: Dictionary, aller: Callable) -> Control:
	var bandes: Array = _bandes(donnees).filter(func(s: Dictionary): return str(s.through) >= str(donnees.today).left(8) + "01")
	var today: String = donnees.today
	if bandes.is_empty() or today.is_empty(): return null
	# Dates réelles des matchs des éditions, par compétition.
	var international: Dictionary = app.model.get("international", {})
	for b: Dictionary in bandes:
		for edition: Dictionary in international.get("editions", []):
			for f: Dictionary in edition.get("fixtures", []):
				var d := str(f.get("date", ""))
				if str(f.get("competitionId", "")) == str(b.cle) and d >= str(b["from"]) and d <= str(b.through): b.matchs.append(d)
	var debut_mois := today.left(8) + "01"
	var j0 := _jours(debut_mois)
	var fin_max := today
	for b: Dictionary in bandes:
		if str(b.through) > fin_max: fin_max = str(b.through)
	var nb_mois := clampi(int(ceil((_jours(fin_max) - j0) / 30.4)) + 1, 4, 8)
	var annee := today.left(4).to_int()
	var mois0 := today.substr(5, 2).to_int()
	var j1 := _jours("%04d-%02d-01" % [annee + (mois0 - 1 + nb_mois) / 12, (mois0 - 1 + nb_mois) % 12 + 1])
	var jour_today := _jours(today)
	var panneau := _panneau("InternationalFrise")
	var col := C.v(C.px(6))
	panneau.add_child(col)
	var tete := C.h(10)
	col.add_child(tete)
	var titre := _titre("FENÊTRES INTERNATIONALES")
	C.fill(titre)
	tete.add_child(titre)
	tete.add_child(_pastille("Aujourd'hui · %s" % _jour_mois(today), Charte.DORE, "flag", 18))
	# Colonne des noms : 330 au moins, élargie au besoin (470 au plus) pour que le nom le plus long tienne en entier à la
	# police plancher. La piste des dates prend le reste.
	# Place prise par l'icône, l'écart et les marges du bouton : ces dernières ne rétrécissent pas avec l'écran.
	var boite := app.get_theme_stylebox("normal", "Button")
	var marge_nom := maxi(C.px(48), C.px(16) + app.get_theme_constant("h_separation", "Button") + ceili(boite.get_margin(SIDE_LEFT) + boite.get_margin(SIDE_RIGHT)) + 2)
	var gauche := C.px(330)
	for b: Dictionary in bandes:
		gauche = maxi(gauche, ceili(C.BOLD.get_string_size(str(b.libelle), HORIZONTAL_ALIGNMENT_LEFT, -1, C.plancher).x) + marge_nom)
	gauche = mini(gauche, C.px(470))
	# « +N » : lignes masquées faute de place ; un clic ouvre la petite fenêtre avec toutes les lignes (même principe que
	# DispoFrisePlus). Le texte et la visibilité sont mis à jour par la colonne ajustée.
	var plus_lignes: Button = load("res://ui/selections_visuel.gd")._pilule("+1", Charte.DORE, func(): _fenetre_lignes_frise(app, bandes), "InternationalFrisePlus", "calendar", 16)
	plus_lignes.visible = false
	tete.add_child(plus_lignes)
	var haut_axe := maxi(C.px(30), 22)
	var hauteur := maxi(25, C.px(C.reach(30)))
	var largeur_pistes: Array[Control] = []
	var axe := C.h(0)
	col.add_child(axe)
	var vide := Control.new()
	vide.custom_minimum_size = Vector2(gauche, haut_axe)
	axe.add_child(vide)
	var piste_axe := Control.new()
	piste_axe.name = "InternationalFriseAxe"
	piste_axe.custom_minimum_size = Vector2(10, haut_axe)
	C.fill(piste_axe)
	axe.add_child(piste_axe)
	largeur_pistes.append(piste_axe)
	var police: Font = C.BOLD
	var taille_texte := maxi(13, C.px(17))
	# Étiquettes de mois : chacune au début de SON mois (x du 1er du mois). Si le mot ne tient pas avant le mois suivant, on
	# passe à l'initiale ; si une étiquette toucherait la précédente (ou ne tient pas du tout), on ne l'affiche pas.
	# Les rectangles dessinés sont exposés (meta « mois_rects ») pour les garde-fous.
	var placer_mois := func() -> Array:
		var l := piste_axe.size.x
		var rects: Array = []
		var fin_precedent := -1000000.0
		var y_base := haut_axe - C.px(8)
		var haut_texte := police.get_height(taille_texte)
		for m in nb_mois:
			var mois_num := (mois0 - 1 + m) % 12 + 1
			var jm := _jours("%04d-%02d-01" % [annee + (mois0 - 1 + m) / 12, mois_num])
			var jm_suivant := _jours("%04d-%02d-01" % [annee + (mois0 + m) / 12, (mois0 + m) % 12 + 1]) if m < nb_mois - 1 else j1
			var x := (jm - j0) / (j1 - j0) * l
			var x_suivant := (jm_suivant - j0) / (j1 - j0) * l
			var xt := x + C.px(6)
			var mot: String = MOIS[mois_num - 1]
			var largeur_mot := police.get_string_size(mot, HORIZONTAL_ALIGNMENT_LEFT, -1, taille_texte).x
			if xt + largeur_mot > x_suivant - C.px(4):
				mot = mot.left(1).to_upper()
				largeur_mot = police.get_string_size(mot, HORIZONTAL_ALIGNMENT_LEFT, -1, taille_texte).x
			if xt + largeur_mot > x_suivant - C.px(2) or xt < fin_precedent + C.px(6): continue
			fin_precedent = xt + largeur_mot
			var rect := Rect2(xt, y_base - police.get_ascent(taille_texte), largeur_mot, haut_texte)
			rects.append({"rect": rect, "mois": mois_num, "debut": x, "fin": x_suivant, "mot": mot})
		piste_axe.set_meta("mois_rects", rects)
		return rects
	piste_axe.resized.connect(placer_mois)
	piste_axe.draw.connect(func():
		for e: Dictionary in placer_mois.call():
			piste_axe.draw_string(police, Vector2((e.rect as Rect2).position.x, haut_axe - C.px(8)), str(e.mot), HORIZONTAL_ALIGNMENT_LEFT, -1, taille_texte, Charte.IVOIRE_2))
	# Une ligne par compétition (plusieurs bandes sur la même ligne), les plus proches d'abord, sept au plus.
	var groupes := {}
	for s: Dictionary in bandes:
		if not groupes.has(s.libelle): groupes[s.libelle] = {"libelle": s.libelle, "couleur": s.couleur, "cle": s.cle, "segs": []}
		groupes[s.libelle].segs.append(s)
	var rows: Array = groupes.values()
	# Priorité : fenêtres en cours, puis à venir les plus proches, puis passées (la plus récente d'abord). Sept lignes au plus,
	# affichées dans l'ordre du calendrier ; la prochaine fenêtre n'est jamais masquée (voir « +N » plus bas).
	var j_today := _jours(today)
	for r: Dictionary in rows:
		var cle_prio := 3.0e6
		var prochaine_debut := 3.0e6
		for sg: Dictionary in r.segs:
			var du := _jours(str(sg["from"]))
			var au := _jours(str(sg.through))
			if du <= j_today and au >= j_today: cle_prio = minf(cle_prio, du - j_today)
			elif du > j_today:
				cle_prio = minf(cle_prio, 1.0e6 + du - j_today)
				prochaine_debut = minf(prochaine_debut, du)
			else: cle_prio = minf(cle_prio, 2.0e6 + j_today - au)
		r["prio"] = cle_prio
		r["debut_avenir"] = prochaine_debut
	rows.sort_custom(func(a: Dictionary, b: Dictionary): return float(a.prio) < float(b.prio))
	rows = rows.slice(0, 7)
	var prochaine_libelle := ""
	var prochaine_j := 3.0e6
	for i in rows.size():
		rows[i]["rang_prio"] = i
		if float(rows[i].debut_avenir) < prochaine_j:
			prochaine_j = float(rows[i].debut_avenir)
			prochaine_libelle = str(rows[i].libelle)
	panneau.set_meta("prochaine", prochaine_libelle)
	rows.sort_custom(func(a: Dictionary, b: Dictionary): return str(a.segs[0]["from"]) < str(b.segs[0]["from"]))
	var rangs_optionnels: Array = []
	var hauteur_rail := C.px(18)
	var pistes: Array[Control] = []
	var rangs: Array = []
	for ri in rows.size():
		var b: Dictionary = rows[ri]
		var rang := C.h(0)
		rang.name = "InternationalFriseRang_" + str(b.libelle).validate_node_name()
		rang.set_meta("libelle", str(b.libelle))
		if str(b.libelle) != prochaine_libelle:
			if int(b.rang_prio) >= 2: _optionnel(rang, 8.0 + int(b.rang_prio) * .01)
			elif int(b.rang_prio) == 1: _optionnel(rang, 4.0)
		rangs_optionnels.append(rang)
		col.add_child(rang)
		var etiquette := Button.new()
		etiquette.name = "InternationalFriseLien_" + str(b.libelle).validate_node_name()
		etiquette.flat = true
		etiquette.alignment = HORIZONTAL_ALIGNMENT_LEFT
		etiquette.text = str(b.libelle)
		etiquette.clip_text = true
		etiquette.icon = C.icon_texture("trophy", b.couleur)
		etiquette.add_theme_constant_override("icon_max_width", C.px(16))
		etiquette.add_theme_font_override("font", C.BOLD)
		# Le nom entier d'abord : la police rétrécit (jusqu'à 12, soit 11 px affichés en 720p) plutôt que de couper « Championnat des Hémisphères ».
		var corps_nom := maxi(C.plancher, C.px(20))
		var place_nom := float(gauche - marge_nom)
		while corps_nom > C.plancher and C.BOLD.get_string_size(str(b.libelle), HORIZONTAL_ALIGNMENT_LEFT, -1, corps_nom).x > place_nom: corps_nom -= 1
		# Au plancher de 12 px et colonne au plus large, un nom encore trop long perd « Coupe des ».
		if C.BOLD.get_string_size(etiquette.text, HORIZONTAL_ALIGNMENT_LEFT, -1, corps_nom).x > place_nom: etiquette.text = _court(etiquette.text)
		etiquette.add_theme_font_size_override("font_size", corps_nom)
		for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: etiquette.add_theme_color_override(etat, b.couleur)
		etiquette.custom_minimum_size = Vector2(gauche, hauteur)
		etiquette.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		etiquette.add_theme_stylebox_override("hover", C.box(Color(Charte.IVOIRE, .07), Color.TRANSPARENT, Charte.RAYON_PETIT, 4))
		etiquette.pressed.connect(func(): aller.call("editions"))
		rang.add_child(etiquette)
		var piste := Control.new()
		piste.custom_minimum_size = Vector2(10, hauteur)
		C.fill(piste)
		piste.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rang.add_child(piste)
		largeur_pistes.append(piste)
		piste.draw.connect(func():
			var l := piste.size.x
			var h := piste.size.y
			var rail := Rect2(0, h * .5 - hauteur_rail * .5, l, hauteur_rail)
			var rail_style := StyleBoxFlat.new()
			rail_style.bg_color = Charte.PANNEAU_3
			rail_style.set_corner_radius_all(hauteur_rail / 2)
			piste.draw_style_box(rail_style, rail)
			for s: Dictionary in b.segs:
				if _jours(str(s["from"])) >= j1 or _jours(str(s.through)) < j0: continue
				var x1 := clampf((_jours(str(s["from"])) - j0) / (j1 - j0), 0.0, 1.0) * l
				var x2 := clampf((_jours(str(s.through)) + 1.0 - j0) / (j1 - j0), 0.0, 1.0) * l
				var bande := StyleBoxFlat.new()
				bande.bg_color = b.couleur
				bande.set_corner_radius_all(hauteur_rail / 2)
				var largeur_bande := maxf(hauteur_rail, x2 - x1)
				piste.draw_style_box(bande, Rect2(x1, rail.position.y, largeur_bande, rail.size.y))
				var rayon := minf(C.px(3), hauteur_rail * .22)
				for d: Variant in s.matchs:
					var x := (_jours(str(d)) + .5 - j0) / (j1 - j0) * l
					# Le point reste entièrement dans la pastille, même pour un match au bord.
					var marge := hauteur_rail * .5
					if largeur_bande > marge * 2: x = clampf(x, x1 + marge, x1 + largeur_bande - marge)
					else: x = x1 + largeur_bande * .5
					piste.draw_circle(Vector2(x, h * .5), rayon, Charte.ENCRE)
			for m in nb_mois:
				var jm := _jours("%04d-%02d-01" % [annee + (mois0 - 1 + m) / 12, (mois0 - 1 + m) % 12 + 1])
				piste.draw_line(Vector2((jm - j0) / (j1 - j0) * l, 0), Vector2((jm - j0) / (j1 - j0) * l, h), Color(Charte.IVOIRE, .08), 1.0))
		pistes.append(piste)
		rangs.append(rang)
	# Le trait « aujourd'hui » est dessiné dans chaque piste (même abscisse) : un trait doré continu.
	for piste: Control in pistes + [piste_axe]:
		piste.draw.connect(func():
			var x := (jour_today - j0) / (j1 - j0) * piste.size.x
			# Sur l'axe, le trait reste sous les noms de mois : il ne touche jamais une étiquette.
			var y0: float = haut_axe - C.px(4) if piste == piste_axe else 0.0
			piste.draw_line(Vector2(x, y0), Vector2(x, piste.size.y), Charte.DORE, maxf(2.0, C.px(3))))
	for piste: Control in pistes + [piste_axe]: piste.resized.connect(piste.queue_redraw)
	plus_lignes.set_meta("lignes", rangs_optionnels)
	return panneau

## Mise à jour du « +N » de la frise : nombre de lignes masquées par l'ajustement de la colonne.
static func _maj_plus_frise(colonne: Control) -> void:
	for n: Node in colonne.find_children("InternationalFrisePlus", "Button", true, false):
		var b := n as Button
		var cachees := 0
		for r: Variant in b.get_meta("lignes", []):
			if is_instance_valid(r) and not (r as Control).visible: cachees += 1
		b.visible = cachees > 0
		b.text = "+%d" % cachees

## Petite fenêtre « toutes les lignes » de la frise : une bande datée par fenêtre, cliquable vers les éditions.
static func _fenetre_lignes_frise(app: Control, bandes: Array) -> void:
	var tries: Array = bandes.duplicate()
	tries.sort_custom(func(a: Dictionary, b: Dictionary): return str(a["from"]) < str(b["from"]))
	var lignes: Array = tries.map(func(b: Dictionary): return {"libelle": b.libelle, "couleur": b.couleur, "from": b["from"], "through": b.through, "nations": b.get("nations", []), "nom": b.cle})
	load("res://ui/selections_visuel.gd").fenetre_lignes(app, "FENÊTRES INTERNATIONALES", "InternationalFriseFenetreLigne_", lignes)

# ---------------------------------------------------------------- pressentis (si le moteur les fournit)

## Nom de compétition abrégé quand la place manque (12 px réels en 1280 × 720).
static func _court(nom: String) -> String:
	return nom.trim_prefix("Coupe des ").replace(" des ", " ")

static func _pressentis(app: Control, donnees: Dictionary) -> Control:
	var international: Dictionary = app.model.get("international", {})
	var liste: Variant = international.get("pressentis")
	if not liste is Array or liste.is_empty(): return null
	var squad: Array = app.model.get("squad", []) if app.model.get("squad") is Array else []
	var today: String = donnees.today
	# Petite fenêtre : carte compacte (un joueur par ligne basse) pour qu'elle tienne sous le calendrier.
	var dense := C.dense()
	var panneau := _optionnel(_panneau("InternationalPressentis", 8 if dense else 18), 5.0)
	var col := C.v(C.px(2 if C.dense() else 6))
	panneau.add_child(col)
	var ref_mois: String = str(liste[0].get("from", today)) if liste[0] is Dictionary else today
	var mois: String = MOIS_LONGS[clampi(ref_mois.substr(5, 2).to_int() - 1, 0, 11)] if ref_mois.length() >= 7 else ""
	var titre := _titre("PRESSENTIS POUR " + mois if not mois.is_empty() else "PRESSENTIS")
	if dense: titre.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(24)))
	col.add_child(titre)
	var chances := {"probable": ["▲ Probable", Charte.CONDITION, ""], "possible": ["Possible", PastillesClub.ORANGE, "hourglass"], "peu_probable": ["Peu probable", Charte.IVOIRE_2, "clock"]}
	var numero := 0
	for p: Variant in liste:
		if not p is Dictionary: continue
		var rang := C.h(12)
		rang.custom_minimum_size.y = C.px(30) if dense else maxi(25, C.px(C.reach(44)))
		if numero >= 1: _optionnel(rang, 9.0 + numero * .01)
		numero += 1
		col.add_child(rang)
		rang.add_child(_portrait(squad, str(p.get("playerId", "")), str(p.get("name", "")), 28 if dense else 40, p))
		var identite := C.v(0)
		C.fill(identite)
		identite.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rang.add_child(identite)
		identite.add_child(C.label(str(p.get("name", "—")) + ("  ·  " + str(p.get("pos", "")) if dense else ""), 22, Charte.IVOIRE, true, 700))
		if not dense: identite.add_child(C.label(str(p.get("pos", "")), 16, Charte.IVOIRE_2, false))
		rang.add_child(_drapeau(app, p.get("nation", ""), 30))
		var chance: Variant = chances.get(str(p.get("chance", "")))
		if chance != null: rang.add_child(_pastille(chance[0], chance[1], chance[2], 17))
		var semaines: Variant = p.get("absenceWeeks")
		var duree := "%d-%d sem." % [int(semaines[0]), int(semaines[1])] if semaines is Array and semaines.size() == 2 else "—"
		var d := C.label(duree, 20, Charte.IVOIRE, true, 700)
		d.custom_minimum_size.x = C.px(90)
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		rang.add_child(d)
	return panneau

# ---------------------------------------------------------------- calendrier international

static func _calendrier(app: Control, donnees: Dictionary, nombre: int) -> Control:
	var iv := _iv()
	var cadre := C.card("Le calendrier international")
	cadre.name = "InternationalUpcoming"
	var parent := C.content(cadre)
	var titre := parent.get_node("CardTitle") as Label
	titre.add_theme_font_override("font", Charte.TITRE_FICHE)
	var avenir: Array = donnees.avenir
	if avenir.is_empty():
		parent.add_child(PastillesClub.pastille("Aucune rencontre annoncée", PastillesClub.BLEU, "calendar", "", 20, "InternationalUpcomingNone"))
	var noms: Dictionary = donnees.names
	for index in mini(nombre, avenir.size()):
		var entree: Dictionary = avenir[index]
		var f: Dictionary = entree.fixture
		var bloc := C.v(C.px(2 if C.dense() else 4))
		bloc.name = "InternationalUpcomingBloc_%d" % index
		# Les rencontres au-delà des deux premières sont masquées proprement quand la place manque (jamais coupées).
		if index >= 3: _optionnel(bloc, 7.0 + index * .01)
		elif index == 2: _optionnel(bloc, 3.0)
		elif index == 1: _optionnel(bloc, 2.0)
		parent.add_child(bloc)
		var ligne := C.h(12)
		ligne.name = "InternationalUpcoming_%d" % index
		ligne.custom_minimum_size.y = maxi(25, C.px(C.reach(32 if C.dense() else 40)))
		bloc.add_child(load("res://ui/survol_ligne.gd").boite_rayee(ligne, index))
		var heure := _heure(f)
		var quand := _jj_mm(str(f.get("date", ""))) + (" · " + heure if not heure.is_empty() else "")
		var date := C.label(quand, 20, Charte.IVOIRE_2, true, 700)
		date.custom_minimum_size.x = C.px(130)
		ligne.add_child(date)
		var duel := C.h(8)
		C.fill(duel)
		duel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ligne.add_child(duel)
		var cotes: Array = []
		for cote: String in ["homeId", "awayId"]:
			var nid: Variant = f.get(cote)
			cotes.append(nid)
		for i in 2:
			if i == 1: duel.add_child(C.label("–", 22, Charte.IVOIRE_2, true, 700))
			var nid: Variant = cotes[i]
			if nid is String:
				duel.add_child(_drapeau(app, nid, 30))
				var nom := C.label(str(noms.get(nid, nid)), 24, Charte.IVOIRE, true, 700)
				duel.add_child(nom)
			else:
				duel.add_child(C.label("À déterminer", 22, Charte.IVOIRE_2, true, 700))
		var edition: Dictionary = entree.edition
		var couleur: Color = iv.couleur_competition(str(edition.get("id", "")) + " " + str(edition.get("name", "")))
		var competition := _sans_annee(str(edition.get("name", edition.get("id", ""))))
		ligne.add_child(_pastille(_court(competition) if C.dense() else competition, couleur, "trophy", 16))
		bloc.add_child(C.rule())
	return cadre

# ---------------------------------------------------------------- liste des sélections (option 2)

static func _etat_liste(app: Control) -> Dictionary:
	var etat: Dictionary = app.management_ui.get("selections_liste", {}) if app.management_ui.get("selections_liste") is Dictionary else {}
	app.management_ui.selections_liste = etat
	return etat

static func _liste(app: Control, donnees: Dictionary, defilante: bool) -> Control:
	var panneau := _panneau("InternationalSelectionsListe", 14)
	var col := C.v(8)
	panneau.add_child(col)
	var etat := _etat_liste(app)
	if not etat.has("tri"): etat.tri = "rang" if donnees.classement else "nation"
	if not etat.has("asc"): etat.asc = true
	if not etat.has("filtre"): etat.filtre = "all"
	if str(etat.tri) == "rang" and not donnees.classement: etat.tri = "nation"
	_remplir(app, col, donnees, defilante)
	return panneau

static func _comparer(cle: String, a: Dictionary, b: Dictionary, asc: bool) -> bool:
	var va: Variant
	var vb: Variant
	match cle:
		"rang":
			va = a.rank if int(a.rank) > 0 else null
			vb = b.rank if int(b.rank) > 0 else null
		"nation": va = a.name; vb = b.name
		"competition": va = a.competition if not str(a.competition).is_empty() else null; vb = b.competition if not str(b.competition).is_empty() else null
		"fenetre": va = a.debut if not str(a.debut).is_empty() else null; vb = b.debut if not str(b.debut).is_empty() else null
		"retour": va = a.retour if not str(a.retour).is_empty() else null; vb = b.retour if not str(b.retour).is_empty() else null
		"match": va = str(a.prochain.get("date", "")) if not a.prochain.is_empty() else null; vb = str(b.prochain.get("date", "")) if not b.prochain.is_empty() else null
		"joueurs": va = a.joueurs.size() if not a.joueurs.is_empty() else null; vb = b.joueurs.size() if not b.joueurs.is_empty() else null
	if va == null or vb == null:
		if va == null and vb == null: return str(a.name) < str(b.name)
		return vb == null
	if va == vb: return str(a.name) < str(b.name)
	return va < vb if asc else va > vb

static func _remplir(app: Control, col: VBoxContainer, donnees: Dictionary, defilante: bool) -> void:
	for enfant in col.get_children():
		col.remove_child(enfant)
		enfant.queue_free()
	var etat := _etat_liste(app)
	var iv := _iv()
	var colonne_ref: WeakRef = weakref(col)
	var app_ref: WeakRef = weakref(app)
	var reconstruire := func():
		var colonne := colonne_ref.get_ref() as VBoxContainer
		var application := app_ref.get_ref() as Control
		if colonne == null or application == null or not colonne.is_inside_tree(): return
		var focus := colonne.get_viewport().gui_get_focus_owner()
		var nom := str(focus.name) if focus != null and colonne.is_ancestor_of(focus) else ""
		_remplir(application, colonne, donnees, defilante)
		if not nom.is_empty():
			var bouton := colonne.find_child(nom, true, false) as Control
			if bouton != null and bouton.is_visible_in_tree(): bouton.grab_focus()
	var rafraichir := func():
		if not col.is_inside_tree(): return
		var trame := col.get_tree().process_frame
		if not trame.is_connected(reconstruire): trame.connect(reconstruire, CONNECT_ONE_SHOT)
	var lignes: Array = donnees.lignes
	# Filtres en pastilles.
	var filtres := HFlowContainer.new()
	filtres.name = "InternationalSelectionsFiltres"
	filtres.add_theme_constant_override("h_separation", C.px(8))
	filtres.add_theme_constant_override("v_separation", C.px(6))
	col.add_child(filtres)
	# Bascule « Sélections » / « Mes convoqués » (format B, 05/12/2026) : par défaut les convoqués s'il y en a.
	var mode := str(etat.get("mode", "convoques" if int(donnees.compte) > 0 else "selections"))
	for m: Array in [["selections", "Sélections  %d" % lignes.size()], ["convoques", "Mes convoqués  %d" % int(donnees.compte)]]:
		var choix: String = m[0]
		filtres.add_child(Groupes.bouton_mode(m[1], mode == choix, func():
			etat.mode = choix
			rafraichir.call(), "ConvocMode_" + choix))
	if mode == "convoques":
		Groupes.remplir_convoques(app, col, donnees.convoques, str(donnees.today))
		return
	var separateur := VSeparator.new()
	separateur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	filtres.add_child(separateur)
	var compte_avenir := 0
	var compte_encours := 0
	var compte_fin := 0
	for l: Dictionary in lignes:
		if l.etat == "avenir": compte_avenir += 1
		elif l.etat == "encours": compte_encours += 1
		elif l.etat == "terminee": compte_fin += 1
	var defs: Array = [["all", "Toutes", lignes.size(), "", Charte.IVOIRE]]
	for f: Dictionary in donnees.familles: defs.append(["c:" + str(f.cle), str(f.titre), int(f.n), "trophy", iv.couleur_competition(str(f.cle) + " " + str(f.titre))])
	defs.append(["encours", "En cours", compte_encours, "clock", Charte.CONDITION])
	defs.append(["avenir", "À venir", compte_avenir, "hourglass", PastillesClub.ORANGE])
	defs.append(["terminee", "Terminée", compte_fin, "check", Charte.IVOIRE_2])
	if str(etat.filtre) != "all" and not defs.any(func(d: Array): return str(d[0]) == str(etat.filtre) and int(d[2]) > 0): etat.filtre = "all"
	for d: Array in defs:
		if int(d[2]) == 0 and str(d[0]) != "all": continue
		var actif: bool = str(etat.filtre) == d[0]
		var b := Button.new()
		b.name = "SelectionsFiltre_" + str(d[0]).validate_node_name()
		b.text = "%s  %d" % [d[1], d[2]]
		b.custom_minimum_size.y = maxi(25, C.px(C.reach(36)))
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_font_override("font", C.BOLD)
		b.add_theme_font_size_override("font_size", maxi(14, C.px(20)))
		var couleur: Color = d[4]
		if not str(d[3]).is_empty(): b.icon = C.icon_texture(d[3], Charte.ENCRE if actif else couleur); b.add_theme_constant_override("icon_max_width", C.px(18))
		for s in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			var style := C.box(Charte.CREME if actif else Charte.PANNEAU_3, Color.TRANSPARENT, Charte.RAYON_PILULE, 6)
			style.content_margin_left = C.px(16); style.content_margin_right = C.px(16)
			style.content_margin_top = C.px(4); style.content_margin_bottom = C.px(4)
			if s == "hover" and not actif: style.bg_color = Charte.PANNEAU_3.lerp(Charte.CREME, .14)
			if s == "focus": style.draw_center = false; style.border_color = Charte.IVOIRE; style.set_border_width_all(2)
			b.add_theme_stylebox_override(s, style)
		for s in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: b.add_theme_color_override(s, Charte.ENCRE if actif else Charte.IVOIRE)
		b.pressed.connect(func():
			etat.filtre = d[0]
			rafraichir.call())
		filtres.add_child(b)
	# Classement mondial (si le moteur le fournit) : petite fenêtre visuelle, 114 lignes défilantes.
	var classement: Variant = app.model.get("international", {}).get("rankings")
	if classement is Array and not classement.is_empty():
		var mien := ""
		for r: Variant in classement:
			if r is Dictionary and str(r.get("nation", "")) == str(app.model.get("international", {}).get("nation", "—")): mien = " · n°%d" % int(r.get("rank", 0))
		var lien: Button = load("res://ui/selections_visuel.gd")._pilule("Classement mondial" + mien, Charte.MORAL, func(): _fenetre_classement(app, classement), "SelectionsClassementMondial", "globe", 20)
		lien.custom_minimum_size.y = maxi(25, C.px(C.reach(36)))
		filtres.add_child(lien)
	# En-têtes triables.
	var entete := PanelContainer.new()
	entete.add_theme_stylebox_override("panel", C.box(Charte.BANDEAU_ENTETE, Color.TRANSPARENT, Charte.RAYON_PETIT, 0))
	col.add_child(entete)
	var rangee_entete := C.h(8)
	rangee_entete.name = "InternationalSelectionsEntete"
	entete.add_child(rangee_entete)
	for c: Array in COLONNES:
		if c[0] == "rang" and not donnees.classement: continue
		var b := Button.new()
		b.name = "SelectionsTri_" + str(c[0])
		b.flat = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var actif: bool = str(etat.tri) == c[0]
		b.text = str(c[1]) + (" ▲" if etat.asc else " ▼") if actif else str(c[1])
		b.clip_text = true
		b.custom_minimum_size = Vector2(0, maxi(25, C.px(C.reach(30))))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_stretch_ratio = c[2]
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_font_override("font", C.BOLD)
		b.add_theme_font_size_override("font_size", maxi(13, C.px(16)))
		for s in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(s, Charte.IVOIRE if actif else Charte.IVOIRE_3)
		b.add_theme_stylebox_override("hover", C.box(Color(Charte.IVOIRE, .07), Color.TRANSPARENT, Charte.RAYON_PETIT, 2))
		b.pressed.connect(func():
			if etat.tri == c[0]: etat.asc = not etat.asc
			else:
				etat.tri = c[0]
				etat.asc = true
			rafraichir.call())
		rangee_entete.add_child(b)
	# Lignes filtrées et triées.
	var visibles: Array = []
	for l: Dictionary in lignes:
		var f := str(etat.filtre)
		if f == "all" or (f.begins_with("c:") and str(l.cle) == f.substr(2)) or (f == "avenir" and l.etat == "avenir") or (f == "encours" and l.etat == "encours") or (f == "terminee" and l.etat == "terminee"): visibles.append(l)
	visibles.sort_custom(func(a: Dictionary, b: Dictionary): return _comparer(str(etat.tri), a, b, bool(etat.asc)))
	var corps := C.v(0)
	corps.name = "InternationalSelectionsLignes"
	C.fill(corps)
	if defilante:
		var defile := ScrollContainer.new()
		defile.name = "SelectionsListeDefile"
		defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		defile.follow_focus = true
		G.fill(defile, true)
		defile.add_child(corps)
		col.add_child(defile)
	else:
		col.add_child(corps)
	for i in visibles.size(): corps.add_child(_ligne(app, visibles[i], i, donnees))

static func _cellule(ratio: float) -> HBoxContainer:
	var enveloppe := Control.new()
	enveloppe.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	enveloppe.size_flags_stretch_ratio = ratio
	enveloppe.custom_minimum_size.x = 0
	enveloppe.clip_contents = true
	enveloppe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var c := C.h(8)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	enveloppe.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.set_meta("enveloppe", enveloppe)
	return c

static func _texte_ligne(texte: String, couleur: Color = Charte.IVOIRE, taille: int = 21) -> Label:
	var l := C.label(texte, taille, couleur, true, 700)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l

static func _ligne(app: Control, l: Dictionary, index: int, donnees: Dictionary) -> Control:
	var iv := _iv()
	var bouton := Button.new()
	bouton.name = "SelectionLigne_" + str(l.id).validate_node_name()
	bouton.custom_minimum_size.y = maxi(25, C.px(C.reach(46)))
	bouton.accessibility_name = "Consulter la sélection · " + str(l.name)
	bouton.tooltip_text = bouton.accessibility_name
	bouton.pressed.connect(func(): app.navigation_controller.open_entity({"kind": "nation", "id": str(l.id)}))
	var rayure := Color(Charte.CREME, .045) if index % 2 == 0 else Color.TRANSPARENT
	SurvolLigne.appliquer(bouton, false, rayure)
	var rangee := C.h(8)
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bouton.add_child(rangee)
	rangee.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var squad: Array = app.model.get("squad", []) if app.model.get("squad") is Array else []
	var today: String = donnees.today
	for c: Array in COLONNES:
		if c[0] == "rang" and not donnees.classement: continue
		var cellule := _cellule(c[2])
		rangee.add_child(cellule.get_meta("enveloppe"))
		match str(c[0]):
			"rang":
				cellule.add_child(_texte_ligne(str(l.rank) if int(l.rank) > 0 else "—", Charte.IVOIRE_2, 22))
			"nation":
				cellule.add_child(_drapeau(app, l.id, 32))
				var nom_sel := _texte_ligne(str(l.name), Charte.IVOIRE, 25)
				nom_sel.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				C.fill(nom_sel)
				cellule.add_child(nom_sel)
			"competition":
				if str(l.competition).is_empty(): cellule.add_child(_texte_ligne("—", Charte.IVOIRE_2))
				else: cellule.add_child(_pastille(_sans_annee(str(l.competition)), iv.couleur_competition(str(l.cle) + " " + str(l.competition)), "", 18))
			"fenetre":
				match str(l.etat):
					"avenir": cellule.add_child(_pastille("À venir", PastillesClub.ORANGE, "hourglass", 17))
					"encours": cellule.add_child(_pastille("En cours", Charte.CONDITION, "clock", 17))
					"terminee": cellule.add_child(_pastille("Terminée", Charte.IVOIRE_2, "check", 17))
					_: cellule.add_child(_texte_ligne("—", Charte.IVOIRE_2))
			"retour":
				cellule.add_child(_texte_ligne(_jour_mois(str(l.retour)) if not str(l.retour).is_empty() else "—", Charte.IVOIRE if not str(l.retour).is_empty() else Charte.IVOIRE_2, 21))
			"match":
				if l.prochain.is_empty(): cellule.add_child(_texte_ligne("—", Charte.IVOIRE_2))
				else:
					var f: Dictionary = l.prochain
					var adversaire := str(f.get("awayId", "")) if str(f.get("homeId", "")) == str(l.id) else str(f.get("homeId", ""))
					var heure := _heure(f)
					cellule.add_child(_texte_ligne(_jj_mm(str(f.get("date", ""))) + (" · " + heure if not heure.is_empty() else ""), Charte.IVOIRE, 20))
					if not adversaire.is_empty():
						cellule.add_child(_drapeau(app, adversaire, 28))
						cellule.add_child(_texte_ligne(str(donnees.names.get(adversaire, adversaire)), Charte.IVOIRE, 20))
			"joueurs":
				if l.joueurs.is_empty(): cellule.add_child(_texte_ligne("—", Charte.IVOIRE_2))
				else:
					for i in mini(1, l.joueurs.size()):
						var p: Dictionary = l.joueurs[i]
						cellule.add_child(_portrait(squad, str(p.get("id", "")), str(p.get("name", "")), 30, p))
					cellule.add_child(_pastille("%d" % l.joueurs.size(), Charte.REPOS, "people", 15))
	return bouton

## Petite fenêtre du classement : chaque nation qui a une fiche l'ouvre ; `origine` (fiche d'où l'on vient) est mise en
## avant par un repère « ▶ », un contour et une teinte, et amenée à l'écran.
static func _fenetre_classement(app: Control, classement: Array, origine: String = "") -> void:
	var visuel: GDScript = load("res://ui/selections_visuel.gd")
	visuel.fenetre(app, "CLASSEMENT MONDIAL", "", Charte.MORAL, func(col: VBoxContainer):
		var defile := ScrollContainer.new()
		defile.name = "SelectionsClassementListe"
		defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		defile.custom_minimum_size = Vector2(0, C.px(560))
		col.add_child(defile)
		var lignes := C.v(0)
		C.fill(lignes)
		defile.add_child(lignes)
		var mise_en_avant: Control = null
		for r: Variant in classement:
			if not r is Dictionary: continue
			var nid := str(r.get("nation", ""))
			var courante := not origine.is_empty() and nid == origine
			var cadre := PanelContainer.new()
			var fond := C.box(Color(Charte.MORAL, .28) if courante else Color.TRANSPARENT, Color.TRANSPARENT, Charte.RAYON_PETIT, 0).duplicate() as StyleBoxFlat
			fond.shadow_size = 0
			fond.content_margin_left = C.px(8)
			fond.content_margin_right = C.px(8)
			if courante:
				fond.border_color = Charte.IVOIRE
				fond.set_border_width_all(2)
				mise_en_avant = cadre
			cadre.add_theme_stylebox_override("panel", fond)
			lignes.add_child(cadre)
			var ligne := C.h(12)
			ligne.custom_minimum_size.y = maxi(25, C.px(C.reach(40)))
			cadre.add_child(ligne)
			if not origine.is_empty():
				var repere := C.label("▶" if courante else "", 18, Charte.IVOIRE, true, 700)
				if courante: repere.name = "ClassementNationRepere"
				repere.custom_minimum_size.x = C.px(22)
				ligne.add_child(repere)
			var rang := C.label(str(int(r.get("rank", 0))), 22, Charte.IVOIRE_2, true, 700)
			rang.custom_minimum_size.x = C.px(52)
			ligne.add_child(rang)
			ligne.add_child(_drapeau_rang(app, r))
			var nom := C.label(str(r.get("name", r.get("nation", ""))), 22, Charte.IVOIRE if r.get("playable", false) == true else Charte.IVOIRE_2, true, 700)
			C.fill(nom)
			nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			ligne.add_child(nom)
			var points := C.label(("%.2f" % float(r.get("points", 0))).replace(".", ","), 22, Charte.IVOIRE, true, 700)
			points.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			ligne.add_child(points)
			# Sans fiche dans la partie (nation hors du jeu), la ligne reste une simple lecture.
			if not _iv().team_by_id(app.model, nid).is_empty():
				var lien := _plat(cadre, func(): visuel._ouvrir_nation(app, nid), "ClassementNation_" + nid.validate_node_name(), "Consulter la sélection · " + str(r.get("name", nid)))
				lien.tooltip_text = ""
		if mise_en_avant != null:
			(func():
				for k in 3: await app.get_tree().process_frame
				if is_instance_valid(defile) and is_instance_valid(mise_en_avant):
					defile.scroll_vertical = int(mise_en_avant.position.y - (defile.size.y - mise_en_avant.size.y) / 2.0)).call())

static func _drapeau_rang(app: Control, r: Dictionary) -> Control:
	var equipe: Dictionary = _iv().team_by_id(app.model, str(r.get("nation", "")))
	if equipe.is_empty(): equipe = {"flagCode": r.get("flag", "")}
	var d: Control = _iv().nation_badge(equipe, C.px(30))
	d.custom_minimum_size = Vector2(C.px(30), C.px(21))
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return d

static func _heure(f: Dictionary) -> String:
	var h: Variant = f.get("kickoffLocal")
	return h if h is String else ""
