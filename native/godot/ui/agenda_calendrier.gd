extends RefCounted
## Agenda du calendrier hors Compétitions › Calendrier (choix de Léo du 01/12/2026). Aucune donnée inventée : absent du moteur = rien affiché.
##   Club (fenêtres < 1920x1080 ; nationale/champ : < 1280x720 seulement) : liste groupée par mois,
##     lignes « domicile · score · extérieur », barre de couleur par compétition et pastilles V / N / D ;
##   Sélectionneur sans club : liste des matchs (titres d'année, repère « Aujourd'hui »), prochain match et compétitions à côté.
## Partout : un clic sur une ligne ouvre la petite fenêtre du match (anthracite), un clic sur l'adversaire ouvre sa fiche.

const Charte = preload("res://ui/charte.gd")
const C = preload("res://ui/immersive08/components.gd")
const P = preload("res://ui/immersive08/projection.gd")
const GameSkin = preload("res://ui/game_skin.gd")
const Visuel = preload("res://ui/selections_visuel.gd")
const SelVue = preload("res://ui/selections_vue.gd")
const SurvolLigne = preload("res://ui/survol_ligne.gd")
const FenetreRencontre = preload("res://ui/fenetre_rencontre.gd")
const ClubViews = preload("res://ui/club_views.gd")
const CompetitionTag = preload("res://ui/competition_tag.gd")
const Amicaux = preload("res://ui/amicaux.gd")
const Ferme = preload("res://ui/ferme.gd")

const MOIS := ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]
const MOIS_LONGS := ["JANVIER", "FÉVRIER", "MARS", "AVRIL", "MAI", "JUIN", "JUILLET", "AOÛT", "SEPTEMBRE", "OCTOBRE", "NOVEMBRE", "DÉCEMBRE"]
const JOURS := ["dim.", "lun.", "mar.", "mer.", "jeu.", "ven.", "sam."]
const COULEURS_COMP := {
	"elite": Charte.CONDITION, "accession": Charte.MORAL, "prem": Charte.CONFIANCE, "urc": Charte.REPOS, "srp": Charte.CONFIANCE,
	"jlo-d1": Charte.REPOS, "jlo-d2": Charte.MORAL, "jlo-d1-d2": Charte.INTENSIF, "nationale": Charte.MORAL, "champ": Charte.MORAL,
	"champions": Charte.INTENSIF, "challenge": Color("d98aa6"), "access": Charte.INTENSIF, "access-nationale": Charte.INTENSIF,
}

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

## Compétition : logo + nom écrits dans la couleur de la compétition (source unique des identités), `prefixe` (« J7 · ») dans la même couleur.
## Repli : id inconnu = icône trophée et texte clair.
static func _comp_ligne(app: Control, cle: String, nom: String, prefixe: String, taille: int, poids: int, nom_noeud: String, rogner: bool = true) -> Control:
	var ligne := C.h(6)
	ligne.name = nom_noeud
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cote := maxi(18, C.px(int(taille * 1.5)))
	var texture := CompetitionTag.logo(cle, app.model)
	var image: Control
	if texture != null:
		var vignette := TextureRect.new()
		vignette.texture = texture
		vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		vignette.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		vignette.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
		image = vignette
	else:
		image = C.icon("trophy", cote, Charte.IVOIRE_2)
	image.name = "CompetitionTagLogo"
	image.custom_minimum_size = Vector2(cote, cote)
	image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(image)
	var texte := _t(prefixe + nom, taille, CompetitionTag.couleur(cle, app.model), poids)
	texte.name = "CompetitionTagName"
	texte.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if rogner:
		texte.clip_text = true
		texte.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ligne.add_child(texte)
	ligne.set_meta("competition_id", cle)
	ligne.set_meta("couleur", CompetitionTag.couleur(cle, app.model))
	return ligne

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

static func _couleur_code(code: String) -> Color:
	return {"V": Charte.GAIN, "D": Charte.PERTE, "N": Charte.IVOIRE_2}.get(code, Charte.IVOIRE_2)

static func _mot_code(code: String) -> String:
	return {"V": "Victoire", "D": "Défaite", "N": "Nul"}.get(code, "")

## Résultat : pastille V / N / D + score (de notre côté), ou « À jouer ».
static func _resultat(r: Dictionary, compact: bool = false, taille: int = 19) -> Control:
	var texte := ""
	var couleur := Charte.IVOIRE_2
	var icone := ""
	if str(r.code).is_empty() or str(r.code) == "—":
		if bool(r.joue): texte = str(r.score) if not str(r.score).is_empty() else "—"
		else:
			texte = "À jouer"
			icone = "hourglass"
			couleur = Charte.IVOIRE if bool(r.prochain) else Charte.IVOIRE_2
		return Visuel._puce(texte, couleur, icone, taille)
	texte = str(r.code) if compact else "%s %s" % [r.code, r.score]
	var p: Control = Visuel._puce(texte, _couleur_code(str(r.code)), "", taille)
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

static func _icone_lieu(genre: String, couleur: Color = Charte.IVOIRE_2, taille: int = 20) -> Control:
	return _centrer(C.icon(C.fixture_location_icon(genre), taille, couleur))

static func _mot_lieu(genre: String) -> String:
	return {"home": "Domicile", "away": "Extérieur", "neutral": "Neutre"}.get(genre, "")

# ---------------------------------------------------------------- données : club

## Couleur de la compétition : celle de la source unique (identités du modèle), sinon l'ancienne table (à retirer au lot C2).
static func _couleur_comp(cle: String, model: Dictionary = {}) -> Color:
	if bool(CompetitionTag.identite(cle, model).connu): return CompetitionTag.couleur(cle, model)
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
	if cid == "amical": return "%d/%d" % [int(f.get("numero", 1)), int(f.get("total", 1))]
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
	var fixtures: Array = Amicaux.avec(modele, modele.get("calendar", []))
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
			"phase": _phase_club(f), "comp_cle": cid, "comp_nom": CompetitionTag.texte(cid, modele) if cid == "amical" else ClubViews.competition_name(cid, modele), "couleur": _couleur_comp(cid, modele),
			"joue": bool(f.get("played", false)), "code": _code_club(f, own), "score": _score_club(f, own),
			"prochain": not bool(f.get("played", false)) and not d.is_empty() and d == prochaine and not sortie.any(func(x: Dictionary): return bool(x.prochain)),
			"lieu_genre": genre, "lieu": _lieu_club(f), "dom": h, "ext": a, "adv": a if domicile else h, "brut": f, "nous": own,
		})
	sortie.sort_custom(func(x: Dictionary, y: Dictionary): return str(x.iso) < str(y.iso) if str(x.iso) != str(y.iso) else str(x.id) < str(y.id))
	return sortie

# ---------------------------------------------------------------- données : sélection

static func _code_nation(res: Dictionary, domicile: bool, nation: String) -> String:
	var gagnant: Variant = res.get("winnerId")
	if gagnant != null: return "V" if gagnant == nation else "D"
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
		for f: Dictionary in edition.get("fixtures", []):
			var hid := str(f.get("homeId", "")) if f.get("homeId") is String else ""
			var aid := str(f.get("awayId", "")) if f.get("awayId") is String else ""
			if hid != nation and aid != nation: continue
			sortie.append(ligne_rencontre(app, edition, f, noms, nation))
	sortie.sort_custom(func(x: Dictionary, y: Dictionary): return str(x.iso) < str(y.iso) if str(x.iso) != str(y.iso) else str(x.id) < str(y.id))
	for r: Dictionary in sortie:
		if not bool(r.joue) and str(r.iso) >= today:
			r.prochain = true
			break
	return sortie

## Une rencontre d'une édition internationale, au format des lignes de l'agenda (petite fenêtre du match comprise).
## Rencontre sans la nation gérée : pas de V / N / D, score lu domicile – extérieur.
static func ligne_rencontre(app: Control, edition: Dictionary, f: Dictionary, noms: Dictionary, nation: String) -> Dictionary:
	var iv := _iv()
	var titre: String = iv._edition_title(edition, iv._edition_year(edition))
	var couleur: Color = _couleur_comp(str(edition.get("id", "")), app.model) if bool(CompetitionTag.identite(str(edition.get("id", "")), app.model).connu) else iv.couleur_competition(str(edition.get("id", "")) + " " + str(edition.get("name", "")))
	var hid := str(f.get("homeId", "")) if f.get("homeId") is String else ""
	var aid := str(f.get("awayId", "")) if f.get("awayId") is String else ""
	var a_nous := hid == nation or aid == nation
	var domicile := hid == nation or not a_nous
	var res: Variant = f.get("result")
	var joue := res is Dictionary
	var code := _code_nation(res, domicile, nation) if joue and a_nous else ""
	var score := ""
	if joue:
		var nous := int(res.get("home" if domicile else "away", 0))
		var eux := int(res.get("away" if domicile else "home", 0))
		score = "%s – %s" % [GameSkin.n(nous), GameSkin.n(eux)]
	var phase := str(f.get("phase", ""))
	var etiquette := "J%d" % int(f.get("round", 0)) if phase == "league" and f.get("round") != null else "Test" if phase == "test" else ClubViews.phase_name(phase)
	if f.get("pool") is String and not str(f.get("pool")).is_empty(): etiquette += " · " + load("res://ui/selections_classement.gd").nom_poule(str(f.get("pool")))
	var genre := "neutral" if bool(f.get("neutralVenue", false)) else "home" if domicile else "away"
	var h: Dictionary = {"id": hid, "nom": str(noms.get(hid, hid)) if not hid.is_empty() else "À déterminer", "brut": iv.team_by_id(app.model, hid)}
	var a: Dictionary = {"id": aid, "nom": str(noms.get(aid, aid)) if not aid.is_empty() else "À déterminer", "brut": iv.team_by_id(app.model, aid)}
	return {
		"genre": "nation", "id": str(f.get("id", "")), "iso": str(f.get("date", "")), "heure": str(f.get("kickoffLocal", "")) if f.get("kickoffLocal") is String else "",
		"phase": etiquette, "comp_cle": str(edition.get("id", "")), "comp_nom": SelVue._sans_annee(titre), "couleur": couleur,
		"joue": joue, "code": code, "score": score, "prochain": false, "lieu_genre": genre, "lieu": str(f.get("venue", "")) if f.get("venue") is String else "",
		"dom": h, "ext": a, "adv": a if domicile else h, "brut": f, "nous": nation, "edition": edition,
	}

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

# ---------------------------------------------------------------- club : carnet rhabillé en liste groupée par mois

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

static func _ligne_b(app: Control, r: Dictionary, index: int) -> Button:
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
	var date := _t(_jour(str(r.iso)), 21, Charte.IVOIRE, 700)
	date.name = "CalendarFixtureDate"
	v.add_child(date)
	v.add_child(_comp_ligne(app, str(r.comp_cle), str(r.comp_nom), str(r.phase) + " · ", 15, 700, "AgendaCompetition"))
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
		var score: Variant = (r.brut as Dictionary).get("score")
		var sd := ""
		if score is Array and (score as Array).size() == 2: sd = "%s – %s" % [GameSkin.n(score[0]), GameSkin.n(score[1])]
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
	c.add_child(_resultat(r, true, 19))
	return b

static func _groupes_b(corps: VBoxContainer, app: Control, visibles: Array) -> Control:
	var compte := {}
	for r: Dictionary in visibles:
		var cle := _mois_groupe(str(r.iso))
		compte[cle] = int(compte.get(cle, 0)) + 1
	var dernier := ""
	var prochaine: Control = null  # troisième dernière rencontre jouée, sinon la prochaine : repère du défilement
	var jouees: Array = []
	var rang := 0
	var bandeau: Control = null
	for r: Dictionary in visibles:
		var cle := _mois_groupe(str(r.iso))
		if cle != dernier:
			dernier = cle
			rang = 0
			bandeau = Visuel._bandeau_groupe(cle, int(compte[cle]), Charte.IVOIRE_2, "AgendaGroupe_" + cle.validate_node_name())
			corps.add_child(bandeau)
		var ligne := _ligne_b(app, r, rang)
		ligne.set_meta("bandeau", bandeau)
		rang += 1
		corps.add_child(ligne)
		if bool(r.joue): jouees.append(ligne)
		if bool(r.prochain) and prochaine == null: prochaine = ligne
	var cible: Control = jouees[maxi(0, jouees.size() - 3)] if not jouees.is_empty() else prochaine
	# Défilement jusqu'au bandeau du mois de la ligne visée : la première ligne visible garde toujours son mois.
	return cible.get_meta("bandeau") if cible != null and cible.get_meta("bandeau") != null else cible

static func _page_b(app: Control, lignes: Array, ajouts: Array) -> Control:
	var page := _page("CarnetCalendar")
	page.add_child(_barre(app, lignes, ajouts))
	var visibles := _filtrer(app, lignes)
	var corps := C.v(0)
	var liste := _liste_defilante(_entetes_b(app), corps)
	liste[1].name = "CalendarScroll"
	page.add_child(liste[0])
	if visibles.is_empty(): corps.add_child(_vide())
	var prochaine: Control = _groupes_b(corps, app, visibles)
	_montrer(app, liste[1], prochaine)
	return page

# ---------------------------------------------------------------- sélectionneur : la liste des matchs (choix A du 07/12/2026)

const COL_A := [["DATE", 1.3], ["HEURE", .75], ["", .4], ["ADVERSAIRE · RANG MONDIAL", 3.0], ["COMPÉTITION", 2.8], ["LIEU", 1.35], ["RÉSULTAT", 1.25]]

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

## Plage d'une fenêtre avec son année (les deux années si elle passe le 1er janvier).
static func _plage_annee(a: String, b: String) -> String:
	var texte := _plage(a, b)
	if texte == "—": return texte
	if a.left(4) == b.left(4): return texte + " " + b.left(4)
	return "%s %s – %s %s" % [_plage(a, a), a.left(4), _plage(b, b), b.left(4)]

static func _ordinal(rang: int) -> String:
	return "1er" if rang == 1 else "%de" % rang

## Rang mondial court (« 8e »), vide quand le moteur n'en publie pas.
static func _rang_court(app: Control, id: String) -> String:
	var classement: Variant = app.model.get("international", {}).get("rankings")
	if not classement is Array: return ""
	for x: Variant in classement:
		if x is Dictionary and str(x.get("nation", "")) == id and int(x.get("rank", 0)) > 0: return _ordinal(int(x.get("rank", 0)))
	return ""

static func _etat_fenetre(fen: Dictionary, today: String) -> Array:
	if str(fen.debut) > today: return ["À venir", Charte.INTENSIF]
	if str(fen.fin) < today: return ["Terminée", Charte.GAIN]
	return ["En cours", Charte.MORAL]

static func _couleur_lieu(genre: String) -> Color:
	return {"home": Charte.DORE, "neutral": Charte.MORAL}.get(genre, Charte.IVOIRE_2)

static func _mot_lieu_liste(genre: String) -> String:
	return "Terrain neutre" if genre == "neutral" else _mot_lieu(genre)

## Compétition de la ligne : pastille teintée (logo + nom dans la couleur de la compétition).
static func _pastille_comp(app: Control, r: Dictionary) -> Control:
	var p := PanelContainer.new()
	var s := Visuel._boite(Charte.PANNEAU_2.lerp(r.couleur, .14), Color.TRANSPARENT, Charte.RAYON_PETIT, 3)
	s.content_margin_left = C.px(12); s.content_margin_right = C.px(12)
	p.add_theme_stylebox_override("panel", s)
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ligne := _comp_ligne(app, str(r.comp_cle), str(r.comp_nom), "", 18, 700, "AgendaCompetition", false)
	var nom := ligne.get_node("CompetitionTagName") as Label
	nom.add_theme_color_override("font_color", CompetitionTag.lisible(r.couleur))
	nom.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	p.add_child(ligne)
	return p

static func _entetes_a(app: Control) -> Control:
	var cols: Array = []
	for c: Array in COL_A: cols.append({"t": c[0], "k": "", "r": c[1]})
	var bande: Control = Visuel._entetes(app, {"tri": "", "asc": true}, cols)
	var rang := bande.get_child(0)
	(rang.get_child(rang.get_child_count() - 1).get_child(0) as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return bande

static func _cellule_a(rangee: Control, index: int) -> HBoxContainer:
	var c: HBoxContainer = SelVue._cellule(COL_A[index][1])
	rangee.add_child(c.get_meta("enveloppe"))
	return c

## Résultat de la liste : pastille pleine V / D / N (texte sombre), sinon la pastille commune.
static func _resultat_liste(r: Dictionary) -> Control:
	if str(r.code) not in ["V", "N", "D"]: return _resultat(r, false, 18)
	var p := PanelContainer.new()
	var s := Visuel._boite(_couleur_code(str(r.code)), Color.TRANSPARENT, Charte.RAYON_PILULE, 3)
	s.content_margin_left = C.px(16); s.content_margin_right = C.px(16)
	p.add_theme_stylebox_override("panel", s)
	p.add_child(C.label("%s · %s" % [r.code, r.score], 19, Charte.PANNEAU, true, 800))
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.accessibility_name = "%s · %s" % [_mot_code(str(r.code)), r.score]
	return p

static func _ligne_a(app: Control, r: Dictionary, index: int, nom_noeud: String) -> Button:
	var b := Button.new()
	b.name = nom_noeud if not nom_noeud.is_empty() else "AgendaLigne_" + str(r.id).validate_node_name()
	b.custom_minimum_size.y = maxi(25, C.px(C.reach(55)))
	b.accessibility_name = "%s · %s · %s" % [_jour_long(str(r.iso)), r.adv.nom, r.comp_nom]
	b.tooltip_text = b.accessibility_name
	b.set_meta("fixture_id", str(r.id))
	b.set_meta("joue", bool(r.joue))
	b.pressed.connect(_detail.bind(app, r))
	SurvolLigne.appliquer(b, false, Charte.PANNEAU_3 if bool(r.prochain) else (Color(Charte.CREME, .045) if index % 2 == 0 else Color.TRANSPARENT))
	var rangee := C.h(8)
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(rangee)
	_marges(rangee)
	var c := _cellule_a(rangee, 0)
	var jour := _jour(str(r.iso)).split(" ")
	var date := _t(" ".join(jour.slice(1)) if jour.size() > 1 else jour[0], 23, Charte.IVOIRE, 700)
	date.name = "CalendarFixtureDate"
	date.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	date.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	c.add_child(date)
	if jour.size() > 1: c.add_child(_t(jour[0], 16, Charte.IVOIRE_3, 500))
	c = _cellule_a(rangee, 1)
	c.add_child(_t(str(r.heure) if not str(r.heure).is_empty() else "—", 21, Charte.IVOIRE_2, 600))
	c = _cellule_a(rangee, 2)
	c.add_child(_icone_lieu(str(r.lieu_genre), _couleur_lieu(str(r.lieu_genre)), 22))
	c = _cellule_a(rangee, 3)
	c.add_child(_embleme(r, r.adv, 40))
	var nom := _t(str(r.adv.nom), 23, Charte.IVOIRE, 800)
	nom.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	nom.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	c.add_child(nom)
	var rang := _rang_court(app, str(r.adv.id))
	if not rang.is_empty(): c.add_child(Visuel._puce(rang, Charte.IVOIRE_2, "", 16))
	c = _cellule_a(rangee, 4)
	c.add_child(_pastille_comp(app, r))
	c = _cellule_a(rangee, 5)
	c.add_child(_t(_mot_lieu_liste(str(r.lieu_genre)), 18, Charte.IVOIRE_2, 500))
	c = _cellule_a(rangee, 6)
	c.alignment = BoxContainer.ALIGNMENT_END
	var res := _resultat_liste(r)
	res.name = "AgendaResultat"
	res.size_flags_horizontal = Control.SIZE_SHRINK_END
	c.add_child(res)
	_ignorer(rangee)
	return b

static func _bande_annee(annee: String) -> Control:
	var marge := MarginContainer.new()
	marge.name = "AgendaAnnee_" + annee.validate_node_name()
	marge.add_theme_constant_override("margin_left", C.px(12))
	marge.add_theme_constant_override("margin_top", C.px(6))
	marge.add_theme_constant_override("margin_bottom", C.px(2))
	marge.add_child(_t(annee, 19, Charte.DORE, 800))
	return marge

static func _bande_aujourdhui(today: String) -> Control:
	var marge := MarginContainer.new()
	for cote in ["margin_left", "margin_right"]: marge.add_theme_constant_override(cote, C.px(12))
	for cote in ["margin_top", "margin_bottom"]: marge.add_theme_constant_override(cote, C.px(3))
	marge.add_child(_trait_aujourdhui(today))
	return marge

## Les rencontres à la suite : titres d'année, repère « Aujourd'hui » entre les passées et les suivantes.
static func _liste_a(app: Control, lignes: Array) -> Control:
	var visibles := _filtrer(app, lignes)
	var corps := C.v(0)
	var liste := _liste_defilante(_entetes_a(app), corps)
	C.fill(liste[0], true)
	liste[1].name = "AgendaListeSelection"
	var today: String = _iv()._today(app.model)
	# Rencontre du jour et prochaine rencontre : mêmes repères que l'ancienne page (noms gardés).
	var du_jour := ""
	var suivante := ""
	for r: Dictionary in lignes:
		if du_jour.is_empty() and str(r.iso) == today: du_jour = str(r.id)
		if suivante.is_empty() and not bool(r.joue) and str(r.iso) > today: suivante = str(r.id)
	if visibles.is_empty(): corps.add_child(_vide())
	var annee := ""
	var pose := today.is_empty()
	var rang := 0
	var passees: Array = []  # lignes avant le repère, avec leur titre d'année : cible du défilement
	var repere: Control = null
	for r: Dictionary in visibles:
		if not pose and (str(r.iso) > today or (str(r.iso) == today and not bool(r.joue))):
			pose = true
			repere = _bande_aujourdhui(today)
			corps.add_child(repere)
		var a := str(r.iso).left(4)
		var titre: Control = null
		if a != annee:
			annee = a
			rang = 0
			titre = _bande_annee(a)
			corps.add_child(titre)
		var ligne := _ligne_a(app, r, rang, "InternationalTodayFixture" if str(r.id) == du_jour else "InternationalNextFixture" if str(r.id) == suivante else "")
		rang += 1
		corps.add_child(ligne)
		if not pose: passees.append(titre if titre != null else ligne)
	if not pose and not visibles.is_empty(): corps.add_child(_bande_aujourdhui(today))
	_montrer(app, liste[1], passees[maxi(0, passees.size() - 3)] if not passees.is_empty() else repere)
	return liste[0]

static func _panneau_a(nom: String, marge: int = 18) -> PanelContainer:
	var p := PanelContainer.new()
	p.name = nom
	p.add_theme_stylebox_override("panel", Charte.ombrer(Visuel._boite(Charte.PANNEAU, Color.TRANSPARENT, Charte.RAYON_CARTE, marge), Charte.RAYON_CARTE))
	return p

static func _delai(today: String, iso: String) -> String:
	if today.is_empty() or iso.is_empty(): return ""
	var j := _jours_entre(today, iso)
	if j <= 0: return "aujourd'hui"
	if j == 1: return "demain"
	return "dans %d j" % j if j < 14 else "dans %d sem." % roundi(j / 7.0)

static func _cote_duel(app: Control, r: Dictionary, cote: Dictionary, droite: bool) -> Array:
	var v := C.v(0)
	C.fill(v)
	_centrer(v)
	var nom := _t(str(cote.nom), 23, Charte.IVOIRE, 800)
	nom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nom.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	v.add_child(nom)
	var rang := _rang_court(app, str(cote.id))
	if not rang.is_empty(): v.add_child(_t(rang, 17, Charte.IVOIRE_2, 600))
	if droite:
		for l: Label in v.get_children(): l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var drapeau := _embleme(r, cote, 56)
	return [v, drapeau] if droite else [drapeau, v]

## Prochain match en grand ; un clic ouvre la petite fenêtre de la rencontre.
static func _carte_prochain(app: Control, r: Dictionary, compact: bool) -> Control:
	var carte := _panneau_a("AgendaProchainMatch", 12 if compact else 20)
	var col := C.v(8 if compact else 12)
	carte.add_child(col)
	var delai := _delai(_iv()._today(app.model), str(r.iso))
	col.add_child(_t(("Prochain match" + (" · " + delai if not delai.is_empty() else "")).to_upper(), 18, Charte.DORE, 800))
	var duel := PanelContainer.new()
	var fond := Visuel._boite(Charte.PANNEAU_2.lerp(Charte.MORAL, .12), Color.TRANSPARENT, Charte.RAYON_CARTE, 8 if compact else 14)
	duel.add_theme_stylebox_override("panel", fond)
	col.add_child(duel)
	var ligne := C.h(10)
	duel.add_child(ligne)
	for n: Control in _cote_duel(app, r, r.dom, false): ligne.add_child(n)
	var heure := _t(str(r.heure) if not str(r.heure).is_empty() else "—", 32, Charte.DORE, 800)
	heure.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	heure.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	ligne.add_child(heure)
	for n: Control in _cote_duel(app, r, r.ext, true): ligne.add_child(n)
	var flux := HFlowContainer.new()
	flux.add_theme_constant_override("h_separation", C.px(8))
	flux.add_theme_constant_override("v_separation", C.px(8))
	col.add_child(flux)
	flux.add_child(Visuel._puce(_jour(str(r.iso)), Charte.IVOIRE_2, "calendar", 17))
	var mot := _mot_lieu_liste(str(r.lieu_genre))
	if not mot.is_empty(): flux.add_child(Visuel._puce(mot, _couleur_lieu(str(r.lieu_genre)), C.fixture_location_icon(str(r.lieu_genre)), 17))
	flux.add_child(_pastille_comp(app, r))
	_ignorer(col)
	Visuel._cliquable(carte, _detail.bind(app, r), "AgendaProchainOuvrir", "Prochain match · %s – %s" % [r.dom.nom, r.ext.nom])
	return carte

static func _ouvrir_edition(app: Control, edition: Dictionary) -> void:
	var etat: Dictionary = app.management_ui.get("international_editions", {})
	app.navigation_controller.open_entity({
		"kind": "menu", "route": "Sélections", "section": "editions", "depuis_agenda": true,
		"edition": {"year": _iv()._edition_year(edition), "edition": edition.id, "page": 0, "pool": 0, "mode": etat.get("mode", 0)},
	})

## Une compétition (fenêtre datée) : couleur, nom, dates et état ; un clic ouvre son édition.
static func _ligne_fenetre(app: Control, fen: Dictionary, today: String, compact: bool) -> Button:
	var b := Button.new()
	b.name = "AgendaFenetre_" + str(fen.cle).validate_node_name() + "_" + str(fen.debut)
	var etat := _etat_fenetre(fen, today)
	b.accessibility_name = "%s · %s · %s" % [fen.nom, _plage_annee(str(fen.debut), str(fen.fin)), etat[0]]
	b.tooltip_text = b.accessibility_name
	b.pressed.connect(_ouvrir_edition.bind(app, fen.rencontres[0].edition))
	SurvolLigne.appliquer(b, false, Charte.PANNEAU_2 if compact else Color.TRANSPARENT)
	var rangee := C.h(10)
	b.add_child(rangee)
	rangee.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rangee.offset_left = C.px(6)
	rangee.offset_right = -C.px(6)
	var barre := ColorRect.new()
	barre.color = fen.couleur
	barre.custom_minimum_size = Vector2(maxi(4, C.px(7)), C.px(42))
	rangee.add_child(_centrer(barre))
	var v := C.v(0)
	C.fill(v)
	_centrer(v)
	v.add_child(_t(str(fen.nom), 21, Charte.IVOIRE, 800))
	v.add_child(_t(_plage_annee(str(fen.debut), str(fen.fin)), 16, Charte.IVOIRE_2, 500))
	rangee.add_child(v)
	rangee.add_child(Visuel._puce(str(etat[0]), etat[1], "", 16))
	b.custom_minimum_size = Vector2(C.px(470) if compact else 0, maxi(25, C.px(C.reach(66))))
	_ignorer(rangee)
	return b

static func _chiffre(valeur: String, legende: String, couleur: Color, compact: bool) -> Control:
	var v: BoxContainer = C.h(6) if compact else C.v(0)
	v.add_child(_t(valeur, 26 if compact else 40, couleur, 800))
	v.add_child(_t(legende.to_upper(), 15, Charte.IVOIRE_3, 700))
	for l: Label in v.get_children():
		l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		l.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	return v

## Bilan des rencontres listées et rang mondial (le nul n'apparaît que s'il y en a un).
static func _bilan(app: Control, lignes: Array, compact: bool) -> Control:
	var r := C.h(24)
	r.name = "AgendaBilan"
	var v := lignes.filter(func(x: Dictionary): return str(x.code) == "V").size()
	var d := lignes.filter(func(x: Dictionary): return str(x.code) == "D").size()
	var n := lignes.filter(func(x: Dictionary): return str(x.code) == "N").size()
	r.add_child(_chiffre(str(v), "Victoires" if v > 1 else "Victoire", Charte.GAIN, compact))
	r.add_child(_chiffre(str(d), "Défaites" if d > 1 else "Défaite", Charte.PERTE, compact))
	if n > 0: r.add_child(_chiffre(str(n), "Nuls" if n > 1 else "Nul", Charte.IVOIRE_2, compact))
	var rang := _rang_court(app, str(app.model.get("international", {}).get("nation", "")))
	if not rang.is_empty(): r.add_child(_chiffre(rang, "Rang mondial", Charte.MORAL, compact))
	return r

## Les compétitions et leur état : colonne à droite, ou bandeau au-dessus de la liste en petite fenêtre.
static func _panneau_competitions(app: Control, lignes: Array, compact: bool) -> Control:
	var panneau := _panneau_a("AgendaCompetitions", 12 if compact else 20)
	var col := C.v(6)
	panneau.add_child(col)
	var fenetres := _fenetres(lignes)
	var tete := C.h(12)
	col.add_child(tete)
	var titre := _t("COMPÉTITIONS", 18 if compact else 26, Charte.IVOIRE, 800)
	titre.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	titre.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	tete.add_child(_centrer(C.icon("trophy", 20 if compact else 26, Charte.DORE)))
	tete.add_child(titre)
	tete.add_child(Visuel._puce(str(fenetres.size()), Charte.IVOIRE_2, "", 16))
	if compact:
		var espace := Control.new()
		C.fill(espace)
		tete.add_child(espace)
		tete.add_child(_bilan(app, lignes, true))
	var today: String = _iv()._today(app.model)
	var liste: Container
	if compact:
		liste = HFlowContainer.new()
		liste.add_theme_constant_override("h_separation", C.px(8))
		liste.add_theme_constant_override("v_separation", C.px(6))
	else: liste = C.v(2)
	C.fill(liste)
	for fen: Dictionary in fenetres: liste.add_child(_ligne_fenetre(app, fen, today, compact))
	var defile := ScrollContainer.new()
	defile.name = "AgendaCompetitionsDefile"
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defile.follow_focus = true
	C.fill(defile, true)
	defile.add_child(liste)
	if compact: defile.custom_minimum_size.y = C.px(140)
	col.add_child(defile)
	if not compact: col.add_child(_bilan(app, lignes, false))
	return panneau

## Légende des couleurs : une pastille par compétition.
static func _legende(lignes: Array) -> Control:
	var r := C.h(8)
	r.name = "AgendaLegende"
	r.alignment = BoxContainer.ALIGNMENT_END
	var vus := {}
	for x: Dictionary in lignes:
		if vus.has(x.comp_nom): continue
		vus[x.comp_nom] = true
		r.add_child(Visuel._puce(str(x.comp_nom), CompetitionTag.lisible(x.couleur), "", 17))
	return r

static func _page_a(app: Control, lignes: Array, ajouts: Array) -> Control:
	var page := _page("InternationalCalendar")
	# Sous 1920 de large : la colonne de droite devient un bandeau au-dessus de la liste, la légende disparaît.
	var compact := C.density < .7
	var haut := C.h(12)
	page.add_child(haut)
	var barre := _barre(app, lignes, ajouts)
	C.fill(barre)
	haut.add_child(barre)
	if not compact: haut.add_child(_legende(lignes))
	var prochains := lignes.filter(func(x: Dictionary): return bool(x.prochain))
	var corps: BoxContainer = C.v(10) if compact else C.h(20)
	C.fill(corps, true)
	page.add_child(corps)
	var cote: BoxContainer = C.h(10) if compact else C.v(20)
	if not prochains.is_empty():
		var carte := _carte_prochain(app, prochains[0], compact)
		if compact: carte.custom_minimum_size.x = C.px(640)
		cote.add_child(carte)
	if not lignes.is_empty():
		var comps := _panneau_competitions(app, lignes, compact)
		C.fill(comps, not compact)
		cote.add_child(comps)
	if compact:
		corps.add_child(cote)
		corps.add_child(_liste_a(app, lignes))
	else:
		corps.add_child(_liste_a(app, lignes))
		cote.custom_minimum_size.x = C.px(540)
		corps.add_child(cote)
	return page

## Manager sans club ni sélection : aucun match à lister. La page montre les postes ouverts (24/12/2026 ; en cartes, 01/01/2027) :
## clubs qui lui ont écrit d'abord, puis meilleures affinités, comme la liste de Carrière. Aucun avis sur les chances.
const POSTES_LIBRES := 8

static func _page_libre(app: Control, competitions: Control) -> Control:
	var page := _page("InternationalCalendar")
	var haut := C.h(12)
	page.add_child(haut)
	haut.add_child(competitions)
	var panneau := _panneau_a("AgendaSansClub", 24)
	C.fill(panneau, true)
	page.add_child(panneau)
	var pile := C.v(20)
	panneau.add_child(pile)
	var tete := C.h(16)
	pile.add_child(tete)
	var mots := C.v(2)
	mots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tete.add_child(mots)
	mots.add_child(_t("Aucun match à diriger", 36, Charte.IVOIRE, 800))
	var clubs := _clubs_libres(app)
	mots.add_child(_t("Les postes ouverts les plus proches de toi" if not clubs.is_empty() else "Ton calendrier se remplira avec ton prochain poste.", 22, Charte.IVOIRE_2, 600))
	var postes := Visuel._pilule("Voir tous les postes", Charte.GAIN, func(): app._navigate("Carrière"), "AgendaPostesOuverts", "", 24)
	C.style_bouton_ivoire_plein(postes, 24)
	postes.custom_minimum_size = Vector2(C.px(300), maxi(25, C.px(C.reach(60))))
	postes.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tete.add_child(postes)
	if clubs.is_empty(): return page
	var grille := GridContainer.new()
	grille.name = "AgendaPostesCartes"
	grille.columns = 4
	grille.add_theme_constant_override("h_separation", C.px(16))
	grille.add_theme_constant_override("v_separation", C.px(16))
	C.fill(grille, true)
	pile.add_child(grille)
	for club: Dictionary in clubs: grille.add_child(_carte_poste(app, club))
	return page

static func _clubs_libres(app: Control) -> Array:
	var vie: Dictionary = app.model.get("clubLife", {})
	var carriere: Variant = vie.get("managerCareer")
	if not carriere is Dictionary: return []
	var Mobilite: Script = load("res://ui/immersive08/career_mobilite.gd")
	var liste: Array = Mobilite.clubs(app, carriere)
	var renvoi: Dictionary = vie.get("renvoiManager") if vie.get("renvoiManager") is Dictionary else {}
	var lettres: Array = (renvoi.get("postes", []) as Array).map(func(id: Variant) -> int: return int(id))
	var attendu := int(renvoi.attendu) if renvoi.get("attendu") != null else -1
	for c: Dictionary in liste:
		c["lettre"] = c.id in lettres
		c["attendu"] = c.id == attendu
	var place := func(c: Dictionary) -> int: return 0 if c.attendu else 1 if c.lettre else 2
	var tries: Array = []
	for rang in 3: tries.append_array(liste.filter(func(c: Dictionary) -> bool: return place.call(c) == rang))
	return tries.slice(0, POSTES_LIBRES)

## Une carte par poste : blason, nom, championnat et rang, affinité. Le clic mène au poste (ou à la lettre du club).
static func _carte_poste(app: Control, c: Dictionary) -> Control:
	var Mobilite: Script = load("res://ui/immersive08/career_mobilite.gd")
	var carte := PanelContainer.new()
	carte.name = "AgendaPoste_%d" % c.id
	carte.add_theme_stylebox_override("panel", Charte.ombrer(Visuel._boite(Charte.PANNEAU_2, Color.TRANSPARENT, Charte.RAYON_CARTE, 18), Charte.RAYON_CARTE))
	C.fill(carte, true)
	var pile := C.v(8)
	pile.alignment = BoxContainer.ALIGNMENT_CENTER
	carte.add_child(pile)
	var cote := C.px(184)
	var blason: Control = GameSkin.crest(c.ident, cote) if not (c.ident as Dictionary).is_empty() else C.icon("shield", 184, Charte.IVOIRE_2)
	blason.custom_minimum_size = Vector2(cote, cote)
	blason.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pile.add_child(blason)
	var nom := _t(str(c.nom), 33, Charte.IVOIRE, 800)
	nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nom.clip_text = true
	pile.add_child(nom)
	var rang := -1
	var ligue := ""
	for l: Dictionary in app.model.get("leagues", []):
		if str(l.get("id", "")) != str(c.ligue): continue
		ligue = str(l.get("name", ""))
		var rows: Array = l.get("rows", [])
		for i in rows.size():
			if rows[i].get("id") != null and int(rows[i].id) == int(c.id) and int(rows[i].get("played", 0)) > 0: rang = i + 1
	var ou := C.h(8)
	ou.alignment = BoxContainer.ALIGNMENT_CENTER
	pile.add_child(ou)
	var pays: Array = Mobilite.PAYS.get(str(c.pays), [])
	var drapeau: Texture2D = load("res://ui/player_identity.gd").flag_texture(str(pays[2])) if pays.size() > 2 else null
	if drapeau != null:
		var image := TextureRect.new()
		image.texture = drapeau
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.custom_minimum_size = Vector2(C.px(30), C.px(20))
		ou.add_child(image)
	ou.add_child(_t(ligue + (" · %s" % _ordinal(rang) if rang > 0 else ""), 20, Charte.IVOIRE_2, 600))
	var etat := ""
	var teinte: Color = Charte.INTENSIF
	if c.attendu: etat = "Tu prends ce poste"
	elif c.lettre: etat = "Le président t’a écrit"
	elif c.candidature is Dictionary:
		var fiche: Array = Mobilite.ETATS.get(str(c.candidature.get("reason", "")), [])
		if not fiche.is_empty():
			etat = "Candidature : " + str(fiche[0]).to_lower()
			teinte = fiche[2]
	if not etat.is_empty():
		var puce := Visuel._puce(etat, teinte, "mail" if c.lettre else "flag", 20)
		puce.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		pile.add_child(puce)
	else:
		var affinite := C.h(12)
		affinite.alignment = BoxContainer.ALIGNMENT_CENTER
		pile.add_child(affinite)
		affinite.add_child(_t("AFFINITÉ", 17, Charte.IVOIRE_2, 800))
		var rail := Control.new()
		rail.custom_minimum_size = Vector2(C.px(130), C.px(12))
		rail.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		load("res://ui/immersive08/primitives.gd").bar(rail, Rect2(0, 0, 130, 12), float(c.aff), Mobilite.aff_couleur(float(c.aff)))
		affinite.add_child(rail)
		affinite.add_child(_t(str(int(c.aff)), 28, Mobilite.aff_couleur(float(c.aff)), 800))
	for n: Node in carte.find_children("*", "Control", true, false):
		# Rangées centrées : un libellé extensible les collerait au bord gauche.
		if n.get_parent() is HBoxContainer:
			(n as Control).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			if n is Label:
				(n as Label).clip_text = false
				(n as Label).text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		(n as Control).tooltip_text = ""
	Visuel._cliquable(carte, _ouvrir_poste.bind(app, int(c.id), bool(c.lettre)), "AgendaPosteLien_%d" % c.id, str(c.nom))
	return carte

static func _ouvrir_poste(app: Control, id: int, lettre: bool) -> void:
	if lettre:
		for mail: Dictionary in app.model.get("clubLife", {}).get("clubMail", {}).get("mails", []):
			if str(mail.get("type", "")) != "renvoi_poste" or str(mail.get("status", "")) != "nouveau" or mail.get("club") == null or int(mail.club) != id: continue
			app._reset_reception(str(mail.id))
			app._navigate("Réception")
			return
	var etat: Dictionary = load("res://ui/immersive08/career_mobilite.gd")._etat(app)
	etat.sel = id
	etat.montrer = true
	app._navigate("Carrière")

## Trait « Aujourd'hui » dans la liste : pastille dorée datée puis ligne.
static func _trait_aujourdhui(today: String) -> Control:
	var rep := C.h(10)
	rep.name = "AgendaAujourdhui"
	var barre := ColorRect.new()
	barre.color = Charte.DORE
	barre.custom_minimum_size = Vector2(0, maxf(2.0, C.px(3)))
	barre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	barre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rep.add_child(Visuel._puce("Aujourd'hui · " + _jour(today), Charte.DORE, "flag", 17))
	rep.add_child(barre)
	return rep

# ---------------------------------------------------------------- points d'entrée

static func club(app: Control) -> Control:
	var lignes := lignes_club(app)
	var page: Control = _page_b(app, lignes, _bandeau_preparation(app, lignes))
	Visuel.marquer(page)
	return page

static func nation(app: Control) -> Control:
	var iv := _iv()
	var lignes := lignes_nation(app)
	var ajouts: Array = []
	var competitions := Visuel._pilule("Compétitions", Charte.CONFIANCE, func():
		app.navigation_controller.open_entity({"kind": "menu", "route": "Sélections", "section": "editions"}), "InternationalCalendarCompetitions", "trophy", 19)
	competitions.custom_minimum_size.y = maxi(25, C.px(C.reach(36)))
	ajouts.append(competitions)
	if not iv._editable_fixture(app.model).is_empty() and not iv.Sheet.slots(app.model.get("international", {})).is_empty():
		var feuille := Visuel._pilule("Feuille de match", Charte.REPOS, func():
			app.navigation_controller.open_entity({"kind": "menu", "route": "Sélections", "section": "sheet"}), "InternationalSheetOpen", "folder", 19)
		feuille.custom_minimum_size.y = maxi(25, C.px(C.reach(36)))
		ajouts.append(feuille)
	elif not iv.current_fixture(app.model).is_empty():
		# Rencontre du jour sans feuille à préparer : on la joue d'ici, comme sur l'ancienne page.
		var jouer := Visuel._pilule(iv.jouer_texte(app), Charte.GAIN, func(): iv.ouvrir_avant_match(app), "NationalPlayMatch", "ball", 19)
		jouer.custom_minimum_size.y = maxi(25, C.px(C.reach(36)))
		# Le motif est déjà écrit sur le bouton (« Jouer · Feuille », « Jouer · Club ») : il garde son dessin.
		var motif_jouer: String = iv.jouer_motif(app)
		Ferme.si(jouer, not motif_jouer.is_empty(), "feuille" if motif_jouer == "Feuille" else motif_jouer, "", Ferme.ECRAN)
		Ferme.occupe(jouer, not iv.jouer_permis(app))
		ajouts.append(jouer)
	var page: Control = _page_libre(app, competitions) if iv.libre(app.model) and lignes.is_empty() else _page_a(app, lignes, ajouts)
	Visuel.marquer(page)
	return page

# ---------------------------------------------------------------- petite fenêtre du match (ui/fenetre_rencontre.gd)

static func _fermer(app: Control) -> void:
	FenetreRencontre.retirer(app, "AgendaFenetre")

static func _rang_mondial(app: Control, id: String) -> String:
	var classement: Variant = app.model.get("international", {}).get("rankings")
	if not classement is Array: return ""
	for x: Variant in classement:
		if x is Dictionary and str(x.get("nation", "")) == id: return "N° %d mondial" % int(x.get("rank", 0))
	return ""

## Un côté du bandeau : nom, blason ou drapeau, rang mondial, et le lien vers sa fiche quand elle existe.
static func _cote_fenetre(app: Control, r: Dictionary, cote: Dictionary, domicile: bool) -> Dictionary:
	var nation := str(r.genre) == "nation"
	var sortie := {"nom": str(cote.nom), "brut": cote.brut, "rang": _rang_mondial(app, str(cote.id)) if nation else "",
		"lieu": "" if str(r.lieu_genre) == "neutral" else "Domicile" if domicile else "Extérieur"}
	if nation: sortie.embleme = func(largeur: int): return _iv().nation_badge(cote.brut, largeur)
	if not str(cote.id).is_empty() and app.navigation_controller.entity_available(_cible(r, cote)):
		var b := Button.new()
		b.name = "AgendaAdversaire_" + str(cote.id).validate_node_name()
		b.accessibility_name = "Ouvrir la fiche · " + str(cote.nom)
		b.tooltip_text = b.accessibility_name
		b.pressed.connect(_ouvrir_fiche.bind(app, r, cote))
		sortie.lien = b
	return sortie

static func _detail(app: Control, r: Dictionary) -> void:
	var brut: Dictionary = r.brut
	var club := str(r.genre) == "club"
	var resultat: Dictionary = FenetreRencontre.resultat_de(app.model, brut) if club and bool(r.joue) else {}
	var score: Array = []
	var tries: Array = []
	if bool(r.joue):
		if club:
			if brut.get("score") is Array: score = brut.score
			tries = resultat.get("tries", [])
		else:
			var res: Dictionary = brut.get("result", {})
			score = [int(res.get("home", 0)), int(res.get("away", 0))]
			if res.get("homeTries") != null and res.get("awayTries") != null: tries = [int(res.homeTries), int(res.awayTries)]
	var lieu := str(r.lieu)
	var mot_lieu := _mot_lieu(str(r.lieu_genre))
	if lieu.is_empty(): lieu = mot_lieu
	elif str(r.lieu_genre) == "neutral": lieu += " · " + mot_lieu
	# Liens : la compétition et, pour le club, le jour au calendrier.
	var boutons: Array = []
	if club:
		var jour := {"kind": "date", "id": str(r.iso)}
		if not str(r.iso).is_empty() and app.navigation_controller.entity_available(jour):
			boutons.append(Visuel._pilule("Calendrier", Charte.IVOIRE, func():
				_fermer(app)
				app.navigation_controller.open_entity(jour), "AgendaDetailCalendrier", "calendar", 20))
		var cible := {"kind": "competition", "id": str(r.comp_cle)}
		if app.navigation_controller.entity_available(cible):
			boutons.append(Visuel._pilule("Classement", r.couleur, func():
				_fermer(app)
				app.navigation_controller.open_entity(cible), "AgendaDetailCompetition", "trophy", 20))
	else:
		var k := Visuel._pilule("Compétition", r.couleur, func():
			_fermer(app)
			var etat: Dictionary = app.management_ui.get("international_editions", {})
			app.navigation_controller.open_entity({
				"kind": "menu", "route": "Sélections", "section": "editions", "depuis_agenda": true,
				"edition": {"year": _iv()._edition_year(r.edition), "edition": r.edition.id,
					"page": 0, "pool": 0, "mode": etat.get("mode", 0)},
			}), "AgendaDetailCompetition", "trophy", 20)
		boutons.append(k)
	FenetreRencontre.construire(app, {
		"calque": "AgendaFenetre", "cadre": "AgendaFenetreCadre", "croix": "AgendaFenetreFermer", "match": "AgendaDetailMatch",
		"flux": "AgendaDetailPastilles", "fermer": func(): _fermer(app), "refaire": func(): _detail(app, r),
		"comp_nom": str(r.comp_nom), "couleur_comp": r.couleur, "logo": CompetitionTag.logo(str(r.comp_cle), app.model), "phase": str(r.phase),
		"boutons": boutons, "dom": _cote_fenetre(app, r, r.dom, true), "ext": _cote_fenetre(app, r, r.ext, false),
		"joue": bool(r.joue), "score": score, "attente": _heure_ou_vs(r), "code": str(r.code), "tries": tries,
		"essais": FenetreRencontre.essais_de(app.model, resultat), "stats": resultat.get("stats", []),
		"date": _jour_long(str(r.iso)) + (" · " + str(r.heure) if not str(r.heure).is_empty() else ""),
		"lieu": lieu, "lieu_icone": C.fixture_location_icon(str(r.lieu_genre)),
		"pastilles": func(flux: HFlowContainer):
			if club: _pastilles_club(flux, brut)
			else: _pastilles_nation(flux, brut, {str(r.dom.id): r.dom.nom, str(r.ext.id): r.ext.nom}),
	})

static func _heure_ou_vs(r: Dictionary) -> String:
	return str(r.heure) if not str(r.heure).is_empty() else "contre"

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

static func _pastilles_nation(flux: HFlowContainer, f: Dictionary, noms: Dictionary = {}) -> void:
	var res: Variant = f.get("result")
	# Égalité départagée aux tirs au but (result.winnerId) : « (t.a.b.) » accolé au vainqueur (choix de Léo du 03/12/2026).
	if res is Dictionary and res.get("winnerId") != null and int(res.get("home", 0)) == int(res.get("away", 0)):
		var id := str(res.winnerId)
		flux.add_child(Visuel._puce(str(noms.get(id, id)) + " (t.a.b.)", Charte.GAIN, "", 20))
