extends SceneTree
## Compétitions › Archives, « La courbe des saisons » (maquette B, 08/12/2026), vrai Godot + vrai moteur, carrière Monde.
## 1. Première saison : courbe fantôme, saison en cours vivante, podium en silhouettes, aucune phrase.
## 2. Carrière réelle importée (CD_ARCHIVES_IMPORT, deux saisons closes par le moteur avec leur détail) : courbe, classement
##    final chiffré, évolution, podium, phases finales avec scores, Coupe, titres ; liens vers les fiches.
## 3. Neuf saisons (relevé compact, archives sans détail, archives détaillées, saison en cours) : six colonnes et flèches ;
##    saison sans détail = rang, évolution, champion, finaliste, sans chiffre inventé.
## Chaque état : sans défilement et sans texte coupé à 1280×720, 1920×1080, 2560×1440.
## CD_ARCHIVES_CAPTURES=<dossier> : captures archives-<état>-<largeur>.png.
const ContextualFlow = preload("helpers/contextual_flow.gd")
const Archives = preload("res://ui/immersive08/competition_archives.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_ARCHIVES_CAPTURES")

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)
func settle(frames := 8) -> void:
	for frame in frames: await process_frame
func wait_worker(limit_ms := 120000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
func found(id: String) -> Control: return app.find_child(id, true, false) as Control
func press(id: String) -> bool:
	var control := found(id) as Button
	check(control != null and control.is_visible_in_tree() and not control.disabled, "Bouton présent · " + id)
	if control == null: return false
	control.pressed.emit()
	await settle(12)
	return true

func coupes(racine: Node) -> Array:
	var sortie: Array = []
	if racine == null: return sortie
	for n: Node in racine.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or l.text.is_empty() or l.autowrap_mode != TextServer.AUTOWRAP_OFF: continue
		# Noms de club longs : coupés par « … » et lus en entier au survol, comme dans les autres classements.
		# Cartes de phases finales : le sigle remplace un nom trop long, rien n'y est coupé.
		if not l.name.begins_with("ArchiveMatch_") and (l.name.begins_with("ArchiveNom_") or l.name.ends_with("_Nom")): continue
		if l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > l.size.x + 1.5: sortie.append(l.text)
	return sortie

## Aucune phrase : pas de texte de plus de six mots hors noms de club et lignes de mouvement (données).
func phrases(racine: Node) -> Array:
	var sortie: Array = []
	for n: Node in racine.find_children("*", "Label", true, false):
		var l := n as Label
		if l.name.begins_with("ArchiveMouvementLigne_") or l.name == "ArchiveClassementTitre": continue
		if l.text.split(" ", false).size() > 6: sortie.append(l.text)
	return sortie

func sans_defilement(contexte: String) -> void:
	check(app.body.get_combined_minimum_size().y <= app.body_scroll.size.y + 1.0, contexte + " : page sans défilement (%d > %d)" % [app.body.get_combined_minimum_size().y, app.body_scroll.size.y])
	var page := found("SeasonArchives")
	if page != null:
		var bas: float = app.body_scroll.get_global_rect().end.y
		check(page.get_global_rect().end.y <= bas + 2.0, contexte + " : la page entière est visible (%d > %d)" % [page.get_global_rect().end.y, bas])

func capture(nom: String) -> void:
	if captures.is_empty(): return
	if is_instance_valid(app.coach):
		if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
		app.coach.close()
	await settle(20)
	await create_timer(1.2).timeout
	var image := root.get_texture().get_image()
	if image != null: image.save_png(captures.path_join("archives-%s-%d.png" % [nom, image.get_width()]))

func taille(v: Vector2i) -> void:
	root.mode = Window.MODE_WINDOWED
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		root.borderless = true
	root.size = v
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_size(v)
		await create_timer(0.5).timeout
	await settle(6)
	app._render(false)
	await settle(16)

func ouvrir_archives() -> void:
	app._clear_dialogs()
	app.management_ui.erase("competition_page")
	app._navigate("Classements")
	await settle(12)
	await press("OpenArchives")
	await settle(8)

func aux_trois_tailles(nom: String) -> void:
	for t: Vector2i in TAILLES:
		await taille(t)
		check(found("SeasonArchives") != null, "%s %d : page des archives" % [nom, t.x])
		sans_defilement("%s %d" % [nom, t.x])
		var coupe := coupes(found("SeasonArchives"))
		check(coupe.is_empty(), "%s %d : aucun texte coupé (%s)" % [nom, t.x, str(coupe.slice(0, 6))])
		titres_lisibles("%s %d" % [nom, t.x])
		await capture(nom)

# ---------------------------------------------------------------- 1. première saison

func premiere_saison() -> void:
	await ouvrir_archives()
	var page := found("SeasonArchives")
	check(page != null and found("CompetitionArchivesPage") != null, "Archives : une page de Classements")
	var saison := int(app.model.meta.season)
	check(found("ArchiveChoisir_%d" % saison) != null and found("ArchiveEnCours") != null, "Première saison : la saison en cours vit")
	check(app.find_children("ArchiveFantome_*", "", true, false).size() == 5, "Première saison : cinq saisons fantômes")
	if not rangs_ouverts():
		check(found("ArchiveRang_%d" % saison) == null and found("ArchiveRangAttente") != null, "Avant le premier match : aucun rang sur la courbe, la saison attend")
		var tableau := textes("ArchiveClassement")
		check(found("ArchiveDirect") == null and not tableau.has("PROMU") and not tableau.has("RELÉGUÉ") and tableau.count("–") >= 16, "Avant le premier match : ni rang, ni évolution, ni promu inventés")
	else:
		check(found("ArchiveRang_%d" % saison) != null and found("ArchiveDirect") != null, "Première saison : le rang du club sur la courbe, classement en direct")
	check(found("ArchivePodium_1") != null, "Première saison : podium en silhouettes")
	check(app.find_children("ArchiveLigne_*", "Button", true, false).size() >= 8, "Première saison : le classement vivant, lignes cliquables")
	check(phrases(page).is_empty(), "Première saison : aucune phrase (%s)" % str(phrases(page)))
	await aux_trois_tailles("vide")

# ---------------------------------------------------------------- 2. carrière réelle

func carriere_reelle() -> void:
	var chemin := OS.get_environment("CD_ARCHIVES_IMPORT")
	check(not chemin.is_empty() and FileAccess.file_exists(chemin), "Carrière à importer fournie")
	if chemin.is_empty(): return
	var fichier := FileAccess.open(chemin, FileAccess.READ)
	check(app._command("import", {"text": fichier.get_as_text()}), "Import de la carrière")
	fichier.close()
	await wait_worker()
	await ContextualFlow.settle_club_meetings(app, self, check)
	await wait_worker()
	app.coach.close()
	var seasons: Array = app.model.get("archives", {}).get("seasons", [])
	check(seasons.size() >= 2 and seasons.all(func(y: Dictionary): return y.get("detail") is Dictionary), "Deux saisons closes avec leur détail")
	await ouvrir_archives()
	var derniere := int(seasons[-1].season)
	var club_id := int(app.model.club.id)
	check(found("ArchiveChoisir_%d" % derniere) != null and found("ArchiveRang_%d" % derniere) != null, "Courbe : la dernière saison close et son rang")
	var titre := found("ArchiveClassementTitre") as Label
	check(titre != null and titre.text.begins_with("CLASSEMENT FINAL"), "Par défaut : le classement final de la dernière saison (%s)" % (titre.text if titre else "absent"))
	var ligne := found("ArchiveLigne_%d" % club_id) as Button
	check(ligne != null and found("ArchiveNous") != null and ligne.get_meta("entity_kind", "") == "club", "Notre club en avant, ligne cliquable vers sa fiche")
	# Chiffres : ceux de la ligne archivée par le moteur.
	var ligue := Archives.ligue_du_club(Archives._normaliser(seasons[-1], "archive"), club_id)
	var rang := (seasons[-1].standings[ligue] as Array).map(func(v): return int(v)).find(club_id)
	var attendu: Array = seasons[-1].detail.tables[ligue][rang]
	var textes: Array = found("ArchiveClassement").find_children("*", "Label", true, false).map(func(n: Node): return (n as Label).text)
	check(str(int(attendu[0])) in textes, "Points archivés affichés (%d)" % int(attendu[0]))
	check(found("ArchivePodium_1") != null and not app.find_children("ArchivePodiumClub_*", "Button", true, false).is_empty(), "Podium : champion cliquable")
	check(not app.find_children("ArchiveMatch_final_*", "", true, false).is_empty(), "Phases finales : la finale et son score")
	# Tous les tours réels archivés pour la division (et ses passages) ont leur carte.
	var phases_reelles := {}
	for k: Array in seasons[-1].detail.ko:
		if str(k[0]) in Archives._competitions(ligue) and str(k[1]) != "third-place": phases_reelles[str(k[1])] = true
	var manquantes: Array = phases_reelles.keys().filter(func(ph: String): return found("ArchivePodium").find_children("ArchiveMatch_%s_*" % ph, "", false, false).is_empty())
	check(manquantes.is_empty(), "Phases finales : tous les tours archivés affichés (manque %s)" % str(manquantes))
	# Choix explicite du championnat actuel du club sur une saison passée : il est suivi.
	var actuelle := str(app.model.meta.leagueId)
	if actuelle != ligue and (seasons[-1].standings as Dictionary).has(actuelle):
		await press("StandingsDivisionMenu")
		await press("StandingsDivision_" + actuelle)
		check(found("ArchiveNom_%d" % int(seasons[-1].standings[actuelle][0])) != null, "Choix explicite du championnat actuel : suivi sur la saison passée")
		app.management_ui.erase(Archives.CLE)
		await ouvrir_archives()
	check(not app.find_children("ArchiveTitre_*", "", true, false).is_empty(), "Titres de la saison : un par compétition")
	var champion_id := int(seasons[-1].champions.filter(func(t: Dictionary): return t.leagueId == ligue)[0].clubId)
	var lien := found("SeasonArchiveClub_%d" % champion_id) as Button
	check(lien != null and lien.get_meta("entity_kind", "") == "club", "Champion de la division : lien vers sa fiche")
	# Un clic choisit une autre saison.
	var autre := int(seasons[0].season)
	await press("ArchiveChoisir_%d" % autre)
	titre = found("ArchiveClassementTitre") as Label
	check(titre != null and titre.text.contains(G.season_label(autre)), "Un clic choisit la saison %d" % autre)
	check(phrases(found("SeasonArchives")).is_empty(), "Carrière réelle : aucune phrase (%s)" % str(phrases(found("SeasonArchives"))))
	await press("ArchiveChoisir_%d" % derniere)
	await aux_trois_tailles("reelle")
	# Le champion ouvre sa fiche.
	lien = found("SeasonArchiveClub_%d" % champion_id) as Button
	if lien != null:
		lien.pressed.emit()
		await wait_worker()
		await settle(12)
		check(found("SeasonArchives") == null, "Clic sur le champion : on quitte les archives pour sa fiche")

const G = preload("res://ui/game_skin.gd")

# ---------------------------------------------------------------- 3. neuf saisons

## Archives longues bâties sur les vrais clubs de la carrière : saison 1 au relevé compact, 2 et 3 sans détail (carrière
## d'avant ce lot), 4 à 8 détaillées ; la saison 9 est en cours.
func longues() -> Dictionary:
	var club_id := int(app.model.club.id)
	var ligues := {}
	for l: Dictionary in app.model.leagues:
		if not l.has("pools"): ligues[str(l.id)] = l.rows.map(func(r: Dictionary): return int(r.id))
	var maison := str(app.model.meta.leagueId)
	var autre := "elite" if maison != "elite" else "accession"
	var seasons: Array = []
	var annual: Array = []
	for s in range(1, 9):
		var standings := {}
		var champions := []
		var finalists := {}
		var tables := {}
		var ko: Array = []
		for id: String in ligues:
			var t: Array = (ligues[id] as Array).duplicate()
			# Rotation différente chaque saison, puis le club placé selon une trajectoire.
			for k in (s * 3 + id.length()) % t.size(): t.push_back(t.pop_front())
			standings[id] = t
		# Le club passe d'une division à l'autre : montée en saison 5.
		var ici := maison if s <= 4 or s >= 7 else autre
		var la := autre if ici == maison else maison
		for id: String in [ici, la]:
			var t: Array = standings[id]
			t.erase(club_id)
		var pos: int = [8, 4, 1, 10, 11, 5, 3, 2][s - 1]
		(standings[ici] as Array).insert(mini(pos - 1, (standings[ici] as Array).size()), club_id)
		# Tailles des divisions inchangées : le dernier de la division d'accueil change de camp.
		if (standings[ici] as Array).size() > (ligues[ici] as Array).size(): (standings[la] as Array).append((standings[ici] as Array).pop_back())
		for id: String in standings:
			var t: Array = standings[id]
			champions.append({"leagueId": id, "clubId": t[0]})
			finalists[id] = t[1]
			var lignes: Array = []
			for k in t.size(): lignes.append([90 - k * 5, 19 - k, k % 3, 6 + k, 600 - k * 20, 400 + k * 15, 12 - mini(k, 10)])
			tables[id] = lignes
		var t2: Array = standings[ici]
		ko = [[ici, "barrage", t2[2], t2[5], 23, 18, t2[2]], [ici, "barrage", t2[3], t2[4], 26, 19, t2[3]],
			[ici, "semi", t2[0], t2[3], 30, 12, t2[0]], [ici, "semi", t2[1], t2[2], 20, 17, t2[1]],
			[ici, "final", t2[0], t2[1], 33, 25, t2[0]], ["champions", "r16", club_id, t2[6], 15, 21, t2[6]]]
		# Passages enregistrés : accession Top 14 / Pro D2 et barrages japonais (visibles quel que soit notre club).
		ko.append(["access", "access", (standings["elite"] as Array)[-1], (standings["accession"] as Array)[0], 20, 24, (standings["accession"] as Array)[0]])
		if standings.has("jlo-d1") and standings.has("jlo-d2"):
			ko.append(["jlo-d1-d2", "promotion", (standings["jlo-d1"] as Array)[-1], (standings["jlo-d2"] as Array)[0], 30, 10, (standings["jlo-d1"] as Array)[-1]])
		var europe := {"champions": {"pools": [[club_id, t2[6], t2[7]]], "seeds": [club_id, t2[6]], "champion": t2[6], "finalist": t2[7]}, "challenge": {"pools": [[t2[8]]], "seeds": [], "champion": t2[8], "finalist": t2[9]}}
		var y := {"season": s, "standings": standings, "finalists": finalists, "movement": {"promoted": [club_id] if s == 4 else [], "relegated": [club_id] if s == 6 else []}}
		if s == 1:
			var ch := {}
			for c: Dictionary in champions: ch[c.leagueId] = c.clubId
			ch.champions = t2[6]
			ch.challenge = t2[8]
			finalists.champions = t2[7]
			finalists.challenge = t2[9]
			annual.append({"season": 1, "standings": standings, "champions": ch, "finalists": finalists})
			continue
		y.champions = champions
		y.europe = europe
		if s >= 4: y.detail = {"tables": tables, "ko": ko}
		seasons.append(y)
	return {"limit": 15, "seasons": seasons, "annualResults": annual}

func neuf_saisons() -> void:
	var meta_avant: Dictionary = app.model.meta.duplicate(true)
	var archives_avant: Variant = app.model.get("archives")
	app.model.meta.season = 9
	app.model.archives = longues()
	app.management_ui.erase(Archives.CLE)
	await ouvrir_archives()
	check(found("ArchivesCourbePrevious") != null and found("ArchivesCourbeNext") != null and (found("ArchivesCourbeNext") as Button).disabled, "Neuf saisons : flèches, les six dernières montrées")
	check(found("ArchiveChoisir_9") != null and found("ArchiveChoisir_4") != null and found("ArchiveChoisir_3") == null, "Six colonnes : saisons 4 à 9")
	check(found("ArchiveMouvement_4") != null and found("ArchiveMouvement_6") != null, "Montée et descente sur la courbe")
	check(found("ArchiveCoupe_8") != null, "Coupe sous la saison")
	var titre := found("ArchiveClassementTitre") as Label
	check(titre != null and titre.text.contains(G.season_label(8)), "Par défaut : la saison 8, dernière close")
	check(not app.find_children("ArchiveMatch_semi_*", "", true, false).is_empty() and found("ArchiveCoupeScore") != null, "Phases finales et score de Coupe de la saison détaillée")
	check(not found("ArchivePodium").find_children("ArchiveMatch_access_*", "", false, false).is_empty() and found("ArchivePodium").find_children("ArchiveMatch_barrage_*", "", false, false).size() == 2, "Barrages, demies, finale et match d'accession affichés ensemble")
	await aux_trois_tailles("longue")
	# Le bas suit le championnat choisi, sans quitter les archives : barrages japonais.
	var maison := str(app.model.meta.leagueId)
	if app.model.leagues.any(func(l: Dictionary): return str(l.id) == "jlo-d1"):
		await press("StandingsDivisionMenu")
		await press("StandingsDivision_jlo-d1")
		await settle(8)
		titre = found("ArchiveClassementTitre") as Label
		check(found("SeasonArchives") != null and titre != null and titre.text.contains(G.season_label(8)), "Championnat choisi : on reste dans les archives, même saison")
		check(found("ArchivePodium") != null and not found("ArchivePodium").find_children("ArchiveMatch_promotion_*", "", false, false).is_empty(), "Championnat japonais : barrages D1/D2 visibles")
		check(found("ArchiveCoupe_8") != null, "La courbe reste celle de notre club")
		await press("StandingsDivisionMenu")
		await press("StandingsDivision_" + maison)
		await settle(8)
	await press("ArchivesCourbePrevious")
	check(found("ArchiveChoisir_1") != null and found("ArchiveChoisir_3") != null and (found("ArchivesCourbePrevious") as Button).disabled, "Flèche : les saisons 1 à 6, relevé compact compris")
	await press("ArchiveChoisir_3")
	titre = found("ArchiveClassementTitre") as Label
	check(titre != null and titre.text.contains(G.season_label(3)), "Saison 3 choisie")
	var entetes: Array = found("ArchiveClassement").find_children("*", "Label", true, false).map(func(n: Node): return (n as Label).text)
	check(not "PTS" in entetes and "FINALISTE" in entetes and "CHAMPION" in entetes, "Saison sans détail : ni points ni bilan inventés, champion et finaliste (%s)" % str(entetes.slice(0, 8)))
	check(found("ArchivePodium").find_children("ArchiveMatch_final_*", "", false, false).size() == 1 and found("ArchiveCoupeScore") == null, "Saison sans détail : la finale sans score, la Coupe sans score")
	await aux_trois_tailles("ancienne")
	await press("ArchiveChoisir_1")
	check((found("ArchiveClassementTitre") as Label).text.contains(G.season_label(1)), "Relevé compact : la saison 1 se lit aussi")
	app.model.meta = meta_avant
	if archives_avant != null: app.model.archives = archives_avant
	app.management_ui.erase(Archives.CLE)

func textes(nom: String) -> Array:
	var racine := found(nom)
	if racine == null: return []
	return racine.find_children("*", "Label", true, false).filter(func(n: Node): return (n as Label).is_visible_in_tree()).map(func(n: Node): return (n as Label).text)

func rangs_ouverts() -> bool:
	for l: Dictionary in app.model.leagues:
		for r: Dictionary in l.get("rows", []):
			if r.get("standingsOpen", false) == true: return true
	return false

## Titres de la saison : aucune case n'en chevauche une autre, chaque lien reste cliquable (au moins 30 × 20 pixels).
func titres_lisibles(contexte: String) -> void:
	var zones: Array = app.find_children("ArchiveTitreClub_*", "Button", true, false).map(func(n: Node): return (n as Control).get_global_rect())
	var ok := true
	for i in zones.size():
		var r: Rect2 = zones[i]
		if r.size.x < 30 or r.size.y < 20: ok = false
		for j in range(i + 1, zones.size()):
			if r.grow(-1).intersects((zones[j] as Rect2).grow(-1)): ok = false
	check(ok, contexte + " : titres sans chevauchement, liens cliquables (%s)" % str(zones.slice(0, 3)))

## Saison en cours : avant le premier match, après, puis finie mais pas encore passée.
func saison_vivante() -> void:
	var ligue := str(app.model.meta.leagueId)
	var division: Dictionary = {}
	for l: Dictionary in app.model.leagues:
		if str(l.id) == ligue: division = l
	var ligues_avant: Array = app.model.leagues.duplicate(true)
	var histoire_avant: Array = app.model.get("history", []).duplicate(true)
	var s := int(app.model.meta.season)
	for l: Dictionary in app.model.leagues:
		for r: Dictionary in l.get("rows", []): r.standingsOpen = false
	app.management_ui.erase(Archives.CLE)
	await ouvrir_archives()
	check(found("ArchiveRang_%d" % s) == null and found("ArchiveRangAttente") != null and found("ArchiveDirect") == null, "Avant le premier match : pas de rang inventé")
	var avant := textes("ArchiveClassement")
	check(not avant.has("PROMU") and not avant.has("RELÉGUÉ") and avant.count("–") >= 2 * (division.rows as Array).size(), "Avant le premier match : ni rang ni évolution dans le tableau")
	await taille(Vector2i(1920, 1080))
	await capture("avant-match")
	# Après le premier match : le rang courant se lit, même hors zone colorée.
	for r: Dictionary in division.rows: r.standingsOpen = true
	app._render(false)
	await settle(12)
	var chiffre := found("ArchiveRangChiffre_%d" % s) as Label
	var encre: Color = chiffre.get_theme_color("font_color") if chiffre != null else Color(0, 0, 0, 0)
	check(chiffre != null and encre.a > .9 and encre.v > .45 and found("ArchiveDirect") != null, "Saison en cours : rang lisible sur la courbe (%s)" % str(encre))
	# Saison finie, pas encore passée : champion et finaliste sont des fiches de club, les phases sont dans l'historique.
	var rows: Array = (division.rows as Array).duplicate()
	rows.sort_custom(func(a: Dictionary, b: Dictionary): return int(a.get("rank", 99)) < int(b.get("rank", 99)))
	division.champion = rows[0]
	division.finalist = rows[1]
	var ids: Array = rows.map(func(r: Dictionary): return int(r.id))
	var club_id := int(app.model.club.id)
	var histoire: Array = [
		{"competitionId": "champions", "phase": "r16", "pair": [club_id, ids[5]], "score": [15, 21], "winner": ids[5]},
		{"competitionId": ligue, "phase": "barrage", "pair": [ids[2], ids[5]], "score": [23, 18], "winner": ids[2]},
		{"competitionId": ligue, "phase": "barrage", "pair": [ids[3], ids[4]], "score": [26, 19], "winner": ids[3]},
		{"competitionId": ligue, "phase": "semi", "pair": [ids[0], ids[3]], "score": [27, 13], "winner": ids[0]},
		{"competitionId": ligue, "phase": "semi", "pair": [ids[1], ids[2]], "score": [22, 19], "winner": ids[1]},
		{"competitionId": ligue, "phase": "final", "pair": [ids[0], ids[1]], "score": [31, 17], "winner": ids[0]},
		{"competitionId": "access", "phase": "access", "pair": [ids[4], ids[0]], "score": [20, 24], "winner": ids[0]}]
	histoire.reverse()
	app.model.history = histoire
	# Coupe d'Europe finie (notre club éliminé en 8e), montées et descentes déjà décidées.
	for l: Dictionary in app.model.leagues:
		if str(l.id) == "champions":
			l.pools = [{"rows": [{"id": club_id}, {"id": ids[5]}]}]
			l.seeds = [club_id, ids[5]]
			l.champion = rows[5]
			l.finalist = rows[6]
	var mouvement_avant: Variant = app.model.get("mouvementMonde")
	app.model.mouvementMonde = {"promoted": [ids[0], ids[1]], "relegated": [ids[7]]}
	app.management_ui[Archives.CLE] = {"season": s}
	app._render(false)
	await settle(12)
	check(found("ArchivePodiumNom_%d" % ids[0]) != null and found("ArchivePodiumNom_%d" % ids[1]) != null, "Saison finie : champion et finaliste sur le podium")
	var podium := found("ArchivePodium")
	check(podium != null and podium.find_children("ArchiveMatch_final_*", "", false, false).size() == 1 and podium.find_children("ArchiveMatch_semi_*", "", false, false).size() == 2 and podium.find_children("ArchiveMatch_barrage_*", "", false, false).size() == 2, "Saison finie : barrages, demies et finale jouées")
	check(found("ArchiveTitre_champions") != null, "Saison finie : vainqueur de la Coupe d'Europe parmi les titres")
	check(found("ArchiveCoupeScore") != null and found("ArchiveCoupeTour") != null and (found("ArchiveCoupeScore") as Label).text == "15-21", "Saison finie : parcours du club en Coupe")
	check(found("ArchiveMouvementLigne_0") != null, "Saison finie : montées et descentes décidées")
	check(podium != null and not podium.find_children("ArchiveMatch_access_*", "", false, false).is_empty(), "Saison finie : le match d'accession enregistré")
	check(textes("ArchivePodium").has("31") and textes("ArchivePodium").has("17"), "Saison finie : score de la finale")
	await aux_trois_tailles("finie")
	app.model.leagues = ligues_avant
	app.model.history = histoire_avant
	app.model.mouvementMonde = mouvement_avant
	app.management_ui.erase(Archives.CLE)

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 60000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	check(app._command("new_career", {"mode": "world-champ", "club": 29, "start": "veille"}), "Carrière du club 29")
	await wait_worker()
	await ContextualFlow.settle_club_meetings(app, self, check)
	await wait_worker()
	app.coach.close()
	if app.coach.profile != null: app.coach.profile.data.enabled = false
	if not captures.is_empty(): await taille(TAILLES[0])
	await premiere_saison()
	await saison_vivante()
	await neuf_saisons()
	await carriere_reelle()
	print("ARCHIVES %d controles, %d echec(s)" % [checks, failures.size()])
	quit(1 if not failures.is_empty() else 0)
