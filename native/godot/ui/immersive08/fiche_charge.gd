extends RefCounted
## Sous-page « Charge individuelle » de la fiche joueur (décision de Léo du 19/11/2026 : jamais de petite fenêtre) :
## remplace l'ancienne fenêtre « Consignes · nom ». Ouverte par « Régler la charge individuelle → » de la fiche, elle
## garde la coque, un retour « ← Retour à la fiche » (Échap) et une étape d'historique (`management_ui.charge_joueur`,
## voir navigation_controller.gd). Le choix part au moteur par la commande `set_player_load`.
## Exemple : `FicheCharge.ouvrir(app, player)` ; la fiche appelle `FicheCharge.build(app, page, player)`.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const IntensiteAuto = preload("res://ui/immersive08/intensite_auto.gd")
const Commune = preload("res://ui/immersive08/fiche_commune.gd")
const Ferme = preload("res://ui/ferme.gd")
## [mode du moteur, libellé, accroche, pictogramme].
const MODES := [["collective", "Auto", "Selon sa forme", "renew"],
	["repos", "Récupération", "Il souffle", "heart"],
	["normal", "Charge normale", "Séance complète", "train"],
	["intense", "Travail intense", "Il force", "warning"]]
## Ce que fait une séance (dist/development.js, physicalTrainingOutcome et developmentTraining) : repères sur 3 crans
## [récupération, progression] et sens de la charge accumulée.
const EFFETS := {"repos":[3, 0, "▼▼"], "normal":[2, 1, "▼"], "intense":[1, 2, "▲"]}

## La sous-page est demandée pour ce joueur ?
static func active(app: Control, player: Dictionary) -> bool:
	return not str(player.get("id", "")).is_empty() and str(app.management_ui.get("charge_joueur", "")) == str(player.get("id", ""))

static func ouvrir(app: Control, player: Dictionary) -> void:
	app.management_ui.charge_joueur = str(player.get("id", ""))
	app.selected_player = str(player.get("id", ""))
	app.set_meta("immersive08_full_player", true)
	app._navigate("Effectif", true, true)
	var cible := app.root_content.find_child("FicheChargeRetour", true, false) as Control
	if cible != null: cible.grab_focus.call_deferred()

static func fermer(app: Control) -> void:
	app.management_ui.erase("charge_joueur")
	app._navigate("Effectif", true, true)

static func build(app: Control, page: Control, player: Dictionary) -> void:
	var retour := Kit.lien(page, Rect2(0, 4, 0, 38), "← Retour à la fiche", func(): fermer(app), "FicheChargeRetour", 20)
	retour.accessibility_name = "Retour à la fiche · Échap"
	Kit.touche(page, retour.size.x / C.density + 10, 32, "Échap")
	Kit.titre_page(page, 0, 98, "Charge individuelle · " + Kit.casse(str(player.get("name", ""))), 38, 1600).name = "IndividualInstructions"
	D.line(page, Vector2(0, 122), Vector2(2248, 122), Charte.FILET)
	_joueur(app, page, player)
	_choix(app, page, player)

## Colonne de gauche : qui est-il et dans quel état.
static func _joueur(app: Control, page: Control, player: Dictionary) -> void:
	var carte := D.rect(page, Rect2(0, 146, 600, 1040), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	carte.name = "FicheChargeJoueur"
	var blesse := float(player.get("injury", 0)) > 0
	D.rect(carte, Rect2(24, 24, 176, 200), Charte.PANNEAU_2, Charte.RAYON_CARTE)
	var visage := G.portrait(int(player.get("portraitIndex", 0)), 0, player)
	visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carte.add_child(visage)
	D.place(visage, Rect2(30, 30, 164, 188))
	D.text(carte, 224, 76, str(player.get("pos", "")).to_upper(), 24, Charte.IVOIRE, 800, 352)
	D.text(carte, 224, 116, "%d ans" % int(player.get("age", 0)), 22, Charte.IVOIRE_2, 500, 352)
	var etat := str(Commune.disponibilite(app, player, "squad").texte)
	var couleur := Charte.D if blesse else Charte.GAIN
	D.rect(carte, Rect2(224, 150, 352, 46), Color(couleur, .18), Charte.RAYON_PILULE)
	D.text(carte, 400, 182, "✚ BLESSÉ" if blesse else ("DISPONIBLE" if etat == "apte" else etat.to_upper()), 22, couleur, 800, 330, HORIZONTAL_ALIGNMENT_CENTER)
	D.line(carte, Vector2(24, 250), Vector2(576, 250), Charte.FILET)
	var charge := float(player.get("physicalLoad", 0))
	var condition := float(player.get("condition", 0))
	_mesure(carte, 290, "CONDITION", "%s %%" % G.n(condition), condition, Charte.couleur_attribut(condition))
	_mesure(carte, 410, "CHARGE ACCUMULÉE", "%s / 100" % G.n(charge), charge, Charte.INTENSIF if charge >= 55.0 else Charte.NORMAL)
	var fragilite := float(player.get("fragilite", 50))
	_mesure(carte, 530, "FRAGILITÉ", G.n(fragilite), fragilite, Charte.couleur_attribut(100.0 - fragilite))
	if blesse: return
	var risque := IntensiteAuto.niveau_risque(app, player)
	D.text(carte, 24, 660, "RISQUE DE BLESSURE", 20, Charte.IVOIRE_3, 700, 300)
	D.text(carte, 576, 662, str(IntensiteAuto.RISQUES[risque]).to_upper(), 26, IntensiteAuto.couleur_risque(risque), 800, 240, HORIZONTAL_ALIGNMENT_RIGHT)
	var avis := IntensiteAuto.kine(player)
	D.rect(carte, Rect2(24, 860, 552, 156), Charte.PANNEAU_2, Charte.RAYON_CARTE)
	D.text(carte, 48, 908, "AVIS DU KINÉ", 20, Charte.IVOIRE_3, 700, 300)
	D.text(carte, 552, 910, str(IntensiteAuto.NOMS_MODE[avis]).to_upper(), 28, IntensiteAuto.couleur_mode(avis), 800, 220, HORIZONTAL_ALIGNMENT_RIGHT)
	if IntensiteAuto.intensite(app, player) == avis:
		D.text(carte, 48, 980, "✓ C’est déjà son programme.", 20, Charte.IVOIRE_2, 600, 500)
	elif app.SquadViews.player_load_unavailable_reason(app).is_empty():
		Kit.bouton_ivoire(carte, Rect2(48, 942, 504, 52), "Suivre le kiné", func(): IntensiteAuto._suivre_kine(app, player), "IndividualLoadKine")

static func _mesure(carte: Control, y: float, libelle: String, valeur: String, niveau: float, couleur: Color) -> void:
	D.text(carte, 24, y, libelle, 20, Charte.IVOIRE_3, 700, 320)
	D.text(carte, 576, y + 6, valeur, 34, couleur, 800, 200, HORIZONTAL_ALIGNMENT_RIGHT)
	D.rect(carte, Rect2(24, y + 28, 552, 12), Charte.PANNEAU_3, 6)
	if niveau > 0: D.rect(carte, Rect2(24, y + 28, maxf(12.0, 552.0 * clampf(niveau / 100.0, 0, 1)), 12), couleur, 6)

## Quatre grandes cartes à droite : le choix en cours est cerclé, les effets se comparent d'un coup d'œil.
static func _choix(app: Control, page: Control, player: Dictionary) -> void:
	var bloc := Control.new()
	bloc.name = "FicheChargePage"
	page.add_child(bloc)
	D.place(bloc, Rect2(620, 146, 1628, 1040))
	var blesse := float(player.get("injury", 0)) > 0
	var raison: String = app.SquadViews.player_load_unavailable_reason(app)
	var y := 0.0
	if blesse:
		var bandeau := D.rect(bloc, Rect2(0, 0, 1628, 128), Color(Charte.PANNEAU.lerp(Charte.D, .22), 1), Charte.RAYON_PANNEAU)
		D.rect(bandeau, Rect2(0, 20, 8, 88), Charte.D, 4)
		Kit.texte(bandeau, 36, 56, "✚ Blessé · " + str(Commune.disponibilite(app, player, "squad").texte), Charte.IVOIRE, 1560, 28).name = "PlayerLoadInjured"
		Kit.texte(bandeau, 36, 100, "Au repos jusqu’à son retour. Un réglage choisi ici s’appliquera quand il sera rétabli.", Charte.IVOIRE_2, 1560, 20).name = "PlayerLoadInjuredNote"
		y = 144.0
	if not raison.is_empty():
		Kit.texte(bloc, 8, y + 30, raison, Charte.D, 1600, 20).name = "PlayerLoadUnavailableReason"
		y += 48.0
	var actuel := str(player.get("loadPlan", "collective"))
	# Les cartes descendent jusqu'au bas de la colonne du joueur ; leur contenu se répartit sur la hauteur.
	var hauteur := 1040.0 - y
	var dy := (hauteur - 640.0) / 5.0
	for i in MODES.size():
		var mode: Array = MODES[i]
		var cle := str(mode[0])
		var choisi := actuel == cle
		# Auto : l’intensité que donne la règle de sa forme (blessé : repos).
		var effet := cle
		if cle == "collective": effet = IntensiteAuto.intensite(app, player.merged({"loadPlan":"collective", "loadMode":""}, true))
		var teinte: Color = Charte.DORE if cle == "collective" else IntensiteAuto.couleur_mode(effet)
		var carte := Button.new()
		carte.name = "IndividualLoad_" + cle
		carte.focus_mode = Control.FOCUS_ALL
		carte.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var fond := Charte.PANNEAU.lerp(teinte, .14) if choisi else Charte.PANNEAU
		var repos := C.box(fond, teinte if choisi else Charte.FILET, Charte.RAYON_PANNEAU, 0)
		repos.set_border_width_all(3 if choisi else 1)
		var survol := C.box(Charte.PANNEAU.lerp(teinte, .2), teinte, Charte.RAYON_PANNEAU, 0)
		survol.set_border_width_all(2)
		var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_PANNEAU, 0)
		focus.set_border_width_all(2)
		for nom in ["normal", "disabled"]: carte.add_theme_stylebox_override(nom, repos)
		for nom in ["hover", "pressed", "hover_pressed"]: carte.add_theme_stylebox_override(nom, survol)
		carte.add_theme_stylebox_override("focus", focus)
		bloc.add_child(carte)
		D.place(carte, Rect2(i * 411.0, y, 395, hauteur))
		D.rect(carte, Rect2(147, 32 + dy, 100, 100), Color(teinte, .2), 999).mouse_filter = Control.MOUSE_FILTER_IGNORE
		var picto := C.icon(str(mode[3]), C.px(56), teinte)
		picto.mouse_filter = Control.MOUSE_FILTER_IGNORE
		carte.add_child(picto)
		D.place(picto, Rect2(169, 54 + dy, 56, 56))
		D.text(carte, 197, 190 + dy * 1.4, str(mode[1]).to_upper(), 30, Charte.IVOIRE, 800, 375, HORIZONTAL_ALIGNMENT_CENTER)
		var accroche := str(mode[2])
		if cle == "collective": accroche = "Auto  →  " + str(IntensiteAuto.NOMS_MODE.get(effet, ""))
		D.text(carte, 197, 234 + dy * 1.4, accroche, 22, teinte, 700, 375, HORIZONTAL_ALIGNMENT_CENTER)
		D.line(carte, Vector2(32, 264 + dy * 2), Vector2(363, 264 + dy * 2), Charte.FILET)
		var effets: Array = EFFETS.get(effet, EFFETS.normal)
		_crans(carte, 312 + dy * 2.5, "Récupération", int(effets[0]), Charte.REPOS)
		_crans(carte, 408 + dy * 3.3, "Progression", 0 if blesse and choisi and cle == "collective" else int(effets[1]), Charte.NORMAL)
		D.text(carte, 32, 504 + dy * 4.1, "Charge", 22, Charte.IVOIRE_2, 600, 200)
		D.text(carte, 363, 506 + dy * 4.1, str(effets[2]), 30, Charte.INTENSIF if effet == "intense" else Charte.REPOS, 800, 100, HORIZONTAL_ALIGNMENT_RIGHT)
		var pied := "✓ ACTUEL" if choisi else ("POUR SON RETOUR →" if blesse else "CHOISIR →")
		D.rect(carte, Rect2(24, hauteur - 84, 347, 60), teinte if choisi else Charte.PANNEAU_3, Charte.RAYON_PILULE).mouse_filter = Control.MOUSE_FILTER_IGNORE
		D.text(carte, 197, hauteur - 45, pied, 22, Charte.ENCRE if choisi else Charte.IVOIRE, 800, 335, HORIZONTAL_ALIGNMENT_CENTER)
		# La raison est écrite au-dessus des cartes : elles sont seulement grisées.
		if Ferme.si(carte, not raison.is_empty(), Ferme.apres_seance(app), raison, Ferme.ECRAN):
			carte.focus_mode = Control.FOCUS_NONE
			carte.modulate.a = 1.0 if choisi else 0.6
		carte.accessibility_name = "%s · %s%s" % [mode[1], accroche, " · actuel" if choisi else ""]
		carte.pressed.connect(func(): app._command("set_player_load", {"playerId":player.id, "mode":cle}))

static func _crans(carte: Control, y: float, libelle: String, niveau: int, couleur: Color) -> void:
	D.text(carte, 32, y, libelle, 22, Charte.IVOIRE_2, 600, 330)
	for k in 3:
		D.rect(carte, Rect2(32 + k * 113.0, y + 18, 105, 14), couleur if k < niveau else Charte.PANNEAU_3, 7).mouse_filter = Control.MOUSE_FILTER_IGNORE
