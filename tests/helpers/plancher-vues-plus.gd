extends RefCounted
## Vues en plus du contrôle « plancher tous écrans » (tests/godot-plancher-tous-ecrans.gd) : fenêtres, sous-pages et fiches
## ouvertes DEPUIS un écran, que le menu et ses onglets n'atteignent pas. Même format que VUES (« nom|étape;étape »), avec les
## étapes du contrôle (`r:`, `b:`, `e:`, `j:`, `c:`…) et les genres d'ici, exécutés par `etape` :
##   o:<nom>[,<argument>]  ouvreur nommé (table OUVREURS, ou cas particulier de `_ouvrir`) ;
##   p:<préfixe>           appuie sur le premier bouton visible et actif dont le nom de nœud commence par <préfixe> ;
##   t:<texte>             appuie sur le premier bouton visible et actif dont le texte contient <texte> ;
##   lien:<genre>          ouvre l'entité (staff, club, player, market…) du premier lien visible de ce genre ;
##   courrier:<n>          ouvre en Réception le premier courrier de la n-ième famille (service) de la boîte.
## « Premier » = premier dans l'ordre de l'arbre : la même carrière donne les mêmes nœuds d'un lancement à l'autre.
## Aucune vue n'avance le temps ni ne signe quoi que ce soit ; `fermer` remet un état propre entre deux vues.
## ATTENDUS : nœud qui doit être visible une fois la vue ouverte (`ouverte`), pour ne pas contrôler l'écran du dessous à la place.
const VUES_PLUS := [
	# Coque
	"plus-recherche|r:Bureau;o:palette",
	"plus-recherche-resultats|r:Bureau;o:palette,tou",
	"plus-menu-pause|r:Bureau;o:pause",
	"plus-preferences|r:Bureau;o:preferences",
	"plus-carnet|r:Bureau;o:carnet",
	"plus-carrieres|r:Bureau;o:carrieres",
	"plus-copies|r:Bureau;o:copies",
	# Réception : un courrier ouvert par famille
	"plus-courrier-0|r:Réception;courrier:0",
	"plus-courrier-1|r:Réception;courrier:1",
	"plus-courrier-2|r:Réception;courrier:2",
	"plus-courrier-3|r:Réception;courrier:3",
	# Effectif et joueurs
	"plus-comparateur|r:Effectif;o:comparateur",
	"plus-prolongation|r:Effectif;o:prolongation",
	"plus-discussion-joueur|r:Vestiaire;o:discussion",
	# Entraînement
	"plus-entrainement|o:entrainement",
	"plus-entrainement-mois|o:mois",
	# Préparation : sous-pages
	"plus-prepa-reprise|o:prepa,reprise",
	"plus-prepa-reperes|o:prepa,reperes",
	"plus-prepa-conseils|o:prepa,conseils",
	"plus-prepa-xv|o:prepa,xv",
	# Composition : sous-pages
	"plus-compo-roles|o:compo,roles",
	"plus-compo-rotation|o:compo,rotation",
	# Recrutement
	"plus-marche-entre-clubs|o:recrutement,interclub",
	"plus-dernier-jour|o:recrutement,dernier_jour",
	"plus-recherche-nouvelle|r:Recrutement;b:MarketTabRecherches;o:recherche",
	"plus-recherche-ciblee|r:Recrutement;o:ciblee",
	# Staff
	"plus-staff-mentorat|o:staff,mentorat",
	"plus-staff-engagements|o:staff,engagements",
	# Formation
	"plus-formation-suivi|o:formation,suivi",
	"plus-formation-revue|o:formation,revue",
	# Fenêtres ouvertes d'un clic sur un écran
	"plus-effectif-equilibre|r:Effectif;b:RosterTab0;b:EffectifTuileAptes",
	"plus-effectif-colonnes|r:Effectif;b:RosterTab0;b:RosterColumnsOpen",
	"plus-comparateur-axe|r:Effectif;o:comparateur;p:RadarAxe",
	"plus-fiche-piste|r:Recrutement;o:piste",
	"plus-vestiaire-tensions|r:Vestiaire;b:LockerTab_week;b:LockerTensionsOuvrir",
	"plus-calendrier-legende|r:Calendrier;b:CalendarView_liste;b:CalendarHelp",
	"plus-calendrier-rencontre|r:Calendrier;b:CalendarView_liste;p:CalendarFixture_",
	"plus-entrainement-priorite|o:entrainement;b:TrainingPriority",
	"plus-entrainement-groupes|o:entrainement;b:TrainingOpenGroups",
	"plus-organigramme-cercle|r:Club;b:ClubTab_organigramme;p:OrgaCercle_",
	"plus-revue-article|r:Classements;b:CompetitionRevue;b:RevueUne",
	"plus-revue-journaliste|r:Classements;b:CompetitionRevue;p:RevueJournaliste_",
	"plus-selection-fiche|r:Sélections;b:InternationalTab_callups;lien:nation",
	"plus-affaires-en-cours|o:recrutement,affaires",
	"plus-plan-essai|r:Effectif;b:RosterTab4;b:PlanTesterOuvrir",
]

## Vues à la demande : jouées seulement si CD_PLANCHER_VUES les nomme (captures), jamais dans la suite. Elles remplissent la carrière
## jetable du contrôle : filtres actifs (volet laissé ouvert par la vue recrutement-base-filtres, à nommer aussi), puis quatre
## recherches lancées.
const VUES_DEMANDE := [
	"recrutement-plein-filtres|r:Recrutement;b:MarketTabBase;b:BaseFiltrePoste_0;b:BaseFiltrePoste_1;b:BaseFiltreFin_2027;b:BaseFiltre_apte",
	"recrutement-plein-puces|r:Recrutement;b:MarketTabBase;b:BaseVoir",
	"recrutement-plein-recherches|r:Recrutement;b:MarketTabRecherches;o:recherche;b:NouvellePoste_11;b:NouvelleEnvoyer;o:recherche;b:NouvellePoste_3;b:NouvelleEnvoyer;o:recherche;b:NouvellePoste_10;b:NouvelleEnvoyer;o:recherche;b:NouvellePoste_6;b:NouvelleEnvoyer",
	"recrutement-vide-offres|r:Recrutement;b:MarketTabBase;b:BaseOffres",
	"recrutement-vide-rapports|r:Recrutement;b:MarketTabRecherches;b:RechercheRapports",
	"recrutement-vide-attente|r:Recrutement;b:MarketTabRecherches;b:BesoinLancer_0",
]

## Vues écrites d'après les boutons relevés à l'écran mais PAS encore vues ouvertes (un seul essai a pu tourner) : à passer
## dans VUES_PLUS une par une après un lancement (CD_PLANCHER_VUES=nom) ; une vue qui ne s'ouvre pas échoue sur « vue atteinte ».
const VUES_A_VERIFIER := [
	"plus-fiche-staff|r:Staff;b:StaffVue_tous;lien:staff",
	"plus-fiche-apprendre-poste|r:Effectif;j:0;b:FullPlayerTab0;b:PlayerLearnPosition",
	"plus-entrainement-seance|o:mois;p:TrainingSlot_",
	"plus-staff-service|r:Staff;b:StaffVue_services;p:StaffServiceOuvrir_",
	"plus-staff-contrat|r:Staff;b:StaffVue_tous;o:staffcontrat",
	"plus-club-bilans-conseil|r:Club;b:ClubTab_overview;b:ClubTrustAll",
	"plus-fiche-staff-onglet-1|r:Staff;b:StaffVue_tous;lien:staff;b:StaffProfileTab1",
	"plus-fiche-staff-onglet-2|r:Staff;b:StaffVue_tous;lien:staff;b:StaffProfileTab2",
	"plus-contrats-tranche|r:Effectif;b:RosterTab2;p:ContractTranche_",
	"plus-fiche-charge|r:Effectif;j:0;b:FullPlayerTab0;b:PlayerLoad",
	"plus-entrainement-groupe-joueurs|o:entrainement;b:TrainingOpenGroups;p:TrainingPlanPart_",
	"plus-histoire-records|r:Club;b:ClubTab_history;b:ClubHistorySub_records",
	"plus-histoire-legendes|r:Club;b:ClubTab_history;b:ClubHistorySub_legendes",
	"plus-histoire-devenus|r:Club;b:ClubTab_history;b:ClubHistorySub_devenus",
	"plus-histoire-succes|r:Club;b:ClubTab_history;b:ClubHistorySub_succes",
	"plus-carriere-compteur|r:Carrière;b:CareerTab_summary;p:CareerMetricLien",
	"plus-centre-espoir|r:Centre;p:CentreEspoir",
]

## nom de vue → nom du nœud (ou préfixe suivi de « * ») visible quand la vue est bien ouverte.
const ATTENDUS := {
	"plus-plan-essai": "PlanEssai",
	"plus-menu-pause": "ImmersivePauseMenu",
	"plus-carrieres": "CareerSlots",
	"plus-comparateur": "ComparateurNom0",
	"plus-discussion-joueur": "DiscussionFenetre",
	"plus-compo-roles": "CompositionRetour",
	"plus-compo-rotation": "CompositionRetour",
	"plus-marche-entre-clubs": "RecrutementRetour",
	"plus-dernier-jour": "RecrutementRetour",
	"plus-staff-mentorat": "ClubRetour",
	"plus-staff-engagements": "ClubRetour",
	"plus-formation-suivi": "FormationRetour",
	"plus-formation-revue": "FormationRetour",
	"plus-effectif-colonnes": "ColonnesTuile_*",
	"plus-comparateur-axe": "RadarAxeFenetre",
	"plus-fiche-apprendre-poste": "ApprendrePosteFenetre",
	"plus-vestiaire-tensions": "FenetreTensions",
	"plus-calendrier-legende": "CalendarHelpWindow",
	"plus-entrainement-priorite": "TrainingPriorityWindow",
	"plus-staff-service": "StaffFenetreService",
	"plus-staff-contrat": "ClubRetour",
	"plus-organigramme-cercle": "OrgaFenetre",
	"plus-revue-article": "RevueArticle",
	"plus-revue-journaliste": "RevueJournaliste",
	"plus-affaires-en-cours": "RecrutementRetour",
	"plus-fiche-staff": "StaffProfileDirectory",
	"plus-fiche-staff-onglet-1": "StaffProfileDirectory",
	"plus-fiche-staff-onglet-2": "StaffProfileDirectory",
	"plus-contrats-tranche": "ContractWindow",
	"plus-entrainement-seance": "TrainingSlotWindow",
}

## Ouvreurs simples : nom → [script, fonction statique] appelée avec (app).
const OUVREURS := {
	"carnet": ["res://ui/immersive08/office.gd", "open_notebook"],
	"entrainement": ["res://ui/immersive08/shell.gd", "open_training"],
	"mois": ["res://ui/immersive08/training_mois.gd", "ouvrir"],
	"recherche": ["res://ui/immersive08/recrutement_recherches_page.gd", "ouvrir_fenetre"],
	"ciblee": ["res://ui/immersive08/recherche_ciblee.gd", "demander"],
}

static func etape(app: Control, test: SceneTree, genre: String, valeur: String) -> bool:
	match genre:
		"o": return _ouvrir(app, valeur.get_slice(",", 0), valeur.get_slice(",", 1) if "," in valeur else "")
		"p", "t":
			var b := _bouton(app, valeur, genre == "p")
			if b == null: return false
			b.pressed.emit()
			return true
		"lien":
			for n: Node in app.find_children("*", "BaseButton", true, false):
				var b := n as BaseButton
				if b.is_visible_in_tree() and str(b.get_meta("entity_kind", "")) == valeur and not str(b.get_meta("entity_id", "")).is_empty():
					return bool(app.navigation_controller.open_entity({"kind": valeur, "id": str(b.get_meta("entity_id"))}))
			return false
		"courrier":
			var Reception: Script = load("res://ui/immersive08/reception_canvas.gd")
			var familles: Array[String] = []
			for message: Dictionary in Reception._messages(app):
				var famille := str(Reception._service(message))
				if famille in familles: continue
				familles.append(famille)
				if familles.size() - 1 == int(valeur):
					Reception.open_message(app, str(message.id))
					return true
			return false
	return false

static func _bouton(app: Control, valeur: String, par_nom: bool) -> BaseButton:
	for n: Node in app.find_children("*", "BaseButton", true, false):
		var b := n as BaseButton
		if not b.is_visible_in_tree() or b.disabled: continue
		if par_nom and str(b.name).begins_with(valeur): return b
		if not par_nom and valeur in str(b.get("text")): return b
	return null

static func _ouvrir(app: Control, nom: String, argument: String) -> bool:
	var effectif: Array = app.model.get("squad", [])
	if OUVREURS.has(nom):
		load(OUVREURS[nom][0]).call(OUVREURS[nom][1], app)
		return true
	match nom:
		"palette":
			var navigation: Node = app.navigation_controller
			navigation.open_palette()
			if not is_instance_valid(navigation._dialog) or not navigation._dialog.visible: return false
			if not argument.is_empty():
				navigation._search.text = argument
				navigation._refresh_results(argument)
			return true
		"pause": app.pause_menu()
		"preferences": return app.preferences_window() != null
		"carrieres": app.open_career_slots()
		"copies": app.open_profile_safety()
		"comparateur":
			if effectif.size() < 2: return false
			app.management_ui.compare.clear()
			app.management_ui.compare.append(str(effectif[0].id))
			load("res://ui/immersive08/comparateur_canvas.gd").ouvrir(app, str(effectif[1].id))
		"prolongation":
			if effectif.is_empty(): return false
			app.SquadViews.contract(app, effectif[0], false)
		# Deuxième saison (tests/d29-saison2.gd) : premier contrat qui finit, premier blessé.
		"fincontrat":
			var fin: int = 2026 + int(app.model.get("meta", {}).get("season", 1))
			for j: Dictionary in effectif:
				if int(str(j.get("contractEnd", "0")).left(4)) <= fin:
					app.SquadViews.contract(app, j, false)
					return true
			return false
		"blesse":
			for j: Dictionary in effectif:
				if float(j.get("injury", 0)) > 0: return bool(app.navigation_controller.open_entity({"kind": "player", "id": str(j.id)}))
			return false
		"discussion":
			var suivis: Array = app.model.get("clubLife", {}).get("relationships", {}).get("players", [])
			if suivis.is_empty(): return false
			load("res://ui/discussion_joueur.gd").ouvrir(app, str(suivis[0].id))
		"piste":
			for j: Variant in app.model.get("market", []):
				if j is Dictionary and bool(j.get("available", false)): return bool(app.navigation_controller.open_market_player(str(j.id)))
			return false
		"staffcontrat":
			for n: Node in app.find_children("*", "BaseButton", true, false):
				if (n as BaseButton).is_visible_in_tree() and str(n.get_meta("entity_kind", "")) == "staff":
					load("res://ui/immersive08/club_pages.gd").ouvrir(app, "contrat", {"staff_id": str(n.get_meta("entity_id")), "renew": true})
					return true
			return false
		"prepa": load("res://ui/immersive08/preparation_canvas.gd").ouvrir_sous_page(app, argument)
		"compo":
			var SousPages: Script = load("res://ui/immersive08/tactics_sous_pages.gd")
			SousPages.ouvrir(app, argument)
			return SousPages.actuelle(app) == argument
		"recrutement": load("res://ui/immersive08/recruitment_pages.gd").ouvrir(app, argument)
		"staff": load("res://ui/immersive08/club_pages.gd").ouvrir(app, argument)
		"formation": load("res://ui/immersive08/formation_pages.gd").ouvrir(app, argument)
		_: return false
	return true

## Vrai si le nœud attendu de la vue est visible (vues sans attendu : vrai).
static func ouverte(app: Control, vue: String) -> bool:
	if not ATTENDUS.has(vue): return true
	var motif := str(ATTENDUS[vue])
	for n: Node in app.find_children(motif, "", true, false):
		if n is Window and (n as Window).visible: return true
		if n is CanvasItem and (n as CanvasItem).is_visible_in_tree(): return true
	return false

## Referme tout ce qu'une vue a pu ouvrir (fenêtres, voiles, panneaux, sous-pages) et revient au Bureau.
static func fermer(app: Control, test: SceneTree) -> void:
	# Fiche d'un membre du staff : retour à l'annuaire (sinon l'écran Staff rouvre la fiche à la vue suivante).
	var annuaire := app.find_child("StaffProfileDirectory", true, false) as BaseButton
	if annuaire != null and annuaire.is_visible_in_tree(): annuaire.pressed.emit()
	if app.management_ui.get("staff") is Dictionary: app.management_ui.staff.erase("navigation_id")
	var PetiteFenetre: Script = load("res://ui/petite_fenetre.gd")
	for tour in 6:
		if not PetiteFenetre.fermer_derniere(test): break
	app._clear_dialogs()
	var navigation: Node = app.navigation_controller
	if is_instance_valid(navigation) and is_instance_valid(navigation.get("_dialog")) and navigation._dialog.visible: navigation._dialog.hide()
	for n: Node in app.find_children("*", "Window", true, false):
		var w := n as Window
		if w.visible and w is AcceptDialog and not (is_instance_valid(navigation) and w == navigation.get("_dialog")):
			w.hide()
			w.queue_free()
	load("res://ui/conversation_panneau.gd").fermer(app)
	var carrieres := app.get_node_or_null("CareerSlots")
	if carrieres != null:
		app.remove_child(carrieres)
		carrieres.queue_free()
	var ui: Dictionary = app.management_ui
	for cle: String in ["discussion", "nego_donnant", "recherche_ciblee", "charge_joueur"]: ui.erase(cle)
	if ui.get("compare") is Array: ui.compare.clear()
	if ui.get("market") is Dictionary: ui.market.recherche_fenetre = false
	if ui.get("immersive_training") is Dictionary:
		for cle: String in ["jour_ouvert", "seance_cible", "cal_jour"]: ui.immersive_training.erase(cle)
	app._navigate("Bureau")
