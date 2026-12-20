extends SceneTree
## Compare, pour chaque joueur de notre effectif, la lettre de niveau de l'Effectif (Notation : lettre_niveau + indice avec
## reference_effectif) à celle du moteur (caps-joueurs.cjs). Le modèle réel et les lettres du moteur viennent de CD_CAPS_REFERENCE.
const Notation = preload("res://ui/notation_staff.gd")

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var parser := JSON.new()
	var texte := FileAccess.get_file_as_string(OS.get_environment("CD_CAPS_REFERENCE"))
	if parser.parse(texte) != OK or not parser.data is Dictionary:
		printerr("ECART : fichier de référence illisible")
		quit(1)
		return
	var model: Dictionary = parser.data.model
	var attendu: Dictionary = parser.data.attendu
	var lettres: Dictionary = attendu.lettres
	var ecarts := 0
	var ref := Notation.reference_effectif(model)
	print("CAPS REFERENCE : référence écran %.6f, moteur %.6f ; jugement écran %.4f, moteur %.4f" % [ref, float(attendu.ref), Notation.jugement(model), float(attendu.jugement)])
	if absf(ref - float(attendu.ref)) > 0.000001:
		ecarts += 1
		print("ECART référence de l'effectif")
	if absf(Notation.jugement(model) - float(attendu.jugement)) > 0.000001:
		ecarts += 1
		print("ECART jugement du staff")
	var ids_ecran: Array = []
	for p: Variant in model.get("squad", []):
		if not p is Dictionary: continue
		var id := str(p.get("id", ""))
		ids_ecran.append(id)
		var ecran := int(Notation.resume(model, p, true).niveau)
		if not lettres.has(id):
			ecarts += 1
			print("ECART %s %s : l'écran dit %s, le moteur ne juge pas ce joueur" % [id, p.get("name", ""), Notation.texte_lettre(ecran)])
		elif ecran != int(lettres[id]):
			ecarts += 1
			var est := Notation.estimation(model, p, true)
			var nc: Variant = p.get("niveauCalcule")
			print("ECART %s %s : écran %s, moteur %s (niveau écran %s / %s, moteur %s / %s)" % [id, p.get("name", ""), Notation.texte_lettre(ecran), Notation.texte_lettre(int(lettres[id])), str(nc.get("niveau")) if nc is Dictionary else "—", str(est.niveau), str(attendu.valeurs[id][0]), str(attendu.valeurs[id][1])])
	for id: String in lettres:
		if id not in ids_ecran:
			ecarts += 1
			print("ECART %s : jugé par le moteur, absent de l'effectif de l'écran" % id)
	print("CAPS REFERENCE : %d joueurs comparés, %d écart(s)" % [ids_ecran.size(), ecarts])
	quit(0 if ecarts == 0 else 1)
