extends "godot-plancher-tous-ecrans.gd"
## Captures à la demande (scripts/captures-saison2.cjs) : la carrière sauvegardée par scripts/carriere-saison2.cjs est
## reprise dans le vrai jeu (CD_S2_SAUVEGARDE), puis les écrans de CD_S2_VUES sont parcourus. CD_S2_MOMENT = « fin »
## (récap de fin de saison puis passage) ou « jeu ».
const VUES_S2 := [
	"bureau", "reception", "plus-courrier-0", "plus-courrier-1", "plus-courrier-2", "plus-courrier-3",
	"effectif-ensemble", "effectif-contrats", "formation", "formation-onglet-0", "formation-onglet-1", "formation-onglet-2",
	"formation-onglet-3", "centre", "suivi-des-jeunes", "club-overview", "club-direction", "club-infrastructure", "club-staff",
	"club-history", "strategie-0", "strategie-1", "strategie-2", "travail-du-club", "finances-summary", "finances-cash",
	"finances-wages", "finances-transfers", "finances-budget", "finances-clubs", "calendrier-liste", "calendrier-mois",
	"classements", "carriere-summary", "negociation",
]
## Fenêtres jamais ouvertes en deuxième saison (d30) : photographiées puis refermées, rien n'est confirmé.
const VUES_FENETRES := [
	"plus-s2-prolongation|r:Effectif;o:fincontrat",
	"plus-s2-partenaire-page|r:Stratégie;b:StrategyTab_1",
	"plus-s2-partenaire|r:Stratégie;b:StrategyTab_1;p:club_sponsor_sign_",
	"plus-s2-jeunes|o:formation,revue",
	"plus-s2-blesses-groupes|o:entrainement;b:TrainingOpenGroups",
	"plus-s2-blesse-charge|o:blesse;b:FullPlayerTab0;b:PlayerLoad",
]

func run() -> void:
	root.size = Vector2i(1920, 1080)
	hauteur = OS.get_environment("CD_PLANCHER_TAILLE")
	TAILLE = TAILLES[hauteur]
	# Défauts de mise en page : ceux que le contrôle des écrans ne connaît pas déjà sont listés.
	var connus: Variant = JSON.parse_string(FileAccess.get_file_as_string((get_script() as Script).resource_path.get_base_dir().path_join("helpers/plancher-deja-la-%s.json" % hauteur)))
	if connus is Dictionary: deja_la = connus
	sans_mesures = true
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	app._command("import", {"text": FileAccess.get_file_as_string(OS.get_environment("CD_S2_SAUVEGARDE"))})
	await wait_idle(600000)
	check(not app.model.get("meta", {}).is_empty(), "carrière reprise : %s" % str(app.last_error))
	await Flow.settle_club_meetings(app, self, check)
	close_gabi()
	root.size = TAILLE
	DisplayServer.window_set_size(TAILLE)
	await settle(8)
	RenderingServer.render_loop_enabled = false
	print("S2 : ", app.model.meta.get("calendarToday"), " saison ", app.model.meta.get("season"), " phase ", app.model.meta.get("phase"))
	var fin := OS.get_environment("CD_S2_MOMENT") == "fin"
	if fin:
		var director: Node = app.contextual_director
		check(director.open_recap(), "récap de fin de saison ouvert")
		await settle(30)
		var recap: Node = null
		for n: Node in app.find_children("*", "Control", true, false) + director.find_children("*", "Control", true, false):
			if n.has_method("aller") and n.has_method("cle_page"): recap = n; break
		check(recap != null, "écran du récap trouvé")
		if recap != null:
			for i: int in recap.etapes.size():
				recap.aller(i)
				await settle(30)
				await photo("recap-%d-%s" % [i, recap.cle_page()])
		director.nouvelle_saison()
		await wait_idle(600000)
		await settle(90)
		await photo("passage")
		director.fermer_passage()
		await wait_idle()
		await Flow.settle_club_meetings(app, self, check)
		close_gabi()
		await settle(8)
		print("S2 après passage : ", app.model.meta.get("calendarToday"), " saison ", app.model.meta.get("season"))
	var seules := OS.get_environment("CD_S2_VUES")
	for ligne: String in VUES + Plus.VUES_PLUS + VUES_FENETRES:
		var morceaux: PackedStringArray = ligne.split("|")
		if not seules.is_empty():
			if not morceaux[0] in seules.split(","): continue
		elif not (morceaux[0] in VUES_S2 or ligne in VUES_FENETRES): continue
		await vue(morceaux[0], morceaux[1].split(";"))
	# Défauts listés pour relecture : ce n'est pas une suite, seul un parcours inachevé est un échec.
	print("S2 : parcours terminé ; ", controles, " contrôles ; ", echecs.size(), " signalement(s)")
	app.bridge.stop()
	quit(0)

func photo(nom: String) -> void:
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	root.get_texture().get_image().save_png(sortie.path_join("%s-%dx%d.png" % [nom, TAILLE.x, TAILLE.y]))
