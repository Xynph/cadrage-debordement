extends SceneTree
## Conversations avec le staff (lot 4) : la fiche d'un membre (adjoint, médecin, préparateur) porte une carte « Discuter » quand
## il peut être reçu cette semaine ; un clic envoie conversation_staff_ouvrir et ouvre le MÊME panneau de droite que les joueurs
## (Niveau en lettre, aucun chiffre, tempérament seulement une fois découvert) ; un clic sur une pilule envoie
## conversation_staff_dire sans Confirmer (la phrase « CONSEIL » comprise, sans autre commande) ; scène obligatoire, pied de
## page caché puis revenu, bilan « Attitude » + « Conseil suivi » et bouton Fermer ; sans conversationsStaff (ancienne
## partie) : pas de carte, rien ne casse.
const Panneau = preload("res://ui/conversation_panneau.gd")
const Obligatoire = preload("res://ui/action_obligatoire.gd")
const StaffView = preload("res://ui/staff_view.gd")
var checks := 0
var failures: Array[String] = []

class Hote extends Control:
	var model: Dictionary = {}
	var management_ui: Dictionary = {}
	var waiting := false
	var commands: Array = []
	var rendus := 0
	func _command(nom: String, charge: Dictionary) -> bool:
		commands.append([nom, charge])
		waiting = true
		return true
	func _render(_garder: bool = true) -> void: rendus += 1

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

func membres() -> Array:
	return [{"id": "staff-career:s1", "sourceStaffId": "src-1", "name": "Paul MORIN", "role": "medical", "roleLabel": "MÉDECIN", "level": 72, "age": 48},
		{"id": "staff-career:s2", "sourceStaffId": "src-2", "name": "Hugo LEROY", "role": "assistant", "roleLabel": "ADJOINT", "level": 58, "age": 41}]

func modele(courante: Variant, avec_staff: bool = true) -> Dictionary:
	var m := {"club": {"id": 29, "name": "Alder Fen XV"}, "squad": [], "meta": {"season": 1},
		"staff": {"teams": [{"id": 29, "name": "Alder Fen XV", "members": membres()}]},
		"clubLife": {"staffCareer": {}, "relationships": {"context": {"season": 1, "week": 3, "club": 29}}}}
	if avec_staff:
		m.clubLife["conversationsStaff"] = {"version": 1, "context": {"season": 1, "week": 3, "club": 29},
			"discussions": [{"staffId": "staff-career:s1", "sourceId": "src-1", "role": "medical", "sujet": "blesse_long"}], "courante": courante}
	return m

func courante(n: int, fini: bool = false) -> Dictionary:
	var fil: Array = [{"qui": "lui", "texte": "Je voulais te parler de notre talonneur. Je dirais quatre à six semaines.", "geste": "pose son dossier"}]
	if n >= 1:
		fil.append({"qui": "toi", "texte": "Dis-moi ce que tu vois, toi.", "nature": "ecoute"})
		fil.append({"qui": "lui", "texte": "Le genou réagit bien. Je préfère y aller doucement."})
	if n >= 2:
		fil.append({"qui": "toi", "texte": "On suit ton protocole.", "nature": "conclure", "conseil": true})
		fil.append({"qui": "lui", "texte": "Merci. Je m'en occupe dès demain."})
	var phrases: Array = [{"id": "med.p.ecoute", "texte": "Dis-moi ce que tu vois, toi.", "nature": "ecoute"},
		{"id": "med.p.exigence", "texte": "Il me le faut vite. On a besoin de lui.", "nature": "exigence"},
		{"id": "med.p.conseil", "texte": "On suit ton protocole.", "nature": "conclure", "conseil": true}]
	var c := {"id": "1:3:staff-career:s1", "staffId": "staff-career:s1", "sourceId": "src-1", "nom": "Paul MORIN", "role": "medical", "roleLabel": "MÉDECIN",
		"niveau": 72, "sujet": "blesse_long", "titre": "Point médical", "echange": n, "attitudeAvant": 3, "attitude": 3, "temperament": "",
		"fil": fil, "phrases": [] if fini else phrases, "fini": fini, "issue": "", "suivi": false}
	if fini: c.merge({"issue": "conclue", "attitude": 4, "temperament": "Prudent", "suivi": true, "bilan": {"attitude": "▲"}}, true)
	return c

func profil(hote: Hote, id: String) -> Control:
	var page := VBoxContainer.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hote.add_child(page)
	StaffView._profile(hote, page, StaffView.person_by_id(hote.model, id))
	return page

func run() -> void:
	root.size = Vector2i(1920, 1080)
	var hote := Hote.new()
	hote.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(hote)
	# Pied de page des raccourcis et son « refit » (le vrai jeu le replace et le réaffiche).
	var pied := Control.new()
	pied.name = "ImmersiveShortcuts"
	hote.add_child(pied)
	var sauvegarde := Control.new()
	sauvegarde.name = "ImmersiveSaveStatus"
	sauvegarde.set_meta("refit", func(): pied.visible = true)
	hote.add_child(sauvegarde)
	hote.model = modele(null)
	# Fiche du médecin : carte « Discuter » ; fiche de l'adjoint (pas de discussion cette semaine) : rien.
	var page := profil(hote, "staff-career:s1")
	await settle()
	check(page.find_child("StaffProfileDiscuter", true, false) != null, "Fiche du médecin : carte « Discuter »")
	check(textes(page.find_child("StaffProfileDiscuter", true, false)).has("Discuter"), "Carte intitulée « Discuter » : %s" % [textes(page.find_child("StaffProfileDiscuter", true, false))])
	check(page.find_children("*", "Label", true, false).all(func(l: Label): return not (l.text.strip_edges() == "72")), "Fiche : le Niveau du staff n'est jamais écrit en chiffre")
	var autre := profil(hote, "staff-career:s2")
	await settle()
	check(autre.find_child("StaffProfileDiscuter", true, false) == null, "Fiche de l'adjoint sans discussion : pas de carte")
	autre.queue_free()
	check(Obligatoire.en_attente(hote.model).is_empty(), "Rien d'obligatoire avant l'ouverture")
	# Clic : conversation_staff_ouvrir, panneau ouvert, pied de page caché.
	var bouton := page.find_child("ConversationStaffOuvrir", true, false) as Button
	check(bouton != null and not bouton.disabled, "Carte cliquable")
	bouton.pressed.emit(); await settle()
	check(not hote.commands.is_empty() and hote.commands.back()[0] == "conversation_staff_ouvrir" and hote.commands.back()[1].get("staffId") == "staff-career:s1"
		and hote.commands.back()[1].get("sujet") == "blesse_long" and hote.commands.back()[1].get("context") == {"season": 1, "week": 3, "club": 29}, "Un clic envoie conversation_staff_ouvrir : %s" % [hote.commands])
	check(Panneau.ouvert(hote) != null and Panneau.est_staff(hote), "Le panneau s'ouvre tout de suite, cible staff")
	check(not pied.visible, "Pied de page des raccourcis caché pendant la scène")
	var attente: Control = Panneau.ouvert(hote)
	check(textes(attente).any(func(t: String): return t.contains("POINT MÉDICAL")), "En attendant le moteur : titre du rôle")
	page.queue_free()
	# Réponse du moteur.
	hote.waiting = false
	hote.model = modele(courante(0)); await settle()
	var ecran: Control = Panneau.ouvert(hote)
	var panneau := ecran.find_child("ConversationEcranPanneau", true, false) as Control
	var fenetre := hote.get_viewport_rect().size
	check(panneau != null and panneau.size.x > fenetre.x * 0.6 and absf(panneau.position.x + panneau.size.x - fenetre.x) < 2 and ecran.find_child("ConversationDossier", true, false) != null and ecran.find_child("ConversationEchange", true, false) != null and (ecran.find_child("ConversationDossier", true, false) as Control).global_position.x < (ecran.find_child("ConversationEchange", true, false) as Control).global_position.x and true, "Même fil : %s %s" % [panneau.position, panneau.size])
	for nom: String in ["ConversationBandeau", "ConversationFiche", "ConversationPortrait", "ConversationSujet", "ConversationNom", "ConversationNote", "ConversationAttitude", "ConversationIdentite", "ConversationBulleLui0"]:
		check(ecran.find_child(nom, true, false) != null, "Présent : " + nom)
	check(ecran.find_child("ConversationFaits", true, false) == null, "Pas de faits de joueur (minutes, concurrent) pour le staff")
	check(ecran.find_child("ConversationTemperament", true, false) == null and ecran.find_child("ConversationCaractere", true, false) == null, "Tempérament absent tant qu'il n'est pas découvert")
	check(textes(ecran.find_child("ConversationSujet", true, false))[0].contains("POINT MÉDICAL") and textes(ecran.find_child("ConversationSujet", true, false))[0].contains("FAIT VENIR"), "Pastille du sujet : %s" % [textes(ecran.find_child("ConversationSujet", true, false))])
	check((ecran.find_child("ConversationNom", true, false) as Label).text == "MORIN", "Nom de famille en titre")
	check(textes(ecran.find_child("ConversationIdentite", true, false).get_parent()).any(func(t: String): return t.contains("Médecin")), "Fonction écrite : Médecin")
	var note := ecran.find_child("ConversationNote", true, false)
	var lettre := str(note.get_meta("lettre", "")) if note != null else ""
	check(lettre.length() > 0 and not lettre.is_valid_int() and lettre in load("res://ui/notation_staff.gd").LETTRES, "Niveau du staff en lettre (%s)" % lettre)
	var sans_niveau := ecran.find_children("*", "Label", true, false).all(func(l: Label): return not RegEx.create_from_string("\\b\\d{2}\\b").search(l.text) or l.text.contains("semaines"))
	check(sans_niveau, "Aucun chiffre de Niveau dans le panneau : %s" % [textes(ecran)])
	var pilules := ecran.find_children("ConversationPhrase_*", "Button", true, false)
	check(pilules.size() == 3 and pilules.all(func(b: Button): return not b.disabled), "Trois pilules actives")
	check(textes(ecran.find_child("ConversationPilules", true, false)).any(func(t: String): return t.ends_with("CONCLURE")) and textes(ecran).any(func(t: String): return t.ends_with("ÉCOUTER")), "Étiquette « CONSEIL » : %s" % [textes(ecran.find_child("ConversationPilules", true, false))])
	for b: Button in ecran.find_children("*", "Button", true, false):
		check(not b.text.to_lower().contains("valider") and not b.text.to_lower().contains("confirmer"), "Aucun bouton Valider ni Confirmer")
	var obligation := Obligatoire.en_attente(hote.model)
	check(obligation.size() == 1 and obligation[0].ouvrir == "conversation_staff", "Entretien commencé : action obligatoire (%s)" % [obligation])
	# Échap ne ferme pas avant la fin.
	var echap := InputEventKey.new()
	echap.pressed = true; echap.keycode = KEY_ESCAPE; echap.physical_keycode = KEY_ESCAPE
	Input.parse_input_event(echap)
	await settle()
	check(Panneau.ouvert(hote) != null, "Échap ne ferme pas avant la fin")
	# Clic sur une pilule : conversation_staff_dire, la phrase dans le fil aussitôt.
	hote.commands.clear()
	(ecran.find_child("ConversationPhrase_med_p_ecoute", true, false) as Button).pressed.emit(); await settle()
	check(hote.commands.size() == 1 and hote.commands[0][0] == "conversation_staff_dire" and hote.commands[0][1].get("phrase") == "med.p.ecoute" and hote.commands[0][1].get("id") == "1:3:staff-career:s1"
		and hote.commands[0][1].get("context") == {"season": 1, "week": 3, "club": 29}, "Un clic envoie conversation_staff_dire : %s" % [hote.commands])
	ecran = Panneau.ouvert(hote)
	check(ecran.find_child("ConversationBulleToi1", true, false) != null, "Sa phrase apparaît aussitôt dans le fil")
	hote.waiting = false
	hote.model = modele(courante(1)); await settle()
	ecran = Panneau.ouvert(hote)
	# « Suivre son conseil » : une seule commande, conversation_staff_dire (le moteur applique lui-même la décision).
	hote.commands.clear()
	(ecran.find_child("ConversationPhrase_med_p_conseil", true, false) as Button).pressed.emit(); await settle()
	check(hote.commands.size() == 1 and hote.commands[0][0] == "conversation_staff_dire" and hote.commands[0][1].get("phrase") == "med.p.conseil", "Le conseil part d'un clic, sans autre commande : %s" % [hote.commands])
	ecran = Panneau.ouvert(hote)
	check(textes(ecran.find_child("ConversationBulleToi3", true, false)).has("CONCLURE"), "Bulle « CONCLURE » (son conseil suivi) dans le fil")
	hote.waiting = false
	hote.model = modele(courante(2, true)); await settle()
	ecran = Panneau.ouvert(hote)
	check(ecran.find_children("ConversationPhrase_*", "Button", true, false).is_empty(), "Entretien fini : plus de pilule")
	for nom: String in ["ConversationBilan", "ConversationIssue", "ConversationTendance", "ConversationConseilSuivi", "ConversationFermer", "ConversationTemperament"]:
		check(ecran.find_child(nom, true, false) != null, "Fin : " + nom)
	check(textes(ecran.find_child("ConversationTendance", true, false)).any(func(t: String): return t.contains("Attitude") and t.contains("▲")), "Bilan : Attitude ▲")
	check(textes(ecran.find_child("ConversationTemperament", true, false)).has("Prudent"), "Tempérament découvert à la fin")
	check(Obligatoire.en_attente(hote.model).is_empty(), "Entretien fini : l'avance est rendue")
	var sans_chiffre := RegEx.create_from_string("[+−]\\s?\\d|\\bpoints?\\b|\\d\\s?pts|%")
	for t: String in textes(ecran): check(sans_chiffre.search(t) == null, "Aucun chiffre d'effet : « %s »" % t)
	(ecran.find_child("ConversationFermer", true, false) as Button).pressed.emit(); await settle()
	check(Panneau.ouvert(hote) == null and not hote.management_ui.has("conversation"), "Fermer ferme le panneau")
	check(pied.visible, "Pied de page revenu après la scène")
	# Reprise : un entretien commencé se rouvre par « Action à faire » (cible staff) et la carte devient « Reprendre l'entretien ».
	var neuf := Hote.new()
	neuf.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(neuf)
	neuf.model = modele(courante(1))
	neuf.model.clubLife.conversationsStaff.discussions = []
	check(Obligatoire.ouvrir(neuf, neuf.model) and Panneau.ouvert(neuf) != null and Panneau.est_staff(neuf), "« Action à faire » rouvre le panneau du staff")
	await settle()
	check(Panneau.ouvert(neuf).find_children("ConversationPhrase_*", "Button", true, false).size() == 3, "Même fil et mêmes pilules après rechargement")
	Panneau.fermer(neuf)
	var reprise := profil(neuf, "staff-career:s1")
	await settle()
	check(textes(reprise.find_child("StaffProfileDiscuter", true, false)).has("Reprendre l'entretien"), "Carte « Reprendre l'entretien » sur la fiche")
	neuf.commands.clear()
	(reprise.find_child("ConversationStaffOuvrir", true, false) as Button).pressed.emit(); await settle()
	check(neuf.commands.is_empty() and Panneau.ouvert(neuf) != null, "Reprendre rouvre sans nouvelle commande")
	Panneau.fermer(neuf)
	reprise.queue_free()
	# Ancienne partie (sans conversationsStaff) : pas de carte, fiche intacte, rien d'obligatoire.
	var ancien := Hote.new()
	ancien.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(ancien)
	ancien.model = modele(null, false)
	var vieille := profil(ancien, "staff-career:s1")
	await settle()
	check(vieille.find_child("StaffProfileName", true, false) != null and vieille.find_child("StaffProfileDiscuter", true, false) == null, "Ancienne partie : fiche sans carte « Discuter »")
	check(Obligatoire.en_attente(ancien.model).is_empty() and Panneau.carte_staff(ancien, membres()[0]) == null, "Ancienne partie : rien d'obligatoire, pas de carte")
	# Les joueurs gardent leur panneau : un entretien de joueur n'est pas pris pour celui du staff.
	check(not Panneau.est_staff(ancien), "Sans cible, le panneau reste celui des joueurs")
	# Réception : l'invitation « private_staff » ouvre ce panneau quand le membre peut être reçu ; sinon l'ancien écran.
	var invitation := {"invitations": [{"id": "inv-1", "kind": "private_staff", "participantId": "src-1", "participantSourceId": "src-1", "status": "pending", "topic": "load"}]}
	var directeur: Node = load("res://ui/contextual/director.gd").new()
	var recu := Hote.new()
	root.add_child(recu)
	recu.model = modele(null)
	recu.model.clubLife["sceneInvitations"] = invitation.duplicate(true)
	# L'invitation « charge » (load) colle au sujet « forme » de ce membre (préparateur).
	recu.model.clubLife.conversationsStaff.discussions[0]["sujet"] = "forme"
	directeur.app = recu
	directeur.open_invitation("inv-1"); await settle()
	check(recu.commands.size() == 1 and recu.commands[0][0] == "conversation_staff_ouvrir" and recu.commands[0][1].get("invitation") == "inv-1" and recu.commands[0][1].get("staffId") == "staff-career:s1",
		"Réception : l'invitation du staff ouvre le panneau : %s" % [recu.commands])
	check(Panneau.ouvert(recu) != null, "Réception : panneau ouvert")
	Panneau.fermer(recu)
	# Sujet qui ne colle pas à l'invitation : l'ancien écran, jamais un panneau sans rapport (arrivée « staff_alignment » vs « forme », « load » vs soin).
	for cas: Array in [["load", "blesse_long"], ["staff_alignment", "forme"], ["staff_alignment", "blesse_long"]]:
		var decalee := Hote.new()
		root.add_child(decalee)
		decalee.model = modele(null)
		var inv: Dictionary = invitation.duplicate(true)
		inv.invitations[0]["topic"] = cas[0]
		decalee.model.clubLife["sceneInvitations"] = inv
		decalee.model.clubLife.conversationsStaff.discussions[0]["sujet"] = cas[1]
		directeur.app = decalee
		directeur.open_invitation("inv-1"); await settle()
		check(decalee.commands.size() == 1 and decalee.commands[0][0] == "scene_invitation_open" and Panneau.ouvert(decalee) == null, "Réception : « %s » avec le sujet « %s » garde l'ancien écran (%s)" % [cas[0], cas[1], decalee.commands])
	# « staff_alignment » + sujet « groupe » (adjoint) : le panneau s'ouvre.
	var adjoint := Hote.new()
	root.add_child(adjoint)
	adjoint.model = modele(null)
	var inv_a: Dictionary = invitation.duplicate(true)
	inv_a.invitations[0]["topic"] = "staff_alignment"
	adjoint.model.clubLife["sceneInvitations"] = inv_a
	adjoint.model.clubLife.conversationsStaff.discussions[0]["sujet"] = "groupe"
	directeur.app = adjoint
	directeur.open_invitation("inv-1"); await settle()
	check(adjoint.commands.size() == 1 and adjoint.commands[0][0] == "conversation_staff_ouvrir", "Réception : « staff_alignment » + sujet « groupe » ouvre le panneau (%s)" % [adjoint.commands])
	Panneau.fermer(adjoint)
	ancien.model.clubLife["sceneInvitations"] = invitation.duplicate(true)
	directeur.app = ancien
	directeur.open_invitation("inv-1"); await settle()
	check(ancien.commands.size() == 1 and ancien.commands[0][0] == "scene_invitation_open" and Panneau.ouvert(ancien) == null, "Réception sans conversationsStaff : l'ancien écran (%s)" % [ancien.commands])
	directeur.free()
	print("CONVERSATIONS_STAFF_ECRAN checks=%d failures=%d" % [checks, failures.size()])
	quit(1 if not failures.is_empty() else 0)
