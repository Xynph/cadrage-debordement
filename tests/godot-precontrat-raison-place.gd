extends SceneTree
# Pré-contrat fermé : la raison du refus ne recouvre jamais la légende « Pré-contrat », même avec des derniers matchs,
# à 1280×720, 1366×768, 1920×1080 et 2560×1440 ; texte jamais sous 11 px réels.
var failures: Array[String] = []

class FauxApp extends Control:
	var model := {"meta": {"calendarToday": "2027-03-01"}}

func check(ok: bool, message: String) -> void:
	if not ok: failures.append(message); printerr("FAIL: ", message)

func _initialize() -> void: call_deferred("run")

func _etiquettes(n: Node, sortie: Array) -> void:
	if n is Label: sortie.append(n)
	for e in n.get_children(): _etiquettes(e, sortie)

func run() -> void:
	var Marche = load("res://ui/immersive08/marche_entre_clubs.gd")
	var C = load("res://ui/immersive08/components.gd")
	var raisons := [
		"Ton effectif de la saison prochaine est déjà complet (42/42 avec les arrivées prévues).",
		"Tu as déjà signé 3 pré-contrats : le maximum autorisé pour la saison prochaine est atteint.",
		"Refusé : il ne reste que 5 000 € sur l'enveloppe de 70 000 € de la saison prochaine, le pré-contrat de ce joueur dépasse l'enveloppe et le salaire annuel au-dessus de 100 000 € exige une rallonge."]
	for taille: Array in [[1280, 720], [1366, 768], [1920, 1080], [2560, 1440]]:
		C.configure(float(taille[1]), float(taille[0]))
		for avec_forme in [false, true]:
			for raison: String in raisons:
				var app := FauxApp.new()
				var carte := Control.new()
				root.add_child(app); app.add_child(carte)
				var joueur := {"id": "p1", "pos": "Pilier", "reason": raison}
				if avec_forme: joueur["forme"] = [[70, 3, 5, 20, 10], [65, 2, 6, 15, 15]]
				var pre := {"available": false, "reason": raison, "opens": "2027-02-01"}
				Marche._infos(app, carte, Rect2(28, 0, 2144, 128), joueur, pre, false)
				var etiquettes: Array = []
				_etiquettes(carte, etiquettes)
				var legende: Label = null
				var texte: Label = null
				for e: Label in etiquettes:
					if e.name == "PreContractRaison": texte = e
					elif e.text == "PRÉ-CONTRAT": legende = e
				var cas := "%dx%d forme=%s « %s »" % [taille[0], taille[1], avec_forme, raison.left(30)]
				check(texte != null and legende != null, "étiquettes présentes · " + cas)
				if texte != null and legende != null:
					check(legende.position.y + legende.size.y <= texte.position.y + 1.0, "raison sous la légende · %s (légende bas %.1f, raison haut %.1f)" % [cas, legende.position.y + legende.size.y, texte.position.y])
					check(texte.position.y >= 0.0 and texte.position.y + texte.size.y <= C.px(128.0) + 1.0, "raison dans la rangée · " + cas)
					var lignes: int = int(texte.get_meta("fit_title_lines", 1))
					var police: Font = texte.get_theme_font("font")
					var pt: int = int(texte.get_meta("fit_title_size", 24))
					check(lignes <= 3 and police.get_height(pt) * lignes <= texte.size.y + .5, "raison tient en entier · %s (%d lignes, %d px)" % [cas, lignes, pt])
					check(pt >= 11, "raison au moins 11 px · %s (%d px)" % [cas, pt])
				app.queue_free()
	print("precontrat-raison-place.gd : %d échec(s)" % failures.size())
	quit(1 if failures.size() > 0 else 0)
