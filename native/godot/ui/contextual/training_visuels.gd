extends RefCounted
## Briques d'Observer la préparation (training_view.gd) : portraits à anneau de condition, tuiles Aptes / Blessés /
## Chargés, plans du staff en tuiles à icône avec la répartition des séances calculée par le moteur (effectiveCounts).
const S = preload("res://ui/contextual/skin.gd")
const Charte = preload("res://ui/charte.gd")
const C = preload("res://ui/immersive08/components.gd")
const Ferme = preload("res://ui/ferme.gd")

# --- Données lues (aucun calcul de jeu) -----------------------------------------------------------

static func charge(joueur: Dictionary) -> float:
	var f: Variant = joueur.get("physicalLoad", {})
	if f is Dictionary: f = f.get("fatigue", 0)
	return clampf(float(f) if (f is int or f is float) else 0.0, 0.0, 100.0)

static func condition(joueur: Dictionary) -> float:
	var c: Variant = joueur.get("condition", 0)
	return clampf(float(c) if (c is int or c is float) else 0.0, 0.0, 100.0)

static func blessure(joueur: Dictionary) -> int:
	return int(joueur.get("injury", 0))

## Couleur de la condition : vert franc au-dessus de 75, orange à surveiller, rouge sous 60 (toujours avec le chiffre).
static func couleur_condition(valeur: float) -> Color:
	if valeur >= 75.0: return Charte.CONDITION
	if valeur >= 60.0: return Charte.INTENSIF
	return Charte.PERTE

## Couleur de la charge : turquoise faible, orange soutenue, rouge au-delà du seuil de repos (45).
static func couleur_charge(valeur: float) -> Color:
	if valeur >= 45.0: return Charte.PERTE
	if valeur >= 25.0: return Charte.INTENSIF
	return Charte.REPOS

static func prenom_nom(joueur: Dictionary) -> Array:
	var complet := str(joueur.get("name", "")).strip_edges()
	var coupure := complet.find(" ")
	if coupure <= 0: return ["", complet]
	return [complet.substr(0, coupure), complet.substr(coupure + 1)]

# --- Petits composants -----------------------------------------------------------------------------

static func texte(valeur: Variant, taille: int, couleur: Color, police: Font = null) -> Label:
	var l := Label.new()
	l.text = str(valeur)
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", couleur)
	l.add_theme_font_override("font", police if police != null else C.BOLD)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func carte(fond: Color = Charte.PANNEAU_2, rayon: int = Charte.RAYON_CARTE, marge: int = 8) -> PanelContainer:
	var p := PanelContainer.new()
	var style := Charte.style_panneau(fond, rayon, marge)
	p.add_theme_stylebox_override("panel", style)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

## Pictogramme (icon-paths.json) à taille fixe : les polices du jeu n'ont ni ♥ ni ✚ ni ▲.
static func icone(id: String, cote: float, couleur: Color) -> TextureRect:
	var r := TextureRect.new()
	r.texture = C.icon_texture(id, couleur)
	r.custom_minimum_size = Vector2(cote, cote)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

## Croix de blessure dessinée (pastille rouge, croix ivoire).
class Croix extends Control:
	var couleur := Color.WHITE
	var fond := Color.TRANSPARENT
	func _draw() -> void:
		var c := minf(size.x, size.y)
		var o := (size - Vector2(c, c)) / 2.0
		if fond.a > 0.0: draw_rect(Rect2(o, Vector2(c, c)), fond)
		var e := c * 0.2
		draw_rect(Rect2(o + Vector2((c - e) / 2.0, c * 0.2), Vector2(e, c * 0.6)), couleur)
		draw_rect(Rect2(o + Vector2(c * 0.2, (c - e) / 2.0), Vector2(c * 0.6, e)), couleur)

static func croix(cote: float, couleur: Color, fond: Color = Color.TRANSPARENT) -> Croix:
	var x := Croix.new()
	x.couleur = couleur
	x.fond = fond
	x.custom_minimum_size = Vector2(cote, cote)
	x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	x.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return x

static func signe(id: String, cote: float, couleur: Color) -> Control:
	return croix(cote, couleur) if id == "croix" else icone(id, cote, couleur)

## Pastille : voile de la couleur, signe + mot dans la couleur (jamais la couleur seule).
static func pastille(signe_id: String, mot: String, couleur: Color, taille: int = 14) -> PanelContainer:
	var p := PanelContainer.new()
	var style := Charte.style_pilule(Color(couleur, .18), Color.TRANSPARENT, 8, 2)
	style.set_corner_radius_all(Charte.RAYON_PETIT)
	p.add_theme_stylebox_override("panel", style)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var rangee := HBoxContainer.new()
	rangee.add_theme_constant_override("separation", 5)
	if not signe_id.is_empty(): rangee.add_child(signe(signe_id, taille, couleur))
	rangee.add_child(texte(mot, taille, couleur))
	p.add_child(rangee)
	return p

## Contenu cliquable : un MarginContainer porte le contenu et, par-dessus, un bouton plat de même taille (survol ivoire 8 %,
## focus clavier). Le conteneur prend la taille réelle du contenu (aucune mesure avant l'entrée dans l'arbre).
## Le bouton est rangé dans la méta « bouton » du conteneur rendu.
static func cliquable(contenu: Control, action: Callable, nom: String, bulle: String = "") -> MarginContainer:
	var boite := MarginContainer.new()
	boite.name = nom
	for bord in ["left", "right", "top", "bottom"]: boite.add_theme_constant_override("margin_" + bord, 0)
	boite.add_child(contenu)
	_ignorer(contenu)
	var b := Button.new()
	b.name = "Bouton"
	b.flat = true
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.tooltip_text = bulle
	var vide := StyleBoxFlat.new()
	vide.bg_color = Color.TRANSPARENT
	vide.set_corner_radius_all(Charte.RAYON_CARTE)
	var survol := vide.duplicate() as StyleBoxFlat
	survol.bg_color = Color(Charte.IVOIRE, .08)
	var focus := vide.duplicate() as StyleBoxFlat
	focus.set_border_width_all(2)
	focus.border_color = Charte.IVOIRE
	for etat in ["normal", "disabled"]: b.add_theme_stylebox_override(etat, vide)
	for etat in ["hover", "pressed"]: b.add_theme_stylebox_override(etat, survol)
	b.add_theme_stylebox_override("focus", focus)
	b.pressed.connect(action)
	boite.add_child(b)
	boite.set_meta("bouton", b)
	return boite

static func _ignorer(n: Node) -> void:
	if n is Control: (n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for e in n.get_children(): _ignorer(e)

## Jauge horizontale pleine : rail sombre, remplissage coloré.
class Jauge extends Control:
	var valeur := 0.0
	var couleur := Color.WHITE
	func _draw() -> void:
		var h := size.y
		draw_rect(Rect2(Vector2.ZERO, size), Charte.PANNEAU_3)
		var w := size.x * clampf(valeur / 100.0, 0.0, 1.0)
		if w > 0.0: draw_rect(Rect2(0, 0, w, h), couleur)

static func jauge(valeur: float, couleur: Color, largeur: float, hauteur: float = 8.0) -> Jauge:
	var j := Jauge.new()
	j.valeur = valeur
	j.couleur = couleur
	j.custom_minimum_size = Vector2(largeur, hauteur)
	j.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	j.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return j

## Anneau de condition autour d'un portrait (ou seul) : arc coloré proportionnel à la valeur.
class Anneau extends Control:
	var valeur := 0.0
	var couleur := Color.WHITE
	var epaisseur := 5.0
	func _draw() -> void:
		var centre := size / 2.0
		var rayon := minf(size.x, size.y) / 2.0 - epaisseur / 2.0
		draw_arc(centre, rayon, 0.0, TAU, 64, Charte.PANNEAU_3, epaisseur, true)
		var fin := -PI / 2.0 + TAU * clampf(valeur / 100.0, 0.0, 1.0)
		if valeur > 0.0: draw_arc(centre, rayon, -PI / 2.0, fin, 64, couleur, epaisseur, true)

## Portrait entouré de son anneau de condition ; croix rouge en coin si blessé.
static func portrait_anneau(joueur: Dictionary, cote: float, epaisseur: float = 5.0) -> Control:
	var boite := Control.new()
	boite.custom_minimum_size = Vector2(cote, cote)
	boite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var valeur := condition(joueur)
	var marge := epaisseur + 3.0
	var diametre := cote - 2.0 * marge
	# Disque : le portrait (vraie photo carrée du pack ou visage généré) est découpé en rond à l'intérieur de l'anneau
	# par un Panel entièrement arrondi qui ne dessine que ses enfants (clip_children), sans rien déformer.
	var disque := Panel.new()
	disque.name = "PortraitDisque"
	var forme := StyleBoxFlat.new()
	forme.bg_color = Charte.PANNEAU_3
	forme.set_corner_radius_all(int(ceilf(diametre / 2.0)))
	forme.anti_aliasing = true
	disque.add_theme_stylebox_override("panel", forme)
	disque.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	disque.position = Vector2(marge, marge)
	disque.size = Vector2(diametre, diametre)
	disque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boite.add_child(disque)
	# Vraie photo du pack : déjà recadrée en buste par game_skin.gd (ui/recadrage_visage.gd, même cadrage que le banc
	# et les listes) ; elle remplit le disque telle quelle, sans second rognage. Visage généré : image un peu plus
	# grande que le disque, décalée vers le bas pour que le visage tombe au centre du cercle (COVERED).
	var photo_pack := not S.Base._pack_path(joueur).is_empty()
	var agrandi := diametre if photo_pack else diametre * 1.12
	var image := S.G.portrait(int(joueur.get("portraitIndex", 0)), int(agrandi), joueur)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if photo_pack and image.material == null:
		image.position = Vector2.ZERO
	else:
		image.position = Vector2((diametre - agrandi) / 2.0, (diametre - agrandi) / 2.0 + diametre * 0.04)
	image.size = Vector2(agrandi, agrandi)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	disque.add_child(image)
	var anneau := Anneau.new()
	anneau.valeur = valeur
	anneau.couleur = couleur_condition(valeur)
	anneau.epaisseur = epaisseur
	anneau.position = Vector2.ZERO
	anneau.size = Vector2(cote, cote)
	anneau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boite.add_child(anneau)
	if blessure(joueur) > 0:
		var d := cote * 0.34
		var badge := croix(d, Charte.IVOIRE, Charte.PERTE)
		badge.position = Vector2(cote - d, 0)
		badge.size = Vector2(d, d)
		boite.add_child(badge)
	return boite

## Prénom petit, NOM gras, sur deux lignes ; la taille baisse si le nom dépasse (jamais tronqué).
static func nom_deux_lignes(joueur: Dictionary, largeur: float, taille_nom: int = 19) -> VBoxContainer:
	var bloc := VBoxContainer.new()
	bloc.add_theme_constant_override("separation", -4)
	bloc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var parts := prenom_nom(joueur)
	if not str(parts[0]).is_empty(): bloc.add_child(texte(parts[0], _taille(str(parts[0]), 14, C.MEDIUM, largeur), Charte.IVOIRE_2, C.MEDIUM))
	bloc.add_child(texte(str(parts[1]).to_upper(), _taille(str(parts[1]).to_upper(), taille_nom, C.EXTRA_BOLD, largeur), Charte.IVOIRE, C.EXTRA_BOLD))
	return bloc

static func _taille(valeur: String, taille: int, police: Font, largeur: float) -> int:
	var t := taille
	while t > 11 and police.get_string_size(valeur, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x > largeur - 2.0: t -= 1
	return t

## Avis du préparateur en pastille cliquable : état calculé par le moteur (decisions.training.adviceState), mot court,
## icône et couleur ; la phrase du préparateur reste en infobulle.
static func pastille_avis(training: Dictionary, action: Callable) -> Control:
	var etat: Dictionary = training.get("adviceState", {})
	var n := int(etat.get("count", 0))
	var def: Array = {"charge": ["train", "%d titulaire%s chargé%s" % [n, "s" if n > 1 else "", "s" if n > 1 else ""], Charte.INTENSIF],
		"fatigue": ["warning", "XV fatigué", Charte.PERTE]}.get(str(etat.get("kind", "")), ["check", "Prêt", Charte.CONDITION])
	var p := pastille(def[0], "Préparateur · " + str(def[1]), def[2], 17)
	var b := cliquable(p, action, "TrainingAdvice", str(training.get("advice", "")))
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return b

# --- Tuiles « État du groupe » ---------------------------------------------------------------------

## Trois tuiles de comptage en tête de colonne (aptes, blessés, chargés), toutes cliquables : elles filtrent la liste.
static func tuiles_groupe(vue: Control, effectif: Array) -> HBoxContainer:
	var aptes := 0
	var blesses := 0
	var charges := 0
	for j: Dictionary in effectif:
		if blessure(j) > 0: blesses += 1
		else: aptes += 1
		if charge(j) >= 45.0: charges += 1
	var rangee := HBoxContainer.new()
	rangee.add_theme_constant_override("separation", 8)
	var filtre := str(vue.get_meta("filtre_groupe", ""))
	for t: Array in [["aptes", aptes, "APTES", Charte.CONDITION, "check"], ["blesses", blesses, "BLESSÉS", Charte.PERTE, "croix"], ["charges", charges, "CHARGÉS", Charte.INTENSIF, "train"]]:
		var tuile := carte(Charte.PANNEAU_2.lerp(t[3], .16 if filtre == t[0] else .08), Charte.RAYON_CARTE, 6)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", -2)
		var haut := HBoxContainer.new()
		haut.add_theme_constant_override("separation", 6)
		haut.add_child(signe(t[4], 20, t[3]))
		haut.add_child(texte(str(t[1]), 30, t[3], C.EXTRA_BOLD))
		col.add_child(haut)
		col.add_child(texte(t[2], 13, Charte.IVOIRE_2, C.MEDIUM))
		tuile.add_child(col)
		if filtre == t[0]:
			var style := (tuile.get_theme_stylebox("panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
			style.set_border_width_all(2)
			style.border_color = t[3]
			tuile.add_theme_stylebox_override("panel", style)
		var cle: String = t[0]
		var bouton := cliquable(tuile, func():
			vue.set_meta("filtre_groupe", "" if str(vue.get_meta("filtre_groupe", "")) == cle else cle)
			vue.call("_dessiner"), "TrainingRoomFilter_" + cle, "%d %s" % [t[1], str(t[2]).to_lower()])
		bouton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rangee.add_child(bouton)
	return rangee

# --- Plans du staff en tuiles à icône -----------------------------------------------------------------

## Pictogramme de chaque plan (choix d'affichage) ; la répartition des séances vient du moteur.
const ICONES_PLAN := {"proteger": "shield", "relever": "school", "equilibrer": "renew"}
## Modes de séance du moteur (effectiveCounts) : mot et couleur de la charte.
const MODES := [["repos", "Repos", "renew"], ["normal", "Normal", "check"], ["intense", "Intensif", "train"]]

static func couleur_mode(mode: String) -> Color:
	return {"repos": Charte.REPOS, "intense": Charte.INTENSIF}.get(mode, Charte.NORMAL)

static func tuile_plan(plan: Dictionary, action: Callable, actif: bool) -> Control:
	var cle := str(plan.get("key", ""))
	var fond := carte(Charte.PANNEAU_2, Charte.RAYON_CARTE, 10)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	fond.add_child(col)
	var titre := HBoxContainer.new()
	titre.add_theme_constant_override("separation", 8)
	titre.add_child(icone(str(ICONES_PLAN.get(cle, "train")), 24, Charte.IVOIRE))
	titre.add_child(texte(str(plan.get("label", "")), 19, Charte.IVOIRE, C.BOLD))
	col.add_child(titre)
	# Répartition prévue par le moteur : une pilule par mode de séance non vide (chiffre + mot + couleur).
	var parts := HBoxContainer.new()
	parts.name = "TrainingPlanSplit"
	parts.add_theme_constant_override("separation", 6)
	var comptes: Dictionary = plan.get("effectiveCounts", {})
	for m: Array in MODES:
		var n := int(comptes.get(m[0], 0))
		if n <= 0: continue
		var pilule := PanelContainer.new()
		var st := Charte.style_pilule(Color(couleur_mode(m[0]), .2), Color.TRANSPARENT, 8, 2)
		st.set_corner_radius_all(Charte.RAYON_PETIT)
		pilule.add_theme_stylebox_override("panel", st)
		var l := HBoxContainer.new()
		l.add_theme_constant_override("separation", 5)
		l.add_child(icone(m[2], 14, couleur_mode(m[0])))
		l.add_child(texte(str(n), 15, Charte.IVOIRE, C.EXTRA_BOLD))
		l.add_child(texte(m[1], 14, couleur_mode(m[0]), C.BOLD))
		pilule.add_child(l)
		parts.add_child(pilule)
	col.add_child(parts)
	var b := cliquable(fond, action, "TrainingRoomPlan_" + cle, str(plan.get("detail", "")))
	var bouton := b.get_meta("bouton") as Button
	bouton.set_meta("contextual_enabled", actif)
	Ferme.si(bouton, not actif, "ferme", "", Ferme.ECRAN)
	return b

# --- Colonne de droite : charge, priorités, actions (revue de Léo du 21/11/2026 : même style que les tuiles de plans) ---

## Une tuile par mode de séance ; le mode choisi est teinté, liseré et coché. Le choix reste local jusqu'à la séance.
static func choix_charge(mode_actuel: String, au_choix: Callable, actif: bool) -> HBoxContainer:
	var rangee := HBoxContainer.new()
	rangee.name = "TrainingModeChoice"
	rangee.add_theme_constant_override("separation", 6)
	for m: Array in MODES:
		var choisi: bool = m[0] == mode_actuel
		var couleur := couleur_mode(m[0])
		var fond := carte(Charte.PANNEAU_2.lerp(couleur, .22 if choisi else .05), Charte.RAYON_CARTE, 8)
		if choisi:
			var st := (fond.get_theme_stylebox("panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
			st.set_border_width_all(2)
			st.border_color = couleur
			fond.add_theme_stylebox_override("panel", st)
		var l := HBoxContainer.new()
		l.add_theme_constant_override("separation", 6)
		l.alignment = BoxContainer.ALIGNMENT_CENTER
		l.add_child(icone("check" if choisi else m[2], 18, couleur))
		l.add_child(texte(m[1], 17, Charte.IVOIRE if choisi else Charte.IVOIRE_2, C.BOLD))
		fond.add_child(l)
		var cle: String = m[0]
		var b := cliquable(fond, func(): au_choix.call(cle), "TrainingMode_" + cle, str(m[1]))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bouton := b.get_meta("bouton") as Button
		bouton.set_meta("contextual_enabled", actif)
		Ferme.si(bouton, not actif, "ferme", "", Ferme.ECRAN)
		rangee.add_child(b)
	return rangee

## Priorités de la semaine : une couleur et un pictogramme par priorité (ids du moteur, COLLECTIVE_FOCI).
const PRIORITES := {"aucune": ["heart", Charte.REPOS], "conquete": ["target", Charte.INTENSIF], "defence": ["shield", Charte.MORAL], "pied": ["ball", Charte.CONFIANCE]}

static func tuiles_priorites(options: Array, choisie: Variant, au_choix: Callable, actif: bool) -> GridContainer:
	var grille := GridContainer.new()
	grille.name = "TrainingFocusGrid"
	grille.columns = 2
	grille.add_theme_constant_override("h_separation", 8)
	grille.add_theme_constant_override("v_separation", 8)
	for option: Dictionary in options:
		var id := str(option.get("id", ""))
		var def: Array = PRIORITES.get(id, ["target", Charte.NORMAL])
		var couleur: Color = def[1]
		var choisi := str(choisie) == id
		var fond := carte(Charte.PANNEAU_2.lerp(couleur, .2 if choisi else .04), Charte.RAYON_CARTE, 10)
		if choisi:
			var st := (fond.get_theme_stylebox("panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
			st.set_border_width_all(2)
			st.border_color = couleur
			fond.add_theme_stylebox_override("panel", st)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 4)
		var haut := HBoxContainer.new()
		haut.add_child(icone(def[0], 34, couleur))
		var air := Control.new()
		air.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		haut.add_child(air)
		if choisi: haut.add_child(icone("check", 20, couleur))
		col.add_child(haut)
		var nom := str(option.get("label", ""))
		col.add_child(texte(nom, _taille(nom, 17, C.BOLD, 140), Charte.IVOIRE if choisi else Charte.IVOIRE_2, C.BOLD))
		fond.add_child(col)
		var b := cliquable(fond, func(): au_choix.call(id), "TrainingFocus_" + id, str(option.get("description", "")))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bouton := b.get_meta("bouton") as Button
		bouton.set_meta("contextual_enabled", actif)
		Ferme.si(bouton, not actif, "ferme", "", Ferme.ECRAN)
		grille.add_child(b)
	return grille

## Bouton secondaire discret (contour fin, pictogramme) : garder les réglages.
static func bouton_secondaire(mot: String, icone_id: String, action: Callable, nom: String) -> Control:
	var fond := PanelContainer.new()
	var st := Charte.style_pilule(Color.TRANSPARENT, Charte.FILET.lightened(.2), 12, 6)
	st.set_border_width_all(1)
	fond.add_theme_stylebox_override("panel", st)
	var l := HBoxContainer.new()
	l.add_theme_constant_override("separation", 6)
	l.add_child(icone(icone_id, 16, Charte.IVOIRE_2))
	l.add_child(texte(mot, 15, Charte.IVOIRE_2, C.BOLD))
	fond.add_child(l)
	var b := cliquable(fond, action, nom, mot)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	(b.get_meta("bouton") as Button).set_meta("contextual_enabled", true)
	return b

## Bouton principal de la salle : aplat vert franc de la charte (le doré reste à Continuer), texte crème.
static func bouton_seance(action: Callable, actif: bool) -> Button:
	var b := Button.new()
	b.name = "TrainingPerform"
	b.text = "Effectuer la séance"
	b.icon = C.icon_texture("train", Charte.CREME)
	b.expand_icon = false
	b.add_theme_constant_override("icon_max_width", 24)
	b.add_theme_constant_override("h_separation", 10)
	b.custom_minimum_size.y = 54
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", C.EXTRA_BOLD)
	b.add_theme_font_size_override("font_size", 22)
	for cle in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(cle, Charte.CREME)
	b.add_theme_color_override("font_disabled_color", Charte.IVOIRE_3)
	var fonds := {"normal": Charte.VERT_FRANC, "hover": Charte.VERT_FRANC.lightened(.12), "pressed": Charte.VERT_FRANC.darkened(.1), "focus": Charte.VERT_FRANC}
	for etat in fonds:
		var st := Charte.style_panneau(fonds[etat], Charte.RAYON_CARTE, 10)
		if etat == "focus":
			st.set_border_width_all(2)
			st.border_color = Charte.CREME
		b.add_theme_stylebox_override(etat, st)
	b.add_theme_stylebox_override("disabled", Charte.style_panneau(Charte.PANNEAU_3, Charte.RAYON_CARTE, 10))
	b.set_meta("contextual_enabled", actif)
	Ferme.si(b, not actif, "ferme", "", Ferme.ECRAN)
	b.pressed.connect(action)
	return b
