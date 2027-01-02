extends Node
# Raccourcis clavier de la carrière (façon Football Manager). Un seul gestionnaire, installé par le décor
# immersif ; il ne touche ni au moteur ni aux commandes : il actionne les boutons que le manager voit.
#   Espace : Continuer (bouton visible et actif), et rien d'autre dans toute la coque      1 à 9 : menus de gauche, dans l'ordre affiché
#   Échap : referme la fiche ouverte (sinon le menu de la carrière, déjà géré)      Ctrl+F : accès rapide (Ctrl+K)
# Jamais actif : champ de saisie ayant le focus, fenêtre ou dialogue ouvert, réunion ou match en cours, intro.
# Les autres raccourcis (Ctrl+S, Ctrl+J, Ctrl+K, F1, Alt+←/→) restent dans navigation_controller.gd.
const RegleCourrier = preload("res://ui/regle_courrier.gd")
const NOM := "RaccourcisClavier"
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
const Reception = preload("res://ui/immersive08/reception_canvas.gd")
const Navigation = preload("res://ui/navigation_controller.gd")
## Table unique des raccourcis : [touche, libellé court, précision en quelques mots (jamais une phrase), dans le pied de page]. Pied de page, paramètres et aide F1 la lisent.
const TABLE := [
	["Espace", "Continuer", "Suite du calendrier", true],
	["1 à 9", "Menus", "Écran du menu de gauche", true],
	["Échap", "Fermer", "Ferme la fiche ou la fenêtre", true],
	["Ctrl K", "Rechercher", "Joueur, club ou écran", true],
	["F1", "Aide", "Conseils de Gabi", true],
	["Ctrl S", "Sauvegarder", "Sauvegarde de la carrière", false],
	["Alt ← / →", "Historique", "Écran précédent ou suivant", false],
	["Ctrl Tab", "Onglets", "Onglet voisin", false],
]
var app: Control
# Vrai après Tab ou une flèche : Espace appartient alors au bouton ciblé, pas à « Continuer ».
var _focus_clavier := false
# Vrai après un clic de souris, jusqu'à la prochaine touche de déplacement : le bouton ciblé l'est parce qu'on vient d'y cliquer.
var _apres_clic := false

## Pied de page : « Espace Continuer   ·   1 à 9 Menus … ».
static func pied_de_page() -> String:
	return "   ·   ".join(TABLE.filter(func(l: Array): return l[3]).map(func(l: Array): return "%s %s" % [l[0], l[1]]))

## Lignes de l'aide (F1) et de l'onglet « Raccourcis clavier » des paramètres (ui/preferences_dialog.gd) : « Espace : explication ».
static func lignes_aide() -> PackedStringArray:
	return PackedStringArray(TABLE.map(func(l: Array): return "%s : %s" % [l[0], l[2]]))

static func installer(owner_app: Control) -> void:
	var gestionnaire: Node = owner_app.get_node_or_null(NOM)
	if gestionnaire == null:
		gestionnaire = load("res://ui/raccourcis_clavier.gd").new()
		gestionnaire.name = NOM
		gestionnaire.app = owner_app
		owner_app.add_child(gestionnaire)

## Passe avant les contrôles quand Espace tombe sur « Continuer » lui-même, resté ciblé après un clic, ou sur un bouton
## ciblé à la souris alors que du courrier attend. Sinon le contrôle reçoit Espace d'abord ; le gestionnaire ne voit la
## touche que par `_unhandled_key_input`.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_focus_clavier = false
		_apres_clic = true
		# Boutons latéraux de la souris : précédent / suivant dans l'historique (comme Alt+← / →).
		if event.button_index in [MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2] and _historique(event.button_index == MOUSE_BUTTON_XBUTTON2):
			get_viewport().set_input_as_handled()
			return
	var touche := _touche(event)
	if touche == null: return
	# Enveloppe de l'ancien coach à l'écran : Entrée et Espace l'ouvrent (ou terminent l'ouverture), jamais « Continuer » par erreur.
	if touche.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		for lettre: Node in get_tree().get_nodes_in_group(&"enveloppe_lettre"):
			if not lettre.is_queued_for_deletion() and actif() and lettre.touche(touche, _focus_clavier):
				get_viewport().set_input_as_handled()
				return
	# Fiche joueur : Maj+← / Maj+→ passent au joueur précédent / suivant de la liste d'origine (avant le focus des flèches).
	if touche.shift_pressed and not touche.ctrl_pressed and not touche.alt_pressed and not touche.meta_pressed and touche.keycode in [KEY_LEFT, KEY_RIGHT]:
		if _joueur_voisin(touche.keycode == KEY_RIGHT):
			get_viewport().set_input_as_handled()
			return
	# Ctrl+Tab / Ctrl+Maj+Tab (Ctrl+PgDn / PgUp aussi) : onglet voisin, avant le focus du moteur.
	if touche.ctrl_pressed and not touche.alt_pressed and not touche.meta_pressed and touche.keycode in [KEY_TAB, KEY_BACKTAB, KEY_PAGEUP, KEY_PAGEDOWN]:
		var vers_avant: bool = touche.keycode == KEY_PAGEDOWN or (touche.keycode == KEY_TAB and not touche.shift_pressed)
		if _onglet_voisin(vers_avant):
			get_viewport().set_input_as_handled()
			return
	if touche.keycode in [KEY_TAB, KEY_BACKTAB, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
		_focus_clavier = true
		_apres_clic = false
	# Petite fenêtre, bulle de Gabi ou panneau de conversation ouvert : Espace n'active pas le bouton resté ciblé derrière
	# (« Continuer » après un clic) ; un bouton de la fenêtre elle-même le garde, un champ de saisie aussi (il l'écrit).
	if _est_continuer(touche) and is_instance_valid(app) and (PetiteFenetre.ouverte(get_tree()) != null or PetiteFenetre.muet(get_tree())):
		var cible := app.get_viewport().gui_get_focus_owner()
		if cible != null and not (cible is LineEdit or cible is TextEdit) and not PetiteFenetre.dans_calque(get_tree(), cible): get_viewport().set_input_as_handled()
		return
	if _focus_clavier or not _est_continuer(touche) or not is_instance_valid(app): return
	var focus := app.get_viewport().gui_get_focus_owner()
	if focus != null and focus == app.get("primary_button"):
		if _continuer(): get_viewport().set_input_as_handled()
	# Courrier à lire ou à trancher (ui/regle_courrier.gd) : Espace y va aussi quand un clic a laissé le focus sur une
	# ligne de la boîte ou un autre bouton. Au clavier (Tab, flèches), le contrôle ciblé garde Espace.
	# Même chose sans courrier, après un clic de souris : onglet, « Je dirige » ou ligne gardent le focus, et Espace les recliquait au lieu de
	# faire ce que le bouton doré annonce (saison jouée du 27/12/2026). Une place de la feuille garde Espace : prendre, puis poser.
	elif focus is BaseButton and (_courrier_attend() or (_apres_clic and not str(focus.name).begins_with("LineupSlot"))) and actif():
		var bouton: Button = app.primary_button
		if is_instance_valid(bouton) and not bouton.disabled and bouton.is_visible_in_tree():
			get_viewport().set_input_as_handled()
			bouton.pressed.emit()

func _courrier_attend() -> bool:
	return RegleCourrier.compte(app) > 0 or (not app.model.is_empty() and not RegleCourrier.decisions(app.model).is_empty())

func _unhandled_key_input(event: InputEvent) -> void:
	var touche := _touche(event)
	if touche == null: return
	var utilise := false
	if _est_continuer(touche): utilise = _continuer()
	elif touche.keycode == KEY_ESCAPE: utilise = _retour()
	elif touche.keycode == KEY_F and touche.ctrl_pressed and not touche.alt_pressed: utilise = _recherche()
	elif not touche.ctrl_pressed and not touche.alt_pressed and not touche.meta_pressed:
		var rang := _rang_menu(touche)
		if rang >= 0: utilise = _menu(rang)
	if utilise: get_viewport().set_input_as_handled()

func _touche(event: InputEvent) -> InputEventKey:
	var touche := event as InputEventKey
	return touche if touche != null and touche.pressed and not touche.echo else null

func _est_continuer(event: InputEventKey) -> bool:
	return event.keycode in [KEY_SPACE] and not event.ctrl_pressed and not event.alt_pressed and not event.meta_pressed and not event.shift_pressed

## 0 à 8 pour les touches 1 à 9. `physical_keycode` couvre la rangée de chiffres d'un clavier AZERTY sans Maj.
func _rang_menu(event: InputEventKey) -> int:
	for code: int in [event.keycode, event.physical_keycode]:
		if code >= KEY_1 and code <= KEY_9: return code - KEY_1
		if code >= KEY_KP_1 and code <= KEY_KP_9: return code - KEY_KP_1
	return -1

## Aucun raccourci ne doit agir en dehors du bureau de la carrière.
func actif() -> bool:
	if not is_instance_valid(app) or app.closing or not app.has_method("_has_career") or not app._has_career(): return false
	if app.has_method("intro_active") and app.intro_active(): return false
	if app.route in ["Accueil", "Création", "Packs"] or not is_instance_valid(app.root_content): return false
	var directeur: Variant = app.get("contextual_director")
	if is_instance_valid(directeur) and (directeur.active_meeting() or directeur.match_immersed()): return false
	if is_instance_valid(app.get("continue_progress")) and app.continue_progress.running: return false
	if is_instance_valid(app.get("command_wait_overlay")) and app.command_wait_overlay.blocks_input(): return false
	var focus := app.get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit or focus is SpinBox: return false
	return not _fenetre_ouverte(app)

## Fenêtre ouverte : une vraie `Window` (boîte de dialogue) OU une petite fenêtre du jeu, qui est un calque et non une
## `Window` (inscrite dans `PetiteFenetre`) : sous l'une comme l'autre, 1 à 9 et Espace n'agissent pas sur le bureau.
## De même sous un écran plein tenant lieu de fenêtre (groupe « ecran_fenetre », écran Reprendre).
## De même sous la bulle ou l'aide de Gabi et le panneau de conversation (calques `PetiteFenetre.rendre_muet`).
func _fenetre_ouverte(noeud: Node) -> bool:
	if noeud == app and (PetiteFenetre.ouverte(get_tree()) != null or PetiteFenetre.muet(get_tree())): return true
	for enfant in noeud.get_children():
		if enfant is Window and enfant.visible and not enfant.is_queued_for_deletion() and not Navigation.est_infobulle(enfant): return true
		if Navigation.ecran_fenetre(enfant): return true
		if _fenetre_ouverte(enfant): return true
	return false

## Coque commune (relecture UX du 19/11/2026) : Espace = Continuer partout, un seul sens. Le courrier non lu se lit
## par le bouton « Courrier suivant non lu » de la Réception ; Continuer s'arrête de lui-même sur ce qui compte.
func _continuer() -> bool:
	if not actif(): return false
	var bouton: Button = app.primary_button
	if not is_instance_valid(bouton) or bouton.disabled or not bouton.is_visible_in_tree(): return false
	# Un contrôle qui utilise Espace (bouton, liste, arbre) le garde pour lui.
	var focus := app.get_viewport().gui_get_focus_owner()
	if focus is ItemList or focus is Tree: return false
	if focus is BaseButton and focus != bouton: return false
	bouton.pressed.emit()
	return true

func _menu(rang: int) -> bool:
	if not actif(): return false
	var entrees: Array = app.root_content.find_children("Nav_*", "Button", true, false)
	if rang >= entrees.size(): return false
	var bouton: Button = entrees[rang]
	if bouton.disabled or not bouton.is_visible_in_tree(): return false
	if is_instance_valid(app.get("continue_progress")): app.continue_progress.fermer_arrivee()
	bouton.pressed.emit()
	return true

## Échap referme d'abord la fiche ouverte. Sans fiche, on laisse le menu de la carrière (main.gd), qui ne quitte jamais seul.
func _retour() -> bool:
	# Une petite fenêtre ouverte se ferme avant tout retour de sous-page.
	if PetiteFenetre.fermer_derniere(get_tree()): return true
	if not actif(): return false
	# Sous-page « Charge individuelle » de la fiche : Échap revient à la fiche (avant le retour à la liste).
	var charge: Button = app.root_content.find_child("FicheChargeRetour", true, false) as Button
	if is_instance_valid(charge) and charge.is_visible_in_tree():
		charge.pressed.emit()
		return true
	
	# Négociation donnant-donnant : Échap revient à l'écran d'origine.
	var nego: Button = app.root_content.find_child("NegoDonnantRetour", true, false) as Button
	if is_instance_valid(nego) and nego.is_visible_in_tree():
		nego.pressed.emit()
		return true
	# Avant-match : Échap referme la sous-page ouverte (délégation, feuille incomplète) ; sans elle, c'est le menu de la carrière.
	var ecran: Variant = app.get("match_screen")
	if app.route == "Match" and is_instance_valid(ecran) and ecran.get("opening") != null and is_instance_valid(ecran.opening) and not str(ecran.opening.page_ouverte()).is_empty():
		ecran.opening.fermer_page()
		return true
	var retour: Button = app.root_content.find_child("PlayerBackToSquad", true, false) as Button
	# Fiche joueur ouverte (effectif, piste du marché ou Espoir) : Échap revient à la liste d'origine.
	if is_instance_valid(retour) and retour.is_visible_in_tree():
		retour.pressed.emit()
		return true
	# Fiche ou contrat du staff ouverts depuis l'organigramme : Échap y revient (et n'ouvre pas le menu de la carrière).
	if load("res://ui/immersive08/organigramme.gd").retour(app): return true
	# Fiche d'un membre du staff : même touche, retour à l'annuaire.
	var annuaire := app.root_content.find_child("StaffProfileDirectory", true, false) as Button
	if is_instance_valid(annuaire) and annuaire.is_visible_in_tree():
		annuaire.pressed.emit()
		return true
	# Sous-page de la Composition (tireurs et lanceur, espoir, renforts) : Échap revient à la composition.
	var composition: Button = app.root_content.find_child("CompositionRetour", true, false) as Button
	if is_instance_valid(composition) and composition.is_visible_in_tree():
		composition.pressed.emit()
		return true
	# Recrutement › Prêts : Échap ferme le choix du poste, puis quitte la réponse « OUI » pour la liste.
	if is_instance_valid(app.root_content.find_child("PretsPostes", true, false)):
		var choix: Button = app.root_content.find_child("PretsPosteChoix", true, false) as Button
		if is_instance_valid(choix) and choix.is_visible_in_tree():
			choix.pressed.emit()
			return true
	var liste_prets: Button = app.root_content.find_child("PretsRetourListe", true, false) as Button
	if is_instance_valid(liste_prets) and liste_prets.is_visible_in_tree():
		liste_prets.pressed.emit()
		return true
	# Sous-page du Recrutement (relève, entre clubs, offres, missions, négociation, rapport) : Échap revient au recrutement.
	var recrutement: Button = app.root_content.find_child("RecrutementRetour", true, false) as Button
	if is_instance_valid(recrutement) and recrutement.is_visible_in_tree():
		recrutement.pressed.emit()
		return true
	# Sous-page du Staff (contrat, mentorat, engagements) : Échap revient au staff.
	var club_retour: Button = app.root_content.find_child("ClubRetour", true, false) as Button
	if is_instance_valid(club_retour) and club_retour.is_visible_in_tree():
		club_retour.pressed.emit()
		return true
	# Fiche d'un mentor ouverte depuis le Mentorat : Échap y revient.
	var mentorat: Button = app.root_content.find_child("StaffProfileMentorat", true, false) as Button
	if is_instance_valid(mentorat) and mentorat.is_visible_in_tree():
		mentorat.pressed.emit()
		return true
	# Sous-page de Classements (rencontre, archives des saisons) : Échap revient au classement.
	var classement_retour: Button = app.root_content.find_child("CompetitionPageBack", true, false) as Button
	if is_instance_valid(classement_retour) and classement_retour.is_visible_in_tree():
		classement_retour.pressed.emit()
		return true
	var navigation: Node = app.get("navigation_controller")
	if app.route in ["Comparateur", "Préparation Europe"]:
		var origine := app.root_content.find_child("ComparateurRetour" if app.route == "Comparateur" else "EuropeRetour", true, false) as Button
		if is_instance_valid(origine): origine.pressed.emit(); return true
	# Semaine de doublon : Échap revient au courrier.
	if app.route == "Doublon":
		if is_instance_valid(navigation) and navigation._destination(-1) >= 0: navigation._travel(-1)
		else: app._navigate("Réception")
		return true
	if app.route == "Fiche club" and is_instance_valid(navigation):
		if navigation._destination(-1) >= 0: navigation._travel(-1)
		else: app._navigate("Classements")
		return true
	return false

## Onglet voisin de l'écran en cours : les pilules `Entete.onglet` (méta « onglet_actif ») d'un même parent ; la barre des
## sections de la coque ne sert qu'à défaut d'onglets de page. Fait le tour (après le dernier, le premier).
func _onglet_voisin(suivant: bool) -> bool:
	if not actif(): return false
	var groupes := {}
	for noeud: Node in app.root_content.find_children("*", "Button", true, false):
		var bouton := noeud as Button
		if bouton == null or not bouton.has_meta(&"onglet_actif") or not bouton.is_visible_in_tree(): continue
		var parent := bouton.get_parent()
		if not groupes.has(parent): groupes[parent] = []
		groupes[parent].append(bouton)
	var choisi: Array = []
	for parent: Node in groupes:
		var liste: Array = groupes[parent]
		if liste.size() < 2 or not liste.any(func(b: Button): return b.get_meta(&"onglet_actif")): continue
		var page: bool = not str(liste[0].name).begins_with("Section_")
		if choisi.is_empty() or (page and str(choisi[0].name).begins_with("Section_")): choisi = liste
	if choisi.is_empty(): return false
	var courant := choisi.find_custom(func(b: Button): return b.get_meta(&"onglet_actif"))
	for pas in range(1, choisi.size()):
		var cible: Button = choisi[posmod(courant + (pas if suivant else -pas), choisi.size())]
		if cible.disabled: continue
		cible.pressed.emit()
		return true
	return false

## Précédent / suivant de l'historique de navigation (boutons latéraux de la souris) ; faux s'il n'y a pas d'étape.
func _historique(suivant: bool) -> bool:
	var navigation: Node = app.get("navigation_controller") if is_instance_valid(app) else null
	if not actif() or not is_instance_valid(navigation): return false
	var sens := 1 if suivant else -1
	if navigation._destination(sens) < 0: return false
	navigation._travel(sens)
	return true

## Joueur précédent / suivant d'une fiche joueur ouverte (boutons « ‹ » et « › » de sa barre).
func _joueur_voisin(suivant: bool) -> bool:
	if not actif(): return false
	var bouton := app.root_content.find_child("FicheSuivant" if suivant else "FichePrecedent", true, false) as Button
	if bouton == null or bouton.disabled or not bouton.is_visible_in_tree(): return false
	bouton.pressed.emit()
	return true

## Ctrl+F comme Ctrl+K : focus dans le champ « Rechercher » de la barre haute (aucune fenêtre) ;
## hors coque seulement, l'accès rapide.
func _recherche() -> bool:
	var navigation: Node = app.get("navigation_controller") if is_instance_valid(app) else null
	if not actif() or not is_instance_valid(navigation): return false
	if not navigation.focus_search(): navigation.open_palette()
	return true
