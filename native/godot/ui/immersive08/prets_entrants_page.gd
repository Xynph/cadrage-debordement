extends RefCounted
## Recrutement › Prêts : emprunter un joueur (proposition A du 16/12/2026). Les candidats du poste en une liste classée autour
## de notre blessé (au-dessus = mieux, à côté = pareil, dessous = moins bien), un bouton par ligne ; poste, part du salaire et
## durée dans la barre du bas ; OUI / NON en grand avec la raison. Note : celle que le staff connaît, sinon l'estimation de
## notre recruteur, marquée « estimée ».
## Données : lecture moteur `prets_entrants_sheet` (native/engine/prets-entrants.cjs, `feuille`), décision :
## `pret_entrant_demander`. Onglet visible seulement quand le club peut emprunter (Élite, deuxième division).

const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const G = preload("res://ui/game_skin.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Pieces = preload("res://ui/immersive08/joker_medical_page.gd")
const Prets = preload("res://ui/immersive08/prets_page.gd")

const Socle = preload("res://ui/immersive08/squad_socle.gd")

const ONGLET := 5
const LARGEUR := 2248.0
const Y_PIED := 1188.0
const H_LIGNE := 64.0
## Parts du salaire proposées (mêmes valeurs que le moteur, `REGLES.parts`).
const REGLES_PARTS := [25, 50, 75, 100]
const COMMANDE := "prets_entrants_sheet"

static func disponible(app: Control) -> bool:
	return Prets.ouverts(app)

static func preparer(app: Control) -> void:
	var etat: Dictionary = app.management_ui.market
	etat.immersive_tab = ONGLET
	etat.navigation_id = ""
	etat.source = ""
	etat.followed = false
	etat.focus = "MarketTabPrets"
	app.management_ui.erase("recrutement_page")
	app.management_ui.erase("fiche_joueur")

## Joueurs empruntés en ce moment (pastille de l'onglet).
static func en_cours(model: Dictionary) -> int:
	return (model.get("squad", []) as Array).filter(func(p: Variant) -> bool: return p is Dictionary and p.get("pretEntrant") is Dictionary).size()

# ---------------------------------------------------------------- lecture du moteur

static func _instant(app: Control, poste: String) -> String:
	var groupe := ""
	for p: Variant in app.model.get("squad", []): groupe += "%s:%s;" % [p.get("id", ""), p.get("injury", 0)]
	return "%s|%d|%s" % [load("res://ui/immersive08/club_sheet_canvas.gd").stamp(app), hash(groupe), poste]

## La feuille gardée : {feuille, frais}. Pendant une nouvelle lecture, la précédente reste affichée (frais = false).
static func _lue(app: Control) -> Dictionary:
	var recue: Variant = app.model.get("pretsEntrantsSheet")
	if recue is Dictionary: app.set_meta("prets_entrants", {"instant": _instant(app, str(recue.get("poste", ""))), "feuille": recue})
	var garde: Dictionary = app.get_meta("prets_entrants", {})
	if garde.is_empty(): return {}
	var voulu := str(app.management_ui.market.get("pret_poste", ""))
	if voulu.is_empty(): voulu = str(garde.feuille.get("poste", ""))
	return {"feuille": garde.feuille, "frais": garde.instant == _instant(app, voulu)}

## Une demande de lecture par état de la carrière et par poste (la réponse reconstruit l'écran).
static func _demander_feuille(app: Control) -> void:
	var poste := str(app.management_ui.market.get("pret_poste", ""))
	var cle := _instant(app, poste)
	if app.get_meta("prets_entrants_demande", "") == cle or app.waiting: return
	app.set_meta("prets_entrants_demande", cle)
	# Jamais pendant la construction de la page : la réponse la reconstruit.
	app.call_deferred("_command", COMMANDE, {} if poste.is_empty() else {"poste": poste})

## La réponse du club prêteur arrive dans `meta.pretEntrant` du modèle qui suit la demande : on la garde pour l'écran.
static func _recevoir(app: Control) -> void:
	var etat: Dictionary = app.management_ui.market
	var demande: Dictionary = etat.get("pret_demande", {})
	if demande.is_empty() or app.waiting or is_same(app.model, demande.get("modele")): return
	etat.pret_demande = {}
	var meta: Variant = app.model.get("meta", {}).get("pretEntrant")
	if not meta is Dictionary or str(meta.get("playerId", "")) != str(demande.playerId): return
	var reponse: Dictionary = demande.duplicate()
	reponse.erase("modele")
	reponse.merge(meta, true)
	reponse.jour = str(app.model.get("meta", {}).get("calendarToday", ""))
	etat.pret_reponse = reponse
	# Au clavier : après un OUI, le retour à la liste (après un NON, voir `_focus_apres_non`).
	if bool(meta.get("accepte", false)): etat.focus = "PretsRetourListe"
	# « Ils comptent sur lui » vaut pour toute la saison, quelle que soit la part demandée.
	if str(meta.get("code", "")) == "compte":
		var fixes: Dictionary = etat.get("pret_fixes", {})
		fixes[_cle_saison(app, str(meta.playerId))] = str(meta.get("raison", ""))
		etat.pret_fixes = fixes

static func _cle_saison(app: Control, id: String) -> String:
	return "%s|%s" % [app.model.get("meta", {}).get("season", ""), id]

## La raison d'un NON qui vaut encore pour la demande affichée ; "" sinon.
static func _non(app: Control, id: String, part: int, duree: String) -> String:
	var etat: Dictionary = app.management_ui.market
	var fixe := str(etat.get("pret_fixes", {}).get(_cle_saison(app, id), ""))
	if not fixe.is_empty(): return fixe
	var r: Dictionary = etat.get("pret_reponse", {})
	if r.is_empty() or bool(r.get("accepte", false)) or str(r.get("playerId", "")) != id: return ""
	if int(r.part) != part or str(r.duree) != duree or str(r.jour) != str(app.model.get("meta", {}).get("calendarToday", "")): return ""
	return str(r.get("raison", ""))

static func _regler(app: Control, cle: String, valeur: Variant, focus: String) -> void:
	app.management_ui.market[cle] = valeur
	app.management_ui.market.focus = focus
	app._render(false)

static func _envoyer(app: Control, ligne: Dictionary, part: int, duree: Variant) -> void:
	if app.waiting: return
	app.management_ui.market.pret_demande = {"playerId": str(ligne.playerId), "part": part, "duree": str(duree), "modele": app.model, "ligne": ligne}
	app.management_ui.market.pret_joueur = str(ligne.playerId)
	app.management_ui.market.focus = "PretsDemander_" + Pieces._cle(str(ligne.playerId))
	# Le poste affiché reste, même si le poste proposé d'office change après la réponse.
	app.management_ui.market.pret_poste = str(ligne.pos)
	load("res://ui/immersive08/club_sheet_canvas.gd").invalidate(app)
	app._command("pret_entrant_demander", {"playerId": str(ligne.playerId), "part": part, "duree": duree})

# ---------------------------------------------------------------- petites pièces

static func _texte(parent: Node, x: float, base: float, valeur: String, taille: int, couleur: Color = Charte.IVOIRE, poids: int = 700, largeur: float = 0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, id: String = "") -> Label:
	var t := Pieces._texte(parent, x, base, valeur, taille, couleur, poids, largeur, align, id)
	t.tooltip_text = ""
	return t

## Texte coupé à sa largeur.
static func _coupe(parent: Node, x: float, base: float, valeur: String, taille: int, largeur: float, couleur: Color = Charte.IVOIRE, id: String = "") -> Label:
	var t := _texte(parent, x, base, valeur, taille, couleur, 700, largeur, HORIZONTAL_ALIGNMENT_LEFT, id)
	t.clip_text = true
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t.size.x = largeur * C.density
	return t

static func _fond(parent: Node, zone: Rect2, couleur: Color, rayon: int = 10, bord: Color = Color.TRANSPARENT, id: String = "") -> Panel:
	return Pieces._fond(parent, zone, couleur, rayon, bord, id)

static func _euros(montant: Variant) -> String:
	return Pieces._milliers(montant) + " €"

static func _jour(date: String) -> String:
	return Pieces._jour(date)

## Écusson du club ; ses initiales seulement quand elles font au moins 11 px (le nom est écrit à côté).
static func _ecusson(app: Control, parent: Control, zone: Rect2, id: int, nom: String) -> void:
	var blason: Control = G.crest(load("res://ui/immersive08/transfert_kit.gd").club_vue(app, id, nom), C.px(zone.size.x), 11.0)
	blason.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(blason)
	D.place(blason, zone)

static func _duree_cle(duree: Variant) -> String:
	return str(duree) if str(duree) == "saison" else str(int(duree))

## « Ailier · n° 11 / 14 » : le poste en toutes lettres et ses numéros.
static func _poste_long(p: Dictionary) -> String:
	var numeros := Socle.primary_numbers(p)
	if numeros.is_empty(): return str(p.get("pos", ""))
	return "%s · n° %s" % [str(p.get("pos", "")), " / ".join(numeros.map(func(n: int) -> String: return str(n)))]

# ---------------------------------------------------------------- notes et classement

## La note d'un joueur sur cet écran : {note: {bas, haut}, estimee}. Celle que le staff connaît (nos joueurs, joueurs déjà
## observés : la même qu'au marché et sur la fiche) ; sinon l'estimation de notre recruteur (`noteEstimee`, moteur), marquée.
static func _note(app: Control, p: Dictionary, notre: bool) -> Dictionary:
	var note := Notation.lettre_niveau(app.model, p, notre)
	if int(note.bas) >= 0 or not p.has("noteEstimee"): return {"note": note, "estimee": false}
	var i := Notation.indice(float(p.noteEstimee), Notation.reference_effectif(app.model))
	return {"note": {"bas": i, "haut": i}, "estimee": true}

## MIEUX / PAREIL / MOINS BIEN que le joueur de référence ; "" sans référence.
static func _verdict(note: Dictionary, reference: int) -> String:
	var i := int(note.bas)
	if i < 0 or reference < 0: return ""
	return "MIEUX" if i > reference else "PAREIL" if i == reference else "MOINS BIEN"

static func _couleur(verdict: String) -> Color:
	return Pieces.VERT if verdict == "MIEUX" else Pieces.ROUGE.lightened(.2) if verdict == "MOINS BIEN" else Charte.IVOIRE

## Meilleure lettre d'abord ; à lettre égale, le nom (jamais un chiffre caché).
static func _classer(entrees: Array) -> Array:
	entrees.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.note.bas) != int(b.note.bas): return int(a.note.bas) > int(b.note.bas)
		return str(a.p.name) < str(b.p.name))
	return entrees

static func _notres(app: Control, poste: String) -> Array:
	return (app.model.get("squad", []) as Array).filter(func(p: Variant) -> bool: return p is Dictionary and str(p.get("pos", "")) == poste)

## Le joueur auquel on compare : notre meilleur blessé du poste ; sans blessé, notre titulaire (plus petit numéro du XV sur la
## feuille), à défaut notre meilleur à ce poste. Jamais un emprunté. {} si personne.
static func _reference(app: Control, f: Dictionary) -> Dictionary:
	var notres := _notres(app, str(f.poste)).filter(func(p: Dictionary) -> bool: return not p.get("pretEntrant") is Dictionary)
	var ids := (f.get("blesses", []) as Array).map(func(b: Dictionary) -> String: return str(b.id))
	var entrees := _classer(notres.filter(func(p: Dictionary) -> bool: return ids.has(str(p.id))).map(func(p: Dictionary) -> Dictionary: return {"p": p, "note": _note(app, p, true).note}))
	if not entrees.is_empty():
		var blesse: Dictionary = entrees[0]
		var semaines := 0
		for b: Dictionary in f.blesses:
			if str(b.id) == str(blesse.p.id): semaines = ceili(float(b.injury))
		var texte := "BLESSÉ · %d SEM." % semaines
		if entrees.size() > 1: texte += "  +%d" % (entrees.size() - 1)
		return {"p": blesse.p, "note": blesse.note, "genre": "blesse", "texte": texte}
	var titulaire := {}
	for p: Dictionary in notres:
		var numero: Variant = p.get("shirtNumber")
		if (numero is int or numero is float) and int(numero) >= 1 and int(numero) <= 15 and (titulaire.is_empty() or int(numero) < int(titulaire.shirtNumber)): titulaire = p
	if not titulaire.is_empty(): return {"p": titulaire, "note": _note(app, titulaire, true).note, "genre": "titulaire", "texte": "VOTRE TITULAIRE"}
	entrees = _classer(notres.map(func(p: Dictionary) -> Dictionary: return {"p": p, "note": _note(app, p, true).note}))
	if entrees.is_empty(): return {}
	return {"p": entrees[0].p, "note": entrees[0].note, "genre": "titulaire", "texte": "VOTRE MEILLEUR"}

## La ligne de référence, rangée à sa place : sous les meilleurs que lui, devant ses égaux et les moins bons.
static func _ranger(entrees: Array, reference: Dictionary) -> Array:
	if reference.is_empty(): return entrees
	var place := 0
	while place < entrees.size() and int(entrees[place].note.bas) > int(reference.note.bas): place += 1
	entrees.insert(place, reference)
	return entrees

static func _part_de(ligne: Dictionary, part: int) -> Dictionary:
	for p: Dictionary in ligne.get("parts", []):
		if int(p.part) == part: return p
	return {}

# ---------------------------------------------------------------- l'onglet

static func construire(page: Control, app: Control) -> void:
	_recevoir(app)
	var lu := _lue(app)
	if lu.is_empty() or not bool(lu.frais): _demander_feuille(app)
	if lu.is_empty():
		var attente := _fond(page, Rect2(0, 196, LARGEUR, 180), Charte.PANNEAU, Charte.RAYON_PANNEAU, Color.TRANSPARENT, "PretsEntrantsAttente")
		var rate: bool = not app.waiting and app.get_meta("prets_entrants_demande", "") == _instant(app, str(app.management_ui.market.get("pret_poste", "")))
		_texte(attente, 32, 100, "La liste des joueurs n’a pas pu être préparée." if rate else "Le staff appelle les clubs…", 30, Charte.IVOIRE_2, 600, 1600)
		return
	var f: Dictionary = lu.feuille
	if not bool(f.get("ouvert", false)): return
	var etat: Dictionary = app.management_ui.market
	var part := int(etat.get("pret_part", 75))
	var duree := str(etat.get("pret_duree", "8"))
	_compteurs(page, f)
	var reponse: Dictionary = etat.get("pret_reponse", {})
	var id_reponse := str(reponse.get("playerId", ""))
	# Un OUI : la réponse en grand, puis nos joueurs du poste avec la recrue dedans.
	var accord: bool = bool(reponse.get("accepte", false)) and id_reponse == str(etat.get("pret_joueur", "")) and str(reponse.get("jour", "")) == str(app.model.get("meta", {}).get("calendarToday", "")) \
		and str(reponse.ligne.pos) == str(f.poste) and _notres(app, str(f.poste)).any(func(p: Dictionary) -> bool: return str(p.id) == id_reponse)
	if accord:
		_bandeau_oui(page, app, reponse)
		_panneau(page, app, f, 340.0, _lignes_apres(app, f, reponse), "VOS JOUEURS · " + str(f.poste).to_upper())
		_pied_retour(page, app)
		return
	# Un NON : la raison en grand au-dessus de la liste, tant qu'elle vaut pour la part et la durée choisies.
	var haut := 196.0
	if not reponse.is_empty() and not bool(reponse.get("accepte", false)) and str(reponse.ligne.pos) == str(f.poste):
		var raison := _non(app, id_reponse, part, duree)
		if not raison.is_empty():
			_bandeau_non(page, app, reponse.ligne, raison)
			haut = 340.0
	_panneau(page, app, f, haut, _lignes_candidats(app, f, part, duree, bool(lu.frais)), str(f.fermee).trim_suffix(".") if f.get("fermee") != null else "")
	_pied(page, app, f, part, duree)

## Les candidats classés autour de notre joueur de référence ; les trop chers pour la part choisie après.
static func _lignes_candidats(app: Control, f: Dictionary, part: int, duree: String, frais: bool) -> Array:
	var reference := _reference(app, f)
	var rang := -1 if reference.is_empty() else int(reference.note.bas)
	var payables := []
	var chers := []
	var ferme: bool = f.get("fermee") != null
	for l: Dictionary in f.get("candidats", []):
		var note := _note(app, l, false)
		var choix := _part_de(l, part)
		var e := {"p": l, "note": note.note, "estimee": note.estimee, "genre": "candidat", "verdict": _verdict(note.note, rang),
			"non": _non(app, str(l.playerId), part, duree), "blocage": "" if choix.get("blocage") == null else str(choix.blocage),
			"ferme": ferme, "envoi": frais, "part": part, "duree": duree}
		if ferme or str(e.blocage).is_empty(): payables.append(e)
		else: chers.append(e)
	var lignes := _ranger(_classer(payables), reference)
	for e: Dictionary in lignes:
		if e.genre == "candidat" and str(e.non).is_empty() and not ferme:
			e.premier = true
			break
	if not chers.is_empty():
		lignes.append({"genre": "separateur", "texte": "HORS BUDGET"})
		lignes.append_array(_classer(chers))
	return lignes

## Après un OUI : nos joueurs du poste (notes connues), la recrue comprise, comparés au même joueur de référence.
static func _lignes_apres(app: Control, f: Dictionary, reponse: Dictionary) -> Array:
	var reference := _reference(app, f)
	var rang := -1 if reference.is_empty() else int(reference.note.bas)
	var entrees := []
	for p: Dictionary in _notres(app, str(f.poste)):
		if not reference.is_empty() and str(p.id) == str(reference.p.id): continue
		var note: Dictionary = _note(app, p, true).note
		var pret: Variant = p.get("pretEntrant")
		entrees.append({"p": p, "note": note, "genre": "recrue" if str(p.id) == str(reponse.playerId) else "notre", "verdict": _verdict(note, rang),
			"texte": "PRÊTÉ PAR " + str(pret.get("nomClub", "")).to_upper() if pret is Dictionary else ""})
	return _ranger(_classer(entrees), reference)

static func _compteurs(page: Control, f: Dictionary) -> void:
	var quota: Dictionary = f.get("quota", {})
	var blocs := [["PretsEntrantsQuota", "PRÊTS DE LA SAISON", 330.0], ["PretsEntrantsMasse", "MASSE SALARIALE", 330.0], ["PretsEntrantsLimite", "DEMANDES JUSQU’AU", 290.0]]
	var x := LARGEUR - 950.0 - 24.0
	for i in blocs.size():
		var l: float = blocs[i][2]
		var c := _fond(page, Rect2(x, 8, l, 104), Charte.PANNEAU, Charte.RAYON_CARTE, Color.TRANSPARENT, blocs[i][0])
		_texte(c, 20, 34, blocs[i][1], 22, Charte.IVOIRE_2, 800, l - 30)
		match i:
			0:
				var pris := int(quota.get("pris", 0))
				var maxi := int(quota.get("max", 0)) if quota.get("max") != null else 0
				var dx := 20.0 + Pieces._ronds(c, 20, 72, pris, maxi)
				_texte(c, dx + 12, 85, "%d / %d" % [pris, maxi], 36, Charte.IVOIRE, 800, 100, HORIZONTAL_ALIGNMENT_LEFT, "PretsEntrantsCompte")
			1:
				var masse := Pieces._millions(f.get("masse"))
				var plein: bool = f.get("plafond") != null and float(f.masse) > float(f.plafond)
				_texte(c, 20, 85, masse, 36, Pieces.ROUGE if plein else Charte.IVOIRE, 800, 130, HORIZONTAL_ALIGNMENT_LEFT, "PretsEntrantsMasseValeur")
				if f.get("plafond") != null: _texte(c, 30 + Kit.largeur(masse, 36), 85, "/ %s M€" % Pieces._millions(f.plafond), 22, Charte.IVOIRE_2, 700, 170)
			2:
				var limite := str(f.get("limite", ""))
				var reste := Pieces._jours(str(f.get("jour", "")), limite)
				_texte(c, 20, 85, _jour(limite), 36, Charte.IVOIRE, 800, 130)
				_texte(c, 36 + Kit.largeur(_jour(limite), 36), 85, "J-%d" % reste if reste >= 0 else "CLOS", 22, Pieces.ORANGE, 700, 100)
		x += l + 12.0

# ---------------------------------------------------------------- la liste

static func _panneau(page: Control, app: Control, f: Dictionary, haut: float, lignes: Array, titre: String) -> void:
	var h := Y_PIED - 8.0 - haut
	var table := _fond(page, Rect2(0, haut, LARGEUR, h), Charte.PANNEAU, Charte.RAYON_PANNEAU, Color.TRANSPARENT, "PretsEntrantsTable")
	table.mouse_filter = Control.MOUSE_FILTER_PASS
	var y := 8.0
	if not titre.is_empty():
		_texte(table, 30, 40, titre, 26, Charte.IVOIRE_2, 800, LARGEUR - 60, HORIZONTAL_ALIGNMENT_LEFT, "PretsEntrantsTitre")
		y = 54.0
	if not lignes.any(func(e: Dictionary) -> bool: return e.genre in ["candidat", "notre", "recrue"]):
		_texte(table, LARGEUR / 2.0, y + 130, "Aucun joueur", 28, Charte.IVOIRE_2, 700, 600, HORIZONTAL_ALIGNMENT_CENTER, "PretsEntrantsVide")
	var defile := ScrollContainer.new()
	defile.name = "PretsEntrantsListe"
	defile.follow_focus = true
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	table.add_child(defile)
	D.place(defile, Rect2(0, y, LARGEUR, h - y - 8))
	var contenu := Control.new()
	contenu.name = "PretsEntrantsLignes"
	contenu.mouse_filter = Control.MOUSE_FILTER_PASS
	defile.add_child(contenu)
	var etat: Dictionary = app.management_ui.market
	var yl := 0.0
	for e: Dictionary in lignes:
		if e.genre == "separateur":
			_texte(contenu, 30, yl + 34, str(e.texte), 24, Pieces.ORANGE.lightened(.15), 800, 500, HORIZONTAL_ALIGNMENT_LEFT, "PretsHorsBudget")
			yl += 46.0
			continue
		_ligne(app, contenu, yl, e, defile)
		yl += H_LIGNE
	contenu.custom_minimum_size = Vector2(LARGEUR - 24, yl) * C.density
	_focus_apres_non(etat, contenu)
	_lier.call_deferred(page)
	# La liste garde sa place quand l'écran est reconstruit.
	var cible := int(etat.get("pret_defil", 0))
	if cible > 0: (func(): if is_instance_valid(defile): defile.scroll_vertical = cible).call_deferred()
	defile.get_v_scroll_bar().value_changed.connect(func(v: float): etat.pret_defil = int(v))

## La ligne demandée a répondu NON (plus de bouton) : le focus passe à la demande suivante, sinon à la précédente.
static func _focus_apres_non(etat: Dictionary, contenu: Control) -> void:
	var voulu := str(etat.get("focus", ""))
	if not voulu.begins_with("PretsDemander_"): return
	var refusee := contenu.find_child("PretsLigne_" + voulu.trim_prefix("PretsDemander_"), false, false)
	if refusee == null or refusee.find_child(voulu, false, false) != null: return
	for ligne: Node in contenu.get_children():
		var bouton := ligne.find_child("PretsDemander_*", false, false)
		if bouton == null: continue
		etat.focus = str(bouton.name)
		if ligne.get_index() > refusee.get_index(): return

## Flèches : des onglets à la première demande, de demande en demande, puis la barre du bas.
static func _lier(page: Variant) -> void:
	if not is_instance_valid(page) or not page.is_inside_tree(): return
	var contenu: Node = page.find_child("PretsEntrantsLignes", true, false)
	if contenu == null: return
	var boutons: Array[Node] = contenu.find_children("PretsDemander_*", "Button", true, false)
	if boutons.is_empty(): return
	var onglet := page.find_child("MarketTabPrets", true, false) as Control
	var barre := page.find_child("PretsPosteChoix", true, false) as Control
	for i in boutons.size():
		var b := boutons[i] as Control
		var haut: Control = boutons[i - 1] if i > 0 else onglet
		var bas: Control = boutons[i + 1] if i + 1 < boutons.size() else barre
		if haut != null: b.focus_neighbor_top = b.get_path_to(haut)
		if bas != null: b.focus_neighbor_bottom = b.get_path_to(bas)
	if onglet != null: onglet.focus_neighbor_bottom = onglet.get_path_to(boutons[0])

static func _ligne(app: Control, contenu: Control, y: float, e: Dictionary, defile: ScrollContainer) -> void:
	var p: Dictionary = e.p
	var genre := str(e.genre)
	var id := str(p.get("playerId", p.get("id", "")))
	var cle := Pieces._cle(id)
	var verdict := str(e.get("verdict", ""))
	var ligne := Control.new()
	ligne.name = "PretsNotreBlesse" if genre == "blesse" else "PretsReference" if genre == "titulaire" else "PretsLigne_" + cle
	ligne.mouse_filter = Control.MOUSE_FILTER_PASS
	ligne.set_meta("player_id", id)
	ligne.set_meta("genre", genre)
	ligne.set_meta("verdict", verdict)
	ligne.set_meta("lettre", Notation.texte_note(e.note))
	ligne.set_meta("estimee", bool(e.get("estimee", false)))
	contenu.add_child(ligne)
	D.place(ligne, Rect2(0, y, LARGEUR - 24, H_LIGNE))
	var fond := Rect2(8, 3, LARGEUR - 40, H_LIGNE - 6)
	match genre:
		"blesse": _fond(ligne, fond, Charte.PANNEAU_2.lerp(Pieces.ROUGE, .2), 8, Pieces.ROUGE)
		"titulaire": _fond(ligne, fond, Charte.PANNEAU_3, 8, Charte.IVOIRE)
		"recrue": _fond(ligne, fond, Charte.PANNEAU_3.lerp(Pieces.VERT, .18), 8, Pieces.VERT)
		_: _fond(ligne, fond, Charte.PANNEAU_2, 8)
	if not verdict.is_empty(): _fond(ligne, Rect2(14, 10, 8, H_LIGNE - 20), _couleur(verdict), 4)
	Pieces._visage(ligne, p, Rect2(36, 6, 52, 52))
	Pieces._drapeau(ligne, p, Rect2(102, 11, 28, 20))
	_coupe(ligne, 142, 30, Kit.casse(str(p.name)), 27, 450)
	_coupe(ligne, 102, 55, _poste_long(p), 22, 490, Charte.IVOIRE_2, "PretsLignePoste_" + cle)
	Notation.pastille_note(ligne, 610, H_LIGNE / 2.0, e.note, 46)
	if bool(e.get("estimee", false)): _texte(ligne, 666, 40, "estimée", 22, Charte.IVOIRE_2, 600, 110, HORIZONTAL_ALIGNMENT_LEFT, "PretsEstimee_" + cle)
	if genre in ["blesse", "titulaire"]:
		_texte(ligne, 820, 41, str(e.texte), 27, Pieces.ROUGE.lightened(.2) if genre == "blesse" else Charte.IVOIRE, 800, 500, HORIZONTAL_ALIGNMENT_LEFT, "PretsReferenceTexte")
		return
	if not verdict.is_empty():
		var signe := "▲" if verdict == "MIEUX" else "▼" if verdict == "MOINS BIEN" else "="
		_texte(ligne, 836, 42, signe, 28, _couleur(verdict), 800, 40, HORIZONTAL_ALIGNMENT_CENTER)
		_texte(ligne, 868, 41, verdict, 26, _couleur(verdict), 800, 210, HORIZONTAL_ALIGNMENT_LEFT, "PretsVerdict_" + cle)
	if genre != "candidat":
		_coupe(ligne, 1110, 41, str(e.get("texte", "")), 25, 720, Pieces.VERT.lightened(.15))
		_texte(ligne, 2180, 41, "%d ans" % int(p.get("age", 0)), 24, Charte.IVOIRE_2, 700, 100, HORIZONTAL_ALIGNMENT_RIGHT)
		return
	_ecusson(app, ligne, Rect2(1100, 12, 40, 40), int(p.clubId), str(p.clubName))
	_coupe(ligne, 1152, 41, str(p.clubName), 24, 360)
	_texte(ligne, 1530, 41, "%d ans" % int(p.age), 24, Charte.IVOIRE_2, 700, 100)
	_texte(ligne, 1650, 41, "%s / sem." % _euros(p.salary), 24, Charte.IVOIRE, 800, 240)
	# Une seule zone d'action par ligne : le bouton, ou la réponse qui l'a remplacé, ou ce qui empêche la demande.
	var zone := Rect2(1924, 8, 278, H_LIGNE - 16)
	if not str(e.non).is_empty():
		var non := _fond(ligne, zone, Charte.PANNEAU_3.lerp(Pieces.ROUGE, .3), 10, Pieces.ROUGE, "PretsNon_" + cle)
		_texte(non, zone.size.x / 2.0, 34, "NON", 28, Pieces.ROUGE.lightened(.25), 800, zone.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		return
	if bool(e.ferme): return
	if not str(e.blocage).is_empty():
		_coupe(ligne, zone.position.x, 41, str(e.blocage).trim_suffix("."), 22, zone.size.x, Pieces.ORANGE.lightened(.15), "PretsBlocage_" + cle)
		return
	var duree := str(e.duree)
	var bouton := Pieces._bouton(ligne, zone, "Demander", func():
		app.management_ui.market.pret_defil = defile.scroll_vertical
		_envoyer(app, p, int(e.part), duree if duree == "saison" else int(duree)), "PretsDemander_" + cle, bool(e.get("premier", false)), 25)
	bouton.disabled = app.waiting or not bool(e.envoi) or not app._live().is_empty()
	bouton.mouse_filter = Control.MOUSE_FILTER_PASS

# ---------------------------------------------------------------- réponses

static func _bandeau(page: Control, app: Control, p: Dictionary, mot: String, couleur: Color, id: String) -> Panel:
	var b := _fond(page, Rect2(0, 196, LARGEUR, 136), Charte.PANNEAU_3.lerp(couleur, .28), Charte.RAYON_PANNEAU, couleur, id)
	_texte(b, 40, 98, mot, 84, couleur.lightened(.2), 800, 200, HORIZONTAL_ALIGNMENT_LEFT, "PretsReponse")
	Pieces._visage(b, p, Rect2(250, 14, 108, 108))
	var nom := _coupe(b, 384, 66, Kit.casse(str(p.name)), 40, 620, Charte.IVOIRE, "PretsReponseNom")
	nom.add_theme_font_override("font", Charte.TITRE_FICHE)
	_coupe(b, 384, 104, _poste_long(p), 26, 620)
	return b

static func _bandeau_non(page: Control, app: Control, p: Dictionary, raison: String) -> void:
	var b := _bandeau(page, app, p, "NON", Pieces.ROUGE, "PretsReponseNon")
	var t := _texte(b, 1040, 70, raison.trim_suffix("."), 34, Charte.IVOIRE, 800, 1170, HORIZONTAL_ALIGNMENT_LEFT, "PretsRaison")
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.position = Vector2(1040, 18) * C.density
	t.size = Vector2(1170, 100) * C.density
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

static func _bandeau_oui(page: Control, app: Control, reponse: Dictionary) -> void:
	var p: Dictionary = reponse.ligne
	var b := _bandeau(page, app, p, "OUI", Pieces.VERT, "PretsReponseOui")
	var fin := str(reponse.get("fin", ""))
	var jour := str(reponse.get("jour", ""))
	var blocs := [["JUSQU’AU", _jour(fin), "PretsOuiFin"]]
	var own: Variant = app.model.get("club", {}).get("id")
	var matchs: int = (app.model.get("calendar", []) as Array).filter(func(m: Variant) -> bool:
		return m is Dictionary and not bool(m.get("played", false)) and (m.get("home", {}).get("id") == own or m.get("away", {}).get("id") == own) \
			and str(m.get("date", "")) >= jour and str(m.get("date", "")) < fin).size()
	if matchs > 0: blocs.append(["MATCHS AVEC LUI", str(matchs), "PretsOuiMatchs"])
	blocs.append(["VOTRE PART", "%s / sem." % _euros(roundi(float(p.salary) * int(reponse.part) / 100.0)), "PretsOuiPart"])
	var x := 1100.0
	for bloc: Array in blocs:
		_texte(b, x, 54, bloc[0], 24, Charte.IVOIRE_2, 800, 320)
		_texte(b, x, 100, bloc[1], 40, Charte.IVOIRE, 800, 420, HORIZONTAL_ALIGNMENT_LEFT, bloc[2])
		x += 340.0

# ---------------------------------------------------------------- barre du bas : poste, part, durée

static func _choix(barre: Control, app: Control, x: float, largeur: float, valeurs: Array, textes: Array, choisi: Variant, cle: String, prefixe: String) -> void:
	for i in valeurs.size():
		var r := Rect2(x + i * (largeur + 6), 10, largeur, 54)
		var actif: bool = str(valeurs[i]) == str(choisi)
		var c := _fond(barre, r, Charte.PANNEAU_3 if actif else Charte.PANNEAU_2, 10, Charte.IVOIRE if actif else Color(Charte.CREME, .14))
		_texte(c, largeur / 2.0, 36, str(textes[i]), 26, Charte.IVOIRE if actif else Charte.IVOIRE_2, 800, largeur, HORIZONTAL_ALIGNMENT_CENTER)
		var b := Pieces._zone(barre, r, _regler.bind(app, cle, valeurs[i], prefixe + str(valeurs[i])), prefixe + str(valeurs[i]), str(textes[i]))
		b.set_meta("choisi", actif)

static func _pied(page: Control, app: Control, f: Dictionary, part: int, duree: String) -> void:
	var etat: Dictionary = app.management_ui.market
	var barre := _fond(page, Rect2(0, Y_PIED, LARGEUR, 74), Charte.PANNEAU, Charte.RAYON_PANNEAU, Color.TRANSPARENT, "PretsBarre")
	barre.mouse_filter = Control.MOUSE_FILTER_PASS
	var ouvert := bool(etat.get("pret_menu", false))
	var n := (f.get("candidats", []) as Array).size()
	# À l'ouverture, le focus entre dans les postes, sur celui affiché.
	var rang := 0
	var postes: Array = f.get("postes", [])
	for i in postes.size():
		if str(postes[i].pos) == str(f.poste): rang = i
	var poste := Pieces._bouton(barre, Rect2(12, 10, 500, 54), "%s · %d  %s" % [str(f.poste), n, "▲" if ouvert else "▼"],
		_regler.bind(app, "pret_menu", not ouvert, "PretsPosteChoix" if ouvert else "PretsPoste_%d" % rang), "PretsPosteChoix", false, 27)
	poste.set_meta("poste", str(f.poste))
	_texte(barre, 544, 45, "VOTRE PART", 23, Charte.IVOIRE_2, 800, 150)
	var parts: Array = REGLES_PARTS
	_choix(barre, app, 706, 128, parts, parts.map(func(v: int) -> String: return "%d %%" % v), part, "pret_part", "PretsPart")
	_texte(barre, 1280, 45, "DURÉE", 23, Charte.IVOIRE_2, 800, 100)
	var durees: Array = f.get("durees", [])
	var cles := durees.map(func(d: Dictionary) -> String: return _duree_cle(d.duree))
	_choix(barre, app, 1380, 138, cles, durees.map(func(d: Dictionary) -> String: return "Saison" if str(d.duree) == "saison" else "%d sem." % int(d.duree)), duree, "pret_duree", "PretsDuree")
	for d: Dictionary in durees:
		if _duree_cle(d.duree) == duree: _texte(barre, LARGEUR - 24, 45, "Retour " + _jour(str(d.fin)), 26, Charte.IVOIRE, 800, 240, HORIZONTAL_ALIGNMENT_RIGHT, "PretsRetour")
	if ouvert: _menu_postes(page, app, f)

## Le choix du poste, ouvert au-dessus de la barre : un clic choisit.
static func _menu_postes(page: Control, app: Control, f: Dictionary) -> void:
	var postes: Array = f.get("postes", [])
	var rangs := ceili(postes.size() / 2.0)
	var h := rangs * 62.0 + 14.0
	var menu := _fond(page, Rect2(0, Y_PIED - h - 6, 812, h), Charte.PANNEAU_2, Charte.RAYON_PANNEAU, Charte.IVOIRE, "PretsPostes")
	menu.mouse_filter = Control.MOUSE_FILTER_STOP
	for i in postes.size():
		var pos := str(postes[i].pos)
		var blesse := int(postes[i].get("blesses", 0)) > 0
		var texte := "%s%s · %d" % ["✚ " if blesse else "", pos, int(postes[i].n)]
		var b := Pieces._bouton(menu, Rect2(10 + (i / rangs) * 400.0, 10 + (i % rangs) * 62.0, 392, 54), texte, func():
			var etat: Dictionary = app.management_ui.market
			etat.pret_joueur = ""
			etat.pret_defil = 0
			etat.pret_menu = false
			_regler(app, "pret_poste", pos, "PretsPosteChoix"), "PretsPoste_%d" % i, false, 25)
		b.set_meta("poste", pos)
		if pos == str(f.poste): b.add_theme_stylebox_override("normal", C.box(Charte.PANNEAU_3, Charte.IVOIRE, Charte.RAYON_PILULE, 0))
		if blesse:
			for etat_bouton: String in ["font_color", "font_hover_color", "font_focus_color"]: b.add_theme_color_override(etat_bouton, Pieces.ROUGE.lightened(.3))

static func _pied_retour(page: Control, app: Control) -> void:
	Pieces._bouton(page, Rect2(LARGEUR - 512, Y_PIED + 10, 500, 54), "← La liste des joueurs", func():
		_regler(app, "pret_joueur", "", "PretsPosteChoix"), "PretsRetourListe", false, 27)
