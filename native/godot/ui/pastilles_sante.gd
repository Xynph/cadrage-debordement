extends RefCounted
## Santé lisible, colonne « INFO » (maquette E1 choisie par Léo, 07/12/2026) : UN composant pour toutes les listes de
## joueurs. Pastilles à codes courts, empilées au repos (la plus grave devant) ; au survol de la case elles se déploient
## côte à côte, avec un mot au-dessus de la pastille visée ; un clic ouvre la petite fenêtre du joueur (raisons du
## risque en icônes, blessure, protocole commotion, suspension). Ni pourcentage de risque ni phrase explicative.
## Données : clubLife.santeLisible (niveau, raisons, blessés) et les champs du joueur (injury, suspension, sélection).
## « Manque de rythme » : aucune donnée réelle dans le moteur, donc pas de pastille.
## Exemple : `Sante.poser(app, ligne, Rect2(x, 0, l, h), joueur)` ; sur un maillot : `Sante.une(app, carte, x, y, joueur)`.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const P = preload("res://ui/immersive08/projection.gd")
const Detail = preload("res://ui/immersive08/fenetre_blessure.gd")

## Seuil d'affichage « Fatigué » : condition du jour.
const FATIGUE_CONDITION := 65.0
const FATIGUE_CHARGE := 70.0
## Ordre = gravité décroissante : [mot, code, couleur, pastille pleine].
const ETATS := {
	"bles": ["Blessé", "BLE", Color("ff5443"), true],
	"comm": ["Commotion", "COM", Color("ff7ab8"), true],
	"susp": ["Suspendu", "SUS", Color("f2ecdc"), true],
	"sel": ["En sélection", "SÉL", Color("5fb2ff"), true],
	"haut": ["Risque élevé", "RSQ", Color("ff5443"), false],
	"surv": ["À surveiller", "RSQ", Color("ffab2e"), false],
	"rep": ["Retour de blessure", "REP", Color("5fd36c"), false],
	"fat": ["Fatigué", "FAT", Color("ffe14d"), false],
}
const ENCRE_PASTILLE := Color("0b1517")
const FENETRE := "FenetreSante"
const PLATEAU := "SantePlateau"
const SOURIS := "SanteSouris"
## Au-delà de ce déplacement entre l'appui et le relâchement, ce n'est plus un clic (seuil du glisser de Godot).
const SEUIL_CLIC := 10.0
## Raisons du risque : clé du moteur → [icône, mot].
const RAISONS := {"condition": ["heart", "Condition"], "enchainement": ["calendar", "Enchaînement"],
	"fragilite": ["shield", "Fragilité"], "retour": ["renew", "Reprise"]}
const ORIGINES := {"match": "Match", "training": "Entraînement", "entrainement": "Entraînement"}

static func _nombre(v: Variant) -> float:
	return float(v) if v is int or v is float else 0.0

static func _lecture(app: Control) -> Dictionary:
	var vie: Variant = app.model.get("clubLife")
	var sante: Variant = (vie as Dictionary).get("santeLisible") if vie is Dictionary else null
	return sante if sante is Dictionary else {}

static func _dossier(app: Control, id: String) -> Dictionary:
	for d: Variant in _lecture(app).get("blesses", []):
		if d is Dictionary and str(d.get("id", "")) == id: return d
	return {}

static func _risque(app: Control, id: String) -> Dictionary:
	var joueurs: Variant = _lecture(app).get("joueurs")
	var r: Variant = (joueurs as Dictionary).get(id) if joueurs is Dictionary else null
	return r if r is Dictionary else {}

## Clés des états du joueur, la plus grave d'abord. Un blessé, un suspendu ou un sélectionné n'a pas d'alerte de forme.
static func etats(app: Control, joueur: Dictionary) -> Array[String]:
	var sortie: Array[String] = []
	if joueur.is_empty(): return sortie
	var id := str(joueur.get("id", ""))
	var commotion: Variant = joueur.get("commotion")
	var en_protocole: bool = commotion is Dictionary and bool((commotion as Dictionary).get("enCours", false))
	var blesse := _nombre(joueur.get("injury")) > 0
	if en_protocole: sortie.append("comm")
	elif blesse: sortie.append("bles")
	if _nombre(joueur.get("suspension")) > 0: sortie.append("susp")
	var faits: Variant = joueur.get("playerFacts")
	if faits is Dictionary and bool((faits as Dictionary).get("onInternationalDuty", false)): sortie.append("sel")
	if not sortie.is_empty(): return sortie
	var risque := _risque(app, id)
	match str(risque.get("niveau", "")):
		"haut": sortie.append("haut")
		"moyen": sortie.append("surv")
	if P.player_in_recovery(app.model, id) or bool((risque.get("raisons", {}) as Dictionary).get("retour", false)): sortie.append("rep")
	var condition: Variant = joueur.get("condition")
	if (condition is int or condition is float) and float(condition) < FATIGUE_CONDITION or _nombre(joueur.get("physicalLoad")) >= FATIGUE_CHARGE:
		sortie.append("fat")
	return sortie

static func mot(cle: String) -> String:
	return str(ETATS[cle][0])

## Mots des états, pour le lecteur d'écran.
static func texte(app: Control, joueur: Dictionary) -> String:
	return " · ".join(PackedStringArray(etats(app, joueur).map(func(k: String): return mot(k).to_lower())))

## Taille d'une pastille en unités du gabarit (planchers en pixels pour les petites fenêtres).
static func taille() -> Vector2:
	return Vector2(maxf(36.0, 28.0 / C.density), maxf(22.0, 15.0 / C.density))

## Largeur de colonne qui contient la pile au repos (trois états au plus visibles).
static func largeur_colonne() -> float:
	return taille().x + 16.0

static func _style(cle: String) -> StyleBoxFlat:
	var couleur: Color = ETATS[cle][2]
	var plein: bool = ETATS[cle][3]
	var boite := StyleBoxFlat.new()
	boite.bg_color = couleur if plein else ENCRE_PASTILLE.lerp(couleur, .17)
	boite.border_color = ENCRE_PASTILLE if plein else couleur
	boite.set_border_width_all(1 if plein else maxi(1, C.px(2)))
	boite.set_corner_radius_all(maxi(2, C.px(4)))
	return boite

## Une pastille (unités du gabarit) ; `nom` = nom du nœud.
static func pastille(parent: Control, x: float, y: float, cle: String, nom: String = "") -> Panel:
	var t := taille()
	var fond := Panel.new()
	fond.name = nom if not nom.is_empty() else "SantePastille_" + cle
	fond.set_meta("etat", cle)
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.add_theme_stylebox_override("panel", _style(cle))
	parent.add_child(fond)
	D.place(fond, Rect2(x, y, t.x, t.y))
	var code := Label.new()
	code.name = "Code"
	code.text = str(ETATS[cle][1])
	code.mouse_filter = Control.MOUSE_FILTER_IGNORE
	code.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	code.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	code.add_theme_font_override("font", Charte.TITRE_GRAS)
	code.add_theme_font_size_override("font_size", maxi(11, C.px(17)))
	code.add_theme_color_override("font_color", ENCRE_PASTILLE if ETATS[cle][3] else ETATS[cle][2])
	code.add_theme_constant_override("shadow_offset_x", 0)
	code.add_theme_constant_override("shadow_offset_y", 0)
	fond.add_child(code)
	code.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return fond

## Observateur du bouton gauche (un par application). Tant qu'il est enfoncé, rien ne se déploie ni ne se replie : le
## bouton pressé disparaîtrait sous la souris et le glisser ne partirait plus.
class Souris extends Node:
	var tenue := false
	var appui := Vector2.ZERO
	var ecart := 0.0
	func _input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			tenue = event.pressed
			if event.pressed:
				appui = event.position
				ecart = 0.0
			else:
				# Valable pour ce relâchement seulement : une activation au clavier ensuite n'est pas un glisser.
				ecart = appui.distance_to(event.position)
				set_deferred("ecart", 0.0)
		elif event is InputEventMouseMotion and tenue and not (event.button_mask & MOUSE_BUTTON_MASK_LEFT): tenue = false

static func _souris(app: Control) -> Souris:
	var n := app.get_node_or_null(SOURIS) as Souris
	if n != null and not n.is_queued_for_deletion(): return n
	n = Souris.new()
	n.name = SOURIS
	app.add_child(n)
	return n

static func _tenue(app: Control) -> bool:
	return _souris(app).tenue

## Clic sur une pastille : la fenêtre ne s'ouvre que si la souris n'a pas été tirée entre l'appui et le relâchement.
static func _clic(app: Control, joueur: Dictionary, ancre: Control) -> void:
	if _souris(app).ecart <= SEUIL_CLIC: ouvrir(app, joueur, ancre)

static func _bouton_nu(bouton: Button) -> void:
	for etat in ["normal", "hover", "pressed", "hover_pressed", "disabled"]: bouton.add_theme_stylebox_override(etat, StyleBoxEmpty.new())
	var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_PETIT, 0)
	focus.set_border_width_all(2)
	bouton.add_theme_stylebox_override("focus", focus)
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.focus_mode = Control.FOCUS_ALL

## Une pastille ne coupe pas le cliqué-déposé de sa ligne ou de son maillot : le glisser qui part d'elle est celui de
## `ligne`, et un joueur lâché sur elle est lâché sur `ligne` (ou le premier parent qui l'accepte, comme Godot).
static func relayer(controle: Control, ligne: Control) -> void:
	controle.set_drag_forwarding(
		func(_at: Vector2) -> Variant:
			var n: Node = ligne
			while n is Control:
				if n.has_method("_get_drag_data"):
					var data: Variant = n._get_drag_data((n as Control).get_local_mouse_position())
					if data != null: return data
				n = n.get_parent()
			return null,
		func(_at: Vector2, data: Variant) -> bool: return _receveur(ligne, data) != null,
		func(_at: Vector2, data: Variant) -> void:
			var n := _receveur(ligne, data)
			if n != null and n.has_method("_drop_data"): n._drop_data(n.get_local_mouse_position(), data))

static func _receveur(ligne: Control, data: Variant) -> Control:
	var n: Node = ligne
	while is_instance_valid(n) and n is Control:
		if n.has_method("_can_drop_data") and n._can_drop_data((n as Control).get_local_mouse_position(), data): return n
		n = n.get_parent()
	return null

## Case « INFO » d'une ligne (`zone` en unités, dans `parent`) : pile au repos, plateau au survol, clic = petite fenêtre.
## Sans état, rien n'est posé. Le clic reste dans la case (la ligne ne s'ouvre pas).
static func poser(app: Control, parent: Control, zone: Rect2, joueur: Dictionary) -> Button:
	var liste := etats(app, joueur)
	if liste.is_empty(): return null
	var id := str(joueur.get("id", ""))
	var bouton := Button.new()
	bouton.name = "SanteInfo_" + id.validate_node_name()
	bouton.set_meta("player_id", id)
	bouton.set_meta("etats", liste)
	_bouton_nu(bouton)
	bouton.accessibility_name = "%s · %s" % [str(joueur.get("name", "")), texte(app, joueur)]
	parent.add_child(bouton)
	D.place(bouton, zone)
	relayer(bouton, parent)
	_souris(app)
	var t := taille()
	var decalage := 6.0
	var visibles := mini(liste.size(), 3)
	var x := maxf(0.0, (zone.size.x - t.x - decalage * (visibles - 1)) / 2.0)
	var y := maxf(0.0, (zone.size.y - t.y) / 2.0 - 2.0)
	for i in range(visibles - 1, 0, -1):
		var dos := D.rect(bouton, Rect2(x + i * decalage, y + i * 2.0, t.x, t.y), ETATS[liste[i]][2], 4)
		dos.name = "SanteDos_" + liste[i]
		dos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pastille(bouton, x, y, liste[0], "SanteDevant")
	bouton.mouse_entered.connect(func(): deployer(app, bouton, joueur))
	bouton.pressed.connect(func(): _clic(app, joueur, bouton))
	return bouton

## UNE seule pastille au plus (maillots du terrain) : la plus grave, cliquable.
static func une(app: Control, parent: Control, x: float, y: float, joueur: Dictionary) -> Button:
	var liste := etats(app, joueur)
	if liste.is_empty(): return null
	var id := str(joueur.get("id", ""))
	var t := taille()
	var bouton := Button.new()
	bouton.name = "SanteUne_" + id.validate_node_name()
	bouton.set_meta("player_id", id)
	_bouton_nu(bouton)
	bouton.focus_mode = Control.FOCUS_NONE
	bouton.tooltip_text = mot(liste[0])
	bouton.accessibility_name = "%s · %s" % [str(joueur.get("name", "")), mot(liste[0]).to_lower()]
	parent.add_child(bouton)
	D.place(bouton, Rect2(x, y, t.x, t.y))
	relayer(bouton, parent)
	_souris(app)
	pastille(bouton, 0, 0, liste[0], "SanteDevant")
	bouton.pressed.connect(func(): _clic(app, joueur, bouton))
	return bouton

# ---------------------------------------------------------------- plateau déployé

static func plateau(app: Control) -> Control:
	var n := app.get_node_or_null(PLATEAU) as Control
	return n if n != null and not n.is_queued_for_deletion() else null

static func replier(app: Control) -> void:
	var n := plateau(app)
	if n == null: return
	n.name = PLATEAU + "Ferme"
	n.hide()
	n.queue_free()

## Rectangle à l'écran d'un contrôle (échelle comprise), dans le repère de l'application.
static func _zone_dans(app: Control, controle: Control) -> Rect2:
	var t := app.get_global_transform().affine_inverse() * controle.get_global_transform()
	return Rect2(t.origin, controle.size * t.get_scale())

## Pastilles côte à côte par-dessus la case ; le mot de la pastille visée au-dessus (la première par défaut).
static func deployer(app: Control, case_: Button, joueur: Dictionary) -> Control:
	if plateau(app) != null and plateau(app).get_meta("case", null) == case_: return plateau(app)
	if _tenue(app): return null
	replier(app)
	if fenetre(app) != null or not case_.is_inside_tree() or case_.get_viewport().gui_is_dragging(): return null
	var liste := etats(app, joueur)
	if liste.is_empty(): return null
	var zone := _zone_dans(app, case_)
	var t := taille()
	var ecart := 5.0
	var largeur := liste.size() * t.x + (liste.size() - 1) * ecart + 12.0
	var hauteur := t.y + 10.0
	var fond := Plateau.new()
	fond.name = PLATEAU
	fond.app = app
	fond.set_meta("case", case_)
	fond.z_index = 60
	var boite := C.box(ENCRE_PASTILLE, Color("8a9a9c"), Charte.RAYON_PETIT, 0)
	boite.set_border_width_all(1)
	fond.add_theme_stylebox_override("panel", boite)
	fond.mouse_filter = Control.MOUSE_FILTER_STOP
	app.add_child(fond)
	# Le plateau recouvre la case : un glisser commencé sur lui part de la même ligne.
	var ligne := case_.get_parent() as Control
	relayer(fond, ligne)
	fond.size = Vector2(largeur, hauteur) * C.density
	fond.position = Vector2(clampf(zone.position.x + 2.0, 4.0, app.size.x - fond.size.x - 4.0), zone.get_center().y - fond.size.y / 2.0)
	var bulle := Panel.new()
	bulle.name = "SanteBulle"
	bulle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bulle.add_theme_stylebox_override("panel", C.box(Color("f2ecdc"), Color.TRANSPARENT, Charte.RAYON_PETIT, 0))
	var libelle := Label.new()
	libelle.name = "Mot"
	libelle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	libelle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	libelle.add_theme_font_override("font", Charte.TITRE_GRAS)
	libelle.add_theme_font_size_override("font_size", C.font_px(20))
	libelle.add_theme_color_override("font_color", ENCRE_PASTILLE)
	libelle.add_theme_constant_override("shadow_offset_x", 0)
	libelle.add_theme_constant_override("shadow_offset_y", 0)
	bulle.add_child(libelle)
	var nommer := func(cle: String, centre: float):
		libelle.text = mot(cle)
		var l := libelle.get_theme_font("font").get_string_size(libelle.text, HORIZONTAL_ALIGNMENT_LEFT, -1, libelle.get_theme_font_size("font_size")).x + 18.0 * C.density
		var h := libelle.get_theme_font_size("font_size") + 10.0 * C.density
		bulle.size = Vector2(l, h)
		libelle.size = bulle.size
		# Au-dessus du plateau, sinon dessous, toujours dans l'écran.
		var y := -h - 4.0
		if fond.position.y + y < 2.0: y = fond.size.y + 4.0
		bulle.position = Vector2(clampf(centre - l / 2.0, 2.0 - fond.position.x, app.size.x - fond.position.x - l - 2.0), y)
	for i in liste.size():
		var cle: String = liste[i]
		var x := 6.0 + i * (t.x + ecart)
		var item := Button.new()
		item.name = "SanteEtat_" + cle
		_bouton_nu(item)
		item.focus_mode = Control.FOCUS_NONE
		item.accessibility_name = mot(cle)
		fond.add_child(item)
		D.place(item, Rect2(x, 5.0, t.x, t.y))
		relayer(item, ligne)
		pastille(item, 0, 0, cle)
		var centre := (x + t.x / 2.0) * C.density
		item.mouse_entered.connect(func(): nommer.call(cle, centre))
		item.pressed.connect(func(): _clic(app, joueur, case_))
	fond.add_child(bulle)
	nommer.call(liste[0], (6.0 + t.x / 2.0) * C.density)
	return fond

## Le plateau se replie dès que la souris quitte la case et le plateau, ou que la case disparaît.
class Plateau extends Panel:
	var app: Control
	## Dernière position reçue de la souris (repère de la fenêtre de jeu).
	var souris := Vector2(-1, -1)
	## Un glisser commence : le plateau s'efface pour laisser voir et recevoir les lignes dessous.
	func _notification(what: int) -> void:
		if what == NOTIFICATION_DRAG_BEGIN: (func(): load("res://ui/pastilles_sante.gd").replier(app)).call_deferred()
	func _input(event: InputEvent) -> void:
		if event is InputEventMouse: souris = (event as InputEventMouse).position
	func _process(_delta: float) -> void:
		var case_: Variant = get_meta("case", null)
		if not is_instance_valid(case_) or not (case_ as Control).is_visible_in_tree() or (case_ as Control).is_queued_for_deletion():
			load("res://ui/pastilles_sante.gd").replier(app)
			return
		if get_meta("tenu", false) or souris.x < 0 or load("res://ui/pastilles_sante.gd")._tenue(app): return
		if not get_global_rect().grow(2.0).has_point(souris) and not (case_ as Control).get_global_rect().has_point(souris):
			load("res://ui/pastilles_sante.gd").replier(app)

# ---------------------------------------------------------------- petite fenêtre

static func fenetre(app: Control) -> Control:
	var n := app.get_node_or_null(FENETRE) as Control
	return n if n != null and not n.is_queued_for_deletion() else null

static func fermer(app: Control) -> void:
	var n := fenetre(app)
	if n == null: return
	n.name = FENETRE + "Fermee"
	n.hide()
	n.queue_free()

static func _jj_mm(iso: String) -> String:
	return "%s/%s" % [iso.substr(8, 2), iso.substr(5, 2)] if iso.length() >= 10 else "—"

## Date de retour du blessé : le protocole commotion fait foi, sinon le dossier médical.
static func retour_blesse(app: Control, joueur: Dictionary) -> String:
	var commotion: Variant = joueur.get("commotion")
	if commotion is Dictionary and bool(commotion.get("enCours", false)) and str(commotion.get("retour", "")).length() >= 10: return str(commotion.retour)
	return str(_dossier(app, str(joueur.get("id", ""))).get("retour", ""))

## Premier match du club après la suspension (calendrier connu), "" sinon.
static func retour_suspension(app: Control, matchs: int) -> String:
	var club: Variant = app.model.get("club", {}).get("id")
	var dates: Array[String] = []
	for f: Variant in app.model.get("calendar", []):
		if not f is Dictionary or f.get("played", false): continue
		if f.get("home", {}).get("id") != club and f.get("away", {}).get("id") != club: continue
		var d := str(f.get("date", ""))
		if d.length() >= 10: dates.append(d.substr(0, 10))
	dates.sort()
	return dates[matchs] if matchs >= 0 and matchs < dates.size() else ""

static func _retour_selection(app: Control, id: String) -> String:
	for sortie: Variant in app.model.get("international", {}).get("availability", {}).get("players", []):
		if sortie is Dictionary and str(sortie.get("id", "")) == id: return str(sortie.get("returnDate", ""))
	return ""

## Petite fenêtre à côté de `ancre` : ✕, Échap ou un clic ailleurs la ferme.
static func ouvrir(app: Control, joueur: Dictionary, ancre: Control) -> Control:
	replier(app)
	fermer(app)
	var liste := etats(app, joueur)
	if liste.is_empty() or not is_instance_valid(ancre): return null
	var id := str(joueur.get("id", ""))
	var voile := Voile.new()
	voile.name = FENETRE
	voile.app = app
	voile.z_index = 70
	voile.mouse_filter = Control.MOUSE_FILTER_STOP
	voile.set_meta("player_id", id)
	voile.set_meta("ancre", ancre)
	app.add_child(voile)
	voile.size = app.size
	var panneau := Panel.new()
	panneau.name = "SanteCarte"
	panneau.mouse_filter = Control.MOUSE_FILTER_STOP
	var boite := C.box(Charte.PANNEAU, Color("52666a"), Charte.RAYON_CARTE, 0)
	boite.set_border_width_all(2)
	panneau.add_theme_stylebox_override("panel", boite)
	voile.add_child(panneau)
	var largeur := 620.0
	var visage := G.portrait(int(joueur.get("portraitIndex", 0)), C.px(56), joueur)
	visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panneau.add_child(visage)
	D.place(visage, Rect2(18, 16, 56, 56))
	var nom := Kit.casse(str(joueur.get("name", "")), false)
	var lien := Button.new()
	lien.name = "SanteFiche"
	_bouton_nu(lien)
	lien.text = nom
	lien.alignment = HORIZONTAL_ALIGNMENT_LEFT
	lien.clip_text = true
	lien.add_theme_font_override("font", Charte.TITRE_GRAS)
	lien.add_theme_font_size_override("font_size", C.font_px(30))
	lien.accessibility_name = nom + " · fiche joueur"
	lien.pressed.connect(func():
		fermer(app)
		app.selected_player = id
		app.navigation_controller.open_entity({"kind": "player", "id": id}))
	panneau.add_child(lien)
	D.place(lien, Rect2(88, 14, largeur - 160, 36))
	D.text(panneau, 90, 68, str(joueur.get("pos", "")).to_upper(), 18, Charte.IVOIRE_2, 700, largeur - 170)
	var croix := Kit.lien(panneau, Rect2(largeur - 56, 18, 0, 36), "✕", func(): fermer(app), "SanteFermer", 24)
	croix.accessibility_name = "Fermer"
	var y := 86.0
	for cle: String in liste:
		y = _section(app, panneau, joueur, cle, y, largeur)
	var hauteur := y + 10.0
	panneau.size = Vector2(largeur, hauteur) * C.density
	var zone := _zone_dans(app, ancre)
	var px := zone.end.x + 12.0 * C.density
	if px + panneau.size.x > app.size.x - 8.0: px = zone.position.x - panneau.size.x - 12.0 * C.density
	panneau.position = Vector2(clampf(px, 8.0, maxf(8.0, app.size.x - panneau.size.x - 8.0)),
		clampf(zone.get_center().y - panneau.size.y / 2.0, 8.0, maxf(8.0, app.size.y - panneau.size.y - 8.0)))
	return voile

## Fenêtre détaillée de blessure : sur la page de l'Effectif quand elle est là (sa fiche joueur), sinon centrée sur le jeu.
static func detail(app: Control, id: String) -> void:
	var voile := fenetre(app)
	var retour: Variant = voile.get_meta("ancre", null) if voile != null else null
	var origine: Control = retour if is_instance_valid(retour) else null
	fermer(app)
	var page := app.find_child("CarnetSquad", true, false) as Control
	if page != null and page.is_visible_in_tree() and not page.is_queued_for_deletion(): Detail.ouvrir(page, app, id, origine)
	else: Detail.ouvrir_sur_salle(app, app, id, origine)

## Une section par état (le risque, la fatigue et la reprise partagent celle des raisons).
static func _section(app: Control, panneau: Control, joueur: Dictionary, cle: String, y: float, largeur: float) -> float:
	var id := str(joueur.get("id", ""))
	if cle in ["rep", "fat"] and panneau.has_node("SanteRaisons"): return y
	D.line(panneau, Vector2(18, y), Vector2(largeur - 18, y), Charte.FILET)
	y += 12.0
	var tete := pastille(panneau, 18, y + 4, cle, "SanteTitre_" + cle)
	var x := 18.0 + tete.size.x / C.density + 12.0
	_texte(panneau, x, y + 22, mot(cle), 24, Charte.IVOIRE, largeur - x - 70, "SanteMot_" + cle, true)
	# Blessure (commotion comprise) : la flèche ouvre la fenêtre détaillée (silhouette, retour, jauges).
	if cle in ["bles", "comm"] and _nombre(joueur.get("injury")) > 0:
		var fleche := Kit.lien(panneau, Rect2(largeur - 18, y - 4, 0, 40), "→", func(): detail(app, id), "SanteDetail", 28, true)
		fleche.accessibility_name = "Détail de la blessure"
	y += maxf(36.0, tete.size.y / C.density + 12.0)
	match cle:
		"bles":
			var d := _dossier(app, id)
			var origine := str(d.get("cause", joueur.get("injuryCause", "")) if d.get("cause") != null else "")
			var depuis := str(d.get("date", "") if d.get("date") != null else "")
			var type := str(preload("res://ui/club_mail.gd").injury_label(app.model, joueur))
			y = _faits(panneau, y, largeur, [["CAUSE", str(ORIGINES.get(origine, "—")), "SanteCause"], ["TYPE", type, "SanteType"],
				["DATE", _jj_mm(depuis), "SanteDate"], ["RETOUR", _jj_mm(retour_blesse(app, joueur)), "SanteRetour"]])
		"comm": y = _commotion(app, panneau, joueur, y, largeur)
		"susp":
			var matchs := int(_nombre(joueur.get("suspension")))
			y = _faits(panneau, y, largeur, [["MATCHS RESTANTS", str(matchs), "SanteMatchs"], ["RETOUR", _jj_mm(retour_suspension(app, matchs)), "SanteRetour"]])
		"sel": y = _faits(panneau, y, largeur, [["RETOUR", _jj_mm(_retour_selection(app, id)), "SanteRetour"]])
		_:
			y = _raisons(app, panneau, joueur, y, largeur)
	return y

static func _texte(parent: Control, x: float, ligne: float, valeur: String, taille_: int, couleur: Color, largeur: float, nom: String, titre: bool = false) -> Label:
	var l := D.text(parent, x, ligne, valeur, taille_, couleur, 700, largeur, HORIZONTAL_ALIGNMENT_LEFT, true)
	if titre: l.add_theme_font_override("font", Charte.TITRE_GRAS)
	if not nom.is_empty(): l.name = nom
	return l

## Faits courts en deux colonnes : libellé puis valeur.
static func _faits(parent: Control, y: float, largeur: float, tous: Array) -> float:
	# Une donnée inconnue (« — ») n'est pas affichée.
	var faits := tous.filter(func(f: Array): return str(f[1]) != "—")
	var colonne := (largeur - 36.0) / 2.0
	for i in faits.size():
		var x := 18.0 + (i % 2) * colonne
		var base := y + (i / 2) * 62.0
		_texte(parent, x, base + 18, str(faits[i][0]), 16, Charte.IVOIRE_2, colonne - 8, "")
		_texte(parent, x, base + 48, str(faits[i][1]), 26, Charte.IVOIRE, colonne - 8, str(faits[i][2]), true)
	return y + ceili(faits.size() / 2.0) * 62.0 + 4.0

## Raisons du risque en icônes (une tuile par raison vraie, mot court dessous).
static func _raisons(app: Control, parent: Control, joueur: Dictionary, y: float, largeur: float) -> float:
	var risque := _risque(app, str(joueur.get("id", "")))
	var raisons: Dictionary = risque.get("raisons", {}) if risque.get("raisons") is Dictionary else {}
	var cles: Array = RAISONS.keys().filter(func(k: String): return bool(raisons.get(k, false)))
	var liste := etats(app, joueur)
	if "fat" in liste and "condition" not in cles: cles.push_front("condition")
	if "rep" in liste and "retour" not in cles: cles.append("retour")
	var bloc := Control.new()
	bloc.name = "SanteRaisons"
	bloc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bloc)
	if cles.is_empty(): return y
	var l := (largeur - 36.0) / 4.0
	D.place(bloc, Rect2(18, y, largeur - 36.0, 80))
	var couleur: Color = ETATS[liste[0]][2]
	for i in cles.size():
		var raison: Array = RAISONS[cles[i]]
		var tuile := D.rect(bloc, Rect2(i * l + 3, 0, l - 6, 76), Charte.PANNEAU_3, Charte.RAYON_PETIT)
		tuile.name = "SanteRaison_" + str(cles[i])
		tuile.tooltip_text = str(raison[1])
		var image := C.icon_texture(str(raison[0]), couleur)
		if image == null: image = C.icon_texture("warning", couleur)
		var icone := TextureRect.new()
		icone.texture = image
		icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tuile.add_child(icone)
		D.place(icone, Rect2((l - 6) / 2.0 - 16, 8, 32, 32))
		D.text(tuile, (l - 6) / 2.0, 64, str(raison[1]), 16, Charte.IVOIRE, 700, l - 10, HORIZONTAL_ALIGNMENT_CENTER, true)
	return y + 84.0

## Protocole commotion : les trois HIA, les six étapes et le retour.
static func _commotion(app: Control, parent: Control, joueur: Dictionary, y: float, largeur: float) -> float:
	var d := _dossier(app, str(joueur.get("id", "")))
	var prot: Dictionary = d.get("commotion", {}) if d.get("commotion") is Dictionary else {}
	if prot.is_empty():
		return _faits(parent, y, largeur, [["RETOUR", _jj_mm(retour_blesse(app, joueur)), "SanteRetour"]])
	var l := (largeur - 36.0) / 3.0
	var hia: Array = prot.get("hia", [])
	for i in mini(3, hia.size()):
		var h: Dictionary = hia[i]
		var fait := bool(h.get("fait", false))
		var tuile := D.rect(parent, Rect2(18 + i * l + 3, y, l - 6, 34), Color(Charte.CONDITION, .2) if fait else Charte.PANNEAU_3, Charte.RAYON_PETIT)
		tuile.name = "SanteHIA%d" % (i + 1)
		D.text(tuile, (l - 6) / 2.0, 24, "%sHIA %d · %s" % ["✓ " if fait else "", i + 1, _jj_mm(str(h.get("date", "")))], 18, Charte.CONDITION if fait else Charte.IVOIRE_2, 700, l - 10, HORIZONTAL_ALIGNMENT_CENTER, true)
	y += 46.0
	var etapes: Array = prot.get("etapes", [])
	var etape := int(_nombre(prot.get("etape")))
	var l6 := (largeur - 36.0) / 6.0
	for i in mini(6, etapes.size()):
		var courante := i + 1 == etape
		var barre := D.rect(parent, Rect2(18 + i * l6 + 2, y + (0 if courante else 3), l6 - 4, 16 if courante else 10),
			Charte.INTENSIF if courante else (Charte.CONDITION if i + 1 < etape else Charte.PANNEAU_3), 4)
		barre.name = "SanteEtape%d" % (i + 1)
		barre.mouse_filter = Control.MOUSE_FILTER_PASS
		barre.tooltip_text = "%d · %s · %s" % [i + 1, str(etapes[i].get("nom", "")), _jj_mm(str(etapes[i].get("debut", "")))]
	y += 26.0
	if etape >= 1 and etape <= etapes.size():
		_texte(parent, 18, y + 26, "%d · %s" % [etape, str(etapes[etape - 1].get("nom", ""))], 24, Charte.INTENSIF, largeur - 36, "SanteEtapeCourante", true)
		y += 38.0
	var possible: Variant = prot.get("possible")
	var faits: Array = [["RETOUR", _jj_mm(retour_blesse(app, joueur)), "SanteRetour"]]
	if possible is String: faits.append(["POSSIBLE", _jj_mm(possible), "SantePossible"])
	return _faits(parent, y, largeur, faits)

## Fond transparent de la petite fenêtre : un clic ailleurs ou Échap la ferme ; un changement d'écran aussi.
class Voile extends Control:
	var app: Control
	var route := ""
	func _ready() -> void:
		route = str(app.route)
	func _process(_delta: float) -> void:
		if str(app.route) != route: load("res://ui/pastilles_sante.gd").fermer(app)
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			accept_event()
			load("res://ui/pastilles_sante.gd").fermer(app)
	func _input(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			load("res://ui/pastilles_sante.gd").fermer(app)
