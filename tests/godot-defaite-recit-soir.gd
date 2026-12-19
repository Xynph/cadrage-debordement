extends SceneTree
## Après-match, variante B « la carte du soir » (ui/contextual/apres_match_recit.gd) : projection de fin de match construite comme
## celle du moteur (même gabarit que godot-apres-match.gd, clubs aux noms du jeu), et le récit écrit par le moteur le soir du match
## (clubLife.clubMail, mail `defaite_recit`). États : vide (victoire : pas de carte), normal (défaite lourde, le capitaine parle),
## plein (défaite d'un rien, un jeune parle, match chargé). Vérifie : carte posée dans la colonne de droite, rien de coupé ni hors de
## l'écran à 1920×1080, 2560×1440 et 1280×720, pas de bulle, un clic ouvre Club › Histoire. CD_RECIT_CAPTURES=<dossier> : captures.
const ApresMatch = preload("res://ui/contextual/apres_match.gd")
const Charte = preload("res://ui/charte.gd")
var checks := 0
var failures: Array[String] = []

class FauxDirecteur extends Node:
	var cibles: Array = []
	func consulter(cible: Dictionary) -> bool:
		cibles.append(cible)
		return true
	func command(_nom: String, _charge: Dictionary = {}) -> void: pass
	func _refresh_controls() -> void: pass

class FauxNavigation extends Node:
	func entity_available(_cible: Dictionary) -> bool: return true

class FauxApp extends Control:
	var model: Dictionary = {}
	var navigation_controller: Node
	var management_ui: Dictionary = {}

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

const NOMS := ["Aurillac Cantal", "Béziers Cévennes", "Castres Lauragais", "Dax Landes", "Épernay Champagne", "Foix Ariège", "Grenoble Isère", "Hendaye Bidassoa", "Issoire Livradois", "Jurançon Béarn", "Lourdes Bigorre", "Montauban Quercy"]

## Statistiques montrées par le moteur (direct.statsRows : moteur + feuille du match). Nous (domicile) : plaquages
## manqués 30 contre 11 et mêlées 4/5 contre 2/2 sont nos statistiques faibles ; pénalités à égalité.
const STATS_LIGNES := [{"label": "Possession", "home": "52%", "away": "48%"}, {"label": "Territoire", "home": "55%", "away": "45%"},
	{"label": "Mêlées conservées", "home": "4 / 5", "away": "2 / 2"}, {"label": "Touches conservées", "home": "5 / 6", "away": "6 / 8"},
	{"label": "Pénalités concédées", "home": 10, "away": 10}, {"label": "Plaquages manqués", "home": "30", "away": "11"},
	{"label": "Mètres gagnés", "home": "449", "away": "196"}, {"label": "Passes", "home": "120", "away": "98"}]

## `nb_marques` : marques du fil du score (2 par défaut ; 16 pour un match chargé).
func modele(issue: String, raisons: bool, nb_marques: int = 2) -> Dictionary:
	var lignes: Array = []
	var classement: Array = []
	for k in 12:
		var id := 100 + k
		lignes.append({"id": id, "name": NOMS[k], "abbr": NOMS[k].substr(0, 3).to_upper(), "color": "#%02x4a6b" % (40 + k * 12), "rank": k + 1, "played": 9})
		classement.append({"rang": k + 1, "clubId": id, "abbr": NOMS[k].substr(0, 3).to_upper(), "nom": NOMS[k], "joues": 9, "points": 30 if k == 3 else 34 - k * 2, "diff": 60 - k * 11,
			"gagnes": 7 - floori(k / 2.0), "nuls": k % 2, "perdus": 2 + floori(k / 2.0), "forme": ["V", "D", "N", "V", "V"] if k != 5 else ["W", "D", "L"], "bonusOff": 1 if k == 0 else 0, "bonusDef": 1 if k == 2 else 0,
			"rangOfficiel": k + 2 if k == 2 else k + 1, "delta": 1 if k == 2 else 0, "nous": k == 2})
	var matchs: Array = []
	for m in 5:
		matchs.append({"id": "f%d" % m, "home": {"id": 100 + (m * 2 + 3) % 12, "abbr": "XX", "nom": "", "score": 20 + m, "essais": 2}, "away": {"id": 100 + (m * 2 + 4) % 12, "abbr": "YY", "nom": "", "score": 13, "essais": 1}, "minute": 80, "fini": true})
	var pourquoi := {"issue": issue, "raisons": []}
	if raisons:
		pourquoi.raisons = [
			{"rang": 1, "levier": "condition", "levierLabel": "Condition", "sens": "positif", "texte": "Notre XV a fini à 71 % d’énergie contre 52 % en face.", "action": "Voir la condition", "route": "Effectif"},
			{"rang": 2, "levier": "tactique", "levierLabel": "Tactique", "sens": "positif", "texte": "Deux essais sur trois attaques au large.", "action": "Ajuster la tactique", "route": "Composition"},
			{"rang": 3, "levier": "discipline", "levierLabel": "Discipline", "sens": "negatif", "texte": "Onze pénalités concédées, dont six dans nos 22 mètres.", "action": "Travailler la discipline", "route": "Composition"}]
	var score := [24, 21] if issue == "victoire" else [17, 24]
	var marques: Array = [{"horloge": "12′", "minute": 12, "kind": "goal", "nature": "penalite", "equipe": 0, "joueur": "p9", "nom": "T. Harlow", "buteur": null, "score": [3, 0], "texte": "Pénalité réussie."},
		{"horloge": "19′", "minute": 19, "kind": "try", "nature": "essai-transforme", "equipe": 1, "joueur": "x4", "nom": "J. Pell", "buteur": {"joueur": "x10", "nom": "R. Howell"}, "score": [3, 7], "texte": "Essai."}]
	for k in range(2, nb_marques):
		var notre := k % 2 == 0
		marques.append({"horloge": "%d′" % (20 + k * 3), "minute": 20 + k * 3, "kind": "try", "nature": "essai-transforme", "equipe": 0 if notre else 1, "joueur": "p9" if notre else "x4",
			"nom": "Thomas Harlow-Bellamy" if notre else "Jonathan Pell-Whitcombe", "buteur": {"joueur": "p10" if notre else "x10", "nom": "Benjamin Amos" if notre else "Raymond Howell"},
			"score": [3 + 7 * k, 7 + 3 * k], "texte": "Essai."})
	var direct := {"camp": 0, "score": score, "pourquoi": pourquoi,
		"hommeDuMatch": {"joueur": "p9", "camp": 0, "nom": "T. Harlow", "note": 8.1, "essais": 1, "plaquages": 9, "metres": 64},
		"marques": marques,
		"adversaire": [{"joueur": "x4", "nom": "J. Pell", "poste": "Ailier", "note": 7.0, "essais": 1, "plaquages": 4, "metres": 58}],
		"notes": {"p9": {"cote": 0, "note": 8.1}, "p10": {"cote": 0, "note": 6.4}, "p1": {"cote": 0, "note": 7.2}, "p2": {"cote": 0, "note": 5.5},
			"p3": {"cote": 0, "note": 6.9}, "p4": {"cote": 0, "note": 5.9}, "p5": {"cote": 0, "note": 7.0}, "x4": {"cote": 1, "note": 7.0}},
		"statsRows": STATS_LIGNES,
		"journee": {"minute": 80, "matchs": matchs, "classement": classement}}
	# Banc de finisseurs : huit remplaçants entrés (sept par vagues, un sur blessure) et quatre tranches de durées inégales.
	var effectif: Array = [{"id": "p9", "name": "T. Harlow", "pos": "Demi d’ouverture"}, {"id": "p10", "name": "B. Amos", "pos": "Pilier"},
		{"id": "p1", "name": "Finn OLLER", "pos": "Talonneur"}, {"id": "p2", "name": "Ross GANNON", "pos": "Pilier"}, {"id": "p3", "name": "Ian NORTH", "pos": "Centre"},
		{"id": "p4", "name": "Leo SUTTON", "pos": "Ailier"}, {"id": "p5", "name": "Max ABBOT", "pos": "Arrière"}]
	var banc: Array = []
	var numeros := {}
	var entres: Array = []
	var vagues_banc := [[50, 0, "Mêlée"], [50, 0, "Mêlée"], [50, 0, "Mêlée"], [59, 1, "Puissance"], [59, 1, "Puissance"], [66, 2, "Vitesse"], [66, 2, "Vitesse"], [72, null, ""]]
	for k in 8:
		var id := "f%d" % (16 + k)
		var joueur := {"id": id, "name": "Alexander FINISSEUR-%d" % (16 + k), "pos": "Pilier", "condition": 55 + k * 5}
		effectif.append(joueur)
		banc.append(joueur.merged({"minutes": 80 - int(vagues_banc[k][0]), "dispo": "dispo"}))
		numeros[id] = 16 + k
		entres.append({"id": id, "minute": vagues_banc[k][0], "vague": vagues_banc[k][1], "nom": vagues_banc[k][2]})
		direct.notes[id] = {"cote": 0, "note": 5.8 + k * 0.25, "metres": 10 + k, "plaquages": 3 + k}
	var tranches: Array = [
		{"de": 0, "a": 50, "vague": null, "nom": "", "score": [10, 19], "essais": 2, "melees": [4, 7], "penalites": 6, "occupation": 44},
		{"de": 50, "a": 59, "vague": 0, "nom": "Mêlée", "score": [7, 0], "essais": 1, "melees": [3, 3], "penalites": 0, "occupation": 68},
		{"de": 59, "a": 66, "vague": 1, "nom": "Puissance", "score": [0, 0], "essais": 0, "melees": [1, 2], "penalites": 1, "occupation": 50},
		{"de": 66, "a": 80, "vague": 2, "nom": "Vitesse", "score": [13, 0], "essais": 2, "melees": [2, 2], "penalites": 1, "occupation": 61}]
	return {"club": {"id": 102, "name": NOMS[2], "color": "#6b2a2a"},
		"squad": effectif,
		"next": {"id": "fx", "competitionId": "elite", "label": "Championnat · Journée 9", "date": "2026-11-21", "home": lignes[2], "away": lignes[0]},
		"leagues": [{"id": "elite", "name": "Championnat", "rows": lignes, "zoneShortNote": "Pas de relégation automatique",
			"zones": [{"from": 1, "to": 4, "kind": "playoff", "label": "Phases finales", "symbol": "●"}, {"from": 12, "to": 12, "kind": "relegation", "label": "Relégation", "symbol": "▼"}]}],
		"live": {"finished": true, "paused": false, "score": score, "tries": [2, 3], "teams": [lignes[2], lignes[0]],
			"minute": 80, "lineup": banc, "reserves": [], "numeros": numeros, "finisseurs": {"bilan": tranches, "entres": entres},
			"events": [{"min": 12, "text": "Pénalité réussie."}, {"min": 19, "text": "Essai."}], "statsRows": [{"label": "Possession", "home": "52 %", "away": "48 %"}], "direct": direct}}


func _recit(etat: String, m: Dictionary) -> Dictionary:
	if etat == "vide": return m
	var lourde := etat == "normal"
	var club: Dictionary = m.live.teams[1]
	var mail := {"id": "mail-9", "type": "defaite_recit", "date": "2026-11-21", "status": "info", "joueur": "p9" if lourde else "p4",
		"expediteur": "Thomas Harlow, capitaine" if lourde else "Leo Sutton", "ecran": "histoire", "arret": false,
		"sujet": "On a pris une leçon" if lourde else "Je n’ai rien lâché",
		"corps": "Coach, 17-41 contre %s : ça ne ressemble pas à ce qu’on vaut. Je l’ai dit aux gars dans le car : on assume, et lundi on repart propre.\n\nC’est d’abord à nous de répondre." % club.name if lourde else "Coach, perdre 17-19 contre %s, ça fait mal. Mais je suis resté dans le match jusqu’au bout et je veux continuer à mériter ma place." % club.name,
		"recit": {"genre": "lourde" if lourde else "suspense", "role": "capitaine" if lourde else "jeune", "joueur": "", "adversaire": club.name, "pour": 17, "contre": 41 if lourde else 19, "club": club.id}}
	m["clubLife"] = {"clubMail": {"mails": [mail]}}
	return m

func capture(nom: String) -> void:
	var dossier := OS.get_environment("CD_RECIT_CAPTURES")
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	await create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [dossier, nom])

func run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var app := FauxApp.new()
	app.navigation_controller = FauxNavigation.new()
	app.add_child(app.navigation_controller)
	app.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(app)
	var directeur := FauxDirecteur.new()
	root.add_child(directeur)
	for etat: String in ["vide", "normal", "plein"]:
		var ecran: Control = ApresMatch.new()
		ecran.app = app
		ecran.director = directeur
		app.add_child(ecran)
		var issue := "victoire" if etat == "vide" else "defaite"
		var m := _recit(etat, modele(issue, true, 16 if etat == "plein" else 2))
		if etat != "vide": m.live["score"] = [17, 41 if etat == "normal" else 19]; m.live.direct["score"] = m.live["score"]
		ecran.update_frame(m)
		for taille: Vector2i in [Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(1280, 720)]:
			root.size = taille
			if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
			for i in 10: await process_frame
			var ou := "%s %dx%d" % [etat, taille.x, taille.y]
			var carte := ecran.find_child("ApresMatchRecit", true, false) as Control
			if etat == "vide":
				check(carte == null, ou + " : pas de carte sur une victoire")
			else:
				check(carte != null and carte.is_visible_in_tree(), ou + " : la carte du récit est là")
				if carte != null:
					check(Rect2(Vector2.ZERO, Vector2(taille)).grow(1.0).encloses(carte.get_global_rect()), ou + " : la carte tient dans l'écran " + str(carte.get_global_rect()))
					for l: Label in carte.find_children("*", "Label", true, false):
						check(l.get_theme_font_size("font_size") >= 11, "%s : texte sous 11 px (%s)" % [ou, l.text])
						check(l.tooltip_text.is_empty(), "%s : bulle au survol (%s)" % [ou, l.text])
						check(Rect2(Vector2.ZERO, Vector2(taille)).grow(1.0).encloses(l.get_global_rect()), "%s : texte hors écran (%s)" % [ou, l.text])
			for n: Node in ecran.find_children("*", "ScrollContainer", true, false):
				if not (n as Control).is_visible_in_tree(): continue
				check(false, ou + " : défilement " + str(n.name))
			await capture("B-soir-%s-%d" % [etat, taille.y])
		if etat == "normal":
			var b := ecran.find_child("ApresMatchRecitOuvrir", true, false) as Button
			check(b != null, "bouton de la carte")
			if b != null:
				b.pressed.emit()
				check(directeur.cibles.size() == 1 and str(directeur.cibles[0].get("route", "")) == "Club", "un clic ouvre Club : " + str(directeur.cibles))
		app.remove_child(ecran)
		ecran.queue_free()
	print("RECIT %d controles, %d echec%s" % [checks, failures.size(), "s" if failures.size() > 1 else ""])
	quit(1 if failures.size() > 0 else 0)
