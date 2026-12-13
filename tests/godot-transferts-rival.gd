extends SceneTree
## Concurrence dans l'affaire de transfert (option A du directeur, 30/11/2026), Godot réel + worker réel, carrière Monde préparée
## par tests/godot-transferts-rival.cjs (CD_TRANSFERTS_ATTENDU : {club: {id, rival, nom}, contrat: {id, rival, nom}}) :
## - A2 avec rival en lice : bandeau (écusson cliquable, « RIVAL », nom), deux surenchères en clic direct avec notre montant et
##   l'estimation du staff, « Se retirer », Accepter / Revoir masqués, aucun « Confirmer », rien d'exact, cibles ≥ 24 px en 720p ;
## - clic sur un palier : rival écarté (ligne « Rival écarté » du fil) ou perdu (état fermé) ;
## - A3 avec rival en lice : la grille attend, même bandeau ; « Se retirer » → état fermé « Perdu » avec l'écusson du rival ;
## - liste des affaires : « Perdu » ; devis : « En embuscade » + écussons, jamais de montant.
## Imprime une ligne TRANSFERTS_RIVAL {checks, failures, issue}. Captures : CD_TRANSFERTS_CAPTURES=<dossier>.
const Flow = preload("helpers/contextual_flow.gd")
const T = preload("res://ui/immersive08/transfert_kit.gd")
const C = preload("res://ui/immersive08/components.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var issue := ""
var capture_dir := OS.get_environment("CD_TRANSFERTS_CAPTURES")
var taille_capture := OS.get_environment("CD_TRANSFERTS_RESOLUTION")
var attendu: Dictionary = {}

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func settle(frames := 6) -> void:
	if DisplayServer.get_name() != "headless": await create_timer(.3).timeout
	for frame in frames: await process_frame
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw

func wait_engine() -> void:
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func attendre(nom: String, secondes := 30) -> void:
	var until := Time.get_ticks_msec() + secondes * 1000
	while node(nom) == null and Time.get_ticks_msec() < until: await wait_engine()

func node(name: String) -> Control:
	return app.root_content.find_child(name, true, false) as Control if is_instance_valid(app.root_content) else null

func shot(name: String) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(capture_dir)
	check(root.get_texture().get_image().save_png(capture_dir.path_join("%s-%s.png" % [name, taille_capture])) == OK, "Capture " + name)

func page_kind() -> String:
	var etat: Variant = app.management_ui.get("recrutement_page")
	return str(etat.get("kind", "")) if etat is Dictionary else ""

func page() -> Control:
	return node("RecrutementSubpage_" + page_kind())

func press(name: String) -> bool:
	var bouton := node(name) as Button
	if bouton == null or bouton.disabled: return false
	bouton.pressed.emit()
	await wait_engine()
	return true

## Textes visibles d'un nœud (étiquettes et boutons).
func textes(sous: Node = null) -> Array:
	var sortie: Array = []
	var racine: Node = sous if sous != null else page()
	if racine == null: return sortie
	for n: Node in [racine] + racine.find_children("*", "", true, false):
		if n is Label and (n as Label).is_visible_in_tree(): sortie.append((n as Label).text)
		if n is Button and (n as Button).is_visible_in_tree(): sortie.append((n as Button).text)
	return sortie

func texte_de(nom: String) -> String:
	var n := node(nom)
	return " ".join(textes(n)) if n != null else ""

## Cibles cliquables nommées de la concurrence : au moins 24 px de haut et de large (règle de lecture en 1280 × 720).
func cibles(motifs: Array, contexte: String) -> void:
	var racine := page()
	if racine == null: return
	var vues := 0
	for n: Node in racine.find_children("Transfert_*", "Button", true, false):
		var b := n as Button
		if not b.is_visible_in_tree() or not motifs.any(func(m: String): return str(b.name).contains(m)): continue
		vues += 1
		var taille := b.get_global_rect().size
		check(taille.y >= 24.0 and taille.x >= 24.0, "%s : cible %s ≥ 24 px (%d × %d)" % [contexte, b.name, int(taille.x), int(taille.y)])
	check(vues >= 3, "%s : cibles mesurées (%d)" % [contexte, vues])

func affaire(id: String) -> Dictionary:
	return T.affaire(app, id)

func run() -> void:
	var largeur := 2560 if taille_capture == "2560" else 1920 if taille_capture == "1920" else 1280
	root.size = Vector2i(largeur, {1280: 720, 1920: 1080, 2560: 1440}[largeur] as int)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	var lu: Variant = JSON.parse_string(OS.get_environment("CD_TRANSFERTS_ATTENDU"))
	attendu = lu if lu is Dictionary else {}
	check(attendu.has("club") and attendu.has("contrat"), "Profil préparé (deux affaires avec rival)")
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await Flow.settle_club_meetings(app, self, check)
	if attendu.has("club"):
		await rival_a_la_reponse()
		await rival_au_contrat()
		await liste_perdu()
	await embuscade()
	print("TRANSFERTS_RIVAL ", JSON.stringify({"checks": checks, "failures": failures, "issue": issue}))
	quit(0 if failures.is_empty() else 1)

## Bandeau commun (page reponse | contrat).
func bandeau(page_nom: String, a: Dictionary, rival: Dictionary) -> void:
	var fond := node("Transfert_%s_rival" % page_nom)
	check(fond != null, "%s : bandeau du rival · %s" % [page_nom, ",".join(page().find_children("Transfert_*", "", true, false).map(func(n: Node): return str(n.name).trim_prefix("Transfert_")).slice(0, 40)) if page() != null else "-"])
	if fond == null: return
	check(int(fond.get_meta("rival", -1)) == int(rival.rival), "%s : écusson du bon club rival" % page_nom)
	var ecusson := node("Transfert_%s_rival_ecusson" % page_nom) as Button
	check(ecusson != null and ecusson.pressed.get_connections().size() > 0, "%s : écusson cliquable vers la fiche du club" % page_nom)
	check(texte_de("Transfert_%s_rival_mot" % page_nom).contains("RIVAL"), "%s : le mot « RIVAL »" % page_nom)
	check((node("Transfert_%s_rival_nom" % page_nom) as Button) != null and (node("Transfert_%s_rival_nom" % page_nom) as Button).text == str(rival.nom), "%s : nom du rival cliquable" % page_nom)
	var r: Dictionary = T.rival_de(a)
	for palier in ["leger", "fort"]:
		var carte := node("Transfert_%s_surencherir_%s_carte" % [page_nom, palier])
		check(carte != null, "%s : carte Surenchérir · %s" % [page_nom, palier])
		if carte == null: continue
		var refus: Variant = (r.get("refus", {}) as Dictionary).get(palier) if r.get("refus") is Dictionary else null
		var montant := texte_de("Transfert_%s_surencherir_%s_montant" % [page_nom, palier])
		check(not montant.is_empty() and montant.contains("€"), "%s : notre montant au palier %s (%s)" % [page_nom, palier, montant])
		if refus == null:
			check(node("Transfert_%s_surencherir_%s" % [page_nom, palier]) is Button, "%s : palier %s en clic direct" % [page_nom, palier])
			var mot := texte_de("Transfert_%s_surencherir_%s_estimation" % [page_nom, palier])
			check(["Bien placé", "Incertain", "Mal placé"].any(func(m: String): return mot.ends_with(m)) and str(carte.get_meta("estimation", "")) == str((r.estimation as Dictionary).get(palier)), "%s : estimation du staff au palier %s (%s)" % [page_nom, palier, mot])
		else:
			check(node("Transfert_%s_surencherir_%s" % [page_nom, palier]) == null and carte.tooltip_text == str(refus), "%s : palier %s bloqué avec infobulle" % [page_nom, palier])
	var retirer := node("Transfert_%s_abandonner" % page_nom) as Button
	check(retirer != null and retirer.accessibility_name == "Se retirer" and retirer.text.to_lower().contains("se retirer"), "%s : « Se retirer »" % page_nom)
	var tous := textes()
	check(not tous.any(func(t: String): return t.to_lower().contains("confirmer")), "%s : aucun bouton Confirmer" % page_nom)
	var interdit := RegEx.create_from_string("(?i)%|chance|probab|minimum|plancher|patience")
	check(not textes(fond).any(func(t: String): return interdit.search(t) != null), "%s : rien d'exact sur les chances" % page_nom)
	check(textes(fond).filter(func(t: String): return t.contains("€")).size() == 2, "%s : deux montants seulement (les nôtres, jamais celui du rival)" % page_nom)
	# Fil : l'annonce du rival (écusson, « Rival »).
	var fil := node("Transfert_commun_fil")
	check(fil != null and not fil.find_children("Transfert_commun_fil_rival_*", "", true, false).is_empty() and " ".join(textes(fil)).contains("Rival"), "%s : annonce du rival dans le fil" % page_nom)
	cibles(["rival_ecusson", "rival_nom", "surencherir", "abandonner", "retour"], page_nom)

func rival_a_la_reponse() -> void:
	var A: Dictionary = attendu.club
	var a := affaire(str(A.id))
	check(T.rival_en_lice(a), "A : rival en lice dans le modèle")
	T.ouvrir_affaire(app, a)
	await wait_engine()
	await attendre("Transfert_reponse_rival")
	check(page_kind() == "reponse_club", "A : page Réponse du club (%s)" % page_kind())
	bandeau("reponse", a, A)
	check(node("Transfert_reponse_accepter") == null and node("Transfert_reponse_revoir") == null and node("Transfert_reponse_suite") == null, "A : Accepter / Revoir masqués tant que le rival est en lice")
	check(node("Transfert_reponse_refus") == null and node("Transfert_reponse_acceptee") != null, "A : notre offre « Acceptée » (pas « Offre refusée »)")
	shot("rival-en-lice-reponse")
	var palier := "fort" if node("Transfert_reponse_surencherir_fort") != null else "leger"
	var n_avant: int = (a.get("echanges", []) as Array).size()
	check(await press("Transfert_reponse_surencherir_" + palier), "A : clic sur Surenchérir · " + palier)
	a = affaire(str(A.id))
	var rival := T.rival_de(a)
	var echanges: Array = a.get("echanges", []) as Array
	check(echanges.size() > n_avant and echanges.any(func(e: Dictionary): return str(e.get("de", "")) == "nous" and str(e.get("kind", "")) == "rival"), "A : notre surenchère dans les échanges")
	if str(a.get("statut", "")) == "perdu":
		issue = "perdu"
		check(page_kind() == "reponse_club" and node("Transfert_reponse_perdu") != null, "A perdue : état fermé sur la page (%s)" % page_kind())
		check(texte_de("Transfert_reponse_perdu_etat").to_lower().contains("perdu") and node("Transfert_reponse_perdu_ecusson") is Button, "A perdue : « Perdu » et écusson du rival")
		check(node("Transfert_reponse_rival") == null and node("Transfert_reponse_abandonner") == null, "A perdue : plus de surenchère ni de retrait")
	else:
		issue = "ecarte"
		check(str(rival.get("statut", "")) == "ecarte", "A : rival écarté (%s)" % str(rival.get("statut", "")))
		check(page_kind() == "contrat_agent", "A gagnée : page du contrat (%s)" % page_kind())
	var fil := node("Transfert_commun_fil")
	var verdicts := " ".join(textes(fil)) if fil != null else ""
	check(verdicts.contains("Rival écarté") or verdicts.contains("Perdu"), "A : ligne « Rival écarté » ou « Perdu » dans le fil")

func rival_au_contrat() -> void:
	var B: Dictionary = attendu.contrat
	var a := affaire(str(B.id))
	check(T.rival_en_lice(a) and str(T.rival_de(a).get("etape", "")) == "contrat", "B : rival en lice au contrat")
	T.ouvrir_affaire(app, a)
	await wait_engine()
	await attendre("Transfert_contrat_rival")
	check(page_kind() == "contrat_agent", "B : page du contrat (%s)" % page_kind())
	bandeau("contrat", a, B)
	# Discussion sujet par sujet (07/12/2026) : ni réglages (barre « Ta réplique ») ni « Envoyer l'offre » tant que le rival est en lice.
	check(page().find_children("Transfert_contrat_case*", "", true, false).is_empty() and node("Transfert_contrat_grille") == null and node("Transfert_contrat_envoyer") == null and node("Transfert_contrat_suite") == null, "B : réglages et envoi masqués tant que le rival est en lice")
	shot("rival-en-lice-contrat")
	check(await press("Transfert_contrat_abandonner"), "B : clic sur Se retirer")
	a = affaire(str(B.id))
	check(str(a.get("statut", "")) == "perdu", "B : se retirer face au rival = perdu (%s)" % str(a.get("statut", "")))
	check(page_kind() == "contrat_agent", "B : on reste sur l'affaire, état fermé (%s)" % page_kind())
	var ferme := node("Transfert_contrat_perdu")
	check(ferme != null and int(ferme.get_meta("rival", -1)) == int(B.rival), "B : état fermé avec le rival")
	check(texte_de("Transfert_contrat_perdu_etat").to_lower().contains("perdu"), "B : le mot « Perdu »")
	check(node("Transfert_contrat_perdu_ecusson") is Button, "B : écusson du rival cliquable")
	check(node("Transfert_contrat_rival") == null and node("Transfert_contrat_abandonner") == null, "B perdue : plus de bandeau ni de retrait")
	cibles(["perdu_ecusson", "perdu_nom", "retour"], "B perdue")
	shot("affaire-perdue")

func liste_perdu() -> void:
	T.ouvrir(app, "affaires")
	await wait_engine()
	var B: Dictionary = attendu.contrat
	var id := str(B.id).validate_node_name()
	await attendre("Transfert_affaires_ligne_" + id)
	check(page_kind() == "affaires", "Liste des affaires ouverte")
	check(texte_de("Transfert_affaires_etat_" + id).contains("Perdu"), "Liste : statut « Perdu » (%s)" % texte_de("Transfert_affaires_etat_" + id))
	check(texte_de("Transfert_affaires_resume_" + id).contains(str(B.nom)), "Liste : « Rejoint » le rival")
	shot("liste-perdu")

## Devis : « En embuscade » et écussons cliquables (sans montant) ; sans rival : « Aucun ».
func embuscade() -> void:
	var hote := Control.new()
	app.root_content.add_child(hote)
	var ids: Array = [attendu.get("club", {}).get("rival", 1), attendu.get("contrat", {}).get("rival", 2)] if not attendu.is_empty() else [1, 2]
	T.embuscade(app, hote, 0, 0, {"embuscade": true, "rivaux": [{"clubId": ids[0], "club": "Rival 1"}, {"clubId": ids[1], "club": "Rival 2"}]}, "essai")
	await settle()
	check(hote.find_child("Transfert_essai_embuscade", true, false) != null, "Devis : pastille « En embuscade »")
	var boutons := hote.find_children("Transfert_essai_rival_*", "Button", true, false)
	check(boutons.size() == 2, "Devis : un écusson par club en embuscade (%d)" % boutons.size())
	for b: Node in boutons: check((b as Button).get_global_rect().size.y >= 24.0, "Devis : écusson ≥ 24 px (%d)" % int((b as Button).get_global_rect().size.y))
	check(not textes(hote).any(func(t: String): return t.contains("€")), "Devis : aucun montant des rivaux")
	hote.queue_free()
	var vide := Control.new()
	app.root_content.add_child(vide)
	T.embuscade(app, vide, 0, 0, {"embuscade": false, "rivaux": []}, "essai")
	check(vide.find_child("Transfert_essai_rivaux_aucun", true, false) != null and vide.find_child("Transfert_essai_embuscade", true, false) == null, "Devis sans rival : « Aucun »")
	vide.queue_free()
