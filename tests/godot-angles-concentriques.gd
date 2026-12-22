extends SceneTree
## Coins concentriques et liseré des panneaux (choix de Léo du 20/12/2026, « A + liseré des panneaux ») : une carte dessine
## ses coins à RAYON_CARTE − RETRAIT_CARTE, un panneau garde 18 px et gagne un liseré 1 px translucide, une carte n'a pas de liseré,
## les boutons de la barre de pause suivent le cadre (18 − marge). Ligne ANGLES {checks, failures}.
const Charte = preload("res://ui/charte.gd")
const C = preload("res://ui/immersive08/components.gd")
const Barre = preload("res://ui/contextual/match_pause_barre.gd")
const Imprevu = preload("res://ui/imprevu_fenetre.gd")
var checks := 0
var failures: Array[String] = []
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)
func _initialize() -> void: call_deferred("run")
func run() -> void:
	check(Charte.concentrique(Charte.RAYON_CARTE) == Charte.RAYON_CARTE - Charte.RETRAIT_CARTE, "Une carte (12) passe à 6")
	check(Charte.concentrique(Charte.RAYON_PANNEAU) == Charte.RAYON_PANNEAU, "Un panneau (18) garde son rayon")
	check(Charte.concentrique(Charte.RAYON_PETIT) == Charte.RAYON_PETIT, "Une pastille (6) garde son rayon")
	check(Charte.concentrique(Charte.RAYON_PILULE) == Charte.RAYON_PILULE, "Une pilule garde son rayon")
	# Liseré : panneau oui, carte non.
	var p := Charte.style_panneau()
	check(p.border_width_left == 1 and p.border_width_top == 1 and p.border_width_right == 1 and p.border_width_bottom == 1, "Panneau : liseré de 1 px")
	check(absf(p.border_color.a - Charte.FILET_PANNEAU) < 0.001 and p.border_color.r == Charte.FILET.r, "Panneau : liseré en FILET translucide")
	check(p.corner_radius_top_left == Charte.RAYON_PANNEAU, "Panneau : coins à 18")
	var k := Charte.style_panneau(Charte.PANNEAU_2, Charte.RAYON_CARTE, 0)
	check(k.border_width_left == 0, "Carte (style_panneau à 12) : aucun liseré")
	# Cartes des composants : coins concentriques, pas de liseré ajouté.
	var carte := C.box(Charte.PANNEAU_2, Color.TRANSPARENT, Charte.RAYON_CARTE, 0)
	check(carte.corner_radius_top_left == maxi(3, C.px(Charte.RAYON_CARTE - Charte.RETRAIT_CARTE)), "C.box carte : coins concentriques (%d)" % carte.corner_radius_top_left)
	check(carte.border_width_left == 0, "C.box carte : sans liseré")
	check(carte.has_meta(Charte.CARTE_CONCENTRIQUE), "C.box carte : classée carte aux coins concentriques")
	check(carte.shadow_size > 0, "C.box carte : garde l'ombre de la charte (coins resserrés, pas d'angle droit sans ombre)")
	var pilule := C.box(Charte.PANNEAU_2, Color.TRANSPARENT, Charte.RAYON_PILULE, 0)
	check(pilule.corner_radius_top_left == Charte.RAYON_PILULE, "C.box pilule : inchangée")
	# Carte « à décider » du dilemme : coins concentriques, contour inchangé (pas de liseré ajouté).
	var contour := Color.TRANSPARENT
	var fond := Imprevu._fond(Charte.PANNEAU_2, Charte.RAYON_CARTE, 0, 0, contour)
	check(fond.corner_radius_top_left == maxi(3, C.px(Charte.RAYON_CARTE - Charte.RETRAIT_CARTE)), "Carte du dilemme : coins concentriques")
	check(fond.border_width_left == 0, "Carte du dilemme : aucun liseré ajouté")
	# Barre de pause : bouton à (18 − marge du cadre), jamais un coin plus rond que le cadre.
	for e in [1.0, 0.7, 0.5]:
		var b := Barre.bouton("T", "Test", "", "equipe", "", e, func(): pass)
		var s := b.get_theme_stylebox("normal") as StyleBoxFlat
		var attendu := roundi(Charte.rayon_interieur(Charte.RAYON_PANNEAU, 14.0 * e))
		check(s.corner_radius_top_left == attendu, "Barre de pause échelle %.1f : bouton à %d (a %d)" % [e, attendu, s.corner_radius_top_left])
		check(s.corner_radius_top_left <= Charte.RAYON_PANNEAU, "Barre de pause : bouton moins rond que le cadre")
		b.free()
	print("ANGLES ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
