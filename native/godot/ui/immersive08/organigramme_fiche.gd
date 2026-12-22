extends RefCounted
## Club › Organigramme : les trois panneaux de droite (maquette C) et leurs contenus. La fiche du visage choisi
## (Discuter, Prolonger, Fiche complète, Libérer), les réglages du service (postes en plus, responsabilité confiée,
## poste libre → ses candidats) et les quatre services. En 1280 les mêmes panneaux s'ouvrent en petite fenêtre.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Ferme = preload("res://ui/ferme.gd")
const Pastilles = preload("res://ui/immersive08/pastilles_club.gd")
const StaffServices = preload("res://ui/immersive08/staff_services.gd")
const StaffTable = preload("res://ui/staff_career_view.gd")
const Donnees = preload("res://ui/immersive08/organigramme_donnees.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Conversation = preload("res://ui/conversation_panneau.gd")
const ConversationFiche = preload("res://ui/conversation_fiche.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Pieces = preload("res://ui/immersive08/organigramme_pieces.gd")
const G = preload("res://ui/game_skin.gd")

## Hauteurs des trois panneaux de la colonne (unités du gabarit).
const H_FICHE := 512.0
const H_SERVICE := 338.0
const ECART := 14.0

static func _panneau(parent: Control, zone: Rect2, nom: String, liseré: Color = Color.TRANSPARENT) -> VBoxContainer:
	var p := Panel.new()
	p.name = nom
	var style := Charte.style_panneau(Charte.PANNEAU, maxi(3, C.px(24)), 0)
	if liseré.a > 0.0:
		style.border_color = Color(liseré, .6)
		style.set_border_width_all(1)
	p.add_theme_stylebox_override("panel", style)
	parent.add_child(p)
	D.place(p, zone)
	var v := C.v(8)
	v.name = "Contenu"
	p.add_child(v)
	D.place(v, Rect2(22, 16, zone.size.x - 44, zone.size.y - 28))
	return v

static func _ligne(parent: Container, ecart: int = 10) -> HBoxContainer:
	var h := C.h(ecart)
	parent.add_child(h)
	return h

static func _mot(parent: Container, texte: String, taille: int, couleur: Color, gras: int = 700) -> Label:
	var l := C.label(texte, taille, couleur, true, gras)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(l)
	return l

static func _etendre(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c

static func _lettre(parent: Container, niveau: Variant, taille: float, nom: String) -> void:
	var l: Dictionary = ConversationFiche.lettre_staff(niveau)
	if int(l.get("bas", -1)) < 0: return
	var case := Control.new()
	case.custom_minimum_size = Vector2(taille, taille) * C.density
	case.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	case.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(case)
	Notation.pastille(case, 0, taille / 2.0, int(l.bas), taille, nom)

static func _pilules(parent: Container, items: Array, fermer: Callable, id: String) -> void:
	var flux := HFlowContainer.new()
	flux.name = id
	flux.add_theme_constant_override("h_separation", C.px(8))
	flux.add_theme_constant_override("v_separation", C.px(6))
	parent.add_child(flux)
	for it: Array in items:
		var action: Callable = it[3] if it.size() > 3 else Callable()
		var geste := Callable()
		if action.is_valid():
			geste = func():
				if fermer.is_valid(): fermer.call()
				action.call()
		flux.add_child(Pastilles.pastille(str(it[0]), it[1], str(it[2]), "", 17, "", geste))

## Rangée « intitulé · jauge · mot ».
static func _jauge(parent: Container, intitule: String, part: float, mot: String, couleur: Color) -> void:
	var h := _ligne(parent, 12)
	var l := _mot(h, intitule, 18, Charte.IVOIRE_2, 600)
	l.custom_minimum_size.x = 190 * C.density
	var barre := Pieces.Barre.new()
	barre.part = part
	barre.couleur = couleur
	barre.custom_minimum_size = Vector2(80, 10) * C.density
	barre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(barre)
	var v := _mot(h, mot, 19, Charte.IVOIRE, 700)
	v.custom_minimum_size.x = 96 * C.density
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

static func _bouton(parent: Container, texte: String, nom: String, action: Callable, plein := false) -> Button:
	var b := Button.new()
	b.name = nom
	b.text = texte
	C.style_bouton_contour(b, 21)
	if plein:
		# Aplat ivoire : dans le Club, l'or est réservé à « Continuer ».
		for look: String in ["normal", "hover", "pressed"]:
			var fond := (b.get_theme_stylebox(look) as StyleBoxFlat).duplicate() as StyleBoxFlat
			fond.bg_color = Charte.IVOIRE if look != "hover" else Color.WHITE
			fond.border_color = fond.bg_color
			b.add_theme_stylebox_override(look, fond)
		for cle: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(cle, Charte.PANNEAU)
	b.custom_minimum_size.y = 48 * C.density
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(action)
	parent.add_child(b)
	return b

# --- La fiche du visage choisi ----------------------------------------------------------------------------------------

## `fermer` : referme la petite fenêtre qui porte la fiche (1280) ; invalide quand la fiche est posée dans la colonne.
static func fiche(app: Control, parent: Control, zone: Rect2, e: Dictionary, fermer: Callable = Callable()) -> void:
	var s := Donnees.service(str(e.service))
	var teinte: Color = s[2]
	var p: Dictionary = e.p
	var id := str(p.get("id", ""))
	var v := _panneau(parent, zone, "OrgaFiche", teinte)
	var tete := _ligne(v, 18)
	var case := Control.new()
	case.custom_minimum_size = Vector2(120, 120) * C.density
	case.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tete.add_child(case)
	Pieces.disque(case, Rect2(0, 0, 120, 120), p, teinte, 4.0).name = "OrgaFichePortrait"
	var mots := C.v(2)
	_etendre(mots)
	mots.alignment = BoxContainer.ALIGNMENT_CENTER
	tete.add_child(mots)
	var nom := C.label(Kit.casse(str(p.get("name", ""))).to_upper(), 32, Charte.IVOIRE, true, 800)
	nom.name = "OrgaFicheNom"
	nom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nom.add_theme_font_override("font", Charte.TITRE_EXTRA)
	mots.add_child(nom)
	var direction := bool(e.get("direction", false))
	var sous: Array[String] = [str(e.role)]
	if str(e.role) != str(s[1]): sous.append(str(s[1]))
	if not direction and int(p.get("age", 0)) > 0: sous.append("%d ans" % int(p.age))
	var resume := C.label(" · ".join(sous), 18, Charte.IVOIRE_2, false, 500)
	resume.name = "OrgaFicheRole"
	resume.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mots.add_child(resume)
	if direction:
		_fiche_direction(app, v, e, fermer)
		return
	var coin := C.v(0)
	tete.add_child(coin)
	_lettre(coin, p.get("level"), 52, "OrgaFicheLettre")
	var saison := int(app.model.get("meta", {}).get("season", 0))
	var infos: Array = []
	if p.get("contractEnd") != null: infos.append(["Fin " + G.season_label(p.contractEnd), Pastilles.ORANGE if int(p.contractEnd) <= saison else Pastilles.TURQUOISE, "lock"])
	var paie := Donnees.salaire(app, id)
	if not paie.is_empty(): infos.append([paie, Charte.IVOIRE_2, "money"])
	if p.get("entrySeason") != null: infos.append(["Depuis " + G.season_label(p.entrySeason), Charte.IVOIRE_2, "check"])
	_pilules(v, infos, fermer, "OrgaFicheContrat")
	var poste := str(e.role) if str(e.role).length() <= 18 else "Au poste"
	var n := Donnees.crans(p.get("level"))
	if n > 0: _jauge(v, poste, n / 5.0, Donnees.MOTS[n - 1], teinte)
	var xp := Donnees.experience(p)
	if xp > 0: _jauge(v, "Expérience", xp / 5.0, Donnees.MOTS[xp - 1], teinte)
	var recents := Donnees.recents(app, e)
	if not recents.is_empty(): _pilules(v, recents, fermer, "OrgaFicheRecents")
	var vide := Control.new()
	vide.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(vide)
	_actions(app, v, e, fermer)

static func _actions(app: Control, v: VBoxContainer, e: Dictionary, fermer: Callable) -> void:
	var p: Dictionary = e.p
	var id := str(p.get("id", ""))
	var grille := GridContainer.new()
	grille.name = "OrgaActions"
	grille.columns = 2
	grille.add_theme_constant_override("h_separation", C.px(10))
	grille.add_theme_constant_override("v_separation", C.px(8))
	v.add_child(grille)
	var fin := func():
		if fermer.is_valid(): fermer.call()
	var courante := Conversation.courante_staff(app.model)
	var reprise := not courante.is_empty() and not bool(courante.get("fini", false)) and Conversation.meme_staff(courante, p)
	var discussion := Conversation.discussion_staff(app.model, p)
	if reprise or not discussion.is_empty():
		var staff_id := str(courante.get("staffId", "")) if reprise else str(discussion.get("staffId", ""))
		var sujet := str(discussion.get("sujet", ""))
		var role := str(discussion.get("role", courante.get("role", "")))
		_bouton(grille, "Reprendre" if reprise else "Discuter", "OrgaDiscuter", func():
			fin.call()
			Conversation.parler_staff(app, staff_id, sujet, role), true)
	var carriere: Dictionary = app.model.get("clubLife", {}).get("staffCareer", {})
	var actif: bool = carriere.get("active", false) == true
	if actif and p.get("canRenew", false):
		_bouton(grille, "Prolonger", "OrgaProlonger", func():
			fin.call()
			StaffTable._contract(app, p, carriere, true))
	_bouton(grille, "Fiche complète", "OrgaFicheComplete", func():
		fin.call()
		app.navigation_controller.open_entity({"kind": "staff", "id": id}))
	if actif and p.get("canRelease", false):
		_depart(app, grille, p, carriere, "staff_release", "Libérer", "Le membre du staff redeviendra disponible au recrutement.", "OrgaLiberer", fin)
	if actif and p.get("canRetire", false):
		_depart(app, grille, p, carriere, "staff_retire", "Retraite", "Cette personne quittera définitivement le marché du staff.", "OrgaRetraite", fin)

## Même commande et même confirmation (coût écrit) que l'onglet Staff ; seul l'habillage change.
static func _depart(app: Control, grille: GridContainer, p: Dictionary, carriere: Dictionary, commande: String, titre: String, detail: String, nom: String, fin: Callable) -> void:
	var b := StaffTable._departure(app, grille, p, carriere, commande, titre, detail)
	b.name = nom
	b.text = titre
	C.style_bouton_contour(b, 21)
	for cle: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(cle, Pastilles.ROUGE)
	b.custom_minimum_size = Vector2(0, 48 * C.density)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.pressed.connect(fin)

static func _fiche_direction(app: Control, v: VBoxContainer, e: Dictionary, fermer: Callable) -> void:
	var d := Donnees.direction(app)
	var president := str(e.cle) == "president"
	var infos: Array = []
	var autre: String = d.director if president else d.president
	if not autre.is_empty(): infos.append([("DS · " if president else "Président · ") + Kit.casse(autre, true), Pastilles.VIOLET, "people"])
	_pilules(v, infos, fermer, "OrgaFicheContrat")
	var confiance: Variant = app.model.get("meta", {}).get("trust")
	if confiance is int or confiance is float:
		var n := clampi(roundi(float(confiance) / 20.0), 1, 5)
		_jauge(v, "Confiance en toi", n / 5.0, Donnees.MOTS[n - 1], Pastilles.VIOLET)
	var forme: Variant = d.table.get("form", [])
	var recents: Array = []
	if forme is Array:
		for r: Variant in forme:
			var lettre := str(r)
			recents.append([lettre, Pastilles.VERT if lettre in ["V", "W"] else Pastilles.ROUGE if lettre in ["D", "L"] else Pastilles.ORANGE, "", func(): app._navigate("Calendrier")])
	if not recents.is_empty(): _pilules(v, recents, fermer, "OrgaFicheRecents")
	var vide := Control.new()
	vide.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(vide)
	_bouton(v, "Direction du club", "OrgaDirectionOuvrir", func():
		if fermer.is_valid(): fermer.call()
		app._navigate("Stratégie"))

# --- Les réglages du service --------------------------------------------------------------------------------------------

## `reglage` : appelé juste avant une commande, pour que la petite fenêtre se rouvre après la réponse du moteur.
static func panneau_service(app: Control, parent: Control, zone: Rect2, sid: String, fermer: Callable = Callable(), reglage: Callable = Callable()) -> void:
	var s := Donnees.service(sid)
	var teinte: Color = s[2]
	var v := _panneau(parent, zone, "OrgaPanneauService")
	var moteur: Dictionary = Donnees.services_moteur(app).get(sid, {})
	var tete := _ligne(v, 10)
	var icone := C.icon(str(s[3]), 28, teinte)
	icone.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tete.add_child(icone)
	_etendre(_mot(tete, str(s[1]).to_upper(), 28, Charte.IVOIRE, 800))
	if moteur.is_empty():
		_bouton(v, "Direction du club" if sid == "direction" else "Onglet Staff", "OrgaServiceOuvrir", func():
			if fermer.is_valid(): fermer.call()
			app._navigate("Stratégie" if sid == "direction" else "Staff"))
		return
	var avis: Dictionary = moteur.get("avis", {})
	var moyenne := int(avis.get("moyenne", 0))
	var n := Donnees.crans(moyenne) if moyenne > 0 else 0
	if n > 0:
		_mot(tete, Donnees.MOTS[n - 1], 19, Charte.IVOIRE_2, 600)
		_lettre(tete, moyenne, 40, "OrgaServiceLettre")
	if sid == "coaching":
		var coach: String = Donnees.direction(app).coach
		if not coach.is_empty(): _pilules(v, [["Entraîneur principal · " + coach, teinte, "tactic"]], fermer, "OrgaServiceCoach")
	var par := StaffServices.repartition(app)
	_postes_en_plus(app, v, moteur, reglage)
	var bloquee: bool = not app._live().is_empty() or not app.model.get("decisions", {}).has("delegation") or app.model.meta.get("phase") == "ended"
	var cle := "lineup" if sid == "coaching" else ("training" if sid == "fitness" else "")
	for item: Dictionary in StaffServices._delegations(app) if not cle.is_empty() else []:
		if str(item.cle) != cle: continue
		var rangee := _ligne(v, 10)
		rangee.name = "OrgaDelegation"
		_etendre(_mot(rangee, "Composition" if cle == "lineup" else "Charge", 20, Charte.IVOIRE, 700))
		StaffServices._segments(app, rangee, item, par, bloquee)
		if reglage.is_valid():
			for b: Node in rangee.find_children("StaffDelegation_*", "Button", true, false): (b as Button).button_down.connect(reglage)
	# Effet du service (flèches, jamais de pourcentage) et avis des dirigeants.
	var etat := _ligne(v, 10)
	etat.name = "OrgaServiceEtat"
	StaffServices._effet(etat, moteur)
	var ressort := Control.new()
	ressort.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	etat.add_child(ressort)
	var a: Array = StaffServices.AVIS.get(str(avis.get("verdict", "satisfaits")), StaffServices.AVIS.satisfaits)
	var pastille := Pastilles.pastille("Dirigeants · " + str(a[0]).to_lower(), a[1], str(a[2]), "", 17, "OrgaServiceAvis")
	pastille.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	etat.add_child(pastille)
	_poste_libre(app, v, sid, moteur, fermer)

static func _postes_en_plus(app: Control, v: VBoxContainer, moteur: Dictionary, reglage: Callable) -> void:
	var sid := str(moteur.id)
	var cible := int(moteur.get("cible", 0))
	var tenus: int = moteur.get("enPlus", []).size()
	var rangee := _ligne(v, 10)
	rangee.name = "OrgaPostesEnPlus"
	_mot(rangee, "Postes en plus", 20, Charte.IVOIRE, 700)
	var paie: Dictionary = moteur.get("salaire", {})
	var prix := _etendre(_mot(rangee, "%s / poste" % G.salary(int(paie.get("affiche", paie).get("parPoste", 0))), 16, Charte.IVOIRE_3, 600))
	prix.name = "OrgaPrixPoste"
	# Match en cours : « − » et « + » restent dessinés, le mot est posé une fois devant eux.
	var bloque: bool = StaffServices.projection(app).get("locked", false) == true
	if bloque: Ferme.etiquette(rangee, Rect2(), Ferme.periode(app), "OrgaCibleFerme").size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var geste := func(nom: String, signe: String, valeur: int, permis: bool) -> void:
		var b := Button.new()
		b.name = nom
		b.text = signe
		C.style_bouton_contour(b, 22)
		b.custom_minimum_size = Vector2(46, 40) * C.density
		Ferme.si(b, bloque, Ferme.periode(app), "", Ferme.ECRAN)
		Ferme.occupe(b, not permis)
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.accessibility_name = "%s · postes en plus : %d" % [Donnees.service(sid)[1], valeur]
		b.pressed.connect(func():
			if reglage.is_valid(): reglage.call()
			StaffServices._viser(app, sid, valeur))
		rangee.add_child(b)
	geste.call("OrgaCibleMoins", "−", cible - 1, not bloque and cible > int(moteur.get("plancher", 0)))
	var compte := _mot(rangee, "%d/%d" % [tenus, cible], 22, Charte.IVOIRE_3 if cible == 0 else (Charte.GAIN if tenus >= cible else Charte.INTENSIF), 800)
	compte.name = "OrgaCibleCompte"
	geste.call("OrgaCiblePlus", "+", cible + 1, not bloque and cible < int(moteur.get("max", 3)))

static func _poste_libre(app: Control, v: VBoxContainer, sid: String, moteur: Dictionary, fermer: Callable) -> void:
	var libres := Donnees.postes_libres(moteur)
	var rangee := _ligne(v, 10)
	rangee.name = "OrgaPosteLibre"
	if libres.is_empty():
		_etendre(_mot(rangee, "Postes", 20, Charte.IVOIRE, 700))
		var complet := Pastilles.pastille("Au complet", Pastilles.VERT, "check", "", 17, "OrgaComplet")
		complet.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rangee.add_child(complet)
		return
	_mot(rangee, "Poste libre", 20, Charte.IVOIRE, 700)
	var libelle := str(libres[0].libelle)
	if libres.size() > 1: libelle += " +%d" % (libres.size() - 1)
	var pastille := Pastilles.pastille(libelle, Pastilles.ORANGE, "", ", ".join(libres.map(func(x: Dictionary): return str(x.libelle))), 17, "OrgaPosteLibreNom")
	pastille.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rangee.add_child(pastille)
	var ressort := Control.new()
	ressort.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rangee.add_child(ressort)
	var b := _bouton(rangee, "+ Recruter", "OrgaRecruter", func():
		if fermer.is_valid(): fermer.call()
		recruter(app, sid))
	b.size_flags_horizontal = Control.SIZE_SHRINK_END

## Ouvre le tableau habituel du Staff : sur les candidats de ce service, ou sur l'équipe en liste (`sid` vide, onglet 0).
static func recruter(app: Control, sid: String, onglet: int = 1) -> void:
	var lecture: Dictionary = app.StaffViews.reading(app)
	lecture.navigation_id = ""
	lecture.tab = onglet; lecture.page = 0; lecture.search = ""; lecture.scroll = 0
	lecture.service = sid
	app.selected_staff_club = int(app.model.club.id)
	app.management_ui.erase("club_page")
	app.management_ui[StaffServices.CLE_VUE] = "tous"
	app._navigate("Staff")

# --- Les services -------------------------------------------------------------------------------------------------------

## `choisir` : sélectionne un service ; `survol` : met ses visages en avant sur la carte.
static func liste_services(app: Control, parent: Control, zone: Rect2, choisir: Callable, survol: Callable) -> void:
	var v := _panneau(parent, zone, "OrgaServices")
	v.add_theme_constant_override("separation", C.px(2))
	var tete := _ligne(v, 10)
	_mot(tete, "LES SERVICES", 26, Charte.IVOIRE, 800).name = "OrgaServicesTitre"
	var moteur := Donnees.services_moteur(app)
	for s: Array in Donnees.SERVICES:
		var sid: String = s[0]
		if sid == "direction": continue
		var b := Button.new()
		b.name = "OrgaService_" + sid
		StaffTable.styler_rangee(b)
		b.custom_minimum_size.y = 40 * C.density
		b.accessibility_name = str(s[1])
		b.pressed.connect(func(): choisir.call(sid))
		b.mouse_entered.connect(func(): survol.call(sid))
		b.mouse_exited.connect(func(): survol.call(""))
		v.add_child(b)
		var h := C.h(10)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(h)
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 8 * C.density
		var nom := _etendre(_mot(h, str(s[1]), 20, s[2], 700))
		nom.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var moyenne := int(moteur.get(sid, {}).get("avis", {}).get("moyenne", 0))
		if moyenne > 0:
			var signal_ := Pieces.Crans.new()
			signal_.n = Donnees.crans(moyenne)
			signal_.couleur = s[2]
			signal_.mouse_filter = Control.MOUSE_FILTER_IGNORE
			signal_.custom_minimum_size = Vector2(62, 28) * C.density
			signal_.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(signal_)
			_lettre(h, moyenne, 32, "OrgaLettre_" + sid)
	liens(app, v)

static func liens(app: Control, parent: Container) -> void:
	var rangee := _ligne(parent, 20)
	rangee.name = "OrgaLiens"
	var lien := func(texte: String, nom: String, action: Callable) -> void:
		var b := Button.new()
		b.name = nom
		b.text = texte + " →"
		C.style_bouton_lien(b, 19)
		for cle: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(cle, Charte.IVOIRE)
		b.pressed.connect(action)
		rangee.add_child(b)
	lien.call("Travail du club", "OrgaTravail", func(): app._navigate("Travail du club"))
	if app.model.get("clubLife", {}).get("staffMentoring", {}).get("available", false):
		lien.call("Mentorat", "OrgaMentorat", func(): load("res://ui/immersive08/club_pages.gd").ouvrir(app, "mentorat"))
