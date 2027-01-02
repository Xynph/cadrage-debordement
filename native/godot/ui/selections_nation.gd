extends RefCounted
## Fiche d'une sélection nationale (clic sur une nation de Sélections), maquette B « Le terrain et la frise » (07/12/2026) :
## bandeau aux couleurs de la nation (rang mondial, bilan, prochain match, joueurs du club convoqués), XV posé sur un
## terrain à gauche (commande national_xv, lecture seule), frise de la saison, listes À venir / Derniers résultats et
## classement à droite. Tout est cliquable ; aucune donnée inventée : absent du moteur = rien affiché.

const Charte = preload("res://ui/charte.gd")
const C = preload("res://ui/immersive08/components.gd")
const PastillesClub = preload("res://ui/immersive08/pastilles_club.gd")
const Visuel = preload("res://ui/selections_visuel.gd")
const SelVue = preload("res://ui/selections_vue.gd")
const Carte = preload("res://ui/carte_joueur_survol.gd")
const Agenda = preload("res://ui/agenda_calendrier.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Rencontres = preload("res://ui/selections_rencontres.gd")
const Pitch = preload("res://ui/immersive08/tactics_vertical.gd")
const FicheClub = preload("res://ui/immersive08/club_sheet_canvas.gd")
const Jeu = preload("res://ui/game_skin.gd")
const FicheCommune = preload("res://ui/immersive08/fiche_commune.gd")

const MOIS_FRISE := ["Juil.", "Août", "Sept.", "Oct.", "Nov.", "Déc.", "Janv.", "Févr.", "Mars", "Avr.", "Mai", "Juin", "Juil."]

static func _iv() -> GDScript: return load("res://ui/international_view.gd")

# ---------------------------------------------------------------- données (tout vient du moteur)

static func lire(app: Control, team: Dictionary) -> Dictionary:
	var iv := _iv()
	var international: Dictionary = app.model.get("international", {}) if app.model.get("international") is Dictionary else {}
	var id := str(team.get("id", ""))
	var today: String = iv._today(app.model)
	var rang := 0
	var points := 0.0
	var classement: Variant = international.get("rankings")
	if classement is Array:
		for r: Variant in classement:
			if r is Dictionary and str(r.get("nation", "")) == id:
				rang = int(r.get("rank", 0))
				points = float(r.get("points", 0))
	var bilan := {"v": 0, "n": 0, "d": 0, "pour": 0, "contre": 0, "joues": 0}
	# Compétition qui porte le bilan affiché : celle du dernier match joué (la tuile BILAN l'ouvre).
	var dernier_joue := ""
	var edition_bilan := {}
	var prochain := {}
	var editions: Array = []
	for edition: Dictionary in international.get("editions", []):
		var rencontres: Array = []
		for f: Dictionary in edition.get("fixtures", []):
			if str(f.get("homeId", "")) == id or str(f.get("awayId", "")) == id: rencontres.append(f)
		if rencontres.is_empty(): continue
		rencontres.sort_custom(func(a: Dictionary, b: Dictionary): return str(a.get("date", "")) < str(b.get("date", "")))
		var rang_edition := {}
		for table: Variant in edition.get("tables", []):
			if not table is Dictionary: continue
			for row: Variant in table.get("rows", []):
				if row is Dictionary and str(row.get("teamId", "")) == id: rang_edition = (row as Dictionary).duplicate()
		var avenir_date := ""
		for f: Dictionary in rencontres:
			var date := str(f.get("date", "")).substr(0, 10)
			var res: Variant = f.get("result")
			if res is Dictionary:
				var domicile := str(f.get("homeId", "")) == id
				var nous := int(res.get("home" if domicile else "away", 0))
				var eux := int(res.get("away" if domicile else "home", 0))
				bilan.joues += 1
				if edition_bilan.is_empty() or date > dernier_joue:
					dernier_joue = date
					edition_bilan = edition
				bilan.pour += nous
				bilan.contre += eux
				var lettre := Agenda._code_nation(res, domicile, id)
				if lettre == "V": bilan.v += 1
				elif lettre == "D": bilan.d += 1
				else: bilan.n += 1
			elif not date.is_empty() and date >= today:
				if avenir_date.is_empty() or date < avenir_date: avenir_date = date
				if prochain.is_empty() or date < str(prochain.date):
					prochain = {"date": date, "fixture": f, "adv": str(f.get("awayId", "")) if str(f.get("homeId", "")) == id else str(f.get("homeId", "")), "edition": edition}
		var cle := str(edition.get("id", "")) + " " + str(edition.get("name", ""))
		editions.append({"edition": edition, "titre": iv._edition_title(edition, iv._edition_year(edition)), "couleur": iv.couleur_competition(cle),
			"rencontres": rencontres, "classement": rang_edition, "avenir": avenir_date, "dernier": str(rencontres.back().get("date", ""))})
	# En cours ou à venir d'abord (le plus proche en tête), puis les terminées (la plus récente en tête).
	editions.sort_custom(func(a: Dictionary, b: Dictionary):
		var a_av := not str(a.avenir).is_empty()
		var b_av := not str(b.avenir).is_empty()
		if a_av != b_av: return a_av
		if a_av: return str(a.avenir) < str(b.avenir)
		return str(a.dernier) > str(b.dernier))
	var convoques: Array = []
	var vus := {}
	for convocation: Dictionary in international.get("callups", []):
		if str(convocation.get("nation", "")) != id: continue
		for p: Variant in convocation.get("players", []):
			if not p is Dictionary: continue
			vus[str((p as Dictionary).get("id", ""))] = true
			convoques.append({"p": p, "from": str(convocation.get("from", "")), "through": str(convocation.get("through", ""))})
	var dispo: Variant = international.get("availability")
	if dispo is Dictionary and dispo.get("players") is Array:
		for p: Variant in dispo.players:
			if p is Dictionary and str((p as Dictionary).get("nation", "")) == id and not vus.has(str((p as Dictionary).get("id", ""))):
				convoques.append({"p": p, "from": str(p.get("from", "")), "through": str(p.get("through", ""))})
	return {"id": id, "name": str(team.get("name", id)), "today": today, "classement": classement if classement is Array else [], "noms": iv._team_names(international), "rang": rang, "points": points,
		"bilan": bilan, "edition_bilan": edition_bilan, "prochain": prochain, "editions": editions, "convoques": convoques}

static func _source(app: Control, pid: String) -> String:
	if pid.is_empty(): return ""
	for source: String in ["squad", "market"]:
		var liste: Variant = app.model.get(source, [])
		if liste is Array and (liste as Array).any(func(p: Variant): return p is Dictionary and str(p.get("id", "")) == pid): return source
	return ""

static func _fiche(app: Control, p: Dictionary) -> Dictionary:
	var pid := str(p.get("id", ""))
	var source := _source(app, pid)
	if source.is_empty(): return p
	for person: Variant in app.model.get(source, []):
		if person is Dictionary and str(person.get("id", "")) == pid: return person
	return p

# ---------------------------------------------------------------- petites pièces

static func _pastille(texte: String, couleur: Color, icone: String = "", taille: int = 20, id: String = "") -> Control:
	var p := PastillesClub.pastille(texte, couleur, icone, "", taille, id)
	SelVue._ignorer(p)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p

static func _txt(texte: String, taille: int, couleur: Color = Charte.IVOIRE) -> Label:
	return SelVue._texte_ligne(texte, couleur, taille)

static func _rang_texte(n: int) -> String:
	# Féminin : « Classée 1re » (la sélection).
	return "1re" if n == 1 else "%de" % n

## Onglet Compétitions sur CETTE édition (année, compétition, poule de la sélection ; Rencontres s'il n'y a pas de
## classement). Passe par l'historique : « Précédent » revient à la fiche.
static func _ouvrir_competition(app: Control, edition: Dictionary, nid: String) -> void:
	Visuel._fermer_fenetre(app)
	var tables: Array = edition.get("tables", []) if edition.get("tables") is Array else []
	var poule := 0
	for i in tables.size():
		if (tables[i].get("rows", []) as Array).any(func(r: Dictionary): return str(r.get("teamId", "")) == nid): poule = i
	app.navigation_controller.open_entity({"kind": "menu", "route": "Sélections", "section": "editions",
		"edition": {"year": _iv()._edition_year(edition), "edition": edition.get("id", ""), "mode": 1 if tables.is_empty() else 0, "page": 0, "pool": poule}})

## Page Disponibilités, réduite aux joueurs de cette sélection.
static func _ouvrir_disponibilites(app: Control, nid: String) -> void:
	Visuel._fermer_fenetre(app)
	app.navigation_controller.open_entity({"kind": "menu", "route": "Sélections", "section": "availability", "nation": nid})

static func _ouvrir_adversaire(app: Control, nid: String) -> void:
	if nid.is_empty() or _iv().team_by_id(app.model, nid).is_empty(): return
	Visuel._fermer_fenetre(app)
	app.navigation_controller.open_entity({"kind": "nation", "id": nid})

static func _retour(app: Control) -> Button:
	var retour := Visuel._pilule("← Retour" if _iv().nation_only(app.model) else "← Sélections", Charte.IVOIRE_2, func():
		Visuel._fermer_fenetre(app)
		app.management_ui.international.navigation_id = ""
		app._render(false), "InternationalNationDirectory", "", 20)
	retour.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return retour

static func _pilule_competition(app: Control, e: Dictionary, nid: String, taille: int = 22) -> Button:
	var edition: Dictionary = e.edition
	var texte := str(e.titre)
	var c: Dictionary = e.classement
	if not c.is_empty() and int(c.get("played", 0)) > 0: texte += " · %s · %d pts" % [_rang_texte(int(c.get("rank", 0))), int(c.get("points", 0))]
	var b := Visuel._pilule(texte, e.couleur, func(): _ouvrir_competition(app, edition, nid), "NationCompetition_" + str(edition.get("id", "")).validate_node_name(), "trophy", taille)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b

static func _resultat(d: Dictionary, f: Dictionary) -> Control:
	var res: Variant = f.get("result")
	if res is Dictionary:
		var domicile: bool = str(f.get("homeId", "")) == str(d.id)
		var lettre := Agenda._code_nation(res, domicile, str(d.id))
		var couleur := PastillesClub.VERT if lettre == "V" else (PastillesClub.ROUGE if lettre == "D" else Charte.IVOIRE_2)
		# Score de son côté d'abord, comme le calendrier du sélectionneur et le Bureau.
		var pour := int(res.get("home" if domicile else "away", 0))
		var contre := int(res.get("away" if domicile else "home", 0))
		return _pastille("%s %d – %d" % [lettre, pour, contre], couleur, "", 23)
	var date := str(f.get("date", "")).substr(0, 10)
	return _pastille("À venir", PastillesClub.BLEU, "clock", 20) if date >= str(d.today) else _pastille("—", Charte.IVOIRE_2, "", 20)

# ---------------------------------------------------------------- page : entrée

static func page(app: Control, team: Dictionary) -> Control:
	var d := lire(app, team)
	var page := C.v(14)
	page.name = "InternationalNationDetails"
	C.fill(page, true)
	page.set_meta("nation_id", str(team.get("id", "")))
	page.add_child(_bandeau(app, d, team))
	var corps := C.h(14)
	corps.name = "NationCorps"
	C.fill(corps, true)
	page.add_child(corps)
	var gauche := _bloc_xv(app, d, team)
	var droite := _bloc_rencontres(app, d)
	C.fill(gauche, true, 45.0 if C.dense() else 46.0)
	C.fill(droite, true, 55.0 if C.dense() else 54.0)
	corps.add_child(gauche)
	corps.add_child(droite)
	Visuel.marquer(page)
	if xv_connu(app, str(d.id)).is_empty():
		page.ready.connect(func(): _demander_xv.call_deferred(app.get_instance_id(), page.get_instance_id(), str(d.id)), CONNECT_ONE_SHOT)
	return page

# ---------------------------------------------------------------- XV (lecture seule du moteur)

## Instant de carrière (et feuille du manager) : un XV gardé n'est plus servi après une journée, un match ou un choix.
static func _instant(app: Control) -> String:
	return FicheClub.stamp(app) + "|" + str(app.model.get("international", {}).get("feuille", {}))

static func xv_connu(app: Control, nid: String) -> Dictionary:
	var instant := _instant(app)
	var cache: Variant = app.get_meta("national_xv_cache", {})
	if not (cache is Dictionary and cache.get("stamp") == instant): cache = {"stamp": instant, "xv": {}}
	var frais: Variant = app.model.get("nationalXV")
	if frais is Dictionary and str(frais.get("nation", "")) == nid and app.get_meta("national_xv_demande", "") == instant + nid:
		cache.xv[nid] = frais
	app.set_meta("national_xv_cache", cache)
	return cache.xv.get(nid, {})

## Appel différé : identifiants seulement, l’application ou la page peuvent avoir disparu entre-temps.
static func _demander_xv(app_id: int, page_id: int, nid: String) -> void:
	if not is_instance_id_valid(page_id) or not is_instance_id_valid(app_id): return
	var app := instance_from_id(app_id) as Control
	if app == null or app.waiting: return
	var page := instance_from_id(page_id) as Control
	if page == null or not page.is_inside_tree() or app.route != "Sélections": return
	var cle := _instant(app) + nid
	# Refus du moteur : pas de nouvelle demande en boucle pour le même instant.
	if app.get_meta("national_xv_demande", "") == cle and app.last_command == "national_xv" and not app.bridge.last_response_ok: return
	app.set_meta("national_xv_demande", cle)
	app._command("national_xv", {"nation": nid})

# ---------------------------------------------------------------- bandeau de la nation

## Fond du bandeau : aplat à la couleur du drapeau puis deux liserés en biais.
class Bandes extends Control:
	var couleur := Color.WHITE
	func _draw() -> void:
		var h := size.y
		var biais := h * .28
		var bande := func(x0: float, x1: float, teinte: Color):
			draw_colored_polygon(PackedVector2Array([Vector2(x0 + biais, 0), Vector2(x1 + biais, 0), Vector2(x1, h), Vector2(x0, h)]), teinte)
		bande.call(-biais, C.px(234), couleur.darkened(.35))
		bande.call(C.px(234), C.px(252), Charte.IVOIRE)
		bande.call(C.px(252), C.px(280), couleur)

static func _bandeau(app: Control, d: Dictionary, team: Dictionary) -> Control:
	var cadre := PanelContainer.new()
	cadre.name = "NationBandeau"
	cadre.set_meta("immersive_style_applied", true)
	cadre.add_theme_stylebox_override("panel", C.box(Charte.PANNEAU, Color.TRANSPARENT, Charte.RAYON_PANNEAU, 0))
	cadre.custom_minimum_size.y = C.px(174)
	cadre.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var fond := Bandes.new()
	fond.couleur = Rencontres.couleur_nation(team, Charte.MORAL)
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(fond)
	var marge := MarginContainer.new()
	marge.add_theme_constant_override("margin_left", C.px(52))
	marge.add_theme_constant_override("margin_right", C.px(34))
	cadre.add_child(marge)
	var rangee := C.h(18)
	marge.add_child(rangee)
	rangee.add_child(SelVue._drapeau(app, d.id, 158))
	var espace := Control.new()
	espace.custom_minimum_size.x = C.px(90)
	rangee.add_child(espace)
	var identite := C.v(4)
	C.fill(identite)
	identite.alignment = BoxContainer.ALIGNMENT_CENTER
	rangee.add_child(identite)
	# « Bureau » du sélectionneur sans club est une entrée du menu : rien au-dessus.
	if not (_iv().nation_only(app.model) and str(d.id) == str(app.model.international.get("nation", ""))):
		var retour := _retour(app)
		retour.add_theme_font_size_override("font_size", maxi(13, C.px(23)))
		retour.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		identite.add_child(retour)
	var nom := str(d.name)
	var titre := SelVue._anton(nom, 76 if nom.length() <= 12 else 50, Charte.IVOIRE)
	titre.name = "InternationalNationName"
	# Le texte garde sa casse (lecture, accessibilité) ; seules les capitales sont affichées.
	titre.uppercase = true
	titre.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	identite.add_child(titre)
	rangee.add_child(_chiffres(app, d))
	return cadre

## Chiffre du bandeau : légende en couleur, contenu, trait à gauche ; cliquable seulement s'il mène quelque part.
static func _tuile(legende: String, couleur: Color, contenu: Control, id: String, action: Callable, lu: String) -> Control:
	var carte := PanelContainer.new()
	carte.name = id
	carte.set_meta("immersive_style_applied", true)
	var style := C.box(Color.TRANSPARENT, Color.TRANSPARENT, 0, 0)
	style.shadow_size = 0
	style.border_color = Color(Charte.IVOIRE, .14)
	style.border_width_left = 1
	style.content_margin_left = C.px(24 if C.dense() else 32)
	style.content_margin_right = C.px(6)
	carte.add_theme_stylebox_override("panel", style)
	carte.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var col := C.v(6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carte.add_child(col)
	col.add_child(C.label(legende, 21, couleur, true, 700))
	contenu.custom_minimum_size.y = maxf(contenu.custom_minimum_size.y, C.px(52))
	SelVue._ignorer(contenu)
	col.add_child(contenu)
	if action.is_valid(): SelVue._plat(carte, action, id + "Lien", "%s · %s" % [legende, lu])
	return carte

static func _chiffres(app: Control, d: Dictionary) -> Control:
	var tuiles := C.h(6)
	tuiles.name = "NationChiffres"
	tuiles.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var b: Dictionary = d.bilan
	var pr: Dictionary = d.prochain
	var rang := int(d.rang)

	var voir_rang := Callable()
	if not (d.classement as Array).is_empty(): voir_rang = func(): SelVue._fenetre_classement(app, d.classement, str(d.id))
	var ligne_rang := C.h(10)
	ligne_rang.add_child(SelVue._anton("—" if rang <= 0 else _rang_texte(rang), 48, Charte.IVOIRE))
	if rang > 0: ligne_rang.add_child(_pastille(("%.2f" % float(d.points)).replace(".", ",") + " pts", PastillesClub.BLEU, "", 23))
	tuiles.add_child(_tuile("RANG MONDIAL", PastillesClub.BLEU, ligne_rang, "NationChiffreRang", voir_rang, "—" if rang <= 0 else str(rang)))

	var voir_bilan := Callable()
	var edition_bilan: Dictionary = d.edition_bilan
	if not edition_bilan.is_empty(): voir_bilan = func(): _ouvrir_competition(app, edition_bilan, str(d.id))
	var joues := int(b.joues)
	var suite := C.h(4)
	if joues == 0: suite.add_child(SelVue._anton("—", 48, Charte.IVOIRE))
	else:
		var passes := _rencontres(d, true)
		passes.reverse()
		for r: Dictionary in passes.slice(maxi(0, passes.size() - (5 if C.dense() else 7))):
			suite.add_child(_rond(_lettre(d, r.f), 36))
	var total := "—" if joues == 0 else "%d-%d-%d" % [b.v, b.n, b.d]
	tuiles.add_child(_tuile("BILAN" if joues == 0 else "BILAN " + total, PastillesClub.VERT, suite, "NationChiffreBilan", voir_bilan, total))

	var adv := "" if pr.is_empty() or str(pr.adv).is_empty() else str(d.noms.get(pr.adv, pr.adv))
	var voir_adversaire := Callable()
	if not pr.is_empty() and not _iv().team_by_id(app.model, str(pr.adv)).is_empty(): voir_adversaire = func(): _ouvrir_adversaire(app, str(pr.adv))
	var ligne_pr := C.h(8)
	ligne_pr.add_child(SelVue._anton("—" if pr.is_empty() else SelVue._jj_mm(str(pr.date)), 48, Charte.IVOIRE))
	if not adv.is_empty():
		ligne_pr.add_child(SelVue._drapeau(app, str(pr.adv), 46))
		if not C.dense(): ligne_pr.add_child(_txt(adv.to_upper(), 23, Charte.IVOIRE))
	tuiles.add_child(_tuile("PROCHAIN MATCH", Charte.INTENSIF, ligne_pr, "NationChiffreProchain", voir_adversaire, adv))

	# Sans club, pas de joueurs « du club ».
	if _iv().nation_only(app.model): return tuiles
	var disponibilites: Dictionary = load("res://ui/international_availability.gd").data(app.model)
	var n := int(disponibilites.get("clubCallupCounts", {}).get(str(d.id), 0))
	var voir_convoques := Callable()
	# Aucun convoqué : chiffre neutre et sans clic.
	if n > 0 and not disponibilites.is_empty(): voir_convoques = func(): _ouvrir_disponibilites(app, str(d.id))
	var ligne_n := C.h(6)
	ligne_n.add_child(SelVue._anton(str(n), 48, Charte.IVOIRE if n > 0 else Charte.IVOIRE_2))
	var visages := 0
	for e: Dictionary in d.convoques:
		var pid := str(e.p.get("id", ""))
		if visages >= mini(n, 3) or _source(app, pid) != "squad": continue
		ligne_n.add_child(SelVue._portrait(app.model.get("squad", []), pid, str(e.p.get("name", "")), 46, e.p))
		visages += 1
	tuiles.add_child(_tuile("DU CLUB CONVOQUÉS", Charte.REPOS if n > 0 else Charte.IVOIRE_2, ligne_n, "NationChiffreConvoques", voir_convoques, str(n)))
	return tuiles

# ---------------------------------------------------------------- terrain

static func _bloc_xv(app: Control, d: Dictionary, team: Dictionary) -> Control:
	var panneau := SelVue._panneau("NationXV", 16)
	var col := C.v(10)
	panneau.add_child(col)
	var xv := xv_connu(app, str(d.id))
	var tete := C.h(10)
	col.add_child(tete)
	tete.add_child(C.icon("people", 30, Charte.IVOIRE_2))
	var titre := SelVue._anton("MON XV" if str(xv.get("source", "")) == "feuille" else "LE XV PROBABLE", 36, Charte.IVOIRE)
	titre.name = "NationXVTitre"
	tete.add_child(titre)
	var pelouse := Pitch.Pelouse.new()
	pelouse.name = "NationTerrain"
	pelouse.clip_contents = true
	C.fill(pelouse, true)
	pelouse.custom_minimum_size.y = C.px(380)
	col.add_child(pelouse)
	var joueurs: Array = xv.get("players", []) if xv.get("players") is Array else []
	var couleur := Rencontres.couleur_nation(team, Charte.MORAL)
	var cartes := {}
	var a_remplir: bool = str(xv.get("source", "")) == "feuille" and not _iv()._editable_fixture(app.model).is_empty() and not _iv().Sheet.slots(app.model.get("international", {})).is_empty()
	for i in joueurs.size():
		var carte := _maillot(app, joueurs[i], i + 1, couleur, a_remplir)
		pelouse.add_child(carte)
		cartes[i + 1] = carte
	var placer := func():
		pelouse.cadre = Rect2(Vector2.ZERO, pelouse.size)
		pelouse.queue_redraw()
		for numero: int in cartes:
			var carte: Control = cartes[numero]
			var f: Vector2 = Pitch.PLACES[numero]
			if C.dense(): f.x = float(Pitch.PLACES_COMPACTES.get(numero, f.x))
			# Rangées réparties sur toute la hauteur : la première et la dernière restent entières.
			var t := (f.y - .19) / (.905 - .19)
			var centre := Vector2(f.x * pelouse.size.x, lerpf(carte.size.y / 2.0 + C.px(6), pelouse.size.y - carte.size.y / 2.0 - C.px(4), t))
			carte.position = (centre - carte.size / 2.0).clamp(Vector2.ZERO, (pelouse.size - carte.size).max(Vector2.ZERO)).round()
	pelouse.resized.connect(placer)
	pelouse.ready.connect(placer, CONNECT_ONE_SHOT)
	return panneau

static func _nom_maillot(p: Dictionary) -> String:
	# Joueurs de complément du moteur (« Renfort CHI 07 ») : pas de nom propre à montrer.
	var nom := str(p.get("name", ""))
	if p.get("renfort", false) and nom.begins_with("Renfort"): return "Renfort"
	return nom.substr(nom.find(" ") + 1) if nom.find(" ") >= 0 else nom

static func _maillot(app: Control, joueur: Variant, numero: int, couleur: Color, feuille: bool = false) -> Control:
	var p: Dictionary = joueur if joueur is Dictionary else {}
	var visage_px := 74
	var carte := Control.new()
	carte.name = "NationMaillot_%d" % numero
	carte.size = Vector2(C.px(176), C.px(visage_px + 30))
	carte.custom_minimum_size = carte.size
	carte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cx := 88.0
	var disque := Panel.new()
	disque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rond := C.box(Charte.PANNEAU_3, couleur, Charte.RAYON_PILULE, 0)
	rond.set_border_width_all(maxi(2, C.px(3)))
	rond.set_corner_radius_all(999)
	disque.add_theme_stylebox_override("panel", rond)
	disque.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	carte.add_child(disque)
	D.place(disque, Rect2(cx - visage_px / 2.0, 0, visage_px, visage_px))
	if not p.is_empty():
		var visage := Jeu.portrait(posmod(str(p.get("id", "")).hash(), 32), C.px(visage_px), p)
		visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
		disque.add_child(visage)
		visage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pastille_numero := D.rect(carte, Rect2(cx - visage_px / 2.0 - 14, -2, 32, 32), Charte.PANNEAU, Charte.RAYON_PILULE)
	pastille_numero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	D.text(pastille_numero, 16, 24, str(numero), 20, Charte.IVOIRE, 800, 32, HORIZONTAL_ALIGNMENT_CENTER, true)
	if not p.is_empty():
		var connaissance: Variant = p.get("knowledge")
		var notre: bool = connaissance is Dictionary and connaissance.get("owned", false) == true
		var lettre := Notation.lettre_niveau(app.model, p, notre)
		# Niveau inconnu du staff (joueur jamais observé, renfort) : rien, jamais une lettre inventée.
		if int(lettre.get("bas", -1)) >= 0:
			Notation.pastille_note(carte, cx + visage_px / 2.0 - 16, visage_px - 16, lettre, 36, "Niveau")
	var plaque := PanelContainer.new()
	plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fond := C.box(Color(Charte.PANNEAU, .88), Color.TRANSPARENT, Charte.RAYON_PETIT, 0)
	fond.content_margin_left = C.px(8)
	fond.content_margin_right = C.px(8)
	plaque.add_theme_stylebox_override("panel", fond)
	var nom := C.label("—" if p.is_empty() else _nom_maillot(p).to_upper(), 21, Charte.IVOIRE_2 if p.is_empty() or p.get("renfort", false) else Charte.IVOIRE, true, 700)
	nom.name = "Nom"
	nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plaque.add_child(nom)
	carte.add_child(plaque)
	var cadrer := func():
		var large := plaque.get_combined_minimum_size().x
		if large > carte.size.x:
			nom.clip_text = true
			large = carte.size.x
		elif nom.clip_text: large = carte.size.x
		plaque.size = Vector2(large, plaque.get_combined_minimum_size().y)
		plaque.position = Vector2((carte.size.x - large) / 2.0, carte.size.y - plaque.size.y).round()
	plaque.minimum_size_changed.connect(cadrer)
	carte.ready.connect(cadrer, CONNECT_ONE_SHOT)
	var pid := str(p.get("id", ""))
	# « selection » : un convoqué de la sélection dirigée a sa fiche, comme sur la feuille de match.
	var cible := {"kind": "player", "id": pid, "selection": true}
	if not pid.is_empty() and app.navigation_controller.entity_available(cible):
		var lien := SelVue._plat(carte, func(): app.navigation_controller.open_entity(cible.duplicate()), "NationXVJoueur_" + pid.validate_node_name(), "Consulter la fiche · " + str(p.get("name", "")))
		lien.tooltip_text = ""
		lien.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		lien.set_meta("entity_kind", "player")
		lien.set_meta("entity_id", pid)
		var source := _source(app, pid)
		if not FicheCommune.trouver(app, pid, "selection").is_empty(): source = "selection"
		if not source.is_empty(): Carte.lier_info(app, lien, pid, source, Callable(), true)
	# Ma feuille, place encore libre : le rond mène à la Feuille de match.
	if p.is_empty() and feuille:
		var vide := SelVue._plat(carte, func(): app.navigation_controller.open_entity({"kind": "menu", "route": "Sélections", "section": "sheet"}), "NationXVVide_%d" % numero, "Feuille de match")
		vide.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return carte

# ---------------------------------------------------------------- rencontres : frise, listes, classement

static func _lettre(d: Dictionary, f: Dictionary) -> String:
	var res: Variant = f.get("result")
	return Agenda._code_nation(res, str(f.get("homeId", "")) == str(d.id), str(d.id)) if res is Dictionary else ""

static func _teinte(lettre: String) -> Color:
	return PastillesClub.VERT if lettre == "V" else (PastillesClub.ROUGE if lettre == "D" else Charte.IVOIRE_2)

## Pastille ronde V / N / D ; vide pour un match à venir.
static func _rond(lettre: String, cote: int) -> Control:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fond := C.box(Charte.PANNEAU if lettre.is_empty() else _teinte(lettre), Color(Charte.IVOIRE, .28) if lettre.is_empty() else Color.TRANSPARENT, Charte.RAYON_PILULE, 0)
	fond.set_corner_radius_all(999)
	fond.shadow_size = 0
	p.add_theme_stylebox_override("panel", fond)
	p.custom_minimum_size = Vector2(C.px(cote), C.px(cote))
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not lettre.is_empty():
		var l := C.label(lettre, int(cote * .55), Charte.PANNEAU, true, 800)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		p.add_child(l)
	return p

## Matchs de la sélection : joués (le plus récent d'abord) ou à venir (le plus proche d'abord).
static func _rencontres(d: Dictionary, joues: bool) -> Array:
	var rows: Array = []
	for e: Dictionary in d.editions:
		for f: Dictionary in e.rencontres:
			var date := str(f.get("date", "")).substr(0, 10)
			var fait: bool = f.get("result") is Dictionary
			if fait == joues and (joues or date >= str(d.today)): rows.append({"f": f, "e": e, "date": date})
	rows.sort_custom(func(a: Dictionary, b: Dictionary): return str(a.date) > str(b.date) if joues else str(a.date) < str(b.date))
	return rows

static func _adversaire(d: Dictionary, f: Dictionary) -> String:
	var autre: Variant = f.get("awayId") if str(f.get("homeId", "")) == str(d.id) else f.get("homeId")
	return autre if autre is String else ""

static func _bloc_rencontres(app: Control, d: Dictionary) -> Control:
	var panneau := SelVue._panneau("NationRencontres", 16)
	var col := C.v(8)
	panneau.add_child(col)
	var venir := _rencontres(d, false)
	var passes := _rencontres(d, true)
	var tete := HFlowContainer.new()
	tete.add_theme_constant_override("h_separation", C.px(8))
	tete.add_theme_constant_override("v_separation", C.px(6))
	col.add_child(tete)
	tete.add_child(C.icon("calendar", 30, Charte.IVOIRE_2))
	tete.add_child(SelVue._anton("RENCONTRES", 36, Charte.IVOIRE))
	if venir.size() + passes.size() > 0: tete.add_child(_pastille(str(venir.size() + passes.size()), Charte.IVOIRE_2, "", 22))
	for e: Dictionary in d.editions: tete.add_child(_pilule_competition(app, e, str(d.id), 22))
	if d.editions.is_empty():
		col.add_child(_pastille("Aucun match", PastillesClub.BLEU, "calendar", 20))
		return panneau
	col.add_child(_frise(app, d))
	var listes := C.h(24)
	listes.name = "NationListes"
	C.fill(listes, true)
	col.add_child(listes)
	listes.add_child(_liste(app, d, "NationAVenir", "À VENIR · %d" % venir.size(), Charte.INTENSIF, venir))
	listes.add_child(_liste(app, d, "NationResultats", "DERNIERS RÉSULTATS · %d" % passes.size(), PastillesClub.VERT, passes))
	var classement := _classement(app, d)
	if classement != null: col.add_child(classement)
	return panneau

## Liste compacte : autant de lignes entières que la place le permet (6 au plus, 5 en petite fenêtre).
static func _liste(app: Control, d: Dictionary, nom: String, titre: String, couleur: Color, rows: Array) -> Control:
	var col := C.v(2)
	col.name = nom
	C.fill(col, true)
	col.add_child(C.label(titre, 22, couleur, true, 800))
	var corps := Control.new()
	C.fill(corps, true)
	corps.clip_contents = true
	var hauteur := maxi(25, C.px(C.reach(54)))
	corps.custom_minimum_size.y = hauteur * 3
	col.add_child(corps)
	var lignes := C.v(0)
	corps.add_child(lignes)
	var boites: Array = []
	for r: Dictionary in rows.slice(0, 5 if C.dense() else 6):
		var ligne := _ligne(app, d, r, hauteur)
		lignes.add_child(ligne)
		boites.append(ligne)
	var ajuster := func():
		var place := corps.size.y
		for ligne: Control in boites:
			place -= ligne.get_combined_minimum_size().y
			ligne.visible = place >= -1.0
		lignes.size = Vector2(corps.size.x, 0)
	corps.resized.connect(ajuster)
	return col

static func _ligne(app: Control, d: Dictionary, r: Dictionary, hauteur: int) -> Control:
	var f: Dictionary = r.f
	var cadre := PanelContainer.new()
	cadre.name = "NationRencontre_" + str(f.get("id", r.date)).validate_node_name()
	cadre.set_meta("immersive_style_applied", true)
	var filet := C.box(Color.TRANSPARENT, Color.TRANSPARENT, 0, 0)
	filet.shadow_size = 0
	filet.border_color = Color(Charte.IVOIRE, .1)
	filet.border_width_top = 1
	cadre.add_theme_stylebox_override("panel", filet)
	cadre.custom_minimum_size.y = hauteur
	load("res://ui/survol_ligne.gd").rayer_ligne(cadre, -1)
	var rangee := C.h(10)
	cadre.add_child(rangee)
	var date := _txt(SelVue._jj_mm(str(r.date)), 23, Charte.IVOIRE)
	date.custom_minimum_size.x = C.px(70)
	rangee.add_child(date)
	var joue: bool = f.get("result") is Dictionary
	var adv := _adversaire(d, f)
	if not joue:
		var kind := "neutral" if f.get("neutralVenue", false) == true else ("home" if str(f.get("homeId", "")) == str(d.id) else "away")
		var lieu := C.icon(C.fixture_location_icon(kind), 24, Charte.REPOS if kind == "home" else Charte.IVOIRE_2)
		lieu.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rangee.add_child(lieu)
	if not adv.is_empty(): rangee.add_child(SelVue._drapeau(app, adv, 34))
	var nom := "À déterminer" if adv.is_empty() else str(d.noms.get(adv, adv))
	var cible: Control
	if not adv.is_empty() and not _iv().team_by_id(app.model, adv).is_empty():
		var lien := Button.new()
		lien.name = "OpenNation_" + adv.validate_node_name()
		lien.text = nom
		lien.flat = true
		C.style_bouton_lien(lien, 23, false)
		lien.alignment = HORIZONTAL_ALIGNMENT_LEFT
		lien.clip_text = true
		lien.accessibility_name = "Consulter la sélection · " + nom
		lien.set_meta("entity_kind", "nation")
		lien.set_meta("entity_id", adv)
		lien.pressed.connect(func(): _ouvrir_adversaire(app, adv))
		cible = lien
	else:
		cible = _txt(nom, 23, Charte.IVOIRE_2)
		(cible as Label).clip_text = true
	C.fill(cible)
	rangee.add_child(cible)
	if joue:
		rangee.add_child(_resultat(d, f))
	else:
		var e: Dictionary = r.e
		var coupe := Visuel._pilule("", e.couleur, func(): _ouvrir_competition(app, e.edition, str(d.id)), "NationLigneCompetition", "trophy", 20)
		coupe.accessibility_name = "Ouvrir la compétition · " + str(e.titre)
		coupe.tooltip_text = str(e.titre)
		coupe.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		coupe.custom_minimum_size = Vector2(maxi(25, C.px(52)), maxi(25, C.px(36)))
		rangee.add_child(coupe)
	return cadre

## Frise de la saison (juillet à juillet) : chaque match en drapeau sur sa date, pastille V / N / D sur l'axe, une barre
## par compétition, repère du jour. Petite fenêtre : pastilles seules.
class Frise extends Control:
	var matchs: Array = []
	var barres: Array = []
	var titres: Array = []
	var mois: Array = []
	var jour := -1.0
	var repere: Label
	var axe := 0.0

	func disposer() -> void:
		var marge := float(C.px(14))
		var large := size.x - marge * 2.0
		axe = float(C.px(28 if C.dense() else 156))
		for m: Dictionary in matchs:
			var x := marge + float(m.x) * large
			var pastille: Control = m.pastille
			pastille.position = Vector2(x - pastille.size.x / 2.0, axe - pastille.size.y / 2.0).round()
			if m.drapeau != null:
				var drapeau: Control = m.drapeau
				drapeau.position = Vector2(x - drapeau.size.x / 2.0, C.px(28 + int(m.niveau) * 34)).round()
		for i in mois.size():
			var l: Label = mois[i]
			l.position = Vector2(marge + (i + .5) / mois.size() * large - l.get_minimum_size().x / 2.0, axe + C.px(18)).round()
		var fin := -1000.0
		var pied := _barre_y() + C.px(8)
		for t: Dictionary in titres:
			var l: Label = t.texte
			var x := minf(marge + float(t.a) * large, size.x - l.get_minimum_size().x)
			l.visible = x > fin + C.px(10)
			if l.visible:
				l.position = Vector2(x, pied).round()
				fin = x + l.get_minimum_size().x
		if repere != null:
			repere.position = Vector2(minf(marge + jour * large + C.px(6), size.x - repere.get_minimum_size().x), 0).round()
			repere.visible = not C.dense()
		var bas := pied + (0.0 if titres.is_empty() else (titres[0].texte as Label).get_minimum_size().y)
		if not is_equal_approx(custom_minimum_size.y, bas): custom_minimum_size.y = bas
		queue_redraw()

	func _barre_y() -> float:
		return axe + C.px(18) + (0.0 if mois.is_empty() else (mois[0] as Label).get_minimum_size().y) + C.px(10)

	func _draw() -> void:
		var marge := float(C.px(14))
		var large := size.x - marge * 2.0
		for m: Dictionary in matchs:
			if m.drapeau == null: continue
			var x := marge + float(m.x) * large
			draw_line(Vector2(x, m.drapeau.position.y + m.drapeau.size.y), Vector2(x, axe), Color(Charte.IVOIRE, .16), 1.0)
		draw_line(Vector2(0, axe), Vector2(size.x, axe), Color(Charte.IVOIRE, .2), maxf(1.0, C.px(2)))
		var epais := float(maxi(4, C.px(10)))
		for b: Dictionary in barres:
			var a := Vector2(marge + float(b.a) * large, _barre_y())
			var z := Vector2(maxf(a.x + 1.0, marge + float(b.b) * large), a.y)
			draw_line(a, z, b.couleur, epais)
			draw_circle(a, epais / 2.0, b.couleur)
			draw_circle(z, epais / 2.0, b.couleur)
		if jour >= 0.0:
			var x := marge + jour * large
			draw_dashed_line(Vector2(x, 0), Vector2(x, _barre_y() - C.px(10)), Charte.INTENSIF, maxf(1.0, C.px(2)), maxf(3.0, C.px(7)))

static func _jours(iso: String) -> float:
	return Time.get_unix_time_from_datetime_string(iso + "T00:00:00") / 86400.0

static func _frise(app: Control, d: Dictionary) -> Control:
	var frise := Frise.new()
	frise.name = "NationFrise"
	frise.mouse_filter = Control.MOUSE_FILTER_PASS
	frise.custom_minimum_size.y = C.px(130 if C.dense() else 260)
	var today := str(d.today)
	var annee := int(today.substr(0, 4)) - (1 if int(today.substr(5, 2)) < 7 else 0)
	var debut := _jours("%d-07-01" % annee)
	var duree := _jours("%d-08-01" % (annee + 1)) - debut
	var place := func(iso: String) -> float: return (_jours(iso) - debut) / duree
	var rows: Array = []
	for e: Dictionary in d.editions:
		var dates: Array = []
		for f: Dictionary in e.rencontres:
			var date := str(f.get("date", "")).substr(0, 10)
			if date.is_empty(): continue
			var x: float = place.call(date)
			if x < 0.0 or x > 1.0: continue
			rows.append({"f": f, "date": date, "x": x})
			dates.append(date)
		dates.sort()
		var depart := ""
		var dernier := ""
		var nomme := false
		for date: String in dates + [""]:
			if not depart.is_empty() and (date.is_empty() or _jours(date) - _jours(dernier) > 35):
				frise.barres.append({"a": place.call(depart), "b": place.call(dernier), "couleur": e.couleur})
				if not nomme:
					frise.titres.append({"a": place.call(depart), "texte": C.label(SelVue._sans_annee(str(e.titre)).to_upper(), 19, e.couleur, true, 700)})
					nomme = true
				depart = ""
			if date.is_empty(): continue
			if depart.is_empty(): depart = date
			dernier = date
	frise.titres.sort_custom(func(a: Dictionary, b: Dictionary): return float(a.a) < float(b.a))
	rows.sort_custom(func(a: Dictionary, b: Dictionary): return str(a.date) < str(b.date))
	var i := 0
	for r: Dictionary in rows:
		var adv := _adversaire(d, r.f)
		var pastille := _rond(_lettre(d, r.f), 28)
		pastille.size = pastille.custom_minimum_size
		var drapeau: Control = null
		if not C.dense() and not adv.is_empty():
			drapeau = SelVue._drapeau(app, adv, 34)
			drapeau.size = drapeau.custom_minimum_size
			frise.add_child(drapeau)
			if not _iv().team_by_id(app.model, adv).is_empty():
				drapeau.mouse_filter = Control.MOUSE_FILTER_STOP
				drapeau.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
				drapeau.tooltip_text = "%s · %s" % [SelVue._jj_mm(str(r.date)), str(d.noms.get(adv, adv))]
				drapeau.gui_input.connect(func(ev: InputEvent):
					if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed: _ouvrir_adversaire(app, adv))
		frise.add_child(pastille)
		frise.matchs.append({"x": r.x, "pastille": pastille, "drapeau": drapeau, "niveau": i % 3})
		i += 1
	for m: String in MOIS_FRISE:
		var l := C.label(m.to_upper(), 18, Charte.IVOIRE_2, true, 600)
		frise.add_child(l)
		frise.mois.append(l)
	for t: Dictionary in frise.titres: frise.add_child(t.texte)
	var x_jour: float = place.call(today)
	if x_jour >= 0.0 and x_jour <= 1.0:
		frise.jour = x_jour
		frise.repere = C.label("AUJOURD'HUI", 18, Charte.INTENSIF, true, 700)
		frise.add_child(frise.repere)
	frise.resized.connect(frise.disposer)
	return frise

## Classement de la poule de la sélection, en pastilles (la première compétition entamée qui en a un).
static func _classement(app: Control, d: Dictionary) -> Control:
	var choisi := {}
	var poule: Array = []
	for entame in [true, false]:
		for e: Dictionary in d.editions:
			if not poule.is_empty(): break
			if e.classement.is_empty() or (entame and int(e.classement.get("played", 0)) == 0): continue
			for table: Variant in e.edition.get("tables", []):
				if table is Dictionary and (table.get("rows", []) as Array).any(func(r: Dictionary): return str(r.get("teamId", "")) == str(d.id)):
					choisi = e
					poule = table.rows
	if poule.is_empty(): return null
	var rows := poule.duplicate()
	rows.sort_custom(func(a: Dictionary, b: Dictionary): return int(a.get("rank", 0)) < int(b.get("rank", 0)))
	var moi := 0
	for i in rows.size():
		if str(rows[i].get("teamId", "")) == str(d.id): moi = i
	var debut := clampi(moi - 2, 0, maxi(0, rows.size() - 6))
	var col := C.v(6)
	col.name = "NationClassement"
	col.add_child(C.label(str(choisi.titre).to_upper() + " · CLASSEMENT", 21, choisi.couleur, true, 800))
	var puces := C.h(6)
	col.add_child(puces)
	for r: Dictionary in rows.slice(debut, debut + 6):
		var nid := str(r.get("teamId", ""))
		var lui := nid == str(d.id)
		var puce := PanelContainer.new()
		puce.name = "NationClassement_" + nid.validate_node_name()
		puce.set_meta("immersive_style_applied", true)
		# Largeur selon la longueur du nom : « Pays de Galles » n’est pas coupé à côté de « Italie ».
		C.fill(puce, false, 1.0 if C.dense() else 8.0 + str(d.noms.get(nid, nid)).length())
		var fond := C.box(Color(PastillesClub.VERT, .16) if lui else Color(Charte.IVOIRE, .06), PastillesClub.VERT if lui else Color.TRANSPARENT, Charte.RAYON_PETIT, 0)
		fond.shadow_size = 0
		puce.add_theme_stylebox_override("panel", fond)
		puce.custom_minimum_size.y = maxi(25, C.px(54))
		# Marge intérieure à part : le bouton couvre toute la pastille (au moins 24 px cliquables à 1280).
		var marge := MarginContainer.new()
		for cote: String in ["left", "right", "top", "bottom"]: marge.add_theme_constant_override("margin_" + cote, 8 if cote in ["left", "right"] else 2)
		marge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		puce.add_child(marge)
		var rangee := C.h(6)
		marge.add_child(rangee)
		rangee.add_child(_txt(str(int(r.get("rank", 0))), 21, Charte.IVOIRE_2))
		rangee.add_child(SelVue._drapeau(app, nid, 34))
		var nom := _txt(str(d.noms.get(nid, nid)), 21, Charte.IVOIRE)
		C.fill(nom)
		nom.clip_text = true
		nom.visible = not C.dense()
		rangee.add_child(nom)
		var pts := _txt(str(int(r.get("points", 0))), 23, Charte.IVOIRE)
		if C.dense():
			C.fill(pts)
			pts.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		rangee.add_child(pts)
		SelVue._ignorer(rangee)
		if not lui and not _iv().team_by_id(app.model, nid).is_empty():
			SelVue._plat(puce, func(): _ouvrir_adversaire(app, nid), "NationClassementLien_" + nid.validate_node_name(), "Consulter la sélection · " + str(d.noms.get(nid, nid)))
		puces.add_child(puce)
	return col
