extends RefCounted
## Sélections › Disponibilités du club, choix B « Match par match » (07/12/2026) : les colonnes sont les prochains matchs du
## club, une ligne par joueur (absence en barre sur les matchs manqués, hachurée tant qu'il est pressenti), une pastille
## d'absents par match, la doublure en bout de ligne. Affichage seulement : tout vient de international.availability,
## international.pressentis, squad et calendar. Un match qu'une liste encore à annoncer peut toucher reste neutre.
const C = preload("res://ui/immersive08/components.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const SurvolLigne = preload("res://ui/survol_ligne.gd")
const CarteSurvol = preload("res://ui/carte_joueur_survol.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Groupes = preload("res://ui/selections_groupes.gd")

## Nombre de matchs en colonnes.
const COLONNES_MAX := 11
## Teintes du jeu : 0 absent vert, 1 jaune, 2 orange, 3 et plus rouge.
const JAUNE := Color("d6df5f")
const TEINTES := [Color("7fbf7a"), JAUNE, Color("e0a04a"), Color("d9634f")]
const CHANCES := {"probable": "▲ Probable", "possible": "— Incertain", "peu_probable": "▼ Peu probable"}
const ORDRE_GENRE := {"convoque": 0, "pressenti": 1, "revenu": 2}

## Compétitions sans teinte propre dans la table commune : une couleur franche chacune (maquette).
const TEINTES_COMP := {"pacific-nations-cup": Color("e0a04a"), "nations-cup": Color("a88bd6"), "test-matches": Color("5b9bd5"), "rugby-europe": Color("7fbf7a")}

static func teinte_competition(comp_id: String, nom: String) -> Color:
	var cle: String = _visuel()._cle_comp(comp_id)
	for prefixe: String in TEINTES_COMP:
		if cle.begins_with(prefixe): return TEINTES_COMP[prefixe]
	# Nom affiché inventé : la table commune se lit d'abord par l'identifiant.
	var par_id: Color = _iv().couleur_competition(comp_id)
	if par_id != _iv().COULEUR_COMPETITION_AUTRE: return par_id
	return _visuel()._couleur_comp(comp_id, nom)

static func _iv() -> GDScript: return load("res://ui/international_view.gd")
static func _vue() -> GDScript: return load("res://ui/selections_vue.gd")
static func _visuel() -> GDScript: return load("res://ui/selections_visuel.gd")
static func _agenda() -> GDScript: return load("res://ui/agenda_calendrier.gd")

# ---------------------------------------------------------------- données

static func _decaler(iso: String, jours: int) -> String:
	if iso.length() < 10: return ""
	return Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_datetime_string(iso.substr(0, 10) + "T12:00:00")) + jours * 86400)

static func _jj_mm(iso: String) -> String:
	var p := iso.split("-")
	return "%s/%s" % [p[2].substr(0, 2), p[1]] if p.size() == 3 else "—"

## Une entrée par joueur (jamais deux lignes), avec ses périodes : convoqué parti, pressenti, revenu.
static func joueurs(app: Control, state: Dictionary) -> Array:
	var par_id := {}
	var ordre: Array = []
	var aujourdhui := str(state.get("date", ""))
	var ajouter := func(p: Dictionary, genre: String):
		var id := str(p.get("id", p.get("playerId", "")))
		if id.is_empty(): return
		var nation := str(p.get("nation", ""))
		var nom_nation := str(_iv().team_by_id(app.model, nation).get("name", p.get("nationName", nation)))
		var comp_id := str(p.get("competitionId", p.get("competition", "")))
		var comp_nom: String = _vue()._sans_annee(str(p.get("competitionName", p.get("competition", comp_id))))
		# Pressenti : il ne part qu'à sa mise à disposition (même règle que les convoqués).
		var du := str(p.get("releaseFrom", p.get("from", "")))
		var au := str(p.get("through", ""))
		# Convoqué : absent jusqu'à la veille de son retour au club ; pressenti : la fenêtre annoncée.
		var retour := str(p.get("returnDate", "")) if p.get("returnDate") is String else ""
		var fin := retour if genre != "pressenti" and not retour.is_empty() else _decaler(au, 1)
		if not par_id.has(id):
			par_id[id] = {"id": id, "nom": str(p.get("name", "")), "pos": str(p.get("pos", "")), "genre": genre, "chance": "", "segments": [], "role": _visuel()._role_club(app, id), "du": du}
			ordre.append(id)
		var j: Dictionary = par_id[id]
		if genre == "pressenti": j.chance = str(p.get("chance", ""))
		j.segments.append({"genre": genre, "nation": nation, "nom_nation": nom_nation, "comp_id": comp_id, "comp_nom": comp_nom,
			"cle": _visuel()._cle_comp(comp_id), "du": du, "au": au, "fin": fin, "retour": retour})
	# Seuls les joueurs réellement partis à la date du jour (début ≤ aujourd'hui < returnDate) sont des convoqués.
	for p: Dictionary in state.get("players", []):
		if Groupes.est_absent(p, aujourdhui): ajouter.call(p, "convoque")
	# Convoqués que le club garde encore jusqu'à leur mise à disposition : départ certain, matchs à venir manqués.
	for p: Dictionary in state.get("announced", []): ajouter.call(p, "convoque")
	var pressentis: Variant = app.model.get("international", {}).get("pressentis")
	if pressentis is Array:
		for p: Variant in pressentis:
			if p is Dictionary: ajouter.call(p, "pressenti")
	for p: Dictionary in state.get("returned", []): ajouter.call(p, "revenu")
	var r: Array = ordre.map(func(id: String): return par_id[id])
	r.sort_custom(func(a: Dictionary, b: Dictionary):
		if a.genre != b.genre: return int(ORDRE_GENRE[a.genre]) < int(ORDRE_GENRE[b.genre])
		if a.du != b.du: return str(a.du) < str(b.du)
		return str(a.nom) < str(b.nom))
	return r

static func absent_le(j: Dictionary, iso: String) -> bool:
	for s: Dictionary in j.segments:
		if s.genre == "revenu": continue
		if (str(s.du).is_empty() or str(s.du) <= iso) and iso < str(s.fin): return true
	return false

## Une liste encore à annoncer peut toucher ce jour (fenêtre sans liste, phase finale à désigner) : absents inconnus.
static func inconnu(state: Dictionary, iso: String) -> bool:
	for w: Variant in state.get("unknown", []):
		if w is Dictionary and str(w.get("from", "")) <= iso and iso <= str(w.get("through", "")): return true
	return false

## Prochains matchs du club (toutes compétitions), pas encore joués.
static func matchs(app: Control, aujourdhui: String) -> Array:
	var r: Array = []
	for f: Dictionary in _agenda().lignes_club(app):
		if bool(f.joue) or str(f.iso) < aujourdhui: continue
		r.append(f)
		if r.size() == COLONNES_MAX: break
	return r

static func _niveau(app: Control, p: Dictionary) -> int:
	return int(Notation.lettre_niveau(app.model, p, true).get("bas", -1))

## Doublure (calcul d'interface) : un remplaçant de la feuille au même poste, sinon le meilleur du poste (Niveau tel que le
## staff le connaît), jamais un blessé, un suspendu ni quelqu'un absent sur la même période. Vide s'il n'y en a pas.
static func doublure(app: Control, j: Dictionary, tous: Array) -> Dictionary:
	var periodes: Array = j.segments.filter(func(s: Dictionary): return s.genre != "revenu")
	if periodes.is_empty(): return {}
	var pris := {}
	for autre: Dictionary in tous:
		for s: Dictionary in autre.segments:
			if s.genre == "revenu": continue
			for mien: Dictionary in periodes:
				if str(s.du) < str(mien.fin) and str(mien.du) < str(s.fin): pris[str(autre.id)] = true
	var candidats: Array = []
	for p: Variant in app.model.get("squad", []):
		if not p is Dictionary or str(p.get("id", "")) == str(j.id) or str(p.get("pos", "")) != str(j.pos) or pris.has(str(p.get("id", ""))): continue
		var blesse: Variant = p.get("injury")
		var suspendu: Variant = p.get("suspension")
		if ((blesse is int or blesse is float) and blesse > 0) or ((suspendu is int or suspendu is float) and suspendu > 0): continue
		candidats.append(p)
	if candidats.is_empty(): return {}
	candidats.sort_custom(func(a: Dictionary, b: Dictionary):
		var banc_a: bool = _visuel()._role_club(app, str(a.id)) == "Remplaçant"
		var banc_b: bool = _visuel()._role_club(app, str(b.id)) == "Remplaçant"
		if banc_a != banc_b: return banc_a
		var na := _niveau(app, a)
		var nb := _niveau(app, b)
		return na > nb if na != nb else str(a.get("name", "")) < str(b.get("name", "")))
	return candidats[0]

# ---------------------------------------------------------------- pièces

## Largeurs des colonnes fixes (mesures de la maquette, à l'échelle) ; sous 1600 px : colonnes étroites, doublure en visage.
static func _largeurs(app: Control) -> Dictionary:
	var etroit := app.get_viewport_rect().size.x < 1600
	# 12 px réels en 1920 × 1080 : les colonnes fixes cèdent de la place aux matchs, pour garder le nom des clubs entier.
	var juste: bool = not etroit and C.plancher > C.px(16)
	return {"etroit": etroit, "joueur": C.px(480) if etroit else C.px(370 if juste else 410), "conv": C.px(204), "doublure": C.px(112) if etroit else C.px(230 if juste else 290)}

## Cellule de largeur fixe : son contenu ne pousse jamais la colonne.
static func _cellule(largeur: int, marge: int = 0) -> Array:
	var cadre := Control.new()
	cadre.custom_minimum_size.x = largeur
	cadre.clip_contents = true
	cadre.mouse_filter = Control.MOUSE_FILTER_PASS
	var rang := C.h(10)
	rang.mouse_filter = Control.MOUSE_FILTER_PASS
	cadre.add_child(rang)
	rang.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rang.offset_left = marge
	return [cadre, rang]

static func _rangee(hauteur: int, id: String) -> Array:
	var cadre := PanelContainer.new()
	cadre.name = id
	var s := StyleBoxFlat.new()
	s.bg_color = Color.TRANSPARENT
	s.border_color = Charte.FILET
	s.border_width_bottom = 1
	s.content_margin_left = C.px(24); s.content_margin_right = C.px(24)
	cadre.add_theme_stylebox_override("panel", s)
	cadre.custom_minimum_size.y = hauteur
	var rang := C.h(0)
	rang.mouse_filter = Control.MOUSE_FILTER_PASS
	cadre.add_child(rang)
	return [cadre, rang]

static func _zone() -> Control:
	var zone := Control.new()
	zone.mouse_filter = Control.MOUSE_FILTER_PASS
	C.fill(zone)
	return zone

## Répartit des contrôles sur n colonnes égales de la zone, centrés en hauteur (hauteur 0 = toute la zone).
static func _etaler(zone: Control, enfants: Array, hauteur: float) -> void:
	for e: Control in enfants: zone.add_child(e)
	var placer := func():
		var n := enfants.size()
		if n == 0: return
		var pas := zone.size.x / n
		for i in n:
			var e: Control = enfants[i]
			var h := zone.size.y if hauteur <= 0 else minf(hauteur, zone.size.y)
			e.position = Vector2(i * pas + 1, (zone.size.y - h) / 2.0)
			e.size = Vector2(pas - 2, h)
	zone.resized.connect(placer)

static func _bouton_plat(id: String, libelle: String, action: Callable) -> Button:
	var b := Button.new()
	b.name = id
	b.clip_contents = true
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for st in ["normal", "pressed"]: b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.add_theme_stylebox_override("hover", C.box(Color(Charte.IVOIRE, .07), Color.TRANSPARENT, Charte.RAYON_PETIT, 0))
	b.add_theme_stylebox_override("focus", C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_PETIT, 0))
	b.accessibility_name = libelle
	b.tooltip_text = libelle
	if action.is_valid(): b.pressed.connect(action)
	return b

static func _petit(texte: String, taille: int, couleur: Color, poids: int = 700) -> Label:
	var l := C.label(texte, taille, couleur, true, poids)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

## « J3 », « P2 » pour une poule de coupe, sinon la phase en court.
static func _journee(phase: String) -> String:
	if phase.ends_with(" · Poules"):
		var n := phase.trim_suffix(" · Poules")
		return "P" + n.substr(1) if n.begins_with("J") else n
	return {"Quart de finale": "1/4", "Demi-finale": "1/2", "Huitième de finale": "1/8", "Finale": "Finale", "Barrage": "Barr.", "Match de barrage": "Barr.",
		"Barrage aller-retour": "Barr.", "Petite finale": "3e pl.", "Barrage d’accession": "Barr.", "Match de classement": "Class."}.get(phase, phase)

static func _adversaire(nom: String) -> String:
	return nom.trim_suffix(" XV").trim_suffix(" Rugby")

static func _entete_match(app: Control, f: Dictionary, i: int, etroit: bool) -> Button:
	var adv: Dictionary = f.adv
	var titre := "%s · %s · %s · %s" % [f.comp_nom, f.phase, adv.nom, _jj_mm(str(f.iso))]
	var b := _bouton_plat("DispoMatch_%d" % i, titre, func(): _agenda()._detail(app, f))
	b.set_meta("fixture_id", str(f.id))
	b.set_meta("iso", str(f.iso))
	var col := C.v(0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_child(col)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var blason := G.crest(adv.brut, C.px(36))
	blason.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	blason.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(blason)
	col.add_child(_petit(_journee(str(f.phase)), 27, Charte.DORE if i == 0 else Charte.IVOIRE, 800))
	if not etroit:
		col.add_child(_petit(_adversaire(str(adv.nom)).to_upper(), 16, Charte.IVOIRE_2))
		col.add_child(_petit(_jj_mm(str(f.iso)), 16, Charte.IVOIRE_3, 500))
	return b

static func _pastille_absents(app: Control, f: Dictionary, i: int, n: int) -> Control:
	var porte := Control.new()
	porte.mouse_filter = Control.MOUSE_FILTER_PASS
	var texte := "—" if n < 0 else ("✓" if n == 0 else "−%d" % n)
	var libelle := "%s : %s" % [_jj_mm(str(f.iso)), "absences pas encore connues" if n < 0 else ("aucun absent" if n == 0 else ("1 absent" if n == 1 else "%d absents" % n))]
	var b := Button.new()
	b.name = "DispoJour_%d" % i
	b.set_meta("absents", n)
	b.set_meta("iso", str(f.iso))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.accessibility_name = libelle
	b.tooltip_text = libelle
	var fond: Color = Charte.PANNEAU_3 if n < 0 else TEINTES[mini(n, 3)]
	var encre: Color = Charte.IVOIRE_3 if n < 0 else Charte.ENCRE
	var style := C.box(fond, Color.TRANSPARENT, Charte.RAYON_PILULE, 0)
	style.shadow_size = 0
	for st in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(st, style)
	b.add_theme_stylebox_override("focus", C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_PILULE, 0))
	if n == 0:
		b.icon = C.icon_texture("check", encre)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", C.px(26))
	else:
		b.text = texte
		b.add_theme_font_override("font", C.EXTRA_BOLD)
		b.add_theme_font_size_override("font_size", C.font_px(21))
		for e in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(e, encre)
	b.clip_text = true
	b.pressed.connect(func(): _agenda()._detail(app, f))
	porte.add_child(b)
	var placer := func():
		# 26 au moins : le gabarit peut réduire la page (0,975 en 720p), la cible affichée reste de 24 px.
		var taille := Vector2(maxf(26.0, minf(C.px(60), porte.size.x - 2)), maxf(26.0, C.px(40)))
		b.position = (porte.size - taille) / 2.0
		b.size = taille
	porte.resized.connect(placer)
	return porte

## Barre d'une période : drapeau + sélection ; hachurée tant que le joueur n'est que pressenti ; contour seul quand aucun
## des matchs affichés n'est manqué.
static func _barre(app: Control, j: Dictionary, s: Dictionary, vide: bool, texte: String) -> Button:
	var couleur := teinte_competition(str(s.comp_id), str(s.comp_nom))
	var etat := "De retour au club" if s.genre == "revenu" else ("Pressenti" if s.genre == "pressenti" else "En sélection")
	var libelle := "%s · %s · %s · %s → %s" % [etat, s.nom_nation, s.comp_nom, _jj_mm(str(s.du)), _jj_mm(str(s.au))]
	var b := _bouton_plat("DispoSelection_%s_%s" % [str(s.nation).validate_node_name(), str(j.id).validate_node_name()], libelle, func(): _visuel()._ouvrir_nation(app, str(s.nation)))
	b.set_meta("genre", s.genre)
	b.set_meta("entity_kind", "nation")
	b.set_meta("entity_id", str(s.nation))
	for st in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.add_theme_stylebox_override("focus", C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_PILULE, 0))
	var clair: bool = vide or s.genre == "revenu"
	var fond: Color = couleur
	if s.genre == "revenu": fond = Charte.ENCRE.lerp(couleur, .32)
	elif vide: fond = Charte.PANNEAU
	b.draw.connect(func():
		var forme := _pilule_points(b.size)
		b.draw_colored_polygon(forme, fond)
		if s.genre == "pressenti" and not vide:
			var sombre := couleur.lerp(Charte.ENCRE, .28)
			var h := b.size.y
			var pas := maxf(8.0, C.px(19))
			var x := -h
			while x < b.size.x:
				var raie := PackedVector2Array([Vector2(x, 0), Vector2(x + pas * .45, 0), Vector2(x + pas * .45 + h, h), Vector2(x + h, h)])
				for morceau: PackedVector2Array in Geometry2D.intersect_polygons(raie, forme):
					if morceau.size() >= 3 and not Geometry2D.triangulate_polygon(morceau).is_empty(): b.draw_colored_polygon(morceau, sombre)
				x += pas
		if vide:
			var contour := forme.duplicate()
			contour.append(forme[0])
			b.draw_polyline(contour, couleur, maxf(1.0, C.px(3)), true))
	var rang := C.h(8)
	rang.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(rang)
	rang.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rang.offset_left = C.px(14)
	rang.offset_right = -C.px(10)
	var encre: Color = Charte.IVOIRE if clair else Charte.ENCRE
	if s.genre == "revenu":
		var ok := C.icon("check", 22, encre)
		ok.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ok.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rang.add_child(ok)
	var drapeau: Control = _iv().nation_badge(_iv().team_by_id(app.model, str(s.nation)), 30)
	drapeau.custom_minimum_size = Vector2(C.px(30), C.px(21))
	drapeau.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_vue()._ignorer(drapeau)
	rang.add_child(drapeau)
	var nom := _petit(texte.to_upper(), 20, encre, 800)
	nom.name = "Texte"
	nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	nom.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	C.fill(nom)
	rang.add_child(nom)
	b.set_meta("largeur_texte", C.EXTRA_BOLD.get_string_size(texte.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(20)).x)
	b.resized.connect(func():
		# Barre trop courte pour un mot lisible : le drapeau seul, centré.
		var etroite: bool = b.size.x < C.px(130)
		nom.visible = not etroite
		rang.alignment = BoxContainer.ALIGNMENT_CENTER if etroite else BoxContainer.ALIGNMENT_BEGIN
		rang.offset_left = 2 if etroite else C.px(14)
		rang.offset_right = -2 if etroite else -C.px(10)
		b.queue_redraw())
	return b

static func _pilule_points(taille: Vector2) -> PackedVector2Array:
	var r := minf(taille.y, taille.x) / 2.0
	var points := PackedVector2Array()
	for centre: Array in [[Vector2(taille.x - r, taille.y / 2.0), -PI / 2.0], [Vector2(r, taille.y / 2.0), PI / 2.0]]:
		for k in 13:
			var a: float = centre[1] + PI * k / 12.0
			var p: Vector2 = centre[0] + Vector2(cos(a), sin(a) * (taille.y / 2.0 / maxf(.01, r))) * r
			if points.is_empty() or points[points.size() - 1].distance_to(p) > .5: points.append(p)
	if points.size() > 1 and points[0].distance_to(points[points.size() - 1]) <= .5: points.remove_at(points.size() - 1)
	return points

## Barres d'un joueur sur les colonnes des matchs : de la première à la dernière rencontre manquée.
static func _frise_joueur(app: Control, j: Dictionary, isos: Array) -> Control:
	var zone := _zone()
	var n := maxi(1, isos.size())
	var poses: Array = []
	for s: Dictionary in j.segments:
		var a: int = isos.filter(func(d: String): return d < str(s.du)).size()
		var b: int = isos.filter(func(d: String): return d < str(s.fin)).size()
		var revenu: bool = s.genre == "revenu"
		var vide: bool = not revenu and a == b
		var texte := str(s.nom_nation)
		if revenu: texte = "De retour · " + _jj_mm(str(s.retour))
		elif vide: texte = _jj_mm(str(s.du))
		var barre := _barre(app, j, s, vide, texte)
		barre.set_meta("col_debut", a)
		barre.set_meta("col_fin", b)
		# Deux périodes de la même sélection : deux noms de nœud.
		if zone.has_node(NodePath(barre.name)): barre.name = "%s_%d" % [barre.name, poses.size()]
		zone.add_child(barre)
		poses.append({"barre": barre, "a": a, "b": b, "revenu": revenu, "vide": vide})
	zone.resized.connect(func():
		var pas := zone.size.x / n
		var places: Array = []
		for e: Dictionary in poses:
			var x: float = e.a * pas + C.px(5)
			var w: float = (e.b - e.a) * pas - C.px(10)
			if e.revenu:
				x = C.px(5)
				w = float(e.barre.get_meta("largeur_texte")) + C.px(110)
				# La période annoncée ensuite garde sa place.
				for autre: Dictionary in poses:
					if not autre.revenu: w = minf(w, maxf(pas - C.px(10), autre.a * pas - C.px(5)))
			elif e.vide:
				# Aucun match manqué : posé entre les deux rencontres, ou au bord quand la période vient après la dernière.
				w = minf(maxf(pas * 1.2, float(e.barre.get_meta("largeur_texte")) + C.px(90)), zone.size.x)
				x = e.a * pas - w / 2.0
			w = minf(w, zone.size.x - C.px(10))
			x = clampf(x, 0.0, maxf(0.0, zone.size.x - w))
			var ligne := 0
			while places.any(func(r: Dictionary): return r.ligne == ligne and x < r.fin and r.x < x + w): ligne += 1
			places.append({"barre": e.barre, "x": x, "w": w, "fin": x + w, "ligne": ligne})
		var lignes := 1
		for r: Dictionary in places: lignes = maxi(lignes, int(r.ligne) + 1)
		var ecart := 2.0
		var h := maxf(26.0, minf(C.px(48), (zone.size.y - ecart * (lignes - 1)) / lignes))
		var y := (zone.size.y - h * lignes - ecart * (lignes - 1)) / 2.0
		for r: Dictionary in places:
			r.barre.position = Vector2(r.x, y + r.ligne * (h + ecart))
			r.barre.size = Vector2(r.w, h))
	return zone

static func _nom_joueur(app: Control, pid: String, nom: String, id: String, largeur: float, taille: int, info: bool) -> Button:
	var b := Button.new()
	b.name = id
	b.text = nom
	b.flat = true
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var voulu: float = C.EXTRA_BOLD.get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(taille)).x + 6.0
	b.custom_minimum_size = Vector2(minf(voulu, largeur), maxi(26, C.px(34)))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", C.EXTRA_BOLD)
	b.add_theme_font_size_override("font_size", C.font_px(taille))
	for e in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(e, Charte.IVOIRE)
	for st in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.add_theme_stylebox_override("focus", C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_PETIT, 0))
	b.accessibility_name = "Voir la fiche · " + nom
	b.tooltip_text = nom
	b.set_meta("entity_kind", "player")
	b.set_meta("entity_id", pid)
	b.pressed.connect(_visuel()._ouvrir_joueur.bind(app, pid))
	if info: CarteSurvol.lier_info(app, b, pid, "squad")
	return b

static func _visage(app: Control, pid: String, largeur: int, ligne: Dictionary = {}) -> Control:
	var connu: Dictionary = ligne.merged({"id": pid})
	for p: Variant in app.model.get("squad", []):
		if p is Dictionary and str(p.get("id", "")) == pid: connu = p
	var visage := G.portrait(posmod(pid.hash(), 32), largeur, connu)
	visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visage.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return visage

static func _deux_lignes() -> VBoxContainer:
	var v := C.v(0)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	return v

static func _ligne(app: Control, j: Dictionary, tous: Array, isos: Array, l: Dictionary) -> Control:
	var id_noeud := str(j.id).replace(":", "_")
	var duo := _rangee(C.px(106), "InternationalAbsence_" + id_noeud)
	var rang: HBoxContainer = duo[1]
	# Joueur, poste, rôle au club.
	var cj := _cellule(l.joueur)
	rang.add_child(cj[0])
	cj[1].add_child(_visage(app, str(j.id), C.px(56), j))
	var v := _deux_lignes()
	C.fill(v)
	cj[1].add_child(v)
	var role := str(j.role)
	var puce: Control = null
	if not role.is_empty():
		var court := "Hors gr." if role == "Hors groupe" else role
		var teinte: Color = Charte.DORE if role == "Titulaire" else (Charte.MORAL if role == "Remplaçant" else Charte.IVOIRE_2)
		puce = _visuel()._puce(court.to_upper(), teinte, "", 17)
		puce.name = "Role"
	var place: float = l.joueur - C.px(56) - (C.px(46) if l.etroit else C.px(70)) - (puce.get_combined_minimum_size().x if puce != null else 0.0)
	v.add_child(_nom_joueur(app, str(j.id), str(j.nom), "InternationalAbsencePlayer_" + id_noeud, maxf(40.0, place), 24, true))
	var poste := C.label(str(j.pos), 19, Charte.IVOIRE_2, false)
	poste.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(poste)
	if puce != null: cj[1].add_child(puce)
	# Convocation.
	var cc := _cellule(l.conv, C.px(16))
	rang.add_child(cc[0])
	var pastille: Control
	match str(j.genre):
		"convoque": pastille = _visuel()._puce("Confirmé", TEINTES[0], "check", 18)
		"revenu": pastille = _visuel()._puce("Revenu", TEINTES[0], "check", 18)
		_:
			var teinte: Color = TEINTES[0] if j.chance == "probable" else (JAUNE if j.chance == "possible" else TEINTES[3])
			pastille = _visuel()._puce(CHANCES.get(j.chance, "—"), teinte, "", 18)
	pastille.name = "Convocation"
	cc[1].add_child(pastille)
	# Absences sur les matchs.
	var frise := _frise_joueur(app, j, isos)
	frise.name = "Matchs"
	rang.add_child(frise)
	# Doublure.
	var cd := _cellule(l.doublure, C.px(18))
	rang.add_child(cd[0])
	var d := doublure(app, j, tous)
	if d.is_empty():
		var rien := C.label("—", 22, Charte.IVOIRE_3)
		rien.name = "SansDoublure"
		rien.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cd[1].add_child(rien)
	elif l.etroit:
		var b := _bouton_plat("DispoDoublure_" + id_noeud, "Doublure · " + str(d.name), _visuel()._ouvrir_joueur.bind(app, str(d.id)))
		b.custom_minimum_size = Vector2(maxi(26, C.px(52)), maxi(26, C.px(52)))
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.set_meta("entity_kind", "player")
		b.set_meta("entity_id", str(d.id))
		var visage := _visage(app, str(d.id), C.px(44), d)
		b.add_child(visage)
		visage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cd[1].add_child(b)
	else:
		cd[1].add_child(_visage(app, str(d.id), C.px(44), d))
		var vd := _deux_lignes()
		C.fill(vd)
		cd[1].add_child(vd)
		vd.add_child(_nom_joueur(app, str(d.id), str(d.name), "DispoDoublure_" + id_noeud, l.doublure - C.px(90), 21, false))
		vd.add_child(C.label("doublure", 18, Charte.IVOIRE_2, false))
	SurvolLigne.poser(duo[0])
	return duo[0]

static func _titre_colonne(app: Control, etat: Dictionary, texte: String, cle: String) -> Button:
	var actif := str(etat.tri) == cle
	var b := _bouton_plat("Tri_" + cle, "Trier par " + texte.to_lower(), func():
		if str(etat.tri) == cle: etat.asc = not etat.asc
		else:
			etat.tri = cle
			etat.asc = true
		app._render(false))
	b.text = texte + ((" ▲" if etat.asc else " ▼") if actif else "")
	b.clip_text = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	C.fill(b)
	b.custom_minimum_size.y = maxi(25, C.px(36))
	b.add_theme_font_override("font", C.BOLD)
	b.add_theme_font_size_override("font_size", C.font_px(17))
	for e in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(e, Charte.IVOIRE if actif else Charte.IVOIRE_3)
	return b

# ---------------------------------------------------------------- panneau

## Le panneau : en-tête des matchs et ligne « Joueurs absents » fixes, seule la liste des joueurs défile.
static func panneau(app: Control, etat: Dictionary, tous: Array, visibles: Array, state: Dictionary) -> Control:
	var l := _largeurs(app)
	var colonnes := matchs(app, str(state.get("date", "")))
	var isos: Array = colonnes.map(func(f: Dictionary): return str(f.iso))
	var liste := C.v(0)
	liste.name = "SelectionsListe"
	var tete := MarginContainer.new()
	liste.add_child(tete)
	var fixe := C.v(0)
	tete.add_child(fixe)

	var entete := _rangee(C.px(70) if l.etroit else C.px(128), "SelectionsEntetes")
	if l.etroit: entete[0].custom_minimum_size.y = C.px(112)
	fixe.add_child(entete[0])
	var c1 := _cellule(l.joueur)
	entete[1].add_child(c1[0])
	c1[1].add_child(_titre_colonne(app, etat, "JOUEUR · RÔLE AU CLUB", "nom"))
	var c2 := _cellule(l.conv, C.px(16))
	entete[1].add_child(c2[0])
	c2[1].add_child(_titre_colonne(app, etat, "CONVOCATION", "chance"))
	var zone_matchs := _zone()
	zone_matchs.name = "DispoMatchs"
	entete[1].add_child(zone_matchs)
	var tetes: Array = []
	for i in colonnes.size(): tetes.append(_entete_match(app, colonnes[i], i, l.etroit))
	_etaler(zone_matchs, tetes, 0)
	var c3 := _cellule(l.doublure, C.px(18))
	entete[1].add_child(c3[0])
	var titre_d: Control = C.icon("people", 26, Charte.IVOIRE_3) if l.etroit else C.label("DOUBLURE", 17, Charte.IVOIRE_3, true, 700)
	titre_d.tooltip_text = "Doublure"
	titre_d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c3[1].add_child(titre_d)

	var absents := _rangee(C.px(76), "DispoAbsentsRangee")
	fixe.add_child(absents[0])
	var a1 := _cellule(l.joueur)
	absents[1].add_child(a1[0])
	var titre := C.label("JOUEURS ABSENTS", 19, Charte.IVOIRE, true, 700)
	titre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	a1[1].add_child(titre)
	var a2 := _cellule(l.conv, C.px(16))
	absents[1].add_child(a2[0])
	for i in TEINTES.size():
		var point := Panel.new()
		point.name = "DispoLegende_%d" % i
		var s := C.box(TEINTES[i], Color.TRANSPARENT, Charte.RAYON_PILULE, 0)
		s.shadow_size = 0
		point.add_theme_stylebox_override("panel", s)
		point.custom_minimum_size = Vector2(C.px(34), C.px(30))
		point.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		point.tooltip_text = ["0 absent", "1 absent", "2 absents", "3 absents et plus"][i]
		a2[1].add_child(point)
	var zone_jours := _zone()
	absents[1].add_child(zone_jours)
	var jours: Array = []
	for i in colonnes.size():
		var iso: String = isos[i]
		var n: int = -1 if inconnu(state, iso) else tous.filter(func(j: Dictionary): return absent_le(j, iso)).size()
		jours.append(_pastille_absents(app, colonnes[i], i, n))
	_etaler(zone_jours, jours, 0)
	var a3 := _cellule(l.doublure)
	absents[1].add_child(a3[0])

	var corps := C.v(0)
	corps.name = "SelectionsListeLignes"
	C.fill(corps)
	var rangs: Array = visibles.duplicate()
	if str(etat.tri) == "nom" or str(etat.tri) == "chance":
		var asc: bool = etat.asc
		var cle := str(etat.tri)
		rangs.sort_custom(func(a: Dictionary, b: Dictionary):
			var x: Variant = a.nom if cle == "nom" else ["probable", "possible", "peu_probable"].find(a.chance)
			var y: Variant = b.nom if cle == "nom" else ["probable", "possible", "peu_probable"].find(b.chance)
			if x == y: return str(a.nom) < str(b.nom)
			return (x < y) if asc else (x > y))
	for j: Dictionary in rangs: corps.add_child(_ligne(app, j, tous, isos, l))
	if rangs.is_empty():
		var complet: Button = _visuel()._pilule("Groupe au complet", Charte.CONDITION, func(): app._navigate("Composition"), "DispoGroupeComplet", "check", 20)
		var marge := MarginContainer.new()
		marge.add_theme_constant_override("margin_left", C.px(24)); marge.add_theme_constant_override("margin_top", C.px(12))
		complet.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		marge.add_child(complet)
		corps.add_child(marge)
	var defile: ScrollContainer = _visuel()._defilant(corps)
	defile.follow_focus = true
	liste.add_child(defile)
	# La barre de défilement rétrécit les lignes : l'en-tête se resserre d'autant, les colonnes restent alignées.
	var barre := defile.get_v_scroll_bar()
	var aligner := func(): tete.add_theme_constant_override("margin_right", int(barre.size.x) if barre.visible else 0)
	barre.visibility_changed.connect(aligner)
	barre.resized.connect(aligner)
	return _visuel()._habiller_liste(liste)
