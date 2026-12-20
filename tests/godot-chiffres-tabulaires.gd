extends SceneTree
## Chiffres de largeur fixe (Barlow Condensed « tnum ») : « 111 » et « 888 » mesurent pareil dans toutes les polices à
## chiffres du jeu, et une vraie cellule (Label) garde sa largeur quand le nombre change. Ligne CHIFFRES_TAB {checks, failures}.
const Charte = preload("res://ui/charte.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const C = preload("res://ui/immersive08/components.gd")
var checks := 0
var failures: Array[String] = []
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var polices := {"TITRE": Charte.TITRE, "TITRE_GRAS": Charte.TITRE_GRAS, "TITRE_EXTRA": Charte.TITRE_EXTRA,
		"DISPLAY": C.DISPLAY, "MEDIUM": C.MEDIUM, "BOLD": C.BOLD, "EXTRA_BOLD": C.EXTRA_BOLD}
	for nom: String in polices:
		var f: Font = polices[nom]
		for taille in [12, 20, 36, 72]:
			var a := f.get_string_size("111", HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
			var b := f.get_string_size("888", HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
			var largeurs: Array[float] = []
			for chiffre in "0123456789": largeurs.append(f.get_string_size(chiffre, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x)
			check(absf(a - b) < 0.01, "%s %d px : 111 (%.2f) et 888 (%.2f) de même largeur" % [nom, taille, a, b])
			check(largeurs.min() == largeurs.max(), "%s %d px : les dix chiffres ont la même chasse" % [nom, taille])
	# Contre-épreuve : la police d'origine, elle, bouge.
	var brute: Font = load("res://fonts/BarlowCondensed-SemiBold.ttf")
	check(absf(brute.get_string_size("111", HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x - brute.get_string_size("888", HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x) > 1.0, "contre-épreuve : la police brute a des chiffres proportionnels")
	# Vraie cellule du jeu (même fabrique que les tableaux) : largeur du texte stable de 111 à 888.
	var l1 := C.label("111", 20, Color.WHITE, true, 600)
	var l2 := C.label("888", 20, Color.WHITE, true, 600)
	root.add_child(l1); root.add_child(l2)
	await process_frame
	check(absf(l1.get_minimum_size().x - l2.get_minimum_size().x) < 0.01, "cellule C.label : largeur 111 = 888")
	for poids in [500, 700, 800]:
		var m1 := C.label("1:11", 20, Color.WHITE, true, poids); var m2 := C.label("8:88", 20, Color.WHITE, true, poids)
		root.add_child(m1); root.add_child(m2)
		await process_frame
		check(absf(m1.get_minimum_size().x - m2.get_minimum_size().x) < 0.01, "cellule graisse %d : minute 1:11 = 8:88" % poids)
	# Cellule de tableau en texte courant (DM Sans) : un nombre seul passe en chiffres fixes, un mot reste en DM Sans.
	for texte in ["19", "2029", "100 %", "16 700 €", "1:23", "-4,5"]: check(C.est_nombre(texte), "« %s » est un nombre" % texte)
	for texte in ["", "Titulaire", "2029 Hors groupe", "12e", "—", "+"]: check(not C.est_nombre(texte), "« %s » n'est pas un nombre" % texte)
	var c1 := D.text(root, 0, 40, "111", 19, Color.WHITE, 500, 0, HORIZONTAL_ALIGNMENT_LEFT, true)
	var c2 := D.text(root, 0, 80, "888", 19, Color.WHITE, 500, 0, HORIZONTAL_ALIGNMENT_LEFT, true)
	check(absf(c1.size.x - c2.size.x) < 0.01 and c1.size.x > 0.0, "D.text en corps : cellule 111 = 888 (%.1f / %.1f)" % [c1.size.x, c2.size.x])
	var mot := D.text(root, 0, 120, "Titulaire", 19, Color.WHITE, 500, 0, HORIZONTAL_ALIGNMENT_LEFT, true)
	check(mot.get_theme_font("font") == C.BODY, "Un mot reste en DM Sans")
	print("CHIFFRES_TAB ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
