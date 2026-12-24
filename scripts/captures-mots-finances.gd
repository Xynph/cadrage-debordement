extends SceneTree
## « Un mot = un chiffre », la fin (profil préparé par scripts/captures-mots-finances.cjs, vrai moteur).
## Sur Finances, Recrutement, Contrats, Négociation (nouvelle et ancienne fenêtre) et salle du conseil, à 1920×1080 et
## 1280×720 : le plafond salarial est toujours celui de la saison, « Marge » ne désigne que la marge courante ou la marge
## salariale, chaque prime dit laquelle, la trésorerie après prime porte son propre mot, Alloué − Engagé = Restant.
## Les montants attendus sont calculés ici, sans lire le glossaire.
const Finance = preload("res://ui/immersive08/finance_canvas.gd")
const Pages = preload("res://ui/immersive08/recruitment_pages.gd")
const Negotiation = preload("res://ui/contract_negotiation.gd")
const NegoB = preload("res://ui/immersive08/nego_donnant.gd")
const Budget = preload("res://ui/transfer_budget.gd")
const BoardView = preload("res://ui/contextual/board_room_view.gd")
const Moyens = preload("res://ui/contextual/board_room_visuels.gd")
const SalaryDisplay = preload("res://ui/salary_display.gd")
const G = preload("res://ui/game_skin.gd")
const TAILLES := [Vector2i(1920, 1080), Vector2i(1280, 720)]
var app: Control
var sortie := OS.get_environment("CD_MOTS_OUTPUT")
var echecs: Array[String] = []
var controles := 0
var taille := Vector2i.ZERO
var suffixe := ""
var plafond := 0.0
var masse := 0.0

func _initialize() -> void: call_deferred("executer")

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs.append(message)
		printerr("FAIL: ", message)

func poser(images := 12) -> void:
	for i in images: await process_frame

func attendre_moteur() -> void:
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	await poser()

func etiquettes(racine: Node) -> Array:
	return racine.find_children("*", "Label", true, false).filter(func(l: Node) -> bool: return (l as Label).is_visible_in_tree() and not (l as Label).text.strip_edges().is_empty())

func textes(racine: Node) -> Array[String]:
	var lus: Array[String] = []
	for l: Label in etiquettes(racine): lus.append(l.text)
	for b: Button in racine.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.text.is_empty(): lus.append(b.text)
	return lus

func attendre_texte(racine: Node, voulu: String, lieu: String) -> void:
	verifier(textes(racine).any(func(t: String) -> bool: return t.to_lower().contains(voulu.to_lower())), "%s : « %s » affiché" % [lieu, voulu])

func capturer(nom: String) -> void:
	if DisplayServer.get_name() == "headless" or sortie.is_empty(): return
	await poser(20)
	root.get_texture().get_image().save_png(sortie.path_join("%s-%d%s.png" % [nom, taille.x, suffixe]))

## Règles communes à tous les écrans d'argent, puis capture. `racine` : l'écran, ou la fenêtre ouverte.
func ecran(nom: String, racine: Node) -> void:
	var lieu := "%s (%d%s)" % [nom, taille.x, suffixe]
	var lus := textes(racine)
	verifier(not lus.is_empty(), lieu + " : textes lus")
	for t: String in lus:
		var m := t.to_lower()
		verifier(not m.contains("marge") or m.contains("marge courante") or m.contains("marge salariale"), "%s : « %s » dit quelle marge" % [lieu, t])
		verifier(not m.contains("masse salariale") or m.contains("masse salariale · joueurs"), "%s : « %s » : la masse salariale est celle du plafond" % [lieu, t])
		verifier(not m.begins_with("prix"), "%s : « %s » : une indemnité, pas un prix" % [lieu, t])
		verifier(not m in ["prime signature", "cette prime", "prime classement", "prime d’acquisition", "enveloppe", "budget alloué", "trésorerie du club", "salaires"], "%s : ancien libellé « %s »" % [lieu, t])
		if m.contains("plafond ") and m.contains("€"):
			verifier(t.contains("Plafond salarial " + millions(plafond)) or t.contains("plafond " + millions(plafond)) or t.contains("Plafond " + millions(plafond)), "%s : « %s » : plafond de la saison (%s)" % [lieu, t, millions(plafond)])
			verifier(not m.contains("/sem."), "%s : « %s » : jamais de plafond par semaine" % [lieu, t])
	# Aucun libellé d'argent coupé.
	for l: Label in etiquettes(racine):
		var m := l.text.to_lower()
		if l.autowrap_mode != TextServer.AUTOWRAP_OFF or l.text.contains("\n"): continue
		if not ["marge", "plafond", "prime", "trésorerie", "salaires joueurs", "salaires après", "masse", "indemnité", "engagé", "alloué", "restant", "budget de transferts"].any(func(mot: String) -> bool: return m.contains(mot)): continue
		var voulu := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
		verifier(l.size.x + 1.0 >= voulu, "%s : « %s » entier (%d / %d)" % [lieu, l.text, int(l.size.x), int(voulu)])
	if not sortie.is_empty():
		var f := FileAccess.open(sortie.path_join("textes-%s-%d%s.txt" % [nom, taille.x, suffixe]), FileAccess.WRITE)
		if f != null: f.store_string("\n".join(PackedStringArray(lus)))
	await capturer(nom)

func millions(v: float) -> String:
	return ("%.1f M€" % (v / 1000000.0)).replace(".", ",")

## Marge salariale attendue : un chiffre après la virgule en millions, sinon des milliers.
func montant_marge(v: float) -> String:
	var a := absf(v)
	var corps := millions(a) if a >= 999500.0 else "%d k€" % roundi(a / 1000.0) if a >= 1000.0 else G.euros(roundi(a))
	return ("−" if v < 0.0 else "") + corps

func finances(onglet: String) -> void:
	app._clear_dialogs()
	app.management_ui[Finance.KEY] = onglet
	app.management_ui[Finance.WAGES_SCOPE_KEY] = false
	app._navigate("Bureau")
	await poser()
	app._navigate("Finances")
	await poser(20)

func presser(racine: Node, nom: String) -> bool:
	var b := racine.find_child(nom, true, false) as BaseButton
	verifier(b != null, "%s présent (%d)" % [nom, taille.x])
	if b == null: return false
	b.pressed.emit()
	await poser(16)
	return true

func recrutement(onglet: int) -> void:
	app._clear_dialogs()
	app._navigate("Bureau")
	await poser()
	app._navigate("Recrutement")
	await poser(20)
	if app.management_ui.get("market") is Dictionary:
		app.management_ui.market.immersive_tab = onglet
		app.management_ui.market.navigation_id = ""
		app._render(false)
	await poser(24)

class DirecteurConseil extends Node:
	var app: Control
	func command(_nom: String, _payload: Dictionary = {}) -> void: pass
	func close_room() -> void: pass
	func _refresh_controls() -> void: pass

func conseil() -> void:
	app._clear_dialogs()
	var directeur := DirecteurConseil.new()
	directeur.app = app
	root.add_child(directeur)
	var vue := BoardView.new()
	vue.director = directeur
	vue.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(vue)
	vue.update_frame(app.model, {"meetingId": "board:mots", "completed": true})
	await poser(20)
	await ecran("conseil", vue)
	var moyens: Control = Moyens.contenu_moyens(vue._finance())
	root.add_child(moyens)
	await poser()
	attendre_texte(moyens, "Marge courante /sem.", "Conseil, les moyens")
	attendre_texte(moyens, "Fin de saison prévue", "Conseil, les moyens")
	moyens.queue_free()
	vue.queue_free()
	directeur.queue_free()
	await poser()

func parcours() -> void:
	var marge := montant_marge(plafond - masse)
	for onglet: String in ["summary", "budget", "wages", "transfers", "cash"]:
		await finances(onglet)
		await ecran("finances-" + onglet, app)
		if onglet in ["budget", "wages"]:
			attendre_texte(app.body, "Marge salariale " + marge if onglet == "budget" else marge, "Finances " + onglet)
			attendre_texte(app.body, "plafond " + millions(plafond), "Finances " + onglet)
	# Recrutement : après un achat et une vente, Alloué − Engagé = Restant sur le tableau des pistes.
	var budget: Dictionary = app.model.finance.transferBudget
	var avant := budget.duplicate()
	budget.depense = 120000
	budget.reconstitue = 40000
	budget.reste = Budget.season_total(budget) - 80000
	budget.disponible = budget.reste
	await recrutement(0)
	attendre_texte(app.body, G.euros(80000), "Recrutement, engagé net des ventes")
	await ecran("recrutement-pistes", app)
	await finances("summary")
	attendre_texte(app.body, G.euros(80000), "Finances › Synthèse, engagé net des ventes")
	app.model.finance.transferBudget = avant
	await recrutement(6)
	attendre_texte(app.body, "Budget de transferts", "Recrutement, base")
	attendre_texte(app.body, millions(masse).trim_suffix(" M€") + " / " + millions(plafond), "Recrutement, base")
	await ecran("recrutement-base", app)
	await conseil()
	# Fenêtre de la jauge du plafond (barre du haut).
	if await presser(app, "ImmersiveGaugeWage"):
		attendre_texte(root, "Marge salariale " + marge, "Jauge du plafond")
		await capturer("jauge-plafond")
		app._navigate("Bureau")
		await poser()
	# Contrats.
	app._navigate("Effectif")
	await poser(16)
	if await presser(app, "RosterTab2"): await ecran("contrats", app)
	# Ancienne fenêtre de prolongation, ses deux petites fenêtres, puis l'offre à un joueur libre.
	app.management_ui["nego_classique"] = true
	var sortant: Dictionary = {}
	for p: Dictionary in app.model.get("squad", []):
		if p.get("renewal", {}).get("available", false) and int(p.renewal.get("fee", 0)) > 0:
			sortant = p
			break
	verifier(not sortant.is_empty(), "un joueur à prolonger avec une prime")
	if not sortant.is_empty():
		Negotiation.open(app, sortant, false)
		await poser(24)
		var fenetre: Node = app.get_node_or_null("ContractOffer")
		verifier(fenetre != null, "fenêtre de prolongation")
		if fenetre != null:
			attendre_texte(fenetre, "Trésorerie après prime", "Prolongation")
			attendre_texte(fenetre, "plafond " + millions(plafond) + ("" if suffixe == "-an" else " /saison"), "Prolongation")
			await ecran("prolongation", fenetre)
			for lien: Array in [["NegoMasseLien", "Salaires après signature", "prolongation-salaires"], ["NegoTransfertsLien", "Trésorerie après prime", "prolongation-tresorerie"]]:
				if await presser(fenetre, lien[0]):
					attendre_texte(fenetre, lien[1], lien[2])
					await ecran(lien[2], fenetre)
		app._clear_dialogs()
		await poser()
	var recrue: Dictionary = {}
	for p: Dictionary in app.model.get("market", []):
		if p.get("available", false) and float(p.get("salary", 0)) > 0.0:
			recrue = p
			break
	app._navigate("Recrutement")
	await poser()
	Pages.ouvrir(app, "contrat_agent", {"player_id": str(recrue.id), "libre": true})
	for essai in 30:
		await attendre_moteur()
		if app.find_child("Transfert_contrat_recap_prime", true, false) != null: break
	attendre_texte(app.body, "Marge salariale " + marge, "Offre à un joueur")
	attendre_texte(app.body, "Prime à la signature", "Offre à un joueur")
	await ecran("offre-joueur", app)
	Pages.fermer(app)
	await poser()
	# Négociation du jeu livré (donnant-donnant).
	app.management_ui.erase("nego_classique")
	NegoB.ouvrir(app, str(recrue.id), "recruit")
	await attendre_moteur()
	verifier(not NegoB.actuelle(app).is_empty(), "négociation ouverte avec un joueur libre")
	await ecran("negociation", app)
	app.management_ui.erase("nego_donnant")
	app._navigate("Bureau")
	await poser()

func executer() -> void:
	SalaryDisplay.configure("weekly")
	root.size = TAILLES[0]
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await attendre_moteur()
	app.timer.stop()
	await preload("../tests/helpers/contextual_flow.gd").settle_club_meetings(app, self, verifier)
	var saison: Dictionary = app.model.clubLife.jauges.seasons[0]
	plafond = float(saison.cap)
	masse = float(saison.wageBill)
	for t: Vector2i in TAILLES:
		taille = t
		root.size = t
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(t)
		await poser(30)
		await parcours()
	# Salaires à l'an, montants les plus longs, en 1280×720 : le plafond et la marge ne changent pas.
	SalaryDisplay.configure("annual")
	suffixe = "-an"
	await parcours()
	SalaryDisplay.configure("weekly")
	if not sortie.is_empty():
		var f := FileAccess.open(sortie.path_join("echecs.txt"), FileAccess.WRITE)
		if f != null: f.store_string("\n".join(PackedStringArray(echecs)))
	print("MOTS_FINANCES ", JSON.stringify({"controles": controles, "plafond": millions(plafond), "masse": millions(masse), "failures": echecs}))
	quit(0 if echecs.is_empty() else 1)
