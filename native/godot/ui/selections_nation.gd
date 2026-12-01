extends RefCounted
## Fiche d'une sélection nationale (clic sur une nation de Sélections) : trois présentations à comparer.
## TEMPORAIRE : la variable d'environnement CD_OPTION_NATION=A|B|C choisit la présentation (captures seulement) ;
## une fois l'option choisie par Léo, le sélecteur disparaît. Aucune donnée inventée : absent du moteur = rien affiché.
##   A : page pleine, lignes riches (en-tête Anton, pastilles de compétition, rencontres, convoqués avec visage et (i)) ;
##   B : petite fenêtre anthracite satinée posée sur Sélections ;
##   C : page mixte, quatre tuiles de chiffres puis deux listes côte à côte.

const Charte = preload("res://ui/charte.gd")
const C = preload("res://ui/immersive08/components.gd")
const PastillesClub = preload("res://ui/immersive08/pastilles_club.gd")
const Visuel = preload("res://ui/selections_visuel.gd")
const SelVue = preload("res://ui/selections_vue.gd")
const Carte = preload("res://ui/carte_joueur_survol.gd")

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
				bilan.pour += nous
				bilan.contre += eux
				if nous > eux: bilan.v += 1
				elif nous < eux: bilan.d += 1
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
	var poste := {}
	for job: Variant in international.get("jobs", []):
		if job is Dictionary and str((job as Dictionary).get("nation", "")) == id: poste = job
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
		"bilan": bilan, "prochain": prochain, "poste": poste, "editions": editions, "convoques": convoques}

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

static func _pastille(texte: String, couleur: Color, icone: String = "", taille: int = 20, id: String = "", action: Callable = Callable()) -> Control:
	var p := PastillesClub.pastille(texte, couleur, icone, "", taille, id)
	SelVue._ignorer(p)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# Pastille cliquable : bouton plat posé par-dessus (la taille de l'assistant d'action est figée avant la mise en page).
	if action.is_valid(): SelVue._plat(p, action, id + "Lien", texte)
	return p

static func _txt(texte: String, taille: int, couleur: Color = Charte.IVOIRE) -> Label:
	return SelVue._texte_ligne(texte, couleur, taille)

static func _rang_texte(n: int) -> String:
	return "1er" if n == 1 else "%de" % n

static func _bilan_texte(b: Dictionary) -> String:
	return "%d V · %d N · %d D" % [b.v, b.n, b.d]

static func _ouvrir_competitions(app: Control) -> void:
	Visuel._fermer_fenetre(app)
	var lecture: Dictionary = app.management_ui.get("international", {})
	lecture.navigation_id = ""
	app.management_ui.international = lecture
	app.management_ui.international_section = "editions"
	app._render(false)

static func _ouvrir_adversaire(app: Control, nid: String) -> void:
	if nid.is_empty() or _iv().team_by_id(app.model, nid).is_empty(): return
	Visuel._fermer_fenetre(app)
	app.navigation_controller.open_entity({"kind": "nation", "id": nid})

static func _retour(app: Control) -> Button:
	var retour := Visuel._pilule("Sélections", Charte.IVOIRE_2, func():
		Visuel._fermer_fenetre(app)
		app.management_ui.international.navigation_id = ""
		app._render(false), "InternationalNationDirectory", "arrow", 20)
	retour.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return retour

static func _pilule_competition(app: Control, e: Dictionary, taille: int = 20) -> Button:
	var edition: Dictionary = e.edition
	var b := Visuel._pilule(str(e.titre), e.couleur, func(): _ouvrir_competitions(app), "NationCompetition_" + str(edition.get("id", "")).validate_node_name(), "trophy", taille)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b

static func _cote(app: Control, d: Dictionary, nid: String, taille: int) -> Control:
	var iv := _iv()
	if nid.is_empty(): return _txt("À déterminer", taille, Charte.IVOIRE_2)
	var nom := str(d.noms.get(nid, nid))
	if nid == str(d.id):
		var moi := C.h(8)
		moi.mouse_filter = Control.MOUSE_FILTER_IGNORE
		moi.add_child(SelVue._drapeau(app, nid, 30))
		moi.add_child(_txt(nom, taille + 3, Charte.IVOIRE))
		return moi
	if iv.team_by_id(app.model, nid).is_empty():
		var libre := C.h(8)
		libre.add_child(SelVue._drapeau(app, nid, 30))
		libre.add_child(_txt(nom, taille + 1, Charte.IVOIRE_2))
		return libre
	return Visuel.puce_nation(app, nid, nom, 28)

static func _resultat(d: Dictionary, f: Dictionary) -> Control:
	var res: Variant = f.get("result")
	if res is Dictionary:
		var domicile: bool = str(f.get("homeId", "")) == str(d.id)
		var nous := int(res.get("home" if domicile else "away", 0))
		var eux := int(res.get("away" if domicile else "home", 0))
		var lettre := "V" if nous > eux else ("D" if nous < eux else "N")
		var couleur := PastillesClub.VERT if nous > eux else (PastillesClub.ROUGE if nous < eux else Charte.IVOIRE_2)
		return _pastille("%s %d – %d" % [lettre, int(res.get("home", 0)), int(res.get("away", 0))], couleur, "", 21)
	var date := str(f.get("date", "")).substr(0, 10)
	return _pastille("À venir", PastillesClub.BLEU, "clock", 20) if date >= str(d.today) else _pastille("—", Charte.IVOIRE_2, "", 20)

static func _fond_ligne(index: int, marge: int = 8) -> PanelContainer:
	var cadre := PanelContainer.new()
	cadre.set_meta("immersive_style_applied", true)
	var fond := C.box(Color(Charte.CREME, .045) if index % 2 == 0 else Color.TRANSPARENT, Color.TRANSPARENT, Charte.RAYON_PETIT, marge)
	fond.shadow_size = 0
	cadre.add_theme_stylebox_override("panel", fond)
	return cadre

## Ligne de rencontre façon Compétitions › Calendrier : date, duel avec drapeaux, résultat en pastille, lieu.
static func ligne_rencontre(app: Control, d: Dictionary, f: Dictionary, index: int, avec_lieu: bool, taille: int = 21) -> Control:
	var cadre := _fond_ligne(index)
	cadre.name = "NationRencontre_" + str(f.get("id", index)).validate_node_name()
	cadre.custom_minimum_size.y = maxi(25, C.px(C.reach(46)))
	var rangee := C.h(14)
	cadre.add_child(rangee)
	var heure := SelVue._heure(f)
	var date := _txt(SelVue._jj_mm(str(f.get("date", ""))) + (" · " + heure if not heure.is_empty() else ""), taille, Charte.IVOIRE_2)
	date.custom_minimum_size.x = C.px(150 if not heure.is_empty() else 100)
	rangee.add_child(date)
	var duel := C.h(8)
	C.fill(duel)
	duel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rangee.add_child(duel)
	duel.add_child(_cote(app, d, str(f.get("homeId", "")), taille))
	duel.add_child(_txt("–", taille + 1, Charte.IVOIRE_2))
	duel.add_child(_cote(app, d, str(f.get("awayId", "")), taille))
	if avec_lieu and f.get("venue") is String and not str(f.venue).is_empty():
		var lieu := _txt(str(f.venue), taille - 2, Charte.IVOIRE_2)
		lieu.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lieu.custom_minimum_size.x = C.px(330)
		lieu.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lieu.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rangee.add_child(lieu)
	var res := _resultat(d, f)
	res.custom_minimum_size.x = C.px(140)
	rangee.add_child(res)
	return cadre

## En-tête d'une compétition : pastille de couleur franche (clic = onglet Compétitions) puis le classement de la sélection.
static func bandeau_edition(app: Control, e: Dictionary, complet: bool) -> Control:
	var rangee := HFlowContainer.new()
	rangee.add_theme_constant_override("h_separation", C.px(10))
	rangee.add_theme_constant_override("v_separation", C.px(6))
	rangee.add_child(_pilule_competition(app, e))
	var c: Dictionary = e.classement
	if not c.is_empty() and int(c.get("played", 0)) > 0:
		rangee.add_child(_pastille("Classée " + _rang_texte(int(c.get("rank", 0))), Charte.MORAL, "trophy", 20))
		if complet:
			rangee.add_child(_pastille("%d V · %d N · %d D" % [int(c.get("won", 0)), int(c.get("drawn", 0)), int(c.get("lost", 0))], Charte.CONDITION, "", 20))
			var diff := int(c.get("pointDifference", 0))
			if diff != 0: rangee.add_child(_pastille("%s%d pts" % ["+" if diff > 0 else "", diff], PastillesClub.VERT if diff > 0 else PastillesClub.ROUGE, "", 20))
		rangee.add_child(_pastille("%d pts au classement" % int(c.get("points", 0)) if complet else "%d pts" % int(c.get("points", 0)), Charte.INTENSIF, "", 20))
	return rangee

## Ligne de joueur convoqué : visage, nom (clic = fiche complète, (i) 0,5 s = mini-fiche), poste, âge, niveau, fenêtre.
static func ligne_convoque(app: Control, e: Dictionary, index: int, taille: int = 22) -> Control:
	var p: Dictionary = e.p
	var pid := str(p.get("id", ""))
	var fiche := _fiche(app, p)
	var source := _source(app, pid)
	var cadre := _fond_ligne(index)
	cadre.name = "NationConvoque_" + pid.validate_node_name()
	cadre.custom_minimum_size.y = maxi(25, C.px(C.reach(52)))
	var rangee := C.h(12)
	cadre.add_child(rangee)
	var squad: Array = app.model.get("squad", []) if app.model.get("squad") is Array else []
	rangee.add_child(SelVue._portrait(squad, pid, str(p.get("name", "")), 40))
	var nom := str(p.get("name", ""))
	if source.is_empty():
		var simple := _txt(nom, taille + 1, Charte.IVOIRE)
		simple.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		rangee.add_child(simple)
	else:
		var lien := Button.new()
		lien.name = "InternationalCallupPlayer_" + pid.validate_node_name()
		lien.text = nom
		lien.flat = true
		C.style_bouton_lien(lien, taille + 1, false)
		lien.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		lien.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lien.custom_minimum_size.y = maxi(25, C.px(C.reach(34)))
		lien.accessibility_name = "Consulter la fiche · " + nom
		lien.set_meta("entity_kind", "player")
		lien.set_meta("entity_id", pid)
		lien.pressed.connect(func(): app.navigation_controller.open_entity({"kind": "player", "id": pid}))
		rangee.add_child(lien)
		Carte.lier_info(app, lien, pid, source)
		# Place pour le (i), posé à droite du nom.
		var marge_info := Control.new()
		marge_info.custom_minimum_size.x = C.px(26)
		marge_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rangee.add_child(marge_info)
	var vide := Control.new()
	C.fill(vide)
	vide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rangee.add_child(vide)
	var poste := str(fiche.get("pos", p.get("pos", "")))
	if not poste.is_empty(): rangee.add_child(_pastille(poste, PastillesClub.TURQUOISE, "", 20))
	if fiche.has("age") or p.has("age"): rangee.add_child(_txt("%d ans" % int(fiche.get("age", p.get("age", 0))), taille - 2, Charte.IVOIRE_2))
	if fiche.get("rating") is float or fiche.get("rating") is int:
		rangee.add_child(_pastille("Niveau " + _niveau_texte(fiche), Charte.MORAL, "", 20))
	if not str(e.from).is_empty(): rangee.add_child(_pastille(SelVue._plage(str(e.from), str(e.through)), Charte.INTENSIF, "hourglass", 19))
	return cadre

static func _niveau_texte(fiche: Dictionary) -> String:
	return load("res://ui/game_skin.gd").rating_text(fiche)

# ---------------------------------------------------------------- blocs communs

static func _panneau(nom: String, titre: String, compte: int, couleur: Color) -> Array:
	var panneau := SelVue._panneau(nom)
	panneau.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := C.v(10)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panneau.add_child(col)
	var tete := C.h(12)
	col.add_child(tete)
	tete.add_child(SelVue._anton(titre, 32, Charte.IVOIRE))
	if compte > 0: tete.add_child(_pastille(str(compte), couleur, "", 20))
	return [panneau, col]

static func _bloc_rencontres(app: Control, d: Dictionary, complet: bool, avec_lieu: bool) -> Control:
	var total := 0
	for e: Dictionary in d.editions: total += (e.rencontres as Array).size()
	var cadre := _panneau("NationRencontres", "RENCONTRES", total, Charte.MORAL)
	var col: VBoxContainer = cadre[1]
	for e: Dictionary in d.editions:
		var bloc := C.v(4)
		col.add_child(bloc)
		bloc.add_child(bandeau_edition(app, e, complet))
		var i := 0
		for f: Dictionary in e.rencontres:
			bloc.add_child(ligne_rencontre(app, d, f, i, avec_lieu))
			i += 1
	if d.editions.is_empty(): col.add_child(_pastille("Aucune rencontre annoncée", PastillesClub.BLEU, "calendar", 20))
	return cadre[0]

static func _bloc_convoques(app: Control, d: Dictionary) -> Control:
	var cadre := _panneau("NationConvoques", "CONVOQUÉS", (d.convoques as Array).size(), Charte.REPOS)
	var col: VBoxContainer = cadre[1]
	var i := 0
	for e: Dictionary in d.convoques:
		col.add_child(ligne_convoque(app, e, i))
		i += 1
	if (d.convoques as Array).is_empty(): col.add_child(_pastille("Aucun joueur du club convoqué", PastillesClub.VERT, "check", 20))
	return cadre[0]

static func _pastilles_resume(app: Control, d: Dictionary, avec_competitions: bool) -> Control:
	var rangee := HFlowContainer.new()
	rangee.add_theme_constant_override("h_separation", C.px(12))
	rangee.add_theme_constant_override("v_separation", C.px(8))
	if int(d.rang) > 0: rangee.add_child(_pastille("N° %d mondial · %s pts" % [int(d.rang), ("%.2f" % float(d.points)).replace(".", ",")], Charte.MORAL, "trophy", 23, "NationRang", func(): SelVue._fenetre_classement(app, d.classement)))
	var b: Dictionary = d.bilan
	if int(b.joues) > 0: rangee.add_child(_pastille(_bilan_texte(b), Charte.CONDITION, "check", 23, "NationBilan", func(): _ouvrir_competitions(app)))
	if not (d.prochain as Dictionary).is_empty():
		var pr: Dictionary = d.prochain
		var adv := str(d.noms.get(pr.adv, pr.adv)) if not str(pr.adv).is_empty() else "À déterminer"
		rangee.add_child(_pastille("Prochain match · %s · %s" % [SelVue._jj_mm(str(pr.date)), adv], PastillesClub.ORANGE, "hourglass", 23, "NationProchain", func(): _ouvrir_adversaire(app, str(pr.adv))))
	var poste: Dictionary = d.poste
	var statut := str(poste.get("status", ""))
	if statut in Visuel.STATUTS and statut != "en_place":
		rangee.add_child(_pastille("Sélectionneur · " + str(Visuel.STATUT_TEXTE.get(statut, "")), Visuel._couleur_statut(statut), str(Visuel.STATUT_ICONE.get(statut, "")), 23, "NationPoste", func():
			Visuel._fermer_fenetre(app)
			var lecture: Dictionary = app.management_ui.get("international", {})
			lecture.navigation_id = ""
			app.management_ui.international = lecture
			app.management_ui.international_cible = str(d.id)
			app.management_ui.international_section = "offers"
			app._render(false)))
	if avec_competitions:
		for e: Dictionary in d.editions: rangee.add_child(_pilule_competition(app, e, 21))
	return rangee

# ---------------------------------------------------------------- page : entrée

static func page(app: Control, team: Dictionary, option: String) -> Control:
	var d := lire(app, team)
	var page := C.v(14)
	page.name = "InternationalNationDetails"
	C.fill(page, true)
	page.set_meta("nation_id", str(team.get("id", "")))
	match option:
		"B": _option_b(app, page, d)
		"C": _option_c(app, page, d)
		_: _option_a(app, page, d)
	Visuel.marquer(page)
	return page

static func _entete(app: Control, d: Dictionary, grand: bool) -> Control:
	var tete := C.h(18)
	tete.add_child(_retour(app))
	tete.add_child(SelVue._drapeau(app, d.id, 84 if grand else 64))
	var titre := SelVue._anton(str(d.name), 60 if grand else 46, Charte.IVOIRE)
	titre.name = "InternationalNationName"
	titre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	titre.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	C.fill(titre)
	tete.add_child(titre)
	return tete

static func _defilant(page: Control) -> VBoxContainer:
	var defile := ScrollContainer.new()
	defile.name = "NationDefilement"
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defile.follow_focus = true
	C.fill(defile, true)
	page.add_child(defile)
	var col := C.v(14)
	C.fill(col)
	defile.add_child(col)
	return col

# ---------------------------------------------------------------- option A : page pleine à lignes riches

static func _option_a(app: Control, page: VBoxContainer, d: Dictionary) -> void:
	page.add_child(_entete(app, d, true))
	page.add_child(_pastilles_resume(app, d, false))
	var col := _defilant(page)
	col.add_child(_bloc_convoques(app, d))
	col.add_child(_bloc_rencontres(app, d, true, true))

# ---------------------------------------------------------------- option C : tuiles de chiffres puis deux listes

static func _tuile(legende: String, valeur: String, couleur: Color, pastille: String, icone: String, id: String, action: Callable) -> Control:
	var carte := PanelContainer.new()
	carte.name = id
	carte.set_meta("immersive_style_applied", true)
	C.fill(carte)
	carte.add_theme_stylebox_override("panel", C.box(Charte.PANNEAU.lerp(couleur, .2), Color.TRANSPARENT, Charte.RAYON_CARTE, 16))
	var col := C.v(2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carte.add_child(col)
	var haut := C.h(8)
	col.add_child(haut)
	var l := C.label(legende, 17, couleur.lerp(Charte.IVOIRE, .2), true, 700)
	C.fill(l)
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	haut.add_child(l)
	if not pastille.is_empty(): haut.add_child(SelVue._pastille(pastille, couleur.lerp(Charte.IVOIRE, .3), icone, 16))
	var chiffre := SelVue._anton(valeur, 46, Charte.IVOIRE)
	chiffre.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(chiffre)
	SelVue._plat(carte, action, id + "Lien", "%s · %s" % [legende, valeur])
	return carte

static func _option_c(app: Control, page: VBoxContainer, d: Dictionary) -> void:
	page.add_child(_entete(app, d, false))
	var col := _defilant(page)
	var tuiles := C.h(14)
	tuiles.name = "NationChiffres"
	col.add_child(tuiles)
	var b: Dictionary = d.bilan
	var pr: Dictionary = d.prochain
	var ouvrir_comp := func(): _ouvrir_competitions(app)
	tuiles.add_child(_tuile("RANG MONDIAL", "—" if int(d.rang) <= 0 else str(int(d.rang)), Charte.MORAL, "" if int(d.rang) <= 0 else ("%s pts" % ("%.2f" % float(d.points)).replace(".", ",")), "trophy", "NationChiffreRang", ouvrir_comp))
	tuiles.add_child(_tuile("BILAN", "—" if int(b.joues) == 0 else "%d-%d-%d" % [b.v, b.n, b.d], Charte.CONDITION, "" if int(b.joues) == 0 else "%d J" % int(b.joues), "check", "NationChiffreBilan", ouvrir_comp))
	var adv := "" if pr.is_empty() else str(d.noms.get(pr.adv, pr.adv))
	tuiles.add_child(_tuile("PROCHAIN MATCH", "—" if pr.is_empty() else SelVue._jj_mm(str(pr.date)), Charte.INTENSIF, adv, "hourglass", "NationChiffreProchain",
		func(): if not pr.is_empty(): _ouvrir_adversaire(app, str(pr.adv))))
	var n: int = (d.convoques as Array).size()
	tuiles.add_child(_tuile("JOUEURS DU CLUB CONVOQUÉS", str(n), Charte.REPOS, "" if n > 0 else "Aucun", "people", "NationChiffreConvoques", func(): load("res://ui/international_availability.gd").open(app)))
	var listes := C.h(14)
	listes.name = "NationListes"
	col.add_child(listes)
	var gauche := _bloc_convoques(app, d)
	var droite := _bloc_rencontres(app, d, false, false)
	gauche.size_flags_stretch_ratio = 1.0
	droite.size_flags_stretch_ratio = 1.4
	var haut_gauche := C.v(14)
	C.fill(haut_gauche)
	haut_gauche.size_flags_stretch_ratio = 1.0
	haut_gauche.add_child(gauche)
	var haut_droite := C.v(14)
	C.fill(haut_droite)
	haut_droite.size_flags_stretch_ratio = 1.4
	haut_droite.add_child(droite)
	listes.add_child(haut_gauche)
	listes.add_child(haut_droite)

# ---------------------------------------------------------------- option B : petite fenêtre anthracite satinée

static func _option_b(app: Control, page: VBoxContainer, d: Dictionary) -> void:
	# Derrière la fenêtre : la vue d'ensemble de Sélections, comme si la fiche n'était qu'une fenêtre posée dessus.
	var lecture: Dictionary = app.management_ui.get("international", {})
	var ancien := str(lecture.get("navigation_id", ""))
	lecture.navigation_id = ""
	var fond: Control = _iv().build(app)
	lecture.navigation_id = ancien
	C.fill(fond, true)
	page.add_child(fond)
	var ouvrir := func():
		if not is_instance_valid(app): return
		var calque := Visuel.fenetre(app, str(d.name), str(d.id), Charte.MORAL, func(col: VBoxContainer):
			col.add_child(_pastilles_resume(app, d, false))
			var defile := ScrollContainer.new()
			defile.name = "NationFenetreListe"
			defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			defile.custom_minimum_size = Vector2(0, mini(C.px(760), int(app.size.y * .58)))
			col.add_child(defile)
			var corps := C.v(12)
			C.fill(corps)
			defile.add_child(corps)
			if (d.convoques as Array).size() > 0:
				var tete := C.h(10)
				tete.add_child(SelVue._anton("CONVOQUÉS", 28, Charte.IVOIRE))
				tete.add_child(_pastille(str((d.convoques as Array).size()), Charte.REPOS, "", 20))
				corps.add_child(tete)
				var j := 0
				for e: Dictionary in d.convoques:
					corps.add_child(ligne_convoque(app, e, j, 20))
					j += 1
			var tete_r := C.h(10)
			tete_r.add_child(SelVue._anton("RENCONTRES", 28, Charte.IVOIRE))
			corps.add_child(tete_r)
			for e: Dictionary in d.editions:
				corps.add_child(bandeau_edition(app, e, false))
				var i := 0
				for f: Dictionary in e.rencontres:
					corps.add_child(ligne_rencontre(app, d, f, i, false, 20))
					i += 1)
		var cadre := calque.find_child("SelectionsPetiteFenetreCadre", true, false) as Control
		if cadre != null: cadre.custom_minimum_size.x = C.px(1060)
		for l: Node in calque.find_children("*", "Label", true, false):
			if (l as Label).text == str(d.name):
				l.name = "InternationalNationName"
				break
		Visuel.marquer(calque)
	ouvrir.call_deferred()
