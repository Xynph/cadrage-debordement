extends "res://ui/immersive08/academy_passerelles.gd"
## Écran Formation, onglet Encadrement (refonte du 01/01/2027) : à gauche les éducateurs en cartes puis les jeunes avec
## leur mentor ; à droite les trois niveaux du centre et l'action de la page (gérer le centre, ou activer les parcours
## dans une carrière où ils ne le sont pas encore).
const Visuel = preload("res://ui/immersive08/centre_visuel.gd")
const Cellule = preload("res://ui/immersive08/cellule_medicale.gd")
const Services = preload("res://ui/immersive08/staff_services.gd")
const Semaine = preload("res://ui/immersive08/travail_semaine.gd")
const BanqueImages = preload("res://ui/banque_images.gd")
const Parcours = preload("res://ui/academy_pathways_view.gd")

# --- Encadrement -------------------------------------------------------------------------------------------------------

const ENC_COLONNE := 1092.0
const ENC_DROITE := 1132.0
const ENC_HAUTEUR := 980.0

func _staff_page() -> void:
	var panel := D.rect(self, Rect2(0, 216, WIDTH, ENC_HAUTEUR), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	panel.name = "AcademyStaffPane"
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	var actif: bool = pathway.get("active", false)
	var y := _educateurs(panel)
	_proteges(panel, y + 12.0, actif)
	_niveaux(panel, actif)
	_action_centre(panel, actif)

func _carte_enc(panel: Control, zone: Rect2, id: String, nom: String, action: Callable) -> Button:
	var carte := Button.new()
	carte.name = id
	carte.flat = false
	carte.focus_mode = Control.FOCUS_ALL
	carte.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	carte.accessibility_name = nom
	carte.add_theme_stylebox_override("normal", C.box(Charte.PANNEAU_2, Color.TRANSPARENT, Charte.RAYON_CARTE, 0))
	for etat in ["hover", "pressed", "hover_pressed"]: carte.add_theme_stylebox_override(etat, C.box(Charte.PANNEAU_3, Color.TRANSPARENT, Charte.RAYON_CARTE, 0))
	var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_CARTE, 0)
	focus.set_border_width_all(2)
	carte.add_theme_stylebox_override("focus", focus)
	if action.is_valid(): carte.pressed.connect(action)
	panel.add_child(carte)
	D.place(carte, zone)
	return carte

## Les éducateurs du club, visage et niveau ; rend le bas de la dernière carte.
func _educateurs(panel: Panel) -> float:
	Kit.titre(panel, 24, 48, "Les éducateurs" if staff.size() > 1 else "L’éducateur", 30, 900)
	var n := clampi(staff.size(), 1, 3)
	var h: float = [212.0, 148.0, 112.0][n - 1]
	var y := 68.0
	for i in n:
		var zone := Rect2(24, y, ENC_COLONNE, h)
		var cote := h - 32.0
		var x := cote + 48.0
		var grand := 42 if n == 1 else 34
		if i >= staff.size():
			var vide := _carte_enc(panel, zone, "AcademyStaffRow0", "Éducateur à trouver · candidats", func(): Services._tableau(app, 1))
			D.rect(vide, Rect2(20, 16, cote, cote), Charte.PANNEAU_3, 999, Charte.IVOIRE_3)
			D.text(vide, x, h / 2.0 + 4, "Éducateur à trouver", grand, Charte.IVOIRE, 700, 700)
			D.text(vide, x, h / 2.0 + 44, "Voir les candidats", 24, Charte.IVOIRE_2, 500, 700, HORIZONTAL_ALIGNMENT_LEFT, true)
		else:
			var p: Dictionary = staff[i]
			var role := Semaine._casse(str(p.get("roleLabel", p.get("role", "Formation"))))
			role = role.left(1).to_upper() + role.substr(1)
			var carte := _carte_enc(panel, zone, "AcademyStaffRow%d" % i, "%s · %s" % [str(p.get("name", "")), role], Callable())
			Services._lier(app, carte, p)
			Cellule.visage_staff(carte, Rect2(20, 16, cote, cote), p)
			D.text(carte, x, h / 2.0 + 2, Kit.casse(str(p.get("name", ""))), grand, Charte.IVOIRE, 700, ENC_COLONNE - x - 150)
			var fin: Variant = p.get("contractEnd")
			D.text(carte, x, h / 2.0 + 40, role + (" · jusqu’en juin %s" % G.contract_year(fin) if fin != null else ""), 24, Charte.IVOIRE_2, 500, ENC_COLONNE - x - 150, HORIZONTAL_ALIGNMENT_LEFT, true)
			var pastille := 84.0 if n == 1 else 64.0
			Services._lettre(carte, ENC_COLONNE - 36 - pastille, h / 2.0, p, pastille, "AcademyStaffLevel%d" % i)
		y += h + 12.0
	return y

## Les jeunes déjà accompagnés d'abord, puis les plus prometteurs (le Potentiel montré, jamais la valeur cachée).
func _proteges(panel: Panel, y: float, actif: bool) -> void:
	var jeunes: Array = pathway.get("players", []).duplicate()
	var avec := jeunes.filter(func(p: Dictionary): return p.get("mentor") != null).size()
	var rangs := {}
	for p: Dictionary in jeunes: rangs[str(p.id)] = Notation.rang_tri(p, "potential", true, app.model)
	jeunes.sort_custom(func(a: Dictionary, b: Dictionary):
		var ma := a.get("mentor") != null
		var mb := b.get("mentor") != null
		if ma != mb: return ma
		if rangs[str(a.id)] != rangs[str(b.id)]: return rangs[str(a.id)] > rangs[str(b.id)]
		return str(a.id) < str(b.id))
	Kit.titre(panel, 24, y + 36, "Jeunes et mentors" if actif else "Les plus prometteurs", 30, 700)
	if actif: D.text(panel, 24 + ENC_COLONNE, y + 36, "%d avec un mentor" % avec, 22, Charte.IVOIRE_2, 600, 360, HORIZONTAL_ALIGNMENT_RIGHT)
	y += 56.0
	var pas := 104.0
	var n := mini(jeunes.size(), floori((ENC_HAUTEUR - 16.0 - y) / pas))
	if n > 0: pas = (ENC_HAUTEUR - 12.0 - y) / n if n >= 4 else pas
	for i in n:
		var p: Dictionary = jeunes[i]
		var id := str(p.id)
		var h := pas - 12.0
		var action := (func(): _ouvrir_parcours(id)) if actif else func(): app.navigation_controller.open_entity({"kind": "academy", "id": id})
		var ligne := _carte_enc(panel, Rect2(24, y, ENC_COLONNE, h), "AcademyProtege%d" % i, str(p.get("name", "")), action)
		var cote := h - 16.0
		Cellule.visage(ligne, Rect2(16, 8, cote, cote), p, Charte.ROLE_ESPOIR)
		var x := cote + 40.0
		var place := 400.0 if actif else 760.0
		D.text(ligne, x, h / 2.0, Kit.casse(str(p.get("name", ""))), 28, Charte.IVOIRE, 700, place)
		D.text(ligne, x, h / 2.0 + 30, "%d ans · %s" % [int(p.get("age", 0)), str(p.get("pos", "")).to_lower()], 21, Charte.IVOIRE_2, 500, place, HORIZONTAL_ALIGNMENT_LEFT, true)
		var l: Dictionary = Notation.lettre_champ(p, "potential", true)
		var xl := 560.0 if actif else ENC_COLONNE - 76.0
		if int(l.get("bas", -1)) >= 0: Notation.pastille(ligne, xl, h / 2.0, int(l.bas), 48, "AcademyProtegePotentiel%d" % i)
		if actif: _mentor(ligne, p, h, cote)
		y += pas

func _mentor(ligne: Control, p: Dictionary, h: float, cote: float) -> void:
	var x := 650.0
	var senior: Dictionary = {}
	for s: Dictionary in app.model.get("squad", []):
		if p.get("mentor") != null and str(s.id) == str(p.mentor): senior = s
	if senior.is_empty():
		D.rect(ligne, Rect2(x, 8, cote, cote), Color.TRANSPARENT, 999, Charte.IVOIRE_3)
		var image := C.icon("people", 32, Charte.IVOIRE_3)
		ligne.add_child(image)
		D.place(image, Rect2(x + cote / 2.0 - 16, h / 2.0 - 16, 32, 32))
		D.text(ligne, x + cote + 20, h / 2.0 + 9, "Choisir un mentor →", 24, Charte.IVOIRE, 600, 320)
		return
	Cellule.visage(ligne, Rect2(x, 8, cote, cote), senior, Charte.VERT_CLAIR)
	D.text(ligne, x + cote + 20, h / 2.0, Kit.casse(str(senior.get("name", ""))), 26, Charte.IVOIRE, 700, 320)
	D.text(ligne, x + cote + 20, h / 2.0 + 30, "son mentor", 21, Charte.IVOIRE_2, 500, 320, HORIZONTAL_ALIGNMENT_LEFT, true)

## Centre, onglet Parcours, fenêtre de ce jeune : c'est là que se choisit son mentor.
func _ouvrir_parcours(id: String) -> void:
	if not app.management_ui.get("immersive_centre") is Dictionary: app.management_ui.immersive_centre = {"scroll": {}}
	var centre: Dictionary = app.management_ui.immersive_centre
	centre.club = app.model.get("club", {}).get("id")
	centre.tab = "Parcours"
	centre.fenetre = {"kind": "joueur", "id": id}
	app._navigate("Centre")

func _niveaux(panel: Panel, actif: bool) -> void:
	Kit.titre(panel, ENC_DROITE, 48, "Le centre de formation", 30, 900)
	var tuiles := [["Niveau des éducateurs", "coaches", "Staff", "AcademyTileCoaches", "people"], ["Niveau des installations", "facilities", "Club", "AcademyTileFacilities", "home"], ["Cohésion du centre", "cohesion", "Centre", "AcademyTileCohesion", "heart"]]
	var large := WIDTH - 24.0 - ENC_DROITE
	var h := 148.0
	for i in tuiles.size():
		var t: Array = tuiles[i]
		var valeur: Variant = pathway.get(t[1]) if actif else null
		var connu := valeur is int or valeur is float
		var sur := 100 if i == 2 else 3
		var destination := str(t[2])
		var tuile := _carte_enc(panel, Rect2(ENC_DROITE, 68 + i * (h + 12.0), large, h), str(t[3]), "%s : %s" % [str(t[0]), "%s sur %d" % [G.n(valeur), sur] if connu else "à activer"], func(): app._navigate(destination))
		var teinte: Color = Charte.MORAL if i == 2 else Charte.CONDITION
		if not connu: teinte = Charte.IVOIRE_3
		var disque := D.rect(tuile, Rect2(28, (h - 84) / 2.0, 84, 84), Color(teinte, .18), 999)
		var image := C.icon(str(t[4]), 44, teinte)
		disque.add_child(image)
		D.place(image, Rect2(20, 20, 44, 44))
		D.text(tuile, 140, 60, str(t[0]), 30, Charte.IVOIRE, 700, 500)
		if i == 2: D.bar(tuile, Rect2(140, 88, large - 140 - 220, 16), float(valeur) if connu else 0.0, teinte)
		else: Visuel.crans(tuile, 140, 88, int(valeur) if connu else 0, 3, teinte, (large - 140 - 220 - 10) / 3.0, 16)
		if connu:
			var largeur_total := 62.0 if sur == 100 else 34.0
			var total := D.text(tuile, large - 32, h / 2.0 + 20, "/ %d" % sur, 28, Charte.IVOIRE_2, 600, 74, HORIZONTAL_ALIGNMENT_RIGHT)
			total.name = "Total"
			var gros := D.text(tuile, large - 40 - largeur_total, h / 2.0 + 20, G.n(valeur), 64, Charte.IVOIRE, 800, 120, HORIZONTAL_ALIGNMENT_RIGHT)
			gros.add_theme_font_override("font", Charte.TITRE_EXTRA_ITALIQUE)
		else:
			var cadenas := C.icon("lock", 40, Charte.IVOIRE_3)
			tuile.add_child(cadenas)
			D.place(cadenas, Rect2(large - 84, h / 2.0 - 20, 40, 40))

## La photo du centre et l'unique bouton doré de la page.
func _action_centre(panel: Panel, actif: bool) -> void:
	var haut := 68.0 + 3 * 160.0
	var large := WIDTH - 24.0 - ENC_DROITE
	var zone := D.rect(panel, Rect2(ENC_DROITE, haut, large, ENC_HAUTEUR - 24.0 - haut), Charte.PANNEAU_2, Charte.RAYON_CARTE)
	zone.name = "AcademyCentreCard"
	zone.clip_contents = true
	zone.mouse_filter = Control.MOUSE_FILTER_PASS
	var h := ENC_HAUTEUR - 24.0 - haut
	var photo := D.photo(zone, "fond-jeunes" if BanqueImages.existe("fond-jeunes") else "academy-training", Rect2(large * .3, 0, large * .7, h), .4)
	D.fade_photo_edges(photo)
	photo.modulate = Color(1, 1, 1, .7)
	var jeunes: int = pathway.get("players", []).size()
	var gerer: Button
	if actif or not pathway.get("available", false):
		Kit.titre_page(zone, 32, 110, "%d jeunes à faire grandir" % jeunes, 44, large - 64)
		gerer = Button.new()
		gerer.name = "AcademyManageCentre"
		gerer.text = "Gérer le centre"
		gerer.pressed.connect(func(): app._navigate("Centre"))
		zone.add_child(gerer)
		C.style_bouton_ivoire_plein(gerer, 26)
	else:
		Kit.titre_page(zone, 32, 110, "Détection, mentorat, matchs juniors", 44, large - 64)
		gerer = Parcours._action(zone, app, pathway, "Activer les parcours", "academy_activate", {}, 0)
		gerer.autowrap_mode = TextServer.AUTOWRAP_OFF
		if not gerer.disabled: C.style_bouton_ivoire_plein(gerer, 26)
		Kit.lien(zone, Rect2(440, 163, 0, 40), "Gérer le centre →", func(): app._navigate("Centre"), "AcademyManageCentre", 22)
	gerer.custom_minimum_size = Vector2.ZERO
	gerer.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	D.place(gerer, Rect2(32, 150, 380, 66))
	var suivi := Kit.bouton_ivoire(zone, Rect2(32, 240, 380, 56), "Suivi des jeunes", func(): Pages.ouvrir(app, "suivi"), "AcademyFollowUp")
	var equipe := Kit.bouton_ivoire(zone, Rect2(436, 240, 380, 56), "Ouvrir le staff", func(): app._navigate("Staff"), "AcademyOpenStaff")
	for b: Button in [suivi, equipe]: b.tooltip_text = ""
