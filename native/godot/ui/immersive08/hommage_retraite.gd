extends Control
## Retraite d'un joueur marquant (demande de Léo, 02/01/2027) : la haie d'honneur (hommage_haie.gd), puis le coin du vestiaire où le
## manager accroche lui-même le maillot ; deux ou trois souvenirs communs s'éclairent au mur et le joueur dit deux phrases.
## Données : `hommage` d'une entrée de model.legendesClub.scenes (native/engine/hommage-retraite.cjs) ; rien n'est ajouté ici.
## Ouvert par histoire_adieux.gd ; les autres partants gardent la scène d'adieux habituelle, que « Ses chiffres » rouvre aussi.
##
## Toute l'image dépend de (`etat`, `temps`) : `poser()`. Un clic répond tout de suite ; un second amène tout à sa place. Scène déjà
## vue : le mur, directement, et « Revoir ». Animations réduites : une image de la haie, puis un fondu.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const V = preload("res://ui/immersive08/histoire_visuels.gd")
const Tenue = preload("res://ui/tenue_club.gd")
const Maillot = preload("res://ui/maillot.gd")
const BanqueImages = preload("res://ui/banque_images.gd")
const Entree = preload("res://ui/entree_page.gd")
const Haie = preload("res://ui/immersive08/hommage_haie.gd")
const MUR := preload("res://shaders/hommage_mur.gdshader")
const TISSU := preload("res://shaders/hommage_maillot.gdshader")
const PLIS := preload("res://shaders/hommage_plis.gdshader")
const NOM := "ClubFarewellStage"
const LIBRES := [KEY_TAB, KEY_BACKTAB, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
const ENCRE := Color("241c14")
const ENCRE_2 := Color("5d5142")
const PAPIER := Color("e6decd")
const LAITON := Color("caa258")

## Partition du maillot (secondes après le clic) : il monte, le crochet le tient, le bas tombe, les manches s'ouvrent ; puis les
## souvenirs un à un, puis ses deux phrases, puis les boutons.
const T_LEVE := [0.0, .78]
const T_BAS := [.70, 1.22]
const T_MANCHES := [.92, 1.50]
const T_SOUVENIR := [1.95, .72, .62]
const T_MOT := [.45, 1.35, .65]
const FONDU := .55
## Lenteur voulue du geste et de ce qui suit : 1 = les temps ci-dessus.
const RYTHME := .84
const X := 620.0
const COTE := 1000.0
const ACCROCHE_Y := 176.0
const BANC_Y := 896.0
const COL := 76.0

## Genre de souvenir → photo de la banque, recolorée à la tenue du club, et point regardé (0 à gauche, 1 à droite).
const PHOTOS := {"debut": ["match-tunnel", .69], "titre": ["resultat-titre-trophee-leve", .74], "montee": ["resultat-victoire", .66],
	"selection": ["mail-selection-nationale", .80], "blessure": ["club-salle-recuperation-bains", .66], "recrue": ["mail-transfert-signe", .76], "prolongation": ["mail-contrat", .66],
	"essais": ["action-essai", .74], "points": ["action-coup-de-pied-but", .76], "fidelite": ["vestiaire-avant-match", .58]}

enum { HAIE, ATTENTE, ACCROCHE, POSE }
## Suites et captures lancées avec --script : tout est posé d'emblée, sauf demande.
static var forcer := false
static var _vus: Dictionary = {}

var app: Control
var scene: Dictionary
var etat := HAIE
var temps := 0.0
var manuel := false
var _reduit := false
var _toile: Control
var _mur: ColorRect
var _haie: SubViewportContainer
var _noir: ColorRect
var _generique: Control
var _atelier: SubViewport
var _ombre: TextureRect
var _maillot: TextureRect
var _liasse: Array[TextureRect] = []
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
	etat = POSE if _vus.has(_cle()) or (Entree.sous_script() and not forcer) else HAIE
	if etat == HAIE and not Haie.possible(): etat = ATTENTE
	rendre()
	resized.connect(rendre)

func revoir() -> void:
	etat = HAIE if Haie.possible() else ATTENTE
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

## Un geste (clic n'importe où, Entrée, Espace) : la suite, ou la fin de ce qui bouge.
func geste() -> void:
	match etat:
		HAIE: _passer_au(ATTENTE)
		ATTENTE: _passer_au(ACCROCHE)
		ACCROCHE:
			if temps > .12: _passer_au(POSE)

func _passer_au(suivant: int) -> void:
	etat = suivant
	temps = 0.0
	if etat == ACCROCHE and _reduit: etat = POSE
	if etat == POSE: _vus[_cle()] = true
	if etat != HAIE and _haie != null and manuel == false:
		_haie.queue_free()
		_haie = null
	poser()
	_viser_bouton()

func _viser_bouton() -> void:
	var cible: Button = _passer if etat == HAIE else _accrocher if etat == ATTENTE else null
	if etat == POSE: cible = _actions.find_child("ClubFarewellSalute", true, false)
	if cible != null and cible.is_inside_tree() and cible.is_visible_in_tree(): cible.grab_focus.call_deferred()
	elif etat == ACCROCHE: get_viewport().gui_release_focus()

func _gui_input(event: InputEvent) -> void:
	var clic := event as InputEventMouseButton
	if clic != null and clic.pressed and clic.button_index == MOUSE_BUTTON_LEFT and etat in [HAIE, ACCROCHE]:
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
func _t_actions() -> float: return _t_mot() + T_MOT[1] + T_MOT[2]

func _process(delta: float) -> void:
	if manuel or _toile == null: return
	# Un à-coup (chargement, fenêtre déplacée) ralentit la scène : il n'en saute jamais un morceau.
	var pas := minf(delta, .05)
	match etat:
		HAIE:
			if _haie != null and not _haie.pret():
				_haie.avancer()
				return
			if _reduit and temps > .6: return
			temps += pas
			if temps >= Haie.DUREE: _passer_au(ATTENTE); return
		ATTENTE:
			temps += pas
			var vise := 1.0 if _accrocher.is_hovered() or _zone.is_hovered() else 0.0
			_leve = move_toward(_leve, vise, pas * 7.0)
			if temps > 1.4 and is_equal_approx(_leve, vise) and not _a_poser: return
			_a_poser = not is_equal_approx(_leve, vise)
		ACCROCHE:
			temps += pas * RYTHME
			if temps >= fin_accroche(): _passer_au(POSE); return
		POSE: return
	poser()
var _a_poser := false

# ================================================================ construction

func rendre() -> void:
	for enfant: Node in get_children():
		remove_child(enfant)
		enfant.queue_free()
	_cadres.clear(); _mots.clear(); _liasse.clear()
	_haie = null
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
	_dessiner_maillot(club, nom_de_famille(nom), hommage.get("numero"))
	_dessiner_annonce(joueur, nom)
	_dessiner_plaque(joueur)
	_dessiner_souvenirs(club, hommage.souvenirs)
	_dessiner_mot(joueur, hommage.mot.get("phrases", []))
	_dessiner_actions()

	_noir = ColorRect.new()
	_noir.color = Color("04060a")
	_noir.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plein(_noir)
	if etat == HAIE:
		_haie = Haie.new()
		_plein(_haie)
		_haie.modulate.a = 0.0
		_haie.preparer(club, _coequipiers(str(joueur.get("id", ""))), [str(joueur.get("id", "")), _place(hommage.get("numero"))], [nom_de_famille(nom), str(int(hommage.numero)) if hommage.get("numero") != null else ""], int(hommage.get("tour", 0)))
	_dessiner_generique(joueur, nom, ecran, origine)

static func _place(numero: Variant) -> int: return clampi(int(numero) - 1, 0, 14) if numero != null else 11

## Mots en capitales du nom (« Jean DE LA TOUR » → « DE LA TOUR »), sinon le dernier mot.
static func nom_de_famille(nom: String) -> String:
	var mots: Array[String] = []
	for m: String in nom.split(" ", false):
		if m.length() > 1 and m == m.to_upper() and m != m.to_lower(): mots.append(m)
	if mots.is_empty() and not nom.strip_edges().is_empty(): mots.append(nom.strip_edges().split(" ", false)[-1].to_upper())
	return " ".join(mots)

## Les coéquipiers du moment : la feuille d'abord, puis l'effectif.
func _coequipiers(heros: String) -> Array:
	var out: Array = []
	var vus := {heros: true}
	var feuille: Array = app.model.get("lineup", []) if app.model.get("lineup") is Array else []
	for i in feuille.size():
		var id := str(feuille[i])
		if feuille[i] == null or vus.has(id): continue
		vus[id] = true
		out.append([id, i if i < 15 else [1, 0, 3, 5, 8, 9, 11, 2][(i - 15) % 8]])
	for p: Variant in app.model.get("squad", []):
		if not p is Dictionary or vus.has(str(p.get("id", ""))): continue
		vus[str(p.id)] = true
		out.append([str(p.id), out.size() % 15])
	# Avants et arrières mêlés, toujours dans le même ordre pour une même scène.
	out = out.slice(0, 23)
	out.sort_custom(func(a: Array, b: Array) -> bool: return hash(str(a[0]) + heros) < hash(str(b[0]) + heros))
	return out

func _dessiner_maillot(club: Dictionary, nom: String, numero: Variant) -> void:
	# Le maillot entier (tissu, nom, numéro, plis) est rendu une fois à part, puis plié et déplié d'une pièce.
	_atelier = SubViewport.new()
	_atelier.name = "HommageAtelier"
	_atelier.size = Vector2i(1024, 1024)
	_atelier.transparent_bg = true
	_atelier.disable_3d = true
	_atelier.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_atelier)
	var couleurs := Tenue.couleurs(club)
	var jeux := Maillot.jeux_de(Tenue._identite(club))
	if not jeux.is_empty():
		var dessine := Maillot.controle(Maillot.texture(jeux.domicile, 900, null, true, int(numero) if numero != null else 10, nom.left(Maillot.NOM_DOS_MAX)), Vector2(900, 946))
		_atelier.add_child(dessine)
		dessine.position = Vector2(62, 66)
		dessine.size = Vector2(900, 946)
	else:
		var id := "maillot-%s-dos" % Tenue.motif(club)
		var tissu := Tenue.image(id, couleurs[0], couleurs[1], Vector2(1024, 1024))
		if tissu != null:
			_atelier.add_child(tissu)
			tissu.size = Vector2(1024, 1024)
		# Lisible sur les deux couleurs du maillot : le nom passe souvent de l'une à l'autre.
		var fonds: Array[Color] = [couleurs[0]]
		if not Tenue.motif(club) in ["uni", "manches-contrastees", "col-poignets-contrastes"]: fonds.append(couleurs[1])
		var encre := Haie.encre(fonds, couleurs[1])
		var liseret := Color("14161a") if encre.get_luminance() > .5 else Color("f0ebdd")
		var police: Font = C.font(800)
		_lettre(nom, police, 92, 520, 318, encre, liseret)
		if numero != null: _lettre(str(int(numero)), police, 400, 470, 650, encre, liseret)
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
	_ombre = _tissu(Color(0, 0, 0, 1), .03)
	_liasse = [_tissu(Color(0, 0, 0, .62), 0.0), _tissu(Color(0, 0, 0, .38), 0.0)]
	_maillot = _tissu(Color(0, 0, 0, 0), 0.0)
	_maillot.name = "HommageMaillot"
	# La patère : platine de laiton et bouton, devant le col.
	_crochet = V.image_svg('<defs><linearGradient id="a" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#f0d08a"/><stop offset=".5" stop-color="#b98c43"/><stop offset="1" stop-color="#6d4c1e"/></linearGradient><radialGradient id="b" cx=".36" cy=".3" r=".8"><stop offset="0" stop-color="#fff0c4"/><stop offset=".35" stop-color="#dcb161"/><stop offset="1" stop-color="#5c3f18"/></radialGradient></defs><rect x="22" y="4" width="36" height="92" rx="18" fill="#000" fill-opacity=".45"/><rect x="20" y="0" width="36" height="92" rx="18" fill="url(#a)"/><circle cx="38" cy="15" r="4" fill="#4d3513"/><ellipse cx="40" cy="74" rx="26" ry="25" fill="#000" fill-opacity=".5"/><circle cx="38" cy="66" r="24" fill="url(#b)"/>', 76, 104, "0 0 76 104")
	_crochet.name = "HommagePatere"
	_toile.add_child(_crochet)
	D.place(_crochet, Rect2(X - 38, ACCROCHE_Y + COL - 78, 76, 104))
	_zone = V.zone_cliquable(_toile, Rect2(X - 290, 950, 580, 250), "HommageMaillotZone", "Accrocher son maillot", 10)
	_zone.tooltip_text = ""
	_zone.focus_mode = Control.FOCUS_NONE
	_zone.pressed.connect(geste)
	_accrocher = _bouton(_toile, Rect2(X - 235, 1318, 470, 82), "HommageHang", "Accrocher son maillot", true, geste)

func _lettre(texte: String, police: Font, corps: int, largeur: float, ligne: float, encre: Color, liseret: Color) -> void:
	if texte.is_empty(): return
	var t := corps
	while t > 30 and police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x > largeur: t -= 2
	var l := Label.new()
	l.text = texte
	l.add_theme_font_override("font", police)
	l.add_theme_font_size_override("font_size", t)
	l.add_theme_color_override("font_color", encre)
	l.add_theme_color_override("font_outline_color", liseret)
	l.add_theme_constant_override("outline_size", maxi(3, t / 26))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_atelier.add_child(l)
	l.size = Vector2(900, police.get_height(t))
	l.position = Vector2(62, ligne - police.get_ascent(t))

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
	V.ecrire(_annonce, 1180, 500, _identite(joueur).to_upper(), 30, LAITON, 700, 1240)
	V.ecrire(_annonce, 1176, 620, nom, V.taille_pour(nom, 118, 1240, 800, 56), Charte.IVOIRE, 800, 1250).name = "HommageAnnonceNom"
	V.ecrire(_annonce, 1180, 704, "raccroche les crampons.", 54, Charte.IVOIRE_2, 600, 1240)

func _dessiner_plaque(joueur: Dictionary) -> void:
	_plaque = _groupe("HommagePlaque")
	var texte: Array[String] = []
	var saison := str(app.model.get("legendesClub", {}).get("saison", ""))
	if joueur.get("de") != null and saison.length() >= 4: texte.append("%d – %d" % [int(joueur.de), int(saison.left(4)) + 1])
	# Ses matchs avec le manager sont déjà au mur : la plaque ne compte que s'il a joué ici avant lui.
	var toi: Variant = joueur.avecToi.get("matchs") if joueur.get("avecToi") is Dictionary else null
	if joueur.get("matchs") != null and toi != null and int(joueur.matchs) > int(toi): texte.append("%s MATCHS" % V.milliers(joueur.matchs))
	if texte.is_empty(): return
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

func _dessiner_souvenirs(club: Dictionary, souvenirs: Array) -> void:
	var n := mini(3, souvenirs.size())
	if n == 0: return
	var w := 432.0 if n == 3 else 520.0
	var ecart := (1330.0 - w * n) / maxf(1.0, n - 1) if n == 3 else 90.0
	# Même hauteur pour tous, juste ce que demande la plus longue légende.
	var lignes := 0
	for s: Dictionary in souvenirs: lignes = maxi(lignes, _lignes(s, w - 64).size())
	var haut := 392.0 + 42.0 * lignes + 48.0
	for i in n:
		var g := _groupe("HommageSouvenir_%d" % i)
		_cadres.append(g)
		_cadre(g, club, souvenirs[i], Rect2(1120 + i * (w + ecart), 128 + (604 - haut) * .5 + [0.0, 16.0, -6.0][i], w, haut))

## Une photo encadrée : cadre de bois noir, passe-partout, et la légende écrite dessus.
func _cadre(parent: Control, club: Dictionary, s: Dictionary, zone: Rect2) -> void:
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
	_photo(fente, club, s, photo.size)
	D.rect(cadre, photo.grow(1.5), Color.TRANSPARENT, 0, Color(0, 0, 0, .45))
	var place := zone.size.x - 64
	var ligne := 392.0
	V.ecrire(cadre, 32, ligne, str(s.get("titre", "")), V.taille_pour(str(s.get("titre", "")), 37, place, 800, 24), ENCRE, 800, place, HORIZONTAL_ALIGNMENT_CENTER).name = "HommageTitre"
	var lignes := _lignes(s, place)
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

## Lignes sous le titre : le match ou le fait, puis la saison.
static func legende(s: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var detail := str(s.get("detail", ""))
	if not detail.is_empty(): out.append(detail)
	if s.get("match") is Dictionary:
		var m: Dictionary = s.match
		var adv: Variant = m.adversaire.get("nom") if m.get("adversaire") is Dictionary else null
		var score := "%d - %d" % [int(m.pour), int(m.contre)]
		if str(s.get("genre", "")) == "titre": score = "Finale : " + score
		if adv != null: out.append("%s contre %s" % [score, adv])
		else: out.append(score)
	elif str(s.get("genre", "")) in ["titre", "montee"] and s.get("matchs") != null: out.append("%d matchs joués" % int(s.matchs) if int(s.matchs) > 1 else "1 match joué")
	if s.get("saison") != null: out.append(("Dès la saison " if str(s.get("genre", "")) == "capitaine" and int(s.get("nombre", 1)) > 1 else "Saison ") + str(s.saison))
	return out

func _photo(fente: Control, club: Dictionary, s: Dictionary, taille: Vector2) -> void:
	var genre := str(s.get("genre", ""))
	var couleurs := Tenue.couleurs(club)
	if genre in ["capitaine", "record"]:
		_objet(fente, genre, couleurs, taille)
		return
	var choix: Array = PHOTOS.get(genre, PHOTOS.fidelite)
	var t := TextureRect.new()
	t.texture = BanqueImages.texture(choix[0])
	BanqueImages.recolorer(t, choix[0], couleurs[0])
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fente.add_child(t)
	var large := maxf(taille.y * 2.0, taille.x)
	D.place(t, Rect2(clampf(taille.x / 2.0 - large * float(choix[1]), taille.x - large, 0), 0, large, large / 2.0))

## Le brassard ou la plaque du record, posés sur du feutre sombre.
func _objet(fente: Control, genre: String, couleurs: Array[Color], taille: Vector2) -> void:
	var fond := V._degrade(fente, Rect2(Vector2.ZERO, taille), [Color("3a4038"), Color("101411")], [0.0, 1.0], true)
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if genre == "record":
		var plaque := TextureRect.new()
		plaque.texture = BanqueImages.texture("trophee-plaque-or")
		plaque.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		plaque.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fente.add_child(plaque)
		D.place(plaque, Rect2((taille.x - 300) / 2.0, 3, 300, 300))
		return
	var bande := couleurs[0]
	var encre := Haie.encre([bande], couleurs[1])
	var b := bande.to_html(false)
	var e := encre.to_html(false)
	var bras := V.image_svg(('<defs><linearGradient id="o" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#000" stop-opacity=".62"/><stop offset=".22" stop-color="#000" stop-opacity=".08"/><stop offset=".42" stop-color="#fff" stop-opacity=".2"/><stop offset=".7" stop-color="#000" stop-opacity=".1"/><stop offset="1" stop-color="#000" stop-opacity=".68"/></linearGradient></defs>'
		+ '<ellipse cx="160" cy="214" rx="140" ry="18" fill="#000" fill-opacity=".45"/>'
		+ '<path d="M24 62C24 32 296 32 296 62C296 78 24 78 24 62Z" fill="#%s"/><path d="M24 62C24 32 296 32 296 62C296 78 24 78 24 62Z" fill="#000" fill-opacity=".6"/>'
		+ '<path d="M24 62C60 92 260 92 296 62L292 178C256 214 64 214 28 178Z" fill="#%s"/>'
		+ '<path d="M24.600 74C60 104 260 104 295.500 74L295 84C260 114 60 114 25 84Z M27.600 160C64 196 256 196 292.500 160L292 170C256 206 64 206 28 170Z" fill="#%s"/>'
		+ '<path d="M185 128A30 30 0 1 0 185 164" fill="none" stroke="#%s" stroke-width="15"/>'
		+ '<path d="M24 62C60 92 260 92 296 62L292 178C256 214 64 214 28 178Z" fill="url(#o)"/>') % [b, b, e, e], 320, 240, "0 0 320 240")
	fente.add_child(bras)
	D.place(bras, Rect2((taille.x - 340) / 2.0, 26, 340, 255))

func _dessiner_mot(joueur: Dictionary, phrases: Array) -> void:
	_visage = _groupe("HommageVisage")
	var rond := Rect2(1120, 800, 148, 148)
	D.rect(_visage, rond.grow(5), LAITON, 999)
	load("res://ui/immersive08/histoire_legendes.gd").portrait(app, _visage, rond, joueur, LAITON, 5)
	var y := 800.0
	for i in phrases.size():
		var g := _groupe("HommageMot_%d" % i)
		_mots.append(g)
		var l := C.label(str(phrases[i]), 54, Charte.IVOIRE, true, 600)
		l.name = "HommagePhrase"
		l.clip_text = true  # sans quoi la hauteur reste celle du texte avant retour à la ligne
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.add_child(l)
		var police: Font = l.get_theme_font("font")
		var corps := l.get_theme_font_size("font_size")
		var haut := police.get_multiline_string_size(str(phrases[i]), HORIZONTAL_ALIGNMENT_LEFT, C.px(1140), corps).y / C.density
		D.place(l, Rect2(1316, y, 1140, haut + 4))
		y += haut + 26

func _dessiner_actions() -> void:
	_actions = _groupe("HommageActions")
	_bouton(_actions, Rect2(1316, 1318, 260, 82), "ClubFarewellSalute", "Saluer", true, fermer)
	_bouton(_actions, Rect2(1600, 1318, 300, 82), "HommageFigures", "Ses chiffres", false, chiffres)
	if Haie.possible(): _bouton(_actions, Rect2(1924, 1318, 240, 82), "HommageReplay", "Revoir", false, revoir)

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

## Sur la haie : le nom, et le match s'il l'a joué.
func _dessiner_generique(joueur: Dictionary, nom: String, ecran: Vector2, origine: Vector2) -> void:
	_generique = Control.new()
	_generique.name = "HommageGenerique"
	_generique.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plein(_generique)
	var bas := V._degrade(_generique, Rect2(0, 860, 2560, 580), [Color(.01, .015, .02, 0), Color(.01, .015, .02, .86)], [0.0, 1.0])
	bas.position = Vector2(0, ecran.y - C.px(580))
	bas.size = Vector2(ecran.x, C.px(580))
	var t := Control.new()
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_generique.add_child(t)
	t.position = origine
	t.size = Vector2(2560, 1440) * C.density
	var m: Variant = scene.get("match")
	V.ecrire(t, 130, 1170, "DERNIER MATCH À DOMICILE" if m is Dictionary else "LES ADIEUX AU STADE", 30, LAITON, 800, 1500)
	V.ecrire(t, 126, 1284, nom, V.taille_pour(nom, 116, 1700, 800, 56), Charte.IVOIRE, 800, 1720).name = "ClubFarewellName"
	if m is Dictionary:
		var adv: Variant = m.adversaire.get("nom") if m.get("adversaire") is Dictionary else null
		var texte := "%d - %d" % [int(m.get("pour", 0)), int(m.get("contre", 0))]
		if adv != null: texte += " contre " + str(adv)
		if m.get("affluence") != null: texte += "   ·   %s spectateurs" % V.milliers(m.affluence)
		V.ecrire(t, 130, 1348, texte, 36, Charte.IVOIRE_2, 600, 1700)
	_passer = _bouton(t, Rect2(2210, 1290, 220, 76), "HommageSkip", "Passer", false, geste)

# ================================================================ mouvement

static func _de(t: float, a: float, b: float) -> float: return clampf((t - a) / maxf(.0001, b - a), 0, 1)
static func _doux(x: float) -> float: return x * x * (3.0 - 2.0 * x)
static func _sortie(x: float) -> float: return 1.0 - pow(1.0 - x, 3.0)
## Arrivée avec un léger dépassement, amorti.
static func _tombe(x: float) -> float: return 1.0 if x >= 1.0 else 1.0 - exp(-5.2 * x) * cos(x * 7.4)

func poser() -> void:
	if _toile == null: return
	var haie := etat == HAIE
	var t := temps if etat == ACCROCHE else (99.0 if etat == POSE else -1.0)
	# --- la haie
	_generique.visible = haie
	if _haie != null: _haie.visible = haie
	_noir.visible = haie or (etat == ATTENTE and temps < FONDU)
	_noir.color.a = 1.0 if haie else 1.0 - _doux(_de(temps, 0, FONDU))
	if haie:
		if _haie != null and _haie.pret():
			_haie.aller(2.6 if _reduit else temps)
			_haie.modulate.a = _doux(_de(temps, 0, .6)) * (1.0 - _doux(_de(temps, Haie.DUREE - .55, Haie.DUREE)))
		_generique.modulate.a = 1.0 - _doux(_de(temps, Haie.DUREE - .55, Haie.DUREE))
		return
	# --- le maillot
	var leve := _doux(_de(t, T_LEVE[0], T_LEVE[1])) if t >= 0 else 0.0
	var bas := clampf(_tombe(_de(t, T_BAS[0], T_BAS[1] + .5)), 0, 1.06) if t >= T_BAS[0] else 0.0
	var manches := _sortie(_de(t, T_MANCHES[0], T_MANCHES[1])) if t >= 0 else 0.0
	var depuis := t - T_LEVE[1]
	# Balancement autour de la patère : une vraie pendule, amortie.
	var angle := sin(depuis * 5.6) * exp(-depuis * 1.55) * .052 if depuis > 0 and t < 90 else 0.0
	var repos := 1.0 if etat == ATTENTE else 0.0
	var y := lerpf(BANC_Y - _leve * 12.0 * repos, ACCROCHE_Y, leve) - sin(leve * PI) * 34.0
	var d: float = _maillot.get_meta("unite")
	var aplat := lerpf(.42, 1.0, leve)
	var clarte := lerpf(.84 + _leve * .12 * repos, 1.04, leve)
	for item: Array in [[_ombre, Vector2(lerpf(4, 30, leve), lerpf(18, 42, leve))], [_liasse[1], Vector2(-3, 32)], [_liasse[0], Vector2(2, 16)], [_maillot, Vector2.ZERO]]:
		var n: TextureRect = item[0]
		n.position = (Vector2(X - COTE / 2.0, y) + item[1]) * d
		n.scale = Vector2(1, aplat)
		n.rotation = angle * (.8 if n == _ombre else 1.0)
		var m: ShaderMaterial = n.material
		m.set_shader_parameter("bas", bas)
		m.set_shader_parameter("manches", manches)
		m.set_shader_parameter("couche", leve)
		m.set_shader_parameter("lumiere", clarte)
	_ombre.modulate.a = lerpf(.55, .5, leve)
	for n: TextureRect in _liasse: n.modulate.a = 1.0 - _de(leve, .05, .5)
	# --- autour
	_annonce.visible = t < .6
	_annonce.modulate.a = (_doux(_de(temps, .35, 1.1)) if etat == ATTENTE else 1.0 - _doux(_de(t, 0, .45)))
	_accrocher.visible = etat == ATTENTE
	_zone.visible = etat == ATTENTE
	_accrocher.modulate.a = _doux(_de(temps, .5, 1.2))
	var plaque := _doux(_de(t, 1.35, 1.9)) if t >= 0 else 0.0
	_plaque.modulate.a = plaque
	_plaque.visible = plaque > 0
	var lampes: Array[Vector4] = []
	var premier := lerpf(.62, .98, leve) if etat != ATTENTE else .62 * _doux(_de(temps, .1, 1.0))
	lampes.append(Vector4(X, 520 if leve > .5 else 760, 640, premier))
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
		lampes.append(Vector4(1120 + (i + .5) * 1330.0 / n if n == 3 else 1380 + i * 610, 330, 400, a * .62))
	lampes.append(Vector4(1780, 980, 760, .26 * (_doux(_de(t, _t_mot() - .3, _t_mot() + .6)) if t >= 0 else 0.0)))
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
