extends RefCounted
## Club › Staff › Responsabilités (maquette « responsabilites-A » choisie par Léo le 10/12/2026). À gauche « Qui fait
## quoi » : tâches à moi, tâches du staff, qui en porte combien, « Tout reprendre ». À droite la liste par famille, avec un
## filtre et un défilement : « Moi » ou « Staff » d'un clic, la personne qui s'en charge et son niveau en lettre là où il
## change vraiment le résultat ; un clic sur elle choisit un autre membre. Une ligne n'apparaît que si la tâche agit dans cette partie. Les réglages d'avant gardent
## leurs commandes (mêmes valeurs que leurs écrans) ; les autres passent par `responsabilite` (responsabilites.cjs).
## « Matchs officiels » ne fait que présélectionner la barre « Qui mène le match ? » (choix_match.gd).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const G = preload("res://ui/game_skin.gd")
const V = preload("res://ui/immersive08/centre_visuel.gd")
const Services = preload("res://ui/immersive08/staff_services.gd")
const Choix = preload("res://ui/choix_match.gd")
const FeuilleMatch = preload("res://ui/feuille_match.gd")
const Delegue = preload("res://ui/immersive08/avant_match_delegation.gd")
const Fenetre = preload("res://ui/immersive08/fenetre_visuelle.gd")
const Ferme = preload("res://ui/ferme.gd")

const VUE := "responsabilites"
const FENETRE := "RespQuiFenetre"
const CLE_FILTRE := "responsabilites_filtre"
const CLE_DEFIL := "responsabilites_defil"
const W := 2248.0
const HAUT_Y := 214.0
const BAS := 1350.0
const ECART := 16.0
const L_GAUCHE := 436.0
const H_LIGNE := 74.0
const H_FAMILLE := 46.0
## Colonnes de la liste (unités du gabarit, depuis le bord du panneau de droite).
const X_TACHE := 40.0
const X_QUI := 520.0
const X_AVEC := 1250.0
const X_NIVEAU := 1690.0
const FAMILLES := [["match", "Jour de match"], ["semaine", "La semaine"], ["ete", "Été et centre"], ["recrutement", "Recrutement"], ["club", "Le club"]]
const CONSIGNES := [["equilibre", "Consigne : équilibre"], ["econome", "Consigne : économe"], ["jeunes", "Consigne : les jeunes"]]
const CONSIGNES_OFFRES := [["valeur", "Refuser sous la valeur"], ["tout", "Refuser aussi les approches"]]

static func projection(app: Control) -> Dictionary:
	var p: Variant = app.model.get("clubLife", {}).get("responsabilites")
	return p if p is Dictionary and p.get("available", false) == true else {}

static func actif(app: Control) -> bool:
	if app.route != "Staff" or projection(app).is_empty(): return false
	if not str(app.StaffViews.reading(app).get("navigation_id", "")).is_empty(): return false
	return str(app.management_ui.get(Services.CLE_VUE, "services")) == VUE

## Ouvre l'onglet depuis n'importe quel écran (lien « Réglages du staff » de la barre « Qui mène le match ? »).
static func ouvrir(app: Control) -> void:
	app.StaffViews.reading(app).navigation_id = ""
	app.management_ui.erase("club_page")
	app.management_ui[Services.CLE_VUE] = VUE
	if app.route == "Staff": app._render()
	else: app._navigate("Staff")

# --- Les tâches ------------------------------------------------------------------------------------------------------

static func _premier(par: Dictionary, cles: Array) -> Dictionary:
	for cle: String in cles:
		var gens: Array = par.get(cle, [])
		if not gens.is_empty(): return gens[0]
	return {}

static func _membre(app: Control, id: String) -> Dictionary:
	for p: Dictionary in Services.membres(app):
		if str(p.get("id", "")) == id: return p
	return {}

static func _gabi() -> Dictionary:
	return {"id": "gabi", "name": "Gabi", "roleLabel": "Ton adjoint", "gabi": true}

## Tâche : {cle, famille, titre, note, choix: [[valeur, libellé]], valeur, delegue, envoyer: Callable(valeur), avec,
## niveau (affiché : la lettre change vraiment le résultat), bloque, consigne}.
static func _tache(cle: String, famille: String, titre: String, delegue: bool, avec: Dictionary, envoyer: Callable, options: Dictionary = {}) -> Dictionary:
	var tache := {"cle": cle, "famille": famille, "titre": titre, "note": "", "choix": [["moi", "Moi"], ["staff", "Staff"]],
		"valeur": "staff" if delegue else "moi", "delegue": delegue, "avec": avec, "niveau": false, "bloque": false, "envoyer": envoyer}
	tache.merge(options, true)
	return tache

static func taches(app: Control) -> Array:
	var r := projection(app)
	var model: Dictionary = app.model
	var vie: Dictionary = model.get("clubLife", {})
	var par := Services.repartition(app)
	var delegation: Dictionary = model.get("decisions", {}).get("delegation", {})
	var en_match: bool = not app._live().is_empty()
	var finie: bool = str(model.get("meta", {}).get("phase", "")) == "ended"
	var bloque := en_match or finie
	var adjoint := _premier(par, ["assistant"])
	var juge: Dictionary = _membre(app, str((r.get("juge") if r.get("juge") is Dictionary else {}).get("id", "")))
	if juge.is_empty(): juge = adjoint
	var valeurs: Dictionary = r.get("valeurs", {})
	var disponibles: Dictionary = r.get("disponibles", {})
	var soutien: Dictionary = vie.get("clubSupport") if vie.get("clubSupport") is Dictionary else {}
	var liste: Array = []
	# Nouvelle tâche (responsabilites.cjs).
	var nouvelle := func(cle: String, famille: String, titre: String, avec: Dictionary, options: Dictionary = {}) -> Dictionary:
		var options_ := {"bloque": en_match}
		options_.merge(options, true)
		return _tache(cle, famille, titre, bool(valeurs.get(cle, false)), avec,
			func(valeur: String): app._command("responsabilite", {"key": cle, "value": valeur == "staff"}), options_)
	# Réglage « confié au staff » du Travail du club (support_delegate).
	var soin := func(cle: String, famille: String, titre: String, avec: Dictionary) -> Dictionary:
		return _tache(cle, famille, titre, bool((soutien.get("delegation", {}) as Dictionary).get(cle, false)), avec,
			func(valeur: String): app._command("support_delegate", {"context": soutien.get("context", {}), "key": cle, "enabled": valeur == "staff"}), {"bloque": bloque})

	# Jour de match.
	if not (model.get("next") is Dictionary and (model.next as Dictionary).get("national", false)):
		liste.append(_tache("officiels", "match", "Matchs officiels", Choix.defaut(app) == "staff", _gabi(),
			func(valeur: String):
				Choix.regler_defaut(app, valeur)
				app._render(),
			{"note": "Modifiable à chaque match"}))
	if not delegation.is_empty():
		var mode := FeuilleMatch.mode(app)
		var feuille := {"cle": "feuille", "famille": "match", "titre": "Feuille de match", "note": "", "avec": juge, "niveau": true, "bloque": bloque}
		if mode == "historique":
			var confiee := bool(delegation.get("lineup", false))
			feuille.merge({"choix": [["moi", "Moi"], ["staff", "Staff"]], "valeur": "staff" if confiee else "moi", "delegue": confiee,
				"envoyer": func(valeur: String): app._command("set_delegation", {"key": "lineup", "enabled": valeur == "staff"})})
		else:
			feuille.merge({"choix": [["manuel", "Moi"], ["vides", "Je compose, il complète"], ["staff", "Staff"]], "valeur": mode, "delegue": mode != "manuel",
				"envoyer": func(valeur: String): app._command("set_delegation", {"key": "feuille", "mode": valeur})})
		liste.append(feuille)
	if soutien.get("context") is Dictionary: liste.append(soin.call("briefing", "match", "Briefing", adjoint))
	liste.append(nouvelle.call("consignes", "match", "Consignes en direct", juge, {"note": "Pendant les matchs que tu diriges", "niveau": true}))
	if vie.get("finisseurs") is Dictionary:
		var demander := bool((vie.finisseurs as Dictionary).get("demander", false))
		liste.append(_tache("finisseurs", "match", "Changements des finisseurs", not demander, adjoint,
			func(valeur: String): app._command("finisseurs_plan", {"demander": valeur == "moi"}),
			{"choix": [["moi", "Me demander"], ["staff", "Staff"]], "bloque": en_match}))

	# La semaine.
	var planning: Dictionary = model.get("calendarPlanning") if model.get("calendarPlanning") is Dictionary else {}
	var seance: Dictionary = _membre(app, str(((planning.get("camps", {}) as Dictionary).get("adjoint", {}) as Dictionary).get("id", "")))
	liste.append(nouvelle.call("seances", "semaine", "Séances collectives", seance if not seance.is_empty() else adjoint,
		{"note": "La semaine posée au calendrier", "niveau": true}))
	if delegation.has("training"):
		liste.append(_tache("training", "semaine", "Charge collective", bool(delegation.training), _premier(par, ["fitnessLead", "conditioning"]),
			func(valeur: String): app._command("set_delegation", {"key": "training", "enabled": valeur == "staff"}), {"bloque": bloque}))
	liste.append(nouvelle.call("individuel", "semaine", "Travail individuel", adjoint, {"note": "Pour les joueurs sans consigne"}))
	liste.append(nouvelle.call("charges", "semaine", "Charge de chaque joueur", _premier(par, ["physio", "doctor", "fitnessLead"]),
		{"note": "L’avis du kiné à chaque séance"}))
	if soutien.get("context") is Dictionary: liste.append(soin.call("medical", "semaine", "Soins et retours de blessure", _premier(par, ["doctor", "physio"])))
	if disponibles.get("doublon", false) == true:
		liste.append(nouvelle.call("doublon", "semaine", "Semaine de doublon", adjoint, {"note": "Relais des internationaux et retours"}))
	liste.append(nouvelle.call("courrier", "semaine", "Courrier courant", _gabi(), {"note": "Ni la presse ni les décisions obligatoires", "note_courte": "Ni presse ni décisions obligatoires"}))

	# Été et centre.
	if disponibles.get("ete", false) == true:
		liste.append(nouvelle.call("ete", "ete", "Préparation d’été", _gabi(), {"note": "Programme, stage et adversaires"}))
	if disponibles.get("jeunes", false) == true:
		liste.append(nouvelle.call("jeunes", "ete", "Génération de jeunes", _premier(par, ["formation"]), {"note": "Qui entre au centre"}))

	# Recrutement : rien n'est vendu ni recruté sans le manager.
	var recruteur := _premier(par, ["scout"])
	if disponibles.get("offres", false) == true:
		liste.append(nouvelle.call("offres", "recrutement", "Offres pour mes joueurs", recruteur, {"note": "Aucune vente sans toi",
			"consigne": str(r.get("consigneOffres", "valeur")), "consigne_active": bool(valeurs.get("offres", false)),
			"consignes": CONSIGNES_OFFRES, "consigne_cle": "consigneOffres", "consigne_nom": "RespConsigneOffres",
			"consigne_titre": "Consigne pour les offres"}))
	if disponibles.get("ventes", false) == true:
		liste.append(nouvelle.call("ventes", "recrutement", "Joueurs à vendre", recruteur, {"note": "Trois au plus, hors des premiers choix"}))
	if disponibles.get("prets", false) == true:
		liste.append(nouvelle.call("prets", "recrutement", "Prêts des jeunes", recruteur, {"note": "Titulaires ailleurs · tu paies 20 %"}))

	# L'été d'une montée : achats à d'autres clubs, avec les budgets du club (fenetre-promu.cjs).
	if disponibles.get("achats", false) == true:
		var acheteur: Dictionary = (r.contrats as Dictionary).get("directeur", {}) if r.get("contrats") is Dictionary else {}
		liste.append(nouvelle.call("achats", "recrutement", "Achats après la montée", {"id": "ds-" + str(model.club.name), "name": str(acheteur.get("name", "")) if not str(acheteur.get("name", "")).is_empty() else "Directeur sportif",
			"level": acheteur.get("level"), "age": 52, "roleLabel": "Directeur sportif"}, {"note": "Avec tes budgets, jusqu’à la date limite", "niveau": true}))

	# Le club.
	if r.get("contrats") is Dictionary:
		var contrats: Dictionary = r.contrats
		var directeur: Dictionary = contrats.get("directeur", {})
		var ds := {"id": "ds-" + str(model.club.name), "name": str(directeur.get("name", "")), "level": directeur.get("level"), "age": 52, "roleLabel": "Directeur sportif"}
		if str(ds.name).is_empty(): ds.name = "Directeur sportif"
		for item: Array in [["contratsJoueurs", "joueurs", "Contrats des joueurs"], ["contratsStaff", "staff", "Contrats du staff"]]:
			var cle := str(item[0])
			var options := {"niveau": true, "bloque": en_match}
			if str(item[1]) == "joueurs":
				options.consigne = str(contrats.get("consigne", "equilibre"))
				# La consigne vaut aussi pour les contrats du staff.
				options.consigne_active = bool(contrats.get("joueurs", false)) or bool(contrats.get("staff", false))
			liste.append(_tache(cle, "club", str(item[2]), bool(contrats.get(item[1], false)), ds,
				func(valeur: String): app._command("responsabilite", {"key": cle, "value": valeur == "staff"}), options))
	var strategie: Dictionary = vie.get("clubStrategy") if vie.get("clubStrategy") is Dictionary else {}
	var billets: Variant = (strategie.get("fans", {}) as Dictionary).get("ticketing") if strategie.get("fans") is Dictionary else null
	if billets is Dictionary and billets.get("estimatedBy") is Dictionary:
		var par_qui: Dictionary = billets.estimatedBy
		var personne: Dictionary = (par_qui.get("person", {}) as Dictionary).duplicate(true)
		personne.merge({"name": str(par_qui.get("name", "")), "level": par_qui.get("level"), "roleLabel": "Billetterie"}, true)
		liste.append(_tache("billets", "club", "Prix des billets", bool(billets.get("delegated", false)), personne,
			func(valeur: String): app._command("club_ticket_delegate", {"delegue": valeur == "staff", "context": strategie.get("context", {})}),
			{"niveau": true, "bloque": bloque}))
	# Qui peut s'en charger, et le membre choisi : son niveau compte alors sur toutes ces lignes.
	for t: Dictionary in liste:
		var ids: Array = (r.get("candidats", {}) as Dictionary).get(t.cle, [])
		if ids.is_empty(): continue
		t.candidats = ids.map(func(id: Variant): return _membre(app, str(id))).filter(func(p: Dictionary): return not p.is_empty())
		var choisi := str((r.get("qui", {}) as Dictionary).get(t.cle, ""))
		t.choisi = "" if choisi == "<null>" else choisi
		var membre := _membre(app, t.choisi) if not str(t.choisi).is_empty() else {}
		if membre.is_empty(): continue
		t.avec = membre
		t.niveau = true
	return liste

# --- Écran -----------------------------------------------------------------------------------------------------------

static func build(app: Control, corps: Control) -> void:
	Services.bascule(app, corps, VUE)
	var liste := taches(app)
	var hauteur := BAS - HAUT_Y
	var gauche := _panneau(corps, Rect2(0, HAUT_Y, L_GAUCHE, hauteur), "RespQuiFaitQuoi")
	_qui_fait_quoi(app, gauche, Vector2(L_GAUCHE, hauteur), liste)
	var largeur := W - L_GAUCHE - ECART
	var droite := _panneau(corps, Rect2(L_GAUCHE + ECART, HAUT_Y, largeur, hauteur), "RespListe")
	_liste(app, droite, Vector2(largeur, hauteur), liste)

static func _panneau(parent: Control, zone: Rect2, nom: String) -> Panel:
	var p := D.rect(parent, zone, Charte.PANNEAU, 24)
	p.add_theme_stylebox_override("panel", Charte.style_panneau())
	p.name = nom
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	return p

static func _mot(parent: Control, zone: Rect2, texte: String, taille: int, couleur: Color, gras: int = 700, titre: bool = true, nom: String = "") -> Label:
	var l := C.label(texte, taille, couleur, titre, gras)
	l.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(taille)))
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if not nom.is_empty(): l.name = nom
	parent.add_child(l)
	D.place(l, zone)
	return l

static func _titre(parent: Control, zone: Rect2, texte: String) -> void:
	var l := _mot(parent, zone, texte, 30, Charte.IVOIRE, 800, true, "CardTitle")
	l.add_theme_font_override("font", Charte.TITRE_GRAS)

static func _visage(app: Control, parent: Control, zone: Rect2, p: Dictionary) -> void:
	if p.get("gabi", false) == true:
		var disque := Delegue.Disque.new()
		disque.couleur = Charte.MORAL
		parent.add_child(disque)
		D.place(disque, zone)
		Delegue._visage_gabi(disque.fond, float(C.px(zone.size.x)))
		return
	var fiche := p.duplicate(true)
	fiche.portraitRole = "staff"
	var portrait := G.portrait_lazy(0, maxi(1, C.px(zone.size.x)), fiche)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.custom_minimum_size = Vector2.ZERO
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	parent.add_child(portrait)
	D.place(portrait, zone)

## Les titres tout en capitales (kiné, médecin…) s'écrivent comme les autres.
static func _role(p: Dictionary) -> String:
	var role := str(p.get("roleLabel", p.get("role", "")))
	if role.length() > 1 and role == role.to_upper(): return role.left(1) + role.substr(1).to_lower()
	return role

static func _bouton(texte: String, nom: String, dimensions: Vector2, choisi: bool, action: Callable, taille: int = 21) -> Button:
	var b := Button.new()
	b.name = nom
	b.text = texte
	b.toggle_mode = true
	b.button_pressed = choisi
	b.add_theme_font_override("font", C.DISPLAY)
	b.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(taille)))
	D.tab_state(b, dimensions, choisi, "")
	b.icon = null
	b.custom_minimum_size = Vector2(C.px(dimensions.x), C.px(dimensions.y))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(action)
	return b

static func _largeur(texte: String, taille: int) -> float:
	return C.DISPLAY.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(taille))).x / maxf(.01, C.density)

# --- Colonne « Qui fait quoi » ----------------------------------------------------------------------------------------

static func _qui_fait_quoi(app: Control, p: Panel, taille: Vector2, liste: Array) -> void:
	_titre(p, Rect2(24, 18, taille.x - 48, 44), "QUI FAIT QUOI")
	var confiees := liste.filter(func(t: Dictionary): return t.delegue)
	var demi := (taille.x - 48 - 14) / 2.0
	for item: Array in [[24.0, liste.size() - confiees.size(), "MOI", Charte.PANNEAU_2, Charte.IVOIRE, "RespCompteMoi"],
			[24.0 + demi + 14.0, confiees.size(), "LE STAFF", Charte.VERT_FRANC.darkened(.45), Charte.VERT_CLAIR, "RespCompteStaff"]]:
		var tuile := D.rect(p, Rect2(item[0], 76, demi, 108), item[3], 18)
		var nombre := _mot(tuile, Rect2(0, 8, demi, 62), str(item[1]), 52, item[4], 800, true, str(item[5]))
		nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_mot(tuile, Rect2(0, 70, demi, 28), str(item[2]), 17, Charte.IVOIRE_3, 600).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mot(p, Rect2(24, 204, taille.x - 48, 30), "TÂCHES CONFIÉES", 17, Charte.IVOIRE_3, 600)
	var porteurs: Array = []
	var comptes := {}
	for t: Dictionary in confiees:
		var avec: Dictionary = t.avec
		if avec.is_empty(): continue
		var id := str(avec.get("id", avec.get("name", "")))
		if not comptes.has(id):
			comptes[id] = 0
			porteurs.append(avec)
		comptes[id] += 1
	porteurs.sort_custom(func(a: Dictionary, b: Dictionary): return comptes[str(a.get("id", a.get("name", "")))] > comptes[str(b.get("id", b.get("name", "")))])
	var zone := Rect2(18, 240, taille.x - 36, taille.y - 240 - 84)
	var lignes := _defilement(app, p, zone, "RespPorteurs", "responsabilites_porteurs")
	for avec: Dictionary in porteurs:
		var rangee := _rangee(lignes, 70)
		_visage(app, rangee, Rect2(6, 8, 52, 52), avec)
		_mot(rangee, Rect2(72, 8, zone.size.x - 140, 28), str(avec.get("name", "")), 22, Charte.IVOIRE, 700, false)
		_mot(rangee, Rect2(72, 38, zone.size.x - 92, 24), _role(avec), 17, Charte.IVOIRE_3, 500, false)
		_mot(rangee, Rect2(zone.size.x - 66, 6, 40, 32), str(comptes[str(avec.get("id", avec.get("name", "")))]), 30, Charte.IVOIRE, 800).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		D.line(rangee, Vector2(4, 69), Vector2(zone.size.x - 20, 69), Charte.FILET)
	if porteurs.is_empty():
		_mot(_rangee(lignes, 48), Rect2(6, 8, zone.size.x - 20, 32), "Tu gères tout toi-même.", 19, Charte.IVOIRE_2, 500, false)
	var reprendre := _bouton("Tout reprendre", "RespReprendre", Vector2(220, 46), false, func(): _reprendre(app))
	reprendre.toggle_mode = false
	Ferme.si(reprendre, not confiees.is_empty() and not app._live().is_empty(), "match")
	Ferme.occupe(reprendre, confiees.is_empty())
	reprendre.add_theme_stylebox_override("normal", Charte.style_pilule(Color.TRANSPARENT, Charte.FILET, C.px(18), C.px(7)))
	p.add_child(reprendre)
	D.place(reprendre, Rect2(24, taille.y - 68, 220, 46))

static func _reprendre(app: Control) -> void:
	Choix.regler_defaut(app, "moi")
	app._command("responsabilite", {"key": "reprendre", "value": true})

# --- Liste des tâches ---------------------------------------------------------------------------------------------------

static func _defilement(app: Control, parent: Control, zone: Rect2, nom: String, cle: String) -> VBoxContainer:
	var defile := ScrollContainer.new()
	defile.name = nom
	defile.follow_focus = true
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(defile)
	D.place(defile, zone)
	var lignes := VBoxContainer.new()
	lignes.add_theme_constant_override("separation", 0)
	lignes.custom_minimum_size.x = C.px(zone.size.x - 16)
	defile.add_child(lignes)
	defile.get_v_scroll_bar().value_changed.connect(func(v: float): app.management_ui[cle] = int(v))
	V.restaurer_defilement(defile, int(app.management_ui.get(cle, 0)))
	return lignes

static func _rangee(lignes: VBoxContainer, h: float) -> Control:
	var rangee := Control.new()
	rangee.custom_minimum_size = Vector2(0, C.px(h))
	rangee.mouse_filter = Control.MOUSE_FILTER_PASS
	lignes.add_child(rangee)
	load("res://ui/survol_ligne.gd").rayer_ligne(rangee, -1)
	return rangee

static func _liste(app: Control, p: Panel, taille: Vector2, liste: Array) -> void:
	_titre(p, Rect2(X_TACHE, 18, 460, 44), "RESPONSABILITÉS")
	var filtre := str(app.management_ui.get(CLE_FILTRE, "tout"))
	var filtres: Array = [["tout", "Tout"]] + FAMILLES.filter(func(f: Array): return liste.any(func(t: Dictionary): return t.famille == f[0]))
	var x := taille.x - 24.0
	for i in range(filtres.size() - 1, -1, -1):
		var cle := str(filtres[i][0])
		var largeur := _largeur(str(filtres[i][1]), 20) + 44
		x -= largeur
		var b := _bouton(str(filtres[i][1]), "RespFiltre_" + cle, Vector2(largeur, 42), filtre == cle, func():
			app.management_ui[CLE_FILTRE] = cle
			app.management_ui[CLE_DEFIL] = 0
			app._render(), 20)
		p.add_child(b)
		D.place(b, Rect2(x, 20, largeur, 42))
		x -= 6
	for entete: Array in [[X_TACHE, "TÂCHE"], [X_QUI, "QUI S’EN CHARGE"], [X_AVEC, "AVEC"], [X_NIVEAU, "NIVEAU"]]:
		_mot(p, Rect2(entete[0], 76, 300, 28), str(entete[1]), 17, Charte.IVOIRE_3, 600)
	if liste.any(func(t: Dictionary): return bool(t.bloque)): Ferme.entete(p, Rect2(X_TACHE + 330, 20, 220, 42), Ferme.periode(app), "RespFerme")
	var zone := Rect2(14, 110, taille.x - 22, taille.y - 124)
	var lignes := _defilement(app, p, zone, "RespTaches", CLE_DEFIL)
	for famille: Array in FAMILLES:
		if filtre != "tout" and filtre != str(famille[0]): continue
		var groupe := liste.filter(func(t: Dictionary): return t.famille == famille[0])
		if groupe.is_empty(): continue
		var bande := _rangee(lignes, H_FAMILLE + 4)
		bande.name = "RespFamille_" + str(famille[0])
		D.rect(bande, Rect2(0, 2, zone.size.x - 16, H_FAMILLE), Charte.VERT_FRANC.darkened(.62), 10)
		_mot(bande, Rect2(X_TACHE - 14, 2, 500, H_FAMILLE), str(famille[1]).to_upper(), 22, Charte.VERT_CLAIR, 800)
		for t: Dictionary in groupe: _ligne(app, _rangee(lignes, H_LIGNE), t, zone.size.x - 16)

static func _ligne(app: Control, rangee: Control, t: Dictionary, largeur: float) -> void:
	var cle := str(t.cle)
	rangee.name = "RespTache_" + cle
	var d := -14.0  # la liste commence 14 unités après le bord du panneau
	var note := str(t.note)
	_mot(rangee, Rect2(X_TACHE + d, 10 if not note.is_empty() else 18, X_QUI - X_TACHE - 16, 32), str(t.titre), 24, Charte.IVOIRE, 700, false)
	if not note.is_empty():
		var sous := _mot(rangee, Rect2(X_TACHE + d, 42, X_QUI - X_TACHE - 16, 24), note, 17, Charte.IVOIRE_3, 500, false)
		# Note trop longue pour sa colonne (12 px réels en 1280 × 720) : sa forme courte plutôt que « … ».
		if t.has("note_courte") and sous.get_theme_font("font").get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, sous.get_theme_font_size("font_size")).x > (X_QUI - X_TACHE - 16) * C.density - 1.0:
			sous.text = str(t.note_courte)
	# « Moi / Staff » : boutons accolés, un clic applique.
	var cadre := PanelContainer.new()
	cadre.name = "RespChoix_" + cle
	var fond := C.box(Charte.PANNEAU_2, Color.TRANSPARENT, Charte.RAYON_PILULE, 4)
	fond.content_margin_top = C.px(4)
	fond.content_margin_bottom = C.px(4)
	cadre.add_theme_stylebox_override("panel", fond)
	cadre.mouse_filter = Control.MOUSE_FILTER_PASS
	var boutons := C.h(4)
	cadre.add_child(boutons)
	var total := 8.0
	for choix: Array in t.choix:
		var valeur := str(choix[0])
		var l := maxf(124.0, _largeur(str(choix[1]), 21) + 40)
		var choisi := valeur == str(t.valeur)
		var b := _bouton(str(choix[1]), "Resp_%s_%s" % [cle, valeur], Vector2(l, 40), choisi, func():
			if valeur == str(t.valeur): return
			(t.envoyer as Callable).call(valeur))
		b.button_pressed = choisi
		Ferme.si(b, bool(t.bloque), Ferme.periode(app), "", Ferme.ECRAN)
		b.add_theme_color_override("font_disabled_color", Charte.PANNEAU if choisi else Charte.IVOIRE_3)
		b.add_theme_stylebox_override("disabled", b.get_theme_stylebox("normal"))
		# La pilule choisie reste enfoncée : un second clic ne change rien.
		if choisi: b.toggled.connect(func(enfonce: bool):
			if not enfonce: b.set_pressed_no_signal(true))
		b.accessibility_name = "%s · %s%s" % [t.titre, choix[1], " (choisi)" if choisi else ""]
		boutons.add_child(b)
		total += l + 4
	rangee.add_child(cadre)
	D.place(cadre, Rect2(X_QUI + d, 12, total, 50))
	if t.has("consigne"): _consigne(app, rangee, t, X_QUI + d + total + 16, X_AVEC - X_QUI - total - 40)
	var avec: Dictionary = t.avec
	var efface: bool = not t.delegue
	var bloc := Control.new()
	bloc.name = "RespAvec_" + cle
	bloc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Plusieurs personnes possibles et la tâche confiée : la fiche devient le menu des visages.
	var menu: bool = t.delegue and not t.bloque and (t.get("candidats", []) as Array).size() > 1
	if menu:
		var ouvre := Button.new()
		ouvre.name = "RespQui_" + cle
		ouvre.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		ouvre.set_meta("immersive_style_applied", true)
		ouvre.add_theme_stylebox_override("normal", C.box(Charte.PANNEAU_2, Color.TRANSPARENT, 14, 0))
		ouvre.add_theme_stylebox_override("hover", C.box(Charte.PANNEAU_2.lightened(.08), Color.TRANSPARENT, 14, 0))
		ouvre.add_theme_stylebox_override("pressed", C.box(Charte.PANNEAU_2.lightened(.08), Color.TRANSPARENT, 14, 0))
		ouvre.accessibility_name = "%s · choisir la personne" % t.titre
		ouvre.pressed.connect(func(): _choisir_personne(app, rangee, t))
		rangee.add_child(ouvre)
		D.place(ouvre, Rect2(X_AVEC + d - 10, 6, X_NIVEAU - X_AVEC - 14, 62))
		_mot(ouvre, Rect2(X_NIVEAU - X_AVEC - 52, 14, 28, 30), "⌄", 24, Charte.IVOIRE_2, 800)
	rangee.add_child(bloc)
	D.place(bloc, Rect2(X_AVEC + d, 8, X_NIVEAU - X_AVEC - 16, 58))
	if avec.is_empty():
		_mot(bloc, Rect2(0, 14, 380, 30), "Poste vacant", 20, Charte.IVOIRE_3, 500, false)
	else:
		_visage(app, bloc, Rect2(0, 4, 50, 50), avec)
		_mot(bloc, Rect2(62, 4, X_NIVEAU - X_AVEC - 90, 28), str(avec.get("name", "")), 21, Charte.IVOIRE, 700, false)
		_mot(bloc, Rect2(62, 32, X_NIVEAU - X_AVEC - 90, 22), _role(avec), 16, Charte.IVOIRE_3, 500, false)
		# Tant que la tâche est à moi, la personne reste en retrait.
		if efface: bloc.modulate.a = .45
	if bool(t.niveau) and not avec.is_empty() and (avec.get("level") is int or avec.get("level") is float):
		var pastille := Control.new()
		pastille.name = "RespNiveau_" + cle
		pastille.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rangee.add_child(pastille)
		D.place(pastille, Rect2(X_NIVEAU + d + 8, 14, 46, 46))
		Services._lettre(pastille, 0, 23, avec, 46)
		if efface: pastille.modulate.a = .45
	D.line(rangee, Vector2(8, H_LIGNE - 1), Vector2(largeur - 8, H_LIGNE - 1), Charte.FILET)

## Petite fenêtre des visages : « Le staff choisit » (comme sans réglage), puis chaque membre capable et sa lettre.
static func _choisir_personne(app: Control, depuis: Control, t: Dictionary) -> void:
	var page: Node = depuis
	while page != null and page.find_child("RespListe", false, false) == null: page = page.get_parent()
	if page == null: return
	var gens: Array = t.candidats
	var largeur := 700.0
	var hauteur := minf(100.0 + (gens.size() + 1) * 72.0 + 20.0, 940.0)
	var fond := Fenetre.ouvrir(page as Control, FENETRE, str(t.titre), "", largeur, hauteur)
	D.place(page.find_child(FENETRE + "Voile", true, false) as Control, Rect2(0, 0, W, BAS))
	var zone := Rect2(20, 86, largeur - 40, hauteur - 106)
	var lignes := _defilement(app, fond, zone, "RespPersonnes", "responsabilites_personnes")
	for p: Dictionary in [{}] + gens:
		var id := str(p.get("id", ""))
		var retenu := id == str(t.choisi)
		var rangee := _rangee(lignes, 72)
		var b := Button.new()
		b.name = ("RespPersonne_" + (id if not id.is_empty() else "staff")).validate_node_name()
		b.set_meta("immersive_style_applied", true)
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var fond_ligne := C.box(Charte.VERT_FRANC.darkened(.45) if retenu else Color.TRANSPARENT, Color.TRANSPARENT, 12, 0)
		b.add_theme_stylebox_override("normal", fond_ligne)
		b.add_theme_stylebox_override("hover", C.box(Charte.PANNEAU_2.lightened(.08), Color.TRANSPARENT, 12, 0))
		b.add_theme_stylebox_override("pressed", fond_ligne)
		b.accessibility_name = "%s%s" % [p.get("name", "Le staff choisit"), " (choisi)" if retenu else ""]
		b.pressed.connect(func():
			Fenetre.fermer(page, FENETRE)
			if not retenu: app._command("responsabilite", {"key": "qui:" + str(t.cle), "value": id}))
		rangee.add_child(b)
		D.place(b, Rect2(0, 3, zone.size.x - 20, 66))
		if p.is_empty():
			_mot(b, Rect2(76, 18, 440, 30), "Le staff choisit", 23, Charte.IVOIRE, 700, false)
			continue
		_visage(app, b, Rect2(10, 8, 50, 50), p)
		_mot(b, Rect2(76, 8, zone.size.x - 180, 28), str(p.get("name", "")), 22, Charte.IVOIRE, 700, false)
		_mot(b, Rect2(76, 36, zone.size.x - 180, 22), _role(p), 17, Charte.IVOIRE_3, 500, false)
		var pastille := Control.new()
		pastille.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(pastille)
		D.place(pastille, Rect2(zone.size.x - 86, 10, 46, 46))
		Services._lettre(pastille, 0, 23, p, 46)

static func _consigne(app: Control, rangee: Control, t: Dictionary, x: float, largeur: float) -> void:
	var consignes: Array = t.get("consignes", CONSIGNES)
	var cle := str(t.get("consigne_cle", "consigne"))
	var liste := OptionButton.new()
	liste.name = str(t.get("consigne_nom", "RespConsigne"))
	liste.accessibility_name = str(t.get("consigne_titre", "Consigne du directeur sportif"))
	liste.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	liste.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	liste.clip_text = true
	for item: Array in consignes:
		liste.add_item(str(item[1]))
		liste.set_item_metadata(liste.item_count - 1, str(item[0]))
		if str(item[0]) == str(t.consigne): liste.select(liste.item_count - 1)
	Ferme.si(liste, bool(t.bloque), Ferme.periode(app), "", Ferme.ECRAN)
	Ferme.occupe(liste, not bool(t.get("consigne_active", false)))
	liste.item_selected.connect(func(i: int): app._command("responsabilite", {"key": cle, "value": str(consignes[i][0])}))
	Kit.styler_liste(liste)
	rangee.add_child(liste)
	D.place(liste, Rect2(x, 16, minf(largeur, 320), 42))
