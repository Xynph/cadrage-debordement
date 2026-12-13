extends SceneTree
## Réunion du groupe (lot 6) : l'invitation « team_meeting » de la Réception ouvre le MÊME panneau de droite quand le moteur la
## propose (conversationsGroupe.reunions) ; un clic envoie conversation_groupe_ouvrir ; le capitaine parle au nom du groupe
## (fiche du haut « Capitaine »), la voix discordante a sa bulle avec son nom ; pilules étiquetées par la décision, un clic =
## conversation_groupe_dire sans Confirmer ; au plus deux échanges ; scène obligatoire ; bilan Moral / Cohésion / Humeur de la
## voix en tendances, aucun chiffre ; sans réunion proposée (ancienne partie, pas de capitaine) : l'ancien écran.
## Reste B : « Discuter » avec un joueur dont un courrier attend envoie conversation_ouvrir avec ce courrier.
const Panneau = preload("res://ui/conversation_panneau.gd")
const Obligatoire = preload("res://ui/action_obligatoire.gd")
var checks := 0
var failures: Array[String] = []

class Hote extends Control:
	var model: Dictionary = {}
	var management_ui: Dictionary = {}
	var waiting := false
	var commands: Array = []
	func _command(nom: String, charge: Dictionary) -> bool:
		commands.append([nom, charge])
		waiting = true
		return true
	func _render(_garder: bool = true) -> void: pass

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)
func settle() -> void:
	for frame in 5: await process_frame

func textes(noeud: Node) -> Array[String]:
	var l: Array[String] = []
	if noeud == null: return l
	for n: Node in noeud.find_children("*", "Label", true, false): l.append((n as Label).text)
	return l

## Nom écrit au-dessus d'une bulle (réunion du groupe).
func signe(ecran: Node, nom: String) -> String:
	var l := ecran.find_child(nom, true, false) as Label
	return l.text if l != null else ""

const CTX := {"season": 1, "week": 6, "club": 29}

func modele(courante: Variant, reunions: Array = [{"invitation": "inv-g", "sujet": "consolider"}], avec_groupe: bool = true) -> Dictionary:
	var squad: Array = []
	for i in 6:
		squad.append({"id": "p%d" % i, "name": ["Loris VARNEL", "Shaun BOWKER", "Kai ANDERSEN", "Edward BREWER", "Mateo ROSSI", "Ian CLARK"][i], "pos": "Centre", "age": 24 + i,
			"rating": 70 - i, "injury": 0, "portraitIndex": i, "flagCode": "gb-eng"})
	var m := {"squad": squad, "club": {"id": 29, "name": "Alder Fen XV"}, "meta": {"season": 1},
		"clubLife": {"relationships": {"context": CTX}, "conversations": {"version": 1, "sujets": [], "courante": null},
			"sceneInvitations": {"invitations": [{"id": "inv-g", "kind": "team_meeting", "status": "pending", "topic": "consolider"}]}}}
	if avec_groupe: m.clubLife["conversationsGroupe"] = {"version": 1, "context": CTX, "reunions": reunions, "courante": courante}
	return m

func phrases(n: int) -> Array:
	if n == 0: return [{"id": "grp.d.consolider.rassembler", "texte": "Cette série, c’est celle de tout le groupe. On continue ensemble.", "nature": "collectif", "decision": "Rassembler"},
		{"id": "grp.d.consolider.exiger", "texte": "On gagne, et rien n’est acquis. Même exigence à chaque séance.", "nature": "exigence", "decision": "Exiger"},
		{"id": "grp.d.consolider.apaiser", "texte": "Le travail paie. On a le droit d’en profiter, sans se crisper.", "nature": "soutien", "decision": "Apaiser"}]
	return [{"id": "grp.v.ecoute", "texte": "Je t’entends. Ce que tu ressens compte aussi.", "nature": "ecoute"},
		{"id": "grp.v.collectif", "texte": "Ici, chacun a sa place. La tienne aussi.", "nature": "collectif"},
		{"id": "grp.v.exigence", "texte": "Ta place, elle se gagne à l’entraînement. Comme pour tout le monde.", "nature": "exigence"}]

func courante(n: int, fini: bool = false) -> Dictionary:
	var fil: Array = [{"qui": "lui", "playerId": "p0", "nom": "Loris VARNEL", "texte": "Coach, les gars sont bien. On voudrait savoir comment tu vois la suite.", "geste": "Il se tient debout devant le groupe."}]
	if n >= 1:
		fil.append({"qui": "toi", "texte": "Cette série, c’est celle de tout le groupe. On continue ensemble.", "nature": "collectif", "decision": "Rassembler"})
		fil.append({"qui": "lui", "playerId": "p0", "nom": "Loris VARNEL", "texte": "Ça, le groupe l’attendait."})
		fil.append({"qui": "lui", "playerId": "p2", "nom": "Kai ANDERSEN", "texte": "Moi, j’ai un truc à dire, coach. Je me sens à l’écart de tout ça.", "geste": "Il se lève au fond du vestiaire."})
	if n >= 2:
		fil.append({"qui": "toi", "texte": "Je t’entends. Ce que tu ressens compte aussi.", "nature": "ecoute"})
		fil.append({"qui": "lui", "playerId": "p2", "nom": "Kai ANDERSEN", "texte": "Merci, coach. Ça me suffit pour l’instant."})
		fil.append({"qui": "lui", "playerId": "p0", "nom": "Loris VARNEL", "texte": "On sort de là plus soudés."})
	var c := {"id": "1:6:inv-g", "invitation": "inv-g", "groupe": true, "sujet": "consolider", "titre": "Bonne série", "playerId": "p0", "nom": "Loris VARNEL",
		"voixId": "p2" if n >= 1 else null, "voixNom": "Kai ANDERSEN" if n >= 1 else "", "echange": n, "attitudeAvant": 3, "attitude": 4 if n >= 1 else 3, "caractere": "",
		"decision": "Rassembler" if n >= 1 else "", "fil": fil, "phrases": [] if fini else phrases(n), "fini": fini, "issue": ""}
	if fini: c.merge({"issue": "conclue", "bilan": {"moral": "▲", "cohesion": "▲", "voix": "▲"}}, true)
	return c

func run() -> void:
	root.size = Vector2i(1920, 1080)
	var hote := Hote.new()
	hote.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(hote)
	var pied := Control.new()
	pied.name = "ImmersiveShortcuts"
	hote.add_child(pied)
	var sauvegarde := Control.new()
	sauvegarde.name = "ImmersiveSaveStatus"
	sauvegarde.set_meta("refit", func(): pied.visible = true)
	hote.add_child(sauvegarde)
	hote.model = modele(null)
	check(Panneau.reunion_groupe(hote.model, "inv-g") == {"invitation": "inv-g", "sujet": "consolider"} and Panneau.reunion_groupe(hote.model, "inv-x").is_empty(), "Réunion proposée lue du moteur")
	check(Obligatoire.en_attente(hote.model).is_empty(), "Rien d'obligatoire avant l'ouverture")
	# Réception : l'invitation ouvre le panneau (conversation_groupe_ouvrir), titre de la série en attendant le moteur.
	var directeur: Node = load("res://ui/contextual/director.gd").new()
	directeur.app = hote
	directeur.open_invitation("inv-g"); await settle()
	check(hote.commands.size() == 1 and hote.commands[0][0] == "conversation_groupe_ouvrir" and hote.commands[0][1] == {"context": CTX, "invitation": "inv-g"},
		"Réception : un clic envoie conversation_groupe_ouvrir : %s" % [hote.commands])
	check(Panneau.ouvert(hote) != null and Panneau.est_groupe(hote), "Le panneau s'ouvre tout de suite, cible groupe")
	check(not pied.visible, "Pied de page caché pendant la scène")
	check(textes(Panneau.ouvert(hote)).any(func(t: String): return t.contains("BONNE SÉRIE")), "En attendant le moteur : titre de la série")
	# Réponse du moteur : le capitaine parle.
	hote.waiting = false
	hote.model = modele(courante(0)); await settle()
	var ecran: Control = Panneau.ouvert(hote)
	var panneau := ecran.find_child("ConversationEcranPanneau", true, false) as Control
	var fenetre := hote.get_viewport_rect().size
	check(panneau != null and panneau.size.x > fenetre.x * 0.6 and absf(panneau.position.x + panneau.size.x - fenetre.x) < 2 and ecran.find_child("ConversationDossier", true, false) != null and ecran.find_child("ConversationEchange", true, false) != null and (ecran.find_child("ConversationDossier", true, false) as Control).global_position.x < (ecran.find_child("ConversationEchange", true, false) as Control).global_position.x and true, "Même fil : %s %s" % [panneau.position, panneau.size])
	for nom: String in ["ConversationBandeau", "ConversationFiche", "ConversationPortrait", "ConversationSujet", "ConversationNom", "ConversationNote", "ConversationBulleLui0", "ConversationBulleLui0Qui"]:
		check(ecran.find_child(nom, true, false) != null, "Présent : " + nom)
	check(ecran.find_child("ConversationFaits", true, false) == null, "Pas de faits de joueur (minutes, concurrent) pour la réunion")
	check(textes(ecran.find_child("ConversationSujet", true, false))[0].contains("RÉUNION DU GROUPE") and textes(ecran.find_child("ConversationSujet", true, false))[0].contains("BONNE SÉRIE"), "Pastille du sujet : %s" % [textes(ecran.find_child("ConversationSujet", true, false))])
	check(textes(ecran.find_child("ConversationBandeau", true, false)).any(func(t: String): return t.contains("RÉUNION")), "Bandeau « RÉUNION » : %s" % [textes(ecran.find_child("ConversationBandeau", true, false))])
	var points: Node = ecran.find_child("ConversationPoints", true, false)
	check(points != null and points.get_child_count() == 2, "Bandeau : deux échanges au plus (%d)" % [points.get_child_count() if points != null else -1])
	check((ecran.find_child("ConversationNom", true, false) as Label).text == "VARNEL", "Capitaine en titre")
	check(textes(ecran.find_child("ConversationFiche", true, false)).any(func(t: String): return t.contains("Capitaine")), "Fiche : « Capitaine »")
	check(signe(ecran, "ConversationBulleLui0Qui") == "VARNEL", "Bulle du capitaine signée de son nom")
	var lettre := str(ecran.find_child("ConversationNote", true, false).get_meta("lettre", ""))
	check(lettre.length() > 0 and not lettre.is_valid_int(), "Niveau en lettre (%s)" % lettre)
	var pilules := ecran.find_children("ConversationPhrase_*", "Button", true, false)
	check(pilules.size() == 3 and pilules.all(func(b: Button): return not b.disabled), "Trois pilules actives")
	var etiquettes := textes(ecran.find_child("ConversationPilules", true, false))
	for d: String in ["RASSEMBLER", "EXIGER", "APAISER"]: check(etiquettes.any(func(t: String): return t.ends_with(d)), "Étiquette « %s » : %s" % [d, etiquettes])
	for b: Button in ecran.find_children("*", "Button", true, false):
		check(not b.text.to_lower().contains("valider") and not b.text.to_lower().contains("confirmer"), "Aucun bouton Valider ni Confirmer")
	var obligation := Obligatoire.en_attente(hote.model)
	check(obligation.size() == 1 and obligation[0].ouvrir == "conversation_groupe", "Réunion commencée : action obligatoire (%s)" % [obligation])
	var echap := InputEventKey.new()
	echap.pressed = true; echap.keycode = KEY_ESCAPE; echap.physical_keycode = KEY_ESCAPE
	Input.parse_input_event(echap)
	await settle()
	check(Panneau.ouvert(hote) != null, "Échap ne ferme pas avant la fin")
	# Décision : un clic, conversation_groupe_dire.
	hote.commands.clear()
	(ecran.find_child("ConversationPhrase_grp_d_consolider_rassembler", true, false) as Button).pressed.emit(); await settle()
	check(hote.commands.size() == 1 and hote.commands[0][0] == "conversation_groupe_dire" and hote.commands[0][1] == {"context": CTX, "id": "1:6:inv-g", "phrase": "grp.d.consolider.rassembler"},
		"Un clic envoie conversation_groupe_dire : %s" % [hote.commands])
	ecran = Panneau.ouvert(hote)
	check(textes(ecran.find_child("ConversationBulleToi1", true, false)).has("RASSEMBLER"), "Sa décision apparaît aussitôt dans le fil")
	# Échange 1 joué : la voix discordante prend la parole, avec son nom.
	hote.waiting = false
	hote.model = modele(courante(1)); await settle()
	ecran = Panneau.ouvert(hote)
	check(signe(ecran, "ConversationBulleLui3Qui") == "ANDERSEN", "La voix discordante signe sa bulle : %s" % [textes(ecran.find_child("ConversationBulleLui3", true, false))])
	check(ecran.find_children("ConversationPhrase_*", "Button", true, false).size() == 3 and ecran.find_child("ConversationPhrase_grp_v_ecoute", true, false) != null, "Trois réponses à la voix")
	hote.commands.clear()
	(ecran.find_child("ConversationPhrase_grp_v_ecoute", true, false) as Button).pressed.emit(); await settle()
	check(hote.commands.size() == 1 and hote.commands[0][1].get("phrase") == "grp.v.ecoute", "Réponse à la voix d'un clic : %s" % [hote.commands])
	# Fin (deux échanges) : bilan en tendances.
	hote.waiting = false
	hote.model = modele(courante(2, true), []); await settle()
	ecran = Panneau.ouvert(hote)
	check(ecran.find_children("ConversationPhrase_*", "Button", true, false).is_empty(), "Réunion finie : plus de pilule")
	for nom: String in ["ConversationBilan", "ConversationIssue", "ConversationDecision", "ConversationTendanceMoral", "ConversationTendanceCohesion", "ConversationTendanceVoix", "ConversationFermer"]:
		check(ecran.find_child(nom, true, false) != null, "Fin : " + nom)
	check(textes(ecran.find_child("ConversationIssue", true, false)).any(func(t: String): return t.contains("Réunion terminée")), "Issue « Réunion terminée »")
	check(textes(ecran.find_child("ConversationDecision", true, false)).any(func(t: String): return t.contains("Rassembler")), "Décision rappelée : %s" % [textes(ecran.find_child("ConversationDecision", true, false))])
	check(textes(ecran.find_child("ConversationTendanceVoix", true, false)).any(func(t: String): return t.contains("ANDERSEN") and t.contains("Humeur")), "Humeur de la voix : %s" % [textes(ecran.find_child("ConversationTendanceVoix", true, false))])
	check(Obligatoire.en_attente(hote.model).is_empty(), "Réunion finie : l'avance est rendue")
	var sans_chiffre := RegEx.create_from_string("[+−-]\\s?\\d|\\bpoints?\\b|\\d\\s?pts|%|\\b\\d{2}\\b")
	for t: String in textes(ecran): check(t.contains(" ans") or sans_chiffre.search(t) == null, "Aucun chiffre : « %s »" % t)
	(ecran.find_child("ConversationFermer", true, false) as Button).pressed.emit(); await settle()
	check(Panneau.ouvert(hote) == null, "Fermer ferme le panneau")
	check(pied.visible, "Pied de page revenu après la scène")
	# Reprise : réunion commencée -> « Action à faire » rouvre le panneau du groupe ; l'invitation la reprend sans commande.
	var neuf := Hote.new()
	neuf.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(neuf)
	neuf.model = modele(courante(1), [])
	check(Obligatoire.ouvrir(neuf, neuf.model) and Panneau.ouvert(neuf) != null and Panneau.est_groupe(neuf), "« Action à faire » rouvre la réunion")
	await settle()
	check(Panneau.ouvert(neuf).find_children("ConversationPhrase_*", "Button", true, false).size() == 3, "Même fil et mêmes pilules après rechargement")
	Panneau.fermer(neuf)
	directeur.app = neuf
	directeur.open_invitation("inv-g"); await settle()
	check(neuf.commands.is_empty() and Panneau.ouvert(neuf) != null and Panneau.est_groupe(neuf), "L'invitation reprend la réunion sans commande (%s)" % [neuf.commands])
	Panneau.fermer(neuf)
	# Repli : pas de réunion proposée (pas de capitaine, réunion tenue) ou ancienne partie : l'ancien écran.
	for cas: Array in [["sans capitaine", modele(null, [])], ["ancienne partie", modele(null, [], false)]]:
		var vieux := Hote.new()
		root.add_child(vieux)
		vieux.model = cas[1]
		directeur.app = vieux
		directeur.open_invitation("inv-g"); await settle()
		check(vieux.commands.size() == 1 and vieux.commands[0][0] == "scene_invitation_open" and Panneau.ouvert(vieux) == null, "%s : l'ancien écran (%s)" % [cas[0], vieux.commands])
		check(Obligatoire.en_attente(vieux.model).is_empty(), "%s : rien d'obligatoire" % cas[0])
	directeur.free()
	# Reste B : « Discuter » avec un joueur dont un courrier attend : conversation_ouvrir porte ce courrier.
	var vest := Hote.new()
	vest.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(vest)
	vest.model = modele(null, [], false)
	vest.model.clubLife.conversations["courriers"] = [{"mailId": "mail-9", "playerId": "p3", "sujet": "temps_jeu"}]
	vest.model.clubLife.conversations["discussions"] = [{"playerId": "p3", "sujet": "en_forme"}, {"playerId": "p4", "sujet": "en_forme"}]
	Panneau.discuter(vest, "p3"); await settle()
	check(vest.commands.size() == 1 and vest.commands[0][0] == "conversation_ouvrir" and vest.commands[0][1].get("courrier") == "mail-9" and vest.commands[0][1].get("sujet") == "temps_jeu",
		"« Discuter » reçoit le joueur par son courrier : %s" % [vest.commands])
	Panneau.fermer(vest)
	vest.waiting = false
	vest.commands.clear()
	Panneau.discuter(vest, "p4"); await settle()
	check(vest.commands.size() == 1 and not vest.commands[0][1].has("courrier") and vest.commands[0][1].get("sujet") == "en_forme", "Sans courrier : la commande d'avant, sans champ courrier (%s)" % [vest.commands])
	Panneau.fermer(vest)
	# Compte rendu de la réunion dans la Réception : des tendances, jamais les chiffres du moteur ; le reste inchangé.
	var Copy := load("res://ui/management_copy.gd")
	for ligne: Array in [["rassembler · moral +2 · cohésion +3", "rassembler · Moral ▲ · Cohésion ▲▲"], ["exiger · moral -1 · cohésion +5", "exiger · Moral ▼ · Cohésion ▲▲"], ["apaiser · moral +3 · cohésion +1", "apaiser · Moral ▲▲ · Cohésion ▲"]]:
		check(Copy.news("Vestiaire : " + ligne[0] + ".") == "Vestiaire : " + ligne[1], "Compte rendu en tendances : " + ligne[1])
	check(Copy.news("Vestiaire : le groupe se retrouve.") == "Vestiaire : le groupe se retrouve.", "Autre actualité du vestiaire inchangée")
	print("CONVERSATIONS_GROUPE_ECRAN checks=%d failures=%d" % [checks, failures.size()])
	quit(1 if not failures.is_empty() else 0)
