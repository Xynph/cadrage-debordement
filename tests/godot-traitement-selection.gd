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

func titres(panneau: Control) -> Array:
	var out: Array = []
	# Lignes du fil (Godot numérote les homonymes : ContinueProgressMessage2…), hors pastille d'avatar.
	for ligne: Node in panneau.find_children("ContinueProgressMessage*", "PanelContainer", true, false):
		if ligne.is_queued_for_deletion() or str(ligne.name).contains("Avatar"): continue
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
	check(Continue.service(c) == "sel", "Service Sélections")
	# Sélectionneur seul (chasse du 11/12, A2-2) : rien du club qu'il n'a plus (courrier, séances, blessés).
	check(panneau._seances_faites().is_empty() and panneau._blesses() == 0, "Sélectionneur seul : ni séance ni blessé du club (%d, %d)" % [panneau._seances_faites().size(), panneau._blesses()])
	# Club (double poste) : son courrier, ses séances et ses blessés restent, avec le courrier de la sélection.
	var club := modele("dual")
	club.meta.calendarToday = "2026-07-13"
	panneau.begin({"date": "2026-07-13", "model": club}, false)
	panneau.advance_to({"today": "2026-07-16", "messages": [{"id": "club-medecin", "date": "2026-07-15", "categorie": "infirmerie", "expediteur": "Le médecin du club", "sujet": "Côtes fêlées"}]})
	panneau.finish({"to": "2026-07-18", "stop": {"type": "international", "label": "Courrier international", "detail": ""}}, modele("dual"))
	await settle(6)
	var cles: Array = panneau._courriers.keys()
	cles.sort()
	check(cles == ["club-medecin", "club-president", "international:match-day/eng-ire"], "Club : courriers du club et de la sélection (%s)" % str(cles))
	check(panneau._seances_faites().size() == 1 and panneau._blesses() == 1, "Club : séance et blessé comptés")
	panneau.dismiss()
	panneau.queue_free()
	await settle()
	if failures.is_empty(): print("Traitement sélection Godot · %d contrôles réussis" % checks)
	else: printerr("Traitement sélection Godot · %d échec(s) sur %d" % [failures.size(), checks])
	quit(0 if failures.is_empty() else 1)
