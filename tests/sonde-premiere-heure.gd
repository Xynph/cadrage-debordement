extends SceneTree
## SONDE TEMPORAIRE : la première heure jouée au clic réel (souris) par un novice, écran par écran.
## CD_PH_CLUB=petit|grand  CD_PH_DEPART=veille|premiers-clubs  CD_PH_SORTIE=<dossier>
var app: Control
var sortie := OS.get_environment("CD_PH_SORTIE")
var cote := OS.get_environment("CD_PH_CLUB")
var depart := OS.get_environment("CD_PH_DEPART")
var n := 0
var journal: FileAccess
var essais := {}
var etape := "titre"
var matchs := 0
var jour_match := ""
var vitesse := false
var images := {}

func _initialize() -> void: call_deferred("run")
func pause(s: float) -> void: await create_timer(s).timeout

func attendre() -> float:
	var t := Time.get_ticks_msec()
	await pause(0.35)
	while Time.get_ticks_msec() - t < 240000 and (app.model.is_empty() or app.waiting or not app.queued_action.is_empty()): await process_frame
	await pause(0.75)
	return (Time.get_ticks_msec() - t) / 1000.0

func jour() -> String: return str(app.model.get("meta", {}).get("calendarToday", "")).left(10)
func direct() -> Dictionary: return app._live() if not app.model.is_empty() else {}

func texte_de(b: Node) -> String:
	var t := str(b.text).strip_edges() if "text" in b else ""
	if t.is_empty():
		var mots: Array = []
		for l: Node in b.find_children("*", "Label", true, false):
			if (l as Label).is_visible_in_tree() and not (l as Label).text.strip_edges().is_empty(): mots.append((l as Label).text.strip_edges())
		t = " / ".join(PackedStringArray(mots))
	if t.is_empty() and b is Control: t = "[" + (b as Control).tooltip_text + "]"
	return t.replace("\n", " ").left(150)

func textes() -> Array:
	var out: Array = []
	var ecran := Rect2(Vector2.ZERO, Vector2(root.size))
	for l: Node in root.find_children("*", "Label", true, false) + root.find_children("*", "RichTextLabel", true, false):
		var c := l as Control
		if not c.is_visible_in_tree() or not ecran.intersects(c.get_global_rect()): continue
		var t: String = ((l as RichTextLabel).get_parsed_text() if l is RichTextLabel else (l as Label).text).strip_edges().replace("\n", " ")
		if not t.is_empty(): out.append(t)
	return out

## Boutons que la souris atteint vraiment (rien ne les couvre), avec leur centre.
func boutons() -> Array:
	var out: Array = []
	var ecran := Rect2(Vector2.ZERO, Vector2(root.size))
	var fenetres: Array = root.find_children("*", "Window", true, false).filter(func(w: Node): return (w as Window).visible and not w is PopupMenu)
	if not fenetres.is_empty():
		for b: Node in fenetres[-1].find_children("*", "BaseButton", true, false):
			if (b as BaseButton).is_visible_in_tree() and not (b as BaseButton).disabled: out.append({"b": b, "nom": str(b.name), "t": texte_de(b), "fenetre": true})
		if not out.is_empty(): return out
	for noeud: Node in root.find_children("*", "BaseButton", true, false):
		var b := noeud as BaseButton
		if not b.is_visible_in_tree() or b.disabled: continue
		var r := b.get_global_rect()
		if r.size.x < 4 or r.size.y < 4 or not ecran.has_point(r.get_center()): continue
		var p := r.get_center()
		souris(p)
		var sous := root.gui_get_hovered_control()
		if sous == null or not (sous == b or b.is_ancestor_of(sous)): continue
		out.append({"b": b, "nom": str(b.name), "t": texte_de(b), "p": p})
	return out

func souris(p: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = p
	m.global_position = p
	root.push_input(m, true)

func clic(c: Dictionary) -> void:
	if c.has("fenetre"):
		(c.b as BaseButton).pressed.emit()
		return
	souris(c.p)
	for bas: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = bas
		e.position = c.p
		e.global_position = c.p
		root.push_input(e, true)
		await process_frame

const IGNORES := ["Creation", "ImmersiveNextDay", "Coach", "NavMenu", "SidebarToggle"]
## Ordre d'un novice : l'étape dite, puis la réponse attendue, puis le grand bouton.
const MOTIFS := [
	"^NOUVELLE CARRIÈRE", "^CreationIdentityNext\\|", "^CreationGabiDepart", "^CreationNext\\|", "^CreationStart\\|",
	"^GabiVestiaire_", "^PressAnswer_", "^PressAnswerCard", "^Press.*(Next|Continue|Suite|Valid|Close|Leave|Send|Publish)", "\\|(QUESTION SUIVANTE|PUBLIER|SORTIR|QUITTER LA SALLE)",
	"^Dilemme.*(Choix|Option|Carte)", "^Imprevu.*(Choix|Option)", "^RepriseOption_", "^RepriseDecisionStaff",
	"^ClubMeeting", "^Meeting", "^InboxClubMailReply", "^InboxReply_", "^InboxMailReply", "^ClubMailReply", "^InboxAnswer", "^InboxOpenSceneInvitation", "^SceneChoice", "^ConversationPhrase", "^Conversation(?!Phrase).*(Suite|Fin|Fermer|Quitter|Retour|Continuer)", "\\|OK$", "^Conversation.*(Choix|Reponse|Option)",
	"\\|VALIDER LE RÉSULTAT", "^TalkChoice_", "^TalkContinue", "^Talk(?!Skip|Player)", "^GabiAccueilJamais", "^LineupAutomatic", "^TacticsValidate", "^MatchKickoff", "^MatchFinishButton",
	"^ImmersiveContinue",
	"\\|.*(CONTINUER|SUIVANT|VALIDER|TERMINER|COMMENCER|REPRENDRE|COUP D.ENVOI|C.EST PARTI|FERMER|D.ACCORD|OUI|Continuer|Suivant|Valider|Terminer|Fermer|Oui|Compris|→)",
	"^Creation(Face|Past|Jersey|Diploma|Style|Origin|Specialty|Outfit)_",
	"(Reply|Option|Choix|Choice|Answer|Decision|Suivre|Staff)",
]

func signature(bs: Array) -> String:
	var noms: Array = bs.map(func(c: Dictionary): return c.nom if not c.nom.begins_with("@") else c.t)
	return str(app.route) + jour() + str(hash(str(noms) + str(textes().filter(func(t: String): return not t.contains(":")))))

func image(nom: String) -> void:
	if sortie.is_empty(): return
	await RenderingServer.frame_post_draw
	var i := root.get_texture().get_image()
	if i == null: return
	i.resize(1280, 720, Image.INTERPOLATE_LANCZOS)
	i.save_png(sortie.path_join(nom + ".png"))

func noter(d: Dictionary) -> void:
	journal.store_line(JSON.stringify(d))
	journal.flush()
	print("PH ", d.n, " ", d.get("jour", ""), " ", d.get("route", ""), " > ", d.get("nom", ""), " «", str(d.get("bouton", "")).left(70), "» ", d.get("effet", ""))

func releve(bs: Array) -> Dictionary:
	var actions: Array = app.actions_obligatoires().map(func(a: Dictionary): return str(a.type) + ":" + str(a.id)) if app._has_career() else []
	return {"n": n, "jour": jour(), "route": str(app.route), "actions": actions, "textes": textes(), "boutons": bs.map(func(c: Dictionary): return c.nom + "|" + c.t), "t": Time.get_ticks_msec() / 1000}

func choisir(bs: Array, sig: String) -> Dictionary:
	var deja: Array = essais.get(sig, [])
	# Dilemme tranché : on ferme, on ne revient pas sur son choix.
	if textes().any(func(t: String): return t.begins_with("MARGE JUSQU")):
		for c: Dictionary in bs:
			if c.t.to_lower() == "fermer": return c
	for motif: String in MOTIFS:
		var re := RegEx.create_from_string(motif)
		for c: Dictionary in bs:
			var cle: String = c.nom + "|" + c.t
			if cle in deja: continue
			if re.search(cle) != null or (motif.begins_with("^NOU") and c.t.begins_with("NOUVELLE CARRIÈRE")): return c
	return {}

func prendre_club() -> void:
	var clubs: Array = []
	for c: Dictionary in app.model.get("clubs", []) if app.model.get("clubs") is Array else []: clubs.append(c)
	var Kit: GDScript = load("res://ui/creation_options/kit.gd")
	var boutons_club: Array = boutons().filter(func(c: Dictionary): return c.nom.contains("Club") or c.nom.contains("Card"))
	print("PH CLUBS ", clubs.size(), " ", boutons_club.map(func(c: Dictionary): return c.nom + "|" + c.t))
	# Petit : le premier défi « Sauver un promu ». Grand : le club proposé d'office si son rang est 1, sinon la première ligne.
	if cote == "petit":
		for c: Dictionary in boutons():
			if c.nom == "CreationDefi_promu":
				await clic(c)
				n += 1
				noter({"n": n, "route": "Création", "nom": c.nom, "bouton": c.t, "effet": "choix du club"})
				await attendre()
				break
	if cote == "grand":
		for c: Dictionary in boutons():
			if c.nom == "CreationClub0":
				await clic(c)
				n += 1
				noter({"n": n, "route": "Création", "nom": c.nom, "bouton": c.t, "effet": "choix du club"})
				await attendre()
				break
	print("PH SELECTION ", app.management_ui.get("creation_selection", -1), " ", Kit.club_by_id(app, int(app.management_ui.get("creation_selection", -1))).get("name", ""))

func run() -> void:
	root.size = Vector2i(1920, 1080) if cote == "petit" else Vector2i(1280, 720)
	root.content_scale_size = root.size
	app = null
	journal = FileAccess.open(sortie.path_join("journal.jsonl"), FileAccess.WRITE)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await attendre()
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var debut := Time.get_ticks_msec()
	var club_pris := false
	var depart_pris := false
	var direct_depuis := 0
	while n < 330 and Time.get_ticks_msec() - debut < 1950000:
		var live := direct()
		if not live.is_empty() and not live.get("finished", false):
			if direct_depuis == 0: direct_depuis = Time.get_ticks_msec(); matchs += 1; etape = "match"
			var bs_live := boutons()
			var pousse: Dictionary = {}
			for c: Dictionary in bs_live:
				if not vitesse and c.nom == "MatchMenuVitessePlus": pousse = c
			var minute_avant := str(live.get("minute", live.get("clock", "")))
			if pousse.is_empty():
				await pause(6.0)
				if direct().is_empty() or str(direct().get("minute", direct().get("clock", ""))) != minute_avant: continue
				bs_live = boutons()
				pousse = choisir(bs_live.filter(func(c: Dictionary): return c.nom != "ImmersiveContinue"), signature(bs_live))
				if pousse.is_empty(): essais.clear(); continue
			else:
				vitesse = false if int(pousse.get("x", 0)) > 3 else vitesse
				essais["v"] = essais.get("v", []) + [1]
				if essais["v"].size() >= 4: vitesse = true
			var sig_l := signature(bs_live)
			essais[sig_l] = essais.get(sig_l, []) + [pousse.nom + "|" + pousse.t]
			n += 1
			await image("%03d" % n)
			var rl := releve(bs_live)
			await clic(pousse)
			await attendre()
			rl.nom = pousse.nom; rl.bouton = pousse.t; rl.effet = "direct " + minute_avant
			noter(rl)
			continue
		if direct_depuis > 0:
			print("PH DIRECT ", (Time.get_ticks_msec() - direct_depuis) / 1000, " s")
			direct_depuis = 0
			jour_match = jour()
		if matchs > 0 and not jour_match.is_empty() and jour() > jour_match and live.is_empty():
			# Le lendemain et le surlendemain, puis on s'arrête.
			if Time.get_unix_time_from_datetime_string(jour()) - Time.get_unix_time_from_datetime_string(jour_match) > 3 * 86400: break
		if app.route == "Création" and not club_pris and app.management_ui.get("creation_step", "") not in ["toi", "carriere"]:
			club_pris = true
			await prendre_club()
			continue
		var bs := boutons()
		if app.route == "Création" and not depart_pris and app.management_ui.get("creation_step", "") == "carriere":
			depart_pris = true
			if depart == "veille":
				for c: Dictionary in bs:
					if c.t.contains("Pars la veille"):
						await clic(c)
						n += 1
						noter({"n": n, "route": "Création", "nom": c.nom, "bouton": c.t, "effet": "conseil de Gabi suivi"})
						await attendre()
				continue
		if app.route == "Création" and str(app.management_ui.get("creation_step", "")) == "toi":
			var vides: Array = root.find_children("*", "LineEdit", true, false).filter(func(x: Node): return (x as LineEdit).is_visible_in_tree() and (x as LineEdit).accessibility_name in ["Prénom", "Nom"] and (x as LineEdit).text.is_empty())
			if not vides.is_empty():
				await image("000-manque")
				for champ: LineEdit in vides:
					n += 1
					champ.text = "Camille" if champ.accessibility_name == "Prénom" else "Morel"
					champ.text_changed.emit(champ.text)
					noter({"n": n, "route": "Création", "nom": str(champ.name), "bouton": champ.accessibility_name, "effet": "saisie"})
				await attendre()
				continue
		var sig := signature(bs)
		var c := choisir(bs, sig)
		n += 1
		await image("%03d" % n)
		var r := releve(bs)
		if c.is_empty():
			r.effet = "BLOQUE : plus rien à essayer"
			noter(r)
			if essais.has("reset" + sig): break
			essais.erase(sig)
			essais["reset" + sig] = [1]
			continue
		essais[sig] = essais.get(sig, []) + [c.nom + "|" + c.t]
		r.nom = c.nom
		r.bouton = c.t
		var avant := jour()
		await clic(c)
		r.attente = await attendre()
		var apres := boutons()
		r.effet = ("jour %s" % jour()) if jour() != avant else ("SANS EFFET" if signature(apres) == sig else "")
		noter(r)
		if c.nom == "MatchKickoff": break
	print("PH FIN n=", n, " jour=", jour(), " matchs=", matchs, " duree=", (Time.get_ticks_msec() - debut) / 1000)
	app.closing = true
	app.bridge.stop()
	quit(0)
