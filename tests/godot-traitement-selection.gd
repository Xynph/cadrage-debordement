extends SceneTree
## Fenêtre TRAITEMENT de Continuer (ui/continue_progress.gd) pour un sélectionneur (chasse du 11/12/2026, A-2) : le courrier
## des sélections (`international.mail`, hors `clubMail`) arrivé pendant l'avance est dans « Ce qui se passe » et compté ;
## celui du jour de départ (déjà là) et celui d'avant n'y sont pas. Modèle factice, aucun moteur.
const Continue = preload("res://ui/continue_progress.gd")
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func settle(frames := 4) -> void:
	for frame in frames: await process_frame

## Club gardé par le modèle (sélectionneur seul) : courrier, séance et blessé qui ne le concernent plus.
func modele(role := "nation") -> Dictionary:
	return {"meta": {"calendarToday": "2026-07-18"},
		"clubLife": {"clubMail": {"mails": [{"id": "club-president", "date": "2026-07-15", "categorie": "direction", "expediteur": "Le président", "sujet": "Un mot du président"}]}},
		"calendarPlanning": {"sessions": [{"id": "s1", "date": "2026-07-14", "label": "Séance"}]},
		"squad": [{"id": "p1", "name": "Joueur", "injury": 3, "injuryDate": "2026-07-15"}],
		"international": {"role": role, "nation": "ENG", "mail": [
		{"id": "callup/ancien", "kind": "callup", "date": "2026-07-10", "title": "Ton rassemblement international", "body": "", "action": "international", "nation": "ENG"},
		{"id": "accueil/depart", "kind": "international_host", "date": "2026-07-13", "title": "Accueil · Tournoi du Nord 2027", "body": "", "action": "international", "nation": "ENG"},
		{"id": "match-day/eng-ire", "kind": "international_match_day", "date": "2026-07-18", "title": "Jour de match avec ta sélection", "body": "", "action": "international", "nation": "ENG"},
	]}}

## Modèle avec son club, son moral et un prochain match ; `role` vide : manager avec club.
func avec_club(role: String) -> Dictionary:
	var m := modele(role if not role.is_empty() else "nation")
	if role.is_empty(): m.erase("international")
	m.meta["morale"] = 70
	m["club"] = {"id": "c1", "name": "Mon club"}
	m["calendar"] = [{"id": "f1", "date": "2026-07-25", "played": false, "home": {"id": "c1"}, "away": {"id": "c2"}}]
	return m

func titres(panneau: Control) -> Array:
	var out: Array = []
	# Lignes du fil : enfants directs de la liste (les homonymes sont renommés par Godot).
	for ligne: Node in panneau._messages.get_children():
		if ligne.is_queued_for_deletion(): continue
		var titre := ligne.find_child("ContinueProgressMessageTitle", true, false) as Label
		if titre != null: out.append(titre.text)
	return out

func run() -> void:
	root.size = Vector2i(1920, 1080)
	var panneau := Continue.new()
	root.add_child(panneau)
	panneau.size = Vector2(1920, 1080)
	var depart := modele()
	depart.meta.calendarToday = "2026-07-13"
	panneau.begin({"date": "2026-07-13", "model": depart}, false)
	await settle()
	# Tranche du moteur pendant l'avance : courrier du club gardé par le modèle.
	panneau.advance_to({"today": "2026-07-16", "messages": [{"id": "club-medecin", "date": "2026-07-15", "categorie": "infirmerie", "expediteur": "Le médecin du club", "sujet": "Côtes fêlées"}]})
	await settle()
	panneau.finish({"to": "2026-07-18", "stop": {"type": "international", "label": "Courrier international", "detail": "Jour de match avec ta sélection"}}, modele())
	await settle(6)
	var vus := titres(panneau)
	check(vus == ["Jour de match avec ta sélection"], "Ce qui se passe : le courrier de la sélection arrivé pendant l'avance, seul (%s)" % str(vus))
	check(panneau._courriers.size() == 1 and panneau._courriers.has("international:match-day/eng-ire"), "Compté une fois, identifiant de la Réception (%s)" % str(panneau._courriers.keys()))
	var c: Dictionary = panneau._courriers.get("international:match-day/eng-ire", {})
	check(Continue.service(c) == "sel" and str(c.get("heure", "")) == "09:00", "Service Sélections, heure de la Réception (%s)" % str(c.get("heure", "")))
	# Sélectionneur seul (chasse du 11/12, A2-2) : rien du club qu'il n'a plus (courrier, séances, blessés).
	check(panneau._seances_faites().is_empty() and panneau._blesses() == 0, "Sélectionneur seul : ni séance ni blessé du club (%d, %d)" % [panneau._seances_faites().size(), panneau._blesses()])
	# Courrier du club qui a arrêté l avance : masqué pour le sélectionneur seul, donc pas compté non plus.
	panneau.begin({"date": "2026-07-13", "model": depart}, false)
	panneau.finish({"to": "2026-07-18", "stop": {"type": "courrier", "mail": "club-medecin", "label": "Courrier", "detail": ""}}, modele())
	await settle(6)
	var compte := (panneau._comptes[2][0] as Label).text
	check(compte == str(titres(panneau).size()), "Sélectionneur seul : compteur de courrier égal aux lignes du fil (%s pour %s)" % [compte, str(titres(panneau))])
	# Double poste : comme avant, le courrier, les séances et les blessés du club (fil du club inchangé).
	var club := modele("dual")
	club.meta.calendarToday = "2026-07-13"
	panneau.begin({"date": "2026-07-13", "model": club}, false)
	panneau.advance_to({"today": "2026-07-16", "messages": [{"id": "club-medecin", "date": "2026-07-15", "categorie": "infirmerie", "expediteur": "Le médecin du club", "sujet": "Côtes fêlées"}]})
	panneau.finish({"to": "2026-07-18", "stop": {"type": "international", "label": "Courrier international", "detail": ""}}, modele("dual"))
	await settle(6)
	var cles: Array = panneau._courriers.keys()
	cles.sort()
	check(cles == ["club-medecin", "club-president"], "Double poste : courriers du club, comme avant (%s)" % str(cles))
	check(panneau._seances_faites().size() == 1 and panneau._blesses() == 1, "Club : séance et blessé comptés")
	# Motif, moral et fil vide (14/12/2026) : le sélectionneur seul ne lit rien du club quitté ; le manager avec club, tout comme avant.
	var stop_club := {"type": "blessure", "label": "Blessure", "detail": "Un joueur du club est blessé"}
	for cas: Array in [["nation", true], ["", false]]:
		var m := avec_club(str(cas[0]))
		panneau.begin({"date": "2026-07-13", "model": m}, false)
		panneau.finish({"to": "2026-07-18", "stop": stop_club}, m)
		await settle(6)
		var seul: bool = cas[1]
		check(panneau.title.visible != seul and panneau.detail.visible != seul, "Motif du club %s (seul : %s)" % ["masqué" if seul else "affiché", str(seul)])
		check(panneau._gabi.visible != seul, "Pastille de moral du groupe %s (seul : %s)" % ["masquée" if seul else "affichée", str(seul)])
		check(panneau._matchs_du_club().is_empty() == seul and panneau._prochain_match().is_empty() == seul, "Prochain match du club %s (seul : %s)" % ["absent" if seul else "présent", str(seul)])
		panneau.dismiss()
	# Arrêt de la sélection : son motif reste affiché pour le sélectionneur seul.
	var m2 := avec_club("nation")
	panneau.begin({"date": "2026-07-13", "model": m2}, false)
	panneau.finish({"to": "2026-07-18", "stop": {"type": "international", "label": "Courrier international", "detail": "Jour de match avec ta sélection"}}, m2)
	await settle(6)
	check(panneau.detail.visible or panneau.title.visible, "Arrêt de la sélection : motif affiché pour le sélectionneur seul")
	panneau.dismiss()
	panneau.queue_free()
	await settle()
	if failures.is_empty(): print("Traitement sélection Godot · %d contrôles réussis" % checks)
	else: printerr("Traitement sélection Godot · %d échec(s) sur %d" % [failures.size(), checks])
	quit(0 if failures.is_empty() else 1)
