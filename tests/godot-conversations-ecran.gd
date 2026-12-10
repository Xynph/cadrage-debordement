extends SceneTree
## Écran de conversation (lot 2, forme F) : le panneau de droite s'ouvre pour un joueur qui a un sujet, les bulles
## arrivent dans l'ordre, un clic sur une pilule envoie la commande sans confirmation, aucun chiffre d'effet n'apparaît,
## la scène est obligatoire (avance bloquée, clavier avalé, Échap muet) jusqu'à la fin, puis bilan en tendances et bouton
## « Fermer » ; un jeu rechargé en pleine conversation retrouve l'entretien.
const Panneau = preload("res://ui/conversation_panneau.gd")
const Obligatoire = preload("res://ui/action_obligatoire.gd")
const Discussion = preload("res://ui/discussion_joueur.gd")
var checks := 0
var failures: Array[String] = []

class Hote extends Control:
	var model: Dictionary = {}
	var management_ui: Dictionary = {}
	var waiting := false
	var commands: Array = []
	var touches: Array = []
	func _command(nom: String, charge: Dictionary) -> bool:
		commands.append([nom, charge])
		waiting = true
		return true
	func _unhandled_key_input(event: InputEvent) -> void:
		touches.append((event as InputEventKey).keycode)

## Lot 5 : hôte de la Réception (les boutons du courrier lisent la couleur d'accent de l'application).
class HoteRecu extends Hote:
	var accent := Color("d4e35c")

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)
func settle() -> void:
	for frame in 5: await process_frame

func phrases(n: int) -> Array:
	var l := [{"id": "tj.ecoute", "texte": "Je t’écoute. Qu’est-ce qui te pèse le plus ?", "nature": "ecoute"},
		{"id": "tj.franc", "texte": "Bowker est devant toi. Pour l’instant, c’est mérité.", "nature": "franchise"},
		{"id": "tj.promesse", "texte": "Tu auras ta chance dans les trois prochains matchs.", "nature": "promesse", "promesse": true}]
	if n >= 1: l = [{"id": "tj.exig", "texte": "Ce qui te manque, c’est la défense en premier rideau.", "nature": "exigence"},
		{"id": "tj.soutien", "texte": "T’as raison. J’aurais dû venir te le dire plus tôt.", "nature": "soutien"},
		{"id": "tj.fin", "texte": "On en reparle dans quinze jours.", "nature": "conclure"}]
	return l

func courante(n: int, fini: bool = false) -> Dictionary:
	var fil: Array = [{"qui": "lui", "texte": "Merci de me recevoir, coach. Je joue trop peu.", "geste": "assis au bord de la chaise"}]
	if n >= 1:
		fil.append({"qui": "toi", "texte": "Je t’écoute. Qu’est-ce qui te pèse le plus ?", "nature": "ecoute"})
		fil.append({"qui": "lui", "texte": "C’est pas que les minutes. Personne me dit ce qui va pas.", "geste": "baisse les yeux"})
	if n >= 2:
		fil.append({"qui": "toi", "texte": "On en reparle dans quinze jours.", "nature": "conclure"})
		fil.append({"qui": "lui", "texte": "Quinze jours. Je note. Merci, coach."})
	var c := {"id": "1:3:p0", "playerId": "p0", "nom": "Edward BREWER", "sujet": "temps_jeu", "titre": "Temps de jeu", "echange": n, "attitudeAvant": 1,
		"attitude": 2 if n >= 1 else 1, "caractere": "", "fil": fil, "phrases": [] if fini else phrases(n), "fini": fini, "issue": ""}
	if fini:
		c.merge({"issue": "conclue", "attitude": 3, "caractere": "Ambitieux", "bilan": {"satisfaction": "▲"}}, true)
	return c

func modele(c: Variant) -> Dictionary:
	var squad: Array = []
	for i in 6:
		squad.append({"id": "p%d" % i, "name": ["Edward BREWER", "Shaun BOWKER", "Kai ANDERSEN", "Loris VARNEL", "Mateo ROSSI", "Ian CLARK"][i], "pos": "Centre", "age": 24 + i, "rating": 57 if i == 0 else 73 - i,
			"injury": 0, "portraitIndex": i, "flagCode": "gb-eng", "shirtNumber": 23 if i == 0 else null, "tempsJeu": {"juges": 8, "moyenne": 11, "joues": 2, "role": "rotation"} if i == 0 else {}})
	return {"squad": squad, "club": {"name": "Alder Fen XV"}, "next": {"home": {"name": "Alder Fen XV"}, "away": {"name": "Trentwood Archers"}},
		"clubLife": {"relationships": {"context": {"season": 1, "week": 3, "club": 29}},
			"conversations": {"version": 1, "sujets": [{"playerId": "p0", "sujet": "temps_jeu"}], "courante": c}}}

func textes(noeud: Node) -> Array[String]:
	var l: Array[String] = []
	for n: Node in noeud.find_children("*", "Label", true, false): l.append((n as Label).text)
	return l

func run() -> void:
	root.size = Vector2i(1920, 1080)
	var hote := Hote.new()
	hote.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(hote)
	hote.model = modele(null)
	# Témoin : sans panneau, une touche atteint bien la coque (sinon « clavier avalé » ne prouverait rien).
	var temoin := InputEventKey.new()
	temoin.pressed = true; temoin.keycode = KEY_J; temoin.physical_keycode = KEY_J
	Input.parse_input_event(temoin)
	await process_frame
	await process_frame
	check(hote.touches == [KEY_J], "Témoin : la touche atteint la coque hors conversation (%s)" % [hote.touches])
	hote.touches.clear()
	# Entrée : la carte n'existe que pour un joueur qui a un sujet.
	var carte := Panneau.carte(hote, {"id": "p0"})
	check(carte != null and Panneau.carte(hote, {"id": "p3"}) == null, "Carte « Le recevoir » seulement pour un joueur avec sujet")
	hote.add_child(carte); await settle()
	check(Obligatoire.en_attente(hote.model).is_empty(), "Rien d'obligatoire avant l'ouverture")
	var ouvrir_bouton := hote.find_child("ConversationOuvrir", true, false) as Button
	check(ouvrir_bouton != null and not ouvrir_bouton.disabled, "Carte cliquable")
	ouvrir_bouton.pressed.emit(); await settle()
	check(not hote.commands.is_empty() and hote.commands.back()[0] == "conversation_ouvrir" and hote.commands.back()[1].get("playerId") == "p0" and hote.commands.back()[1].get("sujet") == "temps_jeu"
		and hote.commands.back()[1].get("context") == {"season": 1, "week": 3, "club": 29}, "Un clic envoie conversation_ouvrir : %s" % [hote.commands])
	check(Panneau.ouvert(hote) != null, "Le panneau s'ouvre tout de suite")
	# Réponse du moteur : l'ouverture, trois pilules.
	hote.waiting = false
	hote.model = modele(courante(0)); await settle()
	var ecran: Control = Panneau.ouvert(hote)
	check(ecran != null and ecran.find_child("ConversationEcranPanneau", true, false) != null, "Panneau de droite")
	var panneau := ecran.find_child("ConversationEcranPanneau", true, false) as Control
	var fenetre := hote.get_viewport_rect().size
	check(panneau != null and panneau.size.x > fenetre.x * 0.6 and absf(panneau.position.x + panneau.size.x - fenetre.x) < 2 and ecran.find_child("ConversationDossier", true, false) != null and ecran.find_child("ConversationEchange", true, false) != null and (ecran.find_child("ConversationDossier", true, false) as Control).global_position.x < (ecran.find_child("ConversationEchange", true, false) as Control).global_position.x and absf(panneau.size.y - fenetre.y) < 2, "Le fil : dossier à gauche, conversation à droite, pleine hauteur : %s %s" % [panneau.position, panneau.size])
	for nom: String in ["ConversationBandeau", "ConversationPoints", "ConversationFiche", "ConversationSujet", "ConversationNom", "ConversationNote", "ConversationAttitude", "ConversationCaractere",
			"ConversationFaitMinutes", "ConversationFaitEntrees", "ConversationFaitProchain", "ConversationFaitDevant", "ConversationBulleLui0"]:
		check(ecran.find_child(nom, true, false) != null, "Présent : " + nom)
	check(ecran.find_children("ConversationPoint?", "ColorRect", true, false).size() == 4, "Quatre points de progression")
	check(textes(ecran.find_child("ConversationCaractere", true, false)).has("Caractère ?"), "Caractère encore à découvrir")
	check(textes(ecran.find_child("ConversationSujet", true, false))[0].contains("TEMPS DE JEU"), "Pastille du sujet")
	check(textes(ecran.find_child("ConversationNom", true, false).get_parent()).has("BREWER"), "Nom de famille en titre")
	var note_niv := ecran.find_child("ConversationNote", true, false)
	check(note_niv != null and str(note_niv.get_meta("lettre", "")).length() > 0 and not str(note_niv.get_meta("lettre", "")).is_valid_int(), "Niveau du joueur en lettre")
	check(ecran.find_children("*", "Label", true, false).all(func(l: Label): return not (l.text.is_valid_int() and int(l.text) >= 15 and int(l.text) <= 99 and l.name != "ConversationNumero")), "Aucun chiffre de Niveau dans le panneau (joueur ni concurrent)")
	var pilules := ecran.find_children("ConversationPhrase_*", "Button", true, false)
	check(pilules.size() == 3 and pilules.all(func(b: Button): return not b.disabled), "Trois pilules actives")
	for b: Button in ecran.find_children("*", "Button", true, false):
		check(not b.text.to_lower().contains("valider") and not b.text.to_lower().contains("confirmer"), "Aucun bouton Valider ni Confirmer")
	check(textes(ecran.find_child("ConversationPilules", true, false)).any(func(t: String): return t.ends_with("PROMETTRE")) and textes(ecran).any(func(t: String): return t.ends_with("CONTREDIRE")) and textes(ecran).any(func(t: String): return t.ends_with("ÉCOUTER")), "Étiquettes de nature : %s" % [textes(ecran.find_child("ConversationPilules", true, false))])
	# Scène obligatoire : l'avance est bloquée tant que l'entretien n'est pas fini.
	var attente := Obligatoire.en_attente(hote.model)
	check(attente.size() == 1 and attente[0].ouvrir == "conversation", "Entretien commencé : action obligatoire")
	# Clavier avalé : Ctrl+J, Espace sans focus, 9, Échap n'atteignent pas la coque ; Échap ne ferme pas.
	hote.touches.clear()
	for code: int in [KEY_J, KEY_9, KEY_ESCAPE]:
		var ev := InputEventKey.new()
		ev.pressed = true; ev.keycode = code as Key; ev.physical_keycode = code as Key; ev.ctrl_pressed = code == KEY_J
		Input.parse_input_event(ev)
		await process_frame
	check(hote.touches.is_empty(), "Clavier avalé pendant l'entretien : %s" % [hote.touches])
	check(Panneau.ouvert(hote) != null, "Échap ne ferme pas avant la fin")
	# Clic sur une pilule : la phrase part tout de suite, apparaît dans le fil, les pilules se figent.
	hote.commands.clear()
	var premiere := ecran.find_child("ConversationPhrase_tj_ecoute", true, false) as Button
	premiere.pressed.emit(); await settle()
	check(not hote.commands.is_empty() and hote.commands.back()[0] == "conversation_dire" and hote.commands.back()[1].get("phrase") == "tj.ecoute" and hote.commands.back()[1].get("id") == "1:3:p0",
		"Un clic envoie conversation_dire : %s" % [hote.commands])
	ecran = Panneau.ouvert(hote)
	check(ecran.find_child("ConversationBulleToi1", true, false) != null, "Sa phrase apparaît aussitôt dans le fil")
	check(ecran.find_children("ConversationPhrase_*", "Button", true, false).all(func(b: Button): return b.disabled), "Pilules figées pendant l'envoi")
	var avant := hote.commands.size()
	(ecran.find_child("ConversationPhrase_tj_franc", true, false) as Button).pressed.emit()
	check(hote.commands.size() == avant, "Pas de double envoi")
	# Réponse du moteur : ses mots, de nouvelles pilules, les bulles dans l'ordre.
	hote.waiting = false
	hote.model = modele(courante(1)); await settle()
	ecran = Panneau.ouvert(hote)
	var ordre: Array[String] = []
	for n: Node in ecran.find_child("ConversationFilListe", true, false).get_children(): ordre.append(n.name)
	check(ordre == ["ConversationBulleLui0", "ConversationBulleToi1", "ConversationBulleLui2"], "Bulles dans l'ordre : %s" % [ordre])
	check(ecran.find_child("ConversationBulleLui0Geste", true, false) != null and (ecran.find_child("ConversationBulleLui0Geste", true, false) as Label).text == "assis au bord de la chaise", "Geste en italique sous sa réplique")
	pilules = ecran.find_children("ConversationPhrase_*", "Button", true, false)
	check(pilules.size() == 3 and pilules.all(func(b: Button): return not b.disabled) and ecran.find_child("ConversationPhrase_tj_fin", true, false) != null, "Trois nouvelles pilules actives dont la conclusion")
	check(ecran.find_children("ConversationPoint?", "ColorRect", true, false).filter(func(r: ColorRect): return r.color.a > .9).size() == 1, "Un point plein après un échange")
	# Conclusion : réplique finale, bilan en tendances, bouton Fermer.
	hote.commands.clear()
	(ecran.find_child("ConversationPhrase_tj_fin", true, false) as Button).pressed.emit(); await settle()
	check(hote.commands.back()[1].get("phrase") == "tj.fin", "Conclusion envoyée d'un clic")
	hote.waiting = false
	hote.model = modele(courante(2, true)); await settle()
	ecran = Panneau.ouvert(hote)
	check(ecran != null and ecran.find_children("ConversationPhrase_*", "Button", true, false).is_empty(), "Entretien fini : plus de pilule")
	for nom: String in ["ConversationBulleLui4", "ConversationBilan", "ConversationIssue", "ConversationTendance", "ConversationAttitudeBilan", "ConversationFermer"]:
		check(ecran.find_child(nom, true, false) != null, "Fin : " + nom)
	check(textes(ecran.find_child("ConversationTendance", true, false)).any(func(t: String): return t.contains("▲")), "Bilan en tendance ▲")
	check(textes(ecran.find_child("ConversationCaractere", true, false)).has("Ambitieux"), "Caractère découvert à la fin")
	check(Obligatoire.en_attente(hote.model).is_empty(), "Entretien fini : l'avance est rendue")
	# Aucun chiffre d'effet nulle part : ni « +N », ni « −N », ni « point ».
	var sans_chiffre := RegEx.create_from_string("[+−]\\s?\\d|\\bpoints?\\b|\\d\\s?pts")
	for t: String in textes(ecran): check(sans_chiffre.search(t) == null, "Aucun chiffre d'effet : « %s »" % t)
	for n: Node in ecran.find_children("ConversationBulleToi*Texte", "Label", true, false): check(not RegEx.create_from_string("\\d").search((n as Label).text), "Nos phrases sans chiffre")
	# Fermer rend la main (Échap aussi une fois fini).
	(ecran.find_child("ConversationFermer", true, false) as Button).pressed.emit(); await settle()
	check(Panneau.ouvert(hote) == null and not hote.management_ui.has("conversation"), "Fermer ferme le panneau")
	# Échap ferme une fois l'entretien fini.
	Panneau.ouvrir(hote); await settle()
	check(Panneau.ouvert(hote) != null, "Entretien fini : le panneau se rouvre")
	var echap := InputEventKey.new()
	echap.pressed = true; echap.keycode = KEY_ESCAPE; echap.physical_keycode = KEY_ESCAPE
	Input.parse_input_event(echap)
	await settle()
	check(Panneau.ouvert(hote) == null, "Échap ferme l'entretien fini")
	# Rechargement en pleine conversation : l'entretien commencé est rendu tel que le moteur l'a gardé.
	var neuf := Hote.new()
	neuf.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(neuf)
	neuf.model = modele(courante(1)); await settle()
	check(Obligatoire.en_attente(neuf.model).size() == 1, "Rechargé : l'action obligatoire revient")
	check(Obligatoire.ouvrir(neuf, neuf.model) and Panneau.ouvert(neuf) != null, "« Action à faire » rouvre le panneau")
	await settle()
	var rouvert: Control = Panneau.ouvert(neuf)
	var ordre2: Array[String] = []
	for n: Node in rouvert.find_child("ConversationFilListe", true, false).get_children(): ordre2.append(n.name)
	check(ordre2 == ["ConversationBulleLui0", "ConversationBulleToi1", "ConversationBulleLui2"] and rouvert.find_children("ConversationPhrase_*", "Button", true, false).size() == 3, "Même fil et mêmes pilules après rechargement")
	# Autre semaine : plus de conversation, le panneau se retire.
	neuf.model = modele(null); await settle()
	check(Panneau.ouvert(neuf) == null, "Plus d'entretien : le panneau se retire")
	# Lot 3 : « Discuter » sur le même écran. Un joueur sans sujet demandé a un sujet de discussion voulu par le manager ; la carte
	# « Discuter » envoie conversation_ouvrir sur ce sujet et ouvre le panneau (« TU L'AS FAIT VENIR »), éloge comprise.
	var discu := Hote.new()
	discu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(discu)
	discu.model = modele(null)
	discu.model.clubLife.conversations["discussions"] = [{"playerId": "p1", "sujet": "en_forme"}, {"playerId": "p2", "sujet": "blesse"}]
	check(Panneau.sujet_discuter(discu.model, "p1") == "en_forme" and Panneau.sujet_discuter(discu.model, "p4") == "", "Sujet de discussion lu du moteur")
	var carte_discuter := Discussion.bouton(discu, {"id": "p1"})
	discu.add_child(carte_discuter); await settle()
	var bouton_discuter := discu.find_child("DiscussionOuvrir", true, false) as Button
	check(bouton_discuter != null and not bouton_discuter.disabled, "Carte « Discuter » cliquable")
	bouton_discuter.pressed.emit(); await settle()
	check(not discu.commands.is_empty() and discu.commands.back()[0] == "conversation_ouvrir" and discu.commands.back()[1].get("playerId") == "p1" and discu.commands.back()[1].get("sujet") == "en_forme",
		"« Discuter » envoie conversation_ouvrir sur le sujet du joueur : %s" % [discu.commands])
	check(Panneau.ouvert(discu) != null and discu.find_child("DiscussionFenetre", true, false) == null, "Le même panneau s'ouvre, pas l'ancienne petite fenêtre")
	var c_discu := {"id": "1:3:p1", "playerId": "p1", "nom": "Shaun BOWKER", "sujet": "en_forme", "titre": "Forme", "echange": 0, "attitudeAvant": 3, "attitude": 3, "caractere": "",
		"fil": [{"qui": "lui", "texte": "Coach ? Tu voulais me voir ?"}], "fini": false, "issue": "",
		"phrases": [{"id": "ef.eloge", "texte": "Tu as été énorme ces dernières semaines.", "nature": "eloge"}, {"id": "ef.exigence", "texte": "Ne te relâche pas maintenant.", "nature": "exigence"}, {"id": "ef.fin", "texte": "Continue comme ça.", "nature": "conclure"}]}
	discu.waiting = false
	discu.model = modele(c_discu); await settle()
	var ecran_discu: Control = Panneau.ouvert(discu)
	var sujet_pastille: Node = ecran_discu.find_child("ConversationSujet", true, false)
	check(sujet_pastille != null and textes(sujet_pastille)[0].contains("FORME") and textes(sujet_pastille)[0].contains("FAIT VENIR") and not textes(sujet_pastille)[0].contains("DEMANDÉ"), "Pastille « TU L'AS FAIT VENIR » pour un sujet voulu par le manager")
	check(ecran_discu.find_child("ConversationPhrase_ef_eloge", true, false) != null and textes(ecran_discu).any(func(t: String): return t.ends_with("VALORISER")), "Pilule d'éloge avec son étiquette")
	# Une discussion déjà ouverte avec ce joueur : « Discuter » la rouvre (aucune nouvelle commande).
	Panneau.fermer(discu); await settle()
	discu.commands.clear()
	Panneau.discuter(discu, "p1"); await settle()
	check(discu.commands.is_empty() and Panneau.ouvert(discu) != null, "« Discuter » rouvre la conversation en cours sans commande")
	# Sans aucune donnée de conversation (ancienne partie, discussion tenue avec l'ancienne commande) : l'ancienne petite fenêtre.
	Panneau.fermer(discu)
	discu.model = modele(null); discu.model.clubLife.conversations = {}
	check(Panneau.sujet_discuter(discu.model, "p1") == "" and Panneau.sujet_de(discu.model, "p1") == "", "Pas de sujet sans projection")
	# Le fil : une invitation de la Réception (prise de fonctions) se tient dans le panneau, avec son titre, sans autre écran.
	discu.model = modele(null)
	discu.model.clubLife.conversations["invitations"] = [{"invitation": "scene:1:3:29:1", "playerId": "p2", "sujet": "normal", "titre": "Prise de fonctions"}]
	discu.commands.clear()
	check(not Panneau.parler_invitation(discu, "scene:inconnue"), "Invitation inconnue : le fil ne la tient pas")
	check(Panneau.parler_invitation(discu, "scene:1:3:29:1"), "Invitation tenue dans le fil")
	await settle()
	check(not discu.commands.is_empty() and discu.commands.back()[0] == "conversation_ouvrir" and discu.commands.back()[1].get("invitation") == "scene:1:3:29:1" and discu.commands.back()[1].get("playerId") == "p2",
		"L'invitation part avec conversation_ouvrir : %s" % [discu.commands])
	check(Panneau.ouvert(discu) != null and textes(Panneau.ouvert(discu)).any(func(t: String): return t.to_upper().contains("PRISE DE FONCTIONS")), "Titre « Prise de fonctions » en attendant le moteur : %s" % [textes(Panneau.ouvert(discu)) if Panneau.ouvert(discu) != null else []])
	Panneau.fermer(discu)
	await reception_courrier()
	print("CONVERSATIONS_ECRAN checks=%d failures=%d" % [checks, failures.size()])
	quit(1 if not failures.is_empty() else 0)

## Lot 5 : courrier du club où il demande à te voir (Réception). Un courrier cadre_rdv : bouton « Le recevoir » à côté de
## l'ouverture de l'écran, qui envoie conversation_ouvrir avec le courrier et ouvre le même panneau (« IL A DEMANDÉ À TE VOIR ») ;
## l'ancienne réponse « Le recevoir tout de suite » quitte les tuiles. Repli : entretien impossible ou ancienne partie, pas de
## bouton et les anciennes réponses intactes ; entretien commencé : « Reprendre l'entretien ».
func courrier_cadre() -> Dictionary:
	return {"id": "mail-7", "type": "cadre_rdv", "status": "nouveau", "ecran": "Vestiaire", "joueur": "p3", "choice": null, "sujet": "Un mot des cadres", "corps": "Le groupe cogite.",
		"expediteur": "Loris VARNEL", "categorie": "vestiaire", "reponses": [
			{"id": "recevoir", "libelle": "Le recevoir tout de suite", "effets": "", "disponible": true, "raison": "", "ouvrir": false, "genre": "groupe"},
			{"id": "groupe", "libelle": "Le laisser parler au groupe", "effets": "", "disponible": true, "raison": "", "ouvrir": false, "genre": "groupe"},
			{"id": "plus_tard", "libelle": "Plus tard", "effets": "", "disponible": true, "raison": "", "ouvrir": false, "genre": "refus"}]}

func carte_courrier(hote: Control) -> Panel:
	var message: Dictionary = load("res://ui/club_mail.gd").messages(hote.model)[0]
	var carte := Panel.new()
	hote.add_child(carte)
	load("res://ui/immersive08/reception_reponses.gd")._actions(carte, hote, {}, message, 0)
	return carte

func reception_courrier() -> void:
	var ClubMail = load("res://ui/club_mail.gd")
	var recu := HoteRecu.new()
	recu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(recu)
	recu.model = modele(null)
	recu.model.clubLife.conversations["courriers"] = [{"mailId": "mail-7", "playerId": "p3", "sujet": "cadre"}]
	recu.model.clubLife["clubMail"] = {"mails": [courrier_cadre()], "reponses": {}}
	check(Panneau.courrier(recu.model, "mail-7") == {"mailId": "mail-7", "playerId": "p3", "sujet": "cadre"} and Panneau.courrier(recu.model, "mail-8").is_empty(), "Courrier qu'on peut recevoir lu du moteur")
	var ids: Array = ClubMail.messages(recu.model)[0].club_mail.reponses.map(func(o: Dictionary): return o.id)
	check(ids == ["groupe", "plus_tard"], "« Le recevoir tout de suite » remplacé par l'entretien : %s" % [ids])
	var carte := carte_courrier(recu)
	var bouton := carte.find_child("InboxClubMailRecevoir", true, false) as Button
	check(bouton != null and not bouton.disabled and bouton.text.contains("Le recevoir") and carte.find_child("InboxClubMailOpen", true, false) != null, "Réception : bouton « Le recevoir » à côté de l'écran du courrier")
	if bouton != null:
		bouton.pressed.emit(); await settle()
	check(not recu.commands.is_empty() and recu.commands.back()[0] == "conversation_ouvrir" and recu.commands.back()[1].get("courrier") == "mail-7" and recu.commands.back()[1].get("sujet") == "cadre"
		and recu.commands.back()[1].get("playerId") == "p3" and recu.commands.back()[1].get("context") == {"season": 1, "week": 3, "club": 29}, "Un clic envoie conversation_ouvrir avec le courrier : %s" % [recu.commands])
	check(Panneau.ouvert(recu) != null, "Le même panneau de droite s'ouvre")
	var attente: Control = Panneau.ouvert(recu)
	var pastille_attente: Node = attente.find_child("ConversationSujet", true, false) if attente != null else null
	check(pastille_attente != null and textes(pastille_attente)[0].contains("DEMANDÉ"), "Dès le clic : « IL A DEMANDÉ À TE VOIR »")
	# Réponse du moteur : l'entretien du cadre, ouvert par son courrier.
	recu.waiting = false
	var c := {"id": "1:3:p3", "playerId": "p3", "nom": "Loris VARNEL", "sujet": "cadre", "titre": "Mot des cadres", "courrier": "mail-7", "echange": 0, "attitudeAvant": 3, "attitude": 3, "caractere": "",
		"fil": [{"qui": "lui", "texte": "Coach, je viens au nom du groupe. Ça cogite au vestiaire depuis ces défaites.", "geste": "s’assoit face à toi"}], "fini": false, "issue": "",
		"phrases": [{"id": "cad.ecoute", "texte": "Je t’écoute. Qu’est-ce qui se dit dans le vestiaire ?", "nature": "ecoute"}, {"id": "cad.collectif_ensemble", "texte": "On s’en sortira ensemble, les anciens en tête.", "nature": "collectif"},
			{"id": "cad.franchise_responsabilite", "texte": "La série, je la porte. Mais chacun doit se regarder aussi.", "nature": "franchise"}]}
	recu.model.clubLife.conversations["courante"] = c
	recu.model.clubLife.conversations["courriers"] = []
	await settle()
	var ecran: Control = Panneau.ouvert(recu)
	var pastille: Node = ecran.find_child("ConversationSujet", true, false) if ecran != null else null
	check(pastille != null and textes(pastille)[0].contains("MOT DES CADRES") and textes(pastille)[0].contains("IL A DEMANDÉ À TE VOIR"), "Pastille « MOT DES CADRES · IL A DEMANDÉ À TE VOIR » : %s" % [textes(pastille) if pastille != null else []])
	check(ecran != null and ecran.find_children("ConversationPhrase_*", "Button", true, false).size() == 3, "Trois pilules sur le cadre")
	var note := ecran.find_child("ConversationNote", true, false) if ecran != null else null
	check(note != null and not str(note.get_meta("lettre", "")).is_valid_int(), "Niveau du cadre en lettre")
	check(Obligatoire.en_attente(recu.model).size() == 1, "Scène obligatoire tant que l'entretien n'est pas fini")
	# Entretien commencé : la Réception propose de le reprendre (aucune nouvelle ouverture).
	Panneau.fermer(recu)
	var reprise := carte_courrier(recu)
	var bouton_reprise := reprise.find_child("InboxClubMailRecevoir", true, false) as Button
	check(bouton_reprise != null and bouton_reprise.text.contains("Reprendre"), "Entretien commencé : « Reprendre l'entretien »")
	recu.commands.clear()
	if bouton_reprise != null:
		bouton_reprise.pressed.emit(); await settle()
	check(recu.commands.is_empty() and Panneau.ouvert(recu) != null, "Reprendre rouvre le panneau sans commande")
	Panneau.fermer(recu)
	# Repli : entretien impossible cette semaine -> pas de bouton, anciennes réponses intactes.
	var repli := HoteRecu.new()
	root.add_child(repli)
	repli.model = modele(null)
	repli.model.clubLife.conversations["courriers"] = []
	repli.model.clubLife["clubMail"] = {"mails": [courrier_cadre()], "reponses": {}}
	var carte_repli := carte_courrier(repli)
	check(carte_repli.find_child("InboxClubMailRecevoir", true, false) == null and carte_repli.find_child("InboxClubMailOpen", true, false) != null, "Entretien impossible : pas de bouton « Le recevoir »")
	check(ClubMail.messages(repli.model)[0].club_mail.reponses.size() == 3, "Entretien impossible : les trois anciennes réponses restent")
	# Ancienne partie (aucune donnée de conversation) : rien ne casse, anciennes réponses.
	var vieux := HoteRecu.new()
	root.add_child(vieux)
	vieux.model = {"squad": [], "clubLife": {"clubMail": {"mails": [courrier_cadre()], "reponses": {}}}}
	var carte_vieux := carte_courrier(vieux)
	check(carte_vieux.find_child("InboxClubMailRecevoir", true, false) == null and ClubMail.messages(vieux.model)[0].club_mail.reponses.size() == 3, "Ancienne partie : pas de bouton, anciennes réponses")
	# Promesse rompue : un seul choix « en tête à tête » ; « S'expliquer en tête à tête » quitte les tuiles quand l'entretien est
	# possible (une bonne fin la donne), et reste sinon.
	var rompue := {"id": "mail-9", "type": "promesse_rompue", "status": "nouveau", "ecran": "Vestiaire", "joueur": "p3", "choice": null, "sujet": "Tu m'avais promis", "corps": "Parole non tenue.",
		"expediteur": "Loris VARNEL", "categorie": "vestiaire", "reponses": [
			{"id": "expliquer", "libelle": "S'expliquer en tête à tête", "effets": "", "disponible": true, "raison": "", "ouvrir": false, "genre": "joueur"},
			{"id": "assumer", "libelle": "Assumer ton choix", "effets": "", "disponible": true, "raison": "", "ouvrir": false, "genre": "refus"}]}
	repli.model.clubLife["clubMail"] = {"mails": [rompue], "reponses": {}}
	check(ClubMail.messages(repli.model)[0].club_mail.reponses.size() == 2, "Promesse rompue sans entretien possible : les deux anciennes réponses")
	repli.model.clubLife.conversations["courriers"] = [{"mailId": "mail-9", "playerId": "p3", "sujet": "temps_jeu"}]
	var ids_rompue: Array = ClubMail.messages(repli.model)[0].club_mail.reponses.map(func(o: Dictionary): return o.id)
	check(ids_rompue == ["assumer"], "Promesse rompue : un seul choix en tête à tête : %s" % [ids_rompue])
	var carte_rompue := carte_courrier(repli)
	check(carte_rompue.find_child("InboxClubMailRecevoir", true, false) != null, "Promesse rompue : bouton « Le recevoir »")
