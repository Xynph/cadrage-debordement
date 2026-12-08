extends Control
## Semaine de doublon (choix de Léo du 08/12/2026 : maquette A) : terrain à trous au départ des internationaux
## (cliqué-déposé ou « Placer »), puis retour de sélection (minutes, état, XV / banc / repos). Ouvert par le courrier de
## doublon, le courrier de retour et « ACTION À FAIRE » ; aucune entrée de menu. Affichage seul : le moteur
## (`clubLife.semaineDoublon`, native/engine/semaine-doublon.cjs) décide, les clics envoient ses commandes.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Selection = preload("res://ui/immersive08/tactics_selection.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Identity = preload("res://ui/player_identity.gd")
const G = preload("res://ui/game_skin.gd")

const ROUTE := "Doublon"
const HAUTEUR := 1305.0
const HAUTEUR_COMPACTE := 1270.0
const LARGEUR := 2200.0
const TERRAIN_L := 960.0
const DROITE := 982.0
const DROITE_L := 1218.0
const HAUT := 210.0

const VERT := Color("5fdc8c")
const ORANGE := Color("ffab2e")
const ROUGE := Color("ff6a5c")
const BLEU := Color("5fb2ff")
const JAUNE := Color("ffd21e")
const VIOLET := Color("b99aff")
const FOND := Color("0b1517")
const FOND_2 := Color("111e20")
const FOND_TETE := Color("13241f")
const FOND_CHOISI := Color("2b2a17")
const PELOUSE := Color("1f4a2e")

## Centre de chaque numéro sur la pelouse (unités d'un terrain de 960 × 1109, maquette A).
const PLACES := {1: Vector2(247, 117), 2: Vector2(500, 117), 3: Vector2(753, 117), 4: Vector2(373, 264), 5: Vector2(627, 264),
	6: Vector2(193, 404), 8: Vector2(500, 417), 7: Vector2(807, 404), 9: Vector2(373, 551), 10: Vector2(620, 617),
	11: Vector2(180, 777), 12: Vector2(393, 751), 13: Vector2(620, 777), 14: Vector2(820, 844), 15: Vector2(447, 924)}
const LIGNES := [[0, 1, 2], [3, 4], [5, 6, 7], [8, 9], [10, 11, 12, 13, 14]]
const NOMS_LIGNES := ["1re ligne", "2e ligne", "3e ligne", "Charnière", "Trois-quarts"]
const JOURS := ["DIM.", "LUN.", "MAR.", "MER.", "JEU.", "VEN.", "SAM."]
const MOIS := ["JANV.", "FÉVR.", "MARS", "AVR.", "MAI", "JUIN", "JUIL.", "AOÛT", "SEPT.", "OCT.", "NOV.", "DÉC."]

var app: Control
var sd: Dictionary
var etat: Dictionary
var h := HAUTEUR

# --- Ouverture -------------------------------------------------------------------------------------------------------

static func donnees(model: Dictionary) -> Dictionary:
	var vie: Variant = model.get("clubLife")
	var d: Variant = vie.get("semaineDoublon") if vie is Dictionary else null
	return d if d is Dictionary and d.get("available", false) else {}

## Vrai quand il y a quelque chose à montrer : des absents à relayer ou des internationaux qui rentrent.
static func utile(model: Dictionary) -> bool:
	var d := donnees(model)
	return not d.is_empty() and (not (d.get("absents", []) as Array).is_empty() or not (d.get("retours", []) as Array).is_empty())

## Ouvre l'écran ; `vue` : "depart", "retour" ou "" (le moteur dit laquelle presse).
static func open(owner_app: Control, vue: String = "") -> void:
	if donnees(owner_app.model).is_empty(): return
	owner_app.management_ui.doublon = {"vue": vue, "cible": "", "filtre": 0}
	owner_app._navigate(ROUTE)

static func build(owner_app: Control, canvas: Control) -> void:
	var page: Control = load("res://ui/immersive08/doublon_page.gd").new()
	page.app = owner_app
	page.h = HAUTEUR_COMPACTE if C.dense() else HAUTEUR
	page.name = "DoublonPage"
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(page)
	canvas.custom_minimum_size.y = maxf(canvas.custom_minimum_size.y, page.h * C.density)
	D.place(page, Rect2(0, 0, 2248, page.h))
	page._construire()

static func caption(owner_app: Control) -> String:
	return "Retour de sélection" if _vue(owner_app) == "retour" else "Doublon"

static func _vue(owner_app: Control) -> String:
	var d := donnees(owner_app.model)
	var absents: Array = d.get("absents", [])
	var retours: Array = d.get("retours", [])
	var voulu := str((owner_app.management_ui.get("doublon", {}) as Dictionary).get("vue", ""))
	if voulu == "retour" and not retours.is_empty(): return "retour"
	if voulu == "depart" and not absents.is_empty(): return "depart"
	var arret: Variant = d.get("arret")
	if arret is Dictionary and str(arret.get("raison", "")) == "retour": return "retour"
	return "retour" if absents.is_empty() and not retours.is_empty() else "depart"

func _construire() -> void:
	sd = donnees(app.model)
	if not app.management_ui.get("doublon") is Dictionary: app.management_ui.doublon = {"vue": "", "cible": "", "filtre": 0}
	etat = app.management_ui.doublon
	var retour := _vue(app) == "retour"
	var titre := Kit.titre_page(self, 0, 52, "Retour de sélection" if retour else "Semaine de doublon", 58, 1050)
	titre.name = "DoublonTitre"
	if sd.is_empty() or ((sd.get("retours", []) as Array).is_empty() and (sd.get("absents", []) as Array).is_empty()):
		_vide()
		return
	_entete(retour)
	_frise(retour)
	if retour: _retour()
	else: _depart()

func _vide() -> void:
	var fond := D.rect(self, Rect2(0, HAUT - 80, LARGEUR, 200), FOND, 24)
	fond.name = "DoublonVide"
	D.text(fond, LARGEUR / 2.0, 112, "Aucun absent", 34, Charte.IVOIRE_2, 700, LARGEUR, HORIZONTAL_ALIGNMENT_CENTER)

# --- Lectures --------------------------------------------------------------------------------------------------------

func _joueur(id: String) -> Dictionary:
	return Selection.player(app.model, id)

func _court(id: String) -> String:
	return Kit.casse(str(_joueur(id).get("name", "")), true)

static func _date(iso: String, jour: bool = true) -> String:
	if iso.length() < 10: return ""
	var d := Time.get_datetime_dict_from_datetime_string(iso.substr(0, 10) + "T12:00:00", true)
	var texte := "%d %s" % [int(d.day), MOIS[int(d.month) - 1]]
	return JOURS[int(d.weekday)] + " " + texte if jour else "%02d/%02d" % [int(d.day), int(d.month)]

func _drapeau_code(nation: String) -> String:
	var international: Variant = app.model.get("international")
	if international is Dictionary:
		for equipe: Variant in international.get("teams", []):
			if equipe is Dictionary and str(equipe.get("id", "")) == nation: return str(equipe.get("flagCode", "")).to_lower()
	return ""

func _drapeau(parent: Control, zone: Rect2, nation: String) -> void:
	var texture := Identity.flag_texture(_drapeau_code(nation))
	if texture == null: return
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	D.place(image, zone)

func _visage(parent: Control, zone: Rect2, p: Dictionary, anneau: Color = Color.TRANSPARENT, gris: bool = false) -> Control:
	var cadre := D.rect(parent, zone, Color("2b3d3a"), 999)
	cadre.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var image: TextureRect = G.portrait_lazy(int(p.get("portraitIndex", 0)), C.px(zone.size.x), p)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.custom_minimum_size = Vector2.ZERO
	cadre.add_child(image)
	D.place(image, Rect2(-zone.size.x * .04, 0, zone.size.x * 1.08, zone.size.y * 1.12))
	if gris: cadre.modulate = Color(.62, .66, .66, .8)
	if anneau.a > 0.0:
		var bague := D.rect(parent, zone, Color.TRANSPARENT, 999, anneau)
		(bague.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(2, C.px(4)))
	return cadre

func _note(parent: Control, x: float, centre: float, p: Dictionary, slot: int, taille: float = 34) -> void:
	if p.is_empty(): return
	var l: Dictionary = Selection.lettre(app.model, p, slot) if slot >= 0 and slot < 15 else Selection.lettre_principale(app.model, p)
	Notation.pastille_note(parent, x, centre, l, taille)

static func _condition(p: Dictionary) -> int:
	var v: Variant = p.get("condition", 100)
	return roundi(float(v)) if v is float or v is int else 100

static func _teinte_condition(v: int) -> Color:
	return VERT if v >= 85 else (ORANGE if v >= 70 else ROUGE)

func _jauge(parent: Control, x: float, centre: float, v: int, large: float, teinte: Color) -> void:
	D.rect(parent, Rect2(x, centre - 5, large, 10), Charte.PANNEAU_3, 5)
	D.rect(parent, Rect2(x, centre - 5, large * clampf(v / 100.0, 0.0, 1.0), 10), teinte, 5)
	D.text(parent, x + large + 12, centre + 8, "%d %%" % v, 22, teinte, 800, 80)

## Trois barres : risque de blessure du joueur, sans chiffre.
func _risque(parent: Control, x: float, centre: float, p: Dictionary) -> void:
	var r: Variant = p.get("risqueBlessure")
	if not (r is float or r is int): return
	var niveau := 1 if float(r) < 3.0 else (2 if float(r) < 6.0 else 3)
	var teinte: Color = [VERT, ORANGE, ROUGE][niveau - 1]
	for i in 3:
		var haut := 12.0 + i * 7.0
		D.rect(parent, Rect2(x + i * 11.0, centre + 13 - haut, 7, haut), teinte if i < niveau else Charte.PANNEAU_3, 2)

func _pastille(parent: Control, x: float, centre: float, texte: String, teinte: Color, plein: bool = false, large: float = 0.0, taille: int = 19) -> float:
	var l := large if large > 0.0 else Kit.largeur(texte, taille) + 22.0
	var fond := D.rect(parent, Rect2(x, centre - 17, l, 34), teinte if plein else Color(teinte, .17), 8)
	D.text(fond, l / 2.0, 17 + taille * .36, texte, taille, FOND if plein else teinte, 800, l, HORIZONTAL_ALIGNMENT_CENTER)
	return l

func _zone(parent: Control, zone: Rect2, action: Callable, id: String, nom: String, fond: Color = Color.TRANSPARENT) -> Selection.PlayerButton:
	var bouton := Selection.PlayerButton.new()
	bouton.name = id
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.accessibility_name = nom
	var normal := Charte.sans_ombre(C.box(fond, Color.TRANSPARENT, Charte.RAYON_PETIT, 0))
	var survol := Charte.sans_ombre(C.box(Charte.PANNEAU_3 if fond.a > 0.0 else Color(1, 1, 1, .09), Color.TRANSPARENT, Charte.RAYON_PETIT, 0))
	var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_PETIT, 0)
	focus.set_border_width_all(2)
	for e in ["normal", "pressed", "disabled"]: bouton.add_theme_stylebox_override(e, normal)
	bouton.add_theme_stylebox_override("hover", survol)
	bouton.add_theme_stylebox_override("hover_pressed", survol)
	bouton.add_theme_stylebox_override("focus", focus)
	parent.add_child(bouton)
	D.place(bouton, zone)
	if action.is_valid(): bouton.pressed.connect(action)
	return bouton

func _pilule(zone: Rect2, texte: String, action: Callable, id: String, teinte: Color = Color.TRANSPARENT, parent: Control = null, taille: int = 21) -> Button:
	var bouton := Kit.bouton_ivoire(self if parent == null else parent, zone, texte, action, id)
	bouton.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(taille)))
	if teinte.a > 0.0:
		var plein := C.box(teinte, Color.TRANSPARENT, Charte.RAYON_PILULE, 10)
		for e in ["normal", "hover", "pressed", "hover_pressed"]: bouton.add_theme_stylebox_override(e, plein)
		for e in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: bouton.add_theme_color_override(e, FOND)
	bouton.disabled = bool(app.waiting)
	return bouton

func _fiche(id: String) -> void:
	app.navigation_controller.open_entity({"kind": "player", "id": id})

func _commande(nom: String, charge: Dictionary) -> void:
	if app.waiting: return
	app._command(nom, charge, ROUTE)

func _redessiner() -> void:
	app._render(false)

# --- En-tête et frise ------------------------------------------------------------------------------------------------

func _entete(retour: bool) -> void:
	var retours: Array = sd.get("retours", [])
	var fenetre: Array = sd.get("fenetre", [])
	var x := 0.0
	if retour:
		x += _pastille(self, x, 89, "%d INTERNATIONAUX" % retours.size() if retours.size() > 1 else "1 INTERNATIONAL", BLEU) + 12.0
		for s: Variant in fenetre:
			if s is Dictionary and s.get("retour", false) and s.get("adversaire") != null:
				_pastille(self, x, 89, _date(str(s.date)) + " · " + str(s.adversaire).to_upper(), Charte.IVOIRE_2)
	else:
		var journee: Variant = sd.get("journee")
		if journee is float or journee is int: x += _pastille(self, x, 89, "J%d" % int(journee), BLEU) + 12.0
		if sd.get("date") != null: _pastille(self, x, 89, _date(str(sd.date)) + " · " + str(sd.get("adversaire", "")).to_upper(), Charte.IVOIRE_2)
	var tuiles: Array = _tuiles_retour() if retour else _tuiles_depart()
	var larges := [198.0, 198.0, 240.0, 212.0, 226.0]
	var gauche := 1086.0
	for i in tuiles.size():
		var t: Array = tuiles[i]
		var fond := D.rect(self, Rect2(gauche, 0, larges[i], 96), FOND, 20)
		fond.name = "DoublonTuile%d" % i
		D.text(fond, 20, 29, str(t[0]), 17, Charte.IVOIRE_3, 700, larges[i] - 26)
		var valeur := str(t[1])
		D.text(fond, 20, 79, valeur, 44, t[3], 800, larges[i] - 26)
		if not str(t[2]).is_empty(): D.text(fond, 28 + Kit.largeur(valeur, 44), 79, str(t[2]), 22, Charte.IVOIRE_2, 700, larges[i] - 34 - Kit.largeur(valeur, 44))
		gauche += larges[i] + 10.0

func _absent_ids() -> Dictionary:
	var ids := {}
	for r: Variant in sd.get("absents", []): ids[str(r.id)] = true
	return ids

func _tuiles_depart() -> Array:
	var absents: Array = sd.get("absents", [])
	var ids := _absent_ids()
	# Trous du XV : place vide ou tenue par un parti.
	var trous := 0
	for k in 15:
		var tenant := str(Selection.occupant(app.model, k).get("id", ""))
		if tenant.is_empty() or ids.has(tenant): trous += 1
	var jiff_oui := {}
	var jiff: Variant = (app.model.get("clubLife", {}) as Dictionary).get("jiff")
	var cible := 0
	if jiff is Dictionary:
		cible = int(jiff.get("target", 0))
		for j: Variant in jiff.get("squad", []):
			if j.get("qualified", false): jiff_oui[str(j.id)] = true
	var nombre_jiff := 0
	var premiere := 0
	for k in 23:
		var p := Selection.occupant(app.model, k)
		if p.is_empty() or ids.has(str(p.id)): continue
		if jiff_oui.has(str(p.id)): nombre_jiff += 1
		var poste: Variant = p.get("primaryPosition")
		if (poste is float or poste is int) and int(poste) >= 1 and int(poste) <= 3: premiere += 1
	var retour := ""
	for r: Variant in absents:
		if r.get("retour") != null and str(r.retour) > retour: retour = str(r.retour)
	var tuiles := [["ABSENTS", absents.size(), "dont %d XV" % int(sd.get("titulaires", 0)), BLEU],
		["TROUS", trous, "/ 15", ROUGE if trous > 0 else VERT]]
	if jiff is Dictionary and jiff.get("applies", false):
		tuiles.append(["JIFF FEUILLE" if str(jiff.get("kind", "jiff")) == "jiff" else "FORMÉS FEUILLE", nombre_jiff, "/ %d" % cible, VERT if nombre_jiff >= cible else ORANGE])
	else:
		var sur := 0
		for k in 23:
			var p := Selection.occupant(app.model, k)
			if not p.is_empty() and not ids.has(str(p.id)): sur += 1
		tuiles.append(["FEUILLE", sur, "/ 23", VERT if sur >= 23 else ORANGE])
	tuiles.append(["1RE LIGNE", premiere, "/ 6", VERT if premiere >= 6 else ORANGE])
	tuiles.append(["RETOUR", _date(retour, false), "", Charte.IVOIRE])
	return tuiles

func _tuiles_retour() -> Array:
	var n := {"frais": 0, "entame": 0, "use": 0, "blesse": 0}
	var minutes := 0
	for r: Variant in sd.get("retours", []):
		if n.has(str(r.etat)): n[str(r.etat)] += 1
		minutes += int(r.get("minutes", 0))
	var total := str(minutes) if minutes < 1000 else "%d %03d" % [minutes / 1000, minutes % 1000]
	return [["FRAIS", n.frais, "", VERT], ["ENTAMÉS", n.entame, "", ORANGE], ["USÉS", n.use, "", ROUGE],
		["BLESSÉS", n.blesse, "", ROUGE if n.blesse > 0 else Charte.IVOIRE], ["MINUTES", total, "", Charte.IVOIRE]]

func _frise(retour: bool) -> void:
	var semaines: Array = sd.get("fenetre", [])
	if not semaines.is_empty():
		var l := minf(298.0, (1520.0 - 10.0 * semaines.size()) / semaines.size())
		for i in semaines.size():
			var s: Dictionary = semaines[i]
			var fin: bool = s.get("retour", false)
			var actif: bool = fin if retour else (not fin and s.get("fixtureId") != null and s.get("fixtureId") == sd.get("fixtureId"))
			var action := Callable()
			if fin and not retour and not (sd.get("retours", []) as Array).is_empty():
				action = func(): etat.vue = "retour"; _redessiner()
			elif not fin and retour and s.get("fixtureId") != null and s.get("fixtureId") == sd.get("fixtureId"):
				action = func(): etat.vue = "depart"; _redessiner()
			var carte := _zone(self, Rect2(i * (l + 10.0), 114, l, 78), action, "DoublonSemaine%d" % i, _date(str(s.date)), FOND)
			if not action.is_valid(): carte.mouse_default_cursor_shape = Control.CURSOR_ARROW
			if actif:
				var contour := D.rect(carte, Rect2(0, 0, l, 78), Color.TRANSPARENT, Charte.RAYON_PETIT, Charte.IVOIRE)
				(contour.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(2, C.px(3)))
			D.text(carte, 16, 33, _date(str(s.date)), 23, Charte.IVOIRE, 800, l - 110)
			var sous := "RETOUR" if fin else ("PAS DE MATCH" if s.get("adversaire") == null else str(s.adversaire).to_upper())
			D.text(carte, 16, 63, sous, 17, VERT if fin else Charte.IVOIRE_2, 600, l - 28)
			if not fin:
				var texte := "%d ABS." % int(s.get("absents", 0))
				var large := Kit.largeur(texte, 18) + 18.0
				_pastille(carte, l - large - 10.0, 27, texte, BLEU if s.get("fixtureId") != null else Charte.IVOIRE_3, s.get("fixtureId") != null, large, 18)
	if retour:
		var attente := false
		for r: Variant in sd.get("retours", []):
			if r.get("choix") == null: attente = true
		if attente: _pilule(Rect2(LARGEUR - 280, 127, 280, 52), "Suivre le staff", func(): _commande("doublon_retour", {"staff": true}), "DoublonSuivreStaff", Charte.IVOIRE)
	elif sd.get("fixtureId") != null:
		var modes := [["Staff", "staff", 150.0], ["Les plus frais", "frais", 228.0], ["Les jeunes", "jeunes", 186.0]]
		var x := LARGEUR - 150.0 - 228.0 - 186.0 - 16.0
		for m: Array in modes:
			var id := str(sd.fixtureId)
			var mode := str(m[1])
			_pilule(Rect2(x, 127, m[2], 52), m[0], func(): _commande("doublon_staff", {"fixtureId": id, "mode": mode}), "DoublonMode_" + mode, Charte.IVOIRE if mode == "staff" else Color.TRANSPARENT)
			x += float(m[2]) + 8.0

# --- Terrain ---------------------------------------------------------------------------------------------------------

func _pelouse() -> Control:
	var haut := h - HAUT - 10.0
	var fond := D.rect(self, Rect2(0, HAUT, TERRAIN_L, haut), PELOUSE, 8, Color("9fb3a3"))
	fond.name = "DoublonTerrain"
	var f := haut / 1109.0
	var rang := 0
	for y: float in [173.0, 347.0, 555.0, 763.0, 933.0]:
		if rang % 2 == 0:
			var x := 4.0
			while x < TERRAIN_L - 20.0:
				D.rect(fond, Rect2(x, y * f, 16, 2.5), Color(.82, .88, .82, .35), 0)
				x += 26.0
		else:
			D.rect(fond, Rect2(4, y * f, TERRAIN_L - 8, 2.5), Color(.82, .88, .82, .35), 0)
		rang += 1
	return fond

## Carte d'une place : portrait cerclé, numéro, plaque du nom et sa ligne du bas.
func _carte(terrain: Control, slot: int, action: Callable) -> Selection.PlayerButton:
	var f := (h - HAUT - 10.0) / 1109.0
	var centre: Vector2 = PLACES[slot + 1]
	var bouton := _zone(terrain, Rect2(centre.x - 83, centre.y * f - 69, 166, 138), action, "DoublonPlace%02d" % (slot + 1), "Poste n° %d" % (slot + 1))
	return bouton

func _plaque(carte: Control, nom: String, bord: Color) -> Panel:
	var plaque := D.rect(carte, Rect2(1, 79, 164, 58), FOND, 12, bord)
	(plaque.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(1, C.px(3)) if bord.a > 0.0 else 0)
	var taille := 22
	while taille > 15 and Kit.largeur(nom, taille) > 154.0: taille -= 1
	D.text(plaque, 82, 28, nom, taille, Charte.IVOIRE, 800, 160, HORIZONTAL_ALIGNMENT_CENTER)
	return plaque

func _numero(carte: Control, slot: int) -> void:
	var fond := D.rect(carte, Rect2(30, 58, 34, 24), Color("8d3f43"), 12)
	D.text(fond, 17, 19, str(slot + 1), 18, Charte.IVOIRE, 800, 34, HORIZONTAL_ALIGNMENT_CENTER)

func _bas_centre(plaque: Control, texte: String, teinte: Color, nation: String = "") -> void:
	var taille := 17
	var drapeau := 28.0 if not _drapeau_code(nation).is_empty() else 0.0
	while taille > 13 and Kit.largeur(texte, taille) > 152.0 - drapeau: taille -= 1
	var large := minf(Kit.largeur(texte, taille), 152.0 - drapeau)
	var x := (164.0 - large - drapeau) / 2.0
	if drapeau > 0.0: _drapeau(plaque, Rect2(x, 36, 23, 16), nation)
	D.text(plaque, x + drapeau, 50, texte, taille, teinte, 800, large + 4)

func _trou(carte: Control, teinte: Color) -> void:
	var rond := D.rect(carte, Rect2(45, 2, 76, 76), Color(teinte, .2), 999, teinte)
	(rond.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(2, C.px(4)))
	D.text(rond, 38, 53, "+", 42, teinte, 800, 76, HORIZONTAL_ALIGNMENT_CENTER)

# --- Départ : terrain à trous, absents, candidats ----------------------------------------------------------------------

func _rangee(id: String) -> Dictionary:
	for r: Variant in sd.get("absents", []):
		if str(r.id) == id: return r
	return {}

func _libre(row: Dictionary) -> bool:
	if row.get("slot") == null: return false
	var occupant := str(Selection.occupant(app.model, int(row.slot)).get("id", ""))
	return occupant.is_empty() or _absent_ids().has(occupant)

## Absent choisi : celui du clic, sinon le premier trou, sinon le premier.
func _cible() -> Dictionary:
	var row := _rangee(str(etat.get("cible", "")))
	if not row.is_empty() and row.get("slot") != null: return row
	var premier := {}
	for r: Variant in sd.get("absents", []):
		if r.get("slot") == null: continue
		if _libre(r): return r
		if premier.is_empty(): premier = r
	return premier

func _choisir(id: String) -> void:
	etat.cible = id
	etat.filtre = 0
	_redessiner()

func _placer(sortant: String, joueur: String) -> void:
	if sd.get("fixtureId") == null: return
	# Le prochain trou devient la cible après le placement.
	etat.cible = ""
	etat.filtre = 0
	_commande("doublon_relais", {"fixtureId": str(sd.fixtureId), "sortant": sortant, "playerId": joueur})

## Un candidat peut-il prendre la place de cet absent ? La première ligne et le banc gardent leurs règles.
func _posable(row: Dictionary, joueur: String) -> bool:
	if row.is_empty() or row.get("slot") == null or sd.get("fixtureId") == null: return false
	if joueur in (row.get("eligibles", []) as Array): return true
	var slot := int(row.slot)
	if slot < 3 or slot >= 15: return false
	var p := _joueur(joueur)
	return not p.is_empty() and not _absent_ids().has(joueur) and int(p.get("injury", 0)) <= 0 and int(p.get("suspension", 0)) <= 0

func _depot(bouton: Selection.PlayerButton, row: Dictionary, slot: int) -> void:
	var sortant := str(row.id)
	bouton.target_slot = slot
	bouton.accepts_payload = func(data: Variant, _to: int) -> bool:
		return data is Dictionary and data.get("kind") == "tactics_player" and _posable(row, str(data.get("player_id", "")))
	bouton.apply_payload = func(data: Variant, _to: int) -> void: _placer(sortant, str(data.get("player_id", "")))

func _depart() -> void:
	var absents: Array = sd.get("absents", [])
	var cible := _cible()
	var terrain := _pelouse()
	var ids := _absent_ids()
	var par_slot := {}
	for r: Variant in absents:
		if r.slot != null: par_slot[int(r.slot)] = r
	for slot in 15:
		var p := Selection.occupant(app.model, slot)
		var row: Dictionary = par_slot.get(slot, {})
		var present := not p.is_empty() and not ids.has(str(p.id))
		if not row.is_empty():
			var id := str(row.id)
			var carte := _carte(terrain, slot, func(): _choisir(id))
			_depot(carte, row, slot)
			var choisie: bool = not cible.is_empty() and str(cible.id) == id
			if present:
				_visage(carte, Rect2(45, 2, 76, 76), p, BLEU)
				_visage(carte, Rect2(16, 0, 40, 40), _joueur(id), FOND, true)
				_note(carte, 108, 34, p, slot)
				var plaque := _plaque(carte, _court(str(p.id)), JAUNE if choisie else BLEU)
				_bas_centre(plaque, _court(id).to_upper(), BLEU, str(row.get("nation", "")))
			else:
				var teinte := JAUNE if choisie else ROUGE
				_trou(carte, teinte)
				var plaque := _plaque(carte, _court(id), teinte)
				_bas_centre(plaque, "PARTI", Charte.IVOIRE_2, str(row.get("nation", "")))
		elif present:
			var pid := str(p.id)
			var carte := _carte(terrain, slot, func(): _fiche(pid))
			var v := _condition(p)
			_visage(carte, Rect2(45, 2, 76, 76), p, _teinte_condition(v))
			_note(carte, 108, 34, p, slot)
			var plaque := _plaque(carte, _court(pid), Color.TRANSPARENT)
			D.rect(plaque, Rect2(40, 41, 40, 8), Charte.PANNEAU_3, 4)
			D.rect(plaque, Rect2(40, 41, 40 * v / 100.0, 8), _teinte_condition(v), 4)
			D.text(plaque, 88, 51, "%d %%" % v, 17, _teinte_condition(v), 800, 60)
		else:
			var carte := _carte(terrain, slot, func(): app._navigate("Composition"))
			_trou(carte, ROUGE)
			var plaque := _plaque(carte, "Poste vide", ROUGE)
			_bas_centre(plaque, "COMPOSER", Charte.IVOIRE_2)
		_numero(terrain.get_node("DoublonPlace%02d" % (slot + 1)), slot)
	var bas := _liste_absents(absents, cible)
	_candidats(cible, bas + 18.0)

func _entete_colonnes(parent: Control, y: float, colonnes: Array) -> void:
	D.rect(parent, Rect2(0, y, DROITE_L, 42), FOND_TETE, 0)
	for c: Array in colonnes: D.text(parent, c[0], y + 28, c[1], 17, Charte.IVOIRE_3, 700, 220)

func _liste_absents(absents: Array, cible: Dictionary) -> float:
	var ligne := clampf(450.0 / maxi(1, absents.size()), 50.0, 62.0)
	var haut := 42.0 + minf(450.0, ligne * absents.size())
	var panneau := D.rect(self, Rect2(DROITE, HAUT, DROITE_L, haut), FOND, 20)
	panneau.name = "DoublonAbsents"
	panneau.mouse_filter = Control.MOUSE_FILTER_PASS
	panneau.clip_contents = true
	_entete_colonnes(panneau, 0, [[18, "N°"], [78, "PARTI"], [456, "NIV."], [552, "RETOUR"], [682, "PROTÉGÉ"], [836, "RELAIS"]])
	var liste := _defilement(panneau, Rect2(0, 42, DROITE_L, haut - 42), ligne * absents.size(), "DoublonAbsentsListe")
	var ids := _absent_ids()
	for i in absents.size():
		var r: Dictionary = absents[i]
		var id := str(r.id)
		var p := _joueur(id)
		var choisie: bool = not cible.is_empty() and str(cible.id) == id
		var slot := -1 if r.slot == null else int(r.slot)
		var action := func(): _fiche(id)
		if slot >= 0: action = func(): _choisir(id)
		var rang := _zone(liste, Rect2(0, i * ligne, DROITE_L, ligne), action, "DoublonAbsent%d" % i, str(r.name), FOND_CHOISI if choisie else (FOND_2 if i % 2 else FOND))
		if choisie: D.rect(rang, Rect2(0, 0, 4, ligne), JAUNE, 0)
		var m := ligne / 2.0
		D.text(rang, 18, m + 9, str(slot + 1) if slot >= 0 else "—", 24, Charte.IVOIRE, 800, 50)
		_visage(rang, Rect2(72, m - 22, 44, 44), p)
		_drapeau(rang, Rect2(126, m - 11, 32, 22), str(r.get("nation", "")))
		D.text(rang, 168, m + 9, _court(id), 25, Charte.IVOIRE, 700, 280)
		_note(rang, 458, m, p, slot)
		D.text(rang, 552, m + 8, _date(str(r.get("retour", "")), false) if r.get("retour") != null else "—", 23, Charte.IVOIRE, 800, 110)
		if r.get("liste33", false): _pastille(rang, 682, m, "LISTE 33", VIOLET)
		if slot < 0: continue
		var relais := Selection.occupant(app.model, slot)
		if relais.is_empty() or ids.has(str(relais.id)):
			_pastille(rang, 836, m, "LIBRE", ROUGE)
		else:
			_visage(rang, Rect2(836, m - 19, 38, 38), relais)
			D.text(rang, 884, m + 9, _court(str(relais.id)), 25, BLEU, 700, 320)
	return HAUT + haut

## Liste qui défile seule quand elle dépasse son cadre ; la page, elle, ne défile jamais.
func _defilement(parent: Control, zone: Rect2, hauteur: float, id: String) -> Control:
	var defile := ScrollContainer.new()
	defile.name = id
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defile.follow_focus = true
	parent.add_child(defile)
	D.place(defile, zone)
	var contenu := Control.new()
	contenu.custom_minimum_size = Vector2(zone.size.x - 16.0, minf(hauteur, 100000.0)) * C.density
	contenu.mouse_filter = Control.MOUSE_FILTER_PASS
	defile.add_child(contenu)
	return contenu

func _filtres(row: Dictionary) -> Array:
	var slot := int(row.slot)
	var xv := slot if slot < 15 else -1
	var ligne := "Banc"
	for i in LIGNES.size():
		if xv in (LIGNES[i] as Array): ligne = NOMS_LIGNES[i]
	var filtres := [ligne]
	if slot >= 3 and slot < 15: filtres += ["Avants" if slot < 8 else "Arrières", "Tous"]
	return filtres

func _candidats_de(row: Dictionary, filtre: int) -> Array:
	var slot := int(row.slot)
	var ids := _absent_ids()
	var occupant := str(Selection.occupant(app.model, slot).get("id", ""))
	var liste: Array = []
	for p: Variant in app.model.get("squad", []):
		if not p is Dictionary: continue
		var id := str(p.get("id", ""))
		if id == occupant or ids.has(id) or not _posable(row, id): continue
		# Un titulaire du XV reste à sa place : il n'est pas proposé comme relais.
		var ailleurs := Selection.source(app.model, id)
		if ailleurs >= 0 and ailleurs < 15: continue
		var poste := int(p.get("primaryPosition", 0))
		if filtre == 0 and id not in (row.get("eligibles", []) as Array): continue
		if filtre == 1 and ((slot < 8) != (poste >= 1 and poste <= 8)): continue
		liste.append(p)
	var rang := func(p: Dictionary) -> float:
		return Notation.rang_lettre(Selection.lettre(app.model, p, slot) if slot < 15 else Selection.lettre_principale(app.model, p))
	# Le choix du staff d'abord, puis le niveau à la place.
	var propose := str(row.get("propose", ""))
	liste.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if (str(a.id) == propose) != (str(b.id) == propose): return str(a.id) == propose
		var ra: float = rang.call(a)
		var rb: float = rang.call(b)
		return ra > rb if ra != rb else str(a.get("name", "")) < str(b.get("name", "")))
	return liste

func _candidats(row: Dictionary, y: float) -> void:
	var haut := h - y - 10.0
	var panneau := D.rect(self, Rect2(DROITE, y, DROITE_L, haut), FOND, 20)
	panneau.name = "DoublonCandidats"
	panneau.mouse_filter = Control.MOUSE_FILTER_PASS
	panneau.clip_contents = true
	if row.is_empty():
		D.text(panneau, DROITE_L / 2.0, haut / 2.0, "Aucune place à relayer", 30, Charte.IVOIRE_2, 700, DROITE_L, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var slot := int(row.slot)
	var filtres := _filtres(row)
	var filtre := clampi(int(etat.get("filtre", 0)), 0, filtres.size() - 1)
	D.rect(panneau, Rect2(0, 0, DROITE_L, 60), FOND_CHOISI, 0)
	var titre := "%s · N° %d" % [filtres[0], slot + 1]
	Kit.titre(panneau, 18, 40, titre, 30, 420)
	_pastille(panneau, 34 + Kit.largeur(titre.to_upper(), 30), 30, "%s ABSENT" % _court(str(row.id)).to_upper(), JAUNE)
	var x := DROITE_L - 14.0
	for i in range(filtres.size() - 1, -1, -1):
		var texte := str(filtres[i])
		var l := Kit.largeur(texte.to_upper(), 19) + 38.0
		x -= l
		var indice := i
		var onglet := _pilule(Rect2(x, 11, l, 38), texte, func(): etat.filtre = indice; _redessiner(), "DoublonFiltre%d" % i, Charte.IVOIRE if i == filtre else Color.TRANSPARENT, panneau, 19)
		onglet.disabled = false
		x -= 6.0
	_entete_colonnes(panneau, 60, [[18, "CANDIDAT"], [450, "NIV."], [560, "CONDITION"], [776, "RISQUE"], [890, "FORMATION"]])
	var liste := _candidats_de(row, filtre)
	var ligne := 78.0
	var contenu := _defilement(panneau, Rect2(0, 102, DROITE_L, haut - 102), ligne * liste.size(), "DoublonCandidatsListe")
	var formes := {}
	var jiff: Variant = (app.model.get("clubLife", {}) as Dictionary).get("jiff")
	if jiff is Dictionary and jiff.get("applies", false) and str(jiff.get("kind", "jiff")) == "jiff":
		for j: Variant in jiff.get("squad", []): formes[str(j.id)] = bool(j.get("jiff", false))
	for i in liste.size():
		var p: Dictionary = liste[i]
		var id := str(p.id)
		var sortant := str(row.id)
		var rang := _zone(contenu, Rect2(0, i * ligne, DROITE_L, ligne), func(): _fiche(id), "DoublonCandidat%d" % i, str(p.get("name", "")), FOND_2 if i % 2 else FOND)
		rang.set_meta("joueur", id)
		rang.drag_player = id
		rang.drag_caption = _court(id)
		rang.make_payload = func(pid: String, _de: int) -> Dictionary: return {"kind": "tactics_player", "player_id": pid}
		rang.make_preview = func() -> Control: return _apercu(p, slot)
		var m := ligne / 2.0
		for px in 2:
			for py in 3: D.rect(rang, Rect2(16 + px * 9, m - 12 + py * 9, 5, 5), Charte.IVOIRE_3, 3)
		_visage(rang, Rect2(44, m - 28, 56, 56), p)
		var nom := _court(id)
		D.text(rang, 114, m + 9, nom, 26, Charte.IVOIRE, 700, 250)
		if int(p.get("age", 30)) <= 21: _pastille(rang, 126 + minf(250, Kit.largeur(nom, 26)), m, "ESPOIR", VERT)
		_note(rang, 452, m, p, slot, 38)
		var v := _condition(p)
		_jauge(rang, 560, m, v, 110, _teinte_condition(v))
		_risque(rang, 790, m, p)
		if formes.has(id): _pastille(rang, 890, m, "JIFF" if formes[id] else "NON-JIFF", VERT if formes[id] else ORANGE)
		_pilule(Rect2(DROITE_L - 178, m - 25, 148, 50), "→ Placer", func(): _placer(sortant, id), "DoublonPlacer%d" % i, Color.TRANSPARENT, rang)

func _apercu(p: Dictionary, slot: int) -> Control:
	var boite := Control.new()
	boite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nom := Kit.casse(str(p.get("name", "")), true)
	var l := Kit.largeur(nom, 24) + 150.0
	var fond := D.rect(boite, Rect2(-40, -40, l, 80), FOND, 16, JAUNE)
	(fond.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(2, C.px(3)))
	_visage(fond, Rect2(10, 10, 60, 60), p)
	D.text(fond, 82, 49, nom, 24, Charte.IVOIRE, 800, l - 130)
	_note(fond, l - 50, 40, p, slot)
	return boite

# --- Retour ------------------------------------------------------------------------------------------------------------

func _retour() -> void:
	var retours: Array = sd.get("retours", [])
	var par_id := {}
	for r: Variant in retours: par_id[str(r.id)] = r
	var terrain := _pelouse()
	var sur_xv := {}
	for slot in 15: sur_xv[str(Selection.occupant(app.model, slot).get("id", ""))] = true
	# Un revenu absent du XV reste visible à sa place habituelle.
	var habituels := {}
	for r: Variant in retours:
		if r.get("place") != null and r.get("choix") == null and not sur_xv.has(str(r.id)): habituels[int(r.place)] = r
	for slot in 15:
		var p := Selection.occupant(app.model, slot)
		if habituels.has(slot):
			_revenu_hors_xv(terrain, slot, habituels[slot], p)
		elif p.is_empty():
			var carte := _carte(terrain, slot, func(): app._navigate("Composition"))
			_trou(carte, ROUGE)
			_bas_centre(_plaque(carte, "Poste vide", ROUGE), "COMPOSER", Charte.IVOIRE_2)
		else:
			var pid := str(p.id)
			var carte := _carte(terrain, slot, func(): _fiche(pid))
			if par_id.has(pid):
				var r: Dictionary = par_id[pid]
				var teinte := _teinte_etat(str(r.etat))
				_visage(carte, Rect2(45, 2, 76, 76), p, teinte)
				_note(carte, 108, 34, p, slot)
				_bas_centre(_plaque(carte, _court(pid), teinte), _etat_court(r), teinte)
			else:
				_visage(carte, Rect2(45, 2, 76, 76), p, VERT)
				_note(carte, 108, 34, p, slot)
				_plaque(carte, _court(pid), Color.TRANSPARENT)
				carte.modulate = Color(1, 1, 1, .45)
		_numero(terrain.get_node("DoublonPlace%02d" % (slot + 1)), slot)
	_liste_retours(retours)
	_relais_retour()

## Sa place habituelle : le revenu et son état ; blessé, c’est son remplaçant avec la croix du blessé.
func _revenu_hors_xv(terrain: Control, slot: int, r: Dictionary, occupant: Dictionary) -> void:
	var id := str(r.id)
	var blesse := str(r.etat) == "blesse"
	var montre := occupant if blesse and not occupant.is_empty() else _joueur(id)
	var pid := str(montre.get("id", id))
	var carte := _carte(terrain, slot, func(): _fiche(pid))
	var teinte := _teinte_etat(str(r.etat))
	_visage(carte, Rect2(45, 2, 76, 76), montre, teinte)
	_note(carte, 108, 34, montre, slot)
	var sous := "%s BLESSÉ" % _court(id).to_upper() if blesse else _etat_court(r)
	_bas_centre(_plaque(carte, _court(pid), teinte), sous, teinte)

## Petite fenêtre : la couleur dit l’état, la plaque ne garde que le chiffre.
static func _etat_court(r: Dictionary) -> String:
	if C.dense(): return "%d %%" % int(r.condition)
	return "%s · %d %%" % [_mot_etat(str(r.etat)), int(r.condition)]

static func _teinte_etat(e: String) -> Color:
	return {"frais": VERT, "entame": ORANGE}.get(e, ROUGE)

static func _mot_etat(e: String) -> String:
	return {"frais": "FRAIS", "entame": "ENTAMÉ", "use": "USÉ", "blesse": "BLESSÉ", "suspendu": "SUSPENDU"}.get(e, e.to_upper())

func _repos(id: String) -> int:
	var doublons: Variant = (app.model.get("clubLife", {}) as Dictionary).get("doublons")
	if doublons is Dictionary:
		for p: Variant in doublons.get("players", []):
			if str(p.get("id", "")) == id: return int(p.get("rests", 0))
	return 0

func _liste_retours(retours: Array) -> void:
	var places := h - HAUT - 10.0
	var relais: Array = (sd.get("relaisRetour", {}) as Dictionary).get("joueurs", [])
	var bas_relais := 0.0 if relais.is_empty() else 66.0 + 62.0 * relais.size() + 16.0
	var ligne := clampf((places - bas_relais - 42.0) / maxi(1, retours.size()), 84.0, 100.0)
	var haut := minf(places - bas_relais, 42.0 + ligne * retours.size())
	var panneau := D.rect(self, Rect2(DROITE, HAUT, DROITE_L, haut), FOND, 20)
	panneau.name = "DoublonRetours"
	panneau.mouse_filter = Control.MOUSE_FILTER_PASS
	panneau.clip_contents = true
	var matchs := 0
	for r: Variant in retours: matchs = maxi(matchs, (r.get("detail", []) as Array).size())
	_entete_colonnes(panneau, 0, [[18, "JOUEUR"], [300, "MINUTES · %d MATCH%s" % [matchs, "S" if matchs > 1 else ""]], [560, "AU RETOUR"], [868, "RISQUE"], [950, "SAMEDI"]])
	var contenu := _defilement(panneau, Rect2(0, 42, DROITE_L, haut - 42), ligne * retours.size(), "DoublonRetoursListe")
	var joker_page := "res://ui/immersive08/joker_medical_page.gd"
	for i in retours.size():
		var r: Dictionary = retours[i]
		var id := str(r.id)
		var p := _joueur(id)
		var rang := _zone(contenu, Rect2(0, i * ligne, DROITE_L, ligne), func(): _fiche(id), "DoublonRetour%d" % i, str(r.name), FOND_2 if i % 2 else FOND)
		var m := ligne / 2.0
		_visage(rang, Rect2(14, m - 28, 56, 56), p)
		D.text(rang, 82, m - 4, _court(id), 25, Charte.IVOIRE, 700, 210)
		_drapeau(rang, Rect2(82, m + 10, 29, 20), str(r.nation))
		if r.get("liste33", false): D.text(rang, 120, m + 27, "REPOS %d/2" % _repos(id), 17, VIOLET, 700, 150)
		var detail: Array = r.get("detail", [])
		var pas := minf(58.0, 240.0 / maxi(1, detail.size()))
		for k in detail.size():
			var minutes := int(detail[k])
			var haute := maxf(4.0, minutes * .5)
			D.rect(rang, Rect2(300 + k * pas, m + 12 - haute, pas - 7, haute), BLEU if minutes > 0 else Charte.PANNEAU_3, 4)
			D.text(rang, 300 + k * pas + (pas - 7) / 2.0, m + 33, "%d'" % minutes, 17, Charte.IVOIRE if minutes > 0 else Charte.IVOIRE_3, 700, pas, HORIZONTAL_ALIGNMENT_CENTER)
		var etat_r := str(r.etat)
		if etat_r == "blesse":
			var semaines := int(r.get("semaines", 0))
			_pastille(rang, 560, m, "✚ BLESSÉ · %d SEM." % semaines, ROUGE, true)
			if ResourceLoader.exists(joker_page) and load(joker_page).disponible(app.model) and r.get("blesseEnSelection", false):
				_pilule(Rect2(950, m - 25, 246, 50), "Joker en sélection", func(): _joker(), "DoublonJoker%d" % i, Color.TRANSPARENT, rang, 19)
			continue
		var v := int(r.condition)
		_jauge(rang, 560, m, v, 80, _teinte_etat(etat_r))
		_pastille(rang, 732, m, _mot_etat(etat_r), _teinte_etat(etat_r))
		_risque(rang, 880, m, p)
		var fond := D.rect(rang, Rect2(946, m - 25, 254, 50), Charte.PANNEAU_3, 25)
		var possibles: Array = r.get("choixPossibles", [])
		var choix: Variant = r.get("choix")
		var x := 4.0
		for option: Array in [["xv", "XV", VERT, 70.0], ["banc", "Banc", BLEU, 84.0], ["repos", "Repos", VIOLET, 92.0]]:
			var code := str(option[0])
			if code in possibles:
				var b := _pilule(Rect2(x, 4, option[3], 42), option[1], func(): _commande("doublon_retour", {"playerId": id, "choix": code}), "DoublonChoix_%d_%s" % [i, code], option[2] if choix == code else Color.TRANSPARENT, fond, 19)
				if choix != code:
					# Sans décision, l'avis du staff est cerclé ; les autres restent sans contour.
					var repere := C.box(Color.TRANSPARENT, option[2] if choix == null and str(r.get("conseil", "")) == code else Color.TRANSPARENT, Charte.RAYON_PILULE, 8)
					repere.set_border_width_all(maxi(1, C.px(3)))
					b.add_theme_stylebox_override("normal", repere)
			x += float(option[3])

func _joker() -> void:
	var page: Script = load("res://ui/immersive08/joker_medical_page.gd")
	if not app.management_ui.get("market") is Dictionary: app.management_ui.market = {}
	app.management_ui.market.immersive_tab = page.ONGLET
	app._navigate("Recrutement", true, true)

func _relais_retour() -> void:
	var bloc: Dictionary = sd.get("relaisRetour", {})
	var joueurs: Array = bloc.get("joueurs", [])
	if joueurs.is_empty(): return
	var haut := 66.0 + 62.0 * joueurs.size()
	var panneau := D.rect(self, Rect2(DROITE, h - 10.0 - haut, DROITE_L, haut), FOND, 20)
	panneau.name = "DoublonRelaisRetour"
	panneau.mouse_filter = Control.MOUSE_FILTER_PASS
	panneau.clip_contents = true
	D.rect(panneau, Rect2(0, 0, DROITE_L, 60), FOND_TETE, 0)
	Kit.titre(panneau, 18, 40, "Les relais", 30, 300)
	var matchs := int(bloc.get("matchs", 0))
	_pastille(panneau, 34 + Kit.largeur("LES RELAIS", 30), 30, "%d MATCH%s" % [matchs, "S" if matchs > 1 else ""], BLEU)
	for i in joueurs.size():
		var j: Dictionary = joueurs[i]
		var id := str(j.id)
		var p := _joueur(id)
		var rang := _zone(panneau, Rect2(0, 66 + i * 62.0, DROITE_L, 62), func(): _fiche(id), "DoublonRelais%d" % i, str(p.get("name", "")), FOND_2 if i % 2 else FOND)
		_visage(rang, Rect2(14, 7, 48, 48), p)
		D.text(rang, 76, 40, _court(id), 25, Charte.IVOIRE, 700, 320)
		_note(rang, 450, 31, p, -1)
		D.text(rang, 560, 40, "%d'" % int(j.minutes), 26, Charte.IVOIRE, 800, 120)
		var note := float(j.note)
		_pastille(rang, 740, 31, ("%.1f" % note).replace(".", ","), VERT if note >= 7.0 else (JAUNE if note >= 6.0 else ORANGE), false, 70)
		if j.get("surFeuille", false): _pastille(rang, DROITE_L - 250, 31, "DANS LE GROUPE", VERT, false, 220)
		elif j.get("gardable", false):
			_pilule(Rect2(DROITE_L - 296, 7, 266, 48), "Garder dans le groupe", func(): _commande("doublon_garder", {"playerId": id}), "DoublonGarder%d" % i, Color.TRANSPARENT, rang, 19)
