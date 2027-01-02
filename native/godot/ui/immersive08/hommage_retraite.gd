extends Control
## Retraite d'un joueur marquant (demande de Léo, 02/01/2027), une fois la saison du club finie : le stade vide, puis le coin du
## vestiaire où le manager accroche lui-même le maillot ; deux ou trois souvenirs communs s'éclairent au mur et il dit deux phrases.
## Données : `hommage` d'une entrée de model.legendesClub.scenes (native/engine/hommage-retraite.cjs) ; rien n'est ajouté ici.
## Ouvert par histoire_adieux.gd (courrier d'adieux, Club › Histoire › Légendes) ; les autres partants gardent la scène d'adieux
## habituelle, que « Ses chiffres » rouvre aussi.
##
## Toute l'image dépend de (`etat`, `temps`) : `poser()`. Un clic répond tout de suite, les suivants coupent par étapes (maillot,
## souvenirs, tout), jamais à moins de PAUSE l'un de l'autre : un double-clic ne mange pas la scène. Scène déjà vue : le mur,
## directement, et « Revoir ». Animations réduites : une image fixe du stade, puis le mur.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const V = preload("res://ui/immersive08/histoire_visuels.gd")
const Tenue = preload("res://ui/tenue_club.gd")
const Maillot = preload("res://ui/maillot.gd")
const BanqueImages = preload("res://ui/banque_images.gd")
const Entree = preload("res://ui/entree_page.gd")
const MUR := preload("res://shaders/hommage_mur.gdshader")
const TISSU := preload("res://shaders/hommage_maillot.gdshader")
const PLIS := preload("res://shaders/hommage_plis.gdshader")
const OUVERTURE := preload("res://shaders/hommage_ouverture.gdshader")
const TIRAGE := preload("res://shaders/hommage_tirage.gdshader")
const NOM := "ClubFarewellStage"
const LIBRES := [KEY_TAB, KEY_BACKTAB, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
const ENCRE := Color("241c14")
const ENCRE_2 := Color("4a3f32")
const PAPIER := Color("e6decd")
const LAITON := Color("caa258")

## Partition (secondes). Ouverture, puis après le clic : le maillot se lève et se retourne, la patère le tient, le bas tombe, les
## manches s'ouvrent ; une seconde de silence ; les souvenirs un à un, ses deux phrases, les boutons.
const DUREE := 3.8
const T_LEVE := [0.0, 1.05]
const T_TOUR := [.28, .86]
const T_BAS := [.98, 1.62]
const T_MANCHES := [1.18, 1.92]
const T_SOUVENIR := [3.0, 1.3, .75]
const T_MOT := [.75, 2.2, .8]
const T_FIN := 1.0
const FONDU := .7
const PAUSE := .5
const X := 620.0
const COTE := 950.0
const ACCROCHE_Y := 86.0
const COL := 72.0
## Maillot plié sur le banc : bord avant du dessus, hauteur apparente, épaisseur de la pile.
const AVANT := 1142.0
const PROFOND := .315
const EPAIS := 44.0
const PLI := .56

## Le stade vide : photo, soleil, centre du cadre. Une par scène, à tour de rôle.
const STADES := [["fond-fin-de-saison", Vector2(.80, .36), Vector2(.56, .50)], ["tribune-vide", Vector2(.66, .30), Vector2(.60, .48)]]

## Genre de souvenir → photo de la banque et point regardé (0 à gauche, 1 à droite). Tirages passés, tenues neutres, personne de face.
const PHOTOS := {"debut": ["match-tunnel-neutre", .69], "titre": ["resultat-titre-trophee-leve-neutre", .74], "montee": ["resultat-victoire-neutre", .66],
	"selection": ["mail-selection-nationale", .80], "blessure": ["action-remplacement-neutre", .76], "recrue": ["mail-transfert-signe", .76], "prolongation": ["mail-contrat", .64],
	"essais": ["action-essai-neutre", .74], "points": ["action-coup-de-pied-but-neutre", .76]}

enum { STADE, ATTENTE, ACCROCHE, POSE }
## Suites et captures lancées avec --script : tout est posé d'emblée, sauf demande.
static var forcer := false
static var _vus: Dictionary = {}

var app: Control
var scene: Dictionary
var etat := STADE
var temps := 0.0
var manuel := false
var _reduit := false
var _toile: Control
var _mur: ColorRect
var _stade: TextureRect
var _phrases: Array[Label] = []
var _tranche: Control
var _posee: Control
var _face: SubViewport
var _depuis := 99.0
var _noir: ColorRect
var _generique: Control
var _atelier: SubViewport
var _ombre: TextureRect
var _maillot: TextureRect
var _crochet: Control
var _annonce: Control
var _plaque: Control
var _cadres: Array[Control] = []
var _mots: Array[Control] = []
var _visage: Control
var _actions: Control
var _accrocher: Button
var _zone: Button
var _passer: Button
var _leve := 0.0

static func convient(donnees: Dictionary) -> bool:
	return donnees.get("hommage") is Dictionary and donnees.hommage.get("souvenirs") is Array and donnees.hommage.get("mot") is Dictionary

static func ouvrir(application: Control, donnees: Dictionary) -> Control:
	var ecran: Control = load("res://ui/immersive08/hommage_retraite.gd").new()
	ecran.name = NOM
	ecran.app = application
	ecran.scene = donnees
	application.add_child(ecran)
	ecran.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ecran.commencer()
	return ecran

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 90
	preload("res://ui/petite_fenetre.gd").rendre_muet(self)

func _cle() -> String: return "%s|%s" % [str(app.model.get("meta", {}).get("careerVariation", "")), str(scene.get("cle", ""))]

func commencer() -> void:
	_reduit = Entree.mouvement_reduit(app)
	etat = POSE if _vus.has(_cle()) or (Entree.sous_script() and not forcer) else STADE
	rendre()
	resized.connect(rendre)

func revoir() -> void:
	etat = STADE
	temps = 0.0
	rendre()

func fermer() -> void:
	get_parent().remove_child(self)
	queue_free()

## La scène d'adieux habituelle : chiffres, saisons, Panthéon.
func chiffres() -> void:
	var application := app
	var donnees := scene.duplicate()
	donnees.erase("hommage")
	fermer()
	load("res://ui/immersive08/histoire_adieux.gd").ouvrir(application, donnees)

## Un geste (clic n'importe où, Entrée, Espace) : la suite, ou l'étape suivante de ce qui bouge.
func geste() -> void:
	if _depuis < PAUSE: return
	_depuis = 0.0
	match etat:
		STADE: _passer_au(ATTENTE)
		ATTENTE: _passer_au(ACCROCHE)
		ACCROCHE:
			var suite := _etapes().filter(func(x: float) -> bool: return x > temps + .05)
			if suite.is_empty(): _passer_au(POSE)
			else:
				temps = suite[0]
				poser()

## Instants où une coupure mène : maillot accroché, souvenirs tous là.
func _etapes() -> Array: return [T_SOUVENIR[0] - .25, _t_mot()]

func _passer_au(suivant: int) -> void:
	etat = suivant
	temps = 0.0
	if etat == ACCROCHE and _reduit: etat = POSE
	if etat == POSE: _vus[_cle()] = true
	poser()
	_viser_bouton()

func _viser_bouton() -> void:
	var cible: Button = _passer if etat == STADE else _accrocher if etat == ATTENTE else null
	if etat == POSE: cible = _actions.find_child("ClubFarewellSalute", true, false)
	if cible != null and cible.is_inside_tree() and cible.is_visible_in_tree(): cible.grab_focus.call_deferred()
	elif etat == ACCROCHE: get_viewport().gui_release_focus()

func _gui_input(event: InputEvent) -> void:
	var clic := event as InputEventMouseButton
	if clic != null and clic.pressed and clic.button_index == MOUSE_BUTTON_LEFT and etat in [STADE, ACCROCHE]:
		accept_event()
		geste()

func _input(event: InputEvent) -> void:
	var touche := event as InputEventKey
	if touche == null or not touche.pressed: return
	var code: int = touche.keycode if touche.keycode != 0 else touche.physical_keycode
	if code == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		fermer()
	elif etat == ACCROCHE and code in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		get_viewport().set_input_as_handled()
		if not touche.echo: geste()
	elif not (code in LIBRES) or touche.ctrl_pressed or touche.alt_pressed or touche.echo:
		get_viewport().set_input_as_handled()

func _unhandled_key_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()

func fin_accroche() -> float: return _t_actions() + .4
func _t_mot() -> float: return T_SOUVENIR[0] + T_SOUVENIR[1] * _cadres.size() + T_MOT[0]
func _t_actions() -> float: return _t_mot() + T_MOT[1] * maxi(0, _mots.size() - 1) + T_MOT[2] + T_FIN

func _process(delta: float) -> void:
	_depuis += delta
	if manuel or _toile == null: return
	# Un à-coup (chargement, fenêtre déplacée) ralentit la scène : il n'en saute jamais un morceau.
	temps += minf(delta, .1)
	match etat:
		STADE:
			if _reduit:
				temps = minf(temps, 1.0)
			elif temps >= DUREE:
				_passer_au(ATTENTE)
				return
		ATTENTE:
			_leve = move_toward(_leve, 1.0 if _accrocher.is_hovered() or _zone.is_hovered() else 0.0, delta * 7.0)
		ACCROCHE:
			if temps >= fin_accroche():
				_passer_au(POSE)
				return
		POSE: return
	poser()

# ================================================================ construction

func rendre() -> void:
	for enfant: Node in get_children():
		remove_child(enfant)
		enfant.queue_free()
	_cadres.clear(); _mots.clear(); 
	var ecran := get_viewport_rect().size
	var avant := C.density
	C.configure(ecran.y, ecran.x)
	_batir(ecran)
	C.density = avant
	poser()
	_viser_bouton()

func _plein(c: Control) -> void:
	add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _batir(ecran: Vector2) -> void:
	var club: Dictionary = app.model.get("club", {})
	var joueur: Dictionary = scene.get("joueur", {})
	var hommage: Dictionary = scene.hommage
	var d := C.density
	var origine := ((ecran - Vector2(2560, 1440) * d) / 2.0).max(Vector2.ZERO)

	_mur = ColorRect.new()
	_mur.name = "HommageMur"
	_mur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bois := ShaderMaterial.new()
	bois.shader = MUR
	bois.set_shader_parameter("taille", ecran)
	bois.set_shader_parameter("origine", origine)
	bois.set_shader_parameter("unite", d)
	_mur.material = bois
	_plein(_mur)

	_toile = Control.new()
	_toile.name = "HommageToile"
	_toile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toile)
	_toile.size = Vector2(2560, 1440) * d
	_toile.position = origine

	var nom := str(joueur.get("nom", ""))
	_dessiner_maillot(club, nom_de_famille(nom))
	_dessiner_annonce(joueur, nom)
	_dessiner_plaque(joueur, hommage.get("plaque"))
	_dessiner_souvenirs(club, joueur, hommage.souvenirs)
	_dessiner_mot(joueur, hommage.mot.get("phrases", []))
	_dessiner_actions()

	_noir = ColorRect.new()
	_noir.color = Color("04060a")
	_noir.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plein(_noir)
	_dessiner_stade(hommage, ecran, origine)

## Mots en capitales du nom (« Jean DE LA TOUR » → « DE LA TOUR »), sinon le dernier mot.
static func nom_de_famille(nom: String) -> String:
	var mots: Array[String] = []
	for m: String in nom.split(" ", false):
		if m.length() > 1 and m == m.to_upper() and m != m.to_lower(): mots.append(m)
	if mots.is_empty() and not nom.strip_edges().is_empty(): mots.append(nom.strip_edges().split(" ", false)[-1].to_upper())
	return " ".join(mots)

func _atelier_neuf(id: String) -> SubViewport:
	var v := SubViewport.new()
	v.name = id
	v.size = Vector2i(1024, 1024)
	v.transparent_bg = true
	v.disable_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(v)
	return v

func _dessiner_maillot(club: Dictionary, nom: String) -> void:
	# Le maillot entier (tissu, nom, plis) est rendu une fois à part, de dos et de face, puis plié et déplié d'une pièce. Sans numéro :
	# le jeu ne garde pas celui qu'il a le plus porté.
	_atelier = _atelier_neuf("HommageAtelier")
	_face = _atelier_neuf("HommageFace")
	var couleurs := Tenue.couleurs(club)
	var jeux := Maillot.jeux_de(Tenue._identite(club))
	var fonds: Array[Color] = [couleurs[0]]
	var voulue := couleurs[1]
	if not jeux.is_empty():
		var k := Maillot.normaliser(jeux.domicile)
		for item: Array in [[_atelier, Maillot.texture(k, 900, null, true, 0, "")], [_face, Maillot.texture(k, 900, Tenue._identite(club).get("blason"))]]:
			var dessine := Maillot.controle(item[1], Vector2(900, 946))
			item[0].add_child(dessine)
			dessine.position = Vector2(62, 66)
			dessine.size = Vector2(900, 946)
		fonds = [Color(str(k.c1))]
		voulue = Color(str(k.c3))
		if k.motif != "uni": fonds.append(Color(str(k.c2)))
		_lettre(nom, C.font(800), 122, 500, 362, encre(fonds, voulue))
	else:
		var id := "maillot-%s-dos" % Tenue.motif(club)
		for item: Array in [[_atelier, Tenue.image(id, couleurs[0], couleurs[1], Vector2(1024, 1024))], [_face, Tenue.maillot(club, Vector2(1024, 1024))]]:
			if item[1] == null: continue
			item[0].add_child(item[1])
			(item[1] as Control).size = Vector2(1024, 1024)
		if not Tenue.motif(club) in ["uni", "manches-contrastees", "col-poignets-contrastes"]: fonds.append(couleurs[1])
		_lettre(nom, C.font(800), 122, 500, 362, encre(fonds, voulue))
		var carte := BanqueImages.texture(id)
		if carte != null:
			var plis := TextureRect.new()
			plis.texture = carte
			plis.size = Vector2(1024, 1024)
			plis.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			var m := ShaderMaterial.new()
			m.shader = PLIS
			m.set_shader_parameter("gris_moyen", float(BanqueImages.info(id).get("gris_moyen", .62)))
			plis.material = m
			_atelier.add_child(plis)
	_dessiner_pile(couleurs[0] if jeux.is_empty() else Color(str(jeux.domicile.get("c1", "#555555"))))
	_ombre = _tissu(Color(0, 0, 0, 1), .03)
	_maillot = _tissu(Color(0, 0, 0, 0), 0.0)
	_maillot.name = "HommageMaillot"
	# La patère : platine de laiton et bouton, devant le col.
	_crochet = V.image_svg('<defs><linearGradient id="a" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#f0d08a"/><stop offset=".5" stop-color="#b98c43"/><stop offset="1" stop-color="#6d4c1e"/></linearGradient><radialGradient id="b" cx=".36" cy=".3" r=".8"><stop offset="0" stop-color="#fff0c4"/><stop offset=".35" stop-color="#dcb161"/><stop offset="1" stop-color="#5c3f18"/></radialGradient></defs><rect x="22" y="4" width="36" height="92" rx="18" fill="#000" fill-opacity=".45"/><rect x="20" y="0" width="36" height="92" rx="18" fill="url(#a)"/><circle cx="38" cy="15" r="4" fill="#4d3513"/><ellipse cx="40" cy="74" rx="26" ry="25" fill="#000" fill-opacity=".5"/><circle cx="38" cy="66" r="24" fill="url(#b)"/>', 76, 104, "0 0 76 104")
	_crochet.name = "HommagePatere"
	_toile.add_child(_crochet)
	D.place(_crochet, Rect2(X - 38, ACCROCHE_Y + COL - 78, 76, 104))
	_zone = V.zone_cliquable(_toile, Rect2(X - 290, 960, 580, 240), "HommageMaillotZone", "Accrocher son maillot", 10)
	_zone.tooltip_text = ""
	_zone.focus_mode = Control.FOCUS_NONE
	_zone.pressed.connect(geste)
	_accrocher = _bouton(_toile, Rect2(X - 235, 1318, 470, 82), "HommageHang", "Accrocher son maillot", true, geste)

## La pile sous le maillot plié : manches et bas rabattus, d'une seule couleur, et son ombre sur le banc.
func _dessiner_pile(couleur: Color) -> void:
	_posee = _groupe("HommageOmbreBanc")
	var o := Panel.new()
	var so := StyleBoxFlat.new()
	so.bg_color = Color(0, 0, 0, .55)
	so.set_corner_radius_all(C.px(30))
	so.shadow_color = Color(0, 0, 0, .5)
	so.shadow_size = C.px(26)
	so.shadow_offset = Vector2(C.px(8), C.px(8))
	o.add_theme_stylebox_override("panel", so)
	o.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_posee.add_child(o)
	D.place(o, Rect2(X - 226, AVANT - 40, 456, 40 + EPAIS - 4))
	_tranche = _groupe("HommagePile")
	var large := COTE * .49
	var n := 4
	var h := EPAIS / n
	for i in range(n - 1, -1, -1):
		var p := Panel.new()
		var s := StyleBoxFlat.new()
		s.bg_color = couleur.darkened(.16 + .09 * i)
		s.border_color = couleur.darkened(.55)
		s.border_width_bottom = maxi(1, C.px(3))
		s.set_corner_radius_all(C.px(7))
		p.add_theme_stylebox_override("panel", s)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tranche.add_child(p)
		var ecart: float = [0.0, 4.0, -3.0, 2.0][i]
		D.place(p, Rect2(X - large / 2.0 + 3 + ecart, AVANT - 5 + i * h, large - 6, h + 5))

func _lettre(texte: String, police: Font, corps: int, largeur: float, ligne: float, encre_: Color) -> void:
	if texte.is_empty(): return
	var liseret := Color("14161a") if encre_.get_luminance() > .5 else Color("f0ebdd")
	var t := corps
	while t > 30 and police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x > largeur: t -= 2
	var l := Label.new()
	l.text = texte
	l.add_theme_font_override("font", police)
	l.add_theme_font_size_override("font_size", t)
	l.add_theme_color_override("font_color", encre_)
	l.add_theme_color_override("font_outline_color", liseret)
	l.add_theme_constant_override("outline_size", maxi(3, t / 26))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_atelier.add_child(l)
	l.size = Vector2(900, police.get_height(t))
	l.position = Vector2(62, ligne - police.get_ascent(t))

## Encre la plus lisible sur tous ces fonds ; celle voulue par le club quand elle l'est assez.
static func encre(fonds: Array[Color], voulue: Color) -> Color:
	var meilleure := voulue
	var score := -1.0
	for c: Color in [voulue, Color("f5f1e6"), Color("17191d")]:
		var pire := 1.0
		for f: Color in fonds: pire = minf(pire, absf(c.get_luminance() - f.get_luminance()))
		if c == voulue and pire > .3: return c
		if pire > score:
			score = pire
			meilleure = c
	return meilleure

func _tissu(uni: Color, flou: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = _atelier.get_texture()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = TISSU
	m.set_shader_parameter("uni", uni)
	m.set_shader_parameter("flou", flou)
	t.material = m
	_toile.add_child(t)
	t.size = Vector2(COTE, COTE) * C.density
	t.pivot_offset = Vector2(COTE / 2.0, COL) * C.density
	t.set_meta("unite", C.density)
	return t

func _groupe(id: String) -> Control:
	var g := Control.new()
	g.name = id
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toile.add_child(g)
	g.size = _toile.size
	g.set_meta("unite", C.density)
	return g

func _identite(joueur: Dictionary) -> String:
	var infos: Array[String] = []
	if joueur.get("poste") != null: infos.append(str(joueur.poste))
	if joueur.get("age") != null: infos.append("%d ans" % int(joueur.age))
	return " · ".join(infos)

## À droite, avant le geste : qui raccroche, rien d'autre.
func _dessiner_annonce(joueur: Dictionary, nom: String) -> void:
	_annonce = _groupe("HommageAnnonce")
	load("res://ui/immersive08/histoire_legendes.gd").portrait(app, _annonce, Rect2(1180, 330, 270, 270), joueur, LAITON, 5)
	V.ecrire(_annonce, 1510, 412, _identite(joueur).to_upper(), 30, LAITON, 700, 930)
	V.ecrire(_annonce, 1506, 510, nom, V.taille_pour(nom, 100, 930, 800, 50), Charte.IVOIRE, 800, 940).name = "HommageAnnonceNom"
	V.ecrire(_annonce, 1510, 584, "raccroche les crampons.", 48, Charte.IVOIRE_2, 600, 930)

func _dessiner_plaque(joueur: Dictionary, annees: Variant) -> void:
	_plaque = _groupe("HommagePlaque")
	if not annees is Dictionary: return
	var texte: Array[String] = [("AVEC TOI   " if bool(annees.get("avecToi", false)) else "") + "%d – %d" % [int(annees.de), int(annees.a)]]
	# Ses matchs avec le manager sont déjà au mur : la plaque ne compte que s'il a joué ici avant lui.
	var toi: Variant = joueur.avecToi.get("matchs") if joueur.get("avecToi") is Dictionary else null
	if not bool(annees.get("avecToi", false)) and joueur.get("matchs") != null and toi != null and int(joueur.matchs) > int(toi): texte.append("%s MATCHS" % V.milliers(joueur.matchs))
	var t := "   ".join(texte)
	var w := V.largeur_texte(t, 33, 800) + 92
	var p := Panel.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color("b58a45")
	s.border_color = Color("e7c684")
	s.border_width_top = maxi(1, C.px(2))
	s.set_corner_radius_all(C.px(6))
	s.shadow_color = Color(0, 0, 0, .5)
	s.shadow_size = C.px(6)
	s.shadow_offset = Vector2(0, C.px(3))
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plaque.add_child(p)
	D.place(p, Rect2(X - w / 2.0, 1220, w, 58))
	for x: float in [16.0, w - 24.0]: D.rect(p, Rect2(x, 25, 8, 8), Color("5a3f17"), 999)
	V.ecrire(p, 0, 41, t, 33, Color("35240c"), 800, w, HORIZONTAL_ALIGNMENT_CENTER).name = "HommagePlaqueTexte"

func _dessiner_souvenirs(club: Dictionary, joueur: Dictionary, souvenirs: Array) -> void:
	var n := mini(3, souvenirs.size())
	if n == 0: return
	var w := 432.0
	var ecart := (1330.0 - w * n) / maxf(1.0, n - 1) if n == 3 else 96.0
	# Même hauteur pour tous, juste ce que demande la plus longue légende.
	var lignes := 0
	for s: Dictionary in souvenirs: lignes = maxi(lignes, _lignes(s, w - 64).size())
	var haut := 392.0 + 42.0 * lignes + 48.0
	for i in n:
		var g := _groupe("HommageSouvenir_%d" % i)
		_cadres.append(g)
		_cadre(g, club, joueur, souvenirs[i], Rect2(1120 + i * (w + ecart), 96, w, haut))

## Une photo encadrée : cadre de bois noir, passe-partout, et la légende écrite dessus.
func _cadre(parent: Control, club: Dictionary, joueur: Dictionary, s: Dictionary, zone: Rect2) -> void:
	var cadre := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PAPIER
	style.border_color = Color("2b1f16")
	style.set_border_width_all(C.px(15))
	style.set_corner_radius_all(C.px(3))
	style.shadow_color = Color(0, 0, 0, .55)
	style.shadow_size = C.px(20)
	style.shadow_offset = Vector2(C.px(4), C.px(14))
	cadre.add_theme_stylebox_override("panel", style)
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(cadre)
	D.place(cadre, zone)
	# Filet clair sur l'arête du cadre, filet d'ombre du passe-partout.
	D.line(cadre, Vector2(2, 1.5), Vector2(zone.size.x - 2, 1.5), Color(1, .9, .74, .28), 2)
	D.line(cadre, Vector2(15, 17), Vector2(zone.size.x - 15, 17), Color(0, 0, 0, .25), 4)
	var photo := Rect2(44, 46, zone.size.x - 88, 288)
	var fente := Control.new()
	fente.clip_contents = true
	fente.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(fente)
	D.place(fente, photo)
	_photo(fente, club, joueur, s, photo.size)
	D.rect(cadre, photo.grow(1.5), Color.TRANSPARENT, 0, Color(0, 0, 0, .45))
	var place := zone.size.x - 64
	# Légende centrée dans ce qui reste sous la photo.
	var lignes := _lignes(s, place)
	var ligne := 392.0 + maxf(0.0, (zone.size.y - 440.0 - 42.0 * lignes.size()) / 2.0)
	V.ecrire(cadre, 32, ligne, str(s.get("titre", "")), V.taille_pour(str(s.get("titre", "")), 37, place, 800, 24), ENCRE, 800, place, HORIZONTAL_ALIGNMENT_CENTER).name = "HommageTitre"
	for i in lignes.size():
		ligne += 42
		V.ecrire(cadre, 32, ligne, lignes[i], V.taille_pour(lignes[i], 29, place, 700, 24), ENCRE if i < lignes.size() - 1 else ENCRE_2, 700, place, HORIZONTAL_ALIGNMENT_CENTER).name = "HommageLegende_%d" % i

static func _lignes(s: Dictionary, place: float) -> Array[String]:
	var lignes: Array[String] = []
	for l: String in legende(s):
		# Nom de club long : le score, puis l'adversaire dessous, jamais un texte rapetissé ni coupé.
		var coupe := l.find(" contre ")
		if coupe > 0 and V.largeur_texte(l, 29, 700) > place: lignes.append_array([l.left(coupe), l.substr(coupe + 1)])
		else: lignes.append(l)
	return lignes

## Lignes sous le titre (trois au plus) : le fait et sa saison, puis le match.
static func legende(s: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var genre := str(s.get("genre", ""))
	var saison := str(s.saison) if s.get("saison") != null else ""
	var detail := str(s.get("detail", ""))
	if genre == "record" and not saison.is_empty():
		out.append(detail)
		out.append("Depuis " + saison)
		return out
	if s.get("match") is Dictionary:
		var m: Dictionary = s.match
		var adv: Variant = m.adversaire.get("nom") if m.get("adversaire") is Dictionary else null
		var score := "%d - %d" % [int(m.pour), int(m.contre)]
		if genre == "titre": score = "Finale : " + score
		out.append("%s contre %s" % [score, adv] if adv != null else score)
	elif not detail.is_empty(): out.append(detail)
	if not saison.is_empty(): out.append("%s · %s" % [detail, saison] if s.get("match") is Dictionary and not detail.is_empty() else "Saison " + saison)
	return out

func _photo(fente: Control, club: Dictionary, joueur: Dictionary, s: Dictionary, taille: Vector2) -> void:
	var genre := str(s.get("genre", ""))
	match genre:
		"capitaine": _brassard(fente, club, taille); return
		"record": _plaque_record(fente, s, taille); return
	if not PHOTOS.has(genre):
		_portrait(fente, joueur, taille)
		return
	var choix: Array = PHOTOS[genre]
	var t := TextureRect.new()
	t.texture = BanqueImages.texture(choix[0])
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fente.add_child(t)
	var large := maxf(taille.y * 2.0, taille.x)
	var x := clampf(taille.x / 2.0 - large * float(choix[1]), taille.x - large, 0)
	D.place(t, Rect2(x, 0, large, large / 2.0))
	t.material = _tirage(Vector4(-x / large, 0, taille.x / large, 1))

func _tirage(cadre: Vector4) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TIRAGE
	m.set_shader_parameter("cadre", cadre)
	return m

## Son portrait, en tirage comme les autres photos.
func _portrait(fente: Control, joueur: Dictionary, taille: Vector2) -> void:
	D.rect(fente, Rect2(Vector2.ZERO, taille), Color("b9b2a4"))
	var p: Dictionary = load("res://ui/immersive08/histoire_legendes.gd").personne(app, joueur)
	if p.is_empty(): return
	var cote := taille.x * 1.02
	var image: TextureRect = load("res://ui/game_skin.gd").portrait_lazy(int(p.get("portraitIndex", 0)), C.px(cote), p)
	image.name = "HommagePortrait"
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.custom_minimum_size = Vector2.ZERO
	fente.add_child(image)
	D.place(image, Rect2((taille.x - cote) / 2.0, 4, cote, cote))
	image.material = _tirage(Vector4(0, 0, 1, taille.y / cote))

## Le brassard posé à plat sur son maillot.
func _brassard(fente: Control, club: Dictionary, taille: Vector2) -> void:
	var tissu := TextureRect.new()
	tissu.texture = _face.get_texture()
	tissu.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tissu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fente.add_child(tissu)
	var cote := taille.x * 2.5
	D.place(tissu, Rect2(taille.x / 2.0 - cote * .50, taille.y / 2.0 - cote * .60, cote, cote))
	var c := Tenue.couleurs(club)
	var clair := c[0].get_luminance() < .5
	var bande := Color("ece6d6") if clair else Color("1d2126")
	var e := Color("1b1e22") if clair else Color("ece6d6")
	var svg := V.image_svg(('<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".22"/><stop offset=".3" stop-color="#fff" stop-opacity="0"/><stop offset=".75" stop-color="#000" stop-opacity=".06"/><stop offset="1" stop-color="#000" stop-opacity=".34"/></linearGradient>'
		+ '<linearGradient id="h" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#000" stop-opacity=".5"/><stop offset=".06" stop-color="#000" stop-opacity=".05"/><stop offset=".5" stop-color="#fff" stop-opacity=".06"/><stop offset=".94" stop-color="#000" stop-opacity=".05"/><stop offset="1" stop-color="#000" stop-opacity=".5"/></linearGradient></defs>'
		+ '<g transform="rotate(-7 180 110)"><path d="M34 62C90 54 270 70 330 60L332 168C270 178 92 160 32 170Z" fill="#000" fill-opacity=".28"/><path d="M30 60C90 50 270 66 332 56L332 160C270 170 92 154 30 164Z" fill="#000" fill-opacity=".38"/>'
		+ '<path d="M28 54C90 44 270 60 330 50L330 154C270 164 92 148 28 158Z" fill="#BANDE"/>'
		+ '<path d="M28 66C90 56 270 72 330 62M28 146C92 136 270 152 330 142" stroke="#ENCRE" stroke-width="3" stroke-dasharray="7 5" fill="none" opacity=".55"/>'
		+ '<path d="M205 84A31 31 0 1 0 205 124" fill="none" stroke="#ENCRE" stroke-width="15" stroke-linecap="butt"/>'
		+ '<path d="M28 54C90 44 270 60 330 50L330 154C270 164 92 148 28 158Z" fill="url(#g)"/><path d="M28 54C90 44 270 60 330 50L330 154C270 164 92 148 28 158Z" fill="url(#h)"/>'
		+ '<path d="M96 52C90 86 100 120 92 153M262 57C270 90 258 122 266 158" stroke="#000" stroke-opacity=".10" stroke-width="7" fill="none"/></g>').replace("#BANDE", "#" + bande.to_html(false)).replace("#ENCRE", "#" + e.to_html(false)), 360, 220, "0 0 360 220")
	fente.add_child(svg)
	D.place(svg, Rect2((taille.x - 350) / 2.0, (taille.y - 214) / 2.0, 350, 214))

## La plaque du record, son chiffre gravé.
func _plaque_record(fente: Control, s: Dictionary, taille: Vector2) -> void:
	var fond := V._degrade(fente, Rect2(Vector2.ZERO, taille), [Color("3f3a31"), Color("14110d")], [0.0, 1.0], true)
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plaque := TextureRect.new()
	plaque.texture = BanqueImages.texture("trophee-plaque-or")
	plaque.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plaque.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fente.add_child(plaque)
	var x := (taille.x - 300) / 2.0
	D.place(plaque, Rect2(x, 0, 300, 300))
	if s.get("nombre") != null:
		V.ecrire(fente, x + 30, 172, V.milliers(s.nombre), 76, Color("4a3208"), 800, 236, HORIZONTAL_ALIGNMENT_CENTER).name = "HommageRecord"

func _dessiner_mot(joueur: Dictionary, phrases: Array) -> void:
	_visage = _groupe("HommageVisage")
	var rond := Rect2(1120, 716, 148, 148)
	D.rect(_visage, rond.grow(5), LAITON, 999)
	load("res://ui/immersive08/histoire_legendes.gd").portrait(app, _visage, rond, joueur, LAITON, 5)
	var y := 716.0
	for i in phrases.size():
		var g := _groupe("HommageMot_%d" % i)
		_mots.append(g)
		var l := C.label(str(phrases[i]), 50, Charte.IVOIRE, true, 600)
		l.name = "HommagePhrase"
		l.clip_text = true  # sans quoi la hauteur reste celle du texte avant retour à la ligne
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.add_child(l)
		var police: Font = l.get_theme_font("font")
		var corps := l.get_theme_font_size("font_size")
		# Hauteur de toutes les lignes, interligne compris : il en manque un pixel, la dernière disparaît.
		var lignes := roundf(police.get_multiline_string_size(str(phrases[i]), HORIZONTAL_ALIGNMENT_LEFT, C.px(1140) - 2, corps).y / police.get_height(corps))
		var haut := (lignes * (police.get_height(corps) + maxi(0, l.get_theme_constant("line_spacing"))) + 4.0) / C.density
		D.place(l, Rect2(1316, y, 1140, haut + 4))
		y += haut + 22

func _dessiner_actions() -> void:
	_actions = _groupe("HommageActions")
	_bouton(_actions, Rect2(1316, 1318, 260, 82), "ClubFarewellSalute", "Saluer", true, fermer)
	_bouton(_actions, Rect2(1600, 1318, 300, 82), "HommageFigures", "Ses chiffres", false, chiffres)
	_bouton(_actions, Rect2(1924, 1318, 240, 82), "HommageReplay", "Revoir", false, revoir)

func _bouton(parent: Control, zone: Rect2, id: String, texte: String, plein: bool, action: Callable) -> Button:
	var b := V.zone_cliquable(parent, zone, id, texte, 999)
	b.tooltip_text = ""
	V.styler(b, Charte.IVOIRE if plein else Color(Charte.NOIR_PANNEAU, .80), Color(Charte.IVOIRE, .2), 999, 1)
	if plein:
		var survol := b.get_theme_stylebox("hover").duplicate() as StyleBoxFlat
		survol.bg_color = Charte.IVOIRE.darkened(.08)
		for e: String in ["hover", "pressed"]: b.add_theme_stylebox_override(e, survol)
		var focus := b.get_theme_stylebox("focus").duplicate() as StyleBoxFlat
		focus.border_color = LAITON
		focus.set_border_width_all(maxi(2, C.px(5)))
		b.add_theme_stylebox_override("focus", focus)
	V.ecrire(b, 0, zone.size.y / 2.0 + 12, texte, 34, Charte.PANNEAU if plein else Charte.IVOIRE, 700, zone.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	b.pressed.connect(action)
	return b

## Le stade vide et ses deux lignes.
func _dessiner_stade(hommage: Dictionary, ecran: Vector2, origine: Vector2) -> void:
	var choix: Array = STADES[posmod(int(hommage.get("tour", 0)), STADES.size())]
	_generique = Control.new()
	_generique.name = "HommageGenerique"
	_generique.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plein(_generique)
	var image := TextureRect.new()
	image.texture = BanqueImages.texture(choix[0])
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_generique.add_child(image)
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m := ShaderMaterial.new()
	m.shader = OUVERTURE
	m.set_shader_parameter("taille", ecran)
	m.set_shader_parameter("soleil", choix[1])
	m.set_shader_parameter("centre", choix[2])
	image.material = m
	_stade = image
	_stade.name = "HommageStade"
	var t := Control.new()
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_generique.add_child(t)
	t.position = origine
	t.size = Vector2(2560, 1440) * C.density
	var lignes: Array = hommage.get("ouverture", []) if hommage.get("ouverture") is Array else []
	_phrases.clear()
	for i in mini(2, lignes.size()):
		_phrases.append(V.ecrire(t, 130, 1200 + i * 92, str(lignes[i]), [92, 50][i], [Charte.IVOIRE, Charte.IVOIRE_2][i], [800, 600][i], 2000))
	_passer = _bouton(t, Rect2(2210, 1290, 220, 76), "HommageSkip", "Passer", false, geste)

# ================================================================ mouvement

static func _de(t: float, a: float, b: float) -> float: return clampf((t - a) / maxf(.0001, b - a), 0, 1)
static func _doux(x: float) -> float: return x * x * (3.0 - 2.0 * x)
static func _sortie(x: float) -> float: return 1.0 - pow(1.0 - x, 3.0)
## Arrivée avec un léger dépassement, amorti.
static func _tombe(x: float) -> float: return 1.0 if x >= 1.0 else 1.0 - exp(-5.2 * x) * cos(x * 7.4)

func poser() -> void:
	if _toile == null: return
	var stade := etat == STADE
	var t := temps if etat == ACCROCHE else (99.0 if etat == POSE else -1.0)
	# --- le stade vide
	_generique.visible = stade
	_noir.visible = stade or (etat == ATTENTE and temps < FONDU)
	_noir.color.a = 1.0 if stade else 1.0 - _doux(_de(temps, 0, FONDU))
	if stade:
		var m: ShaderMaterial = _stade.material
		var k := 1.0 if _reduit else _doux(_de(temps, 0, .9)) * (1.0 - _doux(_de(temps, DUREE - .6, DUREE)))
		m.set_shader_parameter("t", 1.5 if _reduit else temps)
		m.set_shader_parameter("clarte", k)
		for i in _phrases.size():
			_phrases[i].modulate.a = 1.0 if _reduit else _doux(_de(temps, .45 + i * .95, 1.15 + i * .95)) * (1.0 - _doux(_de(temps, DUREE - .6, DUREE)))
		return
	# --- le maillot
	var leve := _doux(_de(t, T_LEVE[0], T_LEVE[1])) if t >= 0 else 0.0
	var tour := _doux(_de(t, T_TOUR[0], T_TOUR[1])) if t >= 0 else 0.0
	var bas := clampf(_tombe(_de(t, T_BAS[0], T_BAS[1] + .5)), 0, 1.06) if t >= T_BAS[0] else 0.0
	var manches := _sortie(_de(t, T_MANCHES[0], T_MANCHES[1])) if t >= 0 else 0.0
	var depuis := t - T_LEVE[1]
	# Balancement autour de la patère : une vraie pendule, amortie.
	var angle := sin(depuis * 5.0) * exp(-depuis * 1.4) * .050 if depuis > 0 and t < 90 else 0.0
	var survol := _leve if etat == ATTENTE else 0.0
	var debout := _doux(_de(leve, 0, .45))
	var d: float = _maillot.get_meta("unite")
	# Posé : le bord avant du pli touche le haut de la pile ; il se redresse en montant.
	var aplat := lerpf(PROFOND, 1.0, debout)
	var bas_pose := AVANT - COL - (PLI * COTE - COL) * PROFOND
	var y := lerpf(bas_pose - survol * 10.0, ACCROCHE_Y, leve) - sin(leve * PI) * 16.0
	var demi := absf(cos(tour * PI))
	_maillot.texture = (_atelier if tour > .5 else _face).get_texture()
	_ombre.texture = _maillot.texture
	var clarte := lerpf(.92 + survol * .10, 1.04, leve) * lerpf(.62, 1.0, demi)
	for item: Array in [[_ombre, Vector2(lerpf(0, 28, leve), lerpf(0, 40, leve))], [_maillot, Vector2.ZERO]]:
		var n: TextureRect = item[0]
		n.position = (Vector2(X - COTE / 2.0, y) + item[1]) * d
		n.scale = Vector2(maxf(.03, demi), aplat)
		n.rotation = angle * (.8 if n == _ombre else 1.0)
		var m: ShaderMaterial = n.material
		m.set_shader_parameter("bas", bas)
		m.set_shader_parameter("manches", manches)
		m.set_shader_parameter("couche", debout)
		m.set_shader_parameter("lumiere", clarte)
	_ombre.modulate.a = .5 * _doux(_de(leve, .3, .8))
	_tranche.position.y = -survol * 10.0 * d
	_tranche.modulate.a = 1.0 - _de(leve, 0, .10)
	_posee.modulate.a = (1.0 - _doux(_de(leve, 0, .35))) * (1.0 - .25 * survol)
	# --- autour
	_annonce.visible = t < .6
	_annonce.modulate.a = (_doux(_de(temps, .35, 1.1)) if etat == ATTENTE else 1.0 - _doux(_de(t, 0, .45)))
	_accrocher.visible = etat == ATTENTE
	_zone.visible = etat == ATTENTE
	_accrocher.modulate.a = _doux(_de(temps, .5, 1.2))
	var plaque := _doux(_de(t, 2.1, 2.7)) if t >= 0 else 0.0
	_plaque.modulate.a = plaque
	_plaque.visible = plaque > 0
	var lampes: Array[Vector4] = []
	# Sur le banc, la lumière tombe sur le maillot plié ; elle monte avec lui.
	var premier := lerpf(.86, .98, leve) * (_doux(_de(temps, .1, 1.0)) if etat == ATTENTE else 1.0)
	lampes.append(Vector4(X, lerpf(880, 480, leve), lerpf(470, 620, leve), premier))
	for i in 3:
		var a := 0.0
		if i < _cadres.size():
			var q := _de(t, T_SOUVENIR[0] + i * T_SOUVENIR[1], T_SOUVENIR[0] + i * T_SOUVENIR[1] + T_SOUVENIR[2]) if t >= 0 else 0.0
			a = _doux(q)
			# Le cadre sort de l'ombre quand son spot s'allume ; il descend de quelques pixels et se cale.
			_cadres[i].visible = q > 0
			_cadres[i].modulate = Color(Color(.35, .3, .26).lerp(Color.WHITE, a), _doux(_de(q, 0, .45)))
			_cadres[i].position.y = -lerpf(16, 0, _sortie(q)) * d
		var n := maxi(1, _cadres.size())
		lampes.append(Vector4(1120 + (i + .5) * 1330.0 / n if n == 3 else 1336 + i * 528, 310, 400, a * .62))
	# La patère luit doucement tant qu'on ne lui a rien donné ; ensuite cette lampe passe sur ses mots.
	if etat == ATTENTE: lampes.append(Vector4(X, 128, 120, (.55 + (0.0 if _reduit else .22 * sin(temps * 3.0))) * _doux(_de(temps, .6, 1.4))))
	else: lampes.append(Vector4(1780, 860, 700, .26 * (_doux(_de(t, _t_mot() - .3, _t_mot() + .6)) if t >= 0 else 0.0)))
	(_mur.material as ShaderMaterial).set_shader_parameter("lampes", lampes)
	_visage.modulate.a = _doux(_de(t, _t_mot() - .25, _t_mot() + .35)) if t >= 0 else 0.0
	_visage.visible = _visage.modulate.a > 0
	for i in _mots.size():
		var debut := _t_mot() + i * T_MOT[1]
		var q := _de(t, debut, debut + T_MOT[2]) if t >= 0 else 0.0
		_mots[i].visible = q > 0
		_mots[i].modulate.a = _doux(q)
		_mots[i].position.y = lerpf(10, 0, _sortie(q)) * d
	var fin := _doux(_de(t, _t_actions(), _t_actions() + .35)) if t >= 0 else 0.0
	_actions.visible = fin > 0
	_actions.modulate.a = fin
