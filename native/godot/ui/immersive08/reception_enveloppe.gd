extends Control
## Réception : l'enveloppe de l'ancien coach (demande de Léo, 02/01/2027). La lettre (reception_arrivee_groupe.gd,
## « ArriveeBureau ») attend dans une enveloppe cachetée au blason du club, au fond du tiroir. Clic, Entrée ou Espace :
## le cachet casse, le rabat bascule, la lettre pliée sort derrière la poche avant, se déplie et se pose ; photos et billet
## suivent, la signature s'écrit en dernier. Un second geste amène tout à sa place. Toute l'image dépend du seul `temps`.
##
## Lettre déjà ouverte : rangée dans la mémoire de la Réception (reception_memoire.gd, hors sauvegarde et journal) ;
## mémoire perdue, l'enveloppe est simplement de nouveau fermée. Animations réduites : enveloppe, puis fondu.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Tenue = preload("res://ui/tenue_club.gd")
const Entree = preload("res://ui/entree_page.gd")
const Memoire = preload("res://ui/immersive08/reception_memoire.gd")
const Groupe = preload("res://ui/immersive08/reception_arrivee_groupe.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
const SHADER := preload("res://ui/immersive08/enveloppe.gdshader")

const TYPE := "arrivee_predecesseur"
const GROUPE := &"enveloppe_lettre"
const BOUTON := "InboxOpenEnveloppe"
const H := 776.0
const T := Vector2(880, 490)
const RABAT := 215.0
## Fin de tout ; lettre lisible à LISIBLE. Revoir l'ouverture montre d'abord l'enveloppe fermée un court instant.
const FIN := 3.60
const LISIBLE := 2.30
## Partition (secondes à vitesse 1), un mouvement principal à la fois, un souffle entre deux : le cachet cède, le rabat
## bascule (par la tranche au deuxième repère), la lettre sort, se déplie, puis les photos et la plume.
const T_CACHET := [.08, .32]
const T_RABAT := [.42, .74, 1.08]
const T_SORTIE := [1.16, 1.62]
const T_BAS := [1.68, 2.08]
const T_HAUT := [1.84, LISIBLE]
<<<<<<< HEAD
const T_OBJET := [LISIBLE + .06, .18, .40]
const T_PLUME := [2.96, 3.42]
const T_TRAIT := [3.43, 3.55]
const T_CLUB := [3.44, 3.58]
## Sons, à la seconde de leur geste (audio/soundscape.gd, jouer_geste) : le début du bruit tombe sur le début du mouvement,
## le « toc » sur la pose.
const SONS := [["cachet", T_CACHET[0] - .02], ["rabat", T_RABAT[0] + .02], ["glisse", T_SORTIE[0] - .02], ["deplie", T_BAS[0] - .02],
	["pose-1", T_OBJET[0] + .24], ["pose-2", T_OBJET[0] + T_OBJET[1] + .24], ["pose-3", T_OBJET[0] + T_OBJET[1] * 2 + .24], ["plume", T_PLUME[0] + .02]]
=======
const T_OBJET := [LISIBLE + .06, .22, .40]
const T_PLUME := [2.86, 3.36]
const T_TRAIT := [3.32, 3.46]
const T_CLUB := [3.38, 3.58]
>>>>>>> origin/main
## Seul réglage de vitesse : enveloppe.json.
const REGLAGE := "res://ui/immersive08/enveloppe.json"
static var _vitesse := 0.0
const AVANT := .45
const FONDU := .3

## Suites et captures lancées avec --script : ouverture immédiate, sauf demande.
static var forcer := false

enum { FERMEE, OUVERTURE, POSEE }
var etat := FERMEE
var temps := 0.0
var app: Control
var mail: Dictionary
var bureau: Control
var largeur := 1350.0

var _feuille: Control
var _place_feuille: Array
var _objets: Array = []
var _page: SubViewport
var _tiroir: ColorRect
var _ombre: ColorRect
var _dos: Control
var _rabat_ouvert: ColorRect
var _lettre: ColorRect
var _poche: Control
var _rabat_ferme: ColorRect
var _cachet: ColorRect
var _invite: Button
var _ouvrir: Button
var _garde: Control
var _envs: Array[ColorRect] = []
var _leve := 0.0
var _reduit := false
<<<<<<< HEAD
## Prochain son de la partition.
var _son := 0
=======
>>>>>>> origin/main

static func est(m: Variant) -> bool: return m is Dictionary and str(m.get("type", "")) == TYPE

## Nouvelle version (lettre entière, reçue le premier jour) pas encore décachetée.
static func attend(app_: Control, m: Variant) -> bool:
	return est(m) and m.get("arrivee") is Dictionary and m.arrivee.get("blocs") is Array and not Memoire.enveloppe_ouverte(app_, m)

static func vitesse() -> float:
	if _vitesse <= 0.0:
		var lu: Variant = JSON.parse_string(FileAccess.get_file_as_string(REGLAGE))
		_vitesse = clampf(float(lu.get("vitesse", 1.0)), .25, 4.0) if lu is Dictionary else 1.0
	return _vitesse

static func anime(app_: Node) -> bool: return not Entree.sous_script() or forcer

## Enveloppe affichée à l'écran, null sinon.
static func a_l_ecran(app_: Control) -> Control:
	if not is_instance_valid(app_) or not app_.is_inside_tree(): return null
	for n: Node in app_.get_tree().get_nodes_in_group(GROUPE):
		if not n.is_queued_for_deletion() and (n as Control).is_visible_in_tree(): return n
	return null

## Met la lettre dessinée dans `bloc` sous enveloppe.
static func poser(app_: Control, bloc: Control, m: Dictionary, w: float) -> void:
	var table := bloc.get_node_or_null("ArriveeBureau") as Control
	if table == null or table.get_node_or_null("FeuilleLettre") == null: return
	var e: Control = load("res://ui/immersive08/reception_enveloppe.gd").new()
	e.name = "InboxEnveloppe"
	e.app = app_
	e.mail = m
	e.bureau = table
	e.largeur = w
	bloc.add_child(e)
	bloc.move_child(e, table.get_index())
	D.place(e, Rect2(0, 0, w, H))
	e._batir(bloc)

func _batir(bloc: Control) -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group(GROUPE)
	_feuille = bureau.get_node("FeuilleLettre")
	_place_feuille = [_feuille.position, _feuille.rotation]
	for o: Control in bureau.get_children():
		if o != _feuille: _objets.append([o, o.position, o.rotation_degrees])
	_tiroir = _piece(self, 6, Rect2(0, 0, largeur, H), "EnveloppeTiroir")
	_regle(_tiroir, "t", Vector2(largeur, H))
	_ombre = _piece(self, 5, Rect2(-90, -60, T.x + 180, T.y + 170))
	_dos = _repere("EnveloppeDos")
	_piece(_dos, 0, Rect2(-4, -4, T.x + 8, T.y + 8))
	_rabat_ouvert = _piece(_dos, 1, Rect2(-150, -310, T.x + 300, 320))
	_lettre = _piece(self, 4, Rect2(-150, -90, _dim_feuille().x + 300, _dim_feuille().y + 200), "EnveloppeLettre")
	_regle(_lettre, "t", _dim_feuille())
	_regle(_lettre, "feuille", Charte.PAPIER)
	_poche = _repere("EnveloppePoche")
	_piece(_poche, 2, Rect2(-4, -4, T.x + 8, T.y + 8))
	var encre := Color("1f2f5c")
	var gras := Groupe._manuscrite(700)
	var mots := [Groupe._ligne(_poche, T.x / 2.0, 363, "Pour toi, qui prends la suite", 66, encre, T.x - 90, HORIZONTAL_ALIGNMENT_CENTER, gras),
		Groupe._ligne(_poche, T.x / 2.0, 437, "De la part de l’ancien coach", 54, encre, T.x - 90, HORIZONTAL_ALIGNMENT_CENTER, gras)]
	for k in 2:
		mots[k].name = ["EnveloppePour", "EnveloppeDe"][k]
		Groupe._encrer(mots[k], k * 3.0 + 11.0)
	# Trait de plume sous l'auteur : c'est le mot qui compte.
	var trait_plume := Groupe._plume(_poche, Rect2(T.x / 2.0 - 232, 450, 464, 14), encre)
	trait_plume.name = "EnveloppeTrait"
	_rabat_ferme = _piece(_poche, 1, Rect2(-150, -10, T.x + 300, 330))
	_cachet = _piece(_poche, 3, Rect2(-90, -90, 180, 190), "EnveloppeCachet")
	_cachet.position += Vector2(T.x / 2.0, RABAT - 4.0) * C.density
	_cachet.pivot_offset = Vector2(90, 90) * C.density
	_teindre()
	_ouvrir = Button.new()
	_ouvrir.name = "EnveloppeOuvrir"
	for look: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]: _ouvrir.add_theme_stylebox_override(look, StyleBoxEmpty.new())
	_ouvrir.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_ouvrir.accessibility_name = "Ouvrir la lettre de l’ancien coach"
	_poche.add_child(_ouvrir)
	D.place(_ouvrir, Rect2(Vector2.ZERO, T))
	_ouvrir.pressed.connect(ouvrir)
	_invite = D.button(self, Rect2(largeur / 2.0 - 125, 660, 250, 48), "Ouvrir la lettre", ouvrir, false, "", true, Color.WHITE, "EnveloppeInvite")
	C.style_bouton_contour(_invite, 22)
	var repos := _invite.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
	repos.bg_color = Color(Charte.PANNEAU, .88)
	repos.border_color = Color(C.IVORY, .62)
	_invite.add_theme_stylebox_override("normal", repos)
	_invite.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_invite.focus_mode = Control.FOCUS_NONE
	# Pendant l'ouverture, un clic n'importe où sur la scène la termine ; il ne touche rien d'autre.
	_garde = Control.new()
	_garde.name = "EnveloppeGarde"
	_garde.mouse_filter = Control.MOUSE_FILTER_STOP
	_garde.visible = false
	_garde.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: terminer())
	bloc.add_child(_garde)
	D.place(_garde, Rect2(0, 0, largeur, H))
	if Memoire.enveloppe_ouverte(app, mail): _finir()
	else: _fermer()

func _ready() -> void:
	set_process(etat != POSEE)
	_boutons.call_deferred()

# --- États ----------------------------------------------------------------------------------------------------------------

func _fermer() -> void:
	etat = FERMEE
	temps = 0.0
	_photographier()
	_garde.visible = false
	_ouvrir.visible = true
	_boutons()
	_peindre(0.0)
	set_process(true)

## La lettre a été décachetée : noté dès le geste, quitter le courrier en route ne la referme pas.
func ouvrir() -> void:
	if etat != FERMEE: return
	Memoire.ouvrir_enveloppe(app, mail)
	# Ouverte, donc lue : elle ne retient plus « Continuer ».
	var ui: Variant = app.get("management_ui")
	var reception: Variant = ui.get("reception") if ui != null else null
	if reception is Dictionary and reception.get("marks") is Dictionary: reception.marks.get_or_add(str(mail.get("id", "")), {})["read"] = true
	_lancer(0.0)

func rejouer() -> void:
	if etat != POSEE: return
	_fermer()
	_lancer(-AVANT)

func _lancer(depart: float) -> void:
	_reduit = Entree.mouvement_reduit(app)
	if not anime(app):
		_finir()
		return
	etat = OUVERTURE
	temps = depart
<<<<<<< HEAD
	_son = 0
=======
>>>>>>> origin/main
	_ouvrir.visible = false
	_garde.visible = true
	_boutons()
	set_process(true)

func terminer() -> void:
<<<<<<< HEAD
	if etat != OUVERTURE: return
	_couper_sons()
	_finir()
=======
	if etat == OUVERTURE: _finir()
>>>>>>> origin/main

func _finir() -> void:
	etat = POSEE
	temps = FIN
	_leve = 0.0
	_rendre_feuille()
	_garde.visible = false
	_ouvrir.visible = false
	modulate.a = 1.0
	bureau.modulate.a = 1.0
	_peindre(FIN)
	_boutons()
	set_process(false)

## Entrée ou Espace quand l'enveloppe est à l'écran : vrai si le geste était pour elle. `clavier` : on se déplace au
## clavier, un autre bouton ciblé garde alors sa touche.
func touche(e: InputEvent, clavier := false) -> bool:
	var k := e as InputEventKey
	if k == null or not k.pressed or not is_visible_in_tree() or etat == POSEE or not anime(app): return false
	if k.keycode not in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] or k.ctrl_pressed or k.alt_pressed or k.meta_pressed or k.shift_pressed: return false
	if etat == OUVERTURE:
		if not k.echo: terminer()
		return true
	var cible := get_viewport().gui_get_focus_owner()
	if cible is LineEdit or cible is TextEdit: return false
	if clavier and cible is BaseButton and cible != _ouvrir and not cible.has_meta("message_id"): return false
	if not k.echo: ouvrir()
	return true

## Dans le jeu, les raccourcis de la coque (ui/raccourcis_clavier.gd) passent d'abord et appellent `touche`.
func _input(e: InputEvent) -> void:
	if not e is InputEventKey or app.has_node("RaccourcisClavier"): return
	if PetiteFenetre.ouverte(get_tree()) == null and touche(e): get_viewport().set_input_as_handled()

## Sous la lettre : « Voir le calendrier » et « Revoir l'ouverture » n'apparaissent qu'une fois la lettre posée.
func _boutons() -> void:
	if not is_inside_tree(): return
	var page: Node = self
	while page != null and page.name != &"InboxReadingScroll": page = page.get_parent()
	if page == null: return
	for nom: String in [BOUTON, "InboxClubMailOpen"]:
		var b := page.get_parent().find_child(nom, true, false) as Button
		if b == null: continue
		var vient := etat == POSEE and not b.visible and is_processing() and anime(app) and not Entree.mouvement_reduit(app)
		b.visible = etat == POSEE
		b.modulate.a = 1.0
		if vient:
			b.modulate.a = 0.0
			b.create_tween().tween_property(b, "modulate:a", 1.0, .2).set_trans(Tween.TRANS_SINE)

func _process(delta: float) -> void:
	if etat == FERMEE:
		var vise := 1.0 if _ouvrir.is_hovered() or _ouvrir.has_focus() or _invite.is_hovered() else 0.0
		if is_equal_approx(_leve, vise): return
		_leve = vise if Entree.mouvement_reduit(app) else move_toward(_leve, vise, delta / .14)
		_peindre(0.0)
	elif etat == OUVERTURE:
		# Une image longue (chargement) ne fait pas sauter le mouvement.
		temps += minf(delta, .05) * (1.0 if _reduit else vitesse())
		if _reduit:
			if temps >= FONDU: _finir()
			else: _fondre(temps / FONDU)
		elif temps >= FIN: _finir()
<<<<<<< HEAD
		else:
			_peindre(maxf(temps, 0.0))
			_sonner()

## Les sons de la partition dont l'heure est venue ; « pose » seulement si un papier se pose vraiment.
func _sonner() -> void:
	while _son < SONS.size() and temps >= float(SONS[_son][1]):
		var id: String = SONS[_son][0]
		_son += 1
		if id.begins_with("pose-") and int(id.trim_prefix("pose-")) > _objets.size(): continue
		var son: Variant = app.get("soundscape")
		if is_instance_valid(son) and son.has_method("jouer_geste"): son.jouer_geste(id, vitesse())

func _couper_sons() -> void:
	var son: Variant = app.get("soundscape") if is_instance_valid(app) else null
	if is_instance_valid(son) and son.has_method("couper_gestes"): son.couper_gestes()

## Courrier quitté en route : le papier se tait aussi.
func _exit_tree() -> void:
	if etat == OUVERTURE: _couper_sons()
=======
		else: _peindre(maxf(temps, 0.0))
>>>>>>> origin/main

## Animations réduites : l'enveloppe s'efface, la lettre posée apparaît. Aucun déplacement.
func _fondre(x: float) -> void:
	if x < .5:
		modulate.a = 1.0 - maxf(x, 0.0) * 2.0
		return
	if _rangee():
		_rendre_feuille()
		_peindre(FIN)
	modulate.a = x * 2.0 - 1.0
	bureau.modulate.a = modulate.a

# --- Dessin ---------------------------------------------------------------------------------------------------------------

static func _part(t: float, de: float, a: float) -> float: return clampf((t - de) / (a - de), 0.0, 1.0)
static func _sin(x: float) -> float: return .5 - .5 * cos(PI * x)
static func _cub(x: float) -> float: return 1.0 - pow(1.0 - x, 3.0)
static func _cub2(x: float) -> float: return 4.0 * x * x * x if x < .5 else 1.0 - pow(2.0 - 2.0 * x, 3.0) / 2.0

func _dim_feuille() -> Vector2: return _feuille.size / C.density

func _peindre(t: float) -> void:
	# L'enveloppe : au fond du tiroir, un peu de travers ; elle descend pour laisser la place au rabat, puis glisse sous la lettre.
	var descend := _sin(_part(t, .30, 1.04))
	var range_ := _cub2(_part(t, 1.80, LISIBLE))
	var centre := Vector2(largeur / 2.0, lerpf(376.0, 500.0, descend) + 5.0 * _cub(_part(t, T_SORTIE[0], T_SORTIE[1])) - 7.0 * _leve).lerp(Vector2(468, 489), range_)
	var tourne := deg_to_rad(lerpf(lerpf(-2.6, -1.4, descend), 1.9, range_))
	var appui := _part(t, 0.0, .09) * (1.0 - _part(t, .09, .26))
	var ech := 1.0 - .016 * appui + .010 * _leve
	for n: Control in [_dos, _poche]:
		n.position = (centre - T / 2.0) * C.density
		n.rotation = tourne
		n.scale = Vector2.ONE * ech
	_caler(_ombre, centre, tourne, ech, T)
	_ombre.position = (centre - T / 2.0 + Vector2(-90, -60)) * C.density
	_ombre.pivot_offset = (T / 2.0 + Vector2(90, 60)) * C.density
	_ombre.rotation = tourne
	_ombre.scale = Vector2.ONE * ech
	_regle(_ombre, "hauteur", maxf(_leve, .5 * descend * (1.0 - range_)))
	for r: ColorRect in _envs: _caler(r, centre, tourne, ech, T)
	# Le cachet casse, puis le rabat bascule ; il change de plan quand on le voit par la tranche.
	var brisure := _part(t, T_CACHET[0], T_CACHET[1])
	var angle := PI / 2.0 * pow(_part(t, T_RABAT[0], T_RABAT[1]), 2.0) + PI / 2.0 * _cub(_part(t, T_RABAT[1], T_RABAT[2]))
	_rabat_ferme.visible = angle < PI / 2.0
	_rabat_ouvert.visible = not _rabat_ferme.visible
	for r: ColorRect in _envs:
		_regle(r, "angle", angle)
		_regle(r, "brisure", brisure)
	_cachet.position = (Vector2(T.x / 2.0, RABAT - 4.0) + Vector2(-90, -90) + Vector2(-3.0, 7.0) * _cub(brisure)) * C.density
	_cachet.rotation = -.07 * _cub(brisure)
	# La lettre pliée monte derrière la poche, passe devant une fois sortie, se déplie et prend sa place.
	var monte := _cub2(_part(t, T_SORTIE[0], T_SORTIE[1]))
	var sortie := Transform2D(tourne, centre) * (Vector2(0, lerpf(150.0, -119.0, monte) - T.y / 2.0) * ech)
	var va := _sin(_part(t, T_BAS[0], 2.24))
	var dim := _dim_feuille()
	var but := (Vector2(_place_feuille[0]) + _feuille.size / 2.0) / C.density
	var ou := sortie.lerp(but, va)
	var penche := lerp_angle(tourne, float(_place_feuille[1]), va)
	var devant := t >= T_SORTIE[1]
	if devant != (_lettre.get_index() > _poche.get_index()): move_child(_lettre, _poche.get_index())
	_lettre.visible = t > T_RABAT[1] and etat != POSEE
	_lettre.position = (ou - dim / 2.0 + Vector2(-150, -90)) * C.density
	_lettre.pivot_offset = (dim / 2.0 + Vector2(150, 90)) * C.density
	_lettre.rotation = penche
	_caler(_lettre, ou, penche, 1.0, dim)
	_regle(_lettre, "plis", Vector2(PI * (1.0 - _sin(_part(t, T_HAUT[0], T_HAUT[1]))), PI * (1.0 - _sin(_part(t, T_BAS[0], T_BAS[1])))))
	_regle(_lettre, "hauteur", sin(PI * _part(t, T_SORTIE[0] + .06, LISIBLE)))
	# Le tiroir s'efface sous la lettre qui s'ouvre.
	var ferme := _sin(_part(t, 1.76, 2.20))
	_tiroir.visible = ferme < 1.0
	_tiroir.modulate.a = 1.0 - ferme
	_invite.modulate.a = 1.0 - _part(t, 0.0, .12)
	_invite.visible = etat == FERMEE or (etat == OUVERTURE and t < .12)
	# Ce qu'il a laissé avec : un objet après l'autre, venu de l'enveloppe.
	for i in _objets.size():
		var o: Control = _objets[i][0]
		var x := _part(t, T_OBJET[0] + T_OBJET[1] * i, T_OBJET[0] + T_OBJET[1] * i + T_OBJET[2])
		var e := _cub(x)
		o.visible = x > 0.0
<<<<<<< HEAD
		o.modulate.a = minf(1.0, x * 24.0)
=======
		o.modulate.a = minf(1.0, x * 10.0)
>>>>>>> origin/main
		o.position = Vector2(_objets[i][1]) + Vector2(-100, 24 if i == 0 else -16) * C.density * (1.0 - e)
		o.scale = Vector2.ONE * (1.0 + .08 * (1.0 - e))
		o.rotation_degrees = float(_objets[i][2]) + 7.0 * (1.0 - e)
		var ombre := o.get_node_or_null("OmbrePortee") as ColorRect
		if ombre != null: _regle(ombre, "hauteur", 1.0 - e)
	# Dès que la lettre est posée, la vraie feuille remplace son image ; la signature s'écrit en dernier.
	if t >= LISIBLE and _rangee(): _rendre_feuille()
	if t >= LISIBLE: _lettre.visible = false
	_signer(t)

func _signer(t: float) -> void:
	var auteur := _feuille.get_node_or_null("SignatureLettre") as Label
	if auteur == null: return
	# La plume ralentit entre deux mots.
	var x := _part(t, T_PLUME[0], T_PLUME[1])
	x += sin(x * TAU * 2.0) * .035
	var gauche := auteur.size.x / C.density - float(auteur.get_meta("encre", auteur.size.x / C.density))
	(auteur.material as ShaderMaterial).set_shader_parameter("devoile", 1.0e5 if t >= FIN else lerpf(gauche, auteur.size.x / C.density + 50.0, x))
	auteur.visible = _feuille.get_parent() == bureau
	for paire: Array in [["SignatureTrait"] + T_TRAIT, ["SignatureClub"] + T_CLUB]:
		var n := _feuille.get_node_or_null(paire[0]) as Control
		if n == null: continue
		n.visible = auteur.visible
		n.modulate.a = 1.0 if t >= FIN else _part(t, paire[1], paire[2])

## La feuille passe dans une petite scène à part : son image se plie et se déplie, à la taille exacte de l'écran.
func _photographier() -> void:
	if not anime(app) or Entree.mouvement_reduit(app):
		_feuille.visible = false
		return
	if _page == null:
		_page = SubViewport.new()
		_page.name = "EnveloppePage"
		_page.disable_3d = true
		_page.transparent_bg = false
		_page.gui_disable_input = true
		add_child(_page)
	_page.size = Vector2i(_feuille.size)
	if _feuille.get_parent() != _page:
		_feuille.get_parent().remove_child(_feuille)
		_page.add_child(_feuille)
	_feuille.position = Vector2.ZERO
	_feuille.rotation = 0.0
	(_feuille.material as ShaderMaterial).set_shader_parameter("force", 0.0)
	_signer(0.0)
	_page.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_regle(_lettre, "page", _page.get_texture())

func _rangee() -> bool: return _feuille.get_parent() != bureau or not _feuille.visible

func _rendre_feuille() -> void:
	_feuille.visible = true
	if _feuille.get_parent() == bureau: return
	_feuille.get_parent().remove_child(_feuille)
	bureau.add_child(_feuille)
	bureau.move_child(_feuille, 0)
	_feuille.position = _place_feuille[0]
	_feuille.rotation = _place_feuille[1]
	(_feuille.material as ShaderMaterial).set_shader_parameter("force", 1.0)
	if _page != null: _page.render_target_update_mode = SubViewport.UPDATE_DISABLED

# --- Outils ---------------------------------------------------------------------------------------------------------------

func _repere(nom: String) -> Control:
	var c := Control.new()
	c.name = nom
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	D.place(c, Rect2(Vector2.ZERO, T))
	c.pivot_offset = c.size / 2.0
	return c

func _piece(parent: Control, genre: int, zone: Rect2, nom := "") -> ColorRect:
	var r := ColorRect.new()
	if not nom.is_empty(): r.name = nom
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = SHADER
	r.material = m
	parent.add_child(r)
	D.place(r, zone)
	_regle(r, "piece", genre)
	_regle(r, "origine", zone.position)
	_regle(r, "u", C.density)
	if genre < 4: _envs.append(r)
	return r

static func _regle(r: ColorRect, cle: String, v: Variant) -> void: (r.material as ShaderMaterial).set_shader_parameter(cle, v)

## Place du repère d'une pièce sur le bureau : la lampe l'éclaire là où elle est.
func _caler(r: ColorRect, centre: Vector2, tourne: float, ech: float, dim: Vector2) -> void:
	var axe := Vector2.from_angle(tourne) * ech
	var coin := -dim / 2.0
	if r == _cachet: coin += Vector2(T.x / 2.0, RABAT - 4.0)
	_regle(r, "org", centre + Vector2(axe.x * coin.x - axe.y * coin.y, axe.y * coin.x + axe.x * coin.y))
	_regle(r, "axe", axe)

## Cire et doublure dans la couleur du club ; club blanc, noir ou gris : cire bordeaux.
func _teindre() -> void:
	var club: Dictionary = app.model.get("club", {}) if app.model.get("club") is Dictionary else {}
	if club.is_empty(): return
	var c: Color = Tenue.couleurs(club)[0]
	var cire := Color.from_hsv(c.h, clampf(c.s * 1.35, .45, .86), clampf(c.v, .40, .58)) if c.s > .16 and c.v > .14 else Color("741c22")
	_regle(_cachet, "cire", cire)
	var doublure := Color.from_hsv(c.h, clampf(c.s, 0.0, .70), clampf(c.v * .62, .17, .40))
	for r: ColorRect in _envs:
		_regle(r, "cire", cire)
		_regle(r, "doublure", doublure)
	# Le blason, dessiné une fois à part, donne son relief à la cire.
	var v := SubViewport.new()
	v.name = "EnveloppeBlason"
	v.size = Vector2i(160, 160)
	v.transparent_bg = true
	v.disable_3d = true
	v.gui_disable_input = true
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(v)
	var ecu := G.crest(club, 160)
	v.add_child(ecu)
	ecu.position = Vector2.ZERO
	ecu.size = Vector2(160, 160)
	for r: ColorRect in _envs: _regle(r, "blason", v.get_texture())
