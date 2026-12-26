extends Control
## Premiers pas au Bureau (choix de Léo du 08/12, maquette B) : Gabi en grand, bulle crème de BD tournée vers lui,
## flèche en pointillés vers la cible entourée. Posé par gabi_guidage.gd, qui assombrit le reste et entoure la cible.
## La bulle et Gabi ne couvrent jamais la cible ; hors d'eux, le calque laisse passer les clics.

signal allons_y
signal plus_tard

const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const GabiPortrait = preload("res://guide/coach_portrait.gd")

const PAROLES := {
	"conseil": "Salut coach !\nLe conseil a parlé. Au Club, tu suis où tu en es.",
	"amicaux": "Avant la reprise, on cale les amicaux ?",
	"stage": "Et le stage, tu le veux comment ?",
	"composition": "Allez, montre-moi ton XV.",
	"recrutement": "Un dernier truc : jette un œil au marché.",
}

## Place de Gabi et de sa bulle à l'écran (vides : pas de place sans couvrir la cible).
var figure := Rect2()
var bulle := Rect2()
## Bout de la pointe de la bulle (à l'écran) : à hauteur de la bouche de Gabi, à côté de son visage.
var bout := Vector2.ZERO
var _cible := Rect2()
var _miroir := false
var _gabi: TextureRect
var _boite: Control
var _texte: Label
var _oui: Button
var _non: Button
var _points: Array = []
var _index := 0

func installer() -> void:
	name = "GabiScene"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gabi = GabiPortrait.new()
	_gabi.name = "GabiSceneFigure"
	add_child(_gabi)
	_boite = Control.new()
	_boite.name = "GabiSceneBulle"
	_boite.mouse_filter = Control.MOUSE_FILTER_STOP
	_boite.draw.connect(_dessiner_bulle)
	add_child(_boite)
	_texte = Label.new()
	_texte.name = "GabiSceneParole"
	_texte.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texte.add_theme_font_override("font", C.BODY)
	_texte.add_theme_color_override("font_color", Charte.ENCRE)
	_boite.add_child(_texte)
	_oui = _bouton("GabiSceneAllons", "ALLONS-Y", Charte.DORE, Charte.OR_VIF, func(): allons_y.emit())
	_non = _bouton("GabiScenePlusTard", "PLUS TARD", Color(Charte.ENCRE, 0.0), Color(Charte.ENCRE, .08), func(): plus_tard.emit())

func _bouton(nom: String, libelle: String, fond: Color, survol: Color, action: Callable) -> Button:
	var bouton := Button.new()
	bouton.name = nom
	bouton.text = libelle
	bouton.focus_mode = Control.FOCUS_NONE
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.add_theme_font_override("font", C.BOLD)
	for cle in ["font_color", "font_hover_color", "font_pressed_color"]: bouton.add_theme_color_override(cle, Charte.ENCRE)
	for cle in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = fond if cle == "normal" else survol
		style.set_corner_radius_all(999)
		style.anti_aliasing = true
		bouton.add_theme_stylebox_override(cle, style)
	bouton.pressed.connect(action)
	_boite.add_child(bouton)
	return bouton

## `cible` : cadre à l'écran de l'élément montré ; `bord_gauche` : fin du menu ; `etats` : "fait", "ici" ou "apres".
func disposer(cle: String, cible: Rect2, bord_gauche: float, etats: Array) -> bool:
	var s := size.y / 1080.0
	_cible = cible
	_points = etats
	_index = maxi(0, etats.find("ici"))
	var police := maxi(15, roundi(38.0 * s))
	var bouton := maxi(14, roundi(27.0 * s))
	var bw := 690.0 * s
	var marge := 52.0 * s
	var texte := str(PAROLES.get(cle, ""))
	if _texte.text != texte: _texte.text = texte
	_texte.add_theme_font_size_override("font_size", police)
	_oui.add_theme_font_size_override("font_size", bouton)
	_non.add_theme_font_size_override("font_size", bouton)
	var largeur := bw - marge * 2.0
	var th := C.BODY.get_multiline_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, largeur, police).y + 8.0 * s
	var h_bouton := maxf(30.0, 62.0 * s)
	var bh := 34.0 * s + th + 28.0 * s + h_bouton + 34.0 * s
	figure = Rect2()
	bulle = Rect2()
	var trou := cible.grow(24.0 * s)
	var ecran := Rect2(Vector2.ZERO, size)
	# Gabi en bas à gauche (la maquette) ; sinon à droite, puis au-dessus de la cible.
	for bas: float in [size.y, cible.position.y - 24.0 * s]:
		var fh := minf(575.0 * s, bas - 40.0 * s)
		if fh < 300.0 * s: continue
		var fw := fh * .76
		for miroir: bool in [false, true]:
			# Gabi est posé sur son bas : l'image a la largeur de la place et sa propre hauteur.
			var haut := fw * GabiPortrait.BAS / GabiPortrait.CASE
			var f := Rect2(size.x - 50.0 * s - fw if miroir else bord_gauche + 40.0 * s, bas - haut, fw, haut)
			# La bulle se tient à la hauteur de la bouche, contre le bord des épaules.
			var u := fw / GabiPortrait.CASE
			var bouche := f.position.y + GabiPortrait.BOUCHE.y * u
			var y := clampf(bouche - bh * .45, 20.0 * s, maxf(20.0 * s, size.y - bh - 20.0 * s))
			var b := Rect2(f.position.x + GabiPortrait.EPAULES.x * u - 16.0 * s - bw if miroir else f.position.x + GabiPortrait.EPAULES.y * u + 16.0 * s, y, bw, bh)
			if f.intersects(trou) or b.intersects(trou) or not ecran.encloses(b) or not ecran.grow(1).encloses(f): continue
			figure = f
			bulle = b
			bout = Vector2(f.position.x + (GabiPortrait.BOUCHE.x + (-1.0 if miroir else 1.0) * GabiPortrait.DEMI_VISAGE) * u, bouche)
			_miroir = miroir
			break
		if bulle.size.x > 0.0: break
	visible = bulle.size.x > 0.0
	if not visible: return false
	# Le portrait « laisse passer » par défaut : ici il arrête le clic, qui sinon atteindrait l'écran.
	_gabi.mouse_filter = Control.MOUSE_FILTER_STOP
	_gabi.position = figure.position
	_gabi.size = figure.size
	_boite.position = bulle.position
	_boite.size = bulle.size
	_texte.position = Vector2(marge, 34.0 * s)
	_texte.size = Vector2(largeur, th)
	var y_bouton := bulle.size.y - 34.0 * s - h_bouton
	_oui.position = Vector2(marge, y_bouton)
	_oui.size = Vector2(270.0 * s, h_bouton)
	_non.position = Vector2(marge + 290.0 * s, y_bouton)
	_non.size = Vector2(170.0 * s, h_bouton)
	_boite.queue_redraw()
	queue_redraw()
	return true

func _dessiner_bulle() -> void:
	var s := size.y / 1080.0
	var r := Rect2(Vector2.ZERO, _boite.size)
	var style := StyleBoxFlat.new()
	style.bg_color = Charte.CREME
	style.set_corner_radius_all(roundi(44.0 * s))
	style.anti_aliasing = true
	style.shadow_color = Color(0, 0, 0, .35)
	style.shadow_size = roundi(14.0 * s)
	_boite.draw_style_box(style, r)
	# Une seule queue, vers la bouche de Gabi.
	var x := r.size.x - 2.0 if _miroir else 2.0
	var pointe := bout - bulle.position
	var y := clampf(pointe.y, 74.0 * s, maxf(74.0 * s, r.size.y - 74.0 * s))
	_boite.draw_colored_polygon(PackedVector2Array([Vector2(x, y - 28.0 * s), pointe, Vector2(x, y + 28.0 * s)]), Charte.CREME)
	# Les pas en tirets : faits, celui-ci, à venir.
	var long := 22.0 * s
	var pas := 30.0 * s
	var debut := r.size.x - 44.0 * s - _points.size() * pas
	var cy := _oui.position.y + _oui.size.y / 2.0
	for i in _points.size():
		var couleur := Color(Charte.ENCRE, .22)
		if _points[i] == "fait": couleur = Charte.CONDITION
		elif i == _index: couleur = Charte.MORAL
		var tiret := StyleBoxFlat.new()
		tiret.bg_color = couleur
		tiret.set_corner_radius_all(999)
		_boite.draw_style_box(tiret, Rect2(debut + i * pas, cy - 4.0 * s, long, maxf(4.0, 8.0 * s)))

## Flèche en pointillés, d'au-dessus de Gabi jusqu'au bord de la cible entourée.
func _draw() -> void:
	if bulle.size.x <= 0.0: return
	var s := size.y / 1080.0
	var trou := _cible.grow(18.0 * s)
	var depart := Vector2(figure.get_center().x + figure.size.x * (-.1 if _miroir else .1), figure.position.y - 6.0 * s)
	var arrivee := Vector2(trou.get_center().x, trou.end.y if trou.get_center().y < depart.y else trou.position.y)
	var controle := Vector2(arrivee.x, depart.y)
	if trou.end.x < depart.x - 40.0 * s:
		arrivee = Vector2(trou.end.x + 6.0 * s, trou.get_center().y)
		controle = Vector2(depart.x, arrivee.y)
	var points := PackedVector2Array()
	for i in 41:
		var t := i / 40.0
		points.append(depart.lerp(controle, t).lerp(controle.lerp(arrivee, t), t))
	var pointe := maxf(14.0, 30.0 * s)
	var dir := (arrivee - points[36]).normalized()
	var reste := 0.0
	for i in range(1, points.size()):
		reste += points[i - 1].distance_to(points[i])
		if reste >= 22.0 * s and points[i].distance_to(arrivee) > pointe:
			reste = 0.0
			draw_circle(points[i], maxf(2.5, 5.0 * s), Charte.CREME, true, -1.0, true)
	draw_colored_polygon(PackedVector2Array([arrivee, arrivee - dir * pointe + dir.orthogonal() * pointe * .6, arrivee - dir * pointe - dir.orthogonal() * pointe * .6]), Charte.CREME)
