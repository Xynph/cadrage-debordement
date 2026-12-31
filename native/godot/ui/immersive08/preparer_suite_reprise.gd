extends RefCounted
## L'équipe préparée devient la vraie feuille du prochain match (décision de Léo, 31/12/2026), depuis « Préparer la suite » et
## depuis la Composition. Le moteur refait les contrôles de la feuille (managerPlanning.reprise, manager_plan_apply) : ce qui
## n'est plus possible reste vide, et la petite fenêtre le dit avant. Une feuille déjà faite n'est jamais remplacée sans oui.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
const FocusLater = preload("res://ui/focus_later.gd")
const MOTIFS := {"blesse": "blessé", "suspendu": "suspendu", "selection": "en sélection", "absent": "absent", "poste": "ne joue pas à ce poste", "quota": "quota du championnat dépassé"}
const LARGEUR := 1180.0

static func donnees(app: Control) -> Dictionary:
	var plan: Variant = app.model.get("managerPlanning")
	var r: Variant = (plan as Dictionary).get("reprise") if plan is Dictionary else null
	return r if r is Dictionary and bool(plan.get("editable", false)) else {}

## Une équipe est prête pour le prochain match et la feuille n'est pas déjà la même.
static func visible(app: Control) -> bool:
	var r := donnees(app)
	return not r.is_empty() and not bool(r.pareil)

static func demander(app: Control, page: Control) -> void:
	# Derniers clics d'abord : la feuille reçoit l'équipe telle qu'elle est à l'écran.
	var etat: Variant = app.management_ui.get("preparer_suite")
	var fin := Time.get_ticks_msec() + 20000
	while app.waiting or etat is Dictionary and not (etat.attente.is_empty() and etat.envoi.is_empty()):
		await app.get_tree().process_frame
		if not is_instance_valid(app) or not is_instance_valid(page) or not page.is_inside_tree() or Time.get_ticks_msec() > fin: return
	if not visible(app): return
	var r := donnees(app)
	if bool(r.ecrase) or not (r.refus as Array).is_empty(): _fenetre(app, page, r)
	else: _envoyer(app, r)

static func _envoyer(app: Control, r: Dictionary) -> void:
	app._command("manager_plan_apply", {"context": app.model.managerPlanning.context.duplicate(true), "fixtureId": r.fixtureId, "ecraser": bool(r.ecrase)}, "Composition")

## « 10 · J. Royer, blessé »
static func lignes(app: Control, r: Dictionary) -> Array[String]:
	var noms := {}
	for p: Dictionary in app.model.managerPlanning.get("horsEffectif", []): noms[p.id] = p
	for p: Dictionary in app.model.get("squad", []): noms[p.id] = p
	var sortie: Array[String] = []
	for x: Dictionary in r.refus:
		var p: Dictionary = noms.get(x.id, {})
		var nom := Kit.casse(str(p.name), true) if p.get("name") != null else "Joueur parti"
		var motif := str(MOTIFS.get(x.motif, "en prêt" if p.get("motif") == "pret" else "a quitté le club"))
		sortie.append("%d · %s, %s" % [int(x.slot) + 1, nom, motif])
	return sortie

static func _fenetre(app: Control, page: Control, r: Dictionary) -> void:
	var ancienne := page.get_node_or_null("SuiteReprise")
	if ancienne != null: return
	var origine: WeakRef = weakref(app.get_viewport().gui_get_focus_owner())
	var haut_page := page.size.y / C.density
	var voile := Control.new()
	voile.name = "SuiteReprise"
	voile.z_index = 20 # au-dessus des (i) des noms de la Composition
	voile.mouse_filter = Control.MOUSE_FILTER_STOP
	page.add_child(voile)
	D.place(voile, Rect2(0, 0, 2248, haut_page))
	D.rect(voile, Rect2(0, 0, 2248, haut_page), Color(0, 0, 0, .6), 22)
	var absents := lignes(app, r)
	var poses := int(r.poses)
	# Deux colonnes au-delà de huit absents : la fenêtre tient toujours dans la page.
	var rangs := absents.size() if absents.size() <= 8 else ceili(absents.size() / 2.0)
	var pas := 40.0
	var textes: Array[String] = []
	if poses == 0: textes.append("Aucun joueur de cette équipe n’est disponible aujourd’hui.")
	elif bool(r.ecrase): textes.append("Ta feuille actuelle sera remplacée.")
	if poses > 0 and str(app.model.get("meta", {}).get("feuilleMode", "")) == "staff": textes.append("Le staff compose ta feuille : il la refera après la séance.")
	if poses > 0 and not absents.is_empty(): textes.append("Resteront vides :" if absents.size() > 1 else "Restera vide :")
	var h := 96.0 + textes.size() * pas + rangs * pas + 110.0
	var cadre := D.rect(voile, Rect2((2248.0 - LARGEUR) / 2.0, maxf(24.0, (haut_page - h) / 2.0 - 60.0), LARGEUR, h), Charte.PANNEAU, Charte.RAYON_PANNEAU, Color(Charte.DORE, .6))
	cadre.name = "SuiteRepriseCadre"
	cadre.mouse_filter = Control.MOUSE_FILTER_STOP
	Kit.titre(cadre, 32, 58, "Reprendre l’équipe préparée", 34, LARGEUR - 64)
	var y := 108.0
	for t: String in textes:
		Kit.texte(cadre, 32, y, t, Charte.IVOIRE, LARGEUR - 64, 20).name = "SuiteRepriseTexte"
		y += pas
	for k in absents.size():
		var col := 0 if k < rangs else 1
		Kit.texte(cadre, 56 + col * 550, y + (k - col * rangs) * pas, absents[k], Charte.D, LARGEUR - 88 if rangs == absents.size() else 530, 19).name = "SuiteRepriseAbsent%d" % k
	var fermer := func():
		if is_instance_valid(voile): voile.queue_free()
		var cible := origine.get_ref() as Control
		if cible != null and cible.is_inside_tree(): cible.grab_focus()
	var non := Kit.bouton_ivoire(cadre, Rect2(LARGEUR - 32 - 200, h - 78, 200, 48), "Annuler" if poses > 0 else "Fermer", fermer, "SuiteRepriseNon")
	if poses > 0:
		var oui := Kit.bouton_ivoire(cadre, Rect2(LARGEUR - 32 - 200 - 16 - 360, h - 78, 360, 48), "Remplacer ma feuille" if r.ecrase else "Reprendre l’équipe", func():
			fermer.call()
			_envoyer(app, r), "SuiteRepriseOui")
		for sens in ["focus_next", "focus_previous", "focus_neighbor_left", "focus_neighbor_right"]:
			oui.set(sens, oui.get_path_to(non))
			non.set(sens, non.get_path_to(oui))
	C.cibles_suivies(cadre)
	PetiteFenetre.enregistrer(voile, fermer)
	FocusLater.grab(non)
