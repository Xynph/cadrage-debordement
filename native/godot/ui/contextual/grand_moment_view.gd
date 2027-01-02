extends Control
## Grands moments du club (demande de Léo, 02/01/2027) : titre, montée, qualification pour une finale, finale perdue. Plein écran
## ouvert par director.gd le jour où le moment arrive (grand_moment_memoire.gd), ou depuis Club › Histoire › Souvenirs.
##   titre          la coupe levée, le tour d'honneur, le panneau de la montée si le titre fait monter, puis la une du lendemain
##                  sur la table du club et les visages de la saison
##   montee         le vestiaire, puis le panneau à volets du stade qui passe d'une division à l'autre au lever du jour
##   finale         la coupe seule sous un projecteur, les deux blasons, le billet et les talons des tours passés
##   finale_perdue  les joueurs qui rentrent sous la pluie : pas de confettis, pas de doré, le chemin parcouru
## Un clic, Entrée, Espace ou Échap passe la partie en cours (titre, puis montée) et mène à l'écran souvenir ; de là, « Continuer »
## et « Revoir la scène ».
## Toute l'image dépend du seul `temps`. Animations réduites : l'écran souvenir en fondu. Données : une fiche de
## model.grandsMoments (native/engine/grands-moments.cjs) ; un fait inconnu n'est pas dessiné.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Banque = preload("res://ui/banque_images.gd")
const Tenue = preload("res://ui/tenue_club.gd")
const Entree = preload("res://ui/entree_page.gd")
const Kit = preload("res://ui/immersive08/transfert_kit.gd")
const Commune = preload("res://ui/immersive08/fiche_commune.gd")
const Memoire = preload("res://ui/contextual/grand_moment_memoire.gd")
const Air = preload("res://ui/contextual/grand_moment_air.gd")
const Tableau = preload("res://ui/contextual/grand_moment_tableau.gd")
const Habit = preload("res://ui/contextual/grand_moment_tenue.gd")
const PHOTO := preload("res://ui/contextual/grand_moment_photo.gdshader")
const PAPIER := preload("res://ui/contextual/grand_moment_papier.gdshader")
const TEXTES := "res://ui/contextual/grands-moments.json"

const FIN := {"titre": 7.6, "montee": 5.9, "finale": 6.2, "finale_perdue": 6.4}
## Titre : le flash, la fin du tour d'honneur, la table, la fin. Avec la montée, tout se resserre et le panneau s'intercale.
const TITRE := {"flash": 3.0, "tour": 5.35, "table": 5.3, "fin": 7.6}
const TITRE_MONTEE := {"flash": 2.6, "tour": 4.3, "panneau": 4.3, "table": 7.3, "fin": 9.8}
## Panneau de la montée : départ des volets et arrivée du mot, depuis son apparition.
const VOLETS := .4
const MOT_MONTEE := 1.85
const PANNEAU_SEUL := 1.2
## Juste après l'ouverture, un clic de trop (« Valider » appuyé deux fois) ne coupe pas la scène.
const SURSIS := .45
## À l'arrivée de l'écran souvenir, « Continuer » et les touches attendent : le clic qui coupe ne ferme pas.
const RETENUE := .5
const FONDU := .3
const JOURS := ["dimanche", "lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi"]
const MOIS := ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre", "novembre", "décembre"]
const PHASES := {"barrage": "Barrage", "r16": "Huitième", "quarter": "Quart", "semi": "Demi-finale", "third-place": "Petite finale", "final": "Finale", "access": "Barrage", "promotion": "Barrage", "elimination": "Barrage"}
const NOMBRES := ["", "Un point", "Deux points", "Trois points", "Quatre points", "Cinq points"]
const NUIT := Color("05090a")

static var _textes: Dictionary = {}

enum { SCENE, SOUVENIR }
var director: Node
var app: Control
var fiche: Dictionary = {}
var etat := SCENE
var temps := 0.0
var genre := "titre"
var tour := 0
## Ouvert depuis les Souvenirs : directement l'écran souvenir.
var relecture := false
var _cle := ""
var _taille := Vector2.ZERO
var _ouvert := 0.0
var _k := 1.0
var _toile: Control
var _plans: Dictionary = {}
var _pieces: Array = []
var _air: Control
var _panneau: Control
var _boutons: Array = []
var _t: Dictionary = TITRE
var _passer: Control
var _club: Dictionary = {}
var _c1 := Color.WHITE
var _c2 := Color.WHITE

func _ready() -> void:
	name = "ContextualGrandMoment"
	app = director.app
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	get_viewport().size_changed.connect(func() -> void: if not fiche.is_empty(): _batir())

func update_frame(_model: Dictionary, data: Dictionary = {}) -> void:
	if data.is_empty() or str(data.get("cle", "")) + str(data.get("relecture", false)) == _cle: return
	fiche = data
	_cle = str(data.get("cle", "")) + str(data.get("relecture", false))
	genre = str(data.get("genre", "titre"))
	if not FIN.has(genre): genre = "titre"
	_t = TITRE_MONTEE if genre == "titre" and data.get("arrivee") is Dictionary else TITRE
	tour = int(data.get("tour", 0))
	relecture = bool(data.get("relecture", false))
	temps = 0.0
	_ouvert = 0.0
	etat = SOUVENIR if relecture or Entree.mouvement_reduit(app) else SCENE
	_batir()

## Durée de la scène.
func fin() -> float: return float(_t.fin) if genre == "titre" else float(FIN[genre])

# --- Conduite ---------------------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	# Une image longue (chargement des photos) ne fait pas sauter la scène.
	var pas := minf(delta, .05)
	_ouvert += pas
	if etat == SCENE:
		temps += pas
		if temps >= fin(): _poser()
		else: _peindre(temps)
	else:
		modulate.a = minf(1.0, _ouvert / FONDU) if relecture or Entree.mouvement_reduit(app) else 1.0
		if _ouvert > 1.0: set_process(false)

func _poser() -> void:
	etat = SOUVENIR
	temps = fin()
	_peindre(temps)
	_montrer_boutons()
	_ouvert = 0.0
	director.moment_vu()
	set_process(true)

func rejouer() -> void:
	if etat != SOUVENIR: return
	etat = SCENE
	temps = 0.0
	_ouvert = 0.0
	modulate.a = 1.0
	_montrer_boutons()
	_peindre(0.0)
	set_process(true)

## Clic ou touche : coupe la scène, puis ferme l'écran souvenir.
func avancer() -> void:
	if etat == SCENE:
		if _ouvert < SURSIS: return
		# Champion et promu : le clic passe du titre à la montée, le suivant au souvenir.
		if genre == "titre" and _t.has("panneau") and temps < float(_t.panneau):
			temps = float(_t.panneau)
			_ouvert = 0.0
		else: _poser()
	else: fermer()

func fermer() -> void:
	if etat == SOUVENIR and _ouvert < RETENUE: return
	director.fermer_moment()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and etat == SCENE: avancer()

func _input(e: InputEvent) -> void:
	var t := e as InputEventKey
	if t == null or not t.pressed or not is_visible_in_tree(): return
	var code: int = t.keycode if t.keycode != 0 else t.physical_keycode
	if code not in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]: return
	# « Revoir la scène » ciblé au clavier garde sa touche.
	var cible := get_viewport().gui_get_focus_owner()
	if etat == SOUVENIR and code != KEY_ESCAPE and cible is BaseButton and cible in _boutons: return
	get_viewport().set_input_as_handled()
	if not t.echo: avancer()

# --- Construction -----------------------------------------------------------------------------------------------------------

static func textes() -> Dictionary:
	if _textes.is_empty():
		var lu: Variant = JSON.parse_string(FileAccess.get_file_as_string(TEXTES))
		if lu is Dictionary: _textes = lu
	return _textes

func _phrase(cle: String) -> String:
	var liste: Variant = textes().get(genre, {}).get(cle)
	# « Ce soir » ne se dit que le soir même.
	if liste is Array and str(fiche.get("date", "")) != str(app.model.get("meta", {}).get("calendarToday", "")).left(10):
		liste = liste.filter(func(p: String) -> bool: return not p.begins_with("Ce soir"))
	return str(liste[posmod(tour, liste.size())]) if liste is Array and not liste.is_empty() else ""

func _batir() -> void:
	for n: Node in get_children():
		remove_child(n)
		n.queue_free()
	_plans.clear()
	_pieces.clear()
	_boutons.clear()
	_panneau = null
	_air = null
	_taille = get_viewport_rect().size
	var avant := C.density
	C.configure(_taille.y, _taille.x)
	_k = minf(_taille.x / 2560.0, _taille.y / 1440.0)
	C.density = _k
	_club = app.model.get("club", {}) if app.model.get("club") is Dictionary else {}
	var couleurs := Tenue.couleurs(_club)
	_c1 = couleurs[0]
	_c2 = couleurs[1]
	var fond := ColorRect.new()
	fond.color = NUIT
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fond)
	fond.size = _taille
	call("_scene_" + genre)
	_commandes()
	C.density = avant
	_peindre(temps if etat == SCENE else fin())
	_montrer_boutons()
	set_process(true)

## Gabarit 2560 × 1440 centré, pour les textes et les objets ; les photos, elles, remplissent la fenêtre.
func _gabarit(nom: String) -> Control:
	var t := Control.new()
	t.name = nom
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(t)
	t.size = Vector2(2560, 1440) * _k
	t.position = ((_taille - t.size) / 2.0).round()
	return t

func _photo(parent: Control, id: String, zone := Rect2(), reglages := {}) -> TextureRect:
	var r := TextureRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	var m := ShaderMaterial.new()
	m.shader = PHOTO
	var neutre := Banque.version_neutre(id)
	r.texture = Banque.texture(neutre if not neutre.is_empty() and not Habit.reperes(id).is_empty() else id)
	if not neutre.is_empty(): Habit.habiller(m, id, _club)
	r.material = m
	parent.add_child(r)
	if zone.has_area(): D.place(r, zone)
	else:
		r.size = _taille
	_regle(r, "taille", r.size)
	for cle: String in reglages: _regle(r, cle, reglages[cle])
	return r

static func _regle(n: CanvasItem, cle: String, v: Variant) -> void:
	(n.material as ShaderMaterial).set_shader_parameter(cle, v)

func _papier(parent: Control, zone: Rect2, couleur: Color, reglages := {}) -> ColorRect:
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = PAPIER
	r.material = m
	parent.add_child(r)
	D.place(r, zone)
	_regle(r, "taille", zone.size)
	_regle(r, "papier", couleur)
	for cle: String in reglages: _regle(r, cle, reglages[cle])
	return r

## Objet posé sur la table : un repère (centre, angle) qui porte son ombre et son papier.
func _objet(parent: Control, zone: Rect2, angle: float, couleur: Color, reglages := {}) -> Control:
	var o := Control.new()
	o.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(o)
	D.place(o, zone)
	o.pivot_offset = o.size / 2.0
	o.rotation_degrees = angle
	var ombre := _papier(o, Rect2(-34, -14, zone.size.x + 50, zone.size.y + 62), Color.BLACK, {"ombre": 42.0})
	ombre.name = "Ombre"
	ombre.color.a = .62
	_papier(o, Rect2(Vector2.ZERO, zone.size), couleur, reglages).name = "Papier"
	o.set_meta("pose", [o.position, angle])
	return o

func _texte(parent: Control, zone: Rect2, valeur: String, police: Font, corps: float, couleur: Color, cote := HORIZONTAL_ALIGNMENT_LEFT, nom := "", lignes := 1) -> Label:
	var l := Label.new()
	l.text = valeur
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not nom.is_empty(): l.name = nom
	l.horizontal_alignment = cote
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", police)
	l.add_theme_color_override("font_color", couleur)
	# Jamais coupé : le corps descend jusqu'à tenir dans la place, sans passer sous 12 px.
	var place := zone.size * _k
	var px := maxi(12, roundi(corps * _k))
	while px > 12:
		var t := police.get_multiline_string_size(valeur, cote, place.x if lignes > 1 else -1, px)
		if lignes == 1 and t.x <= place.x or lignes > 1 and t.x <= place.x and t.y * 1.1 <= place.y: break
		px -= 1
	# Sans clip_text, un texte à la ligne garde la hauteur calculée avant d'avoir sa largeur.
	if lignes > 1:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.clip_text = true
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_constant_override("line_spacing", 0)
	parent.add_child(l)
	D.place(l, zone)
	return l

## Deux lignes de longueur voisine plutôt qu'un mot seul sur la seconde.
func _equilibrer(valeur: String, police: Font, corps: float, largeur: float) -> String:
	if police.get_string_size(valeur, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(corps)).x <= largeur: return valeur
	# D'abord la fin d'une phrase, si chaque moitié tient.
	var point := valeur.find(". ")
	if point > 0:
		var moitie := [valeur.left(point + 1), valeur.substr(point + 2)]
		if moitie.all(func(x: String) -> bool: return police.get_string_size(x, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(corps)).x <= largeur): return "\n".join(moitie)
	var mots := valeur.split(" ")
	var meilleur := valeur
	var ecart := INF
	for i in range(1, mots.size()):
		var a := " ".join(mots.slice(0, i))
		var b := " ".join(mots.slice(i))
		var e := absf(police.get_string_size(a, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(corps)).x - police.get_string_size(b, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(corps)).x)
		if e < ecart:
			ecart = e
			meilleur = a + "\n" + b
	return meilleur

## Texte posé sur une photo : une ombre douce le détache sans cadre.
func _sur_photo(l: Label) -> Label:
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .55))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", maxi(1, roundi(3 * _k)))
	l.add_theme_constant_override("shadow_outline_size", clampi(l.get_theme_font_size("font_size") / 7, 1, 10))
	return l

## Écusson. `pose` : sur un papier de travers, son image lissée remplace le contrôle (bords nets). L'écusson de la banque a
## de grandes marges transparentes : il déborde de sa place pour la remplir.
func _ecusson(parent: Control, club: Dictionary, zone: Rect2, pose := false) -> Control:
	if G.crest_texture(club) == null and not G.identity(club).get("blason") is Dictionary: zone = zone.grow(zone.size.x * .24)
	var e: Control
	var image: Texture2D = G.crest_surface_texture(club) if pose else null
	if image != null:
		var t := TextureRect.new()
		t.texture = image
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		e = t
	else: e = G.crest(club, roundi(zone.size.x * _k))
	e.mouse_filter = Control.MOUSE_FILTER_IGNORE
	e.custom_minimum_size = Vector2.ZERO
	e.tooltip_text = ""
	parent.add_child(e)
	D.place(e, zone)
	return e

## Entrée d'une pièce : `t0`, durée, décalage de départ. Posée, elle est à sa place exacte.
func _entre(n: Control, t0: float, duree := .5, decalage := Vector2(0, 34)) -> Control:
	_pieces.append([n, t0, duree, n.position, decalage * _k])
	return n

func _confettis(nombre: int, depart: float, couleurs: Array[Color], type := "confettis") -> void:
	_air = Air.new()
	_air.name = "MomentAir"
	_air.genre = type
	_air.nombre = nombre
	_air.depart = depart
	_air.couleurs = couleurs
	_air.semer(hash(str(fiche.get("cle", ""))))
	add_child(_air)
	_air.size = _taille

func _commandes() -> void:
	var t := _gabarit("MomentCommandes")
	# Jamais sous « Continuer » : un second clic au même endroit ne ferme rien.
	_passer = D.rect(t, Rect2(1452, 1336, 330, 58), Color(Charte.PANNEAU, .62), 999)
	_passer.name = "MomentPasser"
	_texte(_passer, Rect2(10, 4, 310, 50), "Clic pour passer", Charte.TEXTE, 30, Color(Charte.IVOIRE, .9), HORIZONTAL_ALIGNMENT_CENTER)
	var suite := D.button(t, Rect2(2160, 1318, 320, 84), "Fermer" if relecture else "Continuer", fermer, true, "", false, Color.WHITE, "MomentContinuer")
	var revoir := D.button(t, Rect2(1822, 1318, 316, 84), "Revoir la scène", rejouer, false, "", false, Color.WHITE, "MomentRevoir")
	var fond := revoir.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
	fond.bg_color = Color(Charte.PANNEAU, .86)
	fond.border_color = Color(Charte.IVOIRE, .42)
	revoir.add_theme_stylebox_override("normal", fond)
	for b: Button in [suite, revoir]:
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.tooltip_text = ""
		b.add_theme_font_size_override("font_size", maxi(12, roundi(31 * _k)))
		_boutons.append(b)

func _montrer_boutons() -> void:
	for b: Button in _boutons: b.visible = etat == SOUVENIR
	if etat == SOUVENIR and not _boutons.is_empty() and is_inside_tree(): (_boutons[0] as Button).grab_focus.call_deferred()
	_passer.visible = etat == SCENE

# --- Faits ------------------------------------------------------------------------------------------------------------------

func _nom_competition(c: Variant) -> String: return Memoire.nom_competition(app, c)

func _nom_club() -> String: return G.club_name(_club)

func _eux(a: Variant = null) -> Dictionary:
	var x: Variant = a if a != null else fiche.get("adversaire")
	return Kit.club_vue(app, x.get("id"), str(x.get("nom", ""))) if x is Dictionary else {}

func _score() -> String:
	return "%d – %d" % [int(fiche.pour), int(fiche.contre)] if fiche.get("pour") != null and fiche.get("contre") != null else ""

static func date_longue(iso: String, plus := 0) -> String:
	if iso.length() < 10: return ""
	var d := Time.get_datetime_dict_from_unix_time(int(Time.get_unix_time_from_datetime_string(iso.left(10))) + plus * 86400)
	return "%s %s %s %d" % [JOURS[int(d.weekday)], "1er" if int(d.day) == 1 else str(int(d.day)), MOIS[int(d.month) - 1], int(d.year)]

func _bilan() -> String:
	var b: Variant = fiche.get("bilan")
	if not b is Dictionary or int(b.v) + int(b.n) + int(b.d) == 0: return ""
	var mots: Array[String] = []
	for x: Array in [[int(b.v), "victoire"], [int(b.n), "nul"], [int(b.d), "défaite"]]:
		if x[0] > 0: mots.append("%d %s%s" % [x[0], x[1], "s" if x[0] > 1 else ""])
	return " · ".join(mots)

func _chapeau() -> String:
	if fiche.get("pour") == null or fiche.get("contre") == null: return _phrase("classement")
	var ecart := int(fiche.pour) - int(fiche.contre)
	if ecart == 0: return _phrase("egal")
	if ecart > 0 and ecart <= 5: return _phrase("serre").replace("{ecart}", NOMBRES[ecart])
	return _phrase("large" if ecart >= 15 else "normal")

## Les visages de la saison : capitaine, buteur, meilleur marqueur, jeune. Un joueur aux deux rôles n'a qu'un portrait.
func heros() -> Array:
	var liste: Array = []
	var ajouter := func(j: Variant, role: String, fait: String) -> void:
		if not j is Dictionary or str(j.get("nom", "")).is_empty(): return
		for h: Dictionary in liste:
			if h.id == str(j.id):
				h.role += " et " + role.to_lower()
				h.fait = " · ".join([h.fait, fait].filter(func(x: String) -> bool: return not x.is_empty()))
				return
		var connu: Dictionary = Commune.trouver(app, str(j.id)).get("joueur", {})
		liste.append({"id": str(j.id), "nom": str(connu.get("name", j.nom)), "role": role, "fait": fait, "joueur": connu})
	var c: Variant = fiche.get("capitaine")
	if c is Dictionary: ajouter.call(c, "Capitaine", "%d matchs" % int(c.n) if int(c.get("n", 0)) > 1 else "")
	var b: Variant = fiche.get("realisateur")
	if b is Dictionary: ajouter.call(b, "Meilleur réalisateur", "%d point%s" % [int(b.n), "s" if int(b.n) > 1 else ""])
	var m: Variant = fiche.get("marqueur")
	if m is Dictionary: ajouter.call(m, "Meilleur marqueur", "%d essai%s" % [int(m.n), "s" if int(m.n) > 1 else ""])
	var y: Variant = fiche.get("jeune")
	if y is Dictionary: ajouter.call(y, "Révélation", "%d ans · %d matchs" % [int(y.age), int(y.n)])
	return liste

func _chemin() -> Array:
	var liste: Variant = fiche.get("chemin")
	return liste.slice(-5) if liste is Array else []

## Portrait ; joueur parti depuis : le maillot du club, jamais un visage inventé.
func _visage(parent: Control, zone: Rect2, h: Dictionary) -> void:
	var cadre := ColorRect.new()
	cadre.color = Color("59625f")
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(cadre)
	D.place(cadre, zone)
	var j: Dictionary = h.joueur
	if j.is_empty():
		var maillot := Tenue.maillot(_club, zone.size * _k * .8)
		if maillot == null: return
		maillot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cadre.add_child(maillot)
		D.place(maillot, Rect2(zone.size * .1, zone.size * .8))
		return
	var p := G.portrait(int(j.get("portraitIndex", posmod(hash(str(h.id)), 32))), roundi(zone.size.x * _k), j)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.custom_minimum_size = Vector2.ZERO
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	cadre.add_child(p)
	D.place(p, Rect2(Vector2.ZERO, zone.size))

# --- Le titre ---------------------------------------------------------------------------------------------------------------

func _scene_titre() -> void:
	_plans.coupe = _photo(self, "resultat-titre-trophee-leve", Rect2(), {"horizon": .48, "tribune": Vector4(.62, .36, 1.0, .58)})
	# Tour d'honneur : l'équipe face à sa tribune. L'autre photo sert à la une.
	var tours := ["resultat-finale-gagnee", "resultat-victoire"]
	_plans.tour = _photo(self, tours[tour % 2], Rect2(), {"horizon": .4, "tribune": Vector4(.38, .28, 1.0, .52)})
	var or_ := Color("f2c75c")
	# Entre la photo et les textes : les confettis ne passent jamais devant un mot.
	_confettis(230, .55, [_c1.lightened(.12), _c2, Charte.CREME, or_, _c1.lightened(.25), or_.darkened(.15)])
	var a := _gabarit("MomentCoupe")
	_plans.coupe_texte = a
	_entre(_ecusson(a, _club, Rect2(150, 84, 124, 124)), .9)
	_entre(_sur_photo(_texte(a, Rect2(306, 88, 900, 62), _nom_club(), Charte.TITRE_GRAS, 50, Charte.IVOIRE, HORIZONTAL_ALIGNMENT_LEFT, "MomentClub")), .95)
	_entre(_sur_photo(_texte(a, Rect2(306, 148, 900, 50), _nom_competition(fiche.get("competition")), Charte.TITRE, 38, Charte.DORE, HORIZONTAL_ALIGNMENT_LEFT, "MomentCompetition")), 1.0)
	_plans.mot = _sur_photo(_texte(a, Rect2(140, 226, 1080, 330), _phrase("mot"), Charte.TITRE_FICHE, 300, Charte.IVOIRE, HORIZONTAL_ALIGNMENT_LEFT, "MomentMot"))
	var eux := _eux()
	if not _score().is_empty():
		_entre(_sur_photo(_texte(a, Rect2(150, 534, 430, 130), _score(), Charte.TITRE_FICHE, 100, Charte.IVOIRE, HORIZONTAL_ALIGNMENT_LEFT, "MomentScore")), 1.55)
		if not eux.is_empty():
			_entre(_ecusson(a, eux, Rect2(520, 558, 82, 82)), 1.65)
			_entre(_sur_photo(_texte(a, Rect2(624, 562, 600, 74), G.club_name(eux), Charte.TITRE, 42, Charte.IVOIRE, HORIZONTAL_ALIGNMENT_LEFT, "MomentAdversaire")), 1.7)
	var b := _gabarit("MomentTour")
	_plans.tour_texte = b
	var liste := heros()
	var y := 620.0
	if not liste.is_empty() and str(liste[0].role).begins_with("Capitaine"):
		var cadre := _objet(b, Rect2(170, 250, 380, 470), -3.0, Charte.PAPIER)
		cadre.name = "MomentCapitainePhoto"
		_visage(cadre, Rect2(18, 18, 344, 378), liste[0])
		_border(cadre, Rect2(18, 18, 344, 378), Charte.PAPIER)
		_texte(cadre, Rect2(18, 402, 344, 58), "Capitaine", Charte.TITRE_GRAS, 42, Charte.ENCRE, HORIZONTAL_ALIGNMENT_CENTER)
		_entre(cadre, float(_t.flash) + .2, .6, Vector2(-120, 30))
		_entre(_sur_photo(_texte(b, Rect2(150, 760, 640, 90), str(liste[0].nom), Charte.TITRE_EXTRA, 72, Charte.IVOIRE, HORIZONTAL_ALIGNMENT_LEFT, "MomentCapitaine")), float(_t.flash) + .4)
		y = 850.0
	if not _bilan().is_empty(): _entre(_sur_photo(_texte(b, Rect2(152, y, 640, 60), _bilan(), Charte.TITRE, 42, Charte.IVOIRE, HORIZONTAL_ALIGNMENT_LEFT, "MomentBilan")), float(_t.flash) + .55)
	for z: Rect2 in [Rect2(300, 88, 620, 110), Rect2(150, y + 4.0, 560, 50)]:
		_air.epargne.append(Rect2(b.position + z.position * _k, z.size * _k))
	if _t.has("panneau"): _stade(float(_t.panneau))
	# La une du lendemain, sur la table du club, devant la vitrine.
	_plans.table = _photo(self, "fond-palmares", Rect2(), {"clarte": .74, "lampe": Vector4(.84, .2, .34, .5), "zoom": 1.06, "bas": .35, "flou": 15.0})
	_plans.une = _gabarit("MomentUne")
	_journal(_plans.une)
	var places := [Rect2(1432, 82, 440, 530), Rect2(1972, 112, 440, 530), Rect2(1452, 682, 440, 530), Rect2(1990, 704, 440, 530)]
	var angles := [-3.2, 2.4, 2.0, -2.2]
	for i in mini(liste.size(), 4):
		_entre(_tirage(_plans.une, places[i], angles[i], liste[i]), float(_t.table) + 1.05 + .16 * i, .42, Vector2(160, -90))
	# Le flash d'un photographe fait passer de la coupe au tour d'honneur.
	_plans.flash = ColorRect.new()
	_plans.flash.color = Color("fff6e2")
	_plans.flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_plans.flash)
	_plans.flash.size = _taille

## Tirage photo d'un joueur, posé sur la table.
func _tirage(parent: Control, zone: Rect2, angle: float, h: Dictionary) -> Control:
	var o := _objet(parent, zone, angle, Charte.PAPIER_CLAIR)
	o.name = "MomentHeros_" + str(h.id).validate_node_name()
	_visage(o, Rect2(20, 20, zone.size.x - 40, zone.size.y - 168), h)
	_border(o, Rect2(20, 20, zone.size.x - 40, zone.size.y - 168), Charte.PAPIER_CLAIR)
	_texte(o, Rect2(20, zone.size.y - 146, zone.size.x - 40, 52), str(h.nom), Charte.TITRE_EXTRA, 42, Charte.ENCRE, HORIZONTAL_ALIGNMENT_CENTER, "Nom")
	_texte(o, Rect2(20, zone.size.y - 96, zone.size.x - 40, 40), str(h.role), Charte.TITRE, 32, Charte.ENCRE_2, HORIZONTAL_ALIGNMENT_CENTER, "Role")
	if not str(h.fait).is_empty(): _texte(o, Rect2(20, zone.size.y - 56, zone.size.x - 40, 44), str(h.fait), Charte.TITRE_GRAS, 36, Charte.OR_ENCRE, HORIZONTAL_ALIGNMENT_CENTER, "Fait")
	return o

func _journal(parent: Control) -> void:
	var l := 1180.0
	var o := _objet(parent, Rect2(110, 48, l, 1344), -1.4, Charte.PAPIER, {"pli": .622, "grain": .055})
	o.name = "MomentJournal"
	_plans.journal = o
	var encre := Charte.ENCRE
	_texte(o, Rect2(50, 20, l - 100, 84), "Le Journal du club", Charte.journal_titre(900), 68, encre, HORIZONTAL_ALIGNMENT_CENTER)
	_trait(o, Rect2(50, 110, l - 100, 4), encre)
	_texte(o, Rect2(50, 118, 560, 38), _majuscule(date_longue(str(fiche.get("date", "")), 1)), Charte.journal_texte(500), 25, encre)
	_texte(o, Rect2(l - 650, 118, 600, 38), _nom_competition(fiche.get("competition")), Charte.journal_texte(500), 25, encre, HORIZONTAL_ALIGNMENT_RIGHT, "JournalCompetition")
	_trait(o, Rect2(50, 160, l - 100, 2), encre)
	_texte(o, Rect2(50, 160, l - 100, 180), _phrase("une" if not _score().is_empty() else "une_classement"), Charte.journal_titre(900), 142, encre, HORIZONTAL_ALIGNMENT_CENTER, "JournalUne")
	_photo(o, ["resultat-victoire", "resultat-finale-gagnee"][tour % 2], Rect2(50, 356, l - 100, 470), {"centre": Vector2(.63, .44), "zoom": 1.42, "clarte": 1.16, "couleur": .82})
	_texte(o, Rect2(50, 838, l - 100, 104), _chapeau(), Charte.journal_titre(700), 44, encre, HORIZONTAL_ALIGNMENT_CENTER, "JournalChapeau", 2)
	var y := 956.0
	var eux := _eux()
	if not _score().is_empty():
		_trait(o, Rect2(50, y, l - 100, 2), encre)
		_ecusson(o, _club, Rect2(64, y + 16, 92, 92), true)
		_texte(o, Rect2(172, y + 14, 250, 96), _nom_club(), Charte.journal_titre(700), 32, encre, HORIZONTAL_ALIGNMENT_LEFT, "", 2)
		_texte(o, Rect2(l / 2.0 - 170, y + 10, 340, 104), _score(), Charte.journal_titre(900), 84, encre, HORIZONTAL_ALIGNMENT_CENTER, "JournalScore")
		if not eux.is_empty():
			_ecusson(o, eux, Rect2(l - 156, y + 16, 92, 92), true)
			_texte(o, Rect2(l - 422, y + 14, 250, 96), G.club_name(eux), Charte.journal_titre(700), 32, encre, HORIZONTAL_ALIGNMENT_RIGHT, "", 2)
		y += 124.0
	_trait(o, Rect2(50, y, l - 100, 2), encre)
	# Le chemin : les tours d'avant la finale ; sans phases finales, le bilan de la saison.
	var tours := _chemin().filter(func(x: Dictionary) -> bool: return str(x.get("phase", "")) != "final")
	var w := (l - 100) / maxf(1.0, tours.size())
	for i in tours.size():
		var x := 50 + i * w
		if i > 0: _trait(o, Rect2(x, y + 16, 2, 116), Color(encre, .4))
		_texte(o, Rect2(x + 12, y + 8, w - 24, 36), str(PHASES.get(str(tours[i].phase), "")), Charte.journal_texte(600), 27, encre, HORIZONTAL_ALIGNMENT_CENTER)
		_texte(o, Rect2(x + 12, y + 42, w - 24, 56), "%d – %d" % [int(tours[i].pour), int(tours[i].contre)], Charte.journal_titre(800), 44, encre, HORIZONTAL_ALIGNMENT_CENTER)
		_texte(o, Rect2(x + 12, y + 98, w - 24, 36), str(tours[i].adversaire.nom), Charte.journal_texte(500), 25, encre, HORIZONTAL_ALIGNMENT_CENTER)
	if not tours.is_empty():
		y += 140.0
		_trait(o, Rect2(50, y, l - 100, 2), encre)
	var suite: Array[String] = []
	if fiche.get("arrivee") is Dictionary: suite.append("La saison prochaine : " + _nom_competition(fiche.arrivee))
	if not _bilan().is_empty(): suite.append(_bilan())
	if not suite.is_empty(): _texte(o, Rect2(50, y + 8, l - 100, 1344 - y - 22), "\n".join(suite), Charte.journal_texte(600), 34, encre, HORIZONTAL_ALIGNMENT_CENTER, "JournalSaison", 2)

## Filet d'imprimerie : lissé, il reste net quand la feuille est de travers.
func _trait(parent: Control, zone: Rect2, couleur: Color) -> void:
	_papier(parent, zone.grow(.35), couleur, {"grain": 0.0}).color.a = couleur.a

## Bords d'une photo collée sur un papier de travers : quatre filets de la couleur du papier couvrent ses marches.
func _border(parent: Control, zone: Rect2, papier: Color) -> void:
	var e := 4.0
	for b: Rect2 in [Rect2(zone.position - Vector2(e, e), Vector2(zone.size.x + e * 2, e + 1.5)), Rect2(zone.position.x - e, zone.end.y - 1.5, zone.size.x + e * 2, e + 1.5),
			Rect2(zone.position - Vector2(e, e), Vector2(e + 1.5, zone.size.y + e * 2)), Rect2(zone.end.x - 1.5, zone.position.y - e, e + 1.5, zone.size.y + e * 2)]:
		_papier(parent, b, papier.darkened(.07), {"grain": 0.0})

static func _majuscule(x: String) -> String: return x.left(1).to_upper() + x.substr(1)

# --- La montée --------------------------------------------------------------------------------------------------------------

func _scene_montee() -> void:
	_plans.vestiaire = _photo(self, "vestiaire-victoire", Rect2(), {"horizon": .6})
	var a := _gabarit("MomentVestiaire")
	_plans.vestiaire_texte = a
	_entre(_ecusson(a, _club, Rect2(150, 1090, 140, 140)), .12, .35)
	_entre(_sur_photo(_texte(a, Rect2(330, 1078, 1100, 100), _nom_club(), Charte.TITRE_EXTRA, 80, Charte.IVOIRE, HORIZONTAL_ALIGNMENT_LEFT, "MomentClub")), .16, .35)
	if not _bilan().is_empty(): _entre(_sur_photo(_texte(a, Rect2(332, 1176, 1100, 60), _bilan(), Charte.TITRE, 44, Charte.IVOIRE, HORIZONTAL_ALIGNMENT_LEFT, "MomentBilan")), .22, .35)
	_stade(PANNEAU_SEUL)
	var debut := PANNEAU_SEUL
	var t: Control = _plans.panneau
	_entre(_sur_photo(_texte(t, Rect2(1604, 452, 850, 150), _phrase("phrase"), Charte.TITRE, 52, Charte.IVOIRE, HORIZONTAL_ALIGNMENT_LEFT, "MomentPhrase", 3)), debut + 2.2)
	var b := _eux()
	if not _score().is_empty() and not b.is_empty():
		_entre(_ecusson(t, b, Rect2(1604, 628, 84, 84)), debut + 2.35)
		_entre(_sur_photo(_texte(t, Rect2(1708, 622, 740, 50), _barrage_gagne(), Charte.TITRE_GRAS, 42, Charte.IVOIRE, HORIZONTAL_ALIGNMENT_LEFT, "MomentScore")), debut + 2.35)
		_entre(_sur_photo(_texte(t, Rect2(1708, 668, 740, 46), G.club_name(b), Charte.TITRE, 36, Charte.IVOIRE, HORIZONTAL_ALIGNMENT_LEFT, "MomentAdversaire")), debut + 2.4)
	_rangee(t, 924, debut + 2.5)

## Mot de la montée ; après un titre, la liste tourne avec les titres.
func _montee_mot() -> String:
	var liste: Array = textes().get("montee", {}).get("mot", ["ON MONTE !"])
	return str(liste[posmod(tour, liste.size())])

## En deux manches, chaque score : gagner l'aller puis perdre le retour ne se lit pas comme une défaite.
func _barrage_gagne() -> String:
	var manches: Variant = fiche.get("manches")
	if manches is Array and manches.size() == 2: return "Barrage gagné : %d – %d, puis %d – %d" % [int(manches[0].pour), int(manches[0].contre), int(manches[1].pour), int(manches[1].contre)]
	return "Barrage gagné %s" % _score()

## Le stade du club et son panneau à volets, apparus à `debut`.
func _stade(debut: float) -> void:
	var strategie: Variant = app.model.get("clubLife", {}).get("clubStrategy")
	var tribunes: Variant = strategie.get("fans") if strategie is Dictionary else null
	var places := Banque.niveau_stade(tribunes.get("capacity")) if tribunes is Dictionary else 0
	var niveau := clampi(places, 1, 4) if places > 0 else 2
	_plans.stade = _photo(self, "club-stade-niveau-%d" % niveau, Rect2(), {"horizon": .62})
	if genre == "montee": _confettis(120, debut + MOT_MONTEE, [_c1.lightened(.15), _c2, Charte.CREME, _c1.lightened(.3)])
	var t := _gabarit("MomentPanneau")
	_plans.panneau = t
	# Le panneau du stade : deux poteaux, un caisson vert, trois rangées de volets.
	for x: float in [330.0, 1290.0]:
		var pied := _papier(t, Rect2(x - 46, 1086, 150, 54), Color.BLACK, {"ombre": 26.0})
		pied.color.a = .7
		var p := D.rect(t, Rect2(x, 700, 44, 412), Color("1a2220"))
		p.name = "Poteau%d" % int(x)
		D.rect(t, Rect2(x, 700, 12, 412), Color("3a4642"))
	var boite := D.rect(t, Rect2(140, 110, 1384, 720), Color("20352c"), 20, Color("0b1210"))
	boite.name = "MomentCaisson"
	(boite.get_theme_stylebox("panel") as StyleBoxFlat).shadow_color = Color(0, 0, 0, .30)
	(boite.get_theme_stylebox("panel") as StyleBoxFlat).shadow_size = roundi(16 * _k)
	(boite.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(2, roundi(8 * _k)))
	D.rect(boite, Rect2(10, 10, 1364, 4), Color(1, 1, 1, .16))
	_ecusson(boite, _club, Rect2(44, 34, 104, 104))
	_texte(boite, Rect2(172, 40, 1160, 92), _nom_club(), Charte.TITRE_EXTRA, 72, Charte.CREME, HORIZONTAL_ALIGNMENT_LEFT, "MomentPanneauClub")
	D.rect(boite, Rect2(30, 156, 1324, 534), Color("0a0e0e"), 10)
	_panneau = Tableau.new()
	_panneau.name = "MomentVolets"
	boite.add_child(_panneau)
	D.place(_panneau, Rect2(44, 170, 1296, 506))
	_panneau.regler(_nom_competition(fiche.get("depart")), _nom_competition(fiche.get("arrivee", fiche.get("competition"))),
		G.season_label(fiche.get("saison", 1)), G.season_label(int(fiche.get("saison", 1)) + 1))
	var ombre := _papier(t, Rect2(1480, 120, 1120, 760), Color.BLACK, {"ombre": 330.0})
	_entre(ombre, debut + MOT_MONTEE - .2, .5, Vector2.ZERO)
	ombre.color.a = .66
	_plans.mot_montee = _sur_photo(_texte(t, Rect2(1600, 250, 860, 190), _montee_mot(), Charte.TITRE_FICHE, 170, Charte.IVOIRE, HORIZONTAL_ALIGNMENT_LEFT, "MomentMot"))

## Rangée de héros, de gauche à droite, au pied de la scène : portrait, nom, rôle, chiffre.
func _rangee(parent: Control, y: float, t0: float, fond := Color(Charte.PANNEAU, .82), nombre := 4, w := 560.0) -> void:
	var liste := heros()
	if liste.is_empty(): return
	var v := 178.0 if w > 500.0 else 150.0
	for i in mini(liste.size(), nombre):
		var h: Dictionary = liste[i]
		var c := D.rect(parent, Rect2(140 + i * (w + 22), y, w, 236), fond, 16)
		c.name = "MomentHeros_" + str(h.id).validate_node_name()
		_visage(c, Rect2(18, 18, v, 200), h)
		_texte(c, Rect2(v + 38, 30, w - v - 58, 62), str(h.nom), Charte.TITRE_EXTRA, 46, Charte.CREME, HORIZONTAL_ALIGNMENT_LEFT, "Nom")
		_texte(c, Rect2(v + 38, 94, w - v - 58, 46), str(h.role), Charte.TITRE, 34, Charte.GRIS_VERT, HORIZONTAL_ALIGNMENT_LEFT, "Role")
		if not str(h.fait).is_empty(): _texte(c, Rect2(v + 38, 142, w - v - 58, 56), str(h.fait), Charte.TITRE_GRAS, 44, Charte.CREME, HORIZONTAL_ALIGNMENT_LEFT, "Fait")
		_entre(c, t0 + .12 * i, .5)

# --- En finale --------------------------------------------------------------------------------------------------------------

func _scene_finale() -> void:
	_plans.stade = _photo(self, "comp-finale", Rect2(), {"horizon": .55, "tribune": Vector4(.22, .47, .62, .60)})
	var t := _gabarit("MomentFinale")
	_plans.finale = t
	_plans.mot = _sur_photo(_texte(t, Rect2(140, 96, 1240, 290), _phrase("mot"), Charte.TITRE_FICHE, 262, Charte.IVOIRE, HORIZONTAL_ALIGNMENT_LEFT, "MomentMot"))
	_entre(_sur_photo(_texte(t, Rect2(150, 418, 1240, 66), _phrase("phrase"), Charte.TITRE, 52, Charte.IVOIRE, HORIZONTAL_ALIGNMENT_LEFT, "MomentPhrase")), 1.9)
	var eux := _eux()
	# Les deux blasons se font face avant de rejoindre le billet.
	_plans.duel = [_ecusson(t, _club, Rect2(300, 590, 360, 360)), _ecusson(t, eux, Rect2(860, 590, 360, 360)) if not eux.is_empty() else null]
	for e: Control in _plans.duel:
		if e != null: e.set_meta("pose", e.position)
	var w := 1380.0
	var o := _objet(t, Rect2(130, 532, w, 520), -1.6, Charte.PAPIER, {"perfore": 300.0, "souche": _souche(), "grain": .04})
	o.name = "MomentBillet"
	_plans.billet = o
	_ecusson(o, _club, Rect2(65, 110, 170, 170), true)
	_texte(o, Rect2(20, 320, 260, 60), "FINALE", Charte.TITRE_FICHE, 54, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_texte(o, Rect2(20, 384, 260, 44), G.season_label(fiche.get("saison", 1)), Charte.TITRE, 32, Color(1, 1, 1, .86), HORIZONTAL_ALIGNMENT_CENTER)
	_texte(o, Rect2(350, 34, w - 400, 56), _nom_competition(fiche.get("competition")), Charte.TITRE_GRAS, 44, Charte.OR_ENCRE, HORIZONTAL_ALIGNMENT_CENTER, "BilletCompetition")
	var milieu := 350.0 + (w - 400.0) / 2.0
	_ecusson(o, _club, Rect2(milieu - 330, 112, 156, 156), true)
	if not eux.is_empty(): _ecusson(o, eux, Rect2(milieu + 174, 112, 156, 156), true)
	_texte(o, Rect2(milieu - 130, 140, 260, 100), "contre", Charte.TITRE, 52, Charte.ENCRE_2, HORIZONTAL_ALIGNMENT_CENTER)
	_texte(o, Rect2(350, 276, (w - 400) / 2.0 - 10, 60), _nom_club(), Charte.TITRE_EXTRA, 48, Charte.ENCRE, HORIZONTAL_ALIGNMENT_CENTER, "BilletNous")
	_texte(o, Rect2(milieu + 10, 276, (w - 400) / 2.0 - 10, 60), G.club_name(eux) if not eux.is_empty() else "", Charte.TITRE_EXTRA, 48, Charte.ENCRE, HORIZONTAL_ALIGNMENT_CENTER, "BilletEux")
	_trait(o, Rect2(350, 352, w - 400, 2), Color(Charte.ENCRE, .35))
	var rencontre := _rencontre()
	var lieu: Variant = rencontre.get("venue")
	var stade := str(lieu.get("name", lieu.get("nom", ""))) if lieu is Dictionary else (str(lieu) if lieu is String else "")
	# Stade pas encore choisi par la ligue : jamais « à confirmer » sur un billet.
	if stade.to_lower().contains("à confirmer"): stade = ""
	if stade.begins_with("Terrain désigné") or stade.is_empty() and bool(rencontre.get("neutral", false)): stade = "Terrain neutre"
	_texte(o, Rect2(350, 366, w - 400, 66), _majuscule(date_longue(str(rencontre.get("date", "")))), Charte.TITRE_GRAS, 54, Charte.ENCRE, HORIZONTAL_ALIGNMENT_CENTER, "BilletDate")
	if not stade.is_empty(): _texte(o, Rect2(350, 432, w - 400, 50), stade, Charte.TITRE, 38, Charte.ENCRE_2, HORIZONTAL_ALIGNMENT_CENTER, "BilletStade")
	# Les talons des tours passés, déchirés à l'entrée.
	var tours := _chemin()
	for i in tours.size():
		var x: Dictionary = tours[i]
		var s := _objet(t, Rect2(150 + i * 340, 1112 + (10 if i % 2 else 0), 310, 206), [-2.6, 1.8, -1.2, 2.4, -1.8][i], Charte.PAPIER.darkened(.06), {"dechire": 1.0 + i, "grain": .05})
		s.name = "MomentTalon%d" % i
		_texte(s, Rect2(18, 14, 262, 40), str(PHASES.get(str(x.phase), "")), Charte.TITRE, 32, Charte.ENCRE_2, HORIZONTAL_ALIGNMENT_CENTER)
		_texte(s, Rect2(18, 52, 262, 84), "%d – %d" % [int(x.pour), int(x.contre)], Charte.TITRE_FICHE, 66, Charte.ENCRE, HORIZONTAL_ALIGNMENT_CENTER)
		_texte(s, Rect2(18, 130, 262, 70), str(x.adversaire.nom), Charte.TITRE, 32, Charte.ENCRE, HORIZONTAL_ALIGNMENT_CENTER, "Nom", 2)
		_entre(s, 4.7 + .18 * i, .45, Vector2(-60, 130))

## Souche du billet : la couleur du club, à défaut sa deuxième couleur ; assez sombre pour l'encre blanche.
func _souche() -> Color:
	for c: Color in [_c1, _c2]:
		if c.get_luminance() < .5: return c
	return _c1.darkened(.55)

func _rencontre() -> Dictionary:
	var r: Variant = fiche.get("rencontre")
	if not r is Dictionary: return {}
	for m: Variant in app.model.get("calendar", []):
		if m is Dictionary and str(m.get("id", "")) == str(r.get("id", "")): return m
	return r

# --- Finale perdue ----------------------------------------------------------------------------------------------------------

func _scene_finale_perdue() -> void:
	_plans.pluie = _photo(self, "resultat-finale-perdue", Rect2(), {"horizon": .45})
	_confettis(150, -5.0, [Color("c9d6da")], "pluie")
	var t := _gabarit("MomentPerdue")
	_plans.perdue = t
	_entre(_ecusson(t, _club, Rect2(150, 130, 120, 120)), .9, .9, Vector2.ZERO)
	_entre(_sur_photo(_texte(t, Rect2(296, 134, 900, 58), _nom_club(), Charte.TITRE_GRAS, 46, Charte.IVOIRE, HORIZONTAL_ALIGNMENT_LEFT, "MomentClub")), .9, .9, Vector2.ZERO)
	_entre(_sur_photo(_texte(t, Rect2(296, 190, 900, 48), _nom_competition(fiche.get("competition")), Charte.TITRE, 36, Charte.GRIS_VERT, HORIZONTAL_ALIGNMENT_LEFT, "MomentCompetition")), .9, .9, Vector2.ZERO)
	_plans.mot = _sur_photo(_texte(t, Rect2(142, 286, 1060, 220), _phrase("mot"), Charte.TITRE_FICHE, 190, Charte.IVOIRE, HORIZONTAL_ALIGNMENT_LEFT, "MomentMot"))
	var phrase := _phrase("phrase_barrage" if fiche.get("barrage") is Dictionary else "phrase")
	_entre(_sur_photo(_texte(t, Rect2(150, 524, 900, 136), _equilibrer(phrase, Charte.TITRE, 50, 900), Charte.TITRE, 50, Charte.IVOIRE, HORIZONTAL_ALIGNMENT_LEFT, "MomentPhrase", 2)), 2.6, .9, Vector2.ZERO)
	# Le chemin, du premier tour à la finale : une ligne par match.
	var tours := _chemin()
	for i in tours.size():
		var x: Dictionary = tours[i]
		var y := 682.0 + i * 66.0
		var ligne := Control.new()
		ligne.name = "MomentEtape%d" % i
		ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.add_child(ligne)
		D.place(ligne, Rect2(150, y, 1000, 66))
		var finale := str(x.phase) == "final"
		var encre := Charte.IVOIRE if finale else Charte.GRIS_VERT
		_sur_photo(_texte(ligne, Rect2(0, 0, 230, 66), str(PHASES.get(str(x.phase), "")), Charte.TITRE, 40, encre))
		_sur_photo(_texte(ligne, Rect2(240, 0, 190, 66), "%d – %d" % [int(x.pour), int(x.contre)], Charte.TITRE_GRAS, 50, encre, HORIZONTAL_ALIGNMENT_LEFT, "Score"))
		_ecusson(ligne, _eux(x.adversaire), Rect2(446, 7, 52, 52))
		_sur_photo(_texte(ligne, Rect2(520, 0, 480, 66), str(x.adversaire.nom), Charte.TITRE, 40, encre, HORIZONTAL_ALIGNMENT_LEFT, "Nom"))
		_entre(ligne, 3.3 + .28 * i, .7, Vector2.ZERO)
	# Deux visages seulement, en cartes étroites : les joueurs de la photo gardent la place, pieds compris.
	_rangee(t, 1036, 4.8, Color(Charte.PANNEAU, .72), 2, 480.0)
	var b: Variant = fiche.get("barrage")
	if b is Dictionary:
		var suite := "Il reste un barrage pour monter"
		if b.get("adversaire") is Dictionary and b.get("date") != null: suite += " : %s, %s" % [date_longue(str(b.date)).rsplit(" ", true, 1)[0], str(b.adversaire.nom)]
		_entre(_sur_photo(_texte(t, Rect2(150, 1288, 1240, 60), suite, Charte.TITRE_GRAS, 42, Charte.IVOIRE, HORIZONTAL_ALIGNMENT_LEFT, "MomentBarrage")), 5.1, .8, Vector2.ZERO)

# --- Dessin, au seul temps --------------------------------------------------------------------------------------------------

static func _part(t: float, de: float, a: float) -> float: return clampf((t - de) / (a - de), 0.0, 1.0)
static func _sin(x: float) -> float: return .5 - .5 * cos(PI * x)
static func _cub(x: float) -> float: return 1.0 - pow(1.0 - x, 3.0)

func _voir(n: CanvasItem, a: float) -> void:
	n.visible = a > .002
	n.modulate.a = a

## Le mot frappe l'écran : il arrive un peu grand, d'un coup, et se cale.
func _frapper(l: Label, t: float, t0: float, duree := .28) -> void:
	var x := _part(t, t0, t0 + duree)
	l.pivot_offset = Vector2(0, l.size.y / 2.0)
	l.scale = Vector2.ONE * lerpf(1.22, 1.0, _cub(x))
	_voir(l, minf(1.0, x * 2.2))

func _peindre(t: float) -> void:
	for p: Array in _pieces:
		var n: Control = p[0]
		var x := _part(t, p[1], p[1] + p[2])
		n.position = Vector2(p[3]) + Vector2(p[4]) * (1.0 - _cub(x))
		# Un papier ou une photo est opaque dès qu'il arrive ; un texte se fond.
		_voir(n, minf(1.0, x * (9.0 if n.has_meta("pose") else 1.6)))
	call("_peindre_" + genre, t)

func _camera(r: TextureRect, t: float, zoom: float, centre: Vector2, pan := Vector2.ZERO) -> void:
	_regle(r, "temps", t)
	_regle(r, "zoom", zoom)
	_regle(r, "centre", centre)
	_regle(r, "pan", pan)

func _peindre_titre(t: float) -> void:
	var flash: float = _t.flash
	var fin_tour: float = _t.tour
	var coupe := 1.0 if t < flash else 0.0
	var tour_ := (1.0 if t >= flash else 0.0) * (1.0 - _sin(_part(t, fin_tour, fin_tour + .4)))
	_voir(_plans.flash, .92 * _part(t, flash - .07, flash) if t < flash else .92 * pow(1.0 - _part(t, flash, flash + .55), 2.0))
	# La coupe monte dans la lumière : les projecteurs s'allument sur elle. Une fois sur deux, la caméra part de la coupe et recule.
	var allume := _sin(_part(t, .05, .85))
	var c: TextureRect = _plans.coupe
	_voir(c, coupe)
	if c.visible:
		var x := _cub(_part(t, 0.0, flash + .3))
		if tour % 2 == 0: _camera(c, t, lerpf(1.30, 1.10, x), Vector2(.60, lerpf(.40, .5, _sin(_part(t, 0.0, 2.2)))), Vector2(lerpf(.012, -.006, t / 3.3), 0))
		else: _camera(c, t, lerpf(1.72, 1.16, x), Vector2(lerpf(.70, .60, x), lerpf(.27, .46, x)), Vector2(lerpf(-.010, .006, t / 3.3), 0))
		_regle(c, "clarte", lerpf(.10, 1.16, allume))
		_regle(c, "teinte", Vector3.ONE if tour % 2 == 0 else Vector3(1.05, .98, .90))
		_regle(c, "lampe", Vector4(.73, .18, .24 + .03 * sin(t * 2.1), .95 * allume + .5 * _part(t, .5, .62) * (1.0 - _part(t, .62, 1.3))))
		_regle(c, "flashs", allume)
		_regle(c, "voile", .35)
	_voir(_plans.coupe_texte, coupe)
	_frapper(_plans.mot, t, .58)
	var v: TextureRect = _plans.tour
	_voir(v, tour_)
	_voir(_plans.tour_texte, tour_)
	if v.visible:
		var sens := 1.0 if tour % 2 == 0 else -1.0
		var y := _part(t, flash - .2, fin_tour + .45)
		_camera(v, t, 1.16, Vector2(.5 + .05 * sens * lerpf(-1.0, 1.0, y), .52), Vector2(.016 * sens * lerpf(1.0, -1.0, y), 0))
		_regle(v, "clarte", 1.12)
		_regle(v, "lampe", Vector4(.78, .06, .30, .8))
		_regle(v, "flashs", 1.3)
		_regle(v, "voile", .3)
	_air.montrer(t, 1.0 - _sin(_part(t, fin_tour, fin_tour + .4)))
	if _t.has("panneau"): _peindre_stade(t, float(_t.panneau))
	# La une tombe sur la table et s'y pose.
	var t0: float = _t.table
	var table := _sin(_part(t, t0, t0 + .4))
	_voir(_plans.table, table)
	_voir(_plans.une, 1.0 if table > 0.0 else 0.0)
	var x := _part(t, t0 + .25, t0 + .85)
	var j: Control = _plans.journal
	var e := x * x * (3.0 - 2.0 * x)
	var pose: Array = j.get_meta("pose")
	j.position = Vector2(pose[0]) + Vector2(-210, 60) * _k * (1.0 - e)
	j.scale = Vector2.ONE * lerpf(1.75, 1.0, e)
	j.rotation_degrees = lerpf(-15.0, float(pose[1]), e)
	_voir(j, minf(1.0, x * 12.0))
	var ombre := j.get_node("Ombre") as Control
	ombre.position = Vector2(-34, -14) * _k + Vector2(-90, 150) * _k * (1.0 - e)
	ombre.modulate.a = lerpf(.35, 1.0, e)

func _peindre_montee(t: float) -> void:
	var vestiaire := 1.0 - _sin(_part(t, PANNEAU_SEUL, PANNEAU_SEUL + .35))
	var v: TextureRect = _plans.vestiaire
	_voir(v, 1.0 if vestiaire > 0.0 else 0.0)
	_voir(_plans.vestiaire_texte, vestiaire)
	if v.visible:
		# Cadré sur les joueurs : le mur nu de la gauche reste hors champ.
		_camera(v, t, lerpf(1.25, 1.33, _part(t, 0.0, 1.6)), Vector2(.66, .5))
		_regle(v, "clarte", 1.25 * _sin(_part(t, 0.0, .3)))
		_regle(v, "lampe", Vector4(.92, .10, .30, .8))
		_regle(v, "voile", .45)
		_regle(v, "bas", .85)
	_peindre_stade(t, PANNEAU_SEUL)
	_air.montrer(t, .9 * (1.0 - _sin(_part(t, fin() - 1.0, fin() - .05))))

## Dehors, le jour se lève pendant que les volets tournent.
func _peindre_stade(t: float, debut: float) -> void:
	var dehors := _sin(_part(t, debut, debut + .35))
	if genre == "titre" and t >= float(_t.table) + .42: dehors = 0.0
	var jour := _sin(_part(t, debut + .35, debut + 2.3))
	var s: TextureRect = _plans.stade
	_voir(s, dehors)
	_voir(_plans.panneau, dehors)
	if s.visible:
		_camera(s, t, lerpf(1.14, 1.05, _sin(_part(t, debut, debut + 4.5))), Vector2(.56, lerpf(.58, .5, jour)))
		_regle(s, "clarte", lerpf(.50, 1.42, jour))
		_regle(s, "couleur", lerpf(.75, 1.08, jour))
		_regle(s, "teinte", Vector3(.80, .92, 1.12).lerp(Vector3(1.10, 1.0, .86), jour))
		_regle(s, "lampe", Vector4(.60, .30, .34, .55 * jour))
	_plans.panneau.modulate = Color(Color(.62, .68, .76).lerp(Color.WHITE, jour), dehors)
	_panneau.montrer(t - debut - VOLETS)
	_frapper(_plans.mot_montee, t, debut + MOT_MONTEE)

func _peindre_finale(t: float) -> void:
	# Noir, puis un projecteur claque sur la coupe.
	var nuit := _sin(_part(t, 0.0, .5))
	var feu := _part(t, .55, .68)
	var s: TextureRect = _plans.stade
	_camera(s, t, lerpf(1.32, 1.08, _sin(_part(t, 0.0, 4.4))), Vector2(lerpf(.66, .58, _sin(_part(t, .6, 3.4))), .52), Vector2(lerpf(.014, 0.0, _part(t, 0.0, 4.4)), 0))
	_regle(s, "clarte", lerpf(0.0, .34, nuit) + .62 * feu)
	_regle(s, "lampe", Vector4(.79, .60, .17, 1.5 * feu + .9 * feu * (1.0 - _part(t, .68, 1.2))))
	_regle(s, "flashs", .8 * feu * (1.0 - _part(t, 5.6, 6.1)))
	_regle(s, "voile", .55)
	_regle(s, "bas", .30)
	_frapper(_plans.mot, t, 1.35)
	# Face à face, puis le billet les recouvre.
	var vient := _cub(_part(t, 2.0, 2.65))
	var part := _sin(_part(t, 3.3, 3.6))
	for i in 2:
		var e: Control = _plans.duel[i]
		if e == null: continue
		e.position = Vector2(e.get_meta("pose")) + Vector2((-834.0 if i == 0 else 1126.0) * _k * (1.0 - vient), 0)
		_voir(e, minf(1.0, vient * 1.5) * (1.0 - part))
	var b: Control = _plans.billet
	var pose: Array = b.get_meta("pose")
	var x := _cub(_part(t, 3.35, 4.1))
	b.position = Vector2(pose[0]) + Vector2(-340, 900) * _k * (1.0 - x)
	b.rotation_degrees = lerpf(-19.0, float(pose[1]), x)
	b.scale = Vector2.ONE * lerpf(1.18, 1.0, x)
	_voir(b, 1.0 if t > 3.35 else 0.0)

func _peindre_finale_perdue(t: float) -> void:
	var nuit := _sin(_part(t, 0.0, 1.1))
	var p: TextureRect = _plans.pluie
	# La caméra s'arrête et les laisse rentrer.
	_camera(p, t, lerpf(1.18, 1.05, _sin(_part(t, 0.0, 6.0))), Vector2(.56, .52))
	_regle(p, "clarte", 1.10 * nuit)
	_regle(p, "couleur", .72)
	_regle(p, "teinte", Vector3(.94, .99, 1.06))
	_regle(p, "voile", .45)
	_regle(p, "bas", .45)
	_frapper(_plans.mot, t, 1.5, 1.0)
	(_plans.mot as Label).scale = Vector2.ONE
	_air.montrer(t, nuit * .9 * (1.0 - _sin(_part(t, 5.2, 6.35))))
