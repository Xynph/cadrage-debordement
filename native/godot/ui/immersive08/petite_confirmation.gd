extends RefCounted
## Habillage commun des confirmations, avis et refus (main_dialogues.gd, main_moteur.gd `failed`) :
## petite fenêtre ardoise sans barre de titre, visage à gauche (la personne nommée, l'écusson du club ou Gabi), titre en
## grand, texte du jeu et un seul bouton doré. La fenêtre native, ses signaux, son texte et ses boutons restent ceux de
## l'appelant ; tout est posé en enfant interne, donc invisible pour qui reprend le contenu d'une fenêtre.
## Cotes en pixels à l'échelle 1 : dialogs.gd agrandit le contenu entier au-delà de 1920 x 1080.
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/game_skin.gd")
const Gabi = preload("res://guide/coach_portrait.gd")
const Ardoise = preload("res://ui/contextual/match_menu_joueur.gd")

const CLE := "petite_confirmation"
const MARGE := 22
const VISAGE := 116
const ECART := 22
const TITRE_MAX := 30
const TITRE_MIN := 22
const INTERLIGNE := 6
const BOUTON := Vector2(140, 40)
## Décisions qui engagent le club ou la carrière entière : l'écusson du club à la place d'un visage.
const AVEC_ECUSSON := ["Une nouvelle saison", "Une nouvelle histoire", "Reprendre cette carrière", "Revenir à la sauvegarde précédente ?"]

## À appeler entre `prepare` et l'ouverture, titre et texte déjà posés. `refus` : anneau et repère « ! » rouges.
static func habiller(d: AcceptDialog, app: Control, refus := false) -> void:
	d.borderless = true
	d.transparent = true
	d.transparent_bg = true
	d.set_meta(CLE, true)
	var fond := Ardoise.style_ardoise(MARGE, false)
	d.add_theme_stylebox_override("panel", fond)
	d.add_theme_constant_override("buttons_separation", 14)
	d.add_theme_constant_override("buttons_min_width", int(BOUTON.x))
	d.add_theme_constant_override("buttons_min_height", int(BOUTON.y))
	var decor := Control.new()
	decor.name = "PetiteConfirmationDecor"
	decor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.add_child(decor, false, Node.INTERNAL_MODE_BACK)
	var titre := Label.new()
	titre.name = "PetiteConfirmationTitre"
	titre.text = d.title
	titre.uppercase = true
	titre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	titre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titre.add_theme_font_override("font", Charte.TITRE_EXTRA)
	titre.add_theme_color_override("font_color", Charte.IVOIRE)
	titre.add_theme_constant_override("line_spacing", 0)
	decor.add_child(titre)
	decor.add_child(_visage(app, _sujet(app, d.title, d.dialog_text), refus))
	decor.resized.connect(_poser.bind(decor))
	_voiler(d, app)

## Repasse après l'habillage général (dialogs.gd `_dress`, à chaque ouverture) : texte à droite du visage, boutons à droite.
static func finir(d: AcceptDialog) -> void:
	if not d.has_meta(CLE): return
	var gauche := float(VISAGE + ECART)
	var largeur := maxf(200.0, float(d.min_size.x) / d.content_scale_factor - 2 * MARGE - gauche)
	var haut := _titre_taille(d.title, largeur)
	var texte := d.get_label()
	var marge := StyleBoxEmpty.new()
	marge.content_margin_left = gauche
	marge.content_margin_top = haut.y + INTERLIGNE
	texte.add_theme_stylebox_override("normal", marge)
	texte.add_theme_font_size_override("font_size", 18)
	texte.add_theme_color_override("font_color", Charte.IVOIRE)
	var ok := d.get_ok_button()
	var anneau := Charte.style_pilule(Color.TRANSPARENT, Charte.IVOIRE, 0, 0)
	anneau.draw_center = false
	anneau.set_border_width_all(2)
	anneau.set_expand_margin_all(3)
	ok.add_theme_stylebox_override("focus", anneau)
	var rang := ok.get_parent()
	for i in rang.get_child_count(true):
		var enfant := rang.get_child(i, true)
		if enfant is Button: (enfant as Button).add_theme_font_size_override("font_size", 18)
		# Les ressorts de Godot centrent les boutons : le premier garde toute la place, ils se rangent à droite.
		elif enfant is Control and i > 0: (enfant as Control).size_flags_horizontal = Control.SIZE_FILL
	var decor := d.find_child("PetiteConfirmationDecor", true, false) as Control
	if decor == null:
		for i in d.get_child_count(true):
			if d.get_child(i, true).name == "PetiteConfirmationDecor": decor = d.get_child(i, true) as Control
	if decor != null: _poser(decor)

## Corps et hauteur du titre : sur une ligne tant qu'il tient, sinon deux lignes au plus petit corps.
static func _titre_taille(texte: String, largeur: float) -> Vector2:
	var police: Font = Charte.TITRE_EXTRA
	var corps := TITRE_MAX
	while corps > TITRE_MIN and police.get_string_size(texte.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x > largeur: corps -= 1
	var hauteur := police.get_multiline_string_size(texte.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, largeur, corps).y
	return Vector2(corps, ceilf(hauteur))

static func _poser(decor: Control) -> void:
	var d := decor.get_window() as AcceptDialog
	if d == null or decor.size.x <= 0: return
	var gauche := float(VISAGE + ECART)
	var titre := decor.get_node("PetiteConfirmationTitre") as Label
	var taille := _titre_taille(titre.text, decor.size.x - gauche)
	titre.add_theme_font_size_override("font_size", int(taille.x))
	titre.position = Vector2(gauche, 0)
	titre.size = Vector2(decor.size.x - gauche, taille.y)
	var visage := decor.get_node_or_null("PetiteConfirmationVisage") as Control
	if visage == null: return
	# Centré dans la fenêtre (rangée des boutons comprise) ; en haut quand le texte est long.
	var hauteur := float(d.size.y) / d.content_scale_factor - 2 * MARGE
	visage.position = Vector2(0, 0.0 if hauteur > 2 * VISAGE else maxf(0.0, (hauteur - VISAGE) / 2.0))

## La personne dont parle la question (seul nom complet cité, joueur ou staff du club), l'écusson, sinon Gabi.
static func _sujet(app: Control, titre: String, texte: String) -> Dictionary:
	var model: Dictionary = app.get("model") if app.get("model") is Dictionary else {}
	var club: Variant = model.get("club")
	if titre in AVEC_ECUSSON and club is Dictionary and not (club as Dictionary).is_empty(): return {"club": club}
	var gens: Array = (model.get("squad", []) as Array).duplicate()
	var staff: Variant = model.get("staff")
	if staff is Dictionary and club is Dictionary:
		for equipe: Dictionary in staff.get("teams", []):
			if str(equipe.get("id", "")) == str(club.get("id", "")): gens.append_array(equipe.get("members", []))
	for phrase: String in [titre, texte]:
		var cites := gens.filter(func(p: Dictionary) -> bool: return str(p.get("name", "")).length() >= 5 and phrase.to_lower().contains(str(p.name).to_lower()))
		if cites.size() == 1: return {"personne": cites[0]}
		if cites.size() > 1: break
	return {}

static func _visage(app: Control, sujet: Dictionary, refus: bool) -> Control:
	var bloc := Control.new()
	bloc.name = "PetiteConfirmationVisage"
	bloc.size = Vector2.ONE * VISAGE
	bloc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if sujet.has("club"):
		var ecusson := G.crest(sujet.club, VISAGE)
		ecusson.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bloc.add_child(ecusson)
		ecusson.size = Vector2.ONE * VISAGE
		return bloc
	var ton: Color = Charte.PERTE if refus else Charte.IVOIRE_2 if sujet.has("personne") else Charte.MORAL
	var disque: Control = load("res://ui/immersive08/avant_match_delegation.gd").Disque.new()
	disque.couleur = ton
	bloc.add_child(disque)
	disque.size = bloc.size
	disque._poser()
	var image: TextureRect
	if sujet.has("personne"):
		image = G.portrait_lazy(int(sujet.personne.get("portraitIndex", 0)), VISAGE, sujet.personne)
		disque.fond.add_child(image)
		image.position = Vector2(0, -VISAGE * .05)
		image.size = Vector2(VISAGE, VISAGE * 1.1)
	else:
		var gabi := Gabi.new()
		gabi.framing = "visage"
		if refus: gabi.set_moment({"categorie": "mise_en_garde"})
		image = gabi
		disque.fond.add_child(image)
		image.size = bloc.size
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.tooltip_text = ""
	if refus: bloc.add_child(_repere())
	return bloc

## Repère du refus, autre que la couleur : un « ! » au bord du visage.
static func _repere() -> Control:
	var rond := Control.new()
	rond.name = "PetiteConfirmationRepere"
	rond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rond.size = Vector2(34, 34)
	rond.position = Vector2(VISAGE - 32, VISAGE - 34)
	rond.draw.connect(func():
		rond.draw_circle(Vector2(17, 17), 17, Charte.PANNEAU, true, -1.0, true)
		rond.draw_circle(Vector2(17, 17), 14, Charte.PERTE, true, -1.0, true)
		var police: Font = Charte.TITRE_EXTRA
		var l := police.get_string_size("!", HORIZONTAL_ALIGNMENT_LEFT, -1, 24)
		rond.draw_string(police, Vector2(17 - l.x / 2.0, 17 + police.get_ascent(24) / 2.0 - 3), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Charte.PANNEAU))
	return rond

## L'écran derrière s'assombrit tant que la question est posée (comme le menu de la carrière).
static func _voiler(d: AcceptDialog, app: Control) -> void:
	d.tree_entered.connect(func():
		if d.get_parent() != app: return
		var voile := ColorRect.new()
		voile.name = "PetiteConfirmationVoile"
		voile.color = Color(Charte.NUIT, .62)
		voile.z_index = 200
		voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		app.add_child.call_deferred(voile)
		voile.set_anchors_and_offsets_preset.call_deferred(Control.PRESET_FULL_RECT)
		var id := voile.get_instance_id()
		var lever := func():
			var noeud := instance_from_id(id) as Node
			if noeud != null and not noeud.is_queued_for_deletion(): noeud.queue_free()
		d.tree_exiting.connect(lever, CONNECT_ONE_SHOT)
		d.visibility_changed.connect(func():
			if not d.visible: lever.call()), CONNECT_ONE_SHOT)
