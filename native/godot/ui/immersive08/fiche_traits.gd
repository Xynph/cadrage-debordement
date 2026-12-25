extends RefCounted
## Traits singuliers d'un joueur (manies, goûts, rituels, façons d'être, lien avec un coéquipier) sur la fiche : de quoi
## s'attacher par des détails. Récit seulement : aucune note, aucun chiffre ; les traits se révèlent avec le temps
## (clubLife.traitsSinguliers, moteur traits-singuliers.cjs) et un emplacement pas encore révélé reste un tiret.
## Structure retenue par Léo (19/12/2026) : bande de pastilles en ligne, en bas de la Vue d'ensemble.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")

const MOTS := {"manie": "MANIE", "gout": "GOÛT", "rituel": "RITUEL", "maniere": "MANIÈRE", "lien": "LIEN"}
## Une couleur d'état de la charte par genre, toujours avec le mot.
static func couleur(genre: String) -> Color:
	match genre:
		"manie": return Charte.CONDITION
		"gout": return Charte.MORAL
		"rituel": return Charte.CONFIANCE
		"maniere": return Charte.REPOS
	return Charte.INTENSIF

## Entrée du joueur dans la projection (vide pour un joueur d'un autre club) : {traits:[…], restants:n}.
static func donnees(app: Control, id: String) -> Dictionary:
	var vie: Variant = app.model.get("clubLife", {})
	if not (vie is Dictionary): return {}
	var bloc: Variant = (vie as Dictionary).get("traitsSinguliers", {})
	if not (bloc is Dictionary): return {}
	var joueurs: Variant = (bloc as Dictionary).get("joueurs", {})
	var ligne: Variant = (joueurs as Dictionary).get(id, {}) if joueurs is Dictionary else {}
	# Rien de révélé encore : pas de bloc (un bandeau de tirets ferait un trou mort).
	if not (ligne is Dictionary) or not ((ligne as Dictionary).get("traits", []) is Array) or ((ligne as Dictionary).get("traits", []) as Array).is_empty(): return {}
	return ligne as Dictionary

## Bande sur toute la largeur, en bas ; `extra` : de combien la page s'allonge.
const BANDE := 130.0
const EXTRA := 60.0
## Petite fenêtre : écart ajouté au-dessus de la bande pour qu'elle reste hors de l'écran tant qu'on ne défile pas.
const ECART_PETIT_ECRAN := 150.0

## Pose le bloc dans `zone` ; `ouvrir.call(id_coequipier)` ouvre la fiche du lien.
static func construire(parent: Control, zone: Rect2, ligne: Dictionary, ouvrir: Callable) -> Panel:
	var traits: Array = ligne.get("traits", []) if ligne.get("traits") is Array else []
	var carte := D.panel(parent, zone, "CARNET", "", "", "PlayerTraits")
	_pastilles(carte, zone, traits, maxi(int(ligne.get("restants", 0)), 0), ouvrir)
	return carte

static func _lien(parent: Control, rect: Rect2, trait_: Dictionary, ouvrir: Callable) -> void:
	var b := Button.new()
	b.name = "PlayerTraitLien"
	b.flat = true
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var vide := C.box(Color.TRANSPARENT, Color.TRANSPARENT, 0, 0)
	for etat in ["normal", "hover", "pressed", "focus"]: b.add_theme_stylebox_override(etat, vide)
	parent.add_child(b)
	D.place(b, rect)
	var cible := str(trait_.get("lien", ""))
	b.pressed.connect(func(): ouvrir.call(cible))

static func _nouveau(parent: Control, x: float, y: float) -> void:
	var p := D.rect(parent, Rect2(x, y, 92, 28), Charte.VOILE_VERT, 6)
	p.name = "PlayerTraitNouveau"
	D.text(p, 46, 21, "NOUVEAU", 15, Charte.VERT_CLAIR, 700, 86, HORIZONTAL_ALIGNMENT_CENTER)

## B : pastilles en ligne, retour à la ligne ; un point de la couleur du genre devant chaque trait.
static func _pastilles(carte: Panel, zone: Rect2, traits: Array, vides: int, ouvrir: Callable) -> void:
	var police := C.font(600)
	var x := 24.0
	var y := 76.0
	var maxi_x := zone.size.x - 24.0
	for t: Dictionary in traits:
		var genre := str(t.get("genre", ""))
		var texte := str(t.get("texte", ""))
		var mot_genre: String = MOTS.get(genre, genre.to_upper())
		var lm := police.get_string_size(mot_genre, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x * 1.3 + 8.0
		var l := (lm + police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x) * 1.18 + 56.0 + (100.0 if t.get("nouveau", false) else 0.0)
		if x + l > maxi_x and x > 24.0:
			x = 24.0
			y += 52.0
		var fond := D.rect(carte, Rect2(x, y, l, 42), Charte.PANNEAU_3, 21)
		D.text(fond, 24, 28, mot_genre, 19, couleur(genre), 700, lm + 6)
		var mot := D.text(fond, 20 + lm + 14, 29, texte, 22, Charte.IVOIRE, 600, l - lm - 50)
		mot.name = "PlayerTraitTexte"
		if genre == "lien": _lien(carte, Rect2(x, y, l, 42), t, ouvrir)
		if t.get("nouveau", false): _nouveau(fond, l - 106, 7)
		x += l + 12.0
	for i in vides:
		if x + 74.0 > maxi_x and x > 24.0:
			x = 24.0
			y += 52.0
		D.rect(carte, Rect2(x, y, 74, 42), Charte.PANNEAU_3, 21)
		D.text(carte, x + 37, y + 29, "—", 22, Charte.IVOIRE_3, 600, 60, HORIZONTAL_ALIGNMENT_CENTER).name = "PlayerTraitVide"
		x += 86.0
