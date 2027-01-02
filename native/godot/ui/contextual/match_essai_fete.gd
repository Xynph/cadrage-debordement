extends Control
## Un essai se fête sur le direct 2D (02/01/2027). La 3D est coupée (match_3d.gd) : un essai n'était plus qu'une ligne verte.
## Deux secondes, une seule image : la tribune, la photo de l'essai aux couleurs des clubs, le visage du marqueur, le score.
## - à nous, chez nous : la tribune saute, confettis ; à l'extérieur : la tribune reste assise, les confettis en moins ;
## - à eux : plus bref, plus sombre, leur écusson, aucun confetti ;
## - premier de la saison et fin de match qui bascule : une ligne dorée, une seconde de plus.
## Un clic, Espace, Entrée ou Échap coupe. Rien en rythme Express ni à l'horloge Éclair ; animations réduites : image fixe.
## Affichage seulement : le terrain et l'horloge attendent (match_temps_forts.gd), le moteur n'est pas sollicité.

const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/game_skin.gd")
const C = preload("res://ui/immersive08/components.gd")
const Banque = preload("res://ui/banque_images.gd")
const Blason = preload("res://ui/contextual/blason_club.gd")
const PremierMatch = preload("res://ui/contextual/premier_match.gd")

const NOM := "MatchEssaiFete"
const DUREE := 2.0
const DUREE_EUX := 1.5
const DUREE_FORT := 3.0
const ENTREE := 0.2
const SORTIE := 0.18
## Instant où le score passe de l'ancien au nouveau.
const BASCULE := 0.35
const FIN_DE_MATCH := 78

## Confettis aux couleurs du club, qui tombent de la tribune.
class Pluie extends Control:
	var tons: Array[Color] = []
	var temps := 0.0
	var nombre := 90
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		if tons.is_empty() or size.x < 2.0: return
		for i in nombre:
			var x := fmod(0.137 + i * 0.618034, 1.0)
			var part := 0.35 + 0.65 * fmod(0.271 + i * 0.754878, 1.0)
			var y := -0.25 + part * temps * 0.62 + 0.12 * fmod(i * 0.37, 1.0)
			if y > 1.05: continue
			var cote := size.y * (0.008 + 0.008 * fmod(i * 0.53, 1.0))
			draw_set_transform(Vector2((x + 0.012 * sin(temps * 3.0 + i)) * size.x, y * size.y), i * 2.4 + temps * (2.0 + part * 3.0), Vector2(1.0, 0.35 + 0.65 * absf(sin(temps * 5.0 + i * 1.7))))
			draw_rect(Rect2(-cote, -cote * 0.5, cote * 2.0, cote), tons[i % tons.size()])
		draw_set_transform(Vector2.ZERO)

var between: Control
## Ce qui se fête : voir `lire`.
var fait: Dictionary = {}
var calme := false
var duree := DUREE
var _vitesse := 1.0
var _t := 0.0
var _carte: Control
var _foule: ShaderMaterial
var _pluie: Pluie
var _titre: Label
var _score: Label
var _visage: Control
var _visage_x := 0.0
var _fini := false

static func voulue(reglages: Variant, horloge: String) -> bool:
	if horloge == "eclair": return false
	return reglages == null or str(reglages.data.get("continue_rythme", "equilibre")) != "express"

static func lancer(hote: Control, item: Dictionary, model: Dictionary, vitesse := 1.0) -> Control:
	if is_instance_valid(hote.fete): hote.fete.queue_free()
	var f: Control = load("res://ui/contextual/match_essai_fete.gd").new()
	f.name = NOM
	f.between = hote
	f.calme = hote._animations_reduites()
	f._vitesse = maxf(vitesse, 0.01)
	var direct: Dictionary = hote._brut[2] if hote._brut.size() > 2 and hote._brut[2] is Dictionary else {}
	var live: Dictionary = hote._brut[1] if hote._brut.size() > 1 and hote._brut[1] is Dictionary else {}
	f.fait = lire(item, direct, live, model)
	f.duree = DUREE_FORT if f.fait.fort else (DUREE if f.fait.nous else DUREE_EUX)
	hote.fete = f
	hote.add_child(f)
	return f

func active() -> bool: return not _fini

## Le fait dit à l'écran : {nous, domicile, camp, joueur, id, nom, minute, avant, score, ligne, fort}.
static func lire(item: Dictionary, direct: Dictionary, live: Dictionary, model: Dictionary) -> Dictionary:
	var camp := int(item.get("equipe", 0)) if item.get("equipe") != null else 0
	var notre := int(direct.get("camp", 0))
	var nous := camp == notre
	var score: Array = item.get("score") if item.get("score") is Array and (item.score as Array).size() == 2 else [0, 0]
	var avant := [int(score[0]), int(score[1])]
	# Le score du fait compte déjà la transformation réussie, comme au bandeau du haut.
	avant[camp] = maxi(0, int(avant[camp]) - (7 if bool(item.get("transformation", false)) else 5))
	var id := ""
	var nom := ""
	var notres := 0
	var du_joueur := 0
	var rang := int(item.get("i", -1))
	var reperes: Array = direct.get("reperes", []) if direct.get("reperes") is Array else []
	for r: Variant in reperes:
		if r is Dictionary and int(r.get("i", -2)) == rang:
			id = str(r.joueur) if r.get("joueur") != null else ""
			nom = str(r.get("nom", ""))
	for r: Variant in reperes:
		if not r is Dictionary or str(r.get("kind", "")) != "try" or int(r.get("i", -1)) > rang: continue
		if int(r.get("equipe", -1)) == notre: notres += 1
		if not id.is_empty() and str(r.get("joueur", "")) == id: du_joueur += 1
	var joueur := {}
	if nous and not id.is_empty():
		for liste: Variant in [model.get("squad"), live.get("lineup"), live.get("reserves")]:
			if not joueur.is_empty() or not liste is Array: continue
			for p: Variant in liste:
				if p is Dictionary and str(p.get("id", "")) == id:
					joueur = p
					break
	var equipes: Array = live.get("teams", [])
	var club: Dictionary = equipes[camp] if camp < equipes.size() and equipes[camp] is Dictionary else {}
	var minute := int(item.get("minute", 0))
	var ecart := int(score[camp]) - int(score[1 - camp])
	var ecart_avant := int(avant[camp]) - int(avant[1 - camp])
	var bascule := ecart_avant <= 0 and ecart >= 0 and ecart != ecart_avant
	var tard := minute >= FIN_DE_MATCH and bascule
	var suivant: Variant = model.get("next")
	var amical: bool = suivant is Dictionary and str(suivant.get("competitionId", "")) == "amical"
	var premier: bool = nous and notres == 1 and not (suivant is Dictionary and str(suivant.get("competitionId", "")) == "selection") and PremierMatch.premier_de_la_saison(model, not amical)
	var ligne := ""
	if tard: ligne = ("Égalité à la %de minute" % minute) if ecart == 0 else (("Devant à la %de minute" if nous else "Ils passent devant à la %de") % minute)
	elif premier: ligne = "Le premier essai de la saison" if amical else "Le premier essai officiel de la saison"
	elif du_joueur >= 2: ligne = {2: "Son deuxième du match", 3: "Son troisième du match"}.get(du_joueur, "Son %de du match" % du_joueur)
	elif ecart == 0: ligne = "Égalité"
	elif ecart_avant <= 0 and ecart > 0: ligne = "%s passe devant" % G.club_name(club)
	elif nous == (ecart < 0): ligne = "Encore %d point%s à remonter" % [absi(ecart), "s" if absi(ecart) > 1 else ""]
	else: ligne = ("%d point%s d’avance" if nous else "On garde %d point%s d’avance") % [absi(ecart), "s" if absi(ecart) > 1 else ""]
	return {"nous": nous, "domicile": notre == 0 and not bool(suivant.get("neutral", false) if suivant is Dictionary else false), "camp": camp, "joueur": joueur, "id": id, "nom": nom, "minute": minute, "avant": avant, "score": score,
		"ligne": ligne, "fort": tard or premier, "tard": tard, "premier": premier, "club": club}

func _teinte(camp: int) -> Color:
	var terrain: Variant = between.terrain
	var c: Color = terrain.couleurs[camp] if terrain != null and terrain.couleurs.size() == 2 else Charte.CLUB
	return Color(c, 1.0)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 20
	resized.connect(_monter)
	_monter()

func _label(texte: String, corps: float, couleur: Color, police: Font) -> Label:
	var l := Label.new()
	l.text = texte
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", police)
	l.add_theme_font_size_override("font_size", maxi(12, roundi(corps)))
	l.add_theme_color_override("font_color", couleur)
	return l

func _serrer(l: Label, largeur: float) -> void:
	var police := l.get_theme_font("font")
	var corps := l.get_theme_font_size("font_size")
	while corps > 14 and police.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x > largeur: corps -= 1
	l.add_theme_font_size_override("font_size", corps)

func _photo(id: String, cadre: Rect2, morceau: Rect2, parent: Control) -> TextureRect:
	var t := TextureRect.new()
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.texture = Banque.texture(id)
	# Le morceau voulu remplit le cadre (matériaux en UV de la photo entière : pas d'AtlasTexture).
	var echelle := Vector2(cadre.size.x / morceau.size.x, cadre.size.y / morceau.size.y)
	var coupe := Control.new()
	coupe.clip_contents = true
	coupe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coupe.position = cadre.position
	coupe.size = cadre.size
	parent.add_child(coupe)
	coupe.add_child(t)
	t.size = echelle
	t.position = -morceau.position * echelle
	return t

func _degrade(cadre: Rect2, de: Color, vers: Color, vertical: bool, parent: Control) -> void:
	var g := Gradient.new()
	g.set_color(0, de)
	g.set_color(1, vers)
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 64
	tex.height = 64
	tex.fill_to = Vector2(0, 1) if vertical else Vector2(1, 0)
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	t.position = cadre.position
	t.size = cadre.size

func _monter() -> void:
	for enfant in get_children():
		remove_child(enfant)
		enfant.queue_free()
	_foule = null
	_pluie = null
	_visage = null
	if size.x < 200.0 or size.y < 200.0: return
	var nous: bool = fait.nous
	var camp: int = fait.camp
	var teinte := _teinte(camp)
	var voile := ColorRect.new()
	voile.color = Color(Charte.NUIT, 0.5)
	voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(voile)
	# Au centre, sur le terrain ; plus petit quand ce sont eux.
	var l := minf(size.x * (0.66 if nous else 0.5), size.y * (1.5 if nous else 1.3))
	var h := l * (0.5 if nous else 0.42)
	_carte = Panel.new()
	_carte.name = "Carte"
	_carte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Découpe des coins ici seulement : une seconde découpe à l'intérieur effacerait le visage.
	_carte.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var fond := StyleBoxFlat.new()
	fond.bg_color = Charte.PANNEAU
	fond.set_corner_radius_all(Charte.RAYON_PANNEAU)
	fond.anti_aliasing = true
	_carte.add_theme_stylebox_override("panel", fond)
	add_child(_carte)
	_carte.size = Vector2(l, h)
	_carte.position = ((size - _carte.size) * 0.5).round()
	_carte.pivot_offset = _carte.size * 0.5
	# La photo de l'essai, bord à bord : le plongeur à la couleur du club qui marque (sa gauche, sombre, reçoit le marqueur).
	var haut := h * 0.34
	var bas := h - haut
	var action := _photo("action-essai", Rect2(0, haut, l, bas), Rect2(0.0, 0.1, 1.0, bas / (l * 0.5)), _carte)
	if action.texture != null: Banque.recolorer(action, "action-essai", teinte, _teinte(1 - camp))
	# La tribune, en haut.
	var chez_eux: bool = nous != bool(fait.domicile)
	var tribune := _photo("tribune-pleine-jour", Rect2(0, 0, l, haut), Rect2(0.19, 0.5, 0.4, 0.4 * 2.0 * haut / l), _carte)
	_foule = ShaderMaterial.new()
	_foule.shader = preload("res://shaders/tribune_fete.gdshader")
	# La tribune est celle du club qui reçoit : elle saute pour les siens, elle se tait pour l'autre.
	_foule.set_shader_parameter("couleur", _teinte(0))
	_foule.set_shader_parameter("elan", 0.0 if chez_eux or calme else 1.0)
	_foule.set_shader_parameter("clarte", 0.75 if chez_eux else 1.6)
	tribune.material = _foule
	_degrade(Rect2(0, haut * 0.35, l, haut * 0.66), Color(Charte.PANNEAU, 0.0), Color(Charte.PANNEAU, 0.92), true, _carte)
	_degrade(Rect2(0, haut, l, bas * 0.3), Color(Charte.PANNEAU, 0.92), Color(Charte.PANNEAU, 0.0), true, _carte)
	# Nom et ligne sur un fond presque plein ; le plongeur et le ballon restent nets à droite.
	_degrade(Rect2(0, haut, l * 0.46, bas), Color(Charte.PANNEAU, 0.95), Color(Charte.PANNEAU, 0.88), false, _carte)
	_degrade(Rect2(l * 0.46, haut, l * 0.3, bas), Color(Charte.PANNEAU, 0.88), Color(Charte.PANNEAU, 0.0), false, _carte)
	if not nous:
		var ombre := ColorRect.new()
		ombre.color = Color(Charte.PANNEAU, 0.45)
		ombre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ombre.size = _carte.size
		_carte.add_child(ombre)
	var filet := ColorRect.new()
	filet.color = Charte.club_trait(teinte)
	filet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	filet.size = Vector2(maxf(4.0, l * 0.007), h)
	_carte.add_child(filet)
	if nous and not calme:
		_pluie = Pluie.new()
		_pluie.nombre = 110 if fait.domicile else 30
		_pluie.tons = [Charte.IVOIRE, Charte.club_trait(teinte), Charte.club_trait(teinte).lightened(0.3)]
		_pluie.size = _carte.size
		_carte.add_child(_pluie)
	# Le visage du marqueur (à nous), leur écusson (à eux).
	var marge := l * 0.035
	var cote := h * (0.56 if nous else 0.42)
	_visage = Control.new()
	_visage.name = "Marqueur"
	_visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visage.size = Vector2(cote, cote)
	_visage_x = marge
	_visage.position = Vector2(marge, h - cote - marge)
	_carte.add_child(_visage)
	if nous and not (fait.joueur as Dictionary).is_empty():
		var cadre := ColorRect.new()
		cadre.color = C.readable_primary_fill(teinte)
		cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cadre.clip_contents = true
		cadre.size = _visage.size
		_visage.add_child(cadre)
		var image: TextureRect = G.portrait(int(fait.joueur.get("portraitIndex", 0)), int(cote), fait.joueur)
		image.name = "Visage"
		image.tooltip_text = ""
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		image.custom_minimum_size = Vector2.ZERO
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		cadre.add_child(image)
		image.size = cadre.size
		image.position = Vector2.ZERO
		var lisere := Panel.new()
		lisere.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bord := StyleBoxFlat.new()
		bord.draw_center = false
		bord.border_color = Charte.IVOIRE
		bord.set_border_width_all(maxi(2, roundi(l * 0.003)))
		bord.anti_aliasing = true
		lisere.add_theme_stylebox_override("panel", bord)
		lisere.size = _visage.size
		_visage.add_child(lisere)
	elif not (fait.club as Dictionary).is_empty():
		var ecusson: Control = Blason.creer(fait.club, int(cote))
		ecusson.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ecusson.tooltip_text = ""
		_visage.add_child(ecusson)
	# Titre sur la tribune, marqueur et ligne à droite du visage, score en grand.
	var x := marge + cote + l * 0.03
	_score = _label("%d – %d" % [int(fait.score[0]), int(fait.score[1])], h * 0.2, Charte.IVOIRE, Charte.TITRE_FICHE)
	_score.name = "Score"
	_carte.add_child(_score)
	var l_score := Charte.TITRE_FICHE.get_string_size(_score.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _score.get_theme_font_size("font_size")).x
	_score.size = Vector2(l_score + 4.0, h * 0.3)
	_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_score.position = Vector2(l - marge - _score.size.x, h * 0.02)
	_score.pivot_offset = Vector2(_score.size.x * 0.5, _score.size.y * 0.5)
	_titre = _label("ESSAI !" if nous else "ESSAI DE L’ADVERSAIRE", h * (0.34 if nous else 0.15), Charte.IVOIRE if nous else Charte.IVOIRE_2, Charte.TITRE_FICHE)
	_titre.name = "Titre"
	_serrer(_titre, l - marge * 3.0 - _score.size.x)
	_carte.add_child(_titre)
	_titre.position = Vector2(marge, h * (-0.06 if nous else 0.05))
	_titre.pivot_offset = Vector2(0, h * 0.2)
	var large := l * 0.56
	var qui: String = fait.nom if not str(fait.nom).is_empty() else G.club_name(fait.club)
	var nom := _label(qui, h * (0.115 if nous else 0.1), Charte.IVOIRE, Charte.TITRE_EXTRA)
	nom.name = "Nom"
	_serrer(nom, large)
	_carte.add_child(nom)
	var minute := _label("%s · %s minute" % [G.club_name(fait.club), "1re" if int(fait.minute) <= 1 else "%de" % int(fait.minute)], h * 0.06, Charte.IVOIRE_2, Charte.TITRE_GRAS)
	minute.name = "Minute"
	_serrer(minute, large)
	_carte.add_child(minute)
	var ligne := _label(str(fait.ligne), h * (0.085 if fait.fort else 0.07), Charte.OR if nous and fait.fort else Charte.IVOIRE, Charte.TITRE_EXTRA)
	ligne.name = "Ligne"
	_serrer(ligne, large)
	_carte.add_child(ligne)
	var y := h - marge
	for bloc: Label in [ligne, minute, nom]:
		y -= bloc.get_combined_minimum_size().y
		bloc.position = Vector2(x, y)
	# Fin de l'image posée : l'état au temps courant.
	_animer()

func _process(delta: float) -> void:
	if _fini: return
	_t += delta * _vitesse
	if _t >= duree:
		finir()
		return
	_animer()

func _animer() -> void:
	if _carte == null or not is_instance_valid(_carte): return
	if calme: return
	var entree := clampf(_t / ENTREE, 0.0, 1.0)
	var pose := 1.0 - pow(1.0 - entree, 3.0)
	var sortie := clampf((duree - _t) / SORTIE, 0.0, 1.0)
	modulate.a = minf(0.35 + 0.65 * entree, sortie)
	_carte.scale = Vector2.ONE * (lerpf(0.94, 1.0, pose) + 0.012 * _t / duree)
	_titre.scale = Vector2.ONE * lerpf(1.28 if fait.nous else 1.0, 1.0, 1.0 - pow(1.0 - clampf(_t / 0.28, 0.0, 1.0), 3.0))
	_visage.position.x = lerpf(-_visage.size.x * 0.5, _visage_x, 1.0 - pow(1.0 - clampf((_t - 0.05) / 0.3, 0.0, 1.0), 3.0))
	var passe := _t >= BASCULE
	var marque: Array = fait.score if passe else fait.avant
	_score.text = "%d – %d" % [int(marque[0]), int(marque[1])]
	_score.scale = Vector2.ONE * (1.0 + 0.22 * (1.0 - clampf((_t - BASCULE) / 0.25, 0.0, 1.0)) if passe else 1.0)
	if _foule != null: _foule.set_shader_parameter("temps", _t)
	if _pluie != null:
		_pluie.temps = _t
		_pluie.queue_redraw()

## Coupée ou finie : l'image se retire tout de suite, le match reprend à la même seconde.
func finir() -> void:
	if _fini: return
	_fini = true
	hide()
	queue_free()

func _input(event: InputEvent) -> void:
	if _fini or not is_visible_in_tree(): return
	var touche := event as InputEventKey
	var souris := event as InputEventMouseButton
	if touche != null and touche.pressed and not touche.echo and touche.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
		get_viewport().set_input_as_handled()
		finir()
	elif souris != null and souris.pressed and souris.button_index == MOUSE_BUTTON_LEFT:
		# Sur l'image, le clic ne fait que couper ; ailleurs, le bouton visé répond aussi.
		if is_instance_valid(_carte) and _carte.get_global_rect().has_point(souris.position): get_viewport().set_input_as_handled()
		finir()
