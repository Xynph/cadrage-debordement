extends "godot-plancher-12px.gd"
## Tous les onglets et sous-vues du jeu, à 1280 × 720, 1920 × 1080 ou 2560 × 1440 (CD_PLANCHER_TAILLE=720|1080|1440 ; un lanceur par taille).
## Sur chaque vue : aucun texte sous 12 px réels, et aucun défaut de mise en page que main n'avait pas déjà — texte rogné
## (en largeur ou en hauteur), coupé par « … », textes qui se touchent (textes sur plusieurs lignes compris), texte sur une
## jauge, un filet (horizontal, ou vertical à moins de 3 px), une pastille ou une icône, texte collé à une pastille, deux
## lignes de texte collées l'une sous l'autre (texte passé sur deux lignes qui déborde sur son voisin), champ ou menu coupé,
## pastilles et boutons à moins de 3 px l'un de l'autre, texte qui sort de son cadre, bouton plus haut que son cadre.
## Les défauts déjà présents sur main sont relevés dans tests/helpers/plancher-deja-la-<taille>.json (une signature par vue, par
## genre de défaut et par nœud, sans le texte : un autre nom de joueur dans la même case ne change rien). Pour refaire ce
## relevé depuis main : CD_PLANCHER_RELEVE=<fichier> avec ce script lancé sur le projet de main. On n'y ajoute jamais un
## défaut créé par une branche : on corrige la mise en page.
## CD_PLANCHER_VUES=nom,nom : reprise locale de quelques vues.
## Un défaut déjà relevé ne peut pas empirer : helpers/plancher-mesures-<taille>.json garde, en pixels, ce qui manque à un texte
## coupé ou rogné et le recouvrement de deux textes qui se touchent ; au-delà de 4 px de plus, la suite échoue.
## Vues « noms-longs- » : noms composés, un blessé et des joueurs en vente. Les « … » y sont attendus ; rien ne doit se
## toucher, et aucun nom ne passe sous son (i).
const VUES := [
	"bureau|r:Bureau",
	"reception|r:Réception",
	"effectif-ensemble|r:Effectif;b:RosterTab0",
	"effectif-condition|r:Effectif;b:RosterTab1",
	"effectif-contrats|r:Effectif;b:RosterTab2",
	"effectif-developpement|r:Effectif;b:RosterTab3",
	"effectif-planificateur|r:Effectif;b:RosterTab4",
	"effectif-style|r:Effectif;b:RosterTab5",
	"effectif-prets|r:Effectif;e:roster,immersive_tab,6",
	"effectif-fin-contrat|r:Effectif;b:RosterTab0;b:RosterChip_fin",
	"effectif-tous|r:Effectif;b:RosterTab0;b:RosterChip_tous",
	"vestiaire-week|r:Vestiaire;b:LockerTab_week",
	"vestiaire-people|r:Vestiaire;b:LockerTab_people",
	"vestiaire-history|r:Vestiaire;b:LockerTab_history",
	"compo-composition|r:Composition;b:TacticsTab0",
	"compo-consignes|r:Composition;b:TacticsTab1",
	"compo-phases|r:Composition;b:TacticsTab2",
	"compo-finisseurs|r:Composition;b:TacticsTab5",
	"compo-entrainement|r:Composition;b:TacticsTab4",
	"compo-vue-face|r:Composition;b:TacticsTab0;b:TacticsVue_face",
	"compo-vue-doublures|r:Composition;b:TacticsTab0;b:TacticsVue_doublures",
	"compo-vue-premiere|r:Composition;b:TacticsTab0;b:TacticsVue_premiere",
	"compo-vue-feuille|r:Composition;b:TacticsTab0;b:TacticsVue_feuille",
	"preparation-dossier|r:Préparation;b:PreparationTabDossier",
	"preparation-consignes|r:Préparation;b:PreparationTabConsignes",
	"preparation-entrainement|r:Préparation;b:PreparationTabEntrainement",
	"plan-de-jeu-0|r:Plan de jeu;b:PlaybookTabButton_0",
	"plan-de-jeu-1|r:Plan de jeu;b:PlaybookTabButton_1",
	"plan-de-jeu-2|r:Plan de jeu;b:PlaybookTabButton_2",
	"avant-match|r:Match",
	"recrutement-base|r:Recrutement;b:MarketTabBase",
	"recrutement-plan|r:Recrutement;b:MarketTabPlan",
	"recrutement-xv|r:Recrutement;b:MarketTabXV",
	"recrutement-recherches|r:Recrutement;b:MarketTabRecherches",
	"recrutement-encours|r:Recrutement;b:MarketTabEnCours",
	"recrutement-base-offres|r:Recrutement;b:MarketTabBase;b:BaseOffres",
	"recrutement-base-marcheclubs|r:Recrutement;b:MarketTabBase;b:BaseMarcheClubs",
	"recrutement-base-mission|r:Recrutement;b:MarketTabBase;b:BaseMission",
	"recrutement-base-releve|r:Recrutement;b:MarketTabBase;b:BaseReleve",
	"recrutement-base-fins|r:Recrutement;b:MarketTabBase;b:BaseFins",
	"recrutement-base-filtres|r:Recrutement;b:MarketTabBase;b:BaseFiltres",
	"recrutement-base-vuedetaillee|r:Recrutement;b:MarketTabBase;b:BaseVueDetaillee",
	"transferts|r:Recrutement;transferts",
	"negociation|r:Recrutement;marche",
	"suivi|r:Suivi;b:SuiviOnglet_tous",
	"club-overview|r:Club;b:ClubTab_overview",
	"club-jeu|r:Club;b:ClubTab_jeu",
	"club-direction|r:Club;b:ClubTab_direction",
	"club-infrastructure|r:Club;b:ClubTab_infrastructure",
	"club-staff|r:Club;b:ClubTab_staff",
	"club-organigramme|r:Club;b:ClubTab_organigramme",
	"club-history|r:Club;b:ClubTab_history",
	"staff-services|r:Staff;b:StaffVue_services",
	"staff-tous|r:Staff;b:StaffVue_tous",
	"staff-responsabilites|r:Staff;b:StaffVue_responsabilites",
	"travail-du-club|r:Travail du club",
	"strategie-0|r:Stratégie;b:StrategyTab_0",
	"strategie-1|r:Stratégie;b:StrategyTab_1",
	"strategie-2|r:Stratégie;b:StrategyTab_2",
	"finances-summary|r:Finances;b:FinanceTab_summary",
	"finances-cash|r:Finances;b:FinanceTab_cash",
	"finances-wages|r:Finances;b:FinanceTab_wages",
	"finances-transfers|r:Finances;b:FinanceTab_transfers",
	"finances-budget|r:Finances;b:FinanceTab_budget",
	"finances-clubs|r:Finances;b:FinanceTab_clubs",
	"classements|r:Classements",
	"competitions-competitionplayoffs|r:Classements;b:CompetitionPlayoffs",
	"competitions-competitionstats|r:Classements;b:CompetitionStats",
	"competitions-competitionmonde|r:Classements;b:CompetitionMonde",
	"competitions-competitionrevue|r:Classements;b:CompetitionRevue",
	"competitions-openarchives|r:Classements;b:OpenArchives",
	"calendrier-liste|r:Calendrier;b:CalendarView_liste",
	"calendrier-mois|r:Calendrier;b:CalendarView_mois",
	"rivalites-0|r:Rivalités;b:RivalryTab0",
	"rivalites-1|r:Rivalités;b:RivalryTab1",
	"rivalites-2|r:Rivalités;b:RivalryTab2",
	"rivalites-3|r:Rivalités;b:RivalryTab3",
	"formation|r:Formation",
	"formation-onglet-0|r:Formation;b:AcademyImmersiveTab0",
	"formation-onglet-1|r:Formation;b:AcademyImmersiveTab1",
	"formation-onglet-2|r:Formation;b:AcademyImmersiveTab2",
	"formation-onglet-3|r:Formation;b:AcademyImmersiveTab3",
	"formation-pros|r:Formation;b:AcademyImmersiveTab0;b:AcademyGroup_professional",
	"formation-tous|r:Formation;b:AcademyImmersiveTab0;b:AcademyGroup_academy",
	"centre|r:Centre",
	"suivi-des-jeunes|r:Suivi des jeunes",
	"carriere-summary|r:Carrière;b:CareerTab_summary",
	"carriere-plan|r:Carrière;b:CareerTab_plan",
	"carriere-details|r:Carrière;b:CareerTab_details",
	"selections-callups|r:Sélections;b:InternationalTab_callups",
	"selections-editions|r:Sélections;b:InternationalTab_editions",
	"selections-offers|r:Sélections;b:InternationalTab_offers",
	"selections-availability|r:Sélections;b:InternationalTab_availability",
	"reglages|r:Réglages",
	"fiche-joueur-0|r:Effectif;j:0;b:FullPlayerTab0",
	"fiche-joueur-2|r:Effectif;j:0;b:FullPlayerTab2",
	"fiche-joueur-3|r:Effectif;j:0;b:FullPlayerTab3",
	"fiche-joueur-4|r:Effectif;j:0;b:FullPlayerTab4",
	"fiche-joueur-7|r:Effectif;j:0;b:FullPlayerTab7",
	"fiche-joueur-5|r:Effectif;j:0;b:FullPlayerTab5",
	"fiche-joueur-6|r:Effectif;j:0;b:FullPlayerTab6",
	"fiche-joueur-b-0|r:Effectif;j:25;b:FullPlayerTab0",
	"fiche-joueur-c-0|r:Effectif;j:12;b:FullPlayerTab0",
	"fiche-club|r:Classements;c:103",
	"noms-longs-effectif-ensemble|longs;r:Effectif;b:RosterTab0",
	"noms-longs-effectif-condition|longs;r:Effectif;b:RosterTab1",
	"noms-longs-effectif-developpement|longs;r:Effectif;b:RosterTab3",
]
const NOMS_LONGS: Array[String] = ["Jean-Baptiste Etcheverry-Larralde", "Maximilien de Saint-Exupéry-Delacroix", "Alasdair MCCULLOCH", "Christophe-Emmanuel Vandenbroucke"]
const AGGRAVATION := 4.0
const Plus = preload("helpers/plancher-vues-plus.gd")
const SEULEMENT_720: Array[String] = ["plus-organigramme-cercle"]
const TAILLES := {"720": Vector2i(1280, 720), "1080": Vector2i(1920, 1080), "1440": Vector2i(2560, 1440), "900": Vector2i(1440, 900), "1200": Vector2i(1920, 1200)}
## Tailles 16:10 (scripts/captures-ecrans.cjs, à la demande) : pas de relevé à elles, celui des tailles 16:9 voisines.
const VOISINES := {"900": ["720", "1080"], "1200": ["1080"]}
var TAILLE := Vector2i(1280, 720)
var hauteur := "720"
var deja_la: Dictionary = {}
var releve: Dictionary = {}
## Relevé de référence absent (prise du relevé sur main) : le journal porte le relevé entier sur une ligne, sans le détail.
var sans_releve := false
var mesures: Dictionary = {}
var mesures_vues: Dictionary = {}
var sans_mesures := false
var effectif_reel: Array = []
var chiffres := RegEx.create_from_string("[0-9a-f]{8,}|[0-9]+")

func run() -> void:
	root.size = Vector2i(1920, 1080)
	var dossier: String = (get_script() as Script).resource_path.get_base_dir()
	if TAILLES.has(OS.get_environment("CD_PLANCHER_TAILLE")): hauteur = OS.get_environment("CD_PLANCHER_TAILLE")
	TAILLE = TAILLES[hauteur]
	var reference: String = dossier.path_join("helpers/plancher-deja-la-%s.json" % hauteur)
	var lu: Variant = JSON.parse_string(FileAccess.get_file_as_string(reference)) if FileAccess.file_exists(reference) else null
	if lu is Dictionary: deja_la = lu
	elif VOISINES.has(hauteur):
		for voisine: String in VOISINES[hauteur]:
			var connu: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dossier.path_join("helpers/plancher-deja-la-%s.json" % voisine)))
			for cle: String in connu: deja_la[cle] = (deja_la.get(cle, []) as Array) + (connu[cle] as Array)
	else: sans_releve = true
	var etalon: String = dossier.path_join("helpers/plancher-mesures-%s.json" % hauteur)
	var mesure_lue: Variant = JSON.parse_string(FileAccess.get_file_as_string(etalon)) if FileAccess.file_exists(etalon) else null
	if mesure_lue is Dictionary: mesures = mesure_lue
	else: sans_mesures = true
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	app._command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	await wait_idle()
	await Flow.settle_club_meetings(app, self, check)
	close_gabi()
	root.size = TAILLE
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(TAILLE)
	await settle(8)
	essai_filets()
	# Captures en rendu logiciel : seules les images enregistrées sont dessinées.
	if not sortie.is_empty() and DisplayServer.get_name() != "headless": RenderingServer.render_loop_enabled = false
	var seules := OS.get_environment("CD_PLANCHER_VUES")
	var faites := 0
	var petits_total := 0
	var nouveaux_total := 0
	var toutes: Array = VUES + Plus.VUES_PLUS
	if not seules.is_empty(): toutes += Plus.VUES_DEMANDE
	for i in toutes.size():
		var morceaux: PackedStringArray = str(toutes[i]).split("|")
		if not seules.is_empty():
			if not morceaux[0] in seules.split(","): continue
		# Fenêtre qui n'existe qu'à 1280 × 720 (aux grandes tailles, son contenu est dans la page).
		if hauteur != "720" and morceaux[0] in SEULEMENT_720: continue
		var bilan: Array = await vue(morceaux[0], morceaux[1].split(";"))
		faites += 1
		petits_total += int(bilan[0])
		nouveaux_total += int(bilan[1])
	var fichier := OS.get_environment("CD_PLANCHER_RELEVE")
	if not fichier.is_empty():
		var f := FileAccess.open(fichier, FileAccess.WRITE)
		f.store_string(JSON.stringify(releve, "\t", true) + "\n")
		f.close()
		print("PLANCHER-TOUS : relevé écrit dans ", fichier)
	if sans_releve: print("PLANCHER-TOUS-RELEVE ", hauteur, " ", JSON.stringify(releve))
	print("PLANCHER-TOUS-MESURES ", hauteur, " ", JSON.stringify(mesures_vues))
	print("PLANCHER-TOUS : ", faites, " vues à %d × %d, " % [TAILLE.x, TAILLE.y], petits_total, " textes sous 12 px réels, ", nouveaux_total, " défauts de mise en page nouveaux")
	print("PLANCHER-TOUS : ", controles, " contrôles ; ", echecs.size(), " échec(s)")
	if app != null: app.bridge.stop()
	quit(0 if echecs.is_empty() else 1)

func bouton(texte: String) -> BaseButton:
	var meilleur: BaseButton = null
	for n: Node in app.find_children("*", "BaseButton", true, false):
		var b := n as BaseButton
		if not b.is_visible_in_tree() or b.disabled: continue
		if str(b.name) != texte and str(b.get("text")).strip_edges() != texte: continue
		if meilleur == null or b.get_global_rect().position.y < meilleur.get_global_rect().position.y: meilleur = b
	return meilleur

func vue(nom: String, pas: PackedStringArray) -> Array:
	close_gabi()
	var atteinte := true
	for etape: String in pas:
		var genre := etape.get_slice(":", 0)
		var valeur := etape.get_slice(":", 1)
		match genre:
			"r": app._navigate(valeur)
			"b":
				var b := bouton(valeur)
				if b == null: atteinte = false
				else: b.pressed.emit()
			"e":
				var e := valeur.split(",")
				if not app.management_ui.get(e[0]) is Dictionary: app.management_ui[e[0]] = {}
				app.management_ui[e[0]][e[1]] = int(e[2])
				app._render(false)
			"j":
				var effectif: Array = app.model.get("squad", [])
				if effectif.size() <= int(valeur): atteinte = false
				else: app.navigation_controller.open_entity({"kind": "player", "id": str(effectif[int(valeur)].id)})
			"c": app.navigation_controller.open_entity({"kind": "club", "id": valeur})
			"marche":
				var cible: Dictionary = {}
				for j: Variant in app.model.get("market", []):
					if j is Dictionary and bool(j.get("available", false)): cible = j; break
				if cible.is_empty(): atteinte = false
				else: app.SquadViews.contract(app, cible, true)
			"longs": noms_longs()
			"transferts": load("res://ui/immersive08/transfert_kit.gd").ouvrir_liste(app, "tous")
			_:
				if not Plus.etape(app, self, genre, valeur): atteinte = false
		await settle(6)
	close_gabi()
	await settle(3)
	if atteinte and nom.begins_with("plus-"): atteinte = Plus.ouverte(app, nom)
	check(atteinte, "[%s] : vue atteinte (%s)" % [nom, ";".join(pas)])
	if not atteinte:
		if nom.begins_with("plus-"): Plus.fermer(app, self)
		return [0, 0]
	# Contrats en deux colonnes : la page garde sa hauteur, son bas ne passe pas sous le pied de page (25/12/2026).
	if nom == "effectif-contrats" and TAILLE.x >= 1920:
		var contrats := app.find_child("ContractReview", true, false) as Control
		var pied := app.find_child("ImmersiveFooter", true, false) as Control
		check(contrats != null and pied != null and zone_de(contrats).end.y <= zone_de(pied).position.y, "[%s] : bas des contrats (%s) au-dessus du pied de page (%s)" % [nom, str(zone_de(contrats).end.y) if contrats != null else "?", str(zone_de(pied).position.y) if pied != null else "?"])
	# Plancher : comme la suite des écrans principaux.
	var petits: Array[String] = []
	var presents := 0
	for n: Node in app.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or c.size.x < 1.0 or c.size.y < 1.0: continue
		var texte := ""
		var corps := 0
		if c is Label or c is Button:
			texte = str(c.get("text"))
			corps = c.get_theme_font_size("font_size")
		elif c is LineEdit:
			texte = str(c.get("text")) + str(c.get("placeholder_text"))
			corps = c.get_theme_font_size("font_size")
		elif c is RichTextLabel:
			texte = (c as RichTextLabel).get_parsed_text()
			corps = c.get_theme_font_size("normal_font_size")
		if texte.strip_edges().is_empty(): continue
		presents += 1
		var reel := float(corps) * absf(c.get_global_transform_with_canvas().get_scale().y)
		if reel < PLANCHER: petits.append("%s « %s » %.1f px" % [nom_lisible(c), texte.strip_edges().left(34), reel])
	petits = unique(petits)
	check(presents > 5, "[%s] : la vue affiche du texte (%d)" % [nom, presents])
	if not sans_releve:
		for ligne: String in petits.slice(0, 8): print("PLANCHER-TOUS-PETIT [", nom, "] : ", ligne)
	check(petits.is_empty(), "[%s] : aucun texte sous 12 px réels (%d) %s" % [nom, petits.size(), str(petits.slice(0, 4))])
	# Mise en page : tout défaut absent du relevé de main fait échouer.
	var longs := nom.begins_with("noms-longs-")
	var connus: Array = deja_la.get(nom.trim_prefix("noms-longs-"), []).duplicate()
	if longs: connus.append_array(deja_la.get(nom, []))
	var etalon: Dictionary = mesures.get(nom, {})
	var vus := {}
	var coupes := {}
	var nouveaux: Array[String] = []
	for d: Array in defauts():
		var signature: String = d[0]
		if longs and signature.begins_with("points de suspension"): continue
		if signature.begins_with("points de suspension"): coupes[signature] = int(coupes.get(signature, 0)) + 1
		var mesure := roundi(float(d[2])) if d.size() > 2 else 0
		if mesure > 0:
			if not mesures_vues.has(nom): mesures_vues[nom] = {}
			mesures_vues[nom][signature] = maxi(mesure, int(mesures_vues[nom].get(signature, 0)))
			if not sans_mesures and connus.has(signature) and mesure > float(etalon.get(signature, 0)) + AGGRAVATION and not vus.has("aggravé " + signature):
				vus["aggravé " + signature] = true
				nouveaux.append("aggravé (%d px, relevé %d) : %s ⟦%s⟧" % [mesure, int(etalon.get(signature, 0)), d[1], signature])
		if vus.has(signature): continue
		vus[signature] = true
		if not connus.has(signature): nouveaux.append("%s ⟦%s⟧" % [d[1], signature])
	# Liste déjà relevée : le nombre de textes coupés ne monte pas.
	for signature: String in coupes:
		if not mesures_vues.has(nom): mesures_vues[nom] = {}
		mesures_vues[nom]["nombre " + signature] = coupes[signature]
		if not sans_mesures and connus.has(signature) and coupes[signature] > int(etalon.get("nombre " + signature, 0)):
			nouveaux.append("%d textes coupés au lieu de %d ⟦%s⟧" % [coupes[signature], int(etalon.get("nombre " + signature, 0)), signature])
	var cles: Array = vus.keys().filter(func(k: String) -> bool: return not k.begins_with("aggravé "))
	cles.sort()
	releve[nom] = cles
	if not sans_releve:
		for ligne: String in nouveaux: print("PLANCHER-TOUS-DEFAUT [", nom, "] : ", ligne)
	check(nouveaux.is_empty(), "[%s] : aucun défaut de mise en page nouveau (%d) %s" % [nom, nouveaux.size(), str(nouveaux.slice(0, 1 if sans_releve else 5))])
	if not OS.get_environment("CD_PLANCHER_DUMP").is_empty(): _dump(nom)
	if not sortie.is_empty() and DisplayServer.get_name() != "headless":
		# Guide des premiers pas : il assombrit la page, on le rend transparent (comme helpers/coque_tenue.gd).
		var guide := app.get_node_or_null("GabiGuidage") as CanvasItem
		if guide != null: guide.modulate.a = 0.0
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		RenderingServer.render_loop_enabled = false
		root.get_texture().get_image().save_png(sortie.path_join("%s-%dx%d.png" % [nom, TAILLE.x, TAILLE.y]))
	if nom.begins_with("plus-"):
		Plus.fermer(app, self)
		await settle(3)
	if longs:
		app.model["squad"] = effectif_reel
		app._render(false)
		await settle(3)
	return [petits.size(), nouveaux.size()]

## Effectif de la vue « noms longs » : copie de l'effectif, rendue ensuite à l'identique.
func noms_longs() -> void:
	effectif_reel = app.model.get("squad", [])
	var copie := effectif_reel.duplicate(true)
	for i in copie.size():
		var joueur: Dictionary = copie[i]
		joueur["name"] = NOMS_LONGS[i % NOMS_LONGS.size()]
		if i % 5 == 0: joueur["injury"] = 3
		if i % 3 == 0: joueur["sale"] = {"listed": true}
	app.model["squad"] = copie

func manque(c: Control) -> float:
	var police := c.get_theme_font("font")
	var voulu := police.get_string_size(str(c.get("text")), HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x
	return maxf(1.0, voulu - c.size.x) * absf(c.get_global_transform_with_canvas().get_scale().x)

## Nom stable d'un nœud : sans numéro ni identifiant ; un nœud nommé par Godot prend sa classe, son rang et son parent nommé.
func nom_stable(c: Control) -> String:
	var morceaux: Array[String] = []
	var n: Node = c
	var pas := 0
	while n != null and n != app and pas < 8:
		var nom := str(n.name)
		if not nom.begins_with("@"):
			morceaux.push_front(chiffres.sub(nom, "#", true))
			break
		morceaux.push_front("%s[%d]" % [n.get_class(), n.get_index()] if pas == 0 else n.get_class())
		n = n.get_parent()
		pas += 1
	return "/".join(morceaux)

func signe(genre: String, a: Control, b: Control = null) -> String:
	if b == null: return genre + " | " + nom_stable(a)
	var noms := [nom_stable(a), nom_stable(b)]
	noms.sort()
	return "%s | %s | %s" % [genre, noms[0], noms[1]]

func zone_de(c: Control) -> Rect2:
	return c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)

## Texte sur plusieurs lignes : encre de chaque ligne réellement composée ; « coupe » si la fin du texte n'est pas affichée.
func encre_lignes(l: Label) -> Dictionary:
	if not l.has_method("get_character_bounds") or l.text.strip_edges().is_empty(): return {}
	var lignes := {}
	var dernier_visible := true
	var longueur := mini(l.text.length(), 600)
	for i in longueur:
		if l.text[i] == " " or l.text[i] == "\n": continue
		var b: Rect2 = l.get_character_bounds(i)
		dernier_visible = b.size.x > 0.0 and b.size.y > 0.0
		if not dernier_visible: continue
		var cle := int(round(b.position.y))
		lignes[cle] = (lignes[cle] as Rect2).merge(b) if lignes.has(cle) else b
	var rects: Array[Rect2] = []
	for cle: int in lignes:
		var b: Rect2 = lignes[cle]
		rects.append(l.get_global_transform_with_canvas() * Rect2(b.position.x, b.position.y + b.size.y * .3, b.size.x, b.size.y * .5))
	if rects.is_empty(): return {}
	return {"noeud": l, "texte": l.text.strip_edges().replace("\n", " ").left(34), "rects": rects, "points": not dernier_visible and longueur == l.text.length()}

func cadre_visible(c: Control) -> bool:
	var style: StyleBox = null
	if c is Button: style = c.get_theme_stylebox("normal")
	elif c is Panel or c is PanelContainer: style = c.get_theme_stylebox("panel")
	var plat := style as StyleBoxFlat
	if plat == null: return false
	return plat.bg_color.a > .08 or (plat.border_color.a > .2 and plat.border_width_bottom + plat.border_width_top > 0)

## Texte de la page en partie glissé sous une fenêtre posée dessus (fond opaque d'au moins 200 × 150 px) : hors mise en page.
func sous_fenetre(c: Control, rects: Array) -> bool:
	for f: Control in fonds:
		if f == c or f.is_ancestor_of(c) or c.is_ancestor_of(f) or not f.is_greater_than(c): continue
		var z := zone_de(f)
		if z.size.x < 200.0 or z.size.y < 150.0: continue
		for r: Rect2 in rects:
			if z.intersects(r): return true
	return false

## Le morceau de filet qui croise ce texte est entièrement sous une fenêtre opaque posée dessus : personne ne le voit.
## (Accord de Léo, 31/12/2026.) Un voile, une fenêtre à demi transparente ou un filet peint par-dessus ne cachent rien.
func filet_cache(filet: Control, texte: Rect2) -> bool:
	var morceau := zone_de(filet).intersection(texte)
	for f: Control in fonds:
		if f == filet or f.is_ancestor_of(filet) or filet.is_ancestor_of(f) or not f.is_greater_than(filet): continue
		if (f is Panel or f is PanelContainer) and opaque(f) and zone_de(f).encloses(morceau): return true
	return false

func opaque(c: Control) -> bool:
	var style := c.get_theme_stylebox("panel") as StyleBoxFlat
	var alpha: float = style.bg_color.a * c.self_modulate.a if style != null and style.draw_center else 0.0
	var n: Node = c
	while n is CanvasItem:
		alpha *= (n as CanvasItem).modulate.a
		n = n.get_parent()
	return alpha > .99

## Le contrôle des filets voit toujours un vrai défaut : seul un filet sous une fenêtre opaque est ignoré.
func essai_filets() -> void:
	var page := Control.new()
	app.add_child(page)
	page.size = Vector2(600, 400)
	var poser_fond := func(alpha: float) -> Panel:
		var p := Panel.new()
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0, 0, 0, alpha)
		p.add_theme_stylebox_override("panel", style)
		page.add_child(p)
		p.position = Vector2(50, 50)
		p.size = Vector2(400, 200)
		return p
	var filet := ColorRect.new()
	page.add_child(filet)
	filet.position = Vector2(20, 100)
	filet.size = Vector2(500, 1)
	var fenetre: Panel = poser_fond.call(1.0)
	var sur := page.get_global_transform_with_canvas() * Rect2(100, 90, 80, 20)
	var bord := page.get_global_transform_with_canvas() * Rect2(20, 90, 80, 20)
	fonds.assign([fenetre])
	check(filet_cache(filet, sur), "Filet sous une fenêtre opaque : ignoré")
	check(not filet_cache(filet, bord), "Filet qui dépasse de la fenêtre sous le texte : signalé")
	page.move_child(filet, -1)
	check(not filet_cache(filet, sur), "Filet peint par-dessus la fenêtre : signalé")
	page.move_child(filet, 0)
	fenetre.modulate.a = .8
	check(not filet_cache(filet, sur), "Fenêtre à demi transparente : filet signalé")
	fonds.clear()
	page.free()

## Tous les défauts de la vue : [signature, phrase lisible].
func defauts() -> Array:
	relever_fonds()
	var ecran := Rect2(Vector2.ZERO, Vector2(TAILLE))
	# Voile ou fond plein écran posé sur la page (menu pause, carrières, copies) : ce qui est dessous n'est plus dans la mise en page.
	for n: Node in app.find_children("*", "ColorRect", true, false):
		var voile := n as ColorRect
		if voile.is_visible_in_tree() and peint(voile) and voile.color.a >= .5 and zone_de(voile).get_area() >= ecran.get_area() * .5: fonds.append(voile)
	var scene_gabi := app.find_child("GabiScene", true, false)
	var fautes: Array = []
	var textes: Array[Dictionary] = []
	var boites: Array[Control] = []
	var filets: Array[Control] = []
	var filets_debout: Array[Control] = []
	var icones: Array[Control] = []
	for n: Node in app.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or c.size.x < 1.0 or not peint(c): continue
		# Scène d'accueil de Gabi : posée par-dessus la page, selon le moment ; hors mise en page.
		if scene_gabi != null and scene_gabi.is_ancestor_of(c): continue
		var zone := zone_de(c)
		if not ecran.intersects(zone): continue
		if c is Label or c is Button:
			var e := encre(c)
			if not e.is_empty(): e["rects"] = [e.rect]
			elif c is Label: e = encre_lignes(c as Label)
			if not e.is_empty() and a_l_ecran(c, (e.rects[0] as Rect2).get_center()) and not sous_fenetre(c, e.rects) and e.rects.any(func(r: Rect2): return ecran.intersects(r)): textes.append(e)
		if not a_l_ecran(c, zone.get_center()): continue
		if (c is Panel or c is ColorRect) and zone.size.y <= 2.6 and zone.size.x >= 40.0: filets.append(c)
		elif zone.size.x <= 2.6 and zone.size.y >= 16.0 and ((c is ColorRect and (c as ColorRect).color.a > .05) or (c is Panel and cadre_visible(c))): filets_debout.append(c)
		elif c is TextureRect and zone.size.x <= 24.0 and zone.size.y <= 24.0 and zone.size.x >= 6.0: icones.append(c)
		elif (c is Panel or c is PanelContainer or c is Button) and zone.size.y >= 10.0 and zone.size.y <= 60.0 and zone.size.x <= 320.0 and cadre_visible(c):
			if (c is Button and not str(c.get("text")).strip_edges().is_empty()) or c.get_children().any(func(f: Node): return f is Label and not (f as Label).text.strip_edges().is_empty()): boites.append(c)
	for e: Dictionary in textes:
		var c: Control = e.noeud
		if e.points: fautes.append([signe("points de suspension", c), "points de suspension « %s »" % e.texte, manque(c)])
		for r: Rect2 in e.rects:
			var cadre := ecran
			var a: Node = c.get_parent()
			var hors := false
			var haut_coupe := false
			while a is Control:
				var p := a as Control
				var defile := p is ScrollContainer and (p as ScrollContainer).horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED
				if defile: break
				if p.clip_contents or p is ScrollContainer or p.name == "RosterTuilesTotaux":
					var zone := zone_de(p)
					if r.get_center().y < zone.position.y or r.get_center().y > zone.end.y: hors = true
					else:
						cadre = cadre.intersection(Rect2(zone.position.x, cadre.position.y, zone.size.x, cadre.size.y))
						# Une liste qui défile coupe ses lignes du bord : seul un cadre fixe compte en hauteur.
						if not p is ScrollContainer and not _dans_defilement(p) and (r.position.y < zone.position.y - 1.0 or r.end.y > zone.end.y + 1.0): haut_coupe = true
				a = a.get_parent()
			if hors: continue
			if r.position.x < cadre.position.x - 1.0 or r.end.x > cadre.end.x + 1.0:
				fautes.append([signe("rogné", c), "rogné « %s » (%.0f–%.0f hors de %.0f–%.0f)" % [e.texte, r.position.x, r.end.x, cadre.position.x, cadre.end.x], maxf(cadre.position.x - r.position.x, r.end.x - cadre.end.x)])
			if haut_coupe: fautes.append([signe("rogné en hauteur", c), "rogné en hauteur « %s »" % e.texte])
			for f: Node in c.get_parent().get_children():
				var jauge := f as Panel
				if jauge == null or jauge == c or not jauge.is_visible_in_tree(): continue
				var zone := zone_de(jauge)
				if zone.size.y <= 8.0 and zone.size.y > 2.6 and zone.size.x >= 30.0 and zone.size.x <= 300.0 and r.grow_individual(2, 0, 2, 0).intersects(zone):
					fautes.append([signe("sur une jauge", c), "sur une jauge « %s »" % e.texte])
			for filet: Control in filets:
				if filet.is_ancestor_of(c) or c.is_ancestor_of(filet): continue
				if r.grow_individual(0, 1.0, 0, 1.0).intersects(zone_de(filet)) and not filet_cache(filet, r.grow_individual(0, 1.0, 0, 1.0)): fautes.append([signe("sur un filet", c, filet), "sur un filet « %s »" % e.texte])
			# Séparateur vertical entre deux tuiles : le texte garde 3 px d'air.
			for filet: Control in filets_debout:
				if filet.is_ancestor_of(c) or c.is_ancestor_of(filet): continue
				if r.grow_individual(3.0, 0, 3.0, 0).intersects(zone_de(filet)): fautes.append([signe("contre un filet vertical", c, filet), "contre un filet vertical « %s »" % e.texte])
			# Le cadre peint le plus proche (pastille, bouton, tuile) contient son texte.
			var boite: Node = c if c is Button else c.get_parent()
			var niveau := 0
			while boite is Control and niveau < 3:
				if cadre_visible(boite as Control):
					var zone := zone_de(boite as Control)
					if zone.size.y <= 80.0 and (r.position.x < zone.position.x - .5 or r.end.x > zone.end.x + .5 or r.position.y < zone.position.y - .5 or r.end.y > zone.end.y + .5) and zone.intersects(r):
						fautes.append([signe("sort de son cadre", c), "sort de son cadre « %s »" % e.texte])
					break
				boite = boite.get_parent()
				niveau += 1
	for i in textes.size():
		var x: Dictionary = textes[i]
		var cx: Control = x.noeud
		for j in range(i + 1, textes.size()):
			var y: Dictionary = textes[j]
			var cy: Control = y.noeud
			if cx.is_ancestor_of(cy) or cy.is_ancestor_of(cx): continue
			var touche := false
			var colle := false
			var recouvre := 0.0
			for rx: Rect2 in x.rects:
				var large := rx.grow_individual(1.5, 0, 1.5, 0)
				for ry: Rect2 in y.rects:
					if x.texte == y.texte and rx.position.distance_to(ry.position) < 4.0: continue
					if large.intersects(ry):
						touche = true
						recouvre = maxf(recouvre, large.intersection(ry).size.x)
					# L'une sous l'autre sans air : moins de 1,5 px entre les deux encres, sur 4 px de large au moins.
					elif minf(rx.end.x, ry.end.x) - maxf(rx.position.x, ry.position.x) >= 4.0 and maxf(rx.position.y, ry.position.y) - minf(rx.end.y, ry.end.y) < 1.5: colle = true
			if touche: fautes.append([signe("se touchent", cx, cy), "se touchent « %s » et « %s »" % [x.texte, y.texte], recouvre])
			elif colle: fautes.append([signe("lignes collées", cx, cy), "lignes collées « %s » et « %s »" % [x.texte, y.texte]])
	_champs(fautes)
	# Un bloc entier de la page masqué faute de place (« Pressentis » aux Sélections).
	for n: Node in app.find_children("InternationalPressentis", "Control", true, false):
		var bloc := n as Control
		if not bloc.visible and bloc.get_parent() is Control and (bloc.get_parent() as Control).is_visible_in_tree():
			fautes.append(["bloc masqué | " + str(bloc.name), "bloc masqué %s" % bloc.name])
	# Le (i) d'une ligne de l'Effectif commence après la boîte du nom : un nom élargi passerait dessous.
	for n: Node in app.find_children("RosterNom", "Label", true, false):
		var nom_ligne := n as Label
		if not nom_ligne.is_visible_in_tree() or not a_l_ecran(nom_ligne, zone_de(nom_ligne).get_center()): continue
		for frere: Node in nom_ligne.get_parent().get_children():
			if not frere.has_meta("carte_info"): continue
			var depasse := zone_de(nom_ligne).end.x - zone_de(frere as Control).position.x
			if depasse > .5 and encre(nom_ligne).rect.end.x > zone_de(frere as Control).position.x + .5:
				fautes.append([signe("nom sous le (i)", nom_ligne), "nom sous le (i) « %s »" % nom_ligne.text, depasse])
	# Un bouton à texte posé dans un cadre peint (en-tête de tableau, bandeau) ne dépasse pas de ce cadre en hauteur.
	for e: Dictionary in textes:
		var b := e.noeud as Button
		if b == null or not b.get_parent() is Control or not cadre_visible(b.get_parent() as Control): continue
		var zb := zone_de(b)
		var zp := zone_de(b.get_parent() as Control)
		if zp.size.y <= 80.0 and (zb.position.y < zp.position.y - 1.0 or zb.end.y > zp.end.y + 1.0): fautes.append([signe("dépasse de son cadre", b), "dépasse de son cadre « %s » (%.1f px de haut dans %.1f)" % [e.texte, zb.size.y, zp.size.y]])
	for boite: Control in boites:
		var zone := zone_de(boite)
		for e: Dictionary in textes:
			var c: Control = e.noeud
			if c == boite or boite.is_ancestor_of(c) or c.is_ancestor_of(boite): continue
			if e.rects.any(func(r: Rect2): return zone.grow(-.5).intersects(r)): fautes.append([signe("texte sur une pastille", c, boite), "« %s » sur la pastille %s" % [e.texte, nom_lisible(boite)]])
			# À côté d'une pastille ou d'un bouton : 3 px d'air au moins.
			elif e.rects.any(func(r: Rect2): return r.grow_individual(3.0, 0, 3.0, 0).intersects(zone)): fautes.append([signe("texte collé à une pastille", c, boite), "« %s » collé à la pastille %s" % [e.texte, nom_lisible(boite)]])
		for icone: Control in icones:
			if not boite.is_ancestor_of(icone) and not icone.is_ancestor_of(boite) and zone.grow(-.5).intersects(zone_de(icone)):
				fautes.append([signe("icône sur une pastille", icone, boite), "icône %s sur la pastille %s" % [nom_lisible(icone), nom_lisible(boite)]])
	for icone: Control in icones:
		var zone := zone_de(icone)
		for e: Dictionary in textes:
			var c: Control = e.noeud
			if c.is_ancestor_of(icone) or icone.is_ancestor_of(c): continue
			if e.rects.any(func(r: Rect2): return zone.grow(-1.5).intersects(r)): fautes.append([signe("icône sur un texte", icone, c), "icône %s sur « %s »" % [nom_lisible(icone), e.texte]])
	# Pastilles et boutons voisins : un écart reste entre eux (côte à côte sur la même rangée).
	for i in boites.size():
		var a := boites[i]
		var za := zone_de(a)
		for j in range(i + 1, boites.size()):
			var b := boites[j]
			if a.is_ancestor_of(b) or b.is_ancestor_of(a): continue
			var zb := zone_de(b)
			var commun := minf(za.end.y, zb.end.y) - maxf(za.position.y, zb.position.y)
			if commun < minf(za.size.y, zb.size.y) * .5: continue
			var ecart := maxf(za.position.x, zb.position.x) - minf(za.end.x, zb.end.x)
			# Moins de 3 px réels entre deux pastilles ou deux boutons : leurs contours se confondent.
			if ecart < 3.0 and ecart > -minf(za.size.x, zb.size.x) * .9: fautes.append([signe("collés", a, b), "collés : %s et %s (écart %.1f)" % [nom_lisible(a), nom_lisible(b), ecart]])
	return fautes

func _dans_defilement(c: Control) -> bool:
	var a: Node = c.get_parent()
	while a is Control:
		if a is ScrollContainer: return true
		a = a.get_parent()
	return false

func _champs(fautes: Array) -> void:
	for n: Node in app.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or not peint(c) or not (c is LineEdit or c is Button): continue
		if not a_l_ecran(c, zone_de(c).get_center()): continue
		var texte := ""
		var dispo := c.size.x
		var style := c.get_theme_stylebox("normal")
		if style != null: dispo -= style.get_margin(SIDE_LEFT) + style.get_margin(SIDE_RIGHT)
		if c is LineEdit:
			var champ := c as LineEdit
			texte = champ.text if not champ.text.is_empty() else champ.placeholder_text
			if champ.clear_button_enabled and not champ.text.is_empty(): dispo -= champ.get_theme_icon("clear").get_width()
		else:
			var b := c as Button
			if b.autowrap_mode != TextServer.AUTOWRAP_OFF or "\n" in b.text or (b.icon == null and not b is OptionButton and not b.clip_text): continue
			texte = b.text
			var separation := b.get_theme_constant("h_separation")
			if b is OptionButton: dispo -= b.get_theme_icon("arrow").get_width() + separation
			if b.icon != null:
				var large := b.icon.get_width()
				var maximum := b.get_theme_constant("icon_max_width")
				if maximum > 0: large = mini(large, maximum)
				dispo -= large + separation
		if texte.strip_edges().is_empty(): continue
		var voulu := c.get_theme_font("font").get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x
		if voulu > dispo + 1.0: fautes.append([signe("champ ou menu coupé", c), "champ ou menu coupé « %s » (%.0f pour %.0f)" % [texte.left(34), voulu, dispo], voulu - dispo])

## Aide de mise au point (CD_PLANCHER_DUMP=<dossier>) : tous les nœuds visibles de la vue, avec leur zone et leur encre.
func _dump(nom: String) -> void:
	var liste: Array = []
	var ecran := Rect2(Vector2.ZERO, Vector2(TAILLE))
	for n: Node in app.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or c.size.x < 1.0 or not peint(c): continue
		var zone := zone_de(c)
		if not ecran.intersects(zone): continue
		var d := {"n": nom_stable(c), "k": c.get_class(), "z": [snappedf(zone.position.x, .1), snappedf(zone.position.y, .1), snappedf(zone.size.x, .1), snappedf(zone.size.y, .1)], "p": str(c.get_path()).right(90)}
		if c.clip_contents: d["clip"] = true
		if c is ScrollContainer: d["scroll"] = true
		var sb: StyleBox = c.get_theme_stylebox("normal") if c is Button else (c.get_theme_stylebox("panel") if (c is Panel or c is PanelContainer) else null)
		if sb != null:
			d["sb"] = sb.get_class()
			if sb is StyleBoxFlat: d["bg"] = [snappedf((sb as StyleBoxFlat).bg_color.a, .01), snappedf((sb as StyleBoxFlat).border_color.a, .01), (sb as StyleBoxFlat).border_width_top, (sb as StyleBoxFlat).corner_radius_top_left]
		if c is ColorRect: d["bg"] = [snappedf((c as ColorRect).color.a, .01)]
		if c is Label:
			d["al"] = [(c as Label).horizontal_alignment, (c as Label).vertical_alignment, (c as Label).clip_text, (c as Label).text_overrun_behavior, (c as Label).uppercase]
			d["mn"] = [snappedf(c.get_minimum_size().x, .1), snappedf(c.get_minimum_size().y, .1), snappedf(c.size.x, .1), snappedf(c.size.y, .1)]
		if c is RichTextLabel: d["t"] = (c as RichTextLabel).get_parsed_text().left(50); d["fs"] = c.get_theme_font_size("normal_font_size")
		if c is LineEdit: d["t"] = str(c.get("text")) + "|" + str(c.get("placeholder_text")); d["fs"] = c.get_theme_font_size("font_size")
		d["sc"] = snappedf(absf(c.get_global_transform_with_canvas().get_scale().y), .001)
		if cadre_visible(c): d["cadre"] = true
		if c is Label or c is Button:
			d["t"] = str(c.get("text")).left(50)
			d["fs"] = c.get_theme_font_size("font_size")
			var e := encre(c)
			if not e.is_empty(): e["rects"] = [e.rect]
			elif c is Label: e = encre_lignes(c as Label)
			if not e.is_empty():
				d["r"] = e.rects.map(func(r: Rect2): return [snappedf(r.position.x, .1), snappedf(r.position.y, .1), snappedf(r.size.x, .1), snappedf(r.size.y, .1)])
				d["vu"] = a_l_ecran(c, (e.rects[0] as Rect2).get_center())
				if e.points: d["pts"] = true
			if c is Label and (c as Label).autowrap_mode != TextServer.AUTOWRAP_OFF: d["wrap"] = [(c as Label).get_line_count(), (c as Label).get_visible_line_count(), (c as Label).max_lines_visible]
		liste.append(d)
	var f := FileAccess.open(OS.get_environment("CD_PLANCHER_DUMP").path_join("%s-%s.json" % [nom, hauteur]), FileAccess.WRITE)
	f.store_string(JSON.stringify(liste))
	f.close()
