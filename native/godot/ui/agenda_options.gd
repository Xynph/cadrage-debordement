extends RefCounted
## Agenda du calendrier : options à comparer (club : A ou B ; sélectionneur sans club : A, B ou C).
## TEMPORAIRE : la variable d'environnement CD_OPTION_AGENDA=A|B|C choisit la présentation (captures seulement) ;
## une fois l'option choisie par Léo, le sélecteur disparaît. Aucune donnée inventée : absent du moteur = rien affiché.
##   A : liste à lignes riches façon Compétitions › Calendrier (date + phase, écusson, lieu, compétition en couleur, résultat en pastille) ;
##   B : la page garde sa forme de carnet mais devient une liste groupée par mois (club) ou par compétition (sélection),
##       lignes « domicile · score · extérieur » et pastilles V / N / D ;
##   C : (sélectionneur) bandes datées par fenêtre de compétition, rencontres en pastilles cliquables, ligne « aujourd'hui ».
## Partout : un clic sur une ligne ouvre la petite fenêtre du match (anthracite), un clic sur l'adversaire ouvre sa fiche.

const Charte = preload("res://ui/charte.gd")
const C = preload("res://ui/immersive08/components.gd")
const P = preload("res://ui/immersive08/projection.gd")
const GameSkin = preload("res://ui/game_skin.gd")
const PastillesClub = preload("res://ui/immersive08/pastilles_club.gd")
const Visuel = preload("res://ui/selections_visuel.gd")
const SelVue = preload("res://ui/selections_vue.gd")
const SurvolLigne = preload("res://ui/survol_ligne.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
const ClubViews = preload("res://ui/club_views.gd")

const MOIS := ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]
const MOIS_LONGS := ["JANVIER", "FÉVRIER", "MARS", "AVRIL", "MAI", "JUIN", "JUILLET", "AOÛT", "SEPTEMBRE", "OCTOBRE", "NOVEMBRE", "DÉCEMBRE"]
const JOURS := ["dim.", "lun.", "mar.", "mer.", "jeu.", "ven.", "sam."]
const COULEURS_COMP := {
	"elite": Charte.CONDITION, "accession": Charte.MORAL, "prem": Charte.CONFIANCE, "urc": Charte.REPOS, "srp": Charte.CONFIANCE,
	"jlo-d1": Charte.REPOS, "jlo-d2": Charte.MORAL, "jlo-d1-d2": Charte.INTENSIF, "nationale": Charte.MORAL, "champ": Charte.MORAL,
	"champions": Charte.INTENSIF, "challenge": Color("d98aa6"), "access": Charte.INTENSIF, "access-nationale": Charte.INTENSIF,
}

static func option() -> String: return OS.get_environment("CD_OPTION_AGENDA")
static func _iv() -> GDScript: return load("res://ui/international_view.gd")

# ---------------------------------------------------------------- dates et petites pièces

static func _jour(iso: String) -> String:
	var p := iso.left(10).split("-")
	if p.size() != 3 or not p[1].is_valid_int(): return "—"
	var d: Dictionary = Time.get_datetime_dict_from_datetime_string(iso.left(10) + "T00:00:00", true)
	return "%s %d %s" % [JOURS[int(d.get("weekday", 0))], int(p[2]), MOIS[clampi(int(p[1]) - 1, 0, 11)]]

static func _jour_long(iso: String) -> String:
	var p := iso.left(10).split("-")
	if p.size() != 3 or not p[1].is_valid_int(): return "—"
	return "%s %s" % [_jour(iso), p[0]]

static func _mois_groupe(iso: String) -> String:
	var p := iso.left(10).split("-")
	if p.size() != 3 or not p[1].is_valid_int(): return "SANS DATE"
	return "%s %s" % [MOIS_LONGS[clampi(int(p[1]) - 1, 0, 11)], p[0]]

static func _jours_entre(a: String, b: String) -> int:
	return int(round((Time.get_unix_time_from_datetime_string(b.left(10) + "T00:00:00") - Time.get_unix_time_from_datetime_string(a.left(10) + "T00:00:00")) / 86400.0))

static func _t(texte: String, taille: int, couleur: Color = Charte.IVOIRE, poids: int = 700) -> Label:
	return Visuel._txt(texte, taille, couleur, poids)

static func _centrer(n: Control) -> Control:
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return n

## Rangée de cellules d'une ligne : marges gauche et droite seulement (la hauteur des cellules reste celle de la ligne).
static func _marges(rangee: Control) -> void:
	rangee.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rangee.offset_left = C.px(12)
	rangee.offset_right = -C.px(12)

static func _ignorer(n: Node) -> void:
	SelVue._ignorer(n)

## Pastille courte qui remplit sa cellule : le mot se coupe par « … » plutôt que de déborder.
static func _etiquette(texte: String, couleur: Color, icone: String = "", taille: int = 19) -> PanelContainer:
	var p := PanelContainer.new()
	var s := Visuel._boite(Charte.PANNEAU_3.lerp(couleur, .2), Color.TRANSPARENT, Charte.RAYON_PETIT, 4)
	s.content_margin_left = C.px(10); s.content_margin_right = C.px(10)
	p.add_theme_stylebox_override("panel", s)
	var r := C.h(6)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(r)
	if not icone.is_empty(): r.add_child(_centrer(C.icon(icone, taille, couleur)))
	var l := _t(texte, taille, couleur.lerp(Charte.IVOIRE, .2), 700)
	r.add_child(l)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

static func _couleur_code(code: String) -> Color:
	return {"V": Charte.GAIN, "D": Charte.PERTE, "N": Charte.IVOIRE_2}.get(code, Charte.IVOIRE_2)

static func _mot_code(code: String) -> String:
	return {"V": "Victoire", "D": "Défaite", "N": "Nul"}.get(code, "")

## Résultat : pastille V / N / D + score (de notre côté), ou « À jouer ».
static func _resultat(r: Dictionary, compact: bool = false, taille: int = 19, libre: bool = false) -> Control:
	var texte := ""
	var couleur := Charte.IVOIRE_2
	var icone := ""
	if str(r.code).is_empty() or str(r.code) == "—":
		if bool(r.joue): texte = str(r.score) if not str(r.score).is_empty() else "—"
		else:
			texte = "À jouer"
			icone = "hourglass"
			couleur = Charte.IVOIRE if bool(r.prochain) else Charte.IVOIRE_2
		return Visuel._puce(texte, couleur, icone, taille) if libre else _etiquette(texte, couleur, icone, taille)
	texte = str(r.code) if compact else "%s %s" % [r.code, r.score]
	var p: Control = Visuel._puce(texte, _couleur_code(str(r.code)), "", taille) if libre else _etiquette(texte, _couleur_code(str(r.code)), "", taille)
	p.accessibility_name = "%s · %s" % [_mot_code(str(r.code)), r.score]
	return p

static func _embleme(r: Dictionary, cote: Dictionary, largeur: int) -> Control:
	var w := C.px(largeur)
	var e: Control
	if str(r.genre) == "club":
		e = GameSkin.crest(cote.brut, w)
	else:
		e = _iv().nation_badge(cote.brut, w)
		e.custom_minimum_size = Vector2(w, w * .7)
	e.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	e.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return e

static func _cible(r: Dictionary, cote: Dictionary) -> Dictionary:
	return {"kind": "club" if str(r.genre) == "club" else "nation", "id": str(cote.id)}

static func _ouvrir_fiche(app: Control, r: Dictionary, cote: Dictionary) -> void:
	var cible := _cible(r, cote)
	if str(cible.id).is_empty() or not app.navigation_controller.entity_available(cible): return
	_fermer(app)
	app.navigation_controller.open_entity(cible)

static func _nom_lien(app: Control, r: Dictionary, cote: Dictionary, taille: int, couleur: Color = Charte.IVOIRE) -> Control:
	var disponible: bool = not str(cote.id).is_empty() and app.navigation_controller.entity_available(_cible(r, cote))
	if not disponible: return _t(str(cote.nom), taille, couleur, 700)
	var b := Button.new()
	b.name = "AgendaAdversaire_" + str(cote.id).validate_node_name()
	b.text = str(cote.nom)
	b.flat = true
	b.clip_text = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y = maxi(25, C.px(C.reach(36)))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", C.BOLD)
	b.add_theme_font_size_override("font_size", maxi(13, C.px(taille)))
	for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(etat, couleur)
	for st in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.add_theme_stylebox_override("focus", Visuel._boite(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_PETIT, 2))
	b.accessibility_name = "Ouvrir la fiche · " + str(cote.nom)
	b.tooltip_text = b.accessibility_name
	b.pressed.connect(_ouvrir_fiche.bind(app, r, cote))
	return b

static func _icone_lieu(genre: String, couleur: Color = Charte.IVOIRE_2, taille: int = 20) -> Control:
	return _centrer(C.icon(C.fixture_location_icon(genre), taille, couleur))

static func _mot_lieu(genre: String) -> String:
	return {"home": "Domicile", "away": "Extérieur", "neutral": "Neutre"}.get(genre, "")

# ---------------------------------------------------------------- données : club

static func _couleur_comp(cle: String) -> Color:
	return COULEURS_COMP[cle] if COULEURS_COMP.has(cle) else Visuel._couleur(cle)

static func _code_club(f: Dictionary, own: Variant) -> String:
	if not bool(f.get("played", false)): return ""
	var home: Dictionary = f.get("home", {})
	var away: Dictionary = f.get("away", {})
	var idx := 0 if home.get("id") == own else 1 if away.get("id") == own else -1
	if idx < 0: return "—"
	var score: Variant = f.get("score")
	if score is Array and (score as Array).size() == 2 and (score[0] is int or score[0] is float) and (score[1] is int or score[1] is float):
		if float(score[idx]) > float(score[1 - idx]): return "V"
		if float(score[idx]) < float(score[1 - idx]): return "D"
		var vainqueur: Variant = f.get("winner")
		if vainqueur != null: return "V" if vainqueur == own else "D"
		return "N"
	var gagnant: Variant = f.get("winner")
	if gagnant != null: return "V" if gagnant == own else "D"
	return "—"

static func _phase_club(f: Dictionary) -> String:
	var phase := str(f.get("phase", ""))
	var cid := str(f.get("competitionId", ""))
	if phase in ["league", "pool", ""]:
		var etiquette := str(f.get("label", ""))
		var n := ""
		if etiquette.begins_with("Journée "): n = "J" + etiquette.trim_prefix("Journée ")
		elif f.get("competitionRound") is int or f.get("competitionRound") is float: n = "J%d" % (int(f.get("competitionRound")) + 1)
		elif not etiquette.is_empty(): n = etiquette
		else: n = "Semaine %d" % (int(f.get("week", 0)) + 1)
		return n + (" · Poules" if phase == "pool" else "")
	if cid == "jlo-d1-d2" and (f.get("leg") is int or f.get("leg") is float): return "Manche %d" % int(f.get("leg"))
	if cid == "jlo-d1" and phase == "quarter": return "Barrage D1"
	return ClubViews.phase_name(phase)

static func _score_club(f: Dictionary, own: Variant) -> String:
	var score: Variant = f.get("score")
	if not (score is Array and (score as Array).size() == 2): return ""
	var home: Dictionary = f.get("home", {})
	var inverse: bool = home.get("id") != own and f.get("away", {}).get("id") == own
	var a: Variant = score[1] if inverse else score[0]
	var b: Variant = score[0] if inverse else score[1]
	return "%s – %s" % [GameSkin.n(a), GameSkin.n(b)]

static func _lieu_club(f: Dictionary) -> String:
	var venue: Variant = f.get("venue")
	if venue is Dictionary: venue = (venue as Dictionary).get("name")
	var texte: String = str(venue) if venue is String else ""
	if texte.to_lower() in ["home", "away", "neutral"]: texte = ""
	return texte

static func lignes_club(app: Control) -> Array:
	var modele: Dictionary = app.model
	var own: Variant = modele.get("club", {}).get("id")
	var meta: Dictionary = modele.get("meta", {})
	var fixtures: Array = modele.get("calendar", [])
	var prochaine := ""
	for f: Dictionary in fixtures:
		var d := str(f.get("date", ""))
		if not bool(f.get("played", false)) and not d.is_empty() and (prochaine.is_empty() or d < prochaine): prochaine = d
	var sortie: Array = []
	for f: Dictionary in fixtures:
		var home: Dictionary = f.get("home", {})
		var away: Dictionary = f.get("away", {})
		var domicile: bool = home.get("id") == own
		var cid := str(f.get("competitionId", ""))
		if cid.is_empty(): cid = str(meta.get("leagueId", ""))
		var d := str(f.get("date", ""))
		var genre := P.fixture_location_kind(f, own)
		var h: Dictionary = {"id": str(home.get("id", "")), "nom": GameSkin.club_name(home), "brut": home}
		var a: Dictionary = {"id": str(away.get("id", "")), "nom": GameSkin.club_name(away), "brut": away}
		sortie.append({
			"genre": "club", "id": str(f.get("id", "")), "iso": d, "heure": str(f.get("kickoffLocal", "")) if f.get("kickoffLocal") is String else "",
			"phase": _phase_club(f), "comp_cle": cid, "comp_nom": ClubViews.competition_name(cid, modele), "couleur": _couleur_comp(cid),
			"joue": bool(f.get("played", false)), "code": _code_club(f, own), "score": _score_club(f, own),
			"prochain": not bool(f.get("played", false)) and not d.is_empty() and d == prochaine and not sortie.any(func(x: Dictionary): return bool(x.prochain)),
			"lieu_genre": genre, "lieu": _lieu_club(f), "dom": h, "ext": a, "adv": a if domicile else h, "brut": f, "nous": own,
		})
	sortie.sort_custom(func(x: Dictionary, y: Dictionary): return str(x.iso) < str(y.iso) if str(x.iso) != str(y.iso) else str(x.id) < str(y.id))
	return sortie

# ---------------------------------------------------------------- données : sélection

static func _code_nation(res: Dictionary, domicile: bool) -> String:
	var nous := int(res.get("home" if domicile else "away", 0))
	var eux := int(res.get("away" if domicile else "home", 0))
	return "V" if nous > eux else "D" if nous < eux else "N"

static func lignes_nation(app: Control) -> Array:
	var iv := _iv()
	var international: Dictionary = app.model.get("international", {}) if app.model.get("international") is Dictionary else {}
	var noms: Dictionary = iv._team_names(international)
	var nation := str(international.get("nation", ""))
	var today: String = iv._today(app.model)
	var sortie: Array = []
	for edition: Dictionary in international.get("editions", []):
		var titre: String = iv._edition_title(edition, iv._edition_year(edition))
		var couleur: Color = iv.couleur_competition(str(edition.get("id", "")) + " " + str(edition.get("name", "")))
		for f: Dictionary in edition.get("fixtures", []):
			var hid := str(f.get("homeId", "")) if f.get("homeId") is String else ""
			var aid := str(f.get("awayId", "")) if f.get("awayId") is String else ""
			if hid != nation and aid != nation: continue
			var domicile := hid == nation
			var res: Variant = f.get("result")
			var joue := res is Dictionary
			var code := _code_nation(res, domicile) if joue else ""
			var score := ""
			if joue:
				var nous := int(res.get("home" if domicile else "away", 0))
				var eux := int(res.get("away" if domicile else "home", 0))
				score = "%s – %s" % [GameSkin.n(nous), GameSkin.n(eux)]
			var phase := str(f.get("phase", ""))
			var etiquette := "J%d" % int(f.get("round", 0)) if phase == "league" and f.get("round") != null else "Test" if phase == "test" else ClubViews.phase_name(phase)
			if f.get("pool") is String and not str(f.get("pool")).is_empty(): etiquette += " · Poule " + str(f.get("pool"))
			var genre := "neutral" if bool(f.get("neutralVenue", false)) else "home" if domicile else "away"
			var h: Dictionary = {"id": hid, "nom": str(noms.get(hid, hid)) if not hid.is_empty() else "À déterminer", "brut": iv.team_by_id(app.model, hid)}
			var a: Dictionary = {"id": aid, "nom": str(noms.get(aid, aid)) if not aid.is_empty() else "À déterminer", "brut": iv.team_by_id(app.model, aid)}
			sortie.append({
				"genre": "nation", "id": str(f.get("id", "")), "iso": str(f.get("date", "")), "heure": str(f.get("kickoffLocal", "")) if f.get("kickoffLocal") is String else "",
				"phase": etiquette, "comp_cle": str(edition.get("id", "")), "comp_nom": SelVue._sans_annee(titre), "couleur": couleur,
				"joue": joue, "code": code, "score": score, "prochain": false, "lieu_genre": genre, "lieu": str(f.get("venue", "")) if f.get("venue") is String else "",
				"dom": h, "ext": a, "adv": a if domicile else h, "brut": f, "nous": nation, "edition": edition,
			})
	sortie.sort_custom(func(x: Dictionary, y: Dictionary): return str(x.iso) < str(y.iso) if str(x.iso) != str(y.iso) else str(x.id) < str(y.id))
	for r: Dictionary in sortie:
		if not bool(r.joue) and str(r.iso) >= today:
			r.prochain = true
			break
	return sortie

static func _filtrer(app: Control, lignes: Array) -> Array:
	var f := str(Visuel._etat(app, "agenda").filtre)
	return lignes.filter(func(r: Dictionary): return f == "tous" or (f == "joues") == bool(r.joue))

# ---------------------------------------------------------------- pièces de page

static func _page(nom: String) -> VBoxContainer:
	var page := C.v(10)
	page.name = nom
	C.fill(page, true)
	return page

static func _barre(app: Control, lignes: Array, ajouts: Array) -> Control:
	var etat := Visuel._etat(app, "agenda")
	var joues := lignes.filter(func(r: Dictionary): return bool(r.joue)).size()
	var pastilles: Array = [
		Visuel._filtre_pastille(app, etat, "agenda", "tous", "Tous les matchs", lignes.size(), Charte.MORAL, "calendar"),
		Visuel._filtre_pastille(app, etat, "agenda", "avenir", "À jouer", lignes.size() - joues, Charte.INTENSIF, "hourglass"),
		Visuel._filtre_pastille(app, etat, "agenda", "joues", "Résultats", joues, Charte.GAIN, "check"),
	]
	pastilles.append_array(ajouts)
	var barre: Control = Visuel._barre_filtres(pastilles)
	barre.name = "AgendaFiltres"
	return barre

## Japon et Pacifique : date du prochain match et dossier de préparation (reprend le bandeau du carnet).
static func _bandeau_preparation(app: Control, lignes: Array) -> Array:
	var saison := preload("res://ui/immersive08/season_preparation.gd")
	var meta: Dictionary = app.model.get("meta", {})
	var japon: bool = saison.is_japan(meta)
	var prep: Dictionary = saison.data(meta) if japon or meta.get("leagueId") == "srp" else {}
	if prep.is_empty(): return []
	var sortie: Array = []
	var date := str(prep.get("nextDate", ""))
	if not date.is_empty():
		var p := Visuel._puce("Prochain match · " + _jour(date), Charte.IVOIRE, "calendar", 19)
		p.name = "AgendaProchain"
		_centrer(p)
		sortie.append(p)
	var b := Visuel._pilule("Dossier de préparation", Charte.REPOS, func(): app.Immersive.open_preparation(app, 0), "CalendarJapanPreparation" if japon else "CalendarPacificPreparation", "folder", 19)
	b.custom_minimum_size.y = maxi(25, C.px(C.reach(36)))
	sortie.append(b)
	return sortie

static func _liste_defilante(entetes: Control, lignes: VBoxContainer) -> Array:
	C.fill(lignes)
	var defile: ScrollContainer = Visuel._defilant(lignes)
	var colonne := C.v(0)
	C.fill(colonne, true)
	if entetes != null: colonne.add_child(entetes)
	colonne.add_child(defile)
	var cadre: PanelContainer = Visuel._habiller_liste(colonne)
	return [cadre, defile]

static func _montrer(app: Control, defile: ScrollContainer, ligne: Control) -> void:
	if ligne == null: return
	for i in 3: await app.get_tree().process_frame
	if is_instance_valid(defile) and is_instance_valid(ligne) and defile.is_inside_tree():
		defile.scroll_vertical = maxi(0, int(ligne.position.y) - C.px(4))

static func _vide(texte: String = "—") -> Control:
	return _t(texte, 22, Charte.IVOIRE_2, 600)

# ---------------------------------------------------------------- A : liste à lignes riches

const COL_A := [["DATE · PHASE", 2.3], ["ADVERSAIRE", 3.2], ["LIEU", 3.9], ["COMPÉTITION", 2.3], ["RÉSULTAT", 1.8]]

static func _entetes_a(app: Control) -> Control:
	var cols: Array = []
	for c: Array in COL_A: cols.append({"t": c[0], "k": "", "r": c[1]})
	return Visuel._entetes(app, {"tri": "", "asc": true}, cols)

static func _ligne_a(app: Control, r: Dictionary, index: int) -> Button:
	var b := Button.new()
	b.name = "AgendaLigne_" + str(r.id).validate_node_name()
	b.custom_minimum_size.y = maxi(25, C.px(C.reach(62)))
	b.accessibility_name = "%s · %s · %s" % [_jour_long(str(r.iso)), r.adv.nom, r.comp_nom]
	b.tooltip_text = b.accessibility_name
	b.set_meta("fixture_id", str(r.id))
	b.set_meta("joue", bool(r.joue))
	b.pressed.connect(_detail.bind(app, r))
	var fond := Charte.PANNEAU_3 if bool(r.prochain) else (Color(Charte.CREME, .045) if index % 2 == 0 else Color.TRANSPARENT)
	SurvolLigne.appliquer(b, false, fond)
	if bool(r.prochain):
		var repere := ColorRect.new()
		repere.color = Charte.IVOIRE
		repere.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(repere)
		repere.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
		repere.offset_right = maxf(3.0, C.px(4))
	var rangee := C.h(8)
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(rangee)
	_marges(rangee)
	# Date et phase
	var c: HBoxContainer = SelVue._cellule(COL_A[0][1])
	rangee.add_child(c.get_meta("enveloppe"))
	var v := C.v(0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	C.fill(v)
	_centrer(v)
	v.add_child(_t(_jour(str(r.iso)) + (" · " + str(r.heure) if not str(r.heure).is_empty() else ""), 21, Charte.IVOIRE, 700))
	v.add_child(_t(str(r.phase), 16, Charte.IVOIRE_3, 600))
	c.add_child(v)
	# Adversaire
	c = SelVue._cellule(COL_A[1][1])
	rangee.add_child(c.get_meta("enveloppe"))
	c.add_child(_embleme(r, r.adv, 34))
	c.add_child(_nom_lien(app, r, r.adv, 24))
	# Lieu
	c = SelVue._cellule(COL_A[2][1])
	rangee.add_child(c.get_meta("enveloppe"))
	c.add_child(_icone_lieu(str(r.lieu_genre)))
	var lieu := str(r.lieu) if not str(r.lieu).is_empty() else _mot_lieu(str(r.lieu_genre))
	var etiquette_lieu := _t(lieu, 19, Charte.IVOIRE_2, 600)
	etiquette_lieu.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	etiquette_lieu.max_lines_visible = 2
	c.add_child(etiquette_lieu)
	# Compétition
	c = SelVue._cellule(COL_A[3][1])
	rangee.add_child(c.get_meta("enveloppe"))
	c.add_child(_etiquette(str(r.comp_nom), r.couleur, "trophy", 18))
	# Résultat
	c = SelVue._cellule(COL_A[4][1])
	rangee.add_child(c.get_meta("enveloppe"))
	c.add_child(_resultat(r))
	return b

static func _page_a(app: Control, lignes: Array, ajouts: Array, nom: String) -> Control:
	var page := _page(nom)
	page.add_child(_barre(app, lignes, ajouts))
	var visibles := _filtrer(app, lignes)
	var corps := C.v(0)
	var liste := _liste_defilante(_entetes_a(app), corps)
	page.add_child(liste[0])
	var repere: Control = null
	var jouees: Array = []
	if visibles.is_empty(): corps.add_child(_vide())
	for i in visibles.size():
		var ligne := _ligne_a(app, visibles[i], i)
		corps.add_child(ligne)
		if bool(visibles[i].joue): jouees.append(ligne)
		if bool(visibles[i].prochain) and repere == null: repere = ligne
	# Défilement : les trois derniers résultats puis la prochaine rencontre.
	_montrer(app, liste[1], jouees[maxi(0, jouees.size() - 3)] if not jouees.is_empty() else repere)
	return page

# ---------------------------------------------------------------- B : carnet rhabillé en liste groupée

const COL_B := [["JOUR", 2.4], ["DOMICILE", 3.3], ["SCORE", 1.6], ["EXTÉRIEUR", 3.3], ["RÉSULTAT", 1.3]]

static func _entetes_b(app: Control) -> Control:
	var cols: Array = []
	for c: Array in COL_B: cols.append({"t": c[0], "k": "", "r": c[1]})
	return Visuel._entetes(app, {"tri": "", "asc": true}, cols)

static func _cote_b(app: Control, r: Dictionary, cote: Dictionary, droite: bool) -> Array:
	var nous: bool = str(cote.id) == str(r.nous)
	var nom := _t(str(cote.nom), 23, Charte.IVOIRE if nous else Charte.IVOIRE_2, 800 if nous else 600)
	if droite: nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return [nom, _embleme(r, cote, 32)]

static func _ligne_b(app: Control, r: Dictionary, index: int, par_competition: bool = false) -> Button:
	var b := Button.new()
	b.name = "AgendaLigne_" + str(r.id).validate_node_name()
	b.custom_minimum_size.y = maxi(25, C.px(C.reach(62)))
	b.accessibility_name = "%s · %s – %s · %s" % [_jour_long(str(r.iso)), r.dom.nom, r.ext.nom, r.comp_nom]
	b.tooltip_text = b.accessibility_name
	b.set_meta("fixture_id", str(r.id))
	b.set_meta("joue", bool(r.joue))
	b.pressed.connect(_detail.bind(app, r))
	SurvolLigne.appliquer(b, false, Charte.PANNEAU_3 if bool(r.prochain) else (Color(Charte.CREME, .045) if index % 2 == 0 else Color.TRANSPARENT))
	var rangee := C.h(8)
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(rangee)
	_marges(rangee)
	var c: HBoxContainer = SelVue._cellule(COL_B[0][1])
	rangee.add_child(c.get_meta("enveloppe"))
	var barre := ColorRect.new()
	barre.color = r.couleur
	barre.custom_minimum_size = Vector2(maxi(4, C.px(5)), C.px(34))
	barre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(_centrer(barre))
	var v := C.v(0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	C.fill(v)
	_centrer(v)
	v.add_child(_t(_jour(str(r.iso)), 21, Charte.IVOIRE, 700))
	v.add_child(_t(str(r.phase) if par_competition else "%s · %s" % [r.phase, r.comp_nom], 15, r.couleur.lerp(Charte.IVOIRE, .2), 600))
	c.add_child(v)
	c = SelVue._cellule(COL_B[1][1])
	rangee.add_child(c.get_meta("enveloppe"))
	var h := _cote_b(app, r, r.dom, true)
	c.add_child(h[0])
	c.add_child(h[1])
	c = SelVue._cellule(COL_B[2][1])
	rangee.add_child(c.get_meta("enveloppe"))
	var centre: Control
	if bool(r.joue):
		var score: Variant = (r.brut as Dictionary).get("score") if str(r.genre) == "club" else (r.brut as Dictionary).get("result")
		var sd := ""
		if str(r.genre) == "club" and score is Array and (score as Array).size() == 2: sd = "%s – %s" % [GameSkin.n(score[0]), GameSkin.n(score[1])]
		elif str(r.genre) == "nation" and score is Dictionary: sd = "%s – %s" % [GameSkin.n(int(score.get("home", 0))), GameSkin.n(int(score.get("away", 0)))]
		centre = _t(sd if not sd.is_empty() else "—", 24, Charte.IVOIRE, 800)
	else:
		centre = _t(str(r.heure) if not str(r.heure).is_empty() else "—", 22, Charte.IVOIRE_2, 700)
	centre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(centre)
	c = SelVue._cellule(COL_B[3][1])
	rangee.add_child(c.get_meta("enveloppe"))
	var e := _cote_b(app, r, r.ext, false)
	c.add_child(e[1])
	c.add_child(e[0])
	c = SelVue._cellule(COL_B[4][1])
	rangee.add_child(c.get_meta("enveloppe"))
	c.add_child(_resultat(r, true, 19, true))
	return b

static func _groupes_b(corps: VBoxContainer, app: Control, visibles: Array, par_competition: bool) -> Control:
	var compte := {}
	for r: Dictionary in visibles:
		var cle := str(r.comp_nom) if par_competition else _mois_groupe(str(r.iso))
		compte[cle] = int(compte.get(cle, 0)) + 1
	var dernier := ""
	var prochaine: Control = null  # troisième dernière rencontre jouée, sinon la prochaine : repère du défilement
	var jouees: Array = []
	var rang := 0
	for r: Dictionary in visibles:
		var cle := str(r.comp_nom) if par_competition else _mois_groupe(str(r.iso))
		if cle != dernier:
			dernier = cle
			rang = 0
			corps.add_child(Visuel._bandeau_groupe(cle.to_upper() if par_competition else cle, int(compte[cle]), r.couleur if par_competition else Charte.IVOIRE_2, "AgendaGroupe_" + cle.validate_node_name()))
		var ligne := _ligne_b(app, r, rang, par_competition)
		rang += 1
		corps.add_child(ligne)
		if bool(r.joue): jouees.append(ligne)
		if bool(r.prochain) and prochaine == null: prochaine = ligne
	return jouees[maxi(0, jouees.size() - 3)] if not jouees.is_empty() else prochaine

static func _page_b(app: Control, lignes: Array, ajouts: Array, nom: String, par_competition: bool, tete: Array = []) -> Control:
	var page := _page(nom)
	for t: Control in tete: page.add_child(t)
	page.add_child(_barre(app, lignes, ajouts))
	var visibles := _filtrer(app, lignes)
	var corps := C.v(0)
	var liste := _liste_defilante(_entetes_b(app), corps)
	page.add_child(liste[0])
	if visibles.is_empty(): corps.add_child(_vide())
	var prochaine: Control = _groupes_b(corps, app, visibles, par_competition)
	_montrer(app, liste[1], prochaine)
	return page

# ---------------------------------------------------------------- C : bandes datées par fenêtre (sélection)

## Fenêtres : rencontres d'une même compétition séparées de moins de 21 jours.
static func _fenetres(lignes: Array) -> Array:
	var fenetres: Array = []
	for r: Dictionary in lignes:
		var courante: Dictionary = fenetres.back() if not fenetres.is_empty() else {}
		if not courante.is_empty() and str(courante.cle) == str(r.comp_cle) and _jours_entre(str(courante.fin), str(r.iso)) <= 21:
			courante.rencontres.append(r)
			courante.fin = str(r.iso)
		else:
			fenetres.append({"cle": str(r.comp_cle), "nom": str(r.comp_nom), "couleur": r.couleur, "debut": str(r.iso), "fin": str(r.iso), "rencontres": [r]})
	return fenetres

static func _plage(a: String, b: String) -> String:
	var pa := a.left(10).split("-")
	var pb := b.left(10).split("-")
	if pa.size() != 3 or pb.size() != 3 or not pa[1].is_valid_int() or not pb[1].is_valid_int(): return "—"
	if a.left(10) == b.left(10): return "%d %s" % [int(pa[2]), MOIS[int(pa[1]) - 1]]
	if pa[1] == pb[1]: return "%d – %d %s" % [int(pa[2]), int(pb[2]), MOIS[int(pa[1]) - 1]]
	return "%d %s – %d %s" % [int(pa[2]), MOIS[int(pa[1]) - 1], int(pb[2]), MOIS[int(pb[1]) - 1]]

static func _pastille_match(app: Control, r: Dictionary) -> Button:
	var b := Button.new()
	b.name = "AgendaLigne_" + str(r.id).validate_node_name()
	b.set_meta("fixture_id", str(r.id))
	b.set_meta("joue", bool(r.joue))
	b.custom_minimum_size = Vector2(maxi(C.px(270), 225), maxi(25, C.px(C.reach(84))))
	b.accessibility_name = "%s · %s · %s" % [_jour_long(str(r.iso)), r.adv.nom, r.comp_nom]
	b.tooltip_text = b.accessibility_name
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var normal := Visuel._boite(Charte.PANNEAU_3 if bool(r.prochain) else Charte.PANNEAU_2, Charte.IVOIRE if bool(r.prochain) else Color.TRANSPARENT, Charte.RAYON_CARTE, 0)
	var survol: StyleBoxFlat = normal.duplicate()
	survol.bg_color = Charte.PANNEAU_3.lerp(r.couleur, .25)
	for etat in ["normal"]: b.add_theme_stylebox_override(etat, normal)
	for etat in ["hover", "pressed", "hover_pressed"]: b.add_theme_stylebox_override(etat, survol)
	b.add_theme_stylebox_override("focus", Visuel._boite(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_CARTE))
	b.pressed.connect(_detail.bind(app, r))
	var col := C.v(2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, C.px(10))
	var haut := C.h(8)
	haut.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(haut)
	haut.add_child(_t(_jour(str(r.iso)), 18, Charte.IVOIRE_2, 700))
	haut.add_child(_icone_lieu(str(r.lieu_genre), Charte.IVOIRE_2, 18))
	var p: Control
	if not bool(r.joue) and not str(r.heure).is_empty(): p = Visuel._puce(str(r.heure), Charte.IVOIRE if bool(r.prochain) else Charte.IVOIRE_2, "clock", 16)
	else: p = _resultat(r, false, 16, true)
	p.size_flags_horizontal = Control.SIZE_SHRINK_END
	haut.add_child(p)
	var bas := C.h(8)
	bas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(bas)
	bas.add_child(_embleme(r, r.adv, 30))
	bas.add_child(_t(str(r.adv.nom), 21, Charte.IVOIRE, 800))
	return b

static func _page_c(app: Control, lignes: Array, ajouts: Array) -> Control:
	var page := _page("InternationalCalendar")
	page.add_child(_barre(app, lignes, ajouts))
	var visibles := _filtrer(app, lignes)
	var corps := C.v(10)
	var liste := _liste_defilante(null, corps)
	page.add_child(liste[0])
	var today: String = _iv()._today(app.model)
	var fenetres := _fenetres(visibles)
	var aujourdhui_pose := false
	var prochaine: Control = null
	if fenetres.is_empty(): corps.add_child(_vide())
	for fen: Dictionary in fenetres:
		if not aujourdhui_pose and str(fen.fin) >= today and not today.is_empty():
			aujourdhui_pose = true
			var rep := C.h(10)
			rep.name = "AgendaAujourdhui"
			var barre := ColorRect.new()
			barre.color = Charte.DORE
			barre.custom_minimum_size = Vector2(0, maxf(2.0, C.px(3)))
			barre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			barre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			barre.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rep.add_child(Visuel._puce("Aujourd'hui · " + _jour(today), Charte.DORE, "flag", 19))
			rep.add_child(barre)
			corps.add_child(rep)
		var carte := PanelContainer.new()
		carte.name = "AgendaFenetre_" + str(fen.cle).validate_node_name() + "_" + str(fen.debut)
		carte.add_theme_stylebox_override("panel", Charte.ombrer(Visuel._boite(Charte.PANNEAU, Color.TRANSPARENT, Charte.RAYON_CARTE, 12), Charte.RAYON_CARTE))
		var col := C.v(8)
		carte.add_child(col)
		var tete := C.h(10)
		col.add_child(tete)
		var barre_c := ColorRect.new()
		barre_c.color = fen.couleur
		barre_c.custom_minimum_size = Vector2(maxi(4, C.px(5)), C.px(28))
		tete.add_child(_centrer(barre_c))
		var titre := _t(str(fen.nom), 26, Charte.IVOIRE, 800)
		titre.add_theme_font_override("font", Charte.TITRE_FICHE)
		tete.add_child(titre)
		tete.add_child(Visuel._puce(_plage(str(fen.debut), str(fen.fin)), fen.couleur, "calendar", 19))
		var etat := "À venir" if str(fen.debut) > today else "Terminée" if str(fen.fin) < today else "En cours"
		var couleur_etat: Color = Charte.INTENSIF if etat == "À venir" else Charte.IVOIRE_2 if etat == "Terminée" else Charte.CONDITION
		tete.add_child(Visuel._puce(etat, couleur_etat, "hourglass" if etat == "À venir" else "check" if etat == "Terminée" else "clock", 19))
		var flux := HFlowContainer.new()
		flux.add_theme_constant_override("h_separation", C.px(8))
		flux.add_theme_constant_override("v_separation", C.px(8))
		col.add_child(flux)
		for r: Dictionary in fen.rencontres:
			var m := _pastille_match(app, r)
			flux.add_child(m)
			if bool(r.prochain): prochaine = carte
		corps.add_child(carte)
	_montrer(app, liste[1], prochaine)
	return page

# ---------------------------------------------------------------- points d'entrée

static func club(app: Control, choix: String) -> Control:
	var lignes := lignes_club(app)
	var ajouts := _bandeau_preparation(app, lignes)
	var page: Control = _page_a(app, lignes, ajouts, "CarnetCalendar") if choix == "A" else _page_b(app, lignes, ajouts, "CarnetCalendar", false)
	Visuel.marquer(page)
	return page

static func nation(app: Control, choix: String) -> Control:
	var iv := _iv()
	var lignes := lignes_nation(app)
	var ajouts: Array = []
	var competitions := Visuel._pilule("Compétitions", Charte.CONFIANCE, func():
		app.management_ui.international_section = "editions"
		app._navigate("Sélections"), "InternationalCalendarCompetitions", "trophy", 19)
	competitions.custom_minimum_size.y = maxi(25, C.px(C.reach(36)))
	ajouts.append(competitions)
	if not iv._editable_fixture(app.model).is_empty() and not iv.Sheet.slots(app.model.get("international", {})).is_empty():
		var feuille := Visuel._pilule("Feuille de match", Charte.REPOS, func():
			app.management_ui.international_section = "sheet"
			app._navigate("Sélections"), "InternationalSheetOpen", "folder", 19)
		feuille.custom_minimum_size.y = maxi(25, C.px(C.reach(36)))
		ajouts.append(feuille)
	var tete: Array = []
	var page: Control
	match choix:
		"A": page = _page_a(app, lignes, ajouts, "InternationalCalendar")
		"B": page = _page_b(app, lignes, ajouts, "InternationalCalendar", true, _tete_nation(app, lignes))
		_: page = _page_c(app, lignes, ajouts)
	Visuel.marquer(page)
	return page

## B (sélection) : l'« aujourd'hui » et le « prochain match » de l'ancienne page, en une carte cliquable et une pastille de date.
static func _tete_nation(app: Control, lignes: Array) -> Array:
	var iv := _iv()
	var today: String = iv._today(app.model)
	var rang := C.h(10)
	rang.name = "AgendaCartes"
	var cartes: Array = []
	for r: Dictionary in lignes:
		if str(r.iso) == today:
			cartes.append(["AUJOURD'HUI", r, "InternationalTodayFixture"])
			break
	for r: Dictionary in lignes:
		if bool(r.prochain) and str(r.iso) != today:
			cartes.append(["PROCHAIN MATCH", r, "InternationalNextFixture"])
			break
	var date := Visuel._puce("Aujourd'hui · " + _jour(today), Charte.DORE, "flag", 20)
	date.name = "InternationalTodayFixture" if cartes.is_empty() or cartes[0][0] != "AUJOURD'HUI" else "InternationalTodayDate"
	_centrer(date)
	rang.add_child(date)
	for spec: Array in cartes:
		var r: Dictionary = spec[1]
		var carte := Button.new()
		carte.name = spec[2]
		carte.custom_minimum_size.y = maxi(25, C.px(C.reach(64)))
		carte.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		carte.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var normal := Charte.ombrer(Visuel._boite(Charte.PANNEAU, Color.TRANSPARENT, Charte.RAYON_CARTE, 12), Charte.RAYON_CARTE)
		var survol := Charte.ombrer(Visuel._boite(Charte.PANNEAU_2, Color.TRANSPARENT, Charte.RAYON_CARTE, 12), Charte.RAYON_CARTE)
		carte.add_theme_stylebox_override("normal", normal)
		for etat in ["hover", "pressed", "hover_pressed"]: carte.add_theme_stylebox_override(etat, survol)
		carte.add_theme_stylebox_override("focus", Visuel._boite(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_CARTE))
		var ligne := C.h(12)
		ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
		carte.add_child(ligne)
		ligne.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ligne.offset_left = C.px(16)
		ligne.offset_right = -C.px(16)
		ligne.add_child(_centrer(C.label(str(spec[0]), 18, Charte.IVOIRE_2, true, 800)))
		ligne.add_child(_centrer(C.label(_jour(str(r.iso)) + (" · " + str(r.heure) if not str(r.heure).is_empty() else ""), 20, Charte.IVOIRE, true, 700)))
		ligne.add_child(_embleme(r, r.dom, 36))
		ligne.add_child(_centrer(C.label("%s – %s" % [r.dom.nom, r.ext.nom], 26, Charte.IVOIRE, true, 800)))
		ligne.add_child(_embleme(r, r.ext, 36))
		if str(spec[0]) == "PROCHAIN MATCH":
			var jours := _jours_entre(today, str(r.iso))
			var j := Visuel._puce("J-%d" % jours, Charte.INTENSIF, "hourglass", 19)
			ligne.add_child(_centrer(j))
		carte.pressed.connect(_detail.bind(app, r))
		carte.accessibility_name = "%s · %s – %s" % [spec[0], r.dom.nom, r.ext.nom]
		carte.tooltip_text = carte.accessibility_name
		rang.add_child(carte)
	return [rang]

# ---------------------------------------------------------------- petite fenêtre du match (anthracite satiné)

static func _fermer(app: Control) -> void:
	var ancien := app.get_node_or_null("AgendaFenetre")
	if ancien != null:
		ancien.remove_from_group(PetiteFenetre.GROUPE)
		app.remove_child(ancien)
		ancien.queue_free()

static func _fenetre(app: Control, titre: String, couleur: Color, remplir: Callable) -> void:
	_fermer(app)
	var calque := Control.new()
	calque.name = "AgendaFenetre"
	calque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	app.add_child(calque)
	calque.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var voile := ColorRect.new()
	voile.name = "AgendaFenetreACote"
	voile.color = Color(0, 0, 0, .45)
	calque.add_child(voile)
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fermer := func(): _fermer(app)
	voile.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed: fermer.call())
	var centre := CenterContainer.new()
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	calque.add_child(centre)
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cadre := PanelContainer.new()
	cadre.name = "AgendaFenetreCadre"
	cadre.custom_minimum_size.x = maxi(C.px(820), 600)
	var satin = load("res://ui/contextual/match_menu_joueur.gd").style_satin(true)
	satin.set_content_margin_all(C.px(24))
	cadre.add_theme_stylebox_override("panel", satin)
	centre.add_child(cadre)
	var col := C.v(16)
	cadre.add_child(col)
	var tete := C.h(12)
	col.add_child(tete)
	var barre := ColorRect.new()
	barre.color = couleur
	barre.custom_minimum_size = Vector2(maxi(4, C.px(6)), C.px(34))
	tete.add_child(_centrer(barre))
	var t := _t(titre.to_upper(), 30, Charte.IVOIRE, 800)
	t.add_theme_font_override("font", Charte.TITRE_FICHE)
	tete.add_child(t)
	var croix := Visuel._pilule("✕", Charte.IVOIRE_2, fermer, "AgendaFenetreFermer", "", 20)
	croix.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tete.add_child(croix)
	remplir.call(col)
	Visuel.marquer(calque)
	PetiteFenetre.enregistrer(calque, fermer)

static func _cote_fenetre(app: Control, r: Dictionary, cote: Dictionary, rang: String) -> Control:
	var col := C.v(6)
	C.fill(col)
	var e := _embleme(r, cote, 72)
	e.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(e)
	var nom := _nom_lien(app, r, cote, 26)
	if nom is Button: (nom as Button).alignment = HORIZONTAL_ALIGNMENT_CENTER
	elif nom is Label: (nom as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(nom)
	if not rang.is_empty():
		var p := Visuel._puce(rang, Charte.MORAL, "trophy", 18)
		p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(p)
	return col

static func _rang_mondial(app: Control, id: String) -> String:
	var classement: Variant = app.model.get("international", {}).get("rankings")
	if not classement is Array: return ""
	for x: Variant in classement:
		if x is Dictionary and str(x.get("nation", "")) == id: return "N° %d mondial" % int(x.get("rank", 0))
	return ""

static func _detail(app: Control, r: Dictionary) -> void:
	_fenetre(app, str(r.comp_nom), r.couleur, func(col: VBoxContainer):
		var ligne := C.h(12)
		ligne.name = "AgendaDetailMatch"
		col.add_child(ligne)
		ligne.add_child(_cote_fenetre(app, r, r.dom, _rang_mondial(app, str(r.dom.id)) if str(r.genre) == "nation" else ""))
		var centre := C.v(4)
		centre.custom_minimum_size.x = C.px(190)
		ligne.add_child(_centrer(centre))
		if bool(r.joue):
			var brut: Dictionary = r.brut
			var sd := ""
			if str(r.genre) == "club":
				var s: Variant = brut.get("score")
				if s is Array and (s as Array).size() == 2: sd = "%s – %s" % [GameSkin.n(s[0]), GameSkin.n(s[1])]
			else:
				var res: Dictionary = brut.get("result", {})
				sd = "%s – %s" % [GameSkin.n(int(res.get("home", 0))), GameSkin.n(int(res.get("away", 0)))]
			var score := _t(sd if not sd.is_empty() else "—", 52, Charte.IVOIRE, 800)
			score.add_theme_font_override("font", Charte.TITRE_EXTRA_ITALIQUE)
			score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			centre.add_child(score)
		else:
			var vs := _t(_heure_ou_vs(r), 44, Charte.IVOIRE_2, 800)
			vs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			centre.add_child(vs)
		var res_p := _resultat(r, false, 22, true)
		res_p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		centre.add_child(res_p)
		ligne.add_child(_cote_fenetre(app, r, r.ext, _rang_mondial(app, str(r.ext.id)) if str(r.genre) == "nation" else ""))
		# Pastilles : date, lieu, phase, et ce que le moteur donne en plus.
		var flux := HFlowContainer.new()
		flux.name = "AgendaDetailPastilles"
		flux.add_theme_constant_override("h_separation", C.px(10))
		flux.add_theme_constant_override("v_separation", C.px(10))
		col.add_child(flux)
		flux.add_child(Visuel._puce(_jour_long(str(r.iso)) + (" · " + str(r.heure) if not str(r.heure).is_empty() else ""), Charte.IVOIRE, "calendar", 22))
		var lieu := str(r.lieu) if not str(r.lieu).is_empty() else ""
		var mot_lieu := _mot_lieu(str(r.lieu_genre))
		var texte_lieu := (lieu if not lieu.is_empty() else mot_lieu) + (" · " + mot_lieu if not lieu.is_empty() and not mot_lieu.is_empty() and str(r.lieu_genre) != "home" else "")
		if not texte_lieu.is_empty(): flux.add_child(Visuel._puce(texte_lieu, Charte.REPOS, C.fixture_location_icon(str(r.lieu_genre)), 22))
		flux.add_child(Visuel._puce(str(r.phase), r.couleur, "trophy", 22))
		var brut: Dictionary = r.brut
		if str(r.genre) == "club": _pastilles_club(flux, brut)
		else: _pastilles_nation(flux, brut)
		# Liens : la fiche adverse et la compétition.
		var liens := C.h(10)
		col.add_child(liens)
		if str(r.genre) == "club":
			var cible := {"kind": "competition", "id": str(r.comp_cle)}
			if app.navigation_controller.entity_available(cible):
				var k := Visuel._pilule("Classement", r.couleur, func():
					_fermer(app)
					app.navigation_controller.open_entity(cible), "AgendaDetailCompetition", "trophy", 20)
				k.custom_minimum_size.y = maxi(25, C.px(C.reach(40)))
				liens.add_child(k)
		else:
			var k := Visuel._pilule("Compétition", r.couleur, func():
				_fermer(app)
				app.management_ui.international_section = "editions"
				app._navigate("Sélections"), "AgendaDetailCompetition", "trophy", 20)
			k.custom_minimum_size.y = maxi(25, C.px(C.reach(40)))
			liens.add_child(k))

static func _heure_ou_vs(r: Dictionary) -> String:
	return str(r.heure) if not str(r.heure).is_empty() else "vs"

static func _pastilles_club(flux: HFlowContainer, f: Dictionary) -> void:
	var source := str(f.get("dateSource", ""))
	var mots := {"published": "Date publiée", "simulation-earliest-option": "Date retenue", "simulation-window": "Date prévue", "simulation-future-calendar": "Date prévue"}
	if mots.has(source): flux.add_child(Visuel._puce(str(mots[source]), Charte.IVOIRE_2, "check" if source == "published" else "hourglass", 20))
	var fenetre: Array = f.get("dateWindow", [])
	var options: Array = f.get("dateOptions", [])
	if fenetre.size() == 2: flux.add_child(Visuel._puce(_plage(str(fenetre[0]), str(fenetre[1])), Charte.INTENSIF, "calendar", 20))
	elif options.size() > 1: flux.add_child(Visuel._puce("%d dates possibles" % options.size(), Charte.INTENSIF, "calendar", 20))
	var gagnant: Variant = f.get("winner")
	var score: Variant = f.get("score")
	if gagnant != null and score is Array and (score as Array).size() == 2 and score[0] == score[1]:
		var nom := GameSkin.club_name(f.get("home", {})) if f.get("home", {}).get("id") == gagnant else GameSkin.club_name(f.get("away", {}))
		flux.add_child(Visuel._puce("Qualifié · " + nom, Charte.GAIN, "check", 20))

static func _pastilles_nation(flux: HFlowContainer, f: Dictionary) -> void:
	var res: Variant = f.get("result")
	if res is Dictionary and res.get("homeTries") != null and res.get("awayTries") != null:
		flux.add_child(Visuel._puce("Essais %d – %d" % [int(res.homeTries), int(res.awayTries)], Charte.CONDITION, "ball", 20))
