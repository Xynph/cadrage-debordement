extends SceneTree
## Banc des remplaçants sur l'écran 2D du match (match_between.gd), sans moteur : une projection du direct avec huit
## remplaçants dans tous les états (prêt, blessé, choc, déjà sorti, déjà joué, plus aucun changement) en 1920×1080 et
## 2560×1440. Vérifie par ligne : pastille de disponibilité (icône + un mot), jauge de fraîcheur (+ minutes si > 0),
## ligne estompée pour un indisponible, marqueur « au poste / dépanne / hors poste » quand un titulaire est désigné comme
## sortant, aucun bouton Confirmer, clic sur une ligne inchangé (fiche du joueur), marqueur sur la carte de changement.
## Captures (affichage graphique) : CD_BANC2D_OUTPUT=<dossier>.
const Between = preload("res://ui/contextual/match_between.gd")
const P = preload("res://ui/contextual/match_banc_pastilles.gd")
var checks := 0
var failures: Array[String] = []
var signaux: Array = []
var sortie := OS.get_environment("CD_BANC2D_OUTPUT")

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func fausse_app() -> Node:
	var script := GDScript.new()
	script.source_code = "extends Control\nvar envois: Array = []\nvar model: Dictionary = {}\nfunc _command(command: String, payload: Dictionary = {}, _route: String = \"\") -> bool:\n\tenvois.append([command, payload])\n\treturn true\n"
	script.reload()
	var app := Control.new()
	app.set_script(script)
	return app

func fausse_vue(app: Node) -> Control:
	var script := GDScript.new()
	script.source_code = "extends Control\nvar app: Node\n"
	script.reload()
	var vue := Control.new()
	vue.set_script(script)
	vue.set("app", app)
	vue.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return vue

const POSTES := ["Pilier gauche", "Talonneur", "Pilier droit", "Deuxième ligne", "Deuxième ligne", "Troisième ligne", "Troisième ligne", "Numéro 8",
	"Demi de mêlée", "Demi d’ouverture", "Ailier", "Centre", "Centre", "Ailier", "Arrière"]

func donnees() -> Array:
	var equipes := [{"id": 102, "name": "Alder Fen XV", "abbr": "AFN", "color": "#b8343c"}, {"id": 7, "name": "Trentwood Archers", "abbr": "TWA", "color": "#2a5bd7"}]
	var lineup: Array = []
	var notes := {}
	var feuille := {"joueurs": {}}
	for n in 15:
		var id := "p%d" % (n + 1)
		lineup.append({"id": id, "name": "Darren DOWNES" if n == 12 else "Joueur Numéro%d" % (n + 1), "pos": POSTES[n], "condition": 38 if n == 6 else 70 + n, "injury": 0})
		notes[id] = {"note": 6.0 + n * 0.1, "faits": n}
		feuille.joueurs[id] = {"camp": 0, "plaquages": n % 7, "plaquagesManques": 1, "metres": n * 3, "essais": 1 if n == 11 else 0, "courses": 2, "passes": 3}
	var reserves: Array = []
	# Le 21 porte le nom le plus long du banc d'un vrai match (« Matthew BOOTHROYD ») : il doit se lire en entier.
	for n in 8: reserves.append({"id": "r%d" % (n + 16), "name": "Matthew BOOTHROYD" if n == 5 else "Remplaçant Banc%d" % (n + 16), "pos": POSTES[n % 15]})
	var live := {"teams": equipes, "events": [], "finished": false, "paused": false, "atBreak": true, "minute": 77, "lineup": lineup, "reserves": reserves, "remplacementsRestants": 8,
		"pilotage": {"conseilChangement": {"outId": "p7", "inId": "r20"}}}
	var tableau := [
		{"cle": "possession", "label": "Possession", "valeurs": [54, 46], "unite": "%"},
		{"cle": "occupation", "label": "Occupation", "valeurs": [58, 42], "unite": "%"},
		{"cle": "plaquages", "label": "Plaquages réussis", "valeurs": [55, 78]},
		{"cle": "plaquages_manques", "label": "Plaquages manqués", "valeurs": [5, 16]},
		{"cle": "melees", "label": "Mêlées gagnées", "valeurs": [4, 3], "sur": [5, 4]},
		{"cle": "touches", "label": "Touches gagnées", "valeurs": [7, 5], "sur": [8, 7]},
		{"cle": "penalites", "label": "Pénalités concédées", "valeurs": [4, 6]}]
	var minutes: Array = []
	for m in 40: minutes.append(int(sin(m * 0.4) * 60.0))
	var direct := {"camp": 0, "score": [10, 7], "borne": 0, "cartons": [{"id": "p13", "retour": 42}], "fil": [{"i": 3, "horloge": "38′", "kind": "try", "equipe": 0, "texte": "AFN · Essai de Joueur Numéro12."}], "tableau": tableau,
		"zone22": {"entrees": [5, 3], "points": [10, 7], "secondes": [150, 40]}, "domination": {"minutes": minutes, "miTemps": null},
		"reperes": [{"i": 3, "kind": "try", "equipe": 0, "horloge": "38′", "minute": 38, "x": 95, "nom": "Joueur Numéro12", "score": [10, 7]}, {"i": 2, "kind": "goal", "equipe": 1, "horloge": "12′", "minute": 12, "x": 20, "score": [0, 3]}, {"i": 1, "kind": "goal", "equipe": 1, "horloge": "13′", "minute": 13, "x": 20, "score": [0, 6]}], "notes": notes, "feuille": feuille, "possession": 0, "zone": {"x": 60},
		"niveaux": [{"id": "aucun", "label": "Aucun"}, {"id": "resume", "label": "Résumé"}, {"id": "cles", "label": "Clés"}, {"id": "etendus", "label": "Étendus"}, {"id": "dynamique", "label": "Dynamique"}, {"id": "integral", "label": "Intégral"}],
		"niveau": "dynamique", "echantillon": {"minutes": 40, "suffisant": true, "seuil": 10},
		"journee": {"minute": 40, "classement": [{"rang": 1, "abbr": "HCX", "points": 9, "clubId": 1}, {"rang": 2, "abbr": "AFN", "points": 8, "clubId": 102, "nous": true}],
			"matchs": [{"id": "m1", "minute": 40, "home": {"abbr": "BTB", "score": 10, "id": 3}, "away": {"abbr": "GCR", "score": 6, "id": 4}}]}}
	return [equipes, live, direct]


## Familiarité (0 à 4) aux quinze maillots : `n7` au maillot 7, 1 (dépanne) partout ailleurs.
func familiarites(n7: int) -> Array:
	var niveaux: Array = []
	for i in 15: niveaux.append(n7 if i == 6 else 1)
	return niveaux

## Banc de huit : 16 blessé, 17 déjà sorti, 18 choc, 19 a joué 12′, 20 prêt (au poste), 21 prêt (dépanne), 22 prêt (hors poste), 23 prêt.
func etats(live: Dictionary, restants: int, retours: int) -> void:
	live["remplacementsRestants"] = restants
	live["retoursTactiquesRestants"] = retours
	var reserves: Array = live.reserves
	var niveaux := [4, 4, 4, 3, 4, 2, 0, 4]
	for n in reserves.size():
		var r: Dictionary = reserves[n]
		r["dispo"] = "dispo"
		r["minutes"] = 0
		r["condition"] = 100
		r["injury"] = 0
		r["positionFamiliarityLevels"] = familiarites(niveaux[n])
	reserves[0]["dispo"] = "blesse"
	reserves[0]["injury"] = 3
	reserves[1]["dispo"] = "sorti"
	reserves[1]["minutes"] = 34
	reserves[1]["condition"] = 61
	reserves[2]["dispo"] = "hia"
	reserves[2]["minutes"] = 25
	reserves[3]["minutes"] = 12
	reserves[3]["condition"] = 83

func ligne(ecran: Control, n: int) -> Button:
	return ecran.banc.find_child("MatchBetweenBench%d" % n, true, false) as Button

func visage_alpha(ecran: Control, n: int) -> float:
	return (ligne(ecran, n).find_child("MatchBetweenFace", true, false) as Control).modulate.a

func textes(racine: Node) -> Array:
	var t: Array = []
	for n in racine.find_children("*", "Label", true, false): t.append((n as Label).text)
	return t

func capturer(nom: String) -> void:
	for i in 12: await process_frame
	if DisplayServer.get_name() != "headless" and not sortie.is_empty():
		DirAccess.make_dir_recursive_absolute(sortie)
		check(root.get_texture().get_image().save_png(sortie.path_join(nom + ".png")) == OK, "capture " + nom)


func hauteurs(ecran: Control, cadre: String, etiquette: String) -> void:
	var defile_banc: Control = ecran._defile_banc
	# Hauteur des huit lignes (relevé du vérificateur à 2560 × 1440 : 25 px pour un visage de 32, 8e ligne rognée) : chaque
	# ligne est au moins aussi haute que son visage et que sa pastille, et la zone du banc n'a pas besoin de plus de
	# place que la fenêtre de défilement qui la porte (rien ne défile, rien n'est rogné).
	var haut_min := 9999.0
	for n in range(16, 24):
		var l_h := ligne(ecran, n)
		var visage_n := l_h.find_child("MatchBetweenFace", true, false) as Control
		var pilule_n := (l_h.find_child("BancDispo", true, false) if l_h.find_child("BancDispo", true, false) != null else l_h.find_child("BancAuPoste", true, false)) as Control
		haut_min = minf(haut_min, l_h.size.y)
		check(l_h.size.y >= visage_n.get_combined_minimum_size().y - 0.5, cadre + etiquette + " : la ligne %d (%.0f px) est au moins aussi haute que son visage (%.0f)" % [n, l_h.size.y, visage_n.get_combined_minimum_size().y])
		check(pilule_n != null and l_h.size.y >= pilule_n.get_combined_minimum_size().y - 0.5, cadre + etiquette + " : la ligne %d (%.0f px) contient sa pastille (%.0f)" % [n, l_h.size.y, pilule_n.get_combined_minimum_size().y if pilule_n != null else -1.0])
		# La cause du relevé : la hauteur MINIMALE de la ligne (22 px) était sous son contenu (visage 32, pastille 26), donc la zone du
		# banc annonçait 209 px à la colonne pour 300 de contenu et les lignes se serraient dès que la place manquait.
		check(l_h.get_combined_minimum_size().y >= maxf(visage_n.get_combined_minimum_size().y, pilule_n.get_combined_minimum_size().y if pilule_n != null else 0.0) - 0.5, cadre + etiquette + " : la hauteur minimale de la ligne %d (%.0f) couvre son visage (%.0f) et sa pastille (%.0f)" % [n, l_h.get_combined_minimum_size().y, visage_n.get_combined_minimum_size().y, pilule_n.get_combined_minimum_size().y if pilule_n != null else -1.0])
		var bas_ligne := l_h.get_global_rect().end.y
		check(bas_ligne <= defile_banc.get_global_rect().end.y + 1.0, cadre + etiquette + " : la ligne %d entière dans la carte (bas %.0f, bas de la carte %.0f)" % [n, bas_ligne, defile_banc.get_global_rect().end.y])
	check(ecran.zone_banc.get_combined_minimum_size().y <= defile_banc.size.y + 1.0, cadre + etiquette + " : la zone du banc (%.0f) tient dans sa fenêtre (%.0f)" % [ecran.zone_banc.get_combined_minimum_size().y, defile_banc.size.y])
	print("BANC_2D_MESURE ", cadre, etiquette, " lignes=", haut_min, " fenetre=", defile_banc.size.y, " zone_min=", ecran.zone_banc.get_combined_minimum_size().y, " densite=", ecran._densite)

func run() -> void:
	for taille: Vector2i in [Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		root.size = taille
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
		var cadre := "%dx%d" % [taille.x, taille.y]
		var app := fausse_app()
		app.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		root.add_child(app)
		var vue := fausse_vue(app)
		app.add_child(vue)
		var ecran: Control = Between.new()
		ecran.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vue.add_child(ecran)
		for i in 4: await process_frame
		signaux.clear()
		ecran.fiche_vers = func(id: String): signaux.append(["fiche", id])
		var d := donnees()
		etats(d[1], 5, 0)
		ecran.update_frame({}, d[1], d[2], func(_c): pass)
		for i in 8: await process_frame

		# --- Un titulaire est désigné comme sortant (le 7, 38 %) ---
		check(ecran.changement_poste == 6, cadre + " : le 7 est désigné comme sortant (%d)" % ecran.changement_poste)
		check(ecran.precision_banc.text.contains("5 changements"), cadre + " : l'en-tête compte les changements (%s)" % ecran.precision_banc.text)
		var attendu := {16: ["blesse", "Blessé", false], 17: ["sorti", "Déjà sorti", false], 18: ["hia", "Choc", false], 19: ["dispo", "Prêt", true], 20: ["dispo", "Prêt", true], 21: ["dispo", "Prêt", true], 22: ["dispo", "Prêt", true], 23: ["dispo", "Prêt", true]}
		for n: int in attendu:
			var l := ligne(ecran, n)
			check(l != null, cadre + " : ligne du banc %d" % n)
			if l == null: continue
			# Un seul pictogramme par ligne : un disponible dont le poste du sortant est connu montre le marqueur de poste
			# à la place de « Prêt » ; un indisponible garde sa pastille d'état (Blessé, Choc, Déjà sorti).
			var pastille := l.find_child("BancDispo", true, false)
			var marque_l := l.find_child("BancAuPoste", true, false)
			var pictos := (1 if pastille != null else 0) + (1 if marque_l != null else 0)
			check(pictos == 1, cadre + " : un seul pictogramme sur le %d (%d)" % [n, pictos])
			var pilule: Control = pastille if pastille != null else marque_l
			if attendu[n][0] == "dispo":
				check(pastille == null and marque_l != null, cadre + " : le marqueur de poste remplace « Prêt » sur le %d" % n)
			else:
				check(pastille != null and str(pastille.get_meta("etat", "")) == attendu[n][0] and str(pastille.get_meta("mot", "")) == attendu[n][1] and attendu[n][1] in textes(pastille), cadre + " : pastille « %s » sur le %d (%s)" % [attendu[n][1], n, str(textes(pastille)) if pastille != null else "absente"])
			check(pilule != null and pilule.find_children("*", "Control", true, false).any(func(c: Control) -> bool: return "genre" in c), cadre + " : icône sur la pilule du %d (la couleur n'est pas seule)" % n)
			if pilule != null:
				for mot: Label in pilule.find_children("*", "Label", true, false):
					check(mot.get_theme_font_size("font_size") >= 13, cadre + " : mot « %s » du %d : 13 px au moins (%d)" % [mot.text, n, mot.get_theme_font_size("font_size")])
					check(mot.get_theme_color("font_color").get_luminance() > 0.6, cadre + " : mot « %s » du %d : texte clair sur la pastille" % [mot.text, n])
			check(l.find_child("BancFraicheurJauge", true, false) != null, cadre + " : jauge de fraîcheur sur le %d" % n)
			check((visage_alpha(ecran, n) < 0.6) == not bool(attendu[n][2]), cadre + " : le %d est %s (alpha %.2f)" % [n, "net" if attendu[n][2] else "estompé", visage_alpha(ecran, n)])
			# Clic inchangé : la fiche du joueur, indisponible compris.
			var avant := signaux.size()
			l.pressed.emit()
			check(signaux.size() == avant + 1 and signaux[-1] == ["fiche", l.get_meta("player_id")], cadre + " : clic sur le %d = fiche, comme avant" % n)
		check("34′" in textes(ligne(ecran, 17)) and "12′" in textes(ligne(ecran, 19)) and not textes(ligne(ecran, 20)).any(func(t: Variant) -> bool: return str(t).ends_with("′")), cadre + " : minutes jouées seulement pour qui a joué")
		var jauge: Control = ligne(ecran, 17).find_child("BancFraicheurJauge", true, false)
		check(jauge != null and int(jauge.get_meta("condition", -1)) == 61, cadre + " : jauge du déjà sorti à 61 %")
		# Marqueur au poste du sortant (n° 7) : seulement sur les disponibles, selon la familiarité.
		var classes := {19: "naturel", 20: "naturel", 21: "depanne", 22: "hors", 23: "naturel"}
		for n: int in classes:
			var marque := ligne(ecran, n).find_child("BancAuPoste", true, false)
			check(marque != null and str(marque.get_meta("classe", "")) == classes[n], cadre + " : le %d est « %s » au 7 (%s)" % [n, classes[n], str(marque.get_meta("classe", "")) if marque != null else "absent"])
		for n in [16, 17, 18]: check(ligne(ecran, n).find_child("BancAuPoste", true, false) == null, cadre + " : pas de marqueur au poste sur l'indisponible %d" % n)
		var confirmer: Array = ecran.zone_banc.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return "confirm" in b.text.to_lower() or "confirm" in b.name.to_lower())
		check(confirmer.is_empty(), cadre + " : aucun bouton Confirmer sur le banc (%d)" % confirmer.size())
		# Les nouvelles cellules (pastilles, jauge, minutes) ne font pas monter la ligne : sa hauteur reste celle du visage.
		for n in range(16, 24):
			var rg := ligne(ecran, n).get_child(0) as Control
			var visage_h := (ligne(ecran, n).find_child("MatchBetweenFace", true, false) as Control).get_combined_minimum_size().y
			check(rg.get_combined_minimum_size().y <= visage_h + 0.5, cadre + " : la ligne %d ne dépasse pas la hauteur du visage (%.0f pour %.0f)" % [n, rg.get_combined_minimum_size().y, visage_h])
		var lien21 := ligne(ecran, 21).find_child("MatchBetweenPlayerName_*", true, false) as Button
		check(lien21 != null and lien21.text == "Matthew BOOTHROYD", cadre + " : le nom le plus long du banc se lit en entier avec les pastilles (%s)" % (lien21.text if lien21 != null else "absent"))
		# Les huit lignes tiennent dans la carte du banc, la dernière comprise (minutes affichées partout où il y en a).
		var defile_banc: Control = ecran._defile_banc
		var dernier := ligne(ecran, 23).get_global_rect()
		check(dernier.end.y <= defile_banc.get_global_rect().end.y + 1.0 and dernier.end.y <= root.size.y, cadre + " : la 8e ligne du banc n'est pas coupée (bas de ligne %.0f, bas du banc %.0f)" % [dernier.end.y, defile_banc.get_global_rect().end.y])
		for n in range(16, 24):
			var r := ligne(ecran, n).get_global_rect()
			check(r.size.y >= 20.0 and r.position.y >= defile_banc.get_global_rect().position.y - 1.0, cadre + " : la ligne %d garde sa hauteur (%.0f)" % [n, r.size.y])
			for lien: Node in ligne(ecran, n).find_children("MatchBetweenPlayerName_*", "Button", true, false):
				var cadre_nom := (lien as Control).get_parent().get_parent() as Control
				check((lien as Control).get_combined_minimum_size().x <= cadre_nom.size.x + 1.0, cadre + " : nom du %d entier (%.0f pour %.0f)" % [n, (lien as Control).get_combined_minimum_size().x, cadre_nom.size.x])
		hauteurs(ecran, cadre, "")
		# Colonne à l'étroit (bonus, Gabi, duel : un quart de hauteur en moins) : les lignes gardent leur hauteur, les événements cèdent.
		ecran.offset_bottom = -floorf(taille.y * 0.25)
		for i in 8: await process_frame
		hauteurs(ecran, cadre, " à l'étroit")
		ecran.offset_bottom = 0
		for i in 8: await process_frame
		# Mots de la pastille, de la jauge et des minutes : 13 px équivalents 1080p, donc 13 px × l'échelle de l'écran
		# (17,3 px réels à 2560 × 1440 ; relevé du vérificateur : 16 px réels = 12 px équivalents).
		var plancher := maxi(13, ceili(13.0 * taille.x / 1920.0 - 0.01)) if taille.x >= 1920 else 13
		for n in range(16, 24):
			for mot_n: Label in ligne(ecran, n).find_children("*", "Label", true, false):
				if mot_n.text in ["Prêt", "Blessé", "Choc", "Déjà sorti", "Au poste", "Dépanne", "Hors poste"] or mot_n.text.ends_with("′"):
					check(mot_n.get_theme_font_size("font_size") >= plancher, cadre + " : mot « %s » du %d : %d px réels pour %d attendus (13 px équivalents 1080p)" % [mot_n.text, n, mot_n.get_theme_font_size("font_size"), plancher])
		await capturer("match2d-" + cadre.get_slice("x", 0))

		# --- Retour tactique possible : le déjà sorti redevient net ; plus aucun changement : tout est estompé ---
		etats(d[1], 5, 2)
		ecran.update_frame({}, d[1], d[2], func(_c): pass)
		for i in 6: await process_frame
		check(visage_alpha(ecran, 17) > 0.9, cadre + " : déjà sorti avec retour tactique : net")
		check(visage_alpha(ecran, 16) < 0.6, cadre + " : blessé : toujours estompé")
		etats(d[1], 0, 0)
		ecran.update_frame({}, d[1], d[2], func(_c): pass)
		for i in 6: await process_frame
		var tous := true
		for n in range(16, 24): tous = tous and visage_alpha(ecran, n) < 0.6
		check(tous, cadre + " : plus aucun changement : les huit lignes estompées")
		check(ligne(ecran, 20).find_child("BancAuPoste", true, false) == null, cadre + " : plus aucun changement : plus de marqueur au poste")

		# --- Carte de changement : « hors poste » signalé sur l'entrant ---
		etats(d[1], 4, 0)
		var lineup: Array = d[1].lineup
		ecran._montrer_changement(d[1].duplicate(true), d[2], lineup)
		var montre: Array = lineup.duplicate()
		montre[6] = d[1].reserves[6]
		var avec: Dictionary = d[1].duplicate(true)
		avec.pilotage = {"arrets": {"appliques": [{"n": 1, "type": "remplacement", "ok": true, "slot": 6, "inId": d[1].reserves[6].id, "outId": "p7", "minute": 40}]}}
		ecran._montrer_changement(avec, d[2], montre)
		for i in 4: await process_frame
		var carte := ecran.find_child("MatchChangementCarte", true, false)
		var entrant := carte.find_child("Entrant", true, false) if carte != null else null
		var marque_carte := entrant.find_child("BancAuPoste", true, false) if entrant != null else null
		check(marque_carte != null and str(marque_carte.get_meta("classe", "")) == "hors", cadre + " : la carte du changement signale « hors poste » (%s)" % ("carte absente" if carte == null else str(marque_carte)))
		check(carte != null and carte.find_child("Sortant", true, false) != null and carte.find_child("Sortant", true, false).find_child("BancAuPoste", true, false) == null, cadre + " : le sortant n'a pas de marqueur")
		await capturer("match2d-carte-changement-" + cadre)
		app.queue_free()
		for i in 3: await process_frame
	print("BANC_2D_CHECKS %d failures=%d" % [checks, failures.size()])
	for f in failures: print("ECHEC: ", f)
	quit(0 if failures.is_empty() else 1)
