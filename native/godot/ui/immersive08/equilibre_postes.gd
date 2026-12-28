extends RefCounted
## Fenêtre « Équilibre par poste » (maquette C « Les visages » choisie le 07/12/2026), ouverte par la tuile APTES de
## l'Effectif. Une ligne par poste : les visages (grisés et marqués s'ils sont indisponibles, cerclés d'orange en fin
## de contrat), une place « + » en pointillé par joueur apte qui manque, et « aptes / minimum » en bout de ligne.
## Minimum : deux joueurs par maillot, le seuil des « postes courts » du Planificateur. Lecture seule.
## Clic sur une ligne : la liste se filtre sur le poste ; sur un visage : fiche complète ; sur « + » : recrutement.

const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const U = preload("res://ui/management_state.gd")
const Charte = preload("res://ui/charte.gd")
const Socle = preload("res://ui/immersive08/squad_socle.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")

const NOM := "EquilibrePostes"
const VERT := Color("3fcf6e")
const ORANGE := Color("ff9a3c")
const ROUGE := Color("ff5a5a")
const ENCRE := Color("0b1517")
## Libellés courts (petite fenêtre, RECO de la maquette), dans l'ordre de Socle.POSTES.
const COURTS := ["Pil. G.", "Talon.", "Pil. D.", "2e ligne", "3e l. aile", "N° 8", "Demi m.", "Ouvreur", "Ailier", "Centre", "Arrière"]
const GRIS := "shader_type canvas_item;\nvoid fragment() { vec4 c = texture(TEXTURE, UV); float g = dot(c.rgb, vec3(0.299, 0.587, 0.114)); COLOR = vec4(vec3(g) * 0.55, c.a * COLOR.a); }"

## Une entrée par poste : joueurs (aptes d'abord), aptes, fins de contrat, minimum et couleur d'état.
## Rouge : moins d'aptes que le minimum ; orange : il manquerait du monde sans les fins de contrat ; vert : couvert.
static func lignes(joueurs: Array, saison: int) -> Array:
	var sortie: Array = []
	for i in Socle.POSTES.size():
		var poste: Array = Socle.POSTES[i]
		var numeros: Array = poste[1]
		var aptes: Array = []
		var absents: Array = []
		var fins := 0
		var aptes_restants := 0
		for p: Variant in joueurs:
			if not p is Dictionary: continue
			var siens := Socle.primary_numbers(p)
			if not numeros.any(func(n: Variant): return int(n) in siens): continue
			var fin: bool = p.get("contractEnd") != null and int(p.contractEnd) <= saison
			var motif := U.indisponibilite(p)
			var entree := {"p": p, "fin": fin, "motif": motif}
			if fin: fins += 1
			if motif.is_empty():
				aptes.append(entree)
				if not fin: aptes_restants += 1
			else: absents.append(entree)
		var minimum := numeros.size() * 2
		var couleur := ROUGE if aptes.size() < minimum else ORANGE if aptes_restants < minimum else VERT
		sortie.append({"nom": str(poste[0]), "court": COURTS[i], "numeros": numeros, "joueurs": aptes + absents, "aptes": aptes.size(), "minimum": minimum, "fins": fins, "couleur": couleur})
	return sortie

## Valeur de `state.poste_groupe` qui garde un seul poste dans la liste (lue par listes_joueurs.gd).
static func filtre(ligne: Dictionary) -> String:
	return "poste:%s:%s" % [",".join((ligne.numeros as Array).map(func(n: Variant): return str(int(n)))), ligne.nom]

static func fermer(app: Control) -> void:
	if not is_instance_valid(app): return
	var calque := app.get_node_or_null(NOM)
	if calque == null: return
	calque.hide()
	calque.name = NOM + "Fermee"
	calque.queue_free()

## `page` : l'écran Effectif (squad_canvas.gd) ; `ancre` : la tuile APTES sous laquelle la fenêtre s'ouvre.
static func ouvrir(page: Control, ancre: Control) -> void:
	var app: Control = page.app
	fermer(app)
	if not is_instance_valid(ancre) or not ancre.is_inside_tree(): return
	var saison := int(app.model.get("meta", {}).get("season", 1))
	var joueurs: Array = app.model.get("squad", [])
	var donnees := lignes(joueurs, saison)
	var petit := C.density < .6
	var m := {"l": 1200.0, "tete": 100.0, "rang": 84.0, "visage": 60.0, "pas": 74.0, "nom": 170.0, "t": 30, "pied": 92.0} if petit \
		else {"l": 940.0, "tete": 86.0, "rang": 66.0, "visage": 50.0, "pas": 63.0, "nom": 232.0, "t": 25, "pied": 76.0}

	var calque := Control.new()
	calque.name = NOM
	calque.z_index = 100
	app.add_child(calque)
	calque.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var voile := Button.new()
	voile.name = "EquilibreVoile"
	voile.focus_mode = Control.FOCUS_NONE
	var teinte := StyleBoxFlat.new()
	teinte.bg_color = Color(0.02, 0.04, 0.045, .45)
	for etat: String in ["normal", "hover", "pressed", "focus"]: voile.add_theme_stylebox_override(etat, teinte)
	calque.add_child(voile)
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	voile.pressed.connect(fermer.bind(app))
	PetiteFenetre.enregistrer(calque, fermer.bind(app))

	var l: float = m.l
	var h: float = float(m.tete) + donnees.size() * float(m.rang) + float(m.pied)
	var taille := Vector2(l, h) * C.density
	var zone := ancre.get_global_rect()
	var origine: Vector2 = calque.get_global_transform().affine_inverse() * zone.position
	var ecran := app.size
	var position := Vector2(clampf(origine.x - 4.0, 8.0, maxf(8.0, ecran.x - taille.x - (48.0 if petit else 16.0))),
		clampf(origine.y + zone.size.y + 14.0 * C.density, 8.0, maxf(8.0, ecran.y - taille.y - 8.0)))
	var fiche := Panel.new()
	fiche.name = "EquilibreFiche"
	var fond := C.box(Charte.PANNEAU_3, Color(Charte.IVOIRE, .10), 18, 0)
	fond.shadow_color = Color(0, 0, 0, .6)
	fond.shadow_size = maxi(8, C.px(36))
	fiche.add_theme_stylebox_override("panel", fond)
	# Pointe vers la tuile : seulement quand la fenêtre est restée juste dessous.
	if is_equal_approx(position.y, origine.y + zone.size.y + 14.0 * C.density):
		var pointe := Polygon2D.new()
		pointe.color = Charte.PANNEAU_3
		var x := clampf(origine.x + 52.0 * C.density, position.x + 30.0, position.x + taille.x - 30.0)
		var e := 13.0 * C.density
		pointe.polygon = PackedVector2Array([Vector2(x - e, position.y + 1), Vector2(x, position.y - e), Vector2(x + e, position.y + 1)])
		calque.add_child(pointe)
	calque.add_child(fiche)
	fiche.position = position
	fiche.size = taille

	_tete(page, fiche, m, joueurs)
	for i in donnees.size():
		_ligne(page, fiche, m, donnees[i], i, float(m.tete) + i * float(m.rang), petit)
	_pied(page, fiche, m, joueurs, saison, h - float(m.pied))
	(fiche.find_child("EquilibreFermer", true, false) as Button).grab_focus.call_deferred()

static func _tete(page: Control, fiche: Control, m: Dictionary, joueurs: Array) -> void:
	var app: Control = page.app
	var l: float = m.l
	var milieu: float = float(m.tete) / 2.0
	var icone := C.icon("people", 34, Color("ecca7a"))
	fiche.add_child(icone)
	D.place(icone, Rect2(32, milieu - 17, 34, 34))
	D.text(fiche, 78, milieu + 11, "ÉQUILIBRE PAR POSTE", 29, Charte.IVOIRE, 800, 480)
	var aptes := joueurs.filter(func(p: Variant): return p is Dictionary and U.indisponibilite(p).is_empty()).size()
	var suite := "/ %d aptes" % joueurs.size()
	var ls := R.largeur(suite, 24) + 4.0
	var ln := R.largeur(str(aptes), 42, 800) + 4.0
	var x := l - 32.0 - 56.0 - 18.0 - ls - 10.0 - ln
	var chiffre := D.text(fiche, x, milieu + 15, str(aptes), 42, Color("bfe3c4"), 800, ln)
	chiffre.name = "EquilibreNombreAptes"
	D.text(fiche, x + ln + 10.0, milieu + 13, suite, 24, Charte.IVOIRE_2, 700, ls)
	var seuls := _bouton(fiche, Rect2(x - 12, milieu - 28, ln + ls + 34, 56), "EquilibreAptes", "Ne garder que les joueurs aptes", 28)
	seuls.pressed.connect(func():
		fermer(app)
		page._appliquer_puce("aptes"))
	var croix := _bouton(fiche, Rect2(l - 32 - 56, milieu - 28, 56, 56), "EquilibreFermer", "Fermer", 28, Color(Charte.IVOIRE, .06))
	D.text(croix, 28, 38, "✕", 28, Charte.IVOIRE, 700, 56, HORIZONTAL_ALIGNMENT_CENTER).mouse_filter = Control.MOUSE_FILTER_IGNORE
	croix.pressed.connect(fermer.bind(app))

static func _ligne(page: Control, fiche: Control, m: Dictionary, ligne: Dictionary, i: int, y: float, petit: bool) -> void:
	var app: Control = page.app
	var l: float = m.l
	var h: float = m.rang
	D.line(fiche, Vector2(32, y), Vector2(l - 32, y), Color(Charte.IVOIRE, .10))
	var zone := _bouton(fiche, Rect2(16, y + 2, l - 32, h - 4), "EquilibreLigne%d" % i, "Voir %s dans la liste" % str(ligne.nom).to_lower(), 12)
	zone.pressed.connect(_filtrer.bind(page, filtre(ligne)))
	D.rect(fiche, Rect2(32, y + h / 2.0 - 8, 16, 16), ligne.couleur, 8).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nom := D.text(fiche, 62, y + h / 2.0 + float(m.t) * .36, ligne.court if petit else ligne.nom, int(m.t), Charte.IVOIRE, 700, float(m.nom) - 36.0)
	nom.name = "EquilibreNom%d" % i
	nom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var joueurs: Array = ligne.joueurs
	var manques: int = maxi(0, int(ligne.minimum) - int(ligne.aptes))
	var debut: float = 32.0 + float(m.nom)
	var largeur_compte := 100.0
	var x_compte := l - 32.0 - 36.0 - largeur_compte
	var places := joueurs.size() + manques
	var d: float = m.visage
	var pas: float = m.pas if places <= 1 else minf(m.pas, (x_compte - 22.0 - debut - d) / float(places - 1))
	var haut := y + (h - d) / 2.0
	for k in joueurs.size():
		_visage(app, fiche, Rect2(debut + k * pas, haut, d, d), joueurs[k], "EquilibreVisage%d_%d" % [i, k])
	for k in manques:
		_place_libre(page, fiche, Rect2(debut + (joueurs.size() + k) * pas, haut, d, d), ligne, "EquilibreManque%d_%d" % [i, k])
	var pilule := D.rect(fiche, Rect2(x_compte, y + h / 2.0 - 22, largeur_compte, 44), ligne.couleur, 22)
	pilule.name = "EquilibreCompte%d" % i
	pilule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var grand := str(ligne.aptes)
	var petit_texte := "/%d" % int(ligne.minimum)
	var lg := R.largeur(grand, 30, 800)
	var lp := R.largeur(petit_texte, 21, 700)
	var x0 := (largeur_compte - lg - lp - 3.0) / 2.0
	D.text(pilule, x0, 33, grand, 30, ENCRE, 800, lg + 4)
	D.text(pilule, x0 + lg + 3.0, 33, petit_texte, 21, Color(ENCRE, .72), 700, lp + 4)
	var fleche := C.icon("arrow", 26, Charte.IVOIRE_2)
	fiche.add_child(fleche)
	D.place(fleche, Rect2(l - 32 - 26, y + h / 2.0 - 13, 26, 26))

static func _visage(app: Control, fiche: Control, zone: Rect2, entree: Dictionary, id: String) -> void:
	var p: Dictionary = entree.p
	var motif := str(entree.motif)
	var anneau := ORANGE if entree.fin and motif.is_empty() else Color.TRANSPARENT
	var cadre: Control = load("res://ui/immersive08/planificateur_terrain.gd").visage(fiche, zone, p, anneau, false, id)
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not motif.is_empty() and cadre.get_child_count() > 0:
		var shader := Shader.new()
		shader.code = GRIS
		var matiere := ShaderMaterial.new()
		matiere.shader = shader
		(cadre.get_child(0) as CanvasItem).material = matiere
	var raison: String = {"blesse": "blessé", "suspendu": "suspendu", "selection": "en sélection"}.get(motif, "")
	var aide := str(p.get("name", ""))
	if not raison.is_empty(): aide += " · " + raison
	if entree.fin: aide += " · fin de contrat"
	var bouton := _bouton(fiche, zone, id + "Ouvrir", aide, 999)
	bouton.set_meta("player_id", str(p.get("id", "")))
	bouton.pressed.connect(func():
		fermer(app)
		app.selected_player = str(p.get("id", ""))
		app.navigation_controller.open_entity({"kind": "player", "id": str(p.get("id", ""))}))
	var signe := ""
	var couleur := ORANGE
	if motif == "blesse": signe = "cross"; couleur = ROUGE
	elif motif == "suspendu": signe = "warning"; couleur = ROUGE
	elif motif == "selection": signe = "flag"; couleur = Color("4da3ff")
	elif entree.fin: signe = "hourglass"
	if signe.is_empty(): return
	var cote := maxf(zone.size.x * .46, 18.0) # sous 18 px le sablier se lit comme une croix
	var rond := D.rect(fiche, Rect2(zone.end.x - cote * .72, zone.end.y - cote * .72, cote, cote), couleur, 999, Charte.PANNEAU_3)
	rond.name = id + "Signe"
	rond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rond.set_meta("signe", signe)
	var image := C.icon(signe, int(cote * .8), ENCRE)
	rond.add_child(image)
	D.place(image, Rect2(cote * .1, cote * .1, cote * .8, cote * .8))

## Place qui manque : rond rouge en pointillé « + », clic = recherche de ce poste au recrutement.
static func _place_libre(page: Control, fiche: Control, zone: Rect2, ligne: Dictionary, id: String) -> void:
	var app: Control = page.app
	var bouton := _bouton(fiche, zone, id, "Recruter · " + str(ligne.nom), 999, Color(ROUGE, .08))
	bouton.draw.connect(func():
		var centre := bouton.size / 2.0
		var rayon := bouton.size.x / 2.0 - 1.5
		var epais := maxf(1.5, 2.6 * C.density)
		for k in 14:
			bouton.draw_arc(centre, rayon, TAU * k / 14.0, TAU * (k + .6) / 14.0, 6, ROUGE, epais, true)
		var bras := bouton.size.x * .2
		bouton.draw_line(centre - Vector2(bras, 0), centre + Vector2(bras, 0), ROUGE, epais * 1.2, true)
		bouton.draw_line(centre - Vector2(0, bras), centre + Vector2(0, bras), ROUGE, epais * 1.2, true))
	bouton.pressed.connect(func():
		fermer(app)
		var plan: Script = load("res://ui/immersive08/planificateur.gd")
		for i in plan.POSTES.size():
			if plan.POSTES[i].n == ligne.numeros:
				load("res://ui/immersive08/recherche_ciblee.gd").demander_plan(app, i, {"saison": int(app.model.get("meta", {}).get("season", 1)), "decalage": 0, "couverture": int(ligne.aptes), "cible": int(ligne.minimum)})
				return)

static func _pied(page: Control, fiche: Control, m: Dictionary, joueurs: Array, saison: int, y: float) -> void:
	var app: Control = page.app
	var l: float = m.l
	D.line(fiche, Vector2(32, y + 4), Vector2(l - 32, y + 4), Color(Charte.IVOIRE, .10))
	var base: float = y + float(m.pied) / 2.0 + 8.0
	var x := 32.0
	for entree: Array in [["Couvert", VERT], ["À anticiper", ORANGE], ["Manque", ROUGE]]:
		var pastille := R.pastille(fiche, x, base, "● " + str(entree[0]).to_upper(), entree[1], "", "", 20)
		x += pastille.size.x / C.density + 10.0
	var fins := 0
	var blesses := 0
	var indispos := 0
	for p: Variant in joueurs:
		if not p is Dictionary: continue
		if p.get("contractEnd") != null and int(p.contractEnd) <= saison: fins += 1
		var motif := U.indisponibilite(p)
		if not motif.is_empty(): indispos += 1
		if motif == "blesse": blesses += 1
	var droite := l - 32.0
	if indispos > 0:
		var mot := "BLESSÉ" if blesses == indispos else "INDISPONIBLE"
		droite = _total(page, fiche, droite, base, "%d %s%s" % [indispos, mot, "S" if indispos > 1 else ""], ROUGE, "cross", "EquilibreIndisponibles", "indisponibles", app)
	if fins > 0:
		_total(page, fiche, droite, base, "%d FIN%s" % [fins, "S" if fins > 1 else ""], Charte.IVOIRE_2, "hourglass", "EquilibreFins", "fin", app)

static func _total(page: Control, fiche: Control, droite: float, base: float, texte: String, couleur: Color, icone: String, id: String, puce: String, app: Control) -> float:
	var largeur := 12.0 + 22.0 + 7.0 + R.largeur(texte, 20) + 2.0 + 12.0
	var pastille := R.pastille(fiche, droite - largeur, base, texte, couleur, icone, id, 20)
	R.cliquable(pastille, func():
		fermer(app)
		page._appliquer_puce(puce), id + "Ouvrir", "Filtrer la liste")
	return droite - largeur - 10.0

static func _filtrer(page: Control, groupe: String) -> void:
	var app: Control = page.app
	fermer(app)
	var state: Dictionary = page.state
	state.immersive_tab = 0
	state.family = "Tous"
	state.contract = "Tous"
	state.available = "Tous"
	state.position = "Tous"
	state.search = ""
	app.roster_filter = "Tous"
	state.poste_groupe = groupe
	if int(state.get("etoiles_poste", 0)) > 0:
		state.etoiles_poste = 0
		if str(state.sort) == "Note au poste":
			state.sort = "Poste"; state.descending = false; app.roster_sort = "Poste"
	state.scroll = 0
	state.focus = "RosterPosition"
	app._render(false)

static func _bouton(parent: Control, zone: Rect2, id: String, aide: String, rayon: int, repos: Color = Color.TRANSPARENT) -> Button:
	var bouton := Button.new()
	bouton.name = id
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.tooltip_text = aide
	bouton.accessibility_name = aide
	for etat: String in ["normal", "hover", "pressed", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = repos if etat == "normal" else Color(Charte.IVOIRE, {"hover": .08, "pressed": .14, "focus": 0.0}[etat])
		s.set_corner_radius_all(maxi(3, C.px(rayon)))
		if etat == "focus":
			s.border_color = Charte.IVOIRE
			s.set_border_width_all(1)
		bouton.add_theme_stylebox_override(etat, s)
	parent.add_child(bouton)
	D.place(bouton, zone)
	return bouton
