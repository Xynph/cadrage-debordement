extends "helpers/recrutement_fm.gd"
## Une seule note par joueur dans tout le Recrutement (règle de Léo : jamais deux) : le même joueur porte la même lettre
## sur la Base, le Plan d'effectif et le Meilleur XV, et la même lettre que son Niveau (fiche). Réglage Étoiles respecté.
const Notation = preload("res://ui/notation_staff.gd")
const Familiarite = preload("res://ui/familiarite_poste.gd")

func marque() -> String: return "RECRUTEMENT_NOTE_UNIQUE"

func niveau_de(p: Dictionary) -> String:
	return Notation.texte_note(Notation.lettre_niveau(app.model, p, true))

func lettre_du(id: String) -> String:
	var c := node(id)
	return str(c.get_meta("lettre", "")) if c != null else "<absent>"

func joueur(id: String) -> Dictionary:
	for p: Dictionary in app.model.get("squad", []):
		if str(p.get("id", "")) == id: return p
	return {}

func scenario() -> void:
	app._navigate("Recrutement", false)
	await wait_engine()
	await attendre_lecture()
	var base := {}
	for e: Dictionary in node("BasePage").trouves:
		if bool(e.notre): base[str(e.id)] = Notation.texte_lettre(int(e.niveau))
	check(base.size() > 20, "Notre effectif dans la Base : %d joueurs" % base.size())
	await click_id("MarketTabXV")
	var hors := 0
	for n in range(1, 16):
		var carte := node("XVPoste_%d" % n)
		if carte == null: continue
		var id := str(carte.get_meta("joueur"))
		var attendu: String = niveau_de(joueur(id))
		check(lettre_du("XVNote_%d" % n) == attendu, "XV maillot %d : même lettre que le Niveau (%s, vu %s)" % [n, attendu, lettre_du("XVNote_%d" % n)])
		check(base.get(id, "?") == attendu, "XV maillot %d : même lettre que la Base (%s, Base %s)" % [n, attendu, str(base.get(id))])
	var attendus_hors := 0
	for n in range(1, 16):
		var c := node("XVPoste_%d" % n)
		if c != null and Familiarite.niveau(joueur(str(c.get_meta("joueur"))), n) < Familiarite.NATUREL: attendus_hors += 1
	check(attendus_hors > 0 and nodes("NoteHorsPoste").size() == attendus_hors, "Signal « hors poste » : %d joueurs, %d signaux" % [attendus_hors, nodes("NoteHorsPoste").size()])
	await capture("xv")
	await click_id("MarketTabPlan")
	await click_id("PlanPoste_8")
	await capture("plan")
	for n in range(1, 16):
		var nom := node("PlanNomPoste_%d" % n)
		if nom == null: continue
		var id := str(nom.get_meta("joueur"))
		var attendu: String = niveau_de(joueur(id))
		check(lettre_du("PlanNotePoste_%d" % n) == attendu, "Plan maillot %d : même lettre que le Niveau (%s, vu %s)" % [n, attendu, lettre_du("PlanNotePoste_%d" % n)])
		check(base.get(id, "?") == attendu, "Plan maillot %d : même lettre que la Base" % n)
	await click_id("PlanPoste_12")
	for rang in nodes("PlanRang_*"):
		var id := str(rang.get_meta("joueur"))
		var k := str(rang.name).get_slice("_", 1)
		var note := node("PlanRangNote_" + k)
		if note != null: check(str(note.get_meta("lettre", "")) == niveau_de(joueur(id)), "Liste du poste, rang %s : même lettre que le Niveau" % k)
	# Réglage « Étoiles » du profil : la note du Recrutement le suit (plus de lettre seule codée en dur).
	Notation.configurer("etoiles")
	app._render(false)
	await settle()
	await click_id("MarketTabXV")
	var etoiles := 0
	for n in range(1, 16):
		if node("XVNote_%d" % n) != null and lettre_du("XVNote_%d" % n).contains("étoile"): etoiles += 1
	check(etoiles >= 10, "Étoiles : le Meilleur XV montre des étoiles (%d)" % etoiles)
	Notation.configurer("lettres")
