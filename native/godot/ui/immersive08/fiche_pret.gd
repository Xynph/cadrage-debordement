extends RefCounted
## Fiche d'un de nos joueurs prêtés (source « pret », fiche_commune.gd) : carte « Prêt » de la Vue d'ensemble (club d'accueil,
## matchs et minutes là-bas, dernières notes, « Rappeler » en un clic ou la raison courte), onglets Performances et Contrat,
## et « Le renvoyer là-bas » sur la fiche d'effectif d'un joueur rappelé. Données : la ligne `pret` posée par prets_page.gd
## (`joueurs_prets`) et la ligne du club d'accueil (fiche_page.gd, `pret_complet`) ; rien n'est écrit ici.
## Non affichés (données absentes hors de notre effectif) : Développement et progression mensuelle, Blessures (historique
## médical), Le joueur dans le groupe, historique des matchs ligne par ligne.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const PastilleAction = preload("res://ui/immersive08/pastille_action.gd")
const Prets = preload("res://ui/immersive08/prets_page.gd")
const Commune = preload("res://ui/immersive08/fiche_commune.gd")

const TEMPS := {"titulaire": "Titulaire", "rotation": "En rotation", "appoint": "Doublure"}

static func _pret(player: Dictionary) -> Dictionary:
	return player.get("pret", {}) if player.get("pret") is Dictionary else {}

static func _titre(card: Panel, titre: String) -> void:
	var largeur := card.size.x / C.density
	var texte := D.text(card, 24, 40, titre, 26, Charte.IVOIRE, 800, largeur - 48)
	texte.add_theme_font_override("font", Charte.TITRE_FICHE)
	texte.name = "CardTitle"
	D.line(card, Vector2(24, 56), Vector2(largeur - 24, 56), Color(Charte.FILET, .9))

static func _notes(parent: Control, l: Dictionary, x: float, y: float, maximum: int) -> void:
	var notes: Array = l.get("notes", [])
	if notes.is_empty():
		R.pastille(parent, x, y + 24, "PAS ENCORE JOUÉ", Charte.IVOIRE_2, "", "PretsPasJoue", 18)
		return
	for note: Variant in notes.slice(maxi(0, notes.size() - maximum)): x += Prets.note_match(parent, x, y, float(note)) + 8.0

# ---------------------------------------------------------------- Vue d'ensemble

static func carte(card: Panel, app: Control, player: Dictionary) -> void:
	var l := _pret(player)
	if l.is_empty(): return
	_titre(card, "PRÊT")
	var largeur := card.size.x / C.density
	var blason: Control = G.crest(Prets.rang_club(app.model, int(l.get("club", -1))), C.px(44), 7.5)
	card.add_child(blason)
	D.place(blason, Rect2(24, 72, 44, 44))
	D.text(card, 82, 104, str(player.get("club", "")), 26, Charte.IVOIRE_2, 700, largeur - 106).name = "PretsClubAccueil"
	var tuile := (largeur - 48.0 - 24.0) / 3.0
	R.tuile(card, Rect2(24, 132, tuile, 84), str(int(l.get("matchs", 0))), "matchs", Color("4da3ff"), "PretsFenetreMatchs")
	R.tuile(card, Rect2(36 + tuile, 132, tuile, 84), str(int(l.get("minutes", 0))), "minutes", R.ORANGE if Prets._peu_joue(l) else Color("3fcf7e"), "PretsFenetreMinutes")
	R.tuile(card, Rect2(48 + tuile * 2.0, 132, tuile, 84), "%d %%" % int(l.get("partPreteur", 0)), "on paie", Color("ecca35"), "PretsFenetrePaie")
	_notes(card, l, 24, 236, 5)
	if bool(l.get("rappelable", false)):
		# Pilule à contour (charte §7.1) : Continuer porte l'unique aplat doré de l'écran.
		Kit.bouton_ivoire(card, Rect2(24, 292, 360, 52), "Rappeler", func(): _rappeler(app, str(player.get("id", "")), str(l.get("id", ""))), "PretsRappeler")
	else:
		var pourquoi := str(l.get("raison", ""))
		R.pastille(card, 24, 330, pourquoi if not pourquoi.is_empty() else "RETOUR IMPOSSIBLE", Charte.IVOIRE_2, "", "PretsSansRetour", 20)

## Rappel en un clic (le moteur a déjà vérifié date, place et clause) : le joueur revient dans l'effectif, sa fiche d'effectif
## s'ouvre à la réponse.
static func _rappeler(app: Control, id: String, pret: String) -> void:
	if app.waiting: return
	app.management_ui.erase("fiche_joueur")
	app.selected_player = id
	app.set_meta("immersive08_full_player", true)
	Prets.decider(app, "pret_pro_rappeler", {"pretId": pret})

# ---------------------------------------------------------------- onglets

## Performances : ce qu'il fait chez eux depuis le départ (matchs, minutes, notes), puis sa saison.
static func performances(page: Control, app: Control, player: Dictionary, top: float) -> void:
	var l := _pret(player)
	if l.is_empty(): return
	var chez := D.panel(page, Rect2(0, top, 1670, 200), "CHEZ " + str(player.get("club", "")).to_upper(), "trophy", "", "PlayerPretChez")
	var tuile := (1630.0 - 12.0) / 2.0
	R.tuile(chez, Rect2(24, 76, tuile, 76), str(int(l.get("matchs", 0))), "matchs", Color("4da3ff"), "PretsMatchs", 36)
	R.tuile(chez, Rect2(32 + tuile, 76, tuile, 76), str(int(l.get("minutes", 0))), "minutes", R.ORANGE if Prets._peu_joue(l) else Color("3fcf7e"), "PretsMinutes", 36)
	_notes(chez, l, 24, 162, 30)
	var tuiles: Array = []
	if player.get("average") != null: tuiles.append([("%.1f" % float(player.average)).replace(".", ","), "moyenne", Color("9fd65c")])
	for cle: Array in [["matches", "matchs"], ["starts", "titulaire"], ["benchEntries", "remplaçant"], ["tries", "essais"], ["tackles", "plaquages"], ["metres", "mètres"], ["playerOfMatch", "homme du match"]]:
		var valeur: Variant = player.get(cle[0])
		if (valeur is int or valeur is float) and (int(valeur) > 0 or cle[0] in ["matches", "starts"]): tuiles.append([G.n(int(valeur)), cle[1], Charte.IVOIRE])
	var saison := D.panel(page, Rect2(0, top + 216, 1670, 250), "SA SAISON", "calendar", "", "PlayerPretSaison")
	var largeur := (1630.0 - 36.0) / 4.0
	for i in tuiles.size():
		R.tuile(saison, Rect2(20 + (i % 4) * (largeur + 12.0), 76 + (i / 4) * 92.0, largeur, 80), str(tuiles[i][0]), str(tuiles[i][1]), tuiles[i][2], "PretsSaison%d" % i, 34)

## Contrat : salaire, échéance, et les termes du prêt (part payée, temps promis, clause de rappel, départ).
static func contrat(page: Control, app: Control, player: Dictionary, top: float) -> void:
	var l := _pret(player)
	if l.is_empty(): return
	var carte := D.panel(page, Rect2(0, top, 1100, 420), "CONTRAT ET PRÊT", "mail", "", "PlayerPretContrat")
	var lignes: Array = []
	if player.get("salary") is int or player.get("salary") is float: lignes.append(["Salaire", G.salary(player.salary)])
	lignes.append(["Fin de contrat", Commune.echeance(app, player)])
	lignes.append(["Part du salaire que nous payons", "%d %%" % int(l.get("partPreteur", 0))])
	lignes.append(["Temps de jeu promis", str(TEMPS.get(str(l.get("temps", "")), ""))])
	lignes.append(["Clause de rappel", "À tout moment" if bool(l.get("rappel", false)) else ("Pendant les doublons" if bool(l.get("rappelDoublons", false)) else "Aucune")])
	lignes.append(["Parti le", Prets._jour(str(l.get("depuis", "")))])
	for i in lignes.size():
		var y := 104.0 + i * 52.0
		D.text(carte, 24, y, str(lignes[i][0]), 22, Charte.IVOIRE_2, 600, 560)
		D.text(carte, 520, y, str(lignes[i][1]), 24, Charte.IVOIRE, 700, 556, HORIZONTAL_ALIGNMENT_RIGHT).name = "PretsContratLigne%d" % i

# ---------------------------------------------------------------- renvoi

## « Le renvoyer là-bas » sur la fiche d'effectif d'un joueur rappelé (prêt rappelé et renvoyable) ; renvoie la réserve de
## droite de la barre, à jour. La feuille des prêts est redemandée si elle n'est pas lue.
static func renvoi(page: Control, app: Control, id: String, reserve: float) -> float:
	if not Prets.est_rappele(app.model, id): return reserve
	var feuille: Dictionary = Prets.lue(app)
	if feuille.is_empty():
		Prets.demander(app)
		return reserve
	for l: Variant in feuille.get("prets", []):
		if str(l.get("joueur", "")) != id or str(l.get("statut", "")) != "rappele" or not bool(l.get("renvoyable", false)): continue
		var mot := "Le renvoyer là-bas"
		var droite := 2248.0 - (reserve if reserve > 0.0 else 24.0)
		var pastille := PastilleAction.creer(page, droite, 5, mot, "", "FicheRenvoyer", Charte.IVOIRE, Callable(), false, true, true)
		var pret := str(l.get("id", ""))
		pastille.pressed.connect(func():
			if app.waiting: return
			# Le joueur repart : sa fiche de prêté reprend la place de la fiche d'effectif.
			app.management_ui.fiche_joueur = {"id": id, "source": "pret"}
			# « Retour aux prêts » mène aux prêts, même si la fiche d'effectif a été ouverte depuis une autre vue.
			if app.management_ui.get("roster") is Dictionary: app.management_ui.roster.immersive_tab = load("res://ui/immersive08/squad_socle.gd").ONGLET_PRETS
			app.set_meta("immersive08_full_player", false)
			Prets.decider(app, "pret_pro_renvoyer", {"pretId": pret}))
		return reserve + PastilleAction.largeur(mot, false) + 28.0 + (0.0 if reserve > 0.0 else 24.0)
	return reserve
