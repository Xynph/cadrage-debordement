extends Control
## Scène d'adieux d'un cadre (maquette « adieux », 07/12/2026), plein écran, ouverte par le bouton « Les adieux » de Club ›
## Histoire › Légendes ou du courrier « Les adieux de … » (club_mail.gd). Données : une entrée de model.legendesClub.scenes. Le calque avale
## la souris et le clavier ; la scène étant montrée d'un seul tenant, on en sort par « Au Panthéon », « Saluer » ou Échap.
## Clic sur le visage d'un joueur de l'effectif : sa mini-fiche (petite fenêtre), sans quitter la scène.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/game_skin.gd")
const V = preload("res://ui/immersive08/histoire_visuels.gd")
const Carte = preload("res://ui/carte_joueur_survol.gd")
const NOM := "ClubFarewellStage"
const LIBRES := [KEY_TAB, KEY_BACKTAB, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
const BLEU := Color("5cb0f0")
const VERT := Color("5fd07e")
const OCRE := Color("e8bd4f")
const VIOLET := Color("b08cff")

var app: Control
var scene: Dictionary

## Chargé à l'usage : histoire_legendes précharge ce script.
static func _page() -> Script:
	return load("res://ui/immersive08/histoire_legendes.gd")

## La scène de ce joueur, tant que la saison dure ({} sinon).
static func scene_de(model: Dictionary, joueur: String) -> Dictionary:
	var legendes: Variant = model.get("legendesClub")
	if not legendes is Dictionary: return {}
	for s: Variant in legendes.get("scenes", []):
		if s is Dictionary and s.get("joueur") is Dictionary and str(s.joueur.get("id", "")) == joueur: return s
	return {}

## Prépare Club › Histoire › Légendes (la route « Club » reste à ouvrir).
static func viser_legendes(application: Control) -> void:
	application.management_ui[load("res://ui/immersive08/club_socle.gd").KEY] = "history"
	application.management_ui.club_tab = 1
	application.management_ui.erase("club_page")
	application.management_ui[_page().Records.KEY] = "legendes"

static func ouvrir(application: Control, donnees: Dictionary) -> void:
	var ancien := application.get_node_or_null(NOM)
	if ancien != null: return
	# Joueur qui a compté avec le manager : la haie d'honneur et le maillot (hommage_retraite.gd).
	var Hommage: Script = load("res://ui/immersive08/hommage_retraite.gd")
	if Hommage.convient(donnees):
		Hommage.ouvrir(application, donnees)
		return
	var ecran: Control = load("res://ui/immersive08/histoire_adieux.gd").new()
	ecran.name = NOM
	ecran.app = application
	ecran.scene = donnees
	application.add_child(ecran)
	ecran.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ecran.rendre()
	ecran.resized.connect(ecran.rendre)

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 90  # sous la mini-fiche (100), au-dessus de toute la page
	preload("res://ui/petite_fenetre.gd").rendre_muet(self)

func _input(event: InputEvent) -> void:
	var touche := event as InputEventKey
	if touche == null or not touche.pressed: return
	var fenetre := get_viewport()
	var code: int = touche.keycode if touche.keycode != 0 else touche.physical_keycode
	if code == KEY_ESCAPE:
		fenetre.set_input_as_handled()
		if Carte.actuelle(app) != null: Carte.cacher(app)
		else: fermer()
	elif not (code in LIBRES) or touche.ctrl_pressed or touche.alt_pressed:
		fenetre.set_input_as_handled()

func _unhandled_key_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()

func fermer() -> void:
	Carte.cacher(app)
	var retour := app.find_child("ClubHistorySub_legendes", true, false) as Button
	get_parent().remove_child(self)
	queue_free()
	if retour != null and retour.is_visible_in_tree(): retour.grab_focus()

func au_pantheon() -> void:
	var application := app
	application.management_ui[_page().SURLIGNE] = str(scene.get("joueur", {}).get("id", ""))
	fermer()
	# Ouverte depuis le courrier : on rejoint Club › Histoire › Légendes.
	if application.find_child("ClubHistorySub_legendes", true, false) != null:
		application._render()
		return
	viser_legendes(application)
	application._navigate("Club")

func rendre() -> void:
	for enfant: Node in get_children():
		remove_child(enfant)
		enfant.queue_free()
	var ecran := get_viewport_rect().size
	var avant := C.density
	C.configure(ecran.y, ecran.x)
	_dessiner(ecran)
	C.density = avant

func _dessiner(ecran: Vector2) -> void:
	var Page := _page()
	var club: Dictionary = app.model.get("club", {})
	var joueur: Dictionary = scene.get("joueur", {})
	var toi: bool = Page.avec_toi(joueur)
	var rose: Color = Page.Records.ROSE if toi else Page.Records.GRIS
	var base := ColorRect.new()
	base.color = Charte.NOIR_PANNEAU
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(base)
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var photo := G.club_picture(club, "stadium", false)
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	photo.custom_minimum_size = Vector2.ZERO
	photo.tooltip_text = ""
	add_child(photo)
	photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var degrade := Gradient.new()
	degrade.offsets = PackedFloat32Array([0.0, .55, 1.0])
	degrade.colors = PackedColorArray([Color(Charte.NOIR_PANNEAU, .62), Color(Charte.NOIR_PANNEAU, .80), Color(Charte.NOIR_PANNEAU, .96)])
	var texture := GradientTexture2D.new()
	texture.gradient = degrade
	texture.fill_from = Vector2.ZERO
	texture.fill_to = Vector2(0, 1)
	var voile := TextureRect.new()
	voile.texture = texture
	voile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(voile)
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Gabarit 2560 × 1440, centré quand la fenêtre n'a pas ces proportions.
	var toile := Control.new()
	toile.name = "ClubFarewellCanvas"
	toile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(toile)
	toile.size = Vector2(2560, 1440) * C.density
	toile.position = ((ecran - toile.size) / 2.0).max(Vector2.ZERO)
	var milieu := 1280.0

	var sur := "DERNIER MATCH · " + ("RETRAITE" if str(scene.get("motif", "")) == "retraite" else "FIN DE CONTRAT")
	var l := V.largeur_texte(sur, 30, 800) + 6
	V.trait_svg(toile, Rect2(milieu - l / 2.0 - 25, 56, 34, 34), Page.MEDAILLE, OCRE)
	V.ecrire(toile, milieu - l / 2.0 + 25, 84, sur, 30, OCRE, 800, l).name = "ClubFarewellKind"

	var cote := 292.0
	var rond := Rect2(milieu - cote / 2.0, 150, cote, cote)
	D.rect(toile, rond.grow(8), rose, 999)
	Page.portrait(app, toile, rond, joueur, rose, 8)
	var id := str(joueur.get("id", ""))
	if not V._joueur(app, joueur.get("id")).is_empty():
		var visage := V.zone_cliquable(toile, rond, "ClubFarewellFace", str(joueur.get("nom", "")), 999)
		visage.tooltip_text = ""
		visage.pressed.connect(func(): Carte.montrer(app, id, "squad", visage))

	var nom := str(joueur.get("nom", "–")).to_upper()
	var t := V.taille_pour(nom, 124, 2300, 800, 60)
	V.ecrire(toile, 0, 580, nom, t, Charte.IVOIRE, 800, 2560, HORIZONTAL_ALIGNMENT_CENTER).name = "ClubFarewellName"

	# Poste, âge, années ; capitanats et titres quand il y en a.
	var infos: Array[String] = []
	if joueur.get("poste") != null: infos.append(str(joueur.poste))
	if joueur.get("age") != null: infos.append("%d ans" % int(joueur.age))
	if joueur.get("periode") != null: infos.append(str(joueur.periode))
	var texte := " · ".join(infos)
	var tw := V.largeur_texte(texte, 32) + 6
	var puces: Array = []
	if int(joueur.get("capitaine", 0)) > 0:
		var n := int(joueur.capitaine)
		puces.append(["Capitaine %d saison%s" % [n, "s" if n > 1 else ""], "shield", "ClubFarewellCaptain"])
	if joueur.get("titres") != null and int(joueur.titres) > 0:
		var n := int(joueur.titres)
		puces.append(["%d titre%s" % [n, "s" if n > 1 else ""], "trophy", "ClubFarewellTitles"])
	var total := 54.0 + tw
	for p: Array in puces: total += V.largeur_texte(str(p[0]), 22) + 22 + 8 + 28 + 14
	var x := milieu - total / 2.0
	_ecusson(toile, club, Rect2(x, 630, 40, 40))
	V.ecrire(toile, x + 54, 662, texte, 32, Charte.IVOIRE, 700, tw).name = "ClubFarewellIdentity"
	x += 54 + tw
	for p: Array in puces:
		var w := V.largeur_texte(str(p[0]), 22) + 22 + 8 + 28
		V.puce(toile, x + 14 + w / 2.0, 632, str(p[0]), Color(OCRE, .18), OCRE, str(p[1]), 22, 38, str(p[2]))
		x += w + 14

	_chiffres(toile, joueur, rose)
	_saisons(toile, scene.get("saisons", []))
	if scene.get("match") is Dictionary: _dernier(toile, club, scene.match)

	var au_pantheon_possible: bool = app.model.get("legendesClub", {}).get("pantheon", []).any(func(x_: Dictionary) -> bool: return str(x_.get("id", "")) == id)
	var largeur := 380.0 if au_pantheon_possible else 0.0
	var debut := milieu - (largeur + (22.0 + 300.0 if au_pantheon_possible else 300.0)) / 2.0
	var premier: Button = null
	if au_pantheon_possible:
		premier = _bouton(toile, Rect2(debut, 1316, 380, 82), "ClubFarewellHall", "Au Panthéon", true, au_pantheon)
		debut += 402
	var saluer := _bouton(toile, Rect2(debut, 1316, 300, 82), "ClubFarewellSalute", "Saluer", not au_pantheon_possible, fermer)
	var cible: Button = premier if premier != null else saluer
	cible.grab_focus.call_deferred()

func _ecusson(parent: Control, club: Dictionary, zone: Rect2) -> void:
	var ecusson := G.crest(club, C.px(zone.size.x), 7.5)
	ecusson.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ecusson.custom_minimum_size = Vector2.ZERO
	parent.add_child(ecusson)
	D.place(ecusson, zone)

func _chiffres(toile: Control, joueur: Dictionary, rose: Color) -> void:
	var Page := _page()
	var toi: Dictionary = joueur.get("avecToi") if joueur.get("avecToi") is Dictionary else {}
	# Saisons au club : de l'année d'arrivée à la fin de la saison en cours.
	var saisons: Variant = null
	var saison := str(app.model.get("legendesClub", {}).get("saison", ""))
	if joueur.get("de") != null and saison.length() >= 4: saisons = maxi(1, int(saison.left(4)) + 1 - int(joueur.de))
	var rang: Variant = scene.get("rangMatchs")
	var puce_rang := ""
	if rang != null: puce_rang = ("1er du club" if int(rang) == 1 else "%de du club" % int(rang))
	var cases := [["Matchs", joueur.get("matchs"), BLEU, puce_rang, rose],
		["Essais", joueur.get("essais"), VERT, _avec(toi.get("essais")), Charte.IVOIRE_2],
		["Points", joueur.get("points"), OCRE, _avec(toi.get("points")), Charte.IVOIRE_2],
		["Saisons", saisons, VIOLET, _avec(toi.get("saisons")), Charte.IVOIRE_2]]
	var w := 306.0
	var boite := D.rect(toile, Rect2(1280 - w * 2, 730, w * 4, 240), Color(Charte.NOIR_PANNEAU, .80), 26, Color(Charte.IVOIRE, .10))
	boite.name = "ClubFarewellStats"
	for i in cases.size():
		var c: Array = cases[i]
		if i > 0: D.line(boite, Vector2(i * w, 22), Vector2(i * w, 218), Color(Charte.IVOIRE, .12), 1)
		var valeur: String = Page.nombre(c[1])
		V.ecrire(boite, i * w, 94, valeur, V.taille_pour(valeur, 82, w - 30, 800), c[2] if c[1] != null else Charte.IVOIRE_3, 800, w, HORIZONTAL_ALIGNMENT_CENTER).name = "ClubFarewellValue_%d" % i
		V.ecrire(boite, i * w, 142, str(c[0]).to_upper(), 22, Charte.IVOIRE_3, 700, w, HORIZONTAL_ALIGNMENT_CENTER)
		if not str(c[3]).is_empty():
			V.puce(boite, i * w + w / 2.0, 168, str(c[3]), Color(c[4], .17), c[4], "", 22, 40, "ClubFarewellChip_%d" % i)

func _avec(v: Variant) -> String:
	return "" if v == null else "%s avec toi" % V.milliers(v)

## Une case par saison jouée avec toi : matchs, saison, trophée.
func _saisons(toile: Control, saisons: Array) -> void:
	if saisons.is_empty(): return
	var vues := saisons.slice(maxi(0, saisons.size() - 16))
	var w := minf(164.0, (2200.0 - 8.0 * (vues.size() - 1)) / vues.size())
	var x := 1280.0 - (w * vues.size() + 8.0 * (vues.size() - 1)) / 2.0
	for i in vues.size():
		var s: Dictionary = vues[i]
		var tuile := D.rect(toile, Rect2(x + i * (w + 8), 1022, w, 138), Color(Charte.NOIR_PANNEAU, .80), 16)
		tuile.name = "ClubFarewellSeason_%d" % i
		D.rect(tuile, Rect2(10, 129, w - 20, 8), _page().Records.ROSE, 999)
		if bool(s.get("titre", false)): V.picto(tuile, Rect2(w / 2.0 - 13, 14, 26, 26), "trophy", OCRE).name = "ClubFarewellSeasonTitle"
		V.ecrire(tuile, 0, 80, V.milliers(s.get("matchs")), 32, _page().Records.ROSE, 800, w, HORIZONTAL_ALIGNMENT_CENTER)
		var annees := str(s.get("saison", "")).substr(2)  # « 26-27 »
		V.ecrire(tuile, 0, 114, annees, V.taille_pour(annees, 19, w - 8), Charte.IVOIRE_2, 700, w, HORIZONTAL_ALIGNMENT_CENTER)

## Le dernier match : score, minutes jouées, affluence.
func _dernier(toile: Control, club: Dictionary, rencontre: Dictionary) -> void:
	if rencontre.is_empty(): return
	var score := "%d - %d" % [int(rencontre.get("pour", 0)), int(rencontre.get("contre", 0))]
	var adverse: Dictionary = rencontre.get("adversaire") if rencontre.get("adversaire") is Dictionary else {}
	var autre: Dictionary = {}
	if not adverse.is_empty(): autre = _page().Records.Competition._target_club(app, str(adverse.get("id", "")))
	var nom := str(adverse.get("nom")) if adverse.get("nom") != null else ""
	var sw := V.largeur_texte(score, 38, 800) + 6
	var nw := minf(520.0, V.largeur_texte(nom, 24) + 6) if not nom.is_empty() else 0.0
	var premier := 28 + 40 + 18 + sw + (18 + 40 if not autre.is_empty() else 0) + (14 + nw if nw > 0 else 0.0) + 28
	var minutes: Variant = rencontre.get("minutes")
	var affluence: Variant = rencontre.get("affluence")
	var texte_minutes := "" if minutes == null else "%d′" % int(minutes)
	var texte_affluence := "" if affluence == null else V.milliers(affluence)
	var largeurs: Array = [premier]
	for texte: String in [texte_minutes, texte_affluence]:
		if not texte.is_empty(): largeurs.append(V.largeur_texte(texte, 36, 800) + 6 + 28 + 32 + 14 + 28)
	var total := -18.0
	for w: float in largeurs: total += w + 18
	var x := 1280.0 - total / 2.0
	var y := 1196.0
	var carte := D.rect(toile, Rect2(x, y, premier, 76), Color(Charte.NOIR_PANNEAU, .86), 999)
	carte.name = "ClubFarewellMatch"
	_ecusson(carte, club, Rect2(28, 18, 40, 40))
	V.ecrire(carte, 86, 52, score, 38, Charte.IVOIRE, 800, sw).name = "ClubFarewellScore"
	var cx := 86 + sw + 18
	if not autre.is_empty():
		_ecusson(carte, autre, Rect2(cx, 18, 40, 40))
		cx += 40 + 14
	if nw > 0: V.ecrire(carte, cx, 47, nom, V.taille_pour(nom, 24, nw), Charte.IVOIRE_2, 700, nw)
	x += premier + 18
	for item: Array in [[texte_minutes, "clock", BLEU, "ClubFarewellMinutes"], [texte_affluence, "people", VIOLET, "ClubFarewellCrowd"]]:
		if str(item[0]).is_empty(): continue
		var tw := V.largeur_texte(str(item[0]), 36, 800) + 6
		var p := D.rect(toile, Rect2(x, y, tw + 102, 76), Color(Charte.NOIR_PANNEAU, .86), 999)
		p.name = str(item[3])
		V.picto(p, Rect2(24, 22, 32, 32), str(item[1]), item[2])
		V.ecrire(p, 74, 51, str(item[0]), 36, Charte.IVOIRE, 800, tw)
		x += tw + 102 + 18

func _bouton(parent: Control, zone: Rect2, id: String, texte: String, plein: bool, action: Callable) -> Button:
	var b := V.zone_cliquable(parent, zone, id, texte, 999)
	b.tooltip_text = ""
	V.styler(b, Charte.IVOIRE if plein else Color(Charte.NOIR_PANNEAU, .80), Color(Charte.IVOIRE, .2), 999, 1)
	if plein:
		var survol := b.get_theme_stylebox("hover").duplicate() as StyleBoxFlat
		survol.bg_color = Charte.IVOIRE.darkened(.08)
		for etat: String in ["hover", "pressed"]: b.add_theme_stylebox_override(etat, survol)
		var focus := b.get_theme_stylebox("focus").duplicate() as StyleBoxFlat
		focus.border_color = OCRE
		focus.set_border_width_all(maxi(2, C.px(5)))
		b.add_theme_stylebox_override("focus", focus)
	var encre := Charte.PANNEAU if plein else Charte.IVOIRE
	var l := V.largeur_texte(texte, 32) + 6
	var x := (zone.size.x - l - 46) / 2.0
	V.trait_svg(b, Rect2(x, zone.size.y / 2.0 - 16, 32, 32), _page().MEDAILLE if id == "ClubFarewellHall" else "M7 12V6a1.5 1.5 0 0 1 3 0v5V4.5a1.5 1.5 0 0 1 3 0V11V5.500a1.5 1.5 0 0 1 3 0V12v-3a1.5 1.5 0 0 1 3 0v5c0 4-2.5 7-6.500 7S8 19 6 16l-2.5-3.5c-1-1.5 1-3 2.2-1.600L7 12.500", encre)
	V.ecrire(b, x + 46, zone.size.y / 2.0 + 12, texte, 32, encre, 700, l)
	b.pressed.connect(action)
	return b
