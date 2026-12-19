extends RefCounted
## Traits singuliers d'un joueur (manies, goûts, rituels, façons d'être, lien avec un coéquipier) sur la fiche : de quoi
## s'attacher par des détails. Récit seulement : aucune note, aucun chiffre ; les traits se révèlent avec le temps
## (clubLife.traitsSinguliers, moteur traits-singuliers.cjs) et un emplacement pas encore révélé reste un tiret.
## Trois structures, choisies par CD_TRAITS_VARIANTE (A carnet en liste, B pastilles en ligne, C trois cartes).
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

static func variante() -> String:
	var v := OS.get_environment("CD_TRAITS_VARIANTE")
	return v if v in ["A", "B", "C"] else "A"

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

## A : carnet en liste sous « Postes et rôles » (colonne de gauche ; la colonne de droite, Contrat compris, ne bouge pas) ; B et C : bande sur toute la largeur, en bas.
## `extra` : de combien la page s'allonge (les cartes du bas gardent de quoi respirer).
static func hauteur_carnet(v: String) -> float:
	return 190.0 if v == "A" else 0.0

## Hauteur de la carte « Postes et rôles » quand le carnet A la suit.
static func hauteur_postes(v: String) -> float:
	return 380.0 if v == "A" else 0.0

static func hauteur_bande(v: String) -> float:
	return 130.0 if v == "B" else 150.0 if v == "C" else 0.0

static func extra(v: String) -> float:
	return 118.0 if v == "A" else 60.0 if v == "B" else 80.0

## Pose le bloc dans `zone` ; `ouvrir.call(id_coequipier)` ouvre la fiche du lien.
static func construire(parent: Control, zone: Rect2, ligne: Dictionary, ouvrir: Callable, v: String = "") -> Panel:
	var forme := v if not v.is_empty() else variante()
	var traits: Array = ligne.get("traits", []) if ligne.get("traits") is Array else []
	var restants := int(ligne.get("restants", 0))
	var carte := D.panel(parent, zone, "CARNET" if forme != "C" else "", "", "", "PlayerTraits")
	var vides := maxi(restants, 0) + (0 if traits.size() + restants > 0 else 0)
	match forme:
		"B": _pastilles(carte, zone, traits, vides, ouvrir)
		"C": _cartes(carte, zone, traits, vides, ouvrir)
		_: _liste(carte, zone, traits, vides, ouvrir)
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

## A : carnet, une ligne par trait — mot de genre en pastille, trait en clair, lien cliquable.
static func _liste(carte: Panel, zone: Rect2, traits: Array, vides: int, ouvrir: Callable) -> void:
	var y := 68.0
	var largeur := zone.size.x
	for t: Dictionary in traits:
		var genre := str(t.get("genre", ""))
		var teinte := couleur(genre)
		var pastille := D.rect(carte, Rect2(24, y, 118, 32), Color(teinte, .15), 8)
		D.text(pastille, 59, 23, MOTS.get(genre, genre.to_upper()), 17, teinte, 700, 112, HORIZONTAL_ALIGNMENT_CENTER)
		var texte := D.text(carte, 160, y + 25, str(t.get("texte", "")), 22, Charte.IVOIRE, 600, largeur - 160 - (140 if t.get("nouveau", false) else 28))
		texte.name = "PlayerTraitTexte"
		if genre == "lien": _lien(carte, Rect2(150, y - 4, largeur - 174, 40), t, ouvrir)
		if t.get("nouveau", false): _nouveau(carte, largeur - 116, y + 2)
		y += 40.0
	for i in vides:
		D.rect(carte, Rect2(24, y, 118, 32), Charte.PANNEAU_3, 8)
		D.text(carte, 160, y + 25, "—", 22, Charte.IVOIRE_3, 600, 60).name = "PlayerTraitVide"
		y += 40.0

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
		var lm := police.get_string_size(mot_genre, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x * 1.3 + 8.0
		var l := (lm + police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x) * 1.18 + 56.0 + (100.0 if t.get("nouveau", false) else 0.0)
		if x + l > maxi_x and x > 24.0:
			x = 24.0
			y += 52.0
		var fond := D.rect(carte, Rect2(x, y, l, 42), Charte.PANNEAU_3, 21)
		D.text(fond, 20, 28, mot_genre, 16, couleur(genre), 700, lm + 6)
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

## C : trois cartes côte à côte (mot de genre en haut, trait en grand), toujours trois emplacements.
static func _cartes(carte: Panel, zone: Rect2, traits: Array, vides: int, ouvrir: Callable) -> void:
	var n := maxi(3, traits.size() + vides)
	var gouttiere := 12.0
	var l := (zone.size.x - 40.0 - gouttiere * (n - 1)) / n
	for i in n:
		var x := 20.0 + i * (l + gouttiere)
		var fond := D.rect(carte, Rect2(x, 20, l, zone.size.y - 40), Charte.PANNEAU_3, 12)
		if i < traits.size():
			var t: Dictionary = traits[i]
			var genre := str(t.get("genre", ""))
			var teinte := couleur(genre)
			D.rect(fond, Rect2(0, 0, 6, zone.size.y - 40), teinte, 3)
			D.text(fond, 24, 40, MOTS.get(genre, genre.to_upper()), 17, teinte, 700, l - 40)
			var texte := D.text(fond, 24, 82, str(t.get("texte", "")), 23, Charte.IVOIRE, 600, l - 44, HORIZONTAL_ALIGNMENT_LEFT, true)
			texte.name = "PlayerTraitTexte"
			texte.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			if genre == "lien": _lien(carte, Rect2(x, 20, l, zone.size.y - 40), t, ouvrir)
			if t.get("nouveau", false): _nouveau(fond, l - 106, 8)
		else:
			D.text(fond, l / 2.0, (zone.size.y - 40) / 2.0 + 12, "—", 28, Charte.IVOIRE_3, 600, l - 20, HORIZONTAL_ALIGNMENT_CENTER).name = "PlayerTraitVide"
