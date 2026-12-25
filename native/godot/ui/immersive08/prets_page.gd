extends Control
## Effectif › Prêts (maquette B choisie par Léo, 08/12/2026) : nos joueurs à gauche, les clubs d'accueil à droite ; un
## joueur déposé sur un club part tout de suite, aux conditions écrites sur la ligne (aucune confirmation). Les joueurs
## prêtés se suivent dans la dernière colonne (un clic : leur fiche complète, d'où on les rappelle).
## Données : commande moteur en lecture seule `prets_sheet` (native/engine/prets-pros.cjs, `feuille`), redemandée quand
## la carrière change. Décisions : `pret_pro_conclure`, `pret_pro_rappeler`, `pret_pro_renvoyer`.
## Liste des prêts (22/12/2026) : « LISTE DES PRÊTS » propose le joueur choisi (`pret_pro_lister`) ; le club qui fait une
## offre passe en tête, avec « ACCEPTER » et « REFUSER » sur sa ligne (`pret_pro_accepter`, `pret_pro_refuser`).

const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const Charte = preload("res://ui/charte.gd")
const Notation = preload("res://ui/notation_staff.gd")
const PersonName = preload("res://ui/person_name.gd")

const LARGEUR := 2248.0
const Y_ZONE := 196.0
const LARGEUR_GAUCHE := 480.0
const HAUT_RANGEE_JOUEUR := 98.0
const HAUT_RANGEE_CLUB := 106.0
const Y_LISTE := 84.0
const Y_CLUBS := 118.0
const PIED := 62.0
## Colonnes du tableau des clubs : bord gauche de chacune (la dernière va jusqu'au bout).
const X_CLUB := 24.0
const X_DIVISION := 500.0
const X_RANG := 668.0
const X_LEUR := 760.0
const X_AVIS := 1112.0
const X_PAIE := 1366.0
const X_NOTRES := 1500.0

const DIVISIONS := {"elite": ["ÉLITE", Color("ecca35")], "accession": ["ACCESSION", Color("4da3ff")], "nationale": ["FÉDÉRALE", Color("a47cff")]}
const AVIS := {"titulaire": ["TITULAIRE PROBABLE", Color("3fcf7e"), 0], "rotation": ["EN ROTATION", Color("ecca35"), 1], "appoint": ["DOUBLURE", Color("ff5d57"), 2]}
const BLOCAGES := {"date": "DATE PASSÉE", "complet": "COMPLET", "quota": "QUOTA ATTEINT", "place": "PAS DE PLACE", "interet": "PAS INTÉRESSÉ", "refus": "IL REFUSE", "indisponible": "INDISPONIBLE"}
const MOTIFS := {"blesse": "BLESSÉ", "contrat": "SANS CONTRAT", "feuille": "DANS LES 23", "prete": "DÉJÀ PRÊTÉ"}

var app: Control
var state: Dictionary
var feuille: Dictionary = {}
var bas := 1240.0
var _gauche: Control
var _droite: Control

static func construire(page: Control, owner_app: Control, bas_page: float) -> void:
	var vue: Control = load("res://ui/immersive08/prets_page.gd").new()
	vue.name = "PretsPage"
	vue.app = owner_app
	vue.bas = bas_page
	vue.state = owner_app.management_ui.roster
	vue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(vue)
	D.place(vue, Rect2(0, 0, LARGEUR, bas_page))
	C.cibles_suivies(vue)
	vue._construire()

## Prêts ouverts : carrière Monde, club joué en Élite ou en deuxième division française.
static func ouverts(owner_app: Control) -> bool:
	var club: Variant = owner_app.model.get("club")
	if not club is Dictionary: return false
	for ligue: Variant in owner_app.model.get("leagues", []):
		if ligue is Dictionary and str(ligue.get("id", "")) in ["elite", "accession"]:
			for rang: Variant in ligue.get("rows", []):
				if int(rang.get("id", -1)) == int(club.get("id", -2)): return true
	return false

## Nombre de prêts en cours (pastille de l'onglet), lu sur le modèle courant.
static func en_cours(model: Dictionary) -> int:
	var vie: Variant = model.get("clubLife")
	var prets: Variant = vie.get("pretsPros") if vie is Dictionary else null
	if not prets is Dictionary: return 0
	return (prets.get("prets", []) as Array).filter(func(l: Variant) -> bool: return str(l.get("statut", "")) == "en-cours").size()

# ---------------------------------------------------------------- lecture du moteur

static func _instant(owner_app: Control) -> String:
	var vie: Variant = owner_app.model.get("clubLife")
	var prets: Variant = vie.get("pretsPros") if vie is Dictionary else null
	var groupe := ""
	for p: Variant in owner_app.model.get("squad", []): groupe += "%s:%s:%s;" % [p.get("id", ""), p.get("status", ""), p.get("injury", 0)]
	return "%s|%d|%d" % [load("res://ui/immersive08/club_sheet_canvas.gd").stamp(owner_app), hash(str(prets)), hash(groupe)]

static func lue(owner_app: Control) -> Dictionary:
	var fraiche: Variant = owner_app.model.get("pretsSheet")
	if fraiche is Dictionary: owner_app.set_meta("prets_sheet", {"instant": _instant(owner_app), "feuille": fraiche})
	var garde: Dictionary = owner_app.get_meta("prets_sheet", {})
	return garde.get("feuille", {}) if garde.get("instant", "") == _instant(owner_app) else {}

## Nos joueurs prêtés (prêt en cours) au format d'une fiche joueur (fiche_commune.gd, source « pret ») : la ligne du moteur,
## le nom du club d'accueil (`club`) et le prêt lui-même (`pret`, avec « rappelable » et la raison du refus).
static func joueurs_prets(owner_app: Control) -> Array:
	var sortie: Array = []
	for l: Variant in lue(owner_app).get("prets", []):
		if str(l.get("statut", "")) != "en-cours" or not l.get("fiche") is Dictionary: continue
		var joueur: Dictionary = (l.fiche as Dictionary).duplicate()
		joueur.club = G.club_name(rang_club(owner_app.model, int(l.get("club", -2))))
		joueur.pret = l
		sortie.append(joueur)
	return sortie

## Joueur à nous prêté en ce moment (lu sur le modèle, sans attendre la feuille des prêts).
static func est_prete(model: Dictionary, id: String) -> bool:
	var vie: Variant = model.get("clubLife")
	var prets: Variant = vie.get("pretsPros") if vie is Dictionary else null
	if not prets is Dictionary: return false
	for l: Variant in prets.get("prets", []):
		if str(l.get("joueur", "")) == id and str(l.get("statut", "")) == "en-cours": return true
	return false

## Joueur à nous rappelé de son prêt (de retour dans l'effectif, renvoyable ou non).
static func est_rappele(model: Dictionary, id: String) -> bool:
	var vie: Variant = model.get("clubLife")
	var prets: Variant = vie.get("pretsPros") if vie is Dictionary else null
	if not prets is Dictionary: return false
	for l: Variant in prets.get("prets", []):
		if str(l.get("joueur", "")) == id and str(l.get("statut", "")) == "rappele": return true
	return false

## Demande la feuille des prêts une fois par état de la carrière (la réponse reconstruit l'écran).
static func demander(owner_app: Control) -> void:
	var cle := _instant(owner_app)
	if owner_app.get_meta("prets_demande", "") == cle or owner_app.waiting: return
	owner_app.set_meta("prets_demande", cle)
	# Jamais pendant la construction de la page : la réponse la reconstruit.
	owner_app.call_deferred("_command", "prets_sheet", {})

## Décision sur un prêt (rappel, renvoi, conclusion) : les fiches des deux clubs gardées en mémoire sont à relire.
static func decider(owner_app: Control, commande: String, charge: Dictionary) -> void:
	if owner_app.waiting: return
	load("res://ui/immersive08/club_sheet_canvas.gd").invalidate(owner_app)
	owner_app._command(commande, charge)

func _demander() -> void:
	demander(app)

func _construire() -> void:
	feuille = lue(app)
	if feuille.is_empty():
		var attente := D.rect(self, Rect2(0, Y_ZONE, LARGEUR, 180), Charte.PANNEAU, Charte.RAYON_PANNEAU)
		attente.name = "PretsAttente"
		var rate: bool = app.get_meta("prets_demande", "") == _instant(app) and not app.waiting
		D.text(attente, 32, 80, "La liste des clubs n’a pas pu être préparée." if rate else "Le staff appelle les clubs…", 30, C.MUTED, 600, 1600)
		if rate: D.button(attente, Rect2(32, 106, 300, 54), "Réessayer", func(): app.remove_meta("prets_demande"); app._render(false), false, "arrow", false, app.accent, "PretsReessayer")
		else: _demander()
		return
	if not bool(feuille.get("ouvert", false)): return
	_entete()
	_gauche = _calque("PretsGauche")
	_droite = _calque("PretsDroite")
	_dessiner_joueurs()
	_dessiner_clubs()

func _calque(nom: String) -> Control:
	var calque := Control.new()
	calque.name = nom
	calque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(calque)
	D.place(calque, Rect2(0, 0, LARGEUR, bas))
	return calque

## Repères de la règle, à droite des onglets : quota, Fédérale hors quota, dates limites.
func _entete() -> void:
	var quota: Dictionary = feuille.get("quota", {})
	var limites: Dictionary = feuille.get("limites", {})
	var textes := [
		["Quota %d / %d" % [int(quota.get("pris", 0)), int(quota.get("max", 0))], Color("4fd1c5"), "PretsQuota", "Prêts sortants de la saison"],
		["Fédérale hors quota", Color("a47cff"), "PretsHorsQuota", "Un prêt vers la Fédérale ne compte pas dans le quota"],
		["Jusqu’au %s / %s" % [_jour(str(limites.get("nationale", ""))), _jour(str(limites.get("autres", "")))], Color("ecca35"), "PretsDates", "Dernier jour pour prêter : Fédérale / Élite et Accession"],
	]
	var x := LARGEUR
	for i in range(textes.size() - 1, -1, -1):
		var t: Array = textes[i]
		var l := R.largeur(str(t[0]), 21) + 28.0
		x -= l
		var puce := R.pastille(self, x, 160, str(t[0]), t[1], "", str(t[2]), 21)
		puce.mouse_filter = Control.MOUSE_FILTER_PASS
		puce.tooltip_text = str(t[3])
		x -= 14.0

static func _jour(iso: String) -> String:
	var morceaux := iso.split("-")
	if morceaux.size() != 3: return "—"
	var mois := ["janv.", "févr.", "mars", "avril", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]
	return "%d %s" % [int(morceaux[2]), mois[clampi(int(morceaux[1]) - 1, 0, 11)]]

# ---------------------------------------------------------------- à prêter

func _joueurs_listes() -> Array:
	var tous := bool(state.get("pret_tous", false))
	var liste: Array = (feuille.get("joueurs", []) as Array).filter(func(p: Dictionary) -> bool: return bool(p.get("ok", false)) or (tous and str(p.get("motif", "")) != "prete"))
	var modele: Dictionary = app.model
	var rangs := {}
	for p: Dictionary in liste: rangs[str(p.id)] = Notation.rang_tri(p, "rating", true, modele)
	var offres := {}
	for p: Dictionary in liste: offres[str(p.id)] = not _offres(str(p.id)).is_empty()
	liste.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if bool(a.ok) != bool(b.ok): return bool(a.ok)
		if offres[str(a.id)] != offres[str(b.id)]: return offres[str(a.id)]
		if rangs[str(a.id)] != rangs[str(b.id)]: return rangs[str(a.id)] > rangs[str(b.id)]
		if int(a.get("age", 0)) != int(b.get("age", 0)): return int(a.get("age", 0)) < int(b.get("age", 0))
		return str(a.get("name", "")) < str(b.get("name", "")))
	return liste

## Offres ouvertes reçues pour un joueur de la liste des prêts.
func _offres(joueur: String) -> Array:
	return (feuille.get("offres", []) as Array).filter(func(o: Dictionary) -> bool: return str(o.get("joueur", "")) == joueur)

func _offre(joueur: String, club: int) -> Dictionary:
	for o: Dictionary in _offres(joueur):
		if int(o.get("club", -1)) == club: return o
	return {}

func _choisi() -> Dictionary:
	var pretables: Array = (feuille.get("joueurs", []) as Array).filter(func(p: Dictionary) -> bool: return bool(p.get("ok", false)))
	if pretables.is_empty(): return {}
	for p: Dictionary in pretables:
		if str(p.id) == str(state.get("pret_joueur", "")): return p
	for p: Dictionary in _joueurs_listes():
		if bool(p.ok): return p
	return {}

func _vider(calque: Control) -> void:
	for enfant: Node in calque.get_children():
		calque.remove_child(enfant)
		enfant.queue_free()

func _dessiner_joueurs() -> void:
	_vider(_gauche)
	var haut := bas - Y_ZONE
	var panneau := D.rect(_gauche, Rect2(0, Y_ZONE, LARGEUR_GAUCHE, haut), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	panneau.name = "PretsListe"
	D.text(panneau, 24, 52, "À PRÊTER", 32, Charte.IVOIRE, 800, 170)
	var pretables: int = (feuille.get("joueurs", []) as Array).filter(func(p: Dictionary) -> bool: return bool(p.get("ok", false))).size()
	R.pastille(panneau, 24 + R.largeur("À PRÊTER", 32, 800) + 12, 49, str(pretables), Color("4fd1c5"), "", "PretsNombre", 19)
	var tous := bool(state.get("pret_tous", false))
	var x := _puce(panneau, LARGEUR_GAUCHE - 14, 22, "TOUS", tous, "PretsListeTous", func(): _regler("pret_tous", true, "pret_page_g"), true)
	_puce(panneau, x - 8, 22, "HORS DES 23", not tous, "PretsListeHors", func(): _regler("pret_tous", false, "pret_page_g"), true)
	var liste := _joueurs_listes()
	var par_page := maxi(1, int((haut - Y_LISTE - PIED) / HAUT_RANGEE_JOUEUR))
	var pages := maxi(1, ceili(liste.size() / float(par_page)))
	var page := clampi(int(state.get("pret_page_g", 0)), 0, pages - 1)
	var choisi := _choisi()
	var y := Y_LISTE
	for p: Dictionary in liste.slice(page * par_page, (page + 1) * par_page):
		_rangee_joueur(panneau, p, y, str(p.id) == str(choisi.get("id", "")))
		y += HAUT_RANGEE_JOUEUR
	if liste.is_empty(): D.text(panneau, 24, Y_LISTE + 50, "Aucun joueur", 24, C.MUTED, 600, 300).name = "PretsVide"
	_pages(panneau, LARGEUR_GAUCHE / 2.0, haut - 52, page, pages, "pret_page_g", "PretsListePage")

func _rangee_joueur(panneau: Control, p: Dictionary, y: float, choisi: bool) -> void:
	var ok := bool(p.get("ok", false))
	var carte := Carte.new()
	carte.page = self
	carte.joueur = p
	carte.name = "PretsJoueur_" + str(p.id).validate_node_name()
	carte.focus_mode = Control.FOCUS_ALL
	carte.mouse_default_cursor_shape = Control.CURSOR_DRAG if ok else Control.CURSOR_ARROW
	carte.accessibility_name = str(p.get("name", "")) + (" · glisser vers un club" if ok else "")
	var fond := Charte.PANNEAU_3 if choisi else Charte.PANNEAU_2
	for etat: String in ["normal", "hover", "pressed", "focus"]:
		var style := C.box(fond.lightened(.05) if etat == "hover" else fond, Charte.IVOIRE if choisi or etat == "focus" else Color.TRANSPARENT, 14, 0)
		style.set_border_width_all(maxi(1, C.px(2)) if choisi or etat == "focus" else 0)
		carte.add_theme_stylebox_override(etat, style)
	carte.pressed.connect(func(): if ok: choisir(str(p.id)))
	panneau.add_child(carte)
	var h := HAUT_RANGEE_JOUEUR - 8.0
	D.place(carte, Rect2(12, y, LARGEUR_GAUCHE - 24, h))
	if ok:
		for i in 6: D.rect(carte, Rect2(12 + (i % 2) * 9, h / 2.0 - 13 + int(i / 2) * 10, 5, 5), Color(Charte.IVOIRE_2, .7), 999)
	_visage(carte, Rect2(40, (h - 66) / 2.0, 66, 66), p, "PretsVisage_" + str(p.id).validate_node_name(), true)
	D.text(carte, 118, 38, _nom_complet(str(p.get("name", ""))), 24, Charte.IVOIRE if ok else Charte.IVOIRE_2, 700, 206).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var age := "%d ans" % int(p.get("age", 0))
	D.text(carte, 118, 68, age, 20, Charte.IVOIRE_2, 600, 70).mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not ok:
		R.pastille(carte, 118 + R.largeur(age, 20, 600) + 10, 68, str(MOTIFS.get(str(p.get("motif", "")), "—")), Color("ff8a5d"), "", "PretsMotif", 17)
	elif not _offres(str(p.id)).is_empty():
		R.pastille(carte, 118 + R.largeur(age, 20, 600) + 10, 68, "OFFRE", Color("3fcf7e"), "", "PretsOffre", 17)
	else:
		var salaire := D.text(carte, 118 + R.largeur(age, 20, 600) + 12, 68, _euros(p.get("salary")), 20, Color("4da3ff"), 700, 110)
		salaire.mouse_filter = Control.MOUSE_FILTER_PASS
		salaire.tooltip_text = "Salaire par semaine"
	var numero := _numeros(p)
	if not numero.is_empty():
		var puce := D.rect(carte, Rect2(330, h / 2.0 - 19, 58, 38), Charte.PANNEAU, 8)
		D.text(puce, 29, 27, numero, 21, Charte.IVOIRE_2, 800, 56, HORIZONTAL_ALIGNMENT_CENTER)
	Notation.pastille_note(carte, 402, h / 2.0, Notation.lettre_champ(p, "rating", true, app.model), 40, "PretsNote_" + str(p.id).validate_node_name())
	if bool(p.get("dernierContrat", false)) and ok:
		var fin := D.rect(carte, Rect2(88, 8, 20, 20), Color("ecca35"), 999)
		fin.name = "PretsFinContrat"
		fin.mouse_filter = Control.MOUSE_FILTER_PASS
		fin.tooltip_text = "Dernière année de contrat"

## Un clic sur un joueur : les clubs sont relus pour lui.
func choisir(id: String) -> void:
	state.pret_joueur = id
	state.pret_page_d = 0
	_dessiner_joueurs()
	_dessiner_clubs()

## Début d'un glisser sur un autre joueur : seul le panneau des clubs est redessiné (la carte traînée reste en place).
func choisir_en_glisser(id: String) -> void:
	if str(_choisi().get("id", "")) == id: return
	state.pret_joueur = id
	state.pret_page_d = 0
	_dessiner_clubs.call_deferred()

# ---------------------------------------------------------------- clubs d'accueil

static func rang_club(model: Dictionary, id: int) -> Dictionary:
	for ligue: Variant in model.get("leagues", []):
		for rang: Variant in ligue.get("rows", []):
			if int(rang.get("id", -1)) == id: return rang
	return {"id": id, "name": "Club %d" % id}

func _rang_club(id: int) -> Dictionary:
	return rang_club(app.model, id)

func _prets_de(club: int) -> Array:
	return (feuille.get("prets", []) as Array).filter(func(l: Dictionary) -> bool: return int(l.get("club", -1)) == club)

## Clubs de la page : ceux qui le prennent d'abord (temps de jeu promis puis classement) ; ceux qui accueillent déjà un
## des nôtres restent toujours visibles. « Tous les clubs » ajoute les autres, avec leur motif.
func _clubs_listes(joueur: Dictionary, par_page: int) -> Array:
	var reponses: Dictionary = feuille.get("reponses", {}).get(str(joueur.get("id", "")), {})
	var division := str(state.get("pret_division", ""))
	var tous := bool(state.get("pret_tous_clubs", false))
	var libres: Array = []
	var hotes: Array = []
	var offrants: Array = []
	for c: Dictionary in feuille.get("clubs", []):
		if not division.is_empty() and str(c.division) != division: continue
		var reponse: Dictionary = reponses.get(str(int(c.id)), {})
		var ligne := {"club": c, "reponse": reponse, "rang": _rang_club(int(c.id))}
		# Un club qui a des nôtres reste en première page quel que soit le joueur choisi (suivi, rappel).
		if not _offre(str(joueur.get("id", "")), int(c.id)).is_empty(): offrants.append(ligne)
		elif not _prets_de(int(c.id)).is_empty(): hotes.append(ligne)
		elif tous or (not reponse.is_empty() and str(reponse.get("blocage")) in ["<null>", "refus"]): libres.append(ligne)
	var ordre := func(a: Dictionary, b: Dictionary) -> bool:
		var ba: bool = a.reponse.get("blocage") != null
		var bb: bool = b.reponse.get("blocage") != null
		if ba != bb: return bb
		var ta := int(AVIS.get(str(a.reponse.get("temps", "")), ["", Color.WHITE, 3])[2])
		var tb := int(AVIS.get(str(b.reponse.get("temps", "")), ["", Color.WHITE, 3])[2])
		if ta != tb: return ta < tb
		if int(a.rang.get("rank", 99)) != int(b.rang.get("rank", 99)): return int(a.rang.get("rank", 99)) < int(b.rang.get("rank", 99))
		return int(a.club.id) < int(b.club.id)
	libres.sort_custom(ordre)
	hotes.sort_custom(ordre)
	var premiere := maxi(0, par_page - hotes.size() - offrants.size())
	return offrants + libres.slice(0, premiere) + hotes + libres.slice(premiere)

func _dessiner_clubs() -> void:
	if not is_instance_valid(_droite): return
	_vider(_droite)
	var x0 := LARGEUR_GAUCHE + 18.0
	var largeur := LARGEUR - x0
	var haut := bas - Y_ZONE
	var panneau := D.rect(_droite, Rect2(x0, Y_ZONE, largeur, haut), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	panneau.name = "PretsClubs"
	var joueur := _choisi()
	var numero := _numeros(joueur)
	var x := 24.0
	D.text(panneau, x, 52, "CLUBS D’ACCUEIL", 32, Charte.IVOIRE, 800, 340)
	x += R.largeur("CLUBS D’ACCUEIL", 32, 800) + 18.0
	var tous := bool(state.get("pret_tous_clubs", false))
	x = _puce(panneau, x, 22, "N° " + numero if not numero.is_empty() else "INTÉRESSÉS", not tous, "PretsClubsInteresses", func(): _regler("pret_tous_clubs", false, "pret_page_d"), false) + 8.0
	x = _puce(panneau, x, 22, "TOUS LES CLUBS", tous, "PretsClubsTous", func(): _regler("pret_tous_clubs", true, "pret_page_d"), false)
	if not joueur.is_empty():
		var propose := str(joueur.id) in (feuille.get("proposes", []) as Array)
		var id_joueur := str(joueur.id)
		_puce(panneau, x + 40.0, 22, "✓ SUR LA LISTE DES PRÊTS" if propose else "METTRE SUR LA LISTE DES PRÊTS", propose, "PretsLister", func(): _decider("pret_pro_lister", {"playerId": id_joueur, "oui": not propose}), false)
	var division := str(state.get("pret_division", ""))
	var droite := largeur - 16.0
	for entree: Array in [["nationale", "FÉDÉRALE"], ["accession", "ACCESSION"], ["elite", "ÉLITE"], ["", "TOUS"]]:
		var cle := str(entree[0])
		droite = _puce(panneau, droite, 22, str(entree[1]), division == cle, "PretsDivision_" + (cle if not cle.is_empty() else "toutes"), func(): _regler("pret_division", cle, "pret_page_d"), true) - 8.0
	for colonne: Array in [[X_CLUB + 58, "CLUB"], [X_DIVISION, "DIVISION"], [X_RANG, "RANG"], [X_LEUR, "LEUR N° " + numero if not numero.is_empty() else "LEUR JOUEUR"], [X_AVIS, "AVIS DU STAFF"], [X_PAIE, "ON PAIE"], [X_NOTRES, "NOS JOUEURS CHEZ EUX"]]:
		D.text(panneau, float(colonne[0]), 100, str(colonne[1]), 18, Charte.IVOIRE_2, 700, 250).name = "PretsColonne"
	var par_page := maxi(1, int((haut - Y_CLUBS - PIED) / HAUT_RANGEE_CLUB))
	var lignes := _clubs_listes(joueur, par_page)
	var pages := maxi(1, ceili(lignes.size() / float(par_page)))
	var page := clampi(int(state.get("pret_page_d", 0)), 0, pages - 1)
	var y := Y_CLUBS
	var i := 0
	for ligne: Dictionary in lignes.slice(page * par_page, (page + 1) * par_page):
		_rangee_club(panneau, ligne, joueur, y, largeur, i)
		y += HAUT_RANGEE_CLUB
		i += 1
	if lignes.is_empty():
		var vide := D.text(panneau, largeur / 2.0, Y_CLUBS + 90, "Aucun club cette semaine" if not joueur.is_empty() else "Aucun joueur à prêter", 28, C.MUTED, 700, 700, HORIZONTAL_ALIGNMENT_CENTER)
		vide.name = "PretsAucunClub"
	_pages(panneau, largeur / 2.0, haut - 52, page, pages, "pret_page_d", "PretsClubsPage")

func _rangee_club(panneau: Control, ligne: Dictionary, joueur: Dictionary, y: float, largeur: float, i: int) -> void:
	var c: Dictionary = ligne.club
	var rang: Dictionary = ligne.rang
	var reponse: Dictionary = ligne.reponse
	var id := int(c.id)
	# Offre reçue pour ce joueur : ses conditions remplacent la réponse du jour.
	var offre := _offre(str(joueur.get("id", "")), id)
	if not offre.is_empty(): reponse = offre
	var ouvert: bool = not reponse.is_empty() and reponse.get("blocage") == null
	var rangee := Rangee.new()
	rangee.page = self
	rangee.club = id
	rangee.name = "PretsClub_%d" % id
	rangee.mouse_filter = Control.MOUSE_FILTER_PASS
	rangee.add_theme_stylebox_override("panel", C.box(Color.TRANSPARENT, Color.TRANSPARENT, 14, 0))
	panneau.add_child(rangee)
	load("res://ui/survol_ligne.gd").rayer_ligne(rangee, i)
	var h := HAUT_RANGEE_CLUB - 8.0
	D.place(rangee, Rect2(12, y, largeur - 24, h))
	var m := h / 2.0
	var corps := Control.new()
	corps.name = "PretsClubCorps"
	corps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not ouvert: corps.modulate = Color(1, 1, 1, .55)
	rangee.add_child(corps)
	D.place(corps, Rect2(0, 0, X_NOTRES - 24, h))
	var blason: Control = G.crest(rang, C.px(52), 7.5)
	blason.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corps.add_child(blason)
	D.place(blason, Rect2(X_CLUB - 12, m - 26, 52, 52))
	var nom := G.club_name(rang)
	var lien := _lien(corps, Rect2(X_CLUB + 46, m - 38, minf(R.largeur(nom, 25) + 8, 410.0), 36), "PretsClubFiche_%d" % id, "Fiche du club · " + nom, func(): load("res://ui/immersive08/club_sheet_canvas.gd").open(app, id), rangee)
	D.text(lien, 0, 28, nom, 25, Charte.IVOIRE, 700, 406).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var recus := "Prêts reçus %d / %d" % [int(c.get("recus", 0)), int(c.maxRecus)] if c.get("maxRecus") != null else "Prêts reçus %d" % int(c.get("recus", 0))
	D.text(corps, X_CLUB + 46, m + 27, recus, 19, Charte.IVOIRE_2, 600, 300)
	var division: Array = DIVISIONS.get(str(c.division), ["—", Charte.IVOIRE_2])
	R.pastille(corps, X_DIVISION - 12, m + 7, str(division[0]), division[1], "", "PretsDivisionClub", 19)
	var place := int(rang.get("rank", 0))
	D.text(corps, X_RANG - 12, m + 11, ("1er" if place == 1 else "%de" % place) if place > 0 and bool(rang.get("standingsOpen", false)) else "—", 29, Charte.IVOIRE, 800, 80)
	var leur: Variant = c.get("titulaires", {}).get(str(joueur.get("pos", "")))
	if leur is Dictionary:
		var visage := _visage(corps, Rect2(X_LEUR - 12, m - 30, 60, 60), leur, "PretsLeurVisage", false)
		visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var famille := PersonName.surname(str(leur.get("name", ""))).to_upper()
		var blesse := int(leur.get("injury", 0))
		D.text(corps, X_LEUR + 62, m + (-4 if blesse > 0 else 9), famille, 23, Charte.IVOIRE, 800, 210)
		if blesse > 0: R.pastille(corps, X_LEUR + 62, m + 29, "%d sem." % blesse, R.ROUGE, "plus", "PretsLeurBlesse", 16)
		Notation.pastille_note(corps, X_AVIS - 62, m, Notation.lettre_champ(leur, "rating", false, app.model), 40, "PretsLeurNote_%d" % id)
	else:
		D.text(corps, X_LEUR - 12, m + 9, "—", 24, C.MUTED, 600, 60)
	if ouvert:
		var avis: Array = AVIS.get(str(reponse.get("temps", "")), ["—", Charte.IVOIRE_2, 3])
		R.pastille(corps, X_AVIS - 12, m + 7, str(avis[0]), avis[1], "", "PretsAvis_%d" % id, 19)
		var part := R.pastille(corps, X_PAIE - 12, m + 7, "%d %%" % int(reponse.get("partPreteur", 0)), Color("4da3ff"), "", "PretsPaie_%d" % id, 20)
		part.mouse_filter = Control.MOUSE_FILTER_PASS
		part.tooltip_text = "Part du salaire que nous continuons de payer"
		if bool(reponse.get("rappel", false)):
			var rappel := R.pastille(corps, X_PAIE - 12, m + 40, "RAPPEL", Color("3fcf7e"), "", "PretsClause_%d" % id, 14)
			rappel.mouse_filter = Control.MOUSE_FILTER_PASS
			rappel.tooltip_text = "Nous pourrons le faire revenir en cours de saison"
	elif not reponse.is_empty():
		R.pastille(corps, X_AVIS - 12, m + 7, str(BLOCAGES.get(str(reponse.get("blocage", "")), "—")), Charte.IVOIRE_2, "", "PretsBlocage_%d" % id, 18)
	var notres := _prets_de(id)
	var x := X_NOTRES - 12.0
	var place_libre := rangee.size.x / C.density - x
	if not offre.is_empty():
		_boutons_offre(rangee, offre, x, m - 19.0 if notres.is_empty() else 4.0)
		for k in notres.size(): _prete_visage(rangee, notres[k], Rect2(x + k * 48.0, m - 10.0, 44, 66))
	elif notres.size() == 1: _prete(rangee, notres[0], Rect2(x, m - 33, minf(place_libre - 8.0, 360.0), 66))
	else:
		# Plusieurs des nôtres : un visage cliquable chacun, tous à l'écran (nom dans la fenêtre de suivi).
		var pas := minf(74.0, (place_libre - 8.0) / maxf(1.0, notres.size()))
		for k in notres.size(): _prete_visage(rangee, notres[k], Rect2(x + k * pas, m - 33, pas - 4.0, 66))
	if notres.is_empty() and offre.is_empty(): D.text(rangee, X_NOTRES - 12, m + 8, "—", 22, C.MUTED, 600, 40).name = "PretsPersonne"
	rangee.poser_voile()

## Réponse à une offre : « ACCEPTER » aux conditions écrites sur la ligne, « REFUSER » toujours possible.
func _boutons_offre(rangee: Control, offre: Dictionary, x: float, y: float) -> void:
	var id := str(offre.get("id", ""))
	if offre.get("blocage") == null:
		x = _puce(rangee, x, y, "ACCEPTER", true, "PretsAccepter", func(): _decider("pret_pro_accepter", {"offreId": id, "partPreteur": int(offre.get("partPreteur", 0)), "rappel": bool(offre.get("rappel", false)), "rappelDoublons": bool(offre.get("rappelDoublons", false))}), false) + 8.0
	_puce(rangee, x, y, "REFUSER", false, "PretsRefuser", func(): _decider("pret_pro_refuser", {"offreId": id}), false)

## Un des nôtres chez eux : visage, nom, dernières notes ; un clic ouvre son suivi.
func _prete(rangee: Control, l: Dictionary, zone: Rect2) -> void:
	var rappele := str(l.get("statut", "")) == "rappele"
	var bouton := _lien(rangee, zone, "PretsPrete_" + str(l.id), "Fiche · " + str(l.get("nom", "")), func(): _fiche_joueur(str(l.joueur)), rangee)
	var fiche: Variant = l.get("fiche")
	if fiche is Dictionary: _visage(bouton, Rect2(4, 5, 56, 56), fiche, "PretsPreteVisage", false).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var etroit := zone.size.x < 300.0
	D.text(bouton, 68, 30 if etroit else 42, PersonName.surname(str(l.get("nom", ""))).to_upper(), 22, Charte.IVOIRE, 800, zone.size.x - 74 if etroit else 130.0).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var x := 68.0 if etroit else 68.0 + minf(R.largeur(PersonName.surname(str(l.get("nom", ""))).to_upper(), 22, 800), 130.0) + 12.0
	var base := 58.0 if etroit else 42.0
	var blessure := int(fiche.get("injury", 0)) if fiche is Dictionary else 0
	if rappele: R.pastille(bouton, x, base, "RAPPELÉ", Color("4fd1c5"), "", "PretsRappele", 15)
	elif blessure > 0: R.pastille(bouton, x, base, "%d sem." % blessure, R.ROUGE, "plus", "PretsPreteBlesse", 15)
	else:
		var notes: Array = l.get("notes", [])
		for note: Variant in notes.slice(maxi(0, notes.size() - 2)):
			x += note_match(bouton, x, base - 23, float(note)) + 6.0
		if _peu_joue(l): R.pastille(bouton, x, base, "PEU", R.ORANGE, "", "PretsPeu", 15)

## Un des nôtres parmi plusieurs : visage seul, point de couleur s'il est blessé, rappelé ou peu utilisé.
func _prete_visage(rangee: Control, l: Dictionary, zone: Rect2) -> void:
	var bouton := _lien(rangee, zone, "PretsPrete_" + str(l.id), "Fiche · " + str(l.get("nom", "")), func(): _fiche_joueur(str(l.joueur)), rangee)
	var cote := minf(56.0, zone.size.x - 4.0)
	var fiche: Variant = l.get("fiche")
	if fiche is Dictionary: _visage(bouton, Rect2((zone.size.x - cote) / 2.0, (66.0 - cote) / 2.0, cote, cote), fiche, "PretsPreteVisage", false).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var blesse := fiche is Dictionary and int(fiche.get("injury", 0)) > 0
	var couleur: Variant = Color("4fd1c5") if str(l.get("statut", "")) == "rappele" else (R.ROUGE if blesse else (R.ORANGE if _peu_joue(l) else null))
	if couleur != null: D.rect(bouton, Rect2(zone.size.x - 16.0, 2, 14, 14), couleur, 7).mouse_filter = Control.MOUSE_FILTER_IGNORE

## « Peu » de temps de jeu : moins de 30 minutes par match de son club d’accueil, après deux matchs.
static func _peu_joue(l: Dictionary) -> bool:
	return int(l.get("joues", 0)) >= 2 and int(l.get("minutes", 0)) < 30 * int(l.get("joues", 0))

static func note_match(parent: Control, x: float, y: float, note: float) -> float:
	var couleur := Color("9fd65c") if note >= 7.0 else (Color("ecca35") if note >= 6.0 else Color("ff9a3d"))
	var boite := D.rect(parent, Rect2(x, y, 46, 30), couleur, 8)
	boite.name = "PretsNoteMatch"
	D.text(boite, 23, 22, ("%.1f" % note).replace(".", ","), 19, Charte.ENCRE, 800, 44, HORIZONTAL_ALIGNMENT_CENTER)
	return 46.0

## Fiche complète du joueur (même page que les autres joueurs) ; un joueur rappelé est déjà dans l'effectif.
func _fiche_joueur(id: String) -> void:
	app.navigation_controller.open_entity({"kind": "player", "id": id})

# ---------------------------------------------------------------- décisions

func _decider(commande: String, charge: Dictionary) -> void:
	decider(app, commande, charge)

func accepte(club: int, data: Variant) -> bool:
	if not (data is Dictionary and data.get("kind") == "pret_joueur"): return false
	var reponse: Dictionary = feuille.get("reponses", {}).get(str(data.id), {}).get(str(club), {})
	return not reponse.is_empty() and reponse.get("blocage") == null

func deposer(club: int, data: Dictionary) -> void:
	if accepte(club, data): _decider("pret_pro_conclure", {"playerId": str(data.id), "club": club})

# ---------------------------------------------------------------- petits outils

func _regler(cle: String, valeur: Variant, page: String) -> void:
	state[cle] = valeur
	state[page] = 0
	_dessiner_joueurs()
	_dessiner_clubs()

## Pastille cliquable de filtre ; `a_droite` : `x` est son bord droit. Rend le bord libre suivant.
func _puce(parent: Control, x: float, y: float, texte: String, active: bool, id: String, action: Callable, a_droite: bool) -> float:
	var l := R.largeur(texte, 18) + 26.0
	var gauche := x - l if a_droite else x
	var bouton := Button.new()
	bouton.name = id
	bouton.text = texte
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.add_theme_font_override("font", C.font(700))
	bouton.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(18)))
	for etat: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		bouton.add_theme_color_override(etat, Charte.PANNEAU if active else Charte.IVOIRE_2)
	for etat: String in ["normal", "hover", "pressed", "focus"]:
		var fond := C.IVORY if active else (Charte.PANNEAU_3 if etat == "hover" else Charte.PANNEAU_2)
		bouton.add_theme_stylebox_override(etat, C.box(fond, Charte.IVOIRE if etat == "focus" else Color.TRANSPARENT, 8, 0))
	bouton.pressed.connect(action)
	parent.add_child(bouton)
	D.place(bouton, Rect2(gauche, y, l, 38))
	# En arbre, la taille minimale du thème par défaut vaut encore à cet instant (chevauchements à 1280) : on repose
	# la pastille une fois la sienne calculée.
	D.place.bind(bouton, Rect2(gauche, y, l, 38)).call_deferred()
	return gauche if a_droite else gauche + l

func _pages(parent: Control, centre: float, y: float, page: int, pages: int, cle: String, id: String) -> void:
	if pages <= 1: return
	var aller := func(vers: int) -> void:
		state[cle] = vers
		_dessiner_joueurs()
		_dessiner_clubs()
	if page > 0: _puce(parent, centre - 62, y, "‹", false, id + "Avant", aller.bind(page - 1), true)
	D.text(parent, centre, y + 27, "%d / %d" % [page + 1, pages], 20, Charte.IVOIRE_2, 700, 100, HORIZONTAL_ALIGNMENT_CENTER).name = id
	if page < pages - 1: _puce(parent, centre + 62, y, "›", false, id + "Suite", aller.bind(page + 1), false)

## Zone cliquable invisible (voile au survol) ; sur une ligne de club, elle laisse aussi passer le dépôt.
func _lien(parent: Control, zone: Rect2, id: String, aide: String, action: Callable, rangee: Variant) -> Button:
	var bouton := Button.new()
	bouton.name = id
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.accessibility_name = aide
	for etat: String in ["normal", "hover", "pressed", "focus"]:
		var voile := Color(1, 1, 1, .07) if etat in ["hover", "pressed"] else Color.TRANSPARENT
		bouton.add_theme_stylebox_override(etat, C.box(voile, Charte.IVOIRE if etat == "focus" else Color.TRANSPARENT, 10, 0))
	bouton.pressed.connect(action)
	if rangee != null:
		bouton.set_drag_forwarding(Callable(), func(_ou: Vector2, data: Variant) -> bool: return rangee._can_drop_data(Vector2.ZERO, data), func(_ou: Vector2, data: Variant) -> void: rangee._drop_data(Vector2.ZERO, data))
	parent.add_child(bouton)
	D.place(bouton, zone)
	return bouton

func _visage(parent: Control, zone: Rect2, p: Dictionary, nom: String, clic: bool) -> Control:
	var cadre := D.rect(parent, zone, Color("2b3d3a"), 14)
	cadre.name = nom
	cadre.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var image: TextureRect = G.portrait_lazy(int(p.get("portraitIndex", 0)), C.px(zone.size.x), p)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.custom_minimum_size = Vector2.ZERO
	cadre.add_child(image)
	D.place(image, Rect2(0, 0, zone.size.x, zone.size.y))
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return cadre

static func _nom_complet(nom: String) -> String:
	var famille := PersonName.surname(nom)
	var prenom := nom.trim_suffix(famille).strip_edges()
	return (prenom + " " if not prenom.is_empty() else "") + famille.to_upper()

## Numéro(s) au poste : « 10 », « 4-5 ».
static func _numeros(p: Dictionary) -> String:
	var numeros: Array = []
	var liste: Variant = p.get("primaryPositions")
	if liste is Array:
		for n: Variant in liste: numeros.append(int(n))
	if numeros.is_empty() and (p.get("primaryPosition") is int or p.get("primaryPosition") is float): numeros.append(int(p.primaryPosition))
	numeros.sort()
	return "-".join(numeros.slice(0, 2).map(func(n: int) -> String: return str(n)))

static func _euros(montant: Variant) -> String:
	if not (montant is int or montant is float): return "—"
	var chiffres := str(int(roundf(float(montant))))
	var texte := ""
	while chiffres.length() > 3:
		texte = " " + chiffres.right(3) + texte
		chiffres = chiffres.left(chiffres.length() - 3)
	return chiffres + texte + " €"

# ---------------------------------------------------------------- glisser-déposer

class Carte extends Button:
	var page: Control
	var joueur: Dictionary

	func _get_drag_data(_ou: Vector2) -> Variant:
		if not bool(joueur.get("ok", false)): return null
		var data := {"kind": "pret_joueur", "id": str(joueur.id)}
		set_drag_preview(page.apercu(joueur))
		page.choisir_en_glisser(str(joueur.id))
		return data

	func _input(event: InputEvent) -> void:
		if event.is_action_pressed("ui_cancel") and get_viewport().gui_is_dragging():
			get_viewport().gui_cancel_drag()
			get_viewport().set_input_as_handled()

## Carte ivoire qui suit la souris.
func apercu(p: Dictionary) -> Control:
	var porte := Control.new()
	porte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var carte := D.rect(porte, Rect2(-40, 14, 420, 96), C.IVORY, 14)
	carte.name = "PretsApercu"
	carte.rotation = -.03
	_visage(carte, Rect2(14, 14, 68, 68), p, "PretsApercuVisage", false)
	D.text(carte, 96, 44, str(p.get("name", "")).to_upper(), 25, Charte.PANNEAU, 800, 250)
	D.text(carte, 96, 72, "N° %s · %d ans" % [_numeros(p), int(p.get("age", 0))], 19, Charte.PANNEAU, 600, 250)
	Notation.pastille_note(carte, 356, 48, Notation.lettre_champ(p, "rating", true, app.model), 40)
	return porte

class Rangee extends Panel:
	var page: Control
	var club := -1
	var survol := false
	## Calque du dessus : pointillés et « Lâcher ici » par-dessus le contenu de la ligne.
	var voile: Control

	func poser_voile() -> void:
		voile = Control.new()
		voile.name = "PretsDepot"
		voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(voile)
		voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		voile.draw.connect(_dessiner_depot)

	func _survoler(oui: bool) -> void:
		survol = oui
		set_meta("depot", oui)
		if voile != null: voile.queue_redraw()

	func _notification(quoi: int) -> void:
		if quoi == NOTIFICATION_DRAG_BEGIN or quoi == NOTIFICATION_DRAG_END: _survoler(false)

	func _input(event: InputEvent) -> void:
		if survol and event is InputEventMouseMotion and not Rect2(Vector2.ZERO, size).has_point((make_input_local(event) as InputEventMouseMotion).position):
			_survoler(false)

	func _can_drop_data(_ou: Vector2, data: Variant) -> bool:
		var ok: bool = page.accepte(club, data)
		if ok != survol: _survoler(ok)
		return ok

	func _drop_data(_ou: Vector2, data: Variant) -> void:
		_survoler(false)
		page.deposer(club, data)

	## Pointillés verts : légers sur les clubs qui le prendraient, francs avec « Lâcher ici » sur la ligne survolée.
	func _dessiner_depot() -> void:
		var viewport := get_viewport()
		if viewport == null or not viewport.gui_is_dragging() or not page.accepte(club, viewport.gui_get_drag_data()): return
		var vert := Color("4fe08c")
		var teinte := Color(vert, .85 if survol else .3)
		var e := maxf(1.0, (3.0 if survol else 1.5) * C.density)
		if survol: voile.draw_rect(Rect2(Vector2.ZERO, size), Color(vert, .14))
		var pas := 14.0 * C.density
		var cadre := func(zone: Rect2, couleur: Color) -> void:
			var coins := [zone.position, Vector2(zone.end.x, zone.position.y), zone.end, Vector2(zone.position.x, zone.end.y)]
			for k in 4: voile.draw_dashed_line(coins[k], coins[(k + 1) % 4], couleur, e, pas)
		cadre.call(Rect2(Vector2.ZERO, size).grow(-e / 2.0), teinte)
		if not survol: return
		var police: Font = Charte.TITRE_FICHE
		var corps := maxi(C.plancher, C.px(30))
		var texte := "+ Lâcher ici"
		var l := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x
		var zone := Rect2(size.x - l - 60.0 * C.density, size.y * .14, l + 44.0 * C.density, size.y * .72)
		voile.draw_rect(zone, Color(Charte.FOND, .96))
		cadre.call(zone, vert)
		voile.draw_string(police, Vector2(zone.position.x + 22.0 * C.density, zone.get_center().y + corps * .36), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps, vert)
