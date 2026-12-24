extends SceneTree
## Sélections › Disponibilités : grille « Match par match » depuis le 07/12/2026 (une ligne par joueur, barre de sa sélection).
## Sélections › Convocations en format B (choix de Léo, 05/12/2026) : joueurs groupés par sélection sous
## un bandeau (drapeau, nom, nombre, dates, état), page fixe (seule la liste défile), carte « JOUEURS CONVOQUÉS » au
## compte juste (joueurs uniques réellement absents à la date du jour : rassemblements en cours + tournée d'été encore
## en cours, un joueur une seule fois ; un rentré n'est ni compté ni listé), libellés de « Fenêtres internationales » sans
## chevauchement à 1280×720. Vraie carrière Monde, puis données de sélection contrôlées (dates fixes).
var app: Control
var checks := 0
var failures: Array[String] = []
const DATE := "2026-07-13"
const ABSENTS := 9

func _initialize() -> void:
	call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
		printerr("FAIL: ", message)

func settle() -> void:
	for index in 8: await process_frame

func ready_for_input() -> bool:
	var until := Time.get_ticks_msec() + 60000
	while (app.waiting or app.model.is_empty()) and app.last_error.is_empty() and Time.get_ticks_msec() < until:
		await process_frame
	await settle()
	return not app.waiting and not app.model.is_empty() and app.bridge.last_response_ok

func capture(nom: String) -> void:
	var dossier := OS.get_environment("CD_CONVOC_CAPTURES")
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image.save_png(dossier.path_join(nom + ".png")) == OK, "Capture " + nom)

func aller(section: String) -> void:
	app.management_ui.international_section = section
	app._navigate("Sélections")
	for i in 3: await settle()

func ids(squad: Array, de: int, a: int) -> Array:
	var r: Array = []
	for i in range(de, a): r.append(str(squad[i].id))
	return r

## Données contrôlées au 13/07/2026 : nation A (3 convoqués au camp de tests de juillet, dont un aussi dans un second
## camp), nation B (2 convoqués), nation C (4 joueurs en tournée d'été, partis fin juin, retour fin juillet) + un joueur
## de la tournée déjà rentré (retour passé : ni compté ni listé), et un confirmé de la nation B que le club ne libère que
## le 14/07 (dans clubCallupCounts, pas dans availability.players : ni compté ni listé). Absents réels : 3 + 2 + 4 = 9.
func fixture() -> Dictionary:
	var intl: Dictionary = app.model.international
	var squad: Array = app.model.squad
	var equipes: Array = []
	for t: Dictionary in intl.get("teams", []):
		if str(t.get("flagCode", "")).is_empty(): continue
		equipes.append(t)
		if equipes.size() == 3: break
	var A := str(equipes[0].id)
	var B := str(equipes[1].id)
	var Cn := str(equipes[2].id)
	var fiche := func(i: int) -> Dictionary: return squad[i]
	var camp := func(nation: String, comp: String, du: String, au: String, de: int, a: int) -> Dictionary:
		var joueurs: Array = []
		for i in range(de, a): joueurs.append(fiche.call(i))
		return {"nation": nation, "competitionId": comp, "from": du, "through": au, "playerIds": ids(squad, de, a), "players": joueurs}
	intl.callups = [camp.call(A, "tests-juillet-2026", "2026-07-04", "2026-07-19", 0, 3),
		camp.call(A, "barbarians-2026", "2026-07-10", "2026-07-14", 0, 1),
		camp.call(B, "tests-juillet-2026", "2026-07-06", "2026-07-18", 3, 5),
		camp.call(B, "tests-juillet-2026", "2026-07-14", "2026-07-25", 10, 11)]
	var lignes: Array = []
	var ligne := func(i: int, nation: String, comp: String, nom_comp: String, du: String, au: String, retour: String) -> Dictionary:
		var p: Dictionary = fiche.call(i)
		return {"id": str(p.id), "name": str(p.name), "pos": str(p.get("pos", "")), "nation": nation, "nationName": nation,
			"competitionId": comp, "competitionName": nom_comp, "from": du, "through": au, "returnDate": retour}
	for i in 3: lignes.append(ligne.call(i, A, "tests-juillet-2026", "Tests de juillet 2026", "2026-07-04", "2026-07-19", "2026-07-20"))
	for i in range(3, 5): lignes.append(ligne.call(i, B, "tests-juillet-2026", "Tests de juillet 2026", "2026-07-06", "2026-07-18", "2026-07-19"))
	for i in range(5, 9): lignes.append(ligne.call(i, Cn, "tournee-ete", "Tournée d’été", "2026-06-27", "2026-07-26", "2026-07-27"))
	lignes.append(ligne.call(9, Cn, "tournee-ete", "Tournée d’été", "2026-06-20", "2026-07-04", "2026-07-08"))
	var saison: Array = []
	for w: Array in [["world-rugby-nations-cup", "World Rugby Nations Cup 2026", "2026-07-04", "2026-07-19"], ["tests-juillet", "Tests de juillet 2026", "2026-07-04", "2026-07-19"],
			["pacific", "Pacific Nations Cup 2026", "2026-07-10", "2026-07-26"], ["europe", "Rugby Europe Championship 2027", "2027-02-05", "2027-03-15"],
			["six-nations-2027", "Tournoi des Six Nations 2027", "2027-02-05", "2027-03-20"],
			["nations-europeennes", "Championnat des Nations européennes 2027", "2026-07-03", "2026-07-20"]]:
		saison.append({"competitionId": w[0], "competitionName": w[1], "from": w[2], "through": w[3], "status": "a_venir", "nations": [{"id": A, "name": A}]})
	intl.availability = {"date": DATE, "clubManaged": true, "absentCount": ABSENTS, "nextReturn": "2026-07-19", "horizonDate": "2026-10-13",
		"clubCallupCounts": {A: 3, B: 3}, "positions": [], "players": lignes, "returned": [], "windows": [], "seasonWindows": saison}
	app.model.meta.calendarToday = DATE
	if app.model.get("calendarPlanning") is Dictionary: app.model.calendarPlanning.today = DATE
	return {"A": A, "B": B, "C": Cn, "noms": {A: str(equipes[0].name), B: str(equipes[1].name), Cn: str(equipes[2].name)},
		"groupes": {A: ids(squad, 0, 3), B: ids(squad, 3, 5)}, "tournee": ids(squad, 5, 9), "rentre": str(squad[9].id), "pas_libere": str(squad[10].id)}

func textes(noeud: Node) -> Array:
	var r: Array = []
	for n: Node in [noeud] + noeud.find_children("*", "Control", true, false):
		if (n is Label or n is Button) and (n as Control).is_visible_in_tree() and not str(n.text).strip_edges().is_empty(): r.append(str(n.text).strip_edges())
	return r

## Bandeau de sélection : drapeau, nom, nombre, dates, état, tous visibles.
func verifier_bandeau(bandeau: Control, nom: String, n: int, etiquette: String) -> void:
	check(bandeau != null and bandeau.is_visible_in_tree(), etiquette + " · bandeau présent")
	if bandeau == null: return
	var drapeau := bandeau.find_child("Drapeau", true, false) as Control
	check(drapeau != null and drapeau.is_visible_in_tree() and drapeau.size.x > 0, etiquette + " · drapeau")
	var t_nom := bandeau.find_child("Nom", true, false) as Control
	check(t_nom != null and t_nom.is_visible_in_tree() and str(t_nom.text).to_upper() == nom.to_upper(), etiquette + " · nom « %s » (%s)" % [nom, t_nom.text if t_nom != null else "absent"])
	var t_n := bandeau.find_child("Nombre", true, false) as Control
	check(t_n != null and t_n.is_visible_in_tree() and str(t_n.text) == str(n), etiquette + " · nombre %d (%s)" % [n, t_n.text if t_n != null else "absent"])
	var t_dates := bandeau.find_child("Dates", true, false) as Control
	check(t_dates != null and t_dates.is_visible_in_tree() and str(t_dates.text).contains("→"), etiquette + " · dates (%s)" % [t_dates.text if t_dates != null else "absent"])
	var etat := bandeau.find_child("Etat", true, false) as Control
	check(etat != null and etat.is_visible_in_tree() and not textes(etat).is_empty(), etiquette + " · état")

## Lignes d'un groupe : exactement les joueurs attendus, une fois chacun ; nom = lien vers la fiche avec son (i).
func verifier_lignes(groupe: Node, prefixe: String, attendus: Array, etiquette: String) -> void:
	if groupe == null: return
	var vus: Array = []
	for n: Node in groupe.find_children(prefixe + "*", "Control", true, false):
		if (n as Control).is_visible_in_tree(): vus.append(str(n.name).trim_prefix(prefixe))
	var cibles: Array = attendus.map(func(x): return str(x).replace(":", "_").validate_node_name())
	var a := vus.duplicate(); a.sort()
	var b := cibles.duplicate(); b.sort()
	check(a == b, etiquette + " · lignes %s attendues %s" % [str(a), str(b)])
	for n: Node in groupe.find_children(prefixe + "*", "Control", true, false):
		var lien: Button = null
		for bouton: Node in n.find_children("*", "Button", true, false):
			if str(bouton.get_meta("entity_kind", "")) == "player": lien = bouton
		check(lien != null, etiquette + " · %s : nom cliquable vers la fiche" % n.name)
		if lien != null: check(not lien.find_children("CarteJoueurInfo_*", "", true, false).is_empty(), etiquette + " · %s : (i) de la mini-fiche" % n.name)

func verifier_convocations(f: Dictionary, taille: Vector2i) -> void:
	var etiquette := "Convocations %dx%d" % [taille.x, taille.y]
	await aller("callups")
	var carte := app.find_child("InternationalFigureCalled", true, false) as Control
	check(carte != null, etiquette + " · carte JOUEURS CONVOQUÉS")
	if carte != null: check(str(ABSENTS) in textes(carte), etiquette + " · la carte compte %d joueurs uniques absents (%s)" % [ABSENTS, str(textes(carte))])
	var pave := app.find_child("InternationalCallupsSome", true, false) as Control
	check(pave != null and pave is Button and (pave as Button).tooltip_text == "%d convoqués" % ABSENTS, etiquette + " · pavé « %d convoqués » (%s)" % [ABSENTS, str((pave as Button).tooltip_text) if pave != null else "absent"])
	var liste := app.find_child("InternationalSelectionsListe", true, false) as Control
	check(liste != null, etiquette + " · liste à droite")
	if liste == null: return
	for nation: String in [f.A, f.B]:
		var groupe := liste.find_child("ConvocGroupe_" + nation.validate_node_name(), true, false) as Control
		check(groupe != null and groupe.is_visible_in_tree(), etiquette + " · groupe %s affiché d'emblée" % nation)
		if groupe == null: continue
		verifier_bandeau(groupe.find_child("ConvocBandeau_" + nation.validate_node_name(), true, false) as Control, str(f.noms[nation]), (f.groupes[nation] as Array).size(), etiquette + " · " + nation)
		verifier_lignes(groupe, "ConvocJoueur_", f.groupes[nation], etiquette + " · " + nation)
	var tournee := liste.find_child("ConvocGroupeTournee_" + str(f.C).validate_node_name(), true, false) as Control
	check(tournee != null and tournee.is_visible_in_tree(), etiquette + " · la tournée d'été en cours est listée dans « Mes convoqués »")
	if tournee != null:
		var bandeau_t := tournee.find_child("ConvocBandeauTournee_" + str(f.C).validate_node_name(), true, false) as Control
		verifier_bandeau(bandeau_t, str(f.noms[f.C]), (f.tournee as Array).size(), etiquette + " · tournée " + str(f.C))
		if bandeau_t != null:
			var etat_t := bandeau_t.find_child("Etat", true, false) as Control
			check(etat_t != null and "Tournée d’été" in textes(etat_t), etiquette + " · bandeau « Tournée d’été » (%s)" % [str(textes(etat_t)) if etat_t != null else "absent"])
		verifier_lignes(tournee, "ConvocJoueur_", f.tournee, etiquette + " · tournée " + str(f.C))
	var lignes_liste := 0
	for n: Node in liste.find_children("ConvocJoueur_*", "Control", true, false):
		if (n as Control).is_visible_in_tree(): lignes_liste += 1
	check(lignes_liste == ABSENTS, etiquette + " · %d lignes dans « Mes convoqués » = %d absents uniques" % [lignes_liste, ABSENTS])
	check(liste.find_child("ConvocJoueur_" + str(f.pas_libere).replace(":", "_").validate_node_name(), true, false) == null, etiquette + " · le confirmé pas encore libéré n'est pas listé")
	check(liste.find_child("ConvocJoueur_" + str(f.rentre).replace(":", "_").validate_node_name(), true, false) == null, etiquette + " · le joueur déjà rentré n'est pas listé")
	var mode := liste.find_child("ConvocMode_convoques", true, false) as Button
	check(mode != null and ("Mes convoqués  %d" % ABSENTS) == str(mode.text), etiquette + " · bascule « Mes convoqués %d » (%s)" % [ABSENTS, mode.text if mode != null else "absente"])
	var autre := liste.find_child("ConvocMode_selections", true, false) as Button
	check(autre != null, etiquette + " · bascule « Sélections » vers la liste des 24")
	if autre != null:
		autre.pressed.emit()
		await settle()
		check(app.find_child("SelectionLigne_" + str(f.A).validate_node_name(), true, false) != null, etiquette + " · la bascule rend la liste des sélections")
		var retour := app.find_child("ConvocMode_convoques", true, false) as Button
		if retour != null:
			retour.pressed.emit()
			await settle()

## Grille « Match par match » (07/12/2026), qui remplace les groupes par sélection sur Disponibilités : une ligne par joueur
## attendu, la barre de SA sélection (drapeau, nom, dates, état), « Confirmé », nom = lien vers la fiche avec son (i).
func verifier_grille_nation(vue: Control, nation: String, nom: String, attendus: Array, tournee: bool, etiquette: String) -> void:
	var barres := vue.find_children("DispoSelection_%s_*" % nation.validate_node_name(), "Button", true, false)
	check(barres.size() == attendus.size(), etiquette + " · une barre par joueur de la sélection (%d / %d)" % [barres.size(), attendus.size()])
	for id: String in attendus:
		var lignes := vue.find_children("InternationalAbsence_" + id.replace(":", "_"), "PanelContainer", true, false)
		check(lignes.size() == 1, etiquette + " · %s : une seule ligne (%d)" % [id, lignes.size()])
		if lignes.size() != 1: continue
		var ligne := lignes[0] as Control
		var barre := ligne.find_child("DispoSelection_%s_*" % nation.validate_node_name(), true, false) as Button
		check(barre != null and barre.is_visible_in_tree() and barre.get_meta("genre") == "convoque", etiquette + " · %s : barre de sa sélection" % id)
		if barre != null:
			check(nom in barre.tooltip_text and "→" in barre.tooltip_text and "En sélection" in barre.tooltip_text, etiquette + " · %s : sélection, dates et état (%s)" % [id, barre.tooltip_text])
			check(("Tournée d’été" in barre.tooltip_text) == tournee, etiquette + " · %s : tournée d'été distinguée" % id)
			check(not barre.find_children("*", "TextureRect", true, false).is_empty(), etiquette + " · %s : drapeau" % id)
		var convocation := ligne.find_child("Convocation", true, false) as Control
		check(convocation != null and "Confirmé" in textes(convocation), etiquette + " · %s : « Confirmé »" % id)
		var lien := ligne.find_child("InternationalAbsencePlayer_" + id.replace(":", "_"), true, false) as Button
		check(lien != null, etiquette + " · %s : nom cliquable vers la fiche" % id)
		if lien != null: check(not lien.find_children("CarteJoueurInfo_*", "", true, false).is_empty(), etiquette + " · %s : (i) de la mini-fiche" % id)

func verifier_disponibilites(f: Dictionary, taille: Vector2i) -> void:
	var etiquette := "Disponibilités %dx%d" % [taille.x, taille.y]
	await aller("availability")
	var vue := app.find_child("Disponibilités", true, false) as Control
	check(vue != null, etiquette + " · onglet affiché")
	if vue == null: return
	var tuile := vue.find_child("DispoTuileConvoques", true, false) as Control
	check(tuile != null and str(ABSENTS) in textes(tuile), etiquette + " · tuile « Convoqués » = %d (%s)" % [ABSENTS, str(textes(tuile)) if tuile != null else "absente"])
	var tuile_retour := vue.find_child("DispoTuileRetour", true, false) as Control
	check(tuile_retour != null and "19" in str(textes(tuile_retour)) and not "—" in textes(tuile_retour), etiquette + " · « Retour attendu » renseigné (%s)" % [str(textes(tuile_retour)) if tuile_retour != null else "absente"])
	var groupes := {f.A: f.groupes[f.A], f.B: f.groupes[f.B], f.C: f.tournee}
	for nation: String in groupes:
		verifier_grille_nation(vue, nation, str(f.noms[nation]), groupes[nation], nation == f.C, etiquette + " · " + nation)
	# Les pressentis de la vraie carrière ont leur propre ligne ; les convoqués sont les barres « convoque ».
	var parties := vue.find_children("DispoSelection_*", "Button", true, false).filter(func(x): return x.get_meta("genre") == "convoque")
	check(parties.size() == ABSENTS, etiquette + " · %d convoqués listés (%d)" % [ABSENTS, parties.size()])
	for exclu: String in [f.rentre, f.pas_libere]:
		check(parties.filter(func(x): return str(x.name).ends_with("_" + exclu.validate_node_name())).is_empty(), etiquette + " · ni le rentré ni le non libéré (%s)" % exclu)

## Page fixe : la page ne défile pas, seul SelectionsListeDefile (la liste) a le droit de défiler, et il existe.
func verifier_page_fixe(section: String, taille: Vector2i) -> void:
	await aller(section)
	var etiquette := "Page fixe %s %dx%d" % [section, taille.x, taille.y]
	var espace: ScrollContainer = app.body_scroll
	if is_instance_valid(espace): check(espace.get_v_scroll_bar().max_value <= espace.size.y + 1.0, etiquette + " · la page ne défile pas (%d / %d)" % [espace.get_v_scroll_bar().max_value, espace.size.y])
	var page := app.find_child("InternationalSelections", true, false) as Control
	if page == null: return
	var listes := 0
	for n: Node in page.find_children("*", "ScrollContainer", true, false):
		var sc := n as ScrollContainer
		if not sc.is_visible_in_tree(): continue
		if n.name == "SelectionsListeDefile":
			listes += 1
			check(sc.get_global_rect().end.y <= float(root.size.y) + 1.0, etiquette + " · la liste tient dans l'écran")
			continue
		check(sc.get_v_scroll_bar().max_value <= sc.size.y + 1.0, etiquette + " · %s ne défile pas" % n.name)
	check(listes == 1, etiquette + " · une seule liste défilante (%d)" % listes)

## « Fenêtres internationales » : chaque nom de compétition est écrit en entier, aucun libellé ne coupe un autre, aucun ne sort du bloc.
func verifier_frise_libelles(taille: Vector2i) -> void:
	var titre := "Frise %d" % taille.x
	await aller("callups")
	var frise := app.find_child("InternationalFrise", true, false) as Control
	check(frise != null and frise.is_visible_in_tree(), titre + " · bloc présent")
	if frise == null: return
	var cadre := frise.get_global_rect().grow(1.0)
	var lib: Array[Control] = []
	for n: Node in frise.find_children("*", "Control", true, false):
		var c := n as Control
		if (c is Label or c is Button) and c.is_visible_in_tree() and not str(c.text).strip_edges().is_empty(): lib.append(c)
	check(lib.size() >= 4, titre + " · libellés trouvés (%d)" % lib.size())
	for c: Control in lib:
		var r := c.get_global_rect()
		check(cadre.encloses(r), titre + " · « %s » reste dans le bloc (%s dans %s)" % [c.text, str(r), str(cadre)])
		# Texte entier visible : la largeur du mot tient dans sa case (aucun libellé rogné sous le voisin). Seuls les
		# libellés qui peuvent être rognés (bouton clip_text, Label clip/ellipse) sont mesurés : un Label libre ne rétrécit
		# jamais sous son texte (il déborderait du bloc, contrôlé juste au-dessus).
		var rognable: bool = (c is Button and (c as Button).clip_text) or (c is Label and ((c as Label).clip_text or (c as Label).text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING))
		if not rognable: continue
		var police: Font = c.get_theme_font("font")
		var taille_police := c.get_theme_font_size("font_size")
		var largeur := police.get_string_size(str(c.text), HORIZONTAL_ALIGNMENT_LEFT, -1, taille_police).x
		var place := r.size.x
		# Marges internes du bouton (boîte de style) : le texte ne dispose que de ce qui reste.
		if c is Button: place -= (c.get_theme_stylebox("normal").get_content_margin(SIDE_LEFT) + c.get_theme_stylebox("normal").get_content_margin(SIDE_RIGHT))
		if c is Button and (c as Button).icon != null: place -= float((c as Button).get_theme_constant("icon_max_width")) + float((c as Button).get_theme_constant("h_separation"))
		check(largeur <= place + 1.0, titre + " · « %s » entier (%.0f px pour %.0f)" % [c.text, largeur, place])
	for i in lib.size():
		for j in range(i + 1, lib.size()):
			if lib[i].is_ancestor_of(lib[j]) or lib[j].is_ancestor_of(lib[i]): continue
			var a := lib[i].get_global_rect().grow(-1.0)
			var b := lib[j].get_global_rect().grow(-1.0)
			check(not a.intersects(b), titre + " · « %s » et « %s » ne se chevauchent pas" % [lib[i].text, lib[j].text])
	# Noms entiers, jamais raccourcis (« Championnat Nations européennes ») : le bouton porte le nom de sa ligne.
	var noms: Array[String] = []
	for rang: Node in frise.find_children("InternationalFriseRang_*", "", true, false):
		if not (rang as Control).is_visible_in_tree(): continue
		var lien := rang.find_child("InternationalFriseLien_*", true, false) as Button
		if lien == null: continue
		noms.append(lien.text)
		check(lien.text == str(rang.get_meta("libelle")), titre + " · « %s » écrit « %s »" % [rang.get_meta("libelle"), lien.text])
	check(noms.has("Championnat des Nations européennes"), titre + " · le nom le plus long est affiché en entier (%s)" % str(noms))
	var axe := frise.find_child("InternationalFriseAxe", true, false) as Control
	if axe != null:
		for e: Dictionary in axe.get_meta("mois_rects", []):
			var r := Rect2(axe.get_global_rect().position + (e.rect as Rect2).position, (e.rect as Rect2).size).grow(-1.0)
			for c: Control in lib: check(not r.intersects(c.get_global_rect().grow(-1.0)), titre + " · le mois « %s » ne touche pas « %s »" % [e.mot, c.text])

func run() -> void:
	root.size = Vector2i(1280, 720)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	check(await ready_for_input(), "Démarrage du vrai moteur")
	app.timer.stop()
	app._command("new_career", {"mode": "world-champ", "club": 102})
	check(await ready_for_input(), "Création de la carrière Monde")
	if app.model.is_empty() or not app.bridge.last_response_ok or (app.model.get("squad", []) as Array).size() < 11:
		print("CONVOCATIONS_GROUPEES ", JSON.stringify({"checks": checks, "failures": failures + ["carrière indisponible"]}))
		await app._close(1)
		return
	if DisplayServer.get_name() != "headless":
		if root.size_changed.is_connected(app._keep_filled_display): root.size_changed.disconnect(app._keep_filled_display)
		if root.focus_entered.is_connected(app._keep_filled_display): root.focus_entered.disconnect(app._keep_filled_display)
		root.mode = Window.MODE_WINDOWED
	for index in 6:
		var scene: Variant = app.model.get("clubLife", {}).get("clubMeetings", {}).get("scene")
		if not scene is Dictionary: break
		if not scene.get("completed", false) and scene.get("ackAllowed", false):
			app._command("club_meeting_ack", {"meetingId": scene.get("id")})
			await ready_for_input()
			scene = app.model.get("clubLife", {}).get("clubMeetings", {}).get("scene")
		if scene is Dictionary and scene.get("completed", false):
			app._command("club_meeting_continue", {"meetingId": scene.get("id")})
			await ready_for_input()
		else: break
	var f := fixture()
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440)]:
		root.size = taille
		await settle()
		await verifier_convocations(f, taille)
		await capture("convocations-%dx%d" % [taille.x, taille.y])
		await verifier_page_fixe("callups", taille)
		await verifier_disponibilites(f, taille)
		await capture("disponibilites-%dx%d" % [taille.x, taille.y])
		await verifier_page_fixe("availability", taille)
		await verifier_frise_libelles(taille)
		await capture("frise-%dx%d" % [taille.x, taille.y])
	# Retour à 1920×1080 sans relancer le jeu : la frise reste lisible et les noms entiers.
	root.size = Vector2i(1920, 1080)
	await settle()
	await verifier_frise_libelles(root.size)
	await capture("frise-1920x1080")
	print("CONVOCATIONS_GROUPEES ", JSON.stringify({"checks": checks, "failures": failures}))
	await app._close(0 if failures.is_empty() else 1)
