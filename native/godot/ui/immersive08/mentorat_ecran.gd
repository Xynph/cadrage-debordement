extends RefCounted
## Club › Staff › Mentorat des jeunes, maquette A « tableau des duos + atelier » (choix de Léo, 08/12/2026). À gauche les
## duos en cours, leur progression (courbe sans chiffres) et les duos terminés ; à droite l'atelier « Nouveau duo » :
## mentor, jeune, puis un clic sur la qualité lance le duo (aussi au cliqué-déposé : un mentor sur un jeune, ou l'un des
## deux vers l'atelier). Tout vient de `clubLife.staffMentoring` (staff-mentoring.cjs) et des fiches du modèle : rien n'est
## calculé ni inventé ici. Page fixe : seules les listes des mentors, des jeunes et des duos terminés défilent.
## Choix en cours : `management_ui.club_page` {staffId, playerId}. Exemple : `Mentorat.build(app, canvas)`.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Reperes = preload("res://ui/immersive08/reperes.gd")
const G = preload("res://ui/game_skin.gd")
const V = preload("res://ui/immersive08/centre_visuel.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Staff = preload("res://ui/staff_view.gd")
const CarteSurvol = preload("res://ui/carte_joueur_survol.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")

const LARGEUR := 2248.0
const HAUTEUR := 1112.0
const TOP := 132.0
const HAUT_PANNEAUX := 104.0
const GAUCHE := 1424.0
const DROITE_X := 1442.0
const DROITE := 806.0
const SEANCES := 8
const MOTIFS := {"libere": "libéré", "remplace": "autre jeune", "qualite": "autre qualité", "jeune": "jeune parti", "age": "25 ans", "mentor": "mentor parti", "club": "autre club"}

## Courbe sans chiffres : hauteurs relatives au départ (trait pointillé), point sur la dernière semaine.
class Courbe extends Control:
	var points: Array = []
	var couleur := Color.WHITE
	func _draw() -> void:
		var milieu := size.y * .5
		var x := 0.0
		while x < size.x:
			draw_line(Vector2(x, milieu), Vector2(minf(x + 6, size.x), milieu), Color(Charte.IVOIRE, .12), 1.0)
			x += 12.0
		if points.size() < 2: return
		var ligne := PackedVector2Array()
		for i in points.size():
			ligne.append(Vector2(4 + (size.x - 8) * i / (points.size() - 1.0), 4 + (size.y - 8) * (1.0 - clampf(float(points[i]), 0, 1))))
		draw_polyline(ligne, couleur, maxf(2.0, size.y / 30.0), true)
		draw_circle(ligne[ligne.size() - 1],maxf(3.0, size.y / 22.0), couleur)

static func build(app: Control, canvas: Control) -> void:
	var racine := Control.new()
	racine.name = "ClubSubpage_mentorat"
	racine.mouse_filter = Control.MOUSE_FILTER_PASS
	canvas.add_child(racine)
	D.place(racine, Rect2(0, TOP, LARGEUR, HAUTEUR))
	_dessiner(app, racine)

static func _etat(app: Control) -> Dictionary:
	var valeur: Variant = app.management_ui.get("club_page")
	if valeur is Dictionary: return valeur
	return {}

static func donnees(app: Control) -> Dictionary:
	return app.model.get("clubLife", {}).get("staffMentoring", {})

# --- Lecture ---------------------------------------------------------------------------------------------------------

## Fiche du jeune dans le modèle et genre de sa page : « player » (effectif pro) ou « academy » (Espoir).
static func _jeune(app: Control, id: String, nom: String = "") -> Dictionary:
	for p: Variant in app.model.get("squad", []):
		if p is Dictionary and str(p.get("id", "")) == id: return {"joueur": p, "genre": "player", "source": "squad"}
	for p: Variant in app.model.get("decisions", {}).get("development", {}).get("academy", []):
		if p is Dictionary and str(p.get("id", "")) == id: return {"joueur": p, "genre": "academy", "source": "academy"}
	return {"joueur": {"id": id, "name": nom}, "genre": "", "source": ""}

static func _membre(app: Control, id: String, nom: String = "") -> Dictionary:
	var personne: Dictionary = Staff.person_by_id(app.model, id)
	var visage: Dictionary = personne.duplicate() if not personne.is_empty() else {"id": id, "name": nom}
	visage.portraitRole = "staff"
	return visage

## Nom de famille seul (première partie d'un nom composé).
static func _famille(nom: String) -> String:
	var mots := Kit.casse(nom, true).split(" ", false)
	return mots[1].split("-")[0] if mots.size() > 1 else Kit.casse(nom)

## « Entraîneur de la défense » → « Défense » : la colonne dit déjà qu'il s'agit d'un mentor.
static func _fonction(membre: Dictionary) -> String:
	var role := str(membre.get("roleLabel", membre.get("role", "")))
	for debut: String in ["Entraîneur de la ", "Entraîneur de l’", "Entraîneur des ", "Entraîneur du "]:
		if role.begins_with(debut):
			var reste := role.substr(debut.length())
			return reste.substr(0, 1).to_upper() + reste.substr(1)
	return role

static func _role(membre: Dictionary, ancien: bool) -> String:
	return _fonction(membre) + (" · ancien joueur" if ancien else "")

## Fonction qui tient dans `largeur` au plus petit corps : sinon le métier en un mot.
static func _role_court(membre: Dictionary, largeur: float) -> String:
	var fonction := _fonction(membre)
	if _mesure(fonction, 1, 500) <= largeur: return fonction
	return str({"formation": "Formation", "assistant": "Coordinateur"}.get(str(membre.get("role", "")), "Entraîneur"))

static func _poste(pos: String) -> String:
	return pos.replace("Troisième ligne", "3e ligne").replace("Deuxième ligne", "2e ligne").replace("Première ligne", "1re ligne")

static func _entree(liste: Array, cle: String, valeur: String) -> Dictionary:
	for e: Variant in liste:
		if e is Dictionary and str(e.get(cle, "")) == valeur: return e
	return {}

static func _libelle_qualite(jeune: Dictionary, cle: String) -> String:
	for q: Dictionary in jeune.get("focusOptions", []):
		if str(q.key) == cle: return str(q.label)
	return cle

## Raison courte d'un lien qui ne travaille pas (la phrase du moteur reste en info-bulle).
static func _sommeil(a: Dictionary) -> String:
	var raison := str(a.get("reason", ""))
	if raison.begins_with("Mentor parti"): return "Mentor parti"
	if raison.begins_with("Jeune sorti"): return "Jeune parti"
	if raison.begins_with("Âge"): return "Hors âge"
	if raison.begins_with("Qualité"): return "Qualité changée"
	if raison.begins_with("Plan"): return "Plan prioritaire"
	if a.get("blesse", false): return "Blessé"
	return "" if a.get("active", false) else "En sommeil"

# --- Pièces ----------------------------------------------------------------------------------------------------------

## Texte d'une ligne : la taille descend jusqu'au plancher, puis le texte de secours ; jamais de points de suspension voulus.
static func ecrire(parent: Control, x: float, base: float, valeur: Variant, taille: int = 22, couleur: Color = Charte.IVOIRE, largeur: float = 0.0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, graisse: int = 600, secours: String = "") -> Label:
	var label := C.label(valeur, taille, couleur, true, graisse)
	var police: Font = C.font(graisse)
	var corps := C.font_px(taille)
	var place := largeur * C.density
	var mesure := func(t: String) -> float: return police.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x
	if largeur > 0:
		while corps > C.plancher and mesure.call(label.text) > place: corps -= 1
		if mesure.call(label.text) > place and not secours.is_empty(): label.text = secours
	label.add_theme_font_size_override("font_size", corps)
	label.horizontal_alignment = align
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	parent.add_child(label)
	var l: float = place if largeur > 0 else mesure.call(label.text) + 1.0
	var gauche := x * C.density
	if align == HORIZONTAL_ALIGNMENT_RIGHT: gauche -= l
	elif align == HORIZONTAL_ALIGNMENT_CENTER: gauche -= l / 2.0
	label.position = Vector2(gauche, base * C.density - police.get_ascent(corps))
	label.size = Vector2(l, police.get_height(corps))
	return label

static func _mesure(valeur: String, taille: int, graisse: int = 600) -> float:
	return C.font(graisse).get_string_size(valeur, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(taille)).x / C.density

## Nom entier, sinon « M. Nom », sinon la première partie d'un nom composé : jamais coupé.
static func _nom(parent: Control, x: float, base: float, nom: String, largeur: float, taille: int = 25, couleur: Color = Charte.IVOIRE) -> Label:
	var court := Kit.casse(nom, true)
	if _mesure(court, 1, 700) > largeur:
		var mots := court.split(" ", false)
		if mots.size() > 1: court = mots[1].split("-")[0]
	return ecrire(parent, x, base, Kit.casse(nom), taille, couleur, largeur, HORIZONTAL_ALIGNMENT_LEFT, 700, court)

## Pastille de couleur franche ; rend sa largeur. `droite` : x est son bord droit.
static func pastille(parent: Control, x: float, y: float, valeur: String, couleur: Color, id: String = "", droite: bool = false, h: float = 34.0) -> float:
	var l := _mesure(valeur.to_upper(), 20, 700) + 24.0
	var fond := D.rect(parent, Rect2(x - l if droite else x, y, l, h), Color(couleur, .17), 8)
	if not id.is_empty(): fond.name = id
	ecrire(fond, l / 2.0, h / 2.0 + 8, valeur.to_upper(), 20, couleur, l - 8, HORIZONTAL_ALIGNMENT_CENTER, 700)
	return l

static func _styles(b: Button, fond: Color, survol: Color, bord: Color = Color.TRANSPARENT, rayon: int = 10) -> void:
	for etat: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var style := C.box(survol if etat in ["hover", "pressed", "hover_pressed"] else fond, bord, rayon, 0)
		C.Charte.sans_ombre(style)
		b.add_theme_stylebox_override(etat, style)
	var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, rayon, 0)
	focus.set_border_width_all(2)
	C.Charte.sans_ombre(focus)
	b.add_theme_stylebox_override("focus", focus)

static func _bouton(parent: Control, zone: Rect2, id: String, action: Callable, fond: Color = Color.TRANSPARENT, survol: Color = Charte.PANNEAU_2, bord: Color = Color.TRANSPARENT, rayon: int = 10) -> Button:
	var b := Button.new()
	b.name = id
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_styles(b, fond, survol, bord, rayon)
	parent.add_child(b)
	D.place(b, zone)
	Kit.focus_clavier(b)
	if action.is_valid(): b.pressed.connect(action)
	return b

## Pilule d'action avec son libellé entier.
static func _pilule(parent: Control, zone: Rect2, valeur: String, couleur: Color, id: String, action: Callable, plein: bool = false) -> Button:
	var b := _bouton(parent, zone, id, action, couleur if plein else Color.TRANSPARENT, couleur.lightened(.12) if plein else Color(couleur, .16), Color(couleur, .6), 99)
	ecrire(b, zone.size.x / 2.0, zone.size.y / 2.0 + 8, valeur, 22, Charte.PANNEAU if plein else couleur, zone.size.x - 8, HORIZONTAL_ALIGNMENT_CENTER, 700)
	b.accessibility_name = valeur
	return b

static func _couper(b: Button, actif: bool) -> void:
	b.disabled = not actif
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if actif else Control.CURSOR_ARROW
	if not actif: b.modulate.a = .45

## Portrait rond ; l'anneau est posé AU-DESSUS de l'image (le visage ne le recouvre pas).
static func _visage(parent: Control, x: float, y: float, cote: float, personne: Dictionary, bord: Color = Color.TRANSPARENT) -> void:
	V.portrait(parent, Rect2(x, y, cote, cote), personne, Color.TRANSPARENT, true)
	if bord == Color.TRANSPARENT: return
	var anneau := D.rect(parent, Rect2(x - 1, y - 1, cote + 2, cote + 2), Color.TRANSPARENT, 999, bord)
	var style := anneau.get_theme_stylebox("panel") as StyleBoxFlat
	style.set_border_width_all(maxi(2, C.px(3)))
	C.Charte.sans_ombre(style)

static func _crans(parent: Control, x: float, y: float, pleins: int, couleur: Color, largeur: float = 13.0) -> void:
	for i in SEANCES:
		D.rect(parent, Rect2(x + i * (largeur + 4.0), y, largeur, 13), couleur if i < pleins else Color(Charte.IVOIRE, .1), 3)

static func _lettre_staff(membre: Dictionary) -> int:
	var Fiche: Script = load("res://ui/conversation_fiche.gd")
	return int(Fiche.lettre_staff(membre.get("level", membre.get("rating"))).bas)

static func _lettre_potentiel(app: Control, trouve: Dictionary) -> int:
	if str(trouve.genre).is_empty(): return -1
	return int(Notation.lettre_champ(trouve.joueur, "potential", true, app.model).bas)

static func _titre(parent: Control, y: float, valeur: String, icone: String, couleur: Color = Charte.OR) -> void:
	var image := C.icon(icone, 28, couleur)
	parent.add_child(image)
	D.place(image, Rect2(24, y + 2, 28, 28))
	ecrire(parent, 58, y + 27, valeur.to_upper(), 30, Charte.IVOIRE, 520, HORIZONTAL_ALIGNMENT_LEFT, 800)

static func _vide(parent: Control, zone: Rect2, valeur: String, icone: String, id: String) -> void:
	var bloc := Control.new()
	bloc.name = id
	bloc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bloc)
	D.place(bloc, zone)
	var image := C.icon(icone, 34, Charte.IVOIRE_3)
	bloc.add_child(image)
	D.place(image, Rect2(zone.size.x / 2.0 - 17, zone.size.y / 2.0 - 40, 34, 34))
	ecrire(bloc, zone.size.x / 2.0, zone.size.y / 2.0 + 26, valeur, 22, Charte.IVOIRE_3, zone.size.x - 20, HORIZONTAL_ALIGNMENT_CENTER)

static func _liste(app: Control, parent: Control, zone: Rect2, id: String, cle: String) -> VBoxContainer:
	var defile := ScrollContainer.new()
	defile.name = id
	defile.follow_focus = true
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(defile)
	D.place(defile, zone)
	var lignes := VBoxContainer.new()
	lignes.add_theme_constant_override("separation", C.px(2))
	lignes.custom_minimum_size.x = C.px(zone.size.x - 14)
	defile.add_child(lignes)
	var etat := _etat(app)
	defile.get_v_scroll_bar().value_changed.connect(func(v: float): etat[cle] = int(v))
	V.restaurer_defilement(defile, int(etat.get(cle, 0)))
	return lignes

static func _rangee(lignes: VBoxContainer, h: float) -> Control:
	var rangee := Control.new()
	rangee.custom_minimum_size = Vector2(0, C.px(h))
	rangee.mouse_filter = Control.MOUSE_FILTER_PASS
	lignes.add_child(rangee)
	return rangee

# --- Dessin ----------------------------------------------------------------------------------------------------------

static func _dessiner(app: Control, racine: Control) -> void:
	var data := donnees(app)
	_bandeau(app, racine, data)
	var gauche := D.rect(racine, Rect2(0, HAUT_PANNEAUX, GAUCHE, HAUTEUR - HAUT_PANNEAUX - 4), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	gauche.name = "MentoratSuivi"
	gauche.mouse_filter = Control.MOUSE_FILTER_PASS
	var droite := D.rect(racine, Rect2(DROITE_X, HAUT_PANNEAUX, DROITE, HAUTEUR - HAUT_PANNEAUX - 4), Charte.PANNEAU, Charte.RAYON_PANNEAU, Color(Charte.OR, .5))
	droite.name = "MentoratAtelier"
	droite.mouse_filter = Control.MOUSE_FILTER_PASS
	if not data.get("enabled", false):
		_activation(app, gauche, data)
	else:
		var duos: Array = data.get("assignments", [])
		# Trois lignes réservées ; au-delà (six au plus), des lignes plus serrées et aucun défilement.
		var h_ligne := 72.0 if duos.size() <= 3 else 60.0
		var bas := 92.0 + maxf(3 * 72.0, duos.size() * h_ligne)
		_duos(app, racine, gauche, data, h_ligne)
		_progression(app, gauche, data, bas + 8)
		_termines(app, gauche, data, bas + 8 + 238)
	_atelier(app, racine, droite, data)

static func _bandeau(app: Control, racine: Control, data: Dictionary) -> void:
	var retour := _pilule(racine, Rect2(0, 22, 122, 48), "← Staff", Charte.IVOIRE_2, "ClubRetour", func(): load("res://ui/immersive08/club_pages.gd").retour(app))
	retour.tooltip_text = ""
	var duos: Array = data.get("assignments", [])
	var occupes := {}
	var sommeil := int(data.get("dormantAutres", 0))
	var seances := 0
	for a: Dictionary in duos:
		occupes[str(a.staffId)] = true
		if not _sommeil(a).is_empty(): sommeil += 1
		seances += int(a.get("sessions", 0))
	var libres: int = data.get("mentors", []).filter(func(m: Dictionary): return not occupes.has(str(m.id))).size()
	var tuiles := [
		["MentoratNbDuos", "%d/%d" % [duos.size(), int(data.get("maxAssignments", 6))], "Duos", Charte.OR, "people"],
		["MentoratNbLibres", str(libres), "Mentors libres", Reperes.TURQUOISE, "person"],
		["MentoratNbJeunes", str(data.get("players", []).size()), "Jeunes 15-24 ans", Reperes.VERT, "school"],
		["MentoratNbSommeil", str(sommeil), "En sommeil", Reperes.ROUGE if sommeil > 0 else Charte.IVOIRE_2, "warning"],
		["MentoratNbSeances", "%d/%d" % [seances, duos.size() * SEANCES] if not duos.is_empty() else "0", "Séances observées", Reperes.VIOLET, "train"],
	]
	var x := 140.0
	for t: Array in tuiles:
		var l := maxf(_mesure(str(t[1]), 38, 800), _mesure(str(t[2]).to_upper(), 20, 700)) + 76.0
		var fond := D.rect(racine, Rect2(x, 4, l, 86), Charte.PANNEAU, 14)
		fond.name = str(t[0])
		fond.set_meta("valeur", str(t[1]))
		var image := C.icon(str(t[4]), 30, t[3])
		fond.add_child(image)
		D.place(image, Rect2(16, 28, 30, 30))
		ecrire(fond, 60, 44, str(t[1]), 38, t[3], l - 70, HORIZONTAL_ALIGNMENT_LEFT, 800)
		ecrire(fond, 60, 72, str(t[2]).to_upper(), 20, Charte.IVOIRE_2, l - 66, HORIZONTAL_ALIGNMENT_LEFT, 700)
		x += l + 12
	var regles := _pilule(racine, Rect2(x, 23, 48, 48), "i", Charte.IVOIRE_2, "MentoratRegles", func(): _regles(app, racine))
	regles.accessibility_name = "Règles du mentorat"
	x += 60
	if data.get("locked", false):
		pastille(racine, x, 30, "Saison terminée" if str(app.model.get("meta", {}).get("phase", "league")) == "ended" else "Verrouillé cette semaine", Reperes.ORANGE, "MentoratVerrou")
	var plans := Kit.lien(racine, Rect2(LARGEUR, 28, 0, 38), "Plans individuels →", func(): _ouvrir_suivi(app, ""), "MentoratPlans", 20, true)
	Kit.lien(racine, Rect2(plans.position.x / C.density - 24, 28, 0, 38), "Encadrement formation →", func(): _ouvrir_encadrement(app), "MentoratEncadrement", 20, true)

static func _ouvrir_suivi(app: Control, player_id: String) -> void:
	var args := {} if player_id.is_empty() else {"player_id": player_id}
	load("res://ui/immersive08/formation_pages.gd").ouvrir(app, "suivi", args)

static func _ouvrir_encadrement(app: Control) -> void:
	if not app.management_ui.get("immersive_academy") is Dictionary: app.management_ui.immersive_academy = {}
	app.management_ui.immersive_academy.club = app.model.get("club", {}).get("id")
	app.management_ui.immersive_academy.tab = 3
	app.management_ui.erase("formation_page")
	app._navigate("Formation")

static func _ouvrir_jeune(app: Control, id: String) -> void:
	var trouve := _jeune(app, id)
	if str(trouve.genre).is_empty() or app.get("navigation_controller") == null: return
	if trouve.genre == "player": app.selected_player = id
	# « retour » : la fiche revient au Mentorat par son lien et par Échap.
	app.navigation_controller.open_entity({"kind": trouve.genre, "id": id, "section": "", "retour": "mentorat"})

static func _ouvrir_mentor(app: Control, id: String) -> void:
	if app.get("navigation_controller") == null: return
	app.navigation_controller.open_entity({"kind": "staff", "id": id, "section": "", "retour": "mentorat"})

static func _activation(app: Control, panneau: Control, data: Dictionary) -> void:
	_titre(panneau, 16, "Duos en cours", "people")
	_vide(panneau, Rect2(0, 220, GAUCHE, 160), "Mentorat non activé", "people", "MentoratInactif")
	var activer := _pilule(panneau, Rect2(GAUCHE / 2.0 - 180, 410, 360, 60), "Activer le mentorat", Charte.OR, "StaffMentoringEnable", func():
		app._command("staff_mentoring_enable", {"confirmed": true, "context": data.get("context", {}).duplicate(true)}), true)
	_couper(activer, bool(data.get("canEnable", false)))

static func _duos(app: Control, racine: Control, panneau: Control, data: Dictionary, h: float) -> void:
	_titre(panneau, 14, "Duos en cours", "people")
	var duos: Array = data.get("assignments", [])
	for col: Array in [[16, "Mentor"], [360, "Jeune"], [662, "Pot."], [716, "Qualité"], [916, "Observées"], [1058, "Part ciblée"]]:
		ecrire(panneau, col[0], 78, str(col[1]).to_upper(), 20, Charte.IVOIRE_3, 190, HORIZONTAL_ALIGNMENT_LEFT, 700)
	D.line(panneau, Vector2(16, 88), Vector2(GAUCHE - 16, 88), Charte.FILET)
	if duos.is_empty():
		_vide(panneau, Rect2(0, 100, GAUCHE, 200), "Aucun duo", "people", "MentoratAucunDuo")
		return
	var actif: bool = not data.get("locked", true)
	var cote := minf(52.0, h - 10)
	for i in duos.size():
		var a: Dictionary = duos[i]
		var sid := str(a.staffId)
		var pid := str(a.playerId)
		var trouve := _jeune(app, pid, str(a.playerName))
		var membre := _membre(app, sid, str(a.staffName))
		var fiche_mentor := _entree(data.get("mentors", []), "id", sid)
		var fiche_jeune := _entree(data.get("players", []), "id", pid)
		var sommeil := _sommeil(a)
		var ligne := D.rect(panneau, Rect2(10, 92 + i * h, GAUCHE - 20, h - 2), Charte.PANNEAU_2 if not sommeil.is_empty() else Color.TRANSPARENT, 10)
		ligne.name = "MentoratDuo_%d" % i
		ligne.set_meta("staff_id", sid)
		ligne.set_meta("player_id", pid)
		ligne.mouse_filter = Control.MOUSE_FILTER_PASS
		var m := h / 2.0
		var mentor := _bouton(ligne, Rect2(2, 2, 272, h - 6), "MentoratDuoMentor_%d" % i, func(): _ouvrir_mentor(app, sid))
		_visage(mentor, 6, (h - 6 - cote) / 2.0, cote, membre, Charte.OR)
		_nom(mentor, 68, m - 7, str(a.staffName), 200)
		ecrire(mentor, 68, m + 19, _role(membre, fiche_mentor.get("converted", false)), 20, Charte.IVOIRE_2, 200, HORIZONTAL_ALIGNMENT_LEFT, 500, _role_court(membre, 200))
		_glissable(mentor, "mentor", sid, str(a.staffName))
		Notation.pastille(ligne, 278, m - 1, _lettre_staff(membre), 36, "MentoratDuoNiveau_%d" % i)
		ecrire(ligne, 330, m + 8, "→", 28, Charte.IVOIRE_3, 24, HORIZONTAL_ALIGNMENT_CENTER)
		var jeune := _bouton(ligne, Rect2(346, 2, 300, h - 6), "MentoratDuoJeune_%d" % i, func(): _ouvrir_jeune(app, pid))
		_visage(jeune, 4, (h - 6 - cote) / 2.0, cote, trouve.joueur, Reperes.TURQUOISE)
		var nom := _nom(jeune, 66, m - 7, str(a.playerName), 196)
		var infos := "%s · %d ans" % [_poste(str(fiche_jeune.get("pos", trouve.joueur.get("pos", "")))), int(fiche_jeune.get("age", trouve.joueur.get("age", 0)))] if not fiche_jeune.is_empty() or not str(trouve.genre).is_empty() else ""
		ecrire(jeune, 66, m + 19, infos, 20, Charte.IVOIRE_2, 226, HORIZONTAL_ALIGNMENT_LEFT, 500, _poste(str(fiche_jeune.get("pos", ""))))
		_glissable(jeune, "jeune", pid, str(a.playerName))
		if not str(trouve.genre).is_empty():
			CarteSurvol.icone(app, jeune, Rect2(minf(272, 70 + nom.get_theme_font("font").get_string_size(nom.text, 0, -1, nom.get_theme_font_size("font_size")).x / C.density), m - 28, 24, 24), pid, trouve.source)
		Notation.pastille(ligne, 656, m - 1, _lettre_potentiel(app, trouve), 36, "MentoratDuoPotentiel_%d" % i)
		var qualite := _bouton(ligne, Rect2(704, m - 22, 198, 42), "MentoratQualiteDuo_%d" % i, Callable(), Color.TRANSPARENT, Charte.PANNEAU_3, Color(Charte.IVOIRE, .25), 99)
		var libelle := str(a.get("focusLabel", _libelle_qualite(fiche_jeune, str(a.focus))))
		ecrire(qualite, 90, 29, libelle, 22, Charte.IVOIRE, 162, HORIZONTAL_ALIGNMENT_CENTER, 700)
		ecrire(qualite, 180, 27, "▾", 20, Charte.IVOIRE_2, 28, HORIZONTAL_ALIGNMENT_CENTER)
		qualite.accessibility_name = "Qualité travaillée : " + libelle
		_couper(qualite, actif and not fiche_jeune.is_empty() and not fiche_mentor.is_empty())
		qualite.pressed.connect(func(): _fenetre_qualite(app, racine, data, a, Vector2(704, HAUT_PANNEAUX + 92 + i * h + m + 24)))
		var n := int(a.get("sessions", 0))
		var teinte: Color = Reperes.VERT if n >= SEANCES else Charte.OR
		_crans(ligne, 916, m - 18, n, teinte, 11)
		ecrire(ligne, 916, m + 19, "%d/%d" % [n, SEANCES], 20, Charte.IVOIRE_2, 120)
		if sommeil.is_empty():
			var part := roundi(float(a.get("targetShare", 0)) * 100)
			pastille(ligne, 1050, m - 18, "%d %% ciblé" % part, Reperes.VERT if part >= 50 else Charte.OR, "MentoratPart_%d" % i)
		else:
			pastille(ligne, 1050, m - 18, sommeil, Reperes.ROUGE, "MentoratPart_%d" % i)
			var aide := Control.new()
			aide.mouse_filter = Control.MOUSE_FILTER_PASS
			aide.tooltip_text = str(a.get("reason", ""))
			ligne.add_child(aide)
			D.place(aide, Rect2(1050, m - 18, 176, 34))
		var fiche := _bouton(ligne, Rect2(1232, m - 21, 64, 42), "MentoratFiche_%d" % i, func(): _ouvrir_jeune(app, pid))
		ecrire(fiche, 32, 29, "Fiche", 22, Charte.OR, 60, HORIZONTAL_ALIGNMENT_CENTER, 700)
		fiche.accessibility_name = "Fiche de " + str(a.playerName)
		_couper(fiche, not str(trouve.genre).is_empty())
		var liberer := _pilule(ligne, Rect2(1298, m - 21, 104, 42), "✕ Libérer", Reperes.ROUGE, "StaffMentorRemove_%d" % i, func():
			app._command("staff_mentor_remove", {"confirmed": true, "context": data.context.duplicate(true), "staffId": sid}))
		_couper(liberer, actif)

static func _progression(app: Control, panneau: Control, data: Dictionary, y: float) -> void:
	D.line(panneau, Vector2(16, y), Vector2(GAUCHE - 16, y), Charte.FILET)
	_titre(panneau, y + 12, "Progression des duos", "rating")
	ecrire(panneau, GAUCHE - 24, y + 40, "8 dernières semaines", 20, Charte.IVOIRE_2, 300, HORIZONTAL_ALIGNMENT_RIGHT, 500)
	var duos: Array = data.get("assignments", [])
	if duos.is_empty():
		_vide(panneau, Rect2(0, y + 56, GAUCHE, 170), "Aucune courbe", "rating", "MentoratAucuneCourbe")
		return
	var n := maxi(3, duos.size())
	var l := (GAUCHE - 32 - 10 * (n - 1)) / n
	for i in duos.size():
		var a: Dictionary = duos[i]
		var carte := D.rect(panneau, Rect2(16 + i * (l + 10), y + 58, l, 166), Charte.PANNEAU_2, 12)
		carte.name = "MentoratCourbe_%d" % i
		var trouve := _jeune(app, str(a.playerId), str(a.playerName))
		var etroit := l < 300
		if not etroit: _visage(carte, 10, 10, 44, trouve.joueur)
		var x := 12.0 if etroit else 64.0
		_nom(carte, x, 30, str(a.playerName), l - x - 12, 22)
		ecrire(carte, x, 55, str(a.get("focusLabel", a.focus)), 20, Charte.IVOIRE_2, l - x - 48, HORIZONTAL_ALIGNMENT_LEFT, 500)
		var tendance: Variant = a.get("tendance")
		var points: Array = a.get("courbe", [])
		var couleur: Color = Charte.OR
		if tendance != null:
			couleur = Reperes.VERT if int(tendance) > 0 else (Reperes.ROUGE if int(tendance) < 0 else Charte.OR)
			pastille(carte, l - 10, 36, "▲" if int(tendance) > 0 else ("▼" if int(tendance) < 0 else "="), couleur, "MentoratTendance_%d" % i, true, 28)
		var courbe := Courbe.new()
		courbe.name = "Trace"
		courbe.points = points
		courbe.couleur = couleur
		courbe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		carte.add_child(courbe)
		D.place(courbe, Rect2(14, 70, l - 28, 84))
		if points.size() < 2: ecrire(carte, l / 2.0, 120, "En attente", 20, Charte.IVOIRE_3, l - 20, HORIZONTAL_ALIGNMENT_CENTER)

static func _termines(app: Control, panneau: Control, data: Dictionary, y: float) -> void:
	D.line(panneau, Vector2(16, y), Vector2(GAUCHE - 16, y), Charte.FILET)
	_titre(panneau, y + 12, "Duos terminés", "clock")
	ecrire(panneau, GAUCHE - 24, y + 40, "cette saison et la précédente", 20, Charte.IVOIRE_2, 360, HORIZONTAL_ALIGNMENT_RIGHT, 500)
	var finis: Array = data.get("termines", [])
	var haut := HAUTEUR - HAUT_PANNEAUX - 4 - (y + 54) - 8
	if finis.is_empty():
		_vide(panneau, Rect2(0, y + 54, GAUCHE, haut), "Aucun duo terminé", "clock", "MentoratAucunTermine")
		return
	var lignes := _liste(app, panneau, Rect2(10, y + 54, GAUCHE - 18, haut), "MentoratTermines", "defil_finis")
	for i in finis.size():
		var t: Dictionary = finis[i]
		var pid := str(t.playerId)
		var trouve := _jeune(app, pid, str(t.playerName))
		var ligne := _rangee(lignes, 52)
		ligne.name = "MentoratTermine_%d" % i
		D.line(ligne, Vector2(6, 0), Vector2(GAUCHE - 40, 0), Charte.FILET)
		_visage(ligne, 8, 6, 40, _membre(app, str(t.staffId), str(t.staffName)))
		var x := 58.0
		_nom(ligne, x, 34, str(t.staffName), 210, 22)
		ecrire(ligne, 282, 34, "→", 24, Charte.IVOIRE_3, 24, HORIZONTAL_ALIGNMENT_CENTER)
		_visage(ligne, 302, 6, 40, trouve.joueur)
		_nom(ligne, 352, 34, str(t.playerName), 226, 22)
		pastille(ligne, 592, 9, str(t.get("focusLabel", t.focus)), Reperes.BLEU)
		var seances: Variant = t.get("seances")
		if seances != null: ecrire(ligne, 790, 34, "%d séance%s" % [int(seances), "s" if int(seances) > 1 else ""], 22, Charte.IVOIRE, 130)
		var sens: Variant = t.get("evolution")
		if sens != null:
			var couleur: Color = Reperes.VERT if int(sens) > 0 else (Reperes.ROUGE if int(sens) < 0 else Charte.IVOIRE_2)
			pastille(ligne, 924, 9, ("▲" if int(sens) > 0 else ("▼" if int(sens) < 0 else "=")) + " qualité", couleur, "MentoratEvolution_%d" % i)
		ecrire(ligne, 1062, 34, "%s · %s" % [G.season_label(t.saison), str(MOTIFS.get(str(t.motif), t.motif))], 20, Charte.IVOIRE_2, 250, HORIZONTAL_ALIGNMENT_LEFT, 500)
		if str(trouve.genre).is_empty(): continue
		var fiche := _bouton(ligne, Rect2(1316, 6, 64, 40), "MentoratTermineFiche_%d" % i, func(): _ouvrir_jeune(app, pid))
		ecrire(fiche, 32, 28, "Fiche", 22, Charte.OR, 60, HORIZONTAL_ALIGNMENT_CENTER, 700)
		fiche.accessibility_name = "Fiche de " + str(t.playerName)

# --- Atelier ---------------------------------------------------------------------------------------------------------

static func _choisir(app: Control, racine: Control, cle: String, id: String, suivre_mentor: bool = true) -> void:
	var etat := _etat(app)
	if str(etat.get(cle, "")) == id: etat.erase(cle)
	else:
		etat[cle] = id
		# Un jeune déjà suivi amène son mentor : on change alors la qualité de son duo.
		if cle == "playerId" and suivre_mentor:
			var duo := _entree(donnees(app).get("assignments", []), "playerId", id)
			if not duo.is_empty(): etat.staffId = str(duo.staffId)
	_refaire.call_deferred(app, racine)

static func _refaire(app: Control, racine: Variant) -> void:
	if not is_instance_valid(racine) or not (racine as Control).is_inside_tree(): return
	var focus := (racine as Control).get_viewport().gui_get_focus_owner()
	var nom := str(focus.name) if focus != null and racine.is_ancestor_of(focus) else ""
	for enfant: Node in racine.get_children():
		racine.remove_child(enfant)
		enfant.queue_free()
	_dessiner(app, racine)
	if nom.is_empty(): return
	var cible := racine.find_child(nom, true, false) as Control
	if cible != null: cible.grab_focus()

static func _apercu(controle: Control, genre: String, id: String, nom: String) -> Variant:
	var apercu := Label.new()
	apercu.text = "  " + Kit.casse(nom) + "  "
	apercu.add_theme_font_override("font", C.font(700))
	apercu.add_theme_font_size_override("font_size", C.font_px(24))
	apercu.add_theme_color_override("font_color", Charte.PANNEAU)
	apercu.add_theme_stylebox_override("normal", C.box(Charte.OR, Color.TRANSPARENT, 99, 8))
	controle.set_drag_preview(apercu)
	return {"mentorat": genre, "id": id}

static func _glissable(controle: Control, genre: String, id: String, nom: String) -> void:
	controle.set_drag_forwarding(func(_ou: Vector2) -> Variant: return _apercu(controle, genre, id, nom), Callable(), Callable())

## Cible de dépôt : une rangée de l'atelier reçoit l'autre moitié du duo ; le reste de l'atelier reçoit l'une ou l'autre.
static func _depot(app: Control, racine: Control, controle: Control, genre: String, id: String, nom: String) -> void:
	var accepte := func(_ou: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.has("mentorat") and (genre.is_empty() or data.mentorat != genre)
	var poser := func(_ou: Vector2, data: Variant) -> void:
		var etat := _etat(app)
		etat["staffId" if data.mentorat == "mentor" else "playerId"] = str(data.id)
		if not genre.is_empty(): etat["staffId" if genre == "mentor" else "playerId"] = id
		_refaire.call_deferred(app, racine)
	var prendre := Callable()
	if not genre.is_empty(): prendre = func(_ou: Vector2) -> Variant: return _apercu(controle, genre, id, nom)
	controle.set_drag_forwarding(prendre, accepte, poser)

static func _atelier(app: Control, racine: Control, panneau: Control, data: Dictionary) -> void:
	_depot(app, racine, panneau, "", "", "")
	var etat := _etat(app)
	var duos: Array = data.get("assignments", [])
	var mentors: Array = data.get("mentors", []).duplicate()
	var jeunes: Array = data.get("players", []).duplicate()
	var sid := str(etat.get("staffId", ""))
	var pid := str(etat.get("playerId", ""))
	if _entree(mentors, "id", sid).is_empty(): sid = ""
	if _entree(jeunes, "id", pid).is_empty(): pid = ""
	_titre(panneau, 14, "Nouveau duo", "people")
	var x := DROITE - 16.0
	var etapes := [["3 qualité", not sid.is_empty() and not pid.is_empty(), Reperes.VERT], ["2 jeune", not pid.is_empty(), Reperes.TURQUOISE], ["1 mentor", not sid.is_empty(), Charte.OR]]
	for e: Array in etapes:
		x -= pastille(panneau, x, 14, str(e[0]), e[2] if e[1] else Charte.IVOIRE_3, "", true) + 8
	var autres := int(data.get("dormantAutres", 0))
	if autres > 0: pastille(panneau, 236, 14, "↺ %d" % autres, Reperes.ORANGE, "MentoratAutreClub")

	# 1. Mentors : libres d'abord, puis ceux déjà en duo.
	ecrire(panneau, 24, 80, "1 · MENTOR", 22, Charte.OR, 300, HORIZONTAL_ALIGNMENT_LEFT, 700)
	ecrire(panneau, DROITE - 30, 80, "SÉANCES OBSERVÉES", 20, Charte.IVOIRE_3, 300, HORIZONTAL_ALIGNMENT_RIGHT, 700)
	var occupe := func(m: Dictionary) -> bool: return not _entree(duos, "staffId", str(m.id)).is_empty()
	mentors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if occupe.call(a) != occupe.call(b): return not occupe.call(a)
		if int(a.observedSessions) != int(b.observedSessions): return int(a.observedSessions) > int(b.observedSessions)
		return str(a.name) < str(b.name))
	if mentors.is_empty(): _vide(panneau, Rect2(0, 90, DROITE, 290), "Aucun mentor de terrain", "person", "MentoratAucunMentor")
	else:
		var lignes := _liste(app, panneau, Rect2(10, 90, DROITE - 14, 292), "MentoratMentors", "defil_mentors")
		for m: Dictionary in mentors:
			var id := str(m.id)
			var membre := _membre(app, id, str(m.name))
			var rangee := _rangee(lignes, 56)
			var b := _bouton(rangee, Rect2(0, 0, DROITE - 30, 56), "MentorChoix_" + id.validate_node_name(), func(): _choisir(app, racine, "staffId", id), Charte.PANNEAU_3 if id == sid else Color.TRANSPARENT, Charte.PANNEAU_2, Charte.OR if id == sid else Color.TRANSPARENT)
			b.set_meta("staff_id", id)
			b.accessibility_name = str(m.name)
			_visage(b, 8, 6, 44, membre)
			_nom(b, 62, 25, str(m.name), 330, 24)
			ecrire(b, 62, 49, _role(membre, m.get("converted", false)), 20, Charte.IVOIRE_2, 330, HORIZONTAL_ALIGNMENT_LEFT, 500, _role_court(membre, 330))
			Notation.pastille(b, 404, 28, _lettre_staff(membre), 34)
			var n := int(m.get("observedSessions", 0))
			_crans(b, 452, 22, n, Reperes.VERT if n >= SEANCES else Charte.OR, 12)
			if occupe.call(m): pastille(b, DROITE - 36, 11, "En duo", Reperes.TURQUOISE, "EnDuo", true)
			else: ecrire(b, DROITE - 44, 36, "%d/%d" % [n, SEANCES], 20, Charte.IVOIRE_2, 80, HORIZONTAL_ALIGNMENT_RIGHT)
			_depot(app, racine, b, "mentor", id, str(m.name))

	# 2. Jeunes : sans mentor d'abord, par potentiel montré.
	ecrire(panneau, 24, 418, "2 · JEUNE", 22, Reperes.TURQUOISE, 300, HORIZONTAL_ALIGNMENT_LEFT, 700)
	ecrire(panneau, DROITE - 30, 418, "POTENTIEL", 20, Charte.IVOIRE_3, 200, HORIZONTAL_ALIGNMENT_RIGHT, 700)
	var lettres := {}
	for j: Dictionary in jeunes: lettres[str(j.id)] = _lettre_potentiel(app, _jeune(app, str(j.id), str(j.name)))
	var suivi := func(j: Dictionary) -> bool: return not _entree(duos, "playerId", str(j.id)).is_empty()
	jeunes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if suivi.call(a) != suivi.call(b): return not suivi.call(a)
		if lettres[str(a.id)] != lettres[str(b.id)]: return lettres[str(a.id)] > lettres[str(b.id)]
		return str(a.name) < str(b.name))
	if jeunes.is_empty(): _vide(panneau, Rect2(0, 428, DROITE, 330), "Aucun jeune de 15 à 24 ans", "school", "MentoratAucunJeune")
	else:
		var lignes := _liste(app, panneau, Rect2(10, 428, DROITE - 14, 336), "MentoratJeunes", "defil_jeunes")
		for j: Dictionary in jeunes:
			var id := str(j.id)
			var trouve := _jeune(app, id, str(j.name))
			var rangee := _rangee(lignes, 56)
			var b := _bouton(rangee, Rect2(0, 0, DROITE - 30, 56), "JeuneChoix_" + id.validate_node_name(), func(): _choisir(app, racine, "playerId", id), Charte.PANNEAU_3 if id == pid else Color.TRANSPARENT, Charte.PANNEAU_2, Reperes.TURQUOISE if id == pid else Color.TRANSPARENT)
			b.set_meta("player_id", id)
			b.accessibility_name = str(j.name)
			_visage(b, 8, 6, 44, trouve.joueur)
			var nom := _nom(b, 62, 25, str(j.name), 330, 24)
			ecrire(b, 62, 49, "%s · %d ans" % [_poste(str(j.pos)), int(j.get("age", 0))], 20, Charte.IVOIRE_2, 330, HORIZONTAL_ALIGNMENT_LEFT, 500)
			if not str(trouve.genre).is_empty():
				var fin := 70 + nom.get_theme_font("font").get_string_size(nom.text, 0, -1, nom.get_theme_font_size("font_size")).x / C.density
				CarteSurvol.icone(app, b, Rect2(minf(398, fin), 5, 24, 24), id, trouve.source)
			var droite := 640.0
			if suivi.call(j): droite -= pastille(b, droite, 11, "Suivi", Reperes.TURQUOISE, "Suivi", true) + 8
			if j.get("blesse", false): droite -= pastille(b, droite, 11, "Blessé", Reperes.ROUGE, "Blesse", true) + 8
			if j.get("planPrioritaire", false): pastille(b, droite, 11, "Plan", Reperes.ORANGE, "Plan", true)
			ecrire(b, 692, 36, "POT.", 20, Charte.IVOIRE_3, 46, HORIZONTAL_ALIGNMENT_LEFT, 700)
			Notation.pastille(b, DROITE - 70, 28, int(lettres[id]), 34, "Potentiel")
			_depot(app, racine, b, "jeune", id, str(j.name))

	_qualites(app, racine, panneau, data, sid, pid)

## Commande d'affectation, partagée par l'atelier et le changement de qualité d'un duo.
static func _affecter(app: Control, data: Dictionary, sid: String, pid: String, focus: String) -> void:
	app._command("staff_mentor_assign", {"confirmed": true, "context": data.context.duplicate(true), "staffId": sid, "playerId": pid, "focus": focus})

## Ce que le moteur refuserait, en deux mots (vide : le duo peut partir).
static func _refus(data: Dictionary, sid: String, pid: String) -> String:
	if not data.get("enabled", false): return "Mentorat non activé"
	if data.get("locked", true): return "Verrouillé cette semaine"
	var duos: Array = data.get("assignments", [])
	var du_jeune := _entree(duos, "playerId", pid)
	if not du_jeune.is_empty() and str(du_jeune.staffId) != sid: return "Déjà suivi"
	var presents: Array = duos.filter(func(a: Dictionary): return not _entree(data.get("mentors", []), "id", str(a.staffId)).is_empty() and not _entree(data.get("players", []), "id", str(a.playerId)).is_empty())
	if _entree(presents, "staffId", sid).is_empty() and presents.size() >= int(data.get("maxAssignments", 6)): return "%d duos au plus" % int(data.get("maxAssignments", 6))
	return ""

## Pastilles de qualité d'un jeune, sur plusieurs rangs. La qualité qu'il travaille est remplie ; « ↺ » : ce choix remet à
## zéro l'acquis en cours sur celle-ci (règle du moteur, sans effet sous un plan individuel).
static func _pilules_qualite(parent: Control, zone: Rect2, jeune: Dictionary, courant: String, actif: bool, prefixe: String, choisir: Callable) -> void:
	var x := zone.position.x
	var y := zone.position.y
	var perte: bool = jeune.get("acquisEnCours", false) and not jeune.get("planPrioritaire", false)
	for q: Dictionary in jeune.get("focusOptions", []):
		var cle := str(q.key)
		var choisi := cle == courant
		var risque := perte and cle != str(jeune.get("focus", ""))
		var valeur := ("↺ " if risque else "▸ ") + str(q.label)
		var l := _mesure(valeur, 22, 700) + 34.0
		if x + l > zone.end.x:
			x = zone.position.x
			y += 48
		var b := _pilule(parent, Rect2(x, y, l, 42), valeur, Reperes.ORANGE if risque else Reperes.VERT, prefixe + cle, func(): choisir.call(cle), choisi)
		b.set_meta("risque", risque)
		_couper(b, actif)
		x += l + 8

static func _qualites(app: Control, racine: Control, panneau: Control, data: Dictionary, sid: String, pid: String) -> void:
	D.line(panneau, Vector2(16, 774), Vector2(DROITE - 16, 774), Charte.FILET)
	ecrire(panneau, 24, 806, "3 · QUALITÉ", 22, Reperes.VERT, 180, HORIZONTAL_ALIGNMENT_LEFT, 700)
	var mentor := _entree(data.get("mentors", []), "id", sid)
	var jeune := _entree(data.get("players", []), "id", pid)
	if mentor.is_empty() or jeune.is_empty():
		for i in 8:
			D.rect(panneau, Rect2(24 + (i % 4) * 194, 826 + (i / 4) * 50, 184, 42), Color(Charte.IVOIRE, .045), 99).name = "MentoratFantome%d" % i
		return
	var duo := "%s → %s" % [Kit.casse(str(mentor.name), true), Kit.casse(str(jeune.name), true)]
	var courts := "%s → %s" % [_famille(str(mentor.name)), _famille(str(jeune.name))]
	ecrire(panneau, DROITE - 24, 806, duo.to_upper(), 20, Charte.IVOIRE_2, 560, HORIZONTAL_ALIGNMENT_RIGHT, 700, courts.to_upper())
	var refus := _refus(data, sid, pid)
	var courant := _entree(data.get("assignments", []), "playerId", pid)
	_pilules_qualite(panneau, Rect2(24, 822, DROITE - 48, 140), jeune, str(courant.get("focus", "")) if str(courant.get("staffId", "")) == sid else "", refus.is_empty(), "MentoratQualite_", func(cle: String): _affecter(app, data, sid, pid, cle))
	# Ce que le clic défait, avant le clic : le duo actuel du mentor, ou ce qui bloque.
	var x := 20.0
	var y := 964.0
	var ancien := _entree(data.get("assignments", []), "staffId", sid)
	if not refus.is_empty(): x += pastille(panneau, x, y - 6, refus, Reperes.ORANGE, "MentoratRefus") + 10
	elif not ancien.is_empty() and str(ancien.playerId) != pid:
		x += pastille(panneau, x, y - 6, "✕ " + Kit.casse(str(ancien.playerName), true), Reperes.ROUGE, "MentoratRompt") + 10
	if jeune.get("planPrioritaire", false):
		x += pastille(panneau, x, y - 6, "Plan individuel prioritaire", Reperes.ORANGE, "MentoratPlanPrioritaire") + 10
		Kit.lien(panneau, Rect2(DROITE - 24, y - 6, 0, 34), "Voir le plan →", func(): _ouvrir_suivi(app, pid), "MentoratVoirPlan", 20, true)

# --- Petites fenêtres ------------------------------------------------------------------------------------------------

static func _fenetre(racine: Control, nom: String, zone: Rect2) -> Panel:
	var ancien := racine.get_node_or_null("MentoratCalque")
	if ancien != null:
		racine.remove_child(ancien)
		ancien.queue_free()
	var calque := Control.new()
	calque.name = "MentoratCalque"
	calque.z_index = 30
	calque.mouse_filter = Control.MOUSE_FILTER_STOP
	racine.add_child(calque)
	D.place(calque, Rect2(0, 0, LARGEUR, HAUTEUR))
	var fermer := func():
		if is_instance_valid(calque) and calque.is_inside_tree():
			calque.get_parent().remove_child(calque)
			calque.queue_free()
	PetiteFenetre.enregistrer(calque, fermer)
	calque.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed: fermer.call_deferred())
	var fond := D.rect(calque, zone, Charte.PANNEAU_2, Charte.RAYON_PANNEAU, Color(Charte.OR, .6))
	fond.name = nom
	fond.mouse_filter = Control.MOUSE_FILTER_STOP
	return fond

static func _fenetre_qualite(app: Control, racine: Control, data: Dictionary, a: Dictionary, ou: Vector2) -> void:
	var jeune := _entree(data.get("players", []), "id", str(a.playerId))
	if jeune.is_empty(): return
	var zone := Rect2(ou.x - 120, minf(ou.y, HAUTEUR - 240), 640, 220)
	var fond := _fenetre(racine, "MentoratFenetreQualite", zone)
	_nom(fond, 24, 36, str(a.playerName), 600, 26)
	_pilules_qualite(fond, Rect2(24, 54, 592, 150), jeune, str(a.focus), true, "MentoratChanger_", func(cle: String):
		var calque := racine.get_node_or_null("MentoratCalque")
		if calque != null:
			racine.remove_child(calque)
			calque.queue_free()
		if cle != str(a.focus): _affecter(app, data, str(a.staffId), str(a.playerId), cle))
	# La fenêtre s'arrête sous le dernier rang de pastilles.
	var bas := 0.0
	for enfant: Node in fond.get_children():
		if enfant is Button: bas = maxf(bas, enfant.position.y + enfant.size.y)
	if bas > 0.0: fond.size.y = bas + C.px(20)

## Les règles en pastilles (aucune phrase).
static func _regles(app: Control, racine: Control) -> void:
	var fond := _fenetre(racine, "MentoratFenetreRegles", Rect2(900, 96, 620, 330))
	ecrire(fond, 24, 40, "RÈGLES", 28, Charte.IVOIRE, 300, HORIZONTAL_ALIGNMENT_LEFT, 800)
	var lignes := [["1 mentor", "1 jeune", Charte.OR], ["Part ciblée", "25 %", Charte.OR], ["Après 8 séances observées", "50 %", Reperes.VERT],
		["Ciblage individuel manuel", "50 %", Reperes.BLEU], ["Plan individuel", "prioritaire", Reperes.ORANGE], ["Duos", "%d au plus" % int(donnees(app).get("maxAssignments", 6)), Reperes.TURQUOISE],
		["Coût · points en plus", "0 · 0", Reperes.VERT]]
	for i in lignes.size():
		ecrire(fond, 24, 82 + i * 38, str(lignes[i][0]), 22, Charte.IVOIRE_2, 370, HORIZONTAL_ALIGNMENT_LEFT, 500)
		pastille(fond, 596, 58 + i * 38, str(lignes[i][1]), lignes[i][2], "", true, 32)
