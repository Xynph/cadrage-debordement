extends RefCounted
## Sous-pages du Recrutement (décision de Léo du 19/11/2026 : jamais de petite fenêtre, un clic change d'écran) :
## « Repérer la relève », « Marché entre clubs », « Offre au joueur »
## (négociation du contrat) et « Rapport d'observation ». Chacune garde la coque, un retour « ← Retour au recrutement »
## (Échap) et une étape d'historique Précédent / Suivant (`management_ui.recrutement_page`, voir navigation_controller.gd).
##
## Les vues existantes (regen_scouting_view, interclub_market_view, contract_negotiation,
## decision_views) construisent encore leur contenu dans une fenêtre. Ici, la fenêtre est construite puis ADOPTÉE : elle est
## masquée (jamais affichée), son contenu passe dans la page, et ses boutons « valider / annuler » deviennent ceux de la page.
## Le contenu survit aux rendus de l'écran (il retourne dans un hôte caché de l'application, puis dans la page suivante) ;
## la fermeture de la fenêtre d'origine (`queue_free` après une action) ferme la page. Aucune commande n'est dupliquée.
## Exemple : `Pages.ouvrir(app, "releve")`, `Pages.ouvrir(app, "contrat_agent", {"player_id": id, "libre": true})`.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Ferme = preload("res://ui/ferme.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const HOTE := "RecrutementHote"
## Écrans de transfert « un écran par offre » (transfert_kit.gd) : liste des affaires, A1 à A4 de l'achat, V1 de la vente.
const TRANSFERTS := ["affaires", "offre_club", "reponse_club", "contrat_agent", "accord", "offre_recue", "dernier_jour"]
## Relève : plus une sous-page (D7, accord de Léo via le directeur, 30/11) mais une source du tableau (recruitment_releve.gd).
const PAGES := ["interclub", "rapport", "dossier", "recruteur", "affaires", "offre_club", "reponse_club", "contrat_agent", "accord", "offre_recue", "dernier_jour"]
const TITRES := {"interclub":"Marché entre clubs", "rapport":"Rapport d’observation", "dossier":"Dossier", "recruteur":"Rapport du recruteur", "affaires":"Affaires en cours", "offre_club":"Faire une offre", "reponse_club":"Réponse du club", "contrat_agent":"Contrat avec l’agent", "accord":"Accord", "offre_recue":"Offre reçue", "dernier_jour":"Dernière minute"}
const LARGEUR := 1560.0

## Sous-page demandée (sinon "").
static func actuelle(app: Control) -> String:
	var etat: Variant = app.management_ui.get("recrutement_page")
	if not etat is Dictionary: return ""
	var page := str(etat.get("kind", ""))
	return page if page in PAGES else ""

static func etat(app: Control) -> Dictionary:
	var valeur: Variant = app.management_ui.get("recrutement_page")
	return valeur if valeur is Dictionary else {}

## Ouvre une sous-page : `args` = {player_id, tab, role, report_id} selon la page.
static func ouvrir(app: Control, page: String, args: Dictionary = {}) -> void:
	if page == "releve":
		load("res://ui/immersive08/recruitment_releve.gd").ouvrir(app)
		return
	if page not in PAGES: return
	_vider_hote(app)
	var contenu := {"kind": page}
	contenu.merge(args)
	app.management_ui.recrutement_page = contenu
	# Depuis la fiche d'une piste (« Approcher le joueur ») : la sous-page remplace la fiche (le retour mène à la liste).
	app.management_ui.erase("fiche_joueur")
	app._navigate("Recrutement", true, true)
	var cible := app.root_content.find_child("RecrutementRetour", true, false) as Control
	if cible != null: _focus_id.call_deferred(cible.get_instance_id())

## Focus rendu en différé, par identifiant : la page a pu être reconstruite entre-temps (nœud libéré ou sorti de l'arbre).
static func _focus_id(id: int) -> void:
	var cible := instance_from_id(id) as Control
	if cible != null and cible.is_inside_tree() and cible.is_visible_in_tree(): cible.grab_focus()

static func _focus_si_libre(id: int) -> void:
	var cible := instance_from_id(id) as Control
	if cible == null or not cible.is_inside_tree(): return
	var tenant := cible.get_viewport().gui_get_focus_owner()
	if tenant == null or tenant.is_queued_for_deletion() or not tenant.is_visible_in_tree(): _focus_id(id)

static func fermer(app: Control) -> void:
	_vider_hote(app)
	app.management_ui.erase("recrutement_page")
	app._navigate("Recrutement", true, true)

## Ferme la sous-page et rouvre l'écran d'où l'on vient (le Suivi).
static func fermer_vers(app: Control, route: String) -> void:
	_vider_hote(app)
	app.management_ui.erase("recrutement_page")
	app._navigate(route, true, true)

## « ← Retour » : un dossier revient au catalogue d'où il vient (relève ou marché entre clubs), le reste à la liste.
static func retour(app: Control) -> void:
	var courant := etat(app)
	var genre := str(courant.get("kind", ""))
	if genre in TRANSFERTS:
		var retour_page: Variant = courant.get("retour_page")
		if retour_page is Dictionary and str(retour_page.get("kind", "")) == "origine":
			# Revenir d'où l'on vient (Recrutement, fiche, courrier) ; sans étape d'historique, le Recrutement.
			var navigation: Variant = app.get("navigation_controller")
			if not (navigation != null and navigation.revenir()): fermer(app)
		elif retour_page is Dictionary and str(retour_page.get("kind", "")) == "fiche" and retour_page.get("fiche") is Dictionary:
			# Approché depuis la fiche complète d'une piste : retour à cette fiche (lien et Échap).
			var fiche: Dictionary = (retour_page.fiche as Dictionary).duplicate(true)
			_vider_hote(app)
			app.management_ui.erase("recrutement_page")
			app.management_ui.fiche_joueur = fiche
			if app.management_ui.get("market") is Dictionary: app.management_ui.market.player_id = str(fiche.get("id", ""))
			app._navigate("Recrutement", true, true)
		elif retour_page is Dictionary and str(retour_page.get("kind", "")) in PAGES:
			var args: Dictionary = (retour_page as Dictionary).duplicate()
			args.erase("kind")
			ouvrir(app, str(retour_page.kind), args)
		elif genre in ["affaires", "dernier_jour"] or bool(courant.get("libre", false)): fermer(app)
		else: ouvrir(app, "affaires")
		return
	if genre == "dossier" and str(courant.get("retour", "")) == "suivi":
		fermer_vers(app, "Suivi")
	elif str(courant.get("kind", "")) == "dossier" and str(courant.get("retour", "")) in ["releve", "interclub"]: ouvrir(app, str(courant.retour))
	# Vue du pré-contrat : posée sur le marché entre clubs, le retour revient à sa liste.
	elif genre == "interclub" and courant.has("precontrat"):
		courant.erase("precontrat")
		app._render(false)
	else: fermer(app)

## Dossier d'une piste de la relève ou du marché entre clubs : sous-page (portrait, onglets, retour au catalogue).
static func ouvrir_dossier(app: Control, source: String, id: String) -> bool:
	var Prospect: Variant = load("res://ui/prospect_profile.gd")
	if not Prospect.target_available(app, source, id): return false
	var origine := actuelle(app)
	# Ouvert depuis le Suivi : « Retour » et Échap y ramènent (la liste d'origine, pas le catalogue).
	var retour_vers := "suivi" if str(app.route) == "Suivi" else origine if origine in ["releve", "interclub"] else "interclub" if source == "interclub" else "releve"
	ouvrir(app, "dossier", {"source": source, "id": id, "retour": retour_vers})
	return true

## Clé d'historique d'une sous-page (une étape Précédent / Suivant par page et par dossier) et son inverse.
static func cle(courant: Dictionary) -> String:
	var kind := str(courant.get("kind", ""))
	if kind == "recruteur": return "recruteur|" + str(courant.get("player_id", ""))
	# Joker médical : le blessé remplacé fait partie de la clé (sans lui la page rouvrirait un recrutement ordinaire).
	if kind in TRANSFERTS: return "%s|%s|%s|%s%s" % [kind, str(courant.get("id", "")), str(courant.get("player_id", "")), str(courant.get("seller_id", "")), "|" + str(courant.joker) if courant.has("joker") else ""]
	if kind != "dossier": return kind
	return "dossier|%s|%s|%s" % [str(courant.get("source", "")), str(courant.get("id", "")), str(courant.get("retour", ""))]

static func depuis_cle(valeur: String) -> Dictionary:
	if valeur.begins_with("recruteur|"): return {"kind": "recruteur", "player_id": valeur.substr(10)}
	var champs := valeur.split("|")
	if champs[0] in TRANSFERTS:
		var page := {"kind": champs[0], "id": champs[1] if champs.size() > 1 else "", "player_id": champs[2] if champs.size() > 2 else "", "seller_id": champs[3] if champs.size() > 3 else ""}
		if champs.size() > 4: page.merge({"joker": champs[4], "libre": true})
		return page
	if not valeur.begins_with("dossier|"): return {"kind": valeur}
	var morceaux := valeur.split("|")
	return {"kind": "dossier", "source": morceaux[1] if morceaux.size() > 1 else "", "id": morceaux[2] if morceaux.size() > 2 else "", "retour": morceaux[3] if morceaux.size() > 3 else "releve"}

static func _vider_hote(app: Control) -> void:
	var hote := app.get_node_or_null(HOTE)
	if hote == null: return
	var fenetre: Variant = hote.get_meta("fenetre", null)
	app.remove_child(hote)
	hote.queue_free()
	if is_instance_valid(fenetre) and fenetre is Window:
		fenetre.set_meta("en_page", false)
		fenetre.hide()
		fenetre.queue_free()

## Page entière : barre de retour, titre, contenu adopté (ou dossier construit ici).
static func build(app: Control, page: Control, kind: String) -> void:
	var courant := etat(app)
	var libelle_retour := "← Retour au recrutement"
	if kind in TRANSFERTS and kind != "affaires":
		var genre_retour := str(courant.get("retour_page", {}).get("kind", ""))
		# Libellé = destination réelle du retour (lien comme Échap) : marché entre clubs, dossier, rapport, fiche, affaires.
		libelle_retour = {"dossier": "← Retour au dossier", "interclub": "← Retour au marché entre clubs", "recruteur": "← Retour au rapport du recruteur", "rapport": "← Retour au rapport", "fiche": "← Retour à la fiche"}.get(genre_retour, "← Retour aux affaires")
		# Joueur libre approché depuis le Recrutement (sans page de retour) : le retour ferme la page, vers le Recrutement.
		if genre_retour.is_empty() and (bool(courant.get("libre", false)) or kind == "dernier_jour"): libelle_retour = "← Retour au recrutement"
		if genre_retour == "origine": libelle_retour = {"Recrutement": "← Retour au recrutement", "Effectif": "← Retour à la fiche"}.get(str(courant.retour_page.get("route", "")), "← Retour")
	if kind == "dossier": libelle_retour = "← Retour " + ("au Suivi" if str(courant.get("retour", "")) == "suivi" else "au marché entre clubs" if str(courant.get("retour", "")) == "interclub" else "à la relève")
	var fiche_cible: bool = kind == "interclub" and load("res://ui/immersive08/marche_entre_clubs.gd").vue_ouverte(app, courant)
	if fiche_cible: libelle_retour = "← Marché entre clubs"
	var lien_retour := Kit.lien(page, Rect2(0, 4, 0, 38), libelle_retour, func(): retour(app), "RecrutementRetour", 20)
	lien_retour.tooltip_text = ""
	Kit.focus_clavier(lien_retour)
	# Page reconstruite (réponse d'un devis, rôle promis…) : le focus clavier tenu par l'ancienne page est perdu ; le retour,
	# sans effet, le reprend (action la plus sûre par défaut, comme l'Annuler de l'ancienne fenêtre).
	_focus_si_libre.call_deferred(lien_retour.get_instance_id())
	Kit.touche(page, lien_retour.size.x / C.density + 10, 32, "Échap")
	# Dernier jour des transferts (maquette C) : la page entière, bandeau jaune à la place du titre.
	if kind == "dernier_jour":
		load("res://ui/immersive08/transfert_dernier_jour.gd").construire(app, page)
		return
	var titre := Kit.titre_page(page, 0, 98, str(TITRES.get(kind, "")), 38, 1400)
	titre.name = "RecrutementSubpageTitle"
	if not fiche_cible: D.line(page, Vector2(0, 122), Vector2(2248, 122), Charte.FILET)
	var cadre := D.rect(page, Rect2(0, 146, LARGEUR, 1000), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	cadre.name = "RecrutementSubpage_" + kind
	cadre.mouse_filter = Control.MOUSE_FILTER_PASS
	cadre.clip_contents = true
	if kind == "dossier":
		_dossier(app, cadre, titre, courant)
		return
	if kind == "recruteur":
		load("res://ui/immersive08/rapport_recruteur.gd").construire(app, cadre, titre, courant)
		return
	# Marché entre clubs : liste à lignes construite dans la page (plus de fenêtre adoptée, 30/11/2026).
	if kind == "interclub":
		load("res://ui/immersive08/marche_entre_clubs.gd").construire(app, cadre, titre, courant)
		return
	if kind in TRANSFERTS:
		load("res://ui/immersive08/transfert_%s.gd" % {"affaires": "affaires", "offre_club": "offre", "reponse_club": "reponse", "contrat_agent": "contrat", "accord": "accord", "offre_recue": "vente"}[kind]).construire(app, cadre, titre, courant)
		return
	var hote := _hote(app, kind)
	if hote == null:
		D.text(cadre, 24, 60, "Cet écran n’est pas disponible pour le moment.", 22, Charte.IVOIRE_2, 600, 1200)
		return
	var fenetre := hote.get_meta("fenetre") as AcceptDialog
	var contenu: Array = hote.get_meta("contenu", [])
	var zone := Control.new()
	zone.name = "RecrutementAdopte"
	cadre.add_child(zone)
	D.place(zone, Rect2(24, 18, LARGEUR - 48, 900))
	for enfant: Variant in contenu:
		if not is_instance_valid(enfant): continue
		if enfant.get_parent() != null: enfant.get_parent().remove_child(enfant)
		zone.add_child(enfant)
		(enfant as Control).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		(enfant as Control).theme = fenetre.theme
	_charte(zone)
	_suivre_ajouts(zone)
	# Boutons de la fenêtre d'origine (valider / annuler) : repris dans le pied de la page.
	var pied := Rect2(24, 930, LARGEUR - 48, 56)
	var ok := fenetre.get_ok_button()
	var confirmation := fenetre is ConfirmationDialog
	var annuler: Button = (fenetre as ConfirmationDialog).get_cancel_button() if confirmation else null
	if confirmation and ok.visible:
		# Bouton principal de la vue adoptée, en un clic. Offre au joueur (négociation avec l'agent, idée 18, règle du 23/11
		# « un clic applique ») : « Signer si accord » envoie l'offre directement, sans confirmation en place.
		var libelle := str(ok.text)
		var valider := Kit.bouton_ivoire(cadre, Rect2(pied.position.x, pied.position.y, 560, 46), libelle, func(): _signer(ok), "RecrutementPageValider")
		# Copie du bouton de la vue adoptée : fermé là-bas avec un motif (ui/ferme.gd), le même mot est repris ici.
		Ferme.si(valider, ok.disabled and ok.has_meta("ferme_cle"), str(ok.get_meta("ferme_cle", "ferme")))
		Ferme.occupe(valider, ok.disabled)
		valider.set_meta("source", ok)
		var suivi := Timer.new()
		suivi.wait_time = .25
		suivi.autostart = true
		# Références faibles : la fenêtre d'origine est libérée dès l'envoi, avant la fermeture (différée) de la page ;
		# un lambda qui capture un objet libéré provoque une erreur moteur à chaque tic.
		var ok_faible: WeakRef = weakref(ok)
		var valider_faible: WeakRef = weakref(valider)
		suivi.timeout.connect(func():
			var source := ok_faible.get_ref() as Button
			var bouton := valider_faible.get_ref() as Button
			if source != null and bouton != null:
				var cle := str(source.get_meta("ferme_cle", "")) if source.disabled else ""
				if not cle.is_empty():
					if Ferme.raison(bouton) != Ferme.mot(cle): Ferme.si(bouton, true, cle)
					return
				Ferme.si(bouton, false, "")
				Ferme.occupe(bouton, source.disabled)
				bouton.text = str(source.text).to_upper())
		valider.add_child(suivi)
		var lien := Kit.lien(cadre, Rect2(pied.position.x + 600, pied.position.y + 4, 0, 38), str(annuler.text).capitalize(), func():
				if is_instance_valid(annuler):
					annuler.pressed.emit(), "RecrutementPageAnnuler", 20)
		lien.set_meta("source", annuler)
		Kit.focus_clavier(lien)
		_focus_id.call_deferred((lien as Control).get_instance_id())
		# Rallonge au conseil (offre refusée par l'enveloppe) : le bouton de la vue adoptée finit sous la zone défilante, hors de
		# vue ; il est repris dans le pied, à côté de « Fermer ». Un clic envoie la demande (aucune confirmation) ; après un
		# refus il est grisé avec la date de réouverture.
		var rallonge := zone.find_child("ContractTransferBudgetExtension", true, false) as Button
		if rallonge != null:
			var rallonge_faible: WeakRef = weakref(rallonge)
			var demander := Kit.bouton_ivoire(cadre, Rect2(pied.position.x + 760, pied.position.y, 760, 46), str(rallonge.text), func():
					var source := rallonge_faible.get_ref() as Button
					if source != null and not source.disabled: source.pressed.emit(), "RecrutementPageRallonge")
			demander.disabled = rallonge.disabled

## Bouton principal de la page : envoie la vue adoptée (offre au joueur : « Signer si accord ») en un clic.
static func _signer(ok: Button) -> void:
	if is_instance_valid(ok) and not ok.disabled: ok.pressed.emit()

# --- Habillage aux jetons de la charte des vues adoptées (anciennes fenêtres) --------------------------------------------

## Or / jaune → ivoire (l'or est réservé à Continuer), vert du carnet → vert de la charte, fonds verts → panneau.
static func _teinte(couleur: Color, fond: bool = false) -> Color:
	if couleur.a <= .01: return couleur
	if couleur.r > .7 and couleur.g > .5 and couleur.b < .55: return Charte.FILET if fond else Charte.IVOIRE
	if couleur.g > couleur.r + .04 and couleur.g > couleur.b + .02: return Charte.PANNEAU_3 if fond and couleur.v < .5 else Charte.V
	return couleur

## Par identifiant : un nœud libéré avant l'appel différé (page reconstruite) ne doit pas lever d'erreur moteur.
static func _teindre_id(id: int) -> void:
	var noeud := instance_from_id(id) as Node
	if noeud != null: _teindre(noeud)

static func _teindre(noeud: Node) -> void:
	if not is_instance_valid(noeud) or not noeud is Control: return
	if noeud.get_meta("style_charte", false): return
	var controle := noeud as Control
	# Un seul recalcul du thème par élément, tous réglages compris.
	controle.begin_bulk_theme_override()
	for cle_couleur in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color", "font_placeholder_color"]:
		if controle.has_theme_color_override(cle_couleur): controle.add_theme_color_override(cle_couleur, _teinte(controle.get_theme_color(cle_couleur)))
	for etat_style in ["panel", "normal", "hover", "pressed", "focus", "disabled", "read_only", "fill", "background"]:
		if not controle.has_theme_stylebox_override(etat_style): continue
		var style := controle.get_theme_stylebox(etat_style) as StyleBoxFlat
		if style == null: continue
		# Un même style peut servir à beaucoup d'éléments : y écrire, même la valeur qu'il a déjà, les refait tous.
		var fond := _teinte(style.bg_color, true)
		if style.bg_color != fond: style.bg_color = fond
		var trait_ := _teinte(style.border_color, true)
		if style.border_color != trait_: style.border_color = trait_
		var rayon := _rayon_charte(etat_style, controle)
		for coin: Corner in [CORNER_TOP_LEFT, CORNER_TOP_RIGHT, CORNER_BOTTOM_RIGHT, CORNER_BOTTOM_LEFT]:
			if style.get_corner_radius(coin) != rayon: style.set_corner_radius(coin, rayon)
	# Boutons d'action d'une ancienne fenêtre : style « lien » de la charte (un seul ivoire plein par écran, celui de la page).
	if noeud is Button and not (noeud is CheckBox or noeud is OptionButton or noeud is MenuButton or noeud is CheckButton):
		C.style_bouton_lien(noeud as Button, 19, false, false)
	controle.end_bulk_theme_override()

## Rayon de la charte finale selon le rôle du style : panneau 12 (dans la page), jauge pilule, champ de texte multiligne 6, champs et boutons pilule.
static func _rayon_charte(etat_style: String, controle: Control) -> int:
	if etat_style == "panel": return Charte.RAYON_CARTE
	if etat_style == "fill" or etat_style == "background": return Charte.RAYON_PILULE
	if controle is TextEdit or controle is ItemList or controle is Tree: return Charte.RAYON_PETIT
	return Charte.RAYON_PILULE

static func _charte(racine: Node) -> void:
	_teindre(racine)
	for enfant in racine.find_children("*", "Control", true, false): _teindre(enfant)

## Les vues adoptées se redessinent (nouvelles cartes, nouveaux boutons) : chaque ajout reçoit le même habillage.
static func _suivre_ajouts(zone: Control) -> void:
	var arbre := zone.get_tree()
	if arbre == null: return
	var accroche := func(ajout: Node):
		if is_instance_valid(zone) and zone.is_ancestor_of(ajout): _teindre_id.call_deferred(ajout.get_instance_id())
	arbre.node_added.connect(accroche)
	zone.tree_exiting.connect(func():
		if arbre.node_added.is_connected(accroche): arbre.node_added.disconnect(accroche))

# --- Dossier (relève, marché entre clubs) ------------------------------------------------------------------------------

## Dossier d'une piste : identité, onglets Profil / Observation / Contrat / Ton effectif (mêmes lectures que l'ancienne
## fenêtre `prospect_profile.gd`). Lecture seule : aucune commande. Nom = fiche complète quand la piste est aussi sur le marché.
static func _dossier(app: Control, cadre: Control, titre: Label, courant: Dictionary) -> void:
	var Prospect: Variant = load("res://ui/prospect_profile.gd")
	var G = load("res://ui/carnet_skin.gd")
	var source := str(courant.get("source", ""))
	var id := str(courant.get("id", ""))
	var personne: Dictionary = Prospect.projected_person(app, source, id)
	if personne.is_empty():
		D.text(cadre, 24, 60, "Ce dossier n’est plus disponible.", 22, Charte.IVOIRE_2, 600, 1200)
		return
	titre.text = ("Dossier · " + str(personne.get("name", ""))).to_upper()
	var portrait: Control = G.portrait(0, C.px(96), personne)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(portrait)
	D.place(portrait, Rect2(24, 24, 96, 96))
	var sur_le_marche: bool = not load("res://ui/immersive08/fiche_commune.gd").trouver(app, id, "market").is_empty()
	var nom_texte := str(personne.get("name", "—"))
	if sur_le_marche:
		Kit.nom(app, cadre, Rect2(148, 30, 700, 44), nom_texte, id, "ProspectProfileName", Charte.IVOIRE, 30)
	else:
		var nom_label := D.text(cadre, 148, 62, nom_texte, 30, Charte.IVOIRE, 700, 900)
		nom_label.name = "ProspectProfileName"
	Kit.texte(cadre, 148, 104, "%s · %s ans" % [str(personne.get("pos", "—")), G.n(personne.get("age", "—"))], Charte.IVOIRE_2, 800, 19)
	if sur_le_marche:
		var fiche := Kit.lien(cadre, Rect2(1180, 98 if source == "interclub" else 36, 0, 38), "Ouvrir la fiche complète →", func(): app.navigation_controller.open_entity({"kind":"market", "id":id}), "ProspectOpenSheet", 19, true)
		fiche.tooltip_text = ""
	# Joueur d'un autre club : « Faire une offre » ouvre l'écran de l'offre au club (ou de l'affaire déjà ouverte).
	if source == "interclub" and personne.get("clubId") != null:
		var Transfert: Script = load("res://ui/immersive08/transfert_kit.gd")
		var ouverte: Dictionary = Transfert.affaire_du_joueur(app, id, true)
		var retour := {"kind": "dossier", "source": source, "id": id, "retour": str(courant.get("retour", "interclub"))}
		# Vrai bouton (contour ivoire marqué, grand), dans la tête du dossier près du nom et du contrat : l'entrée de l'achat.
		var offrir: Button = Transfert.action(cadre, Rect2(LARGEUR - 24 - 400, 28, 400, 64), "Suivre l’affaire" if not ouverte.is_empty() else "Faire une offre", "TransfertFaireUneOffre", func():
				if ouverte.is_empty(): Transfert.ouvrir(app, "offre_club", {"player_id": id, "seller_id": int(float(str(personne.clubId))), "retour_page": retour})
				else: Transfert.ouvrir_affaire(app, ouverte, retour), true)
		offrir.add_theme_font_size_override("font_size", maxi(16, C.px(25)))
		offrir.set_meta("style_charte", true)
		offrir.tooltip_text = ""
		# Vedette qui refuse notre club : pas d’offre à monter pour rien.
		if ouverte.is_empty() and personne.get("vedette", false):
			offrir.disabled = true
			offrir.text = "Refuse de venir"
			offrir.tooltip_text = str(personne.get("reason", ""))
	var onglets := TabContainer.new()
	onglets.name = "ProspectProfileTabs"
	cadre.add_child(onglets)
	D.place(onglets, Rect2(24, 140, LARGEUR - 48, 820))
	var profil: VBoxContainer = G.scroll(onglets)
	profil.get_parent().name = "Profil"
	Prospect._profile(profil, personne, source)
	var observation: VBoxContainer = G.scroll(onglets)
	observation.get_parent().name = "Observation"
	Prospect._observation(observation, personne)
	# Marché entre clubs : qualités lues dans la fiche du club vendeur (demandée à l'ouverture, la réponse reconstruit la page).
	if source == "interclub":
		if Prospect.qualites_visibles(personne):
			var qualites: VBoxContainer = G.scroll(onglets)
			qualites.get_parent().name = "Qualités"
			Prospect.qualites(app, qualites, personne)
		else: Prospect.demander_qualites(app, personne)
	var contrat: VBoxContainer = G.scroll(onglets)
	contrat.get_parent().name = "Contrat"
	Prospect._contract(contrat, personne, source)
	var effectif: VBoxContainer = G.scroll(onglets)
	effectif.get_parent().name = "Ton effectif"
	Prospect._squad(effectif, app.model.get("squad", []), personne)
	_encre_claire(onglets)
	_charte(cadre)

## Le dossier est posé sur le panneau sombre de la page, mais ses lignes sont écrites avec l'encre du carnet (feuille claire) :
## sombre sur sombre, illisibles (Indemnité au club, Salaire proposé…). Encre → ivoire, encre secondaire → ivoire secondaire.
static func _encre_claire(racine: Node) -> void:
	for noeud: Node in racine.find_children("*", "Label", true, false):
		var etiquette := noeud as Label
		if not etiquette.has_theme_color_override("font_color"): continue
		var couleur := etiquette.get_theme_color("font_color")
		if couleur == Charte.ENCRE: etiquette.add_theme_color_override("font_color", Charte.IVOIRE)
		elif couleur == Charte.ENCRE_2: etiquette.add_theme_color_override("font_color", Charte.IVOIRE_2)

## Hôte du contenu adopté pour cette page : créé au premier affichage (construit la fenêtre d'origine puis l'adopte).
static func _hote(app: Control, kind: String) -> Control:
	var hote := app.get_node_or_null(HOTE) as Control
	if hote != null and str(hote.get_meta("kind", "")) == kind and is_instance_valid(hote.get_meta("fenetre", null)): return hote
	if hote != null: _vider_hote(app)
	var fenetre := _creer(app, kind)
	if fenetre == null: return null
	return _adopter(app, kind, fenetre)

static func _derniere_fenetre(app: Control) -> AcceptDialog:
	for i in range(app.get_child_count() - 1, -1, -1):
		var enfant := app.get_child(i)
		if enfant is AcceptDialog and enfant != app.get("file_dialog") and not enfant.is_queued_for_deletion() and not bool(enfant.get_meta("en_page", false)): return enfant
	return null

static func _creer(app: Control, kind: String) -> AcceptDialog:
	var args := etat(app)
	match kind:
		"rapport":
			var Recruitment: Variant = load("res://ui/immersive08/recruitment_canvas.gd")
			if not Recruitment.open_report(app, str(args.get("report_id", ""))): return null
			return _derniere_fenetre(app)
	return null

static func _adopter(app: Control, kind: String, fenetre: AcceptDialog) -> Control:
	var hote := Control.new()
	hote.name = HOTE
	hote.visible = false
	hote.set_meta("kind", kind)
	app.add_child(hote)
	_prendre(app, kind, hote, fenetre)
	return hote

## Reprend le contenu d'une fenêtre : masquée (jamais affichée), ses contrôles passent dans l'hôte.
static func _prendre(app: Control, kind: String, hote: Control, fenetre: AcceptDialog) -> void:
	hote.set_meta("fenetre", fenetre)
	fenetre.set_meta("en_page", true)
	var contenu: Array = []
	for enfant in fenetre.get_children():
		if enfant is Control:
			fenetre.remove_child(enfant)
			hote.add_child(enfant)
			contenu.append(enfant)
	hote.set_meta("contenu", contenu)
	fenetre.hide()
	# La fenêtre d'origine se ferme (queue_free après une action) : la page se ferme, sauf si une nouvelle fenêtre de la
	# même vue la remplace (devis rouvert avec la réponse du conseil) : elle est alors adoptée à son tour.
	# La fonction ne capture que l'application et la fenêtre (l'hôte peut déjà être libéré à ce moment).
	fenetre.tree_exiting.connect(func():
		if not is_instance_valid(app): return
		var courant := app.get_node_or_null(HOTE)
		if courant == null or courant.get_meta("fenetre", null) != fenetre: return
		_relais.call_deferred(app, kind, 0), CONNECT_ONE_SHOT)

## Après la fermeture d'une fenêtre adoptée : la page suit la fenêtre qui la remplace, attend la réponse du moteur,
## ou se ferme.
static func _relais(app: Variant, kind: String, essai: int, fenetre_avant: Variant = null) -> void:
	if not is_instance_valid(app): return
	var hote := app.get_node_or_null(HOTE) as Control
	if hote == null or actuelle(app) != kind: return
	# Une fenêtre de remplacement a déjà été adoptée pendant l'attente : ce minuteur est périmé (sinon il refermait la page
	# juste après la réponse du conseil).
	if essai == 0: fenetre_avant = hote.get_meta("fenetre", null)
	elif hote.get_meta("fenetre", null) != fenetre_avant: return
	var suivante := _derniere_fenetre(app)
	if suivante != null and not suivante is ConfirmationDialog:
		for ancien: Variant in hote.get_meta("contenu", []):
			if is_instance_valid(ancien):
				if ancien.get_parent() != null: ancien.get_parent().remove_child(ancien)
				ancien.queue_free()
		_prendre(app, kind, hote, suivante)
		app._navigate("Recrutement", true, true)
		return
	fermer(app)
