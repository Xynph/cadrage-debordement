extends RefCounted
## Écran de création · « Défis de départ » : bandeau de cartes en tête du choix du club. Les défis sont calculés
## par le moteur sur la vraie base (commande en lecture seule `start_challenges`, native/engine/defis-depart.cjs) ;
## une carte choisit son club (pays, division, sélection) et le défi, que la création transmet au moteur
## (`challenge`) pour fixer l'objectif du président et l'objectif chiffré du conseil.
const C = preload("res://ui/immersive08/components.gd")
const G = preload("res://ui/carnet_skin.gd")
const Editorial = preload("res://ui/entry_editorial.gd")
const Kit = preload("res://ui/creation_options/kit.gd")
const CACHE := "creation_defis"
const DEMANDE := "creation_defis_demande"
const CHOIX := "creation_challenge"
const SELECTION := "creation_selection"
const ETAPE := "creation_step"

## Défis reçus du moteur (gardés en mémoire : le modèle suivant ne les porte plus).
static func liste(app: Control) -> Array:
	var vivant: Variant = app.model.get("meta", {}).get("startChallenges")
	if vivant is Array: app.management_ui[CACHE] = (vivant as Array).duplicate(true)
	var garde: Variant = app.management_ui.get(CACHE, [])
	return garde if garde is Array else []

## Une seule demande par session de création, après la construction de la page (la réponse la reconstruit).
static func demander(app: Control) -> void:
	if not liste(app).is_empty() or app.management_ui.get(DEMANDE, false): return
	var envoyer := func() -> void:
		if not is_instance_valid(app) or app.waiting or app.route != "Création" or app.management_ui.get(DEMANDE, false): return
		app.management_ui[DEMANDE] = true
		app.bridge.model_changed.connect(func(_model: Dictionary) -> void:
			if is_instance_valid(app) and app._has_career() and app.route == "Création": Kit._rendre(app), CONNECT_ONE_SHOT)
		app._command("start_challenges", {})
	envoyer.call_deferred()

## Défi choisi pour ce club ({} sinon) : {id, titre, club, difficulte, niveau, objectif, rang, raison}.
static func choix(app: Control, club_id: int) -> Dictionary:
	var brut: Variant = app.management_ui.get(CHOIX, {})
	if not brut is Dictionary or int((brut as Dictionary).get("club", -1)) != club_id: return {}
	for defi: Dictionary in liste(app):
		if str(defi.get("id", "")) != str(brut.id): continue
		for offre: Dictionary in defi.get("clubs", []):
			if int(offre.get("club", -1)) == club_id:
				var resultat := offre.duplicate(true)
				resultat.id = defi.id
				resultat.titre = defi.titre
				return resultat
	return {}

## Charge utile de la création : {id, club} ou {} sans défi.
static func charge(app: Control, club_id: int) -> Dictionary:
	var d := choix(app, club_id)
	return {} if d.is_empty() else {"id": str(d.id), "club": club_id}

static func etoiles(n: int) -> String:
	return "★".repeat(clampi(n, 0, 5)) + "☆".repeat(5 - clampi(n, 0, 5))

## Choisit le défi et son club : la page de choix du club s'ouvre sur lui (pays, division, sélection).
static func choisir(app: Control, defi_id: String, club: Dictionary) -> void:
	var actuel: Variant = app.management_ui.get(CHOIX, {})
	if actuel is Dictionary and str(actuel.get("id", "")) == defi_id and int(actuel.get("club", -1)) == int(club.id):
		app.management_ui.erase(CHOIX)
		app._render()
		return
	app.management_ui[CHOIX] = {"id": defi_id, "club": int(club.id)}
	app.club_division = str(club.get("division", app.club_division))
	app.management_ui[SELECTION] = int(club.id)
	app.management_ui.erase(ETAPE)
	app._render()

static func _club(catalogue: Array, id: int) -> Dictionary:
	for club: Dictionary in catalogue:
		if int(club.get("id", -1)) == id: return club
	return {}

## Titre du défi avec le nom de la 3e division de la réalité active (« Fédérale » dans le jeu de base).
static func _titre(app: Control, defi: Dictionary) -> String:
	var titre := str(defi.get("titre", ""))
	if str(defi.get("id", "")) != "nationale" or not app.pack_manager.has_method("competition"): return titre
	var identite: Dictionary = app.pack_manager.competition("nationale", "creation")
	var nom := str(identite.get("shortName", identite.get("name", ""))).strip_edges()
	# Noms de base inventés (competition-identities.cjs) : nom complet puis nom court, remplacés par le nom de la réalité active.
	if nom.is_empty(): return titre
	return titre.replace("Division fédérale française", nom) if titre.contains("Division fédérale française") else titre.replace("Fédérale", nom)

## Bandeau des défis (rien tant que le moteur n'a pas répondu, ou s'il n'en propose aucun).
static func build(app: Control, parent: Node, catalogue: Array, en_ligne: bool = false) -> void:
	var defis := liste(app)
	demander(app)
	if defis.is_empty(): return
	var actuel: Variant = app.management_ui.get(CHOIX, {})
	# Écran 02 (DA du 19/11/2026) : une ligne de liens sous les championnats, la grille garde la place.
	if en_ligne:
		_ligne(app, parent, catalogue, defis, actuel)
		return
	var cadre := C.v(6)
	cadre.name = "CreationDefis"
	parent.add_child(cadre)
	var tete := C.h(12)
	cadre.add_child(tete)
	tete.add_child(Kit.caps("Défis de départ", 21))
	tete.add_child(C.fill(Control.new()))
	var rangee := C.h(10)
	rangee.name = "CreationDefisCartes"
	cadre.add_child(rangee)
	for defi: Dictionary in defis:
		var offres: Array = (defi.get("clubs", []) as Array).filter(func(o: Dictionary) -> bool: return not _club(catalogue, int(o.club)).is_empty())
		if offres.is_empty(): continue
		var choisi := -1
		if actuel is Dictionary and str(actuel.get("id", "")) == str(defi.id): choisi = int(actuel.get("club", -1))
		var principal: Dictionary = offres[0]
		for offre: Dictionary in offres:
			if int(offre.club) == choisi: principal = offre
		var club := _club(catalogue, int(principal.club))
		var carte := Button.new()
		carte.name = "CreationDefi_" + str(defi.id)
		carte.focus_mode = Control.FOCUS_ALL
		carte.disabled = app.waiting
		carte.custom_minimum_size.y = C.px(150)
		carte.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		carte.tooltip_text = "%s\n%s\n%s" % [_titre(app, defi), defi.accroche, principal.raison]
		var actif := choisi == int(principal.club)
		var fond := C.box(Color("1d3328") if actif else Kit.SURFACE, Editorial.RAIL_GOLD if actif else Editorial.LINE, 6, 10)
		fond.border_width_left = maxi(2, C.px(4)) if actif else 1
		for etat in ["normal", "hover", "pressed", "focus", "disabled"]:
			var style := fond.duplicate() as StyleBoxFlat
			if etat == "hover": style.border_color = Editorial.RAIL_GOLD
			carte.add_theme_stylebox_override(etat, style)
		carte.pressed.connect(choisir.bind(app, str(defi.id), club))
		rangee.add_child(carte)
		var contenu := C.v(2)
		contenu.mouse_filter = Control.MOUSE_FILTER_IGNORE
		carte.add_child(contenu)
		contenu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, C.px(10))
		var titre := C.label(_titre(app, defi), 25, Editorial.RAIL_GOLD, true, 700)
		titre.clip_text = true
		contenu.add_child(titre)
		var nom := C.label(G.club_name(club), 28, C.IVORY, true, 700)
		nom.clip_text = true
		contenu.add_child(nom)
		var ligne := C.label("%s  %s · %s" % [etoiles(int(principal.difficulte)), principal.niveau, principal.objectif], 20, C.MUTED, false)
		ligne.clip_text = true
		contenu.add_child(ligne)
		# Autres clubs du même défi : un clic les propose à la place.
		if offres.size() > 1:
			var autres := C.h(6)
			contenu.add_child(autres)
			for offre: Dictionary in offres:
				if offre == principal: continue
				var autre := _club(catalogue, int(offre.club))
				var puce := Button.new()
				puce.name = "CreationDefiAutre_%s_%d" % [defi.id, int(offre.club)]
				puce.text = "%s %s" % [str(autre.get("abbr", G.club_name(autre))), etoiles(int(offre.difficulte)).replace("☆", "")]
				puce.tooltip_text = "%s · %s · %s" % [G.club_name(autre), offre.niveau, offre.raison]
				puce.flat = true
				puce.disabled = app.waiting
				puce.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(19)))
				puce.add_theme_color_override("font_color", C.MUTED)
				puce.add_theme_color_override("font_hover_color", C.IVORY)
				puce.pressed.connect(choisir.bind(app, str(defi.id), autre))
				autres.add_child(puce)

## Ligne des défis (écran 02) : « DÉFIS DE DÉPART » puis un lien par défi (titre, club, difficulté) ; le défi retenu
## porte « ✓ » et propose à la suite ses autres clubs. Un clic choisit le club et le défi (comme les cartes).
static func _ligne(app: Control, parent: Node, catalogue: Array, defis: Array, actuel: Variant) -> void:
	var bloc := C.v(0)
	bloc.name = "CreationDefis"
	parent.add_child(bloc)
	var rangee := HFlowContainer.new()
	rangee.name = "CreationDefisRang"
	rangee.add_theme_constant_override("h_separation", C.px(16))
	bloc.add_child(rangee)
	# Second rang, pour les seuls « ou … » du défi retenu, quand le premier n'a pas la place (voir _resserrer).
	var suite := C.h(18)
	suite.name = "CreationDefisSuite"
	suite.visible = false
	var retrait := Control.new()
	retrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	suite.add_child(retrait)
	bloc.add_child(suite)
	var retenu: Button = null
	var puces: Array[Button] = []
	bloc.resized.connect(func() -> void: _resserrer(app, bloc))
	var tete := C.label("DÉFIS DE DÉPART", 16, C.MUTED, true, 600)
	tete.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tete.tooltip_text = "Une histoire toute prête : choisis-en une, ou prends le club de ton choix."
	tete.mouse_filter = Control.MOUSE_FILTER_PASS
	rangee.add_child(tete)
	for defi: Dictionary in defis:
		var offres: Array = (defi.get("clubs", []) as Array).filter(func(o: Dictionary) -> bool: return not _club(catalogue, int(o.club)).is_empty())
		if offres.is_empty(): continue
		var choisi := -1
		if actuel is Dictionary and str(actuel.get("id", "")) == str(defi.id): choisi = int(actuel.get("club", -1))
		var principal: Dictionary = offres[0]
		for offre: Dictionary in offres:
			if int(offre.club) == choisi: principal = offre
		var club := _club(catalogue, int(principal.club))
		var actif := choisi == int(principal.club)
		var lien := Button.new()
		lien.name = "CreationDefi_" + str(defi.id)
		var marque := "✓ " if actif else ""
		var difficulte := etoiles(int(principal.difficulte)).replace("☆", "")
		var complet := "%s%s · %s %s" % [marque, _titre(app, defi), G.club_name(club), difficulte]
		lien.text = complet
		# Textes du plus complet au plus court (voir _resserrer) : le défi retenu garde son titre (avec le club, sa
		# ville, puis seul) ; le club seul n'est que le dernier recours. Les autres défis se réduisent à leur titre.
		if actif:
			retenu = lien
			lien.set_meta("textes", [complet, "%s%s · %s %s" % [marque, _titre(app, defi), _ville(club), difficulte], "%s%s %s" % [marque, _titre(app, defi), difficulte], "%s%s %s" % [marque, _ville(club), difficulte]])
		else:
			lien.set_meta("textes", [complet, "%s %s" % [_titre(app, defi), difficulte]])
		lien.tooltip_text = "%s\n%s\n%s · %s" % [_titre(app, defi), defi.accroche, principal.niveau, principal.raison]
		lien.disabled = app.waiting and app.last_command == "new_career"
		C.style_bouton_lien(lien, 17, actif)
		lien.custom_minimum_size.y = maxf(lien.custom_minimum_size.y, C.TARGET_MIN)
		lien.add_theme_font_override("font", C.BODY)
		lien.pressed.connect(choisir.bind(app, str(defi.id), club))
		rangee.add_child(lien)
		if not actif or offres.size() < 2: continue
		for offre: Dictionary in offres:
			if offre == principal: continue
			var autre := _club(catalogue, int(offre.club))
			var puce := Button.new()
			puce.name = "CreationDefiAutre_%s_%d" % [defi.id, int(offre.club)]
			puce.text = "ou %s" % G.club_name(autre)
			# Nom entier ; faute de place, la ville (jamais un sigle seul).
			puce.set_meta("textes", [puce.text, "ou " + _ville(autre)])
			puce.tooltip_text = "%s · %s · %s" % [G.club_name(autre), offre.niveau, offre.raison]
			puce.disabled = lien.disabled
			C.style_bouton_lien(puce, 16)
			puce.custom_minimum_size.y = C.TARGET_MIN
			puce.add_theme_font_override("font", C.BODY)
			puce.add_theme_color_override("font_color", C.MUTED)
			puce.pressed.connect(choisir.bind(app, str(defi.id), autre))
			rangee.add_child(puce)
			puces.append(puce)
	bloc.set_meta("retenu", retenu)
	bloc.set_meta("puces", puces)

## Ville du club (son nom s'il n'en a pas) : le nom court des « ou … » et du défi retenu quand la place manque.
static func _ville(club: Dictionary) -> String:
	var ville := str(G.identity(club).get("city", "")).strip_edges()
	return G.club_name(club) if ville.is_empty() else ville

## Place de la ligne des défis. Dans l'ordre : tout en entier sur un rang ; les autres défis réduits à leur titre ; les
## « ou … » sur un second rang, noms entiers, seulement si le panneau du club tient sans défiler et Gabi reste entier ;
## sinon un rang avec les villes. Mesure au texte, refaite seulement quand la largeur change.
static func _resserrer(app: Control, bloc: VBoxContainer) -> void:
	# Déplacer un « ou … » redimensionne le bloc : la mesure ne se relance pas elle-même.
	if bloc.has_meta("en_cours") or bloc.size.x <= 0 or is_equal_approx(float(bloc.get_meta("largeur", -1.0)), bloc.size.x): return
	bloc.set_meta("largeur", bloc.size.x)
	bloc.set_meta("en_cours", true)
	_choisir_rangs(app, bloc)
	bloc.remove_meta("en_cours")

static func _choisir_rangs(app: Control, bloc: VBoxContainer) -> void:
	var puces: Array = bloc.get_meta("puces", [])
	_rangs(bloc, false)
	for autres: int in [0, 1]:
		if _poser(bloc, 0, autres, 0): return
	if puces.is_empty(): return
	_rangs(bloc, true)
	for retenu: int in 3:
		if not _poser(bloc, retenu, 1, 0): continue
		if _aligner(bloc):
			_verifier_panneau(app, bloc)
			return
		break
	_un_rang(bloc)

## Un seul rang, les « ou … » réduits à la ville s'il le faut ; le défi retenu garde son titre tant qu'il tient.
static func _un_rang(bloc: VBoxContainer) -> void:
	_rangs(bloc, false)
	for essai: Array in [[0, 0], [1, 0], [2, 0], [0, 1], [1, 1], [2, 1], [3, 1]]:
		if _poser(bloc, essai[0], 1, essai[1]): return

## Lien du défi retenu (null sans défi choisi).
static func _retenu(bloc: VBoxContainer) -> Button:
	return bloc.get_meta("retenu") as Button if bloc.has_meta("retenu") else null

## Pose les textes (défi retenu, autres défis, « ou … ») et dit si le premier rang tient dans la largeur.
static func _poser(bloc: VBoxContainer, retenu: int, autres: int, puce: int) -> bool:
	var rangee := bloc.get_node("CreationDefisRang") as HFlowContainer
	var actif := _retenu(bloc)
	var puces: Array = bloc.get_meta("puces", [])
	var total := 0.0
	var n := 0
	for enfant: Control in bloc.find_children("*", "Control", true, false):
		var dans_rang := enfant.get_parent() == rangee
		var bouton := enfant as Button
		if bouton != null and bouton.has_meta("textes"):
			var textes: Array = bouton.get_meta("textes")
			var niveau := retenu if bouton == actif else (puce if bouton in puces else autres)
			bouton.text = str(textes[mini(niveau, textes.size() - 1)])
		if not dans_rang: continue
		n += 1
		total += _largeur(enfant)
	return total + rangee.get_theme_constant("h_separation") * maxi(0, n - 1) <= bloc.size.x

## Largeur d'un élément de la ligne, calculée au texte (la taille minimale n'est pas encore à jour).
static func _largeur(element: Control) -> float:
	var b := element as Button
	if b == null: return element.get_combined_minimum_size().x
	var style := b.get_theme_stylebox("normal")
	var marges := style.get_margin(SIDE_LEFT) + style.get_margin(SIDE_RIGHT) if style != null else 0.0
	var police := b.get_theme_font("font")
	var texte := police.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x if police != null else 0.0
	return maxf(b.custom_minimum_size.x, ceilf(texte + marges))

## Déplace les « ou … » au second rang (ou les remet derrière le défi retenu) ; les marges autour de la ligne se
## resserrent quand elle en a deux.
static func _rangs(bloc: VBoxContainer, deux: bool) -> void:
	var rangee := bloc.get_node("CreationDefisRang") as HFlowContainer
	var suite := bloc.get_node("CreationDefisSuite") as HBoxContainer
	var actif := _retenu(bloc)
	var puces: Array = bloc.get_meta("puces", [])
	for i in puces.size():
		var puce: Button = puces[i]
		var cible: Container = suite if deux else rangee
		if puce.get_parent() == cible: continue
		puce.get_parent().remove_child(puce)
		cible.add_child(puce)
		if not deux: rangee.move_child(puce, actif.get_index() + 1 + i)
	suite.visible = deux
	var marge := bloc.get_parent() as Control
	marge.add_theme_constant_override("margin_top", 0 if deux else C.px(8))
	var ecart := marge.get_parent().find_child("CreationDefisEcart", false, false) as Control
	if ecart != null: ecart.custom_minimum_size.y = C.px(6 if deux else 20)

## Le second rang commence sous le défi retenu (sans dépasser à droite). Faux s'il est plus large que la ligne.
static func _aligner(bloc: VBoxContainer) -> bool:
	var rangee := bloc.get_node("CreationDefisRang") as HFlowContainer
	var suite := bloc.get_node("CreationDefisSuite") as HBoxContainer
	var actif := _retenu(bloc)
	var sep := float(suite.get_theme_constant("separation"))
	var avant := 0.0
	for enfant: Control in rangee.get_children():
		if enfant == actif: break
		avant += _largeur(enfant) + rangee.get_theme_constant("h_separation")
	var largeur := 0.0
	var puces: Array = bloc.get_meta("puces", [])
	for puce: Button in puces: largeur += _largeur(puce) + sep
	if largeur > bloc.size.x: return false
	(suite.get_child(0) as Control).custom_minimum_size.x = floorf(clampf(avant - sep, 0.0, bloc.size.x - largeur))
	return true

## Une fois la page replacée : si le panneau du club doit défiler (Gabi serait rogné), retour à un seul rang.
static func _verifier_panneau(app: Control, bloc: VBoxContainer) -> void:
	var arbre := bloc.get_tree()
	for image in 6:
		await arbre.process_frame
		if not is_instance_valid(app) or not is_instance_valid(bloc) or not bloc.is_inside_tree(): return
	if not is_instance_valid(app.root_content): return
	var bas := app.root_content.find_child("CreationDossierMore", true, false) as ScrollContainer
	if bas == null or bas.get_child_count() == 0: return
	if (bas.get_child(0) as Control).get_combined_minimum_size().y > bas.size.y + 1.0: _un_rang(bloc)
