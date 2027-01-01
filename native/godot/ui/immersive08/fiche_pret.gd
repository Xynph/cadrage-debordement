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

## Hauteur des onglets, du bas des onglets au bas de la page (player_canvas.gd, HAUTEUR - 50).
const BAS := 1246.0
const BLEU := Color("4da3ff")
const VERT := Color("3fcf7e")
const JAUNE := Color("ecca35")

## Fiche du club d'accueil gardée en mémoire (demandée par fiche_page.gd) ; vide tant qu'elle n'est pas lue.
static func _fiche_club(app: Control, l: Dictionary) -> Dictionary:
	return load("res://ui/immersive08/club_sheet_canvas.gd").cached(app, int(l.get("club", -1)))

static func _carte(page: Control, zone: Rect2, titre: String, id: String) -> Panel:
	var carte := D.panel(page, zone, "", "", "", id)
	if not titre.is_empty():
		var t := D.text(carte, 28, 46, titre, 28, Charte.IVOIRE, 800, zone.size.x - 56)
		t.add_theme_font_override("font", Charte.TITRE_FICHE)
		t.name = "CardTitle"
	return carte

## Écusson cliquable vers la fiche du club.
static func _blason(app: Control, parent: Control, club: Dictionary, zone: Rect2, id: String) -> void:
	var image: Control = G.crest(club, C.px(zone.size.x), 7.5)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	D.place(image, zone)
	if club.get("id") == null: return
	load("res://ui/immersive08/petites_pieces.gd").rendre_cliquable(image, zone.size, func(): load("res://ui/immersive08/transfert_kit.gd").ouvrir_club(app, club.id), id, G.club_name(club), "", Charte.RAYON_CARTE)

## « Rappeler » en pilule, ou la raison courte du refus ; renvoie vrai si le rappel est possible.
static func _rappel(parent: Control, app: Control, player: Dictionary, l: Dictionary, zone: Rect2) -> bool:
	if bool(l.get("rappelable", false)):
		var b := Kit.bouton_ivoire(parent, zone, "Rappeler", func(): _rappeler(app, str(player.get("id", "")), str(l.get("id", ""))), "PretsRappeler")
		# Bouton principal de l'onglet en ivoire plein : Continuer garde l'unique aplat doré.
		for etat: String in ["normal", "hover", "pressed"]:
			var fond := Charte.style_pilule(Charte.IVOIRE if etat == "normal" else Charte.PAPIER_SURVOL)
			b.add_theme_stylebox_override(etat, fond)
		for cle: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(cle, Charte.ENCRE)
		b.add_theme_font_size_override("font_size", C.font_px(26))
		return true
	var pourquoi := str(l.get("raison", ""))
	var texte := pourquoi if not pourquoi.is_empty() else "RETOUR IMPOSSIBLE"
	var large := R.largeur(texte, 22) + 26.0
	R.pastille(parent, zone.end.x - large, zone.position.y + zone.size.y / 2.0 + 8, texte, Charte.IVOIRE_2, "", "PretsSansRetour", 22)
	return false

## Jauge du temps de jeu : minutes jouées sur les minutes possibles depuis son départ.
static func _jauge(parent: Control, l: Dictionary, zone: Rect2) -> void:
	var matchs := maxi(int(l.get("joues", 0)), int(l.get("matchs", 0)))
	var possible := matchs * 80
	var minutes := int(l.get("minutes", 0))
	var part := clampf(float(minutes) / possible, 0.0, 1.0) if possible > 0 else 0.0
	var teinte: Color = R.ORANGE if Prets._peu_joue(l) else VERT
	D.text(parent, zone.position.x, zone.position.y + 22, "TEMPS DE JEU", 22, Charte.IVOIRE_2, 700, 240)
	D.text(parent, zone.end.x, zone.position.y + 24, "%d %%" % roundi(part * 100.0) if possible > 0 else "—", 32, teinte if possible > 0 else Charte.IVOIRE_3, 800, 120, HORIZONTAL_ALIGNMENT_RIGHT).name = "PretsTempsPart"
	D.rect(parent, Rect2(zone.position.x, zone.position.y + 38, zone.size.x, 16), Charte.PANNEAU_3, 8)
	if part > 0.0: D.rect(parent, Rect2(zone.position.x, zone.position.y + 38, maxf(16.0, zone.size.x * part), 16), teinte, 8)
	var detail := "%s min sur %s possibles" % [G.n(minutes), G.n(possible)] if possible > 0 else "Ils n’ont pas encore joué depuis son arrivée"
	D.text(parent, zone.position.x, zone.position.y + 84, detail, 22, Charte.IVOIRE_2, 600, zone.size.x)

## Temps promis, à la couleur de l'écran des prêts.
static func _promis(l: Dictionary) -> Array:
	var temps := str(l.get("temps", ""))
	return [str(TEMPS.get(temps, "—")), (Prets.AVIS[temps][1] if Prets.AVIS.has(temps) else Charte.IVOIRE) as Color]

## Performances : son temps de jeu chez eux, sa saison, ses concurrents au poste et les matchs qui l'attendent.
static func performances(page: Control, app: Control, player: Dictionary, top: float) -> void:
	var l := _pret(player)
	if l.is_empty(): return
	var club: Dictionary = Prets.rang_club(app.model, int(l.get("club", -1)))
	var fiche := _fiche_club(app, l)
	_chez(_carte(page, Rect2(0, top, 1400, 330), "", "PlayerPretChez"), app, player, l, club, fiche)
	_sa_saison(_carte(page, Rect2(0, top + 346, 640, BAS - top - 346), "SA SAISON", "PlayerPretSaison"), player, l)
	_concurrence(_carte(page, Rect2(656, top + 346, 744, BAS - top - 346), "À SON POSTE CHEZ EUX", "PlayerPretPoste"), app, player, fiche)
	_leurs_matchs(_carte(page, Rect2(1416, top, 832, BAS - top), "LEURS MATCHS", "PlayerPretMatchs"), app, club, fiche)

static func _chez(carte: Control, app: Control, player: Dictionary, l: Dictionary, club: Dictionary, fiche: Dictionary) -> void:
	_blason(app, carte, club, Rect2(30, 24, 148, 148), "PretsBlasonAccueil")
	D.text(carte, 206, 54, "PRÊTÉ À", 22, Charte.IVOIRE_2, 700, 300)
	var nom := D.text(carte, 206, 108, str(player.get("club", "")).to_upper(), 46, Charte.IVOIRE, 800, 790)
	nom.add_theme_font_override("font", Charte.TITRE_FICHE)
	nom.name = "PretsClubAccueil"
	var faits := PackedStringArray()
	if fiche.get("leagueName") is String and not str(fiche.leagueName).is_empty(): faits.append(str(fiche.leagueName))
	var rang: String = load("res://ui/immersive08/projection.gd").rank_ordinal(club)
	if rang != "—": faits.append(rang)
	if not str(l.get("depuis", "")).is_empty(): faits.append("là-bas depuis le " + Prets._jour(str(l.depuis)))
	D.text(carte, 206, 150, "  ·  ".join(faits), 24, Charte.IVOIRE_2, 600, 800)
	_rappel(carte, app, player, l, Rect2(1092, 46, 280, 64))
	D.line(carte, Vector2(28, 196), Vector2(1372, 196), Charte.FILET)
	R.tuile(carte, Rect2(28, 214, 196, 92), str(int(l.get("matchs", 0))), "matchs" if int(l.get("matchs", 0)) > 1 else "match", BLEU, "PretsMatchs", 44)
	R.tuile(carte, Rect2(238, 214, 250, 92), G.n(int(l.get("minutes", 0))), "minutes", R.ORANGE if Prets._peu_joue(l) else VERT, "PretsMinutes", 44)
	_jauge(carte, l, Rect2(528, 212, 844, 92))

static func _sa_saison(carte: Control, player: Dictionary, l: Dictionary) -> void:
	var notes: Array = l.get("notes", [])
	D.text(carte, 28, 92, "SES DERNIÈRES NOTES", 21, Charte.IVOIRE_2, 700, 360)
	if notes.is_empty(): R.pastille(carte, 612 - R.largeur("PAS ENCORE JOUÉ", 19) - 26, 92, "PAS ENCORE JOUÉ", Charte.IVOIRE_2, "", "PretsPasJoue", 19)
	var derniers: Array = notes.slice(maxi(0, notes.size() - 5))
	var pas := (584.0 - 4.0 * 12.0) / 5.0
	for i in 5:
		var zone := Rect2(28 + i * (pas + 12.0), 108, pas, 60)
		if i >= derniers.size():
			D.rect(carte, zone, Color(0, 0, 0, .18), Charte.RAYON_PETIT, Color(Charte.IVOIRE, .22))
			continue
		var note := float(derniers[i])
		var case := D.rect(carte, zone, Charte.couleur_note(note), Charte.RAYON_PETIT)
		case.name = "PretsNote%d" % i
		D.text(case, pas / 2.0, 43, ("%.1f" % note).replace(".", ","), 34, Charte.encre_note(note), 800, pas, HORIZONTAL_ALIGNMENT_CENTER)
	var joue := int(player.get("matches", 0)) > 0
	var tuiles: Array = [["matches", "matchs"], ["starts", "titulaire"], ["benchEntries", "remplaçant"], ["tries", "essais"]]
	if joue: tuiles.append_array([["tackles", "plaquages"], ["metres", "mètres"], ["playerOfMatch", "homme du match"], ["average", "moyenne"]])
	for i in tuiles.size():
		var valeur: Variant = player.get(tuiles[i][0])
		var nombre: bool = valeur is int or valeur is float
		var texte := "—"
		if nombre: texte = ("%.1f" % float(valeur)).replace(".", ",") if tuiles[i][0] == "average" else G.n(int(valeur))
		var teinte: Color = Charte.IVOIRE if nombre and float(valeur) > 0.0 else Charte.IVOIRE_3
		if tuiles[i][0] == "average" and nombre: teinte = Charte.couleur_note(float(valeur))
		R.tuile(carte, Rect2(28 + (i % 2) * 298.0, 190 + (i / 2) * 92.0, 286, 80), texte, tuiles[i][1], teinte, "PretsSaison%d" % i, 38)
	if joue: return
	# Avant son premier match : ce qu'ils nous ont promis.
	var promis := _promis(l)
	var bloc := D.rect(carte, Rect2(28, 380, 584, 158), Charte.PANNEAU_2, Charte.RAYON_CARTE)
	bloc.name = "PretsPromesse"
	D.text(bloc, 24, 42, "LEUR PROMESSE", 21, Charte.IVOIRE_2, 700, 400)
	D.text(bloc, 24, 104, str(promis[0]).to_upper(), 46, promis[1], 800, 536).add_theme_font_override("font", Charte.TITRE_FICHE)

## Les joueurs de son poste dans le club d'accueil, du plus utilisé au moins utilisé ; lui en clair. Niveau : celui que le
## staff connaît, « ? » sinon.
static func _concurrence(carte: Control, app: Control, player: Dictionary, fiche: Dictionary) -> void:
	var Notation: Script = load("res://ui/notation_staff.gd")
	var Savoir: Script = load("res://ui/player_knowledge_text.gd")
	var poste := str(player.get("pos", ""))
	var lui := str(player.get("id", ""))
	D.text(carte, 716, 46, poste, 22, Charte.IVOIRE_2, 700, 300, HORIZONTAL_ALIGNMENT_RIGHT)
	var gens: Array = (fiche.get("squad", []) as Array).filter(func(p: Dictionary) -> bool: return str(p.get("pos", "")) == poste)
	if gens.is_empty():
		D.text(carte, 28, 110, "Effectif en cours de lecture", 24, Charte.IVOIRE_2, 600, 680)
		return
	var rangs := {}
	for p: Dictionary in gens: rangs[str(p.get("id", ""))] = Notation.rang_tri(p, "rating", Savoir.owned(p), app.model)
	gens.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		for cle: String in ["starts", "matches"]:
			if int(a.get(cle, 0)) != int(b.get(cle, 0)): return int(a.get(cle, 0)) > int(b.get(cle, 0))
		var x: float = rangs[str(a.get("id", ""))]
		var y: float = rangs[str(b.get("id", ""))]
		return x > y if x != y else str(a.get("id", "")) < str(b.get("id", "")))
	var visibles: Array = gens.slice(0, 5)
	if not visibles.any(func(p: Dictionary) -> bool: return str(p.get("id", "")) == lui):
		for p: Dictionary in gens:
			if str(p.get("id", "")) == lui: visibles[visibles.size() - 1] = p
	D.text(carte, 560, 88, "TIT.", 20, Charte.IVOIRE_3, 700, 80, HORIZONTAL_ALIGNMENT_CENTER)
	D.text(carte, 660, 88, "NIVEAU", 20, Charte.IVOIRE_3, 700, 100, HORIZONTAL_ALIGNMENT_CENTER)
	for i in visibles.size():
		var p: Dictionary = visibles[i]
		var sien := str(p.get("id", "")) == lui
		var ligne := D.rect(carte, Rect2(20, 98 + i * 90.0, 704, 82), Charte.PANNEAU_3 if sien else Color.TRANSPARENT, Charte.RAYON_PETIT)
		ligne.name = "PretsConcurrent%d" % i
		if not sien:
			var rayure: Variant = load("res://ui/survol_ligne.gd").rayure(ligne, i)
			if rayure != null: D.place(rayure, Rect2(0, 0, 704, 82))
		load("res://ui/immersive08/office_priorites_groupe.gd")._portrait_cercle(ligne, Rect2(14, 8, 66, 66), player if sien else p, Charte.VERT_CLAIR if sien else Color.TRANSPARENT)
		D.text(ligne, 98, 40, Prets._nom_complet(str(p.get("name", ""))), 27, Charte.VERT_CLAIR if sien else Charte.IVOIRE, 700, 390)
		var detail := "%d ans" % int(p.get("age", 0))
		if int(p.get("injury", 0)) > 0: detail += " · blessé"
		D.text(ligne, 98, 68, detail, 22, Charte.IVOIRE_2, 600, 380)
		D.text(ligne, 540, 51, str(int(p.get("starts", 0))), 30, Charte.IVOIRE, 800, 80, HORIZONTAL_ALIGNMENT_CENTER)
		var lettre: Dictionary = Notation.lettre_champ(p, "rating", Savoir.owned(p), app.model)
		if int(lettre.get("bas", -1)) >= 0:
			var w: float = Notation.largeur_note(lettre, 50.0)
			Notation.pastille_note(ligne, 640 - w / 2.0, 41, lettre, 50, "PretsConcurrentNiveau%d" % i)
		else: D.text(ligne, 640, 51, "?", 30, Charte.IVOIRE_2, 800, 60, HORIZONTAL_ALIGNMENT_CENTER)

## Le prochain match en grand, les suivants et leurs derniers résultats.
static func _leurs_matchs(carte: Control, app: Control, club: Dictionary, fiche: Dictionary) -> void:
	var Fenetres: Script = load("res://ui/immersive08/fenetres_club.gd")
	var Kit_transfert: Script = load("res://ui/immersive08/transfert_kit.gd")
	var tous: Array = fiche.get("fixtures", [])
	var joues: Array = tous.filter(func(f: Dictionary) -> bool: return f.get("played", false))
	var venir: Array = tous.filter(func(f: Dictionary) -> bool: return not f.get("played", false))
	var bloc := D.rect(carte, Rect2(24, 68, 784, 268), Charte.PANNEAU_2, Charte.RAYON_CARTE)
	bloc.name = "PretsProchainMatch"
	bloc.mouse_filter = Control.MOUSE_FILTER_PASS
	if venir.is_empty():
		D.text(bloc, 392, 142, "Calendrier en cours de lecture" if fiche.is_empty() else "Saison terminée", 26, Charte.IVOIRE_2, 600, 700, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var f: Dictionary = venir[0]
	var adversaire: Dictionary = Fenetres.club_de(app, int(f.get("opponent", -1)))
	var chez: bool = f.get("home", false) or f.get("neutral", false)
	var duo: Array = [club, adversaire] if chez else [adversaire, club]
	for i in 2:
		var centre := 142.0 if i == 0 else 642.0
		_blason(app, bloc, duo[i], Rect2(centre - 62, 26, 124, 124), "PretsProchainClub%d" % i)
		D.text(bloc, centre, 186, G.club_name(duo[i]), 25, Charte.IVOIRE, 700, 264, HORIZONTAL_ALIGNMENT_CENTER)
	var jours: int = Kit_transfert.jours_avant(app, f.get("date"))
	var compte := "J-%d" % jours if jours > 1 else "DEMAIN" if jours == 1 else "AUJOURD’HUI" if jours == 0 else "VS"
	D.text(bloc, 392, 112, compte, 56 if jours != 0 else 38, Charte.IVOIRE, 800, 230, HORIZONTAL_ALIGNMENT_CENTER).add_theme_font_override("font", Charte.TITRE_FICHE)
	var quand: String = Kit_transfert.date_courte(f.get("date"))
	if f.get("kickoffLocal") is String and not str(f.kickoffLocal).is_empty(): quand += " · " + str(f.kickoffLocal)
	var lieu := str(f.get("venue", "")) if f.get("venue") is String else ""
	D.text(bloc, 392, 236, quand + ("  ·  " + lieu if not lieu.is_empty() else ""), 24, Charte.IVOIRE_2, 600, 744, HORIZONTAL_ALIGNMENT_CENTER)
	var recents: Array = joues.slice(maxi(0, joues.size() - 3))
	recents.reverse()
	var y := 352.0
	var suite: Array = venir.slice(1, 9 - (recents.size() + 1 if not recents.is_empty() else 0))
	for groupe: Array in [["ENSUITE", suite], ["DERNIERS RÉSULTATS", recents]]:
		if (groupe[1] as Array).is_empty(): continue
		D.text(carte, 28, y + 30, str(groupe[0]), 21, Charte.IVOIRE_2, 700, 400)
		y += 44.0
		for i in (groupe[1] as Array).size():
			Fenetres.rangee_match(app, carte, Rect2(20, y, 792, 58), groupe[1][i], {"nom": "PretsMatch", "rang": i, "mois": true, "competition": false})
			y += 58.0
		y += 8.0

## Contrat : d'où il vient et où il joue, qui paie son salaire, les termes du prêt et le rappel.
static func contrat(page: Control, app: Control, player: Dictionary, top: float) -> void:
	var l := _pret(player)
	if l.is_empty(): return
	var haut := BAS - top
	var club: Dictionary = Prets.rang_club(app.model, int(l.get("club", -1)))
	var carte := _carte(page, Rect2(0, top, 1400, haut), "CONTRAT ET PRÊT", "PlayerPretContrat")
	_trajet(carte, app, Rect2(28, 72, 1344, 284), app.model.club, club, "Parti le " + Prets._jour(str(l.get("depuis", ""))), "PretsTrajet")
	var salaire: Variant = player.get("salary")
	var part := int(l.get("partPreteur", 0))
	_partage(carte, Rect2(28, 376, 1344, 250), part, float(salaire) if salaire is int or salaire is float else -1.0, G.club_name(club))
	var promis := _promis(l)
	var lignes: Array = [["Salaire", G.salary(salaire) if salaire is int or salaire is float else "—", "money", Charte.IVOIRE], ["Fin de contrat avec nous", Commune.echeance(app, player), "calendar", Charte.IVOIRE], ["Temps de jeu promis", promis[0], "clock", promis[1]]]
	var large := (1344.0 - 2.0 * 16.0) / 3.0
	for i in 3: _fait(carte, Rect2(28 + i * (large + 16.0), 646, large, haut - 646 - 28), lignes[i], "PretsContratLigne%d" % i)
	_retour(_carte(page, Rect2(1416, top, 832, haut), "SON RETOUR", "PlayerPretRetour"), app, player, l)

## Deux écussons et la flèche du prêt : du club qui prête au club qui accueille.
static func _trajet(parent: Control, app: Control, zone: Rect2, de: Dictionary, vers: Dictionary, mot: String, id: String, id_de: String = "", id_mot: String = "") -> void:
	var bloc := D.rect(parent, zone, Charte.PANNEAU_2, Charte.RAYON_CARTE)
	bloc.name = id
	bloc.mouse_filter = Control.MOUSE_FILTER_PASS
	var l := zone.size.x
	for i in 2:
		var centre := l * (.2 if i == 0 else .8)
		_blason(app, bloc, [de, vers][i], Rect2(centre - 76, 26, 152, 152), id + "Club%d" % i)
		var nom := D.text(bloc, centre, 226, G.club_name([de, vers][i]), 30, Charte.IVOIRE, 800, l * .38, HORIZONTAL_ALIGNMENT_CENTER)
		if i == 0 and not id_de.is_empty(): nom.name = id_de
	var fleche := l * .28
	D.rect(bloc, Rect2(l / 2.0 - fleche / 2.0, 100, fleche - 20, 6), Charte.IVOIRE_3, 3)
	var pointe := C.icon("play", 40, Charte.IVOIRE_2)
	pointe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bloc.add_child(pointe)
	D.place(pointe, Rect2(l / 2.0 + fleche / 2.0 - 34, 83, 40, 40))
	var texte := D.text(bloc, l / 2.0, 78, mot, 27, Charte.IVOIRE, 700, fleche + 40, HORIZONTAL_ALIGNMENT_CENTER)
	if not id_mot.is_empty(): texte.name = id_mot

## Qui paie son salaire : une barre en deux couleurs, notre part puis la leur. `salaire` : salaire entier par semaine (-1 : inconnu).
static func _partage(parent: Control, zone: Rect2, part: int, salaire: float, eux: String, id: String = "PretsPartage", id_part: String = "", nous_exact: int = -1) -> void:
	var bloc := D.rect(parent, zone, Charte.PANNEAU_2, Charte.RAYON_CARTE)
	bloc.name = id
	var l := zone.size.x - 48.0
	D.text(bloc, 24, 42, "QUI PAIE SON SALAIRE", 21, Charte.IVOIRE_2, 700, 500)
	var nous := nous_exact if nous_exact >= 0 else roundi(salaire * part / 100.0)
	var cotes: Array = [["Nous", part, nous, BLEU], [eux, 100 - part, roundi(salaire) - nous, JAUNE]]
	for i in 2:
		var droite := i == 1
		var x := 24.0 + l if droite else 24.0
		var sens := HORIZONTAL_ALIGNMENT_RIGHT if droite else HORIZONTAL_ALIGNMENT_LEFT
		D.text(bloc, x, 100, "%d %%" % int(cotes[i][1]), 46, cotes[i][3], 800, 200, sens)
		# Notre joueur : même arrondi que son salaire affiché, pour que les deux parts fassent le total ; au réel sinon.
		var arrondi: bool = nous_exact < 0 and nous >= 50
		var montant: String = (G.salary(cotes[i][2]) if arrondi else "%s /sem." % G.euros(int(cotes[i][2]))) if salaire >= 0.0 else ""
		var texte := D.text(bloc, x, 206, str(cotes[i][0]) + ("  ·  " + montant if not montant.is_empty() else ""), 25, Charte.IVOIRE, 600, l * .55, sens)
		if i == 0 and not id_part.is_empty(): texte.name = id_part
	D.rect(bloc, Rect2(24, 126, l, 36), JAUNE if part < 100 else BLEU, Charte.RAYON_PETIT)
	if part > 0 and part < 100:
		D.rect(bloc, Rect2(24, 126, l * part / 100.0, 36), BLEU, Charte.RAYON_PETIT)
		D.rect(bloc, Rect2(24 + l * part / 100.0 - 3, 124, 6, 40), Charte.PANNEAU_2)

static func _fait(parent: Control, zone: Rect2, fait: Array, id: String) -> void:
	var bloc := D.rect(parent, zone, Charte.PANNEAU_2, Charte.RAYON_CARTE)
	bloc.name = id + "Fond"
	var milieu := zone.size.y / 2.0
	var image := C.icon(str(fait[2]), 40, Charte.IVOIRE_2)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bloc.add_child(image)
	D.place(image, Rect2(24, milieu - 48, 40, 40))
	D.text(bloc, 80, milieu - 18, str(fait[0]), 24, Charte.IVOIRE_2, 600, zone.size.x - 96)
	D.text(bloc, 24, milieu + 50, str(fait[1]), 40, fait[3], 800, zone.size.x - 48).name = id

## Son retour : la fin du prêt, la clause, le dernier jour pour le rappeler, le bouton ou ce qui l'empêche.
static func _retour(carte: Control, app: Control, player: Dictionary, l: Dictionary) -> void:
	D.text(carte, 28, 100, "PRÉVU", 21, Charte.IVOIRE_2, 700, 300)
	D.text(carte, 28, 158, "FIN DE SAISON", 50, Charte.IVOIRE, 800, 776).add_theme_font_override("font", Charte.TITRE_FICHE)
	var feuille: Dictionary = Prets.lue(app)
	var division := ""
	for c: Variant in feuille.get("clubs", []):
		if int(c.get("id", -1)) == int(l.get("club", -2)): division = str(c.get("division", ""))
	var limite := str(feuille.get("limites", {}).get("nationale" if division == "nationale" else "autres", "")) if not division.is_empty() else ""
	var clause := "À tout moment" if bool(l.get("rappel", false)) else ("Pendant les doublons" if bool(l.get("rappelDoublons", false)) else "Aucune")
	var lignes: Array = [["Clause de rappel", clause]]
	if clause != "Aucune" and not limite.is_empty(): lignes.append(["Dernier jour pour le rappeler", Prets._jour(limite)])
	for i in lignes.size():
		var y := 196.0 + i * 64.0
		D.line(carte, Vector2(28, y), Vector2(804, y), Charte.FILET)
		D.text(carte, 28, y + 42, str(lignes[i][0]), 25, Charte.IVOIRE_2, 600, 440)
		D.text(carte, 804, y + 42, str(lignes[i][1]), 28, Charte.IVOIRE, 800, 330, HORIZONTAL_ALIGNMENT_RIGHT)
	_rappel(carte, app, player, l, Rect2(28, 344, 776, 72))
	var bloc := D.rect(carte, Rect2(24, 456, 784, 138), Charte.PANNEAU_2, Charte.RAYON_CARTE)
	bloc.name = "PretsRetourTemps"
	_jauge(bloc, l, Rect2(24, 22, 736, 92))
	var venir: Array = (_fiche_club(app, l).get("fixtures", []) as Array).filter(func(f: Dictionary) -> bool: return not f.get("played", false))
	D.text(carte, 28, 644, "LEURS PROCHAINS MATCHS", 21, Charte.IVOIRE_2, 700, 500)
	for i in mini(3, venir.size()):
		load("res://ui/immersive08/fenetres_club.gd").rangee_match(app, carte, Rect2(20, 662 + i * 74.0, 792, 70), venir[i], {"nom": "PretsRetourMatch", "rang": i, "mois": true, "competition": false})

# ---------------------------------------------------------------- joueur reçu en prêt

## Onglet Contrat d'un joueur emprunté (prets-entrants.cjs, `squad[].pretEntrant`) : son club, le jour de son retour et le
## partage du salaire, en grand. La carte courte de la Vue d'ensemble reste dans player_canvas.gd.
static func emprunt(carte: Panel, app: Control, player: Dictionary) -> void:
	var pret: Dictionary = player.pretEntrant
	var largeur := carte.size.x / C.density
	var haut := carte.size.y / C.density
	_titre(carte, "PRÊT")
	var Kit_transfert: Script = load("res://ui/immersive08/transfert_kit.gd")
	var de: Dictionary = load("res://ui/immersive08/fenetres_club.gd").club_de(app, int(pret.get("club", -1)))
	if de.is_empty(): de = {"name": str(pret.get("nomClub", ""))}
	var fin: Variant = pret.get("fin", "")
	_trajet(carte, app, Rect2(28, 76, largeur - 56, 284), de, app.model.club, "Jusqu’au " + Kit_transfert.date_courte(fin), "PlayerLoanRoute", "PlayerLoanClub")
	# `salary` de la ligne d'effectif = notre part (au réel, comme sur l'écran de la demande).
	var paie: Variant = player.get("salary")
	var entier: Variant = pret.get("salaire")
	_partage(carte, Rect2(28, 376, largeur - 56, 250), int(pret.get("part", 100)), float(entier) if entier is int or entier is float else -1.0, G.club_name(de), "PlayerLoanSplit", "PlayerLoanShare", int(paie) if paie is int or paie is float else -1)
	var jours: int = Kit_transfert.jours_avant(app, fin)
	var semaines := ceili(jours / 7.0)
	var reste := "—" if jours < 0 else "Aujourd’hui" if jours == 0 else ("%d jour%s" % [jours, "s" if jours > 1 else ""]) if jours < 14 else "%d semaines" % semaines
	var large := (largeur - 56.0 - 16.0) / 2.0
	_fait(carte, Rect2(28, 642, large, haut - 670), ["Retour chez eux", Kit_transfert.date_courte(fin), "calendar", Charte.IVOIRE], "PlayerLoanEnd")
	_fait(carte, Rect2(44 + large, 642, large, haut - 670), ["Encore avec nous", reste, "clock", R.ORANGE if jours >= 0 and jours < 14 else VERT], "PlayerLoanLeft")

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
