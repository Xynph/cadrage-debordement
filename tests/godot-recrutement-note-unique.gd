extends "helpers/recrutement_fm.gd"
## Une seule note par joueur dans tout le Recrutement (règle de Léo : jamais deux) : le même joueur porte la même lettre
## sur la Base, le Plan d'effectif et le Meilleur XV, et la même lettre que son Niveau (fiche). Réglage Étoiles respecté.
const Notation = preload("res://ui/notation_staff.gd")
const Familiarite = preload("res://ui/familiarite_poste.gd")
const Maillots = preload("res://ui/immersive08/club_sheet_canvas.gd")
const Effectif = preload("res://ui/squad_views_socle.gd")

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
	var titre_poste := node("PlanEffectifPoste") as Label
	check(titre_poste != null and titre_poste.text == "TROISIÈME LIGNE CENTRE", "Titre de la liste : le nom du poste, pas le numéro (%s)" % (titre_poste.text if titre_poste != null else "<absent>"))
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
	await petit_ecran()

## En 1280×720 et 1920×1080 (retours du 22/12/2026) : le rond « hors poste » ne touche jamais la lettre ni les étoiles,
## la liste d'un poste n'en porte pas, les étoiles font au moins 10 px et gardent une marge dans les cartes.
func petit_ecran() -> void:
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		resolution = taille
		root.size = taille
		DisplayServer.window_set_size(taille)
		await settle(20)
		for reglage: String in ["lettres", "etoiles"]:
			Notation.configurer(reglage)
			app._render(false)
			await settle()
			for onglet: String in ["MarketTabBase", "MarketTabXV", "MarketTabPlan"]:
				await click_id(onglet)
				if onglet == "MarketTabBase": await attendre_lecture()
				if onglet == "MarketTabPlan": await click_id("PlanPoste_8")
				var vue := "%s en %s à %d" % [onglet.trim_prefix("MarketTab"), reglage, taille.y]
				await capture("%s-%s" % [onglet.trim_prefix("MarketTab").to_lower(), reglage])
				ronds_libres(vue)
				if onglet != "MarketTabBase": ronds_numerotes(vue)
				if onglet == "MarketTabPlan":
					var liste := node("PlanEffectifLignes")
					check(liste != null and liste.find_children("NoteHorsPoste*", "", true, false).is_empty(), vue + " : aucun rond dans la liste du poste")
					colonne_poste(vue)
				if reglage == "etoiles": etoiles_lisibles(vue)
	Notation.configurer("lettres")

## Liste du poste : une colonne « Poste » (maillot naturel) sur chaque ligne notée, et des noms entiers.
func colonne_poste(vue: String) -> void:
	var fautes: Array[String] = []
	for ligne: Control in nodes("PlanRang_*"):
		var k := str(ligne.name).get_slice("_", 1)
		if node("PlanRangNote_" + k) != null:
			var poste := node("PlanRangPoste_" + k) as Label
			if poste == null or not nom_du_poste(poste.text, joueur_ou_espoir(str(ligne.get_meta("joueur")))): fautes.append("poste %s « %s »" % [k, poste.text if poste else ""])
			elif not entier(poste) or poste.get_global_rect().intersects(encre(node("PlanRangNote_" + k))): fautes.append("poste rogné " + k)
		var nom := node("PlanRangNom_" + k) as Label
		if nom == null or nom.get_theme_font("font").get_string_size(nom.text, HORIZONTAL_ALIGNMENT_LEFT, -1, nom.get_theme_font_size("font_size")).x > nom.size.x + 1.0:
			fautes.append("nom coupé " + k)
	check(not nodes("PlanRang_*").is_empty() and fautes.is_empty(), "%s : colonne Poste et noms entiers %s" % [vue, str(fautes.slice(0, 6))])

## Le nom (entier ou abrégé de l'Effectif) du poste principal, jamais un numéro de maillot.
func nom_du_poste(texte: String, p: Dictionary) -> bool:
	var n := Familiarite.principal(p)
	if n < 1 or texte.is_valid_int(): return false
	var maillot := str(Maillots.JERSEYS[n - 1])
	return texte in [Effectif.position_label(maillot), Effectif.position_label(maillot, true)]

func entier(l: Label) -> bool:
	return l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x <= l.size.x + 1.0

func joueur_ou_espoir(id: String) -> Dictionary:
	var p := joueur(id)
	if not p.is_empty(): return p
	for v: Dictionary in app.model.get("decisions", {}).get("development", {}).get("academy", []):
		if str(v.get("id", "")) == id: return v
	return {}

## Ce qui est vraiment dessiné d'une note (pixels) : la rangée d'étoiles, ou l'encre de la lettre.
func encre(note: Control) -> Rect2:
	var lettres := note.find_children("*", "Label", true, false)
	if lettres.is_empty(): return note.get_global_rect()
	var l := lettres[0] as Label
	var police := l.get_theme_font("font")
	var corps := l.get_theme_font_size("font_size")
	var boite: Rect2 = Notation.boite_encre(police, l.text, corps)
	var echelle := l.get_global_transform().get_scale()
	return Rect2(l.get_global_rect().position + (boite.position + Vector2(0, police.get_ascent(corps))) * echelle, boite.size * echelle)

## Notes visibles de la page (rondes ou en étoiles).
func notes() -> Array:
	var sortie: Array = []
	for motif: String in ["BaseNiveau*", "BasePot*", "XVNote*", "PlanNotePoste_*", "PlanRangNote_*", "PlanRangPot_*", "MeilleurXVLettre*"]:
		for c: Control in nodes(motif):
			if c.has_meta("lettre") and not c in sortie: sortie.append(c)
	return sortie

func ronds_libres(vue: String) -> void:
	var touches: Array[String] = []
	for rond: Control in nodes("*NoteHorsPoste*"):
		var cercle := rond.get_global_rect()
		var rayon := cercle.size.x / 2.0
		for note: Control in notes():
			var r := encre(note)
			var proche := cercle.get_center().clamp(r.position, r.end)
			if cercle.get_center().distance_to(proche) < rayon + 0.5: touches.append("%s / %s" % [rond.get_parent().name, note.name])
		for t: Label in rond.find_children("*", "Label", true, false):
			check(t.get_theme_font_size("font_size") * t.get_global_transform().get_scale().y >= 12.0, vue + " : numéro du rond d'au moins 12 px")
	check(touches.is_empty(), "%s : aucun rond sur une note %s" % [vue, str(touches.slice(0, 6))])

## Sur le terrain (Plan d'effectif, Meilleur XV), le rond porte le maillot du poste naturel : un numéro (choix de Léo,
## 22/12/2026) ; le nom du poste est réservé aux listes.
func ronds_numerotes(vue: String) -> void:
	var fautes: Array[String] = []
	for rond: Control in nodes("*NoteHorsPoste*"):
		var texte := (rond.find_children("*", "Label", true, false)[0] as Label).text
		if not texte.is_valid_int() or int(texte) < 1 or int(texte) > 15: fautes.append(texte)
	check(fautes.is_empty(), "%s : rond du terrain numéroté %s" % [vue, str(fautes.slice(0, 6))])

func etoiles_lisibles(vue: String) -> void:
	var petites: Array[String] = []
	var collees: Array[String] = []
	var rangees: Array = notes().filter(func(c: Control): return str(c.get_meta("lettre")).contains("étoile"))
	for c: Control in rangees:
		var e := c.get_global_transform().get_scale()
		var diametre := minf(c.size.x / 5.0 * e.x, c.size.y * e.y)
		if diametre < 10.0: petites.append("%s %.1f" % [c.name, diametre])
		var cadre := c.get_parent() as Control
		# Les lignes de liste n'ont pas de bord visible à droite de la note : la marge vaut pour les cartes et pilules.
		if str(c.name).begins_with("XVNote") or str(c.name).begins_with("MeilleurXV"):
			var marge := cadre.get_global_rect().end.x - c.get_global_rect().end.x
			if marge < 5.0: collees.append("%s %.1f" % [c.name, marge])
		for autre: Control in rangees:
			if autre != c and autre.get_parent() == cadre and autre.get_global_rect().intersects(c.get_global_rect()): petites.append("%s recouvre %s" % [c.name, autre.name])
	check(not rangees.is_empty() and petites.is_empty(), "%s : étoiles d'au moins 10 px (%d rangées) %s" % [vue, rangees.size(), str(petites.slice(0, 6))])
	check(collees.is_empty(), "%s : marge à droite des rangées %s" % [vue, str(collees.slice(0, 6))])
