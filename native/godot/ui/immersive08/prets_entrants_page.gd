extends RefCounted
## Recrutement › Prêts : emprunter un joueur (maquette A choisie le 16/12/2026). Compteurs en haut, postes en pilules,
## candidats du poste à gauche, demande à droite (part du salaire, durée, puis OUI / NON avec la raison).
## Données : lecture moteur `prets_entrants_sheet` (native/engine/prets-entrants.cjs, `feuille`), décision :
## `pret_entrant_demander`. Onglet visible seulement quand le club peut emprunter (Élite, deuxième division).

const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const G = preload("res://ui/game_skin.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Attributs = preload("res://ui/player_attributes.gd")
const Pieces = preload("res://ui/immersive08/joker_medical_page.gd")
const Prets = preload("res://ui/immersive08/prets_page.gd")

const ONGLET := 5
const LARGEUR := 2248.0
const Y_PANNEAU := 252.0
const H_PANNEAU := 1010.0
const L_TABLE := 1540.0
const L_VOLET := 692.0
const H_ENTETE := 48.0
const H_LIGNE := 82.0
const COMMANDE := "prets_entrants_sheet"

## Libellé court d'un poste et ses quatre qualités visibles (tri et colonnes), par début du nom du moteur.
const POSTES := [
	["Pilier gauche", "Pilier g.", [["scrumTechnique", "MÊLÉE"], ["tackling", "PLAQ."], ["jackal", "GRATT."], ["ruckClearout", "RUCK"]]],
	["Pilier droit", "Pilier d.", [["scrumTechnique", "MÊLÉE"], ["tackling", "PLAQ."], ["jackal", "GRATT."], ["ruckClearout", "RUCK"]]],
	["Talonneur", "Talonneur", [["lineoutThrow", "LANCER"], ["scrumTechnique", "MÊLÉE"], ["tackling", "PLAQ."], ["jackal", "GRATT."]]],
	["Deuxième", "2e ligne", [["lineoutJump", "SAUT"], ["scrumTechnique", "MÊLÉE"], ["tackling", "PLAQ."], ["ballCarry", "PORTAGE"]]],
	["Troisième", "3e ligne", [["tackling", "PLAQ."], ["jackal", "GRATT."], ["ballCarry", "PORTAGE"], ["ruckClearout", "RUCK"]]],
	["Numéro 8", "N°8 ·", [["ballCarry", "PORTAGE"], ["tackling", "PLAQ."], ["jackal", "GRATT."], ["ruckClearout", "RUCK"]]],
	["Demi de mêlée", "Mêlée", [["passing", "PASSE"], ["vision", "VISION"], ["kickDistance", "PIED"], ["tackling", "PLAQ."]]],
	["Demi d", "Ouvreur", [["passing", "PASSE"], ["kickAccuracy", "PIED"], ["goalAccuracy", "BUTS"], ["tackling", "PLAQ."]]],
	["Centre", "Centre", [["ballCarry", "PORTAGE"], ["passing", "PASSE"], ["offload", "OFFL."], ["tackling", "PLAQ."]]],
	["Ailier", "Ailier", [["topSpeed", "VITESSE"], ["evasion", "ÉVIT."], ["ballCarry", "PORTAGE"], ["tackling", "PLAQ."]]],
	["Arrière", "Arrière", [["kickDistance", "PIED"], ["aerialAbility", "AIR"], ["topSpeed", "VITESSE"], ["tackling", "PLAQ."]]],
]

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

## La réponse du club prêteur arrive dans `meta.pretEntrant` du modèle qui suit la demande : on la garde pour le volet.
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
	load("res://ui/immersive08/club_sheet_canvas.gd").invalidate(app)
	app._command("pret_entrant_demander", {"playerId": str(ligne.playerId), "part": part, "duree": duree})

# ---------------------------------------------------------------- petites pièces

static func _texte(parent: Node, x: float, base: float, valeur: String, taille: int, couleur: Color = Charte.IVOIRE, poids: int = 700, largeur: float = 0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, id: String = "") -> Label:
	var t := Pieces._texte(parent, x, base, valeur, taille, couleur, poids, largeur, align, id)
	t.tooltip_text = ""
	return t

## Nom coupé à sa largeur.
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

static func _ecusson(app: Control, parent: Control, zone: Rect2, id: int, nom: String) -> void:
	load("res://ui/immersive08/transfert_kit.gd").ecusson(app, parent, zone, id, nom)

static func _division(ligne: Dictionary) -> String:
	return "ÉLITE" if str(ligne.get("division", "")) == "elite" else "D2"

static func _rang(rang: int) -> String:
	return "1er" if rang == 1 else "%de" % rang

static func _poste(pos: String) -> Array:
	for p: Array in POSTES:
		if pos.begins_with(str(p[0])): return p
	return ["", pos, [["passing", "PASSE"], ["tackling", "PLAQ."], ["topSpeed", "VITESSE"], ["strength", "FORCE"]]]

## Ce que le staff sait d'une qualité : {texte, valeur} ; « ? » (valeur -1) sinon.
static func _qualite(ligne: Dictionary, cle: String) -> Dictionary:
	var plage := Attributs.plage(ligne, cle)
	if not plage.is_empty(): return {"texte": "%d-%d" % [int(plage.min), int(plage.max)], "valeur": (float(plage.min) + float(plage.max)) / 2.0}
	var v: Variant = Attributs.detail(ligne, false).get(cle)
	if v is int or v is float: return {"texte": Attributs.caption(v), "valeur": float(v)}
	return {"texte": "?", "valeur": -1.0}

## Tri affiché : moyenne des quatre qualités visibles du poste, les inconnus à la fin ; à égalité, le nom.
static func _tries(candidats: Array, qualites: Array) -> Array:
	var notes := {}
	for l: Dictionary in candidats:
		var somme := 0.0
		for q: Array in qualites: somme += maxf(0.0, float(_qualite(l, str(q[0])).valeur))
		notes[str(l.id)] = somme
	var liste := candidats.duplicate()
	liste.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if notes[str(a.id)] != notes[str(b.id)]: return notes[str(a.id)] > notes[str(b.id)]
		return str(a.name) < str(b.name))
	return liste

## Le club peut-il payer la part proposée d'office (75 %) ? Fixe : changer de part ne rebat pas la liste.
static func _payable(l: Dictionary) -> bool:
	return l.get("parts", []).any(func(p: Dictionary) -> bool: return int(p.part) == 75 and p.get("blocage") == null)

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
	_compteurs(page, f)
	_postes(page, app, f)
	var colonnes: Array = _poste(str(f.poste))[2]
	var tries := _tries(f.get("candidats", []), colonnes)
	# Les payables d'abord (le premier est ouvert d'office), les trop chers après ; chaque groupe garde son tri.
	var liste := tries.filter(_payable) + tries.filter(func(l: Dictionary) -> bool: return not _payable(l))
	var choisi := {}
	for l: Dictionary in liste:
		if str(l.playerId) == str(etat.get("pret_joueur", "")): choisi = l
	# Un OUI : le joueur n'est plus dans la liste, le volet garde la réponse sous les yeux.
	var reponse: Dictionary = etat.get("pret_reponse", {})
	var accord: bool = choisi.is_empty() and bool(reponse.get("accepte", false)) and str(reponse.get("playerId", "")) == str(etat.get("pret_joueur", "")) and str(reponse.get("jour", "")) == str(app.model.get("meta", {}).get("calendarToday", ""))
	if accord: choisi = reponse.ligne
	elif choisi.is_empty() and not liste.is_empty(): choisi = liste[0]
	_table(page, app, f, liste, colonnes, choisi)
	_volet(page, app, f, choisi, reponse if accord else {}, bool(lu.frais))

static func _compteurs(page: Control, f: Dictionary) -> void:
	var quota: Dictionary = f.get("quota", {})
	var blocs := [["PretsEntrantsQuota", "PRÊTS DE LA SAISON", 330.0], ["PretsEntrantsMasse", "MASSE SALARIALE", 330.0], ["PretsEntrantsLimite", "DEMANDES JUSQU’AU", 290.0]]
	var x := LARGEUR - 950.0 - 24.0
	for i in blocs.size():
		var l: float = blocs[i][2]
		var c := _fond(page, Rect2(x, 8, l, 104), Charte.PANNEAU, Charte.RAYON_CARTE, Color.TRANSPARENT, blocs[i][0])
		_texte(c, 20, 34, blocs[i][1], 17, Charte.IVOIRE_2, 800, l - 30)
		match i:
			0:
				var pris := int(quota.get("pris", 0))
				var maxi := int(quota.get("max", 0)) if quota.get("max") != null else 0
				var dx := 20.0 + Pieces._ronds(c, 20, 72, pris, maxi)
				_texte(c, dx + 12, 85, "%d / %d" % [pris, maxi], 36, Charte.IVOIRE, 800, 100, HORIZONTAL_ALIGNMENT_LEFT, "PretsEntrantsCompte")
			1:
				var masse := Pieces._millions(f.get("masse"))
				var plein: bool = f.get("plafond") != null and float(f.masse) > float(f.plafond)
				_texte(c, 20, 85, masse, 36, Pieces.ROUGE if plein else Charte.IVOIRE, 800, 130)
				if f.get("plafond") != null: _texte(c, 30 + Kit.largeur(masse, 36), 85, "/ %s M€" % Pieces._millions(f.plafond), 20, Charte.IVOIRE_2, 700, 170)
			2:
				var limite := str(f.get("limite", ""))
				var reste := Pieces._jours(str(f.get("jour", "")), limite)
				_texte(c, 20, 85, _jour(limite), 36, Charte.IVOIRE, 800, 130)
				_texte(c, 36 + Kit.largeur(_jour(limite), 36), 85, "J-%d" % reste if reste >= 0 else "CLOS", 20, Pieces.ORANGE, 700, 100)
		x += l + 12.0

static func _postes(page: Control, app: Control, f: Dictionary) -> void:
	var Pastille: Script = load("res://ui/immersive08/pastille_action.gd")
	var x := 0.0
	var i := 0
	for p: Dictionary in f.get("postes", []):
		var pos := str(p.pos)
		var actif: bool = pos == str(app.management_ui.market.get("pret_poste", f.poste)) or (str(app.management_ui.market.get("pret_poste", "")).is_empty() and pos == str(f.poste))
		var blesse := int(p.get("blesses", 0)) > 0
		var texte := "%s%s %d" % [str(_poste(pos)[1]), " · blessé ·" if blesse and actif else "", int(p.n)]
		if blesse and not actif: texte = "✚ " + texte
		var b: Button = Pastille.creer(page, x, 196, texte, "", "PretsPoste_%d" % i, Pieces.ROUGE.lightened(.2) if blesse else Charte.IVOIRE,
			func():
				app.management_ui.market.pret_joueur = ""
				app.management_ui.market.pret_defil = 0
				_regler(app, "pret_poste", pos, "PretsPoste_%d" % i), actif, false)
		b.set_meta("poste", pos)
		x += b.size.x / C.density + 8.0
		i += 1

static func _table(page: Control, app: Control, f: Dictionary, liste: Array, colonnes: Array, choisi: Dictionary) -> void:
	var table := _fond(page, Rect2(0, Y_PANNEAU, L_TABLE, H_PANNEAU), Charte.PANNEAU, Charte.RAYON_PANNEAU, Color.TRANSPARENT, "PretsEntrantsTable")
	table.mouse_filter = Control.MOUSE_FILTER_PASS
	_fond(table, Rect2(0, 0, L_TABLE, H_ENTETE), Charte.BANDEAU_ENTETE, Charte.RAYON_PETIT)
	var titres := [["JOUEUR", 24.0, 0], ["ÂGE", 478.0, 1], ["NIV.", 544.0, 1], ["CLUB", 596.0, 0], ["CHEZ EUX", 946.0, 1]]
	for i in colonnes.size(): titres.append([colonnes[i][1], 1032.0 + i * 80.0, 1])
	titres.append(["€ / SEM.", 1438.0, 2])
	for c: Array in titres:
		_texte(table, c[1], 31, c[0], 17 if int(c[2]) != 1 else 16, Charte.IVOIRE_3, 800, 200 if int(c[2]) == 0 else 90,
			HORIZONTAL_ALIGNMENT_CENTER if int(c[2]) == 1 else HORIZONTAL_ALIGNMENT_RIGHT if int(c[2]) == 2 else HORIZONTAL_ALIGNMENT_LEFT)
	if liste.is_empty():
		var motif := str(f.get("fermee")) if f.get("fermee") != null else "Aucun joueur"
		_texte(table, L_TABLE / 2.0, 130, motif.trim_suffix("."), 26, Charte.IVOIRE_2, 700, L_TABLE - 80, HORIZONTAL_ALIGNMENT_CENTER, "PretsEntrantsVide")
		return
	var defile := ScrollContainer.new()
	defile.name = "PretsEntrantsListe"
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	table.add_child(defile)
	D.place(defile, Rect2(0, H_ENTETE, L_TABLE, H_PANNEAU - H_ENTETE - 6))
	var contenu := Control.new()
	contenu.name = "PretsEntrantsLignes"
	contenu.custom_minimum_size = Vector2(L_TABLE - 24, liste.size() * H_LIGNE) * C.density
	contenu.mouse_filter = Control.MOUSE_FILTER_PASS
	defile.add_child(contenu)
	var etat: Dictionary = app.management_ui.market
	var i := 0
	for l: Dictionary in liste:
		var id := str(l.playerId)
		var ligne := Control.new()
		ligne.name = "PretsLigne_" + Pieces._cle(id)
		ligne.mouse_filter = Control.MOUSE_FILTER_PASS
		ligne.set_meta("player_id", id)
		contenu.add_child(ligne)
		D.place(ligne, Rect2(0, i * H_LIGNE, L_TABLE - 20, H_LIGNE))
		var actif: bool = str(choisi.get("playerId", "")) == id
		if actif: _fond(ligne, Rect2(4, 3, L_TABLE - 28, H_LIGNE - 6), Charte.PANNEAU_3, 8, Charte.IVOIRE)
		else:
			if i % 2 == 1: _fond(ligne, Rect2(0, 0, L_TABLE - 20, H_LIGNE), Color(Charte.CREME, .03), 0)
			D.line(ligne, Vector2(0, H_LIGNE - 1), Vector2(L_TABLE - 20, H_LIGNE - 1), Color(Charte.FILET, .6))
		var zone := Pieces._zone(ligne, Rect2(0, 0, L_TABLE - 20, H_LIGNE),
			func():
				etat.pret_defil = defile.scroll_vertical
				_regler(app, "pret_joueur", id, "PretsChoisir_" + Pieces._cle(id)),
			"PretsChoisir_" + Pieces._cle(id), str(l.name), 8)
		zone.mouse_filter = Control.MOUSE_FILTER_PASS
		Pieces._visage(ligne, l, Rect2(18, 9, 64, 64))
		Pieces._drapeau(ligne, l, Rect2(98, 29, 32, 24))
		_coupe(ligne, 142, 50, Kit.casse(str(l.name)), 25, 300)
		_texte(ligne, 478, 50, str(int(l.age)), 22, Charte.IVOIRE, 700, 60, HORIZONTAL_ALIGNMENT_CENTER)
		Notation.pastille_note(ligne, 524, 41, Notation.lettre_niveau(app.model, l, false), 40)
		_ecusson(app, ligne, Rect2(596, 20, 42, 42), int(l.clubId), str(l.clubName))
		_coupe(ligne, 650, 40, str(l.clubName), 20, 256)
		_texte(ligne, 650, 63, _division(l), 16, Charte.IVOIRE_3, 800, 80)
		_texte(ligne, 946, 50, _rang(int(l.rang)), 22, Charte.IVOIRE, 700, 80, HORIZONTAL_ALIGNMENT_CENTER)
		for k in colonnes.size():
			var q := _qualite(l, str(colonnes[k][0]))
			var connu: bool = float(q.valeur) >= 0.0
			_texte(ligne, 1032 + k * 80.0, 50, str(q.texte), 23 if str(q.texte).length() <= 3 else 19, Charte.couleur_attribut(q.valeur) if connu else Charte.IVOIRE_3, 800, 78, HORIZONTAL_ALIGNMENT_CENTER)
		_texte(ligne, 1438, 50, Pieces._milliers(l.salary), 23, Charte.IVOIRE, 800, 120, HORIZONTAL_ALIGNMENT_RIGHT)
		_texte(ligne, 1488, 52, "→", 30, Charte.IVOIRE if actif else Charte.IVOIRE_3, 800, 40, HORIZONTAL_ALIGNMENT_CENTER)
		i += 1
	# La liste garde sa place quand on choisit un joueur plus bas.
	var cible := int(etat.get("pret_defil", 0))
	if cible > 0: (func(): if is_instance_valid(defile): defile.scroll_vertical = cible).call_deferred()
	defile.get_v_scroll_bar().value_changed.connect(func(v: float): etat.pret_defil = int(v))

## Boutons à choix unique (part, durée) : choisi = contour crème et fond relevé ; jamais un second aplat.
static func _choix(volet: Control, app: Control, zone: Rect2, valeurs: Array, textes: Array, sous: Array, choisi: int, cle: String, prefixe: String) -> void:
	var n := valeurs.size()
	var l := (zone.size.x - (n - 1) * 8.0) / n
	for i in n:
		var r := Rect2(zone.position.x + i * (l + 8), zone.position.y, l, zone.size.y)
		var actif: bool = i == choisi
		var c := _fond(volet, r, Charte.PANNEAU_3 if actif else Charte.PANNEAU_2, 10, Charte.IVOIRE if actif else Color(Charte.CREME, .14))
		_texte(c, l / 2.0, zone.size.y / 2.0 - 2, str(textes[i]), 28 if actif else 26, Charte.IVOIRE, 800, l, HORIZONTAL_ALIGNMENT_CENTER)
		_texte(c, l / 2.0, zone.size.y - 14, str(sous[i]), 17, Charte.IVOIRE if actif else Charte.IVOIRE_2, 700, l, HORIZONTAL_ALIGNMENT_CENTER)
		var b := Pieces._zone(volet, r, _regler.bind(app, cle, valeurs[i], prefixe + str(valeurs[i])), prefixe + str(valeurs[i]), str(textes[i]))
		b.set_meta("choisi", actif)

static func _ligne_volet(volet: Control, y: float, gauche: String, droite: String, couleur: Color = Charte.IVOIRE, id: String = "") -> void:
	_texte(volet, 28, y, gauche, 21, Charte.IVOIRE_2, 700, 300)
	_texte(volet, 664, y, droite, 30, couleur, 800, 360, HORIZONTAL_ALIGNMENT_RIGHT, id)

static func _jauge(volet: Control, y: float, masse: float, plafond: float) -> void:
	_fond(volet, Rect2(28, y, 636, 10), Charte.PANNEAU_3, 5)
	_fond(volet, Rect2(28, y, 636 * clampf(masse / maxf(1.0, plafond), 0.0, 1.0), 10), Pieces.VERT if masse <= plafond else Pieces.ROUGE, 5)

static func _masse(f: Dictionary, masse: float) -> String:
	if f.get("plafond") == null: return "%s M€" % Pieces._millions(masse)
	return "%s / %s M€" % [Pieces._millions(masse), Pieces._millions(f.plafond)]

static func _volet(page: Control, app: Control, f: Dictionary, choisi: Dictionary, accord: Dictionary, frais: bool) -> void:
	var v := _fond(page, Rect2(LARGEUR - L_VOLET, 196, L_VOLET, 1066), Charte.PANNEAU, Charte.RAYON_PANNEAU, Color.TRANSPARENT, "PretsEntrantsVolet")
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	if choisi.is_empty(): return
	var id := str(choisi.playerId)
	v.set_meta("player_id", id)
	Pieces._visage(v, choisi, Rect2(28, 28, 156, 156))
	Pieces._drapeau(v, choisi, Rect2(206, 40, 32, 24))
	var nom := _coupe(v, 248, 64, Kit.casse(str(choisi.name)), 34, 420, Charte.IVOIRE, "PretsVoletNom")
	nom.add_theme_font_override("font", Charte.TITRE_FICHE)
	_texte(v, 206, 106, "%s · %d ans" % [str(choisi.pos), int(choisi.age)], 21, Charte.IVOIRE_2, 700, 440)
	Notation.pastille_note(v, 206, 150, Notation.lettre_niveau(app.model, choisi, false), 46)
	_ecusson(app, v, Rect2(290, 127, 46, 46), int(choisi.clubId), str(choisi.clubName))
	_coupe(v, 348, 148, str(choisi.clubName), 21, 316)
	_texte(v, 348, 173, "%s chez eux" % _rang(int(choisi.rang)), 18, Charte.IVOIRE_2, 700, 200)
	D.line(v, Vector2(28, 214), Vector2(664, 214), Charte.FILET)
	var quota: Dictionary = f.get("quota", {})
	if not accord.is_empty():
		var oui := _fond(v, Rect2(28, 244, 636, 190), Charte.PANNEAU_3.lerp(Pieces.VERT, .22), 14, Pieces.VERT, "PretsReponseOui")
		_texte(oui, 318, 116, "OUI", 96, Pieces.VERT.lightened(.15), 800, 620, HORIZONTAL_ALIGNMENT_CENTER, "PretsReponse")
		_texte(oui, 318, 164, "Dans votre effectif", 23, Charte.IVOIRE, 700, 620, HORIZONTAL_ALIGNMENT_CENTER, "PretsRaison")
		var paie := roundi(float(choisi.salary) * int(accord.part) / 100.0)
		_ligne_volet(v, 500, "Retour chez eux", _jour(str(accord.get("fin", ""))))
		_ligne_volet(v, 558, "Votre part par semaine", "%s · %d %%" % [_euros(paie), int(accord.part)])
		_ligne_volet(v, 616, "Masse salariale", _masse(f, float(f.masse)))
		if f.get("plafond") != null: _jauge(v, 638, float(f.masse), float(f.plafond))
		return
	var parts: Array = choisi.parts
	var part := int(app.management_ui.market.get("pret_part", 75))
	var durees: Array = f.durees
	var duree := str(app.management_ui.market.get("pret_duree", "8"))
	var rang_part := 2
	var rang_duree := 1
	for i in parts.size():
		if int(parts[i].part) == part: rang_part = i
	for i in durees.size():
		if _duree_cle(durees[i].duree) == duree: rang_duree = i
	part = int(parts[rang_part].part)
	duree = _duree_cle(durees[rang_duree].duree)
	_texte(v, 28, 256, "SALAIRE QUE VOUS PAYEZ", 18, Charte.IVOIRE_2, 800, 400)
	_texte(v, 664, 256, "%s / sem." % _euros(choisi.salary), 18, Charte.IVOIRE_3, 700, 220, HORIZONTAL_ALIGNMENT_RIGHT)
	_choix(v, app, Rect2(28, 274, 636, 96), parts.map(func(p): return int(p.part)), parts.map(func(p): return "%d %%" % int(p.part)), parts.map(func(p): return _euros(p.montant)), rang_part, "pret_part", "PretsPart")
	_texte(v, 28, 418, "DURÉE", 18, Charte.IVOIRE_2, 800, 200)
	_choix(v, app, Rect2(28, 436, 636, 96), durees.map(func(d): return _duree_cle(d.duree)), durees.map(func(d): return "Saison" if str(d.duree) == "saison" else "%d sem." % int(d.duree)), durees.map(func(d): return _jour(str(d.fin))), rang_duree, "pret_duree", "PretsDuree")
	D.line(v, Vector2(28, 566), Vector2(664, 566), Charte.FILET)
	_blesse(v, app, f)
	var ligne_part: Dictionary = parts[rang_part]
	_ligne_volet(v, 752, "Votre part par semaine", _euros(ligne_part.montant), Charte.IVOIRE, "PretsVotrePart")
	var depasse: bool = f.get("plafond") != null and float(ligne_part.masseApres) > float(f.plafond)
	_ligne_volet(v, 802, "Masse salariale après", _masse(f, float(ligne_part.masseApres)), Pieces.ROUGE.lightened(.2) if depasse else Charte.IVOIRE, "PretsMasseApres")
	if f.get("plafond") != null: _jauge(v, 820, float(ligne_part.masseApres), float(f.plafond))
	_ligne_volet(v, 878, "Retour chez eux", _jour(str(durees[rang_duree].fin)))
	_ligne_volet(v, 928, "Prêts de ce club", "%d / %d" % [int(choisi.clubPris), int(quota.get("maxClub", 0))])
	# Une seule zone d'action : le bouton, ou la réponse qui l'a remplacé, ou ce qui empêche la demande.
	var zone := Rect2(28, 960, 636, 86)
	var raison := _non(app, id, part, duree)
	if not raison.is_empty():
		var non := _fond(v, zone, Charte.PANNEAU_3.lerp(Pieces.ROUGE, .22), 14, Pieces.ROUGE, "PretsReponseNon")
		_texte(non, 28, 61, "NON", 48, Pieces.ROUGE.lightened(.2), 800, 130, HORIZONTAL_ALIGNMENT_LEFT, "PretsReponse")
		var t := _texte(non, 164, 36, raison, 21, Charte.IVOIRE, 700, 456, HORIZONTAL_ALIGNMENT_LEFT, "PretsRaison")
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.size = Vector2(456, 70) * C.density
		t.position = Vector2(164, 8) * C.density
		t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		return
	var blocage: Variant = f.get("fermee") if f.get("fermee") != null else ligne_part.get("blocage")
	if blocage != null:
		var motif := _fond(v, zone, Charte.PANNEAU_2, 14, Pieces.ORANGE, "PretsBlocage")
		_texte(motif, 318, 52, str(blocage).trim_suffix("."), 22, Pieces.ORANGE.lightened(.15), 800, 610, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var bouton := Pieces._bouton(v, Rect2(28, 970, 636, 68), "Demander le prêt", _envoyer.bind(app, choisi, int(ligne_part.part), durees[rang_duree].duree if str(durees[rang_duree].duree) == "saison" else int(durees[rang_duree].duree)), "PretsDemander", true, 27)
	bouton.disabled = app.waiting or not frais or not app._live().is_empty()

static func _duree_cle(duree: Variant) -> String:
	return str(duree) if str(duree) == "saison" else str(int(duree))

## Notre blessé au poste (le meilleur d'abord, comme la feuille).
static func _blesse(v: Control, app: Control, f: Dictionary) -> void:
	var blesses: Array = f.get("blesses", [])
	var court := str(_poste(str(f.poste))[1]).to_upper()
	_texte(v, 28, 604, "VOTRE BLESSÉ · " + court if not blesses.is_empty() else court, 18, Charte.IVOIRE_2, 800, 420)
	if blesses.size() > 1: _texte(v, 664, 604, "+ %d" % (blesses.size() - 1), 18, Charte.IVOIRE_3, 800, 100, HORIZONTAL_ALIGNMENT_RIGHT)
	var carte := _fond(v, Rect2(28, 618, 636, 92), Charte.PANNEAU_2, 10, Color.TRANSPARENT, "PretsNotreBlesse")
	if blesses.is_empty():
		_texte(carte, 318, 54, "Aucun blessé à ce poste", 21, Charte.IVOIRE_3, 700, 600, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var moi := {}
	for p: Variant in app.model.get("squad", []):
		if p is Dictionary and str(p.get("id", "")) == str(blesses[0].id): moi = p
	if moi.is_empty(): return
	Pieces._visage(carte, moi, Rect2(12, 10, 72, 72))
	_coupe(carte, 100, 54, Kit.casse(str(moi.name)), 24, 270)
	Notation.pastille_note(carte, 382, 46, Notation.lettre_niveau(app.model, moi, true), 40)
	var texte := "BLESSÉ · %d SEM." % int(blesses[0].injury)
	Pieces._pilule(carte, 624 - Pieces._largeur_pilule(texte), 30, texte, Pieces.ROUGE)
