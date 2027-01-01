extends RefCounted
## Suivi sans personne, ou presque (accord de Léo du 01/01/2027) : une colonne par catégorie avec des joueurs à suivre d'un
## clic (pistes aux postes à renforcer, nos jeunes, nos fins de contrat, le prochain adversaire). Lecture seule : rien n'est
## classé sur une information cachée ; un joueur jamais observé garde son « ? ». L'étoile envoie la même commande que partout.
const C = preload("res://ui/immersive08/components.gd")
const Esp = preload("res://ui/espacements.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Ferme = preload("res://ui/ferme.gd")
const G = preload("res://ui/game_skin.gd")
const B = preload("res://ui/immersive08/recrutement_briques.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Etoile = preload("res://ui/immersive08/etoile_suivi.gd")
const Vides = preload("res://ui/immersive08/recrutement_etats_vides.gd")
const Visuel = preload("res://ui/immersive08/centre_visuel.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Prochain = preload("res://ui/immersive08/prochain_match.gd")
const Visages = preload("res://ui/immersive08/tactics_visages.gd")

## Jeunes : les nôtres jusqu’à cet âge, puis les libres jusqu’à l’autre.
const AGE_JEUNE := 23
const AGE_LIBRE := 21
const TETE := 92.0
const CARTE := 200.0
const ICONES := {"cibles": "search", "jeunes": "school", "a_vendre": "calendar", "adversaires": "shield"}

# ---------------------------------------------------------------- données

## Joueurs à proposer dans une catégorie : [{p, notre, club}], jamais un joueur déjà suivi.
static func joueurs(app: Control, cat: String, garder: Callable) -> Array:
	var out: Array = []
	match cat:
		"cibles":
			for e: Dictionary in Vides.pistes(app, 24): out.append({"p": e.p, "notre": false})
		"jeunes":
			for p: Variant in app.model.get("squad", []):
				if p is Dictionary and not p.get("calledUp", false) and int(p.get("age", 99)) <= AGE_JEUNE: out.append({"p": p, "notre": true})
			_par_niveau(app, out)
			# Les libres déjà montrés en « Cibles » restent là-bas ; les autres par salaire demandé, chiffre affiché.
			var ailleurs: Array = Vides.pistes(app, 24).map(func(e: Dictionary) -> String: return str(e.p.id))
			var libres: Array = (app.model.get("market", []) as Array).filter(func(p: Variant) -> bool:
				return p is Dictionary and p.get("id") != null and bool(p.get("available", false)) and int(p.get("age", 99)) <= AGE_LIBRE and not str(p.id) in ailleurs)
			libres.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				if float(a.get("salary", 0)) != float(b.get("salary", 0)): return float(a.get("salary", 0)) > float(b.get("salary", 0))
				return str(a.get("name", "")) < str(b.get("name", "")))
			for p: Dictionary in libres.slice(0, 24): out.append({"p": p, "notre": false})
		"a_vendre":
			for e: Dictionary in Vides.partants(app, 24): out.append({"p": e.p, "notre": true, "en_vente": e.en_vente})
		"adversaires":
			# Le marché entre clubs range les joueurs d'un club par fin de contrat : aucun ordre de valeur n'est montré.
			var id: Variant = adversaire(app).get("id")
			var liste: Variant = app.model.get("clubLife", {}).get("interclubMarket", {}).get("candidates")
			if id != null and liste is Array:
				for p: Variant in liste:
					if p is Dictionary and p.get("clubId") == id: out.append({"p": p, "notre": false, "adverse": true})
	return out.filter(func(e: Dictionary) -> bool: return not Etoile.suivi(app, str(e.p.get("id", ""))) and garder.call(e.p))

static func _par_niveau(app: Control, liste: Array) -> void:
	var notes := {}
	for e: Dictionary in liste: notes[str(e.p.id)] = int(Notation.lettre_niveau(app.model, e.p, true).bas)
	liste.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if notes[str(a.p.id)] != notes[str(b.p.id)]: return notes[str(a.p.id)] > notes[str(b.p.id)]
		return str(a.p.name) < str(b.p.name))

static func adversaire(app: Control) -> Dictionary:
	var f := Prochain.rencontre(app)
	return Prochain._adverse(app, f) if not f.is_empty() else {}

static func _sous_titre(app: Control, cat: String) -> String:
	match cat:
		"cibles": return "Libres aux postes à renforcer" if Vides.titre_besoins(app) == "Postes à renforcer" else "Libres aux postes à surveiller"
		"jeunes": return "Au club, puis parmi les libres"
		"a_vendre": return "Mis en vente ou en fin de contrat"
	var club := adversaire(app)
	return G.club_name(club) if not club.is_empty() else "Prochain adversaire inconnu"

# ---------------------------------------------------------------- page

## Pose les colonnes dans `zone` : les quatre catégories, ou une seule (`cat`) sur toute la largeur. Rend le nombre de joueurs montrés.
static func construire(app: Control, page: Control, zone: Rect2, cat: String, garder: Callable) -> int:
	var cats: Array = Etoile.CATEGORIES if cat.is_empty() else [cat]
	var total := 0
	var large := (zone.size.x - Esp.BLOC * (cats.size() - 1)) / cats.size()
	# Un joueur montré dans une colonne ne revient pas dans la suivante (un jeune en fin de contrat, par exemple).
	var montres: Array = []
	for i in cats.size():
		var liste := joueurs(app, str(cats[i]), garder).filter(func(e: Dictionary) -> bool: return not str(e.p.id) in montres)
		var n := _colonne(app, page, Rect2(zone.position.x + i * (large + Esp.BLOC), zone.position.y, large, zone.size.y), str(cats[i]), liste)
		for e: Dictionary in liste.slice(0, n): montres.append(str(e.p.id))
		total += n
	return total

static func _colonne(app: Control, page: Control, zone: Rect2, cat: String, liste: Array) -> int:
	var panneau := D.rect(page, zone, Charte.PANNEAU, Charte.RAYON_PANNEAU)
	panneau.name = "SuiviPropositions_" + cat
	panneau.mouse_filter = Control.MOUSE_FILTER_PASS
	var club := adversaire(app) if cat == "adversaires" else {}
	if not club.is_empty(): Prochain._crest(panneau, club, Rect2(20, 20, 54, 54))
	else:
		var icone := C.icon(ICONES[cat], 38, Charte.IVOIRE_2)
		icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panneau.add_child(icone)
		D.place(icone, Rect2(28, 26, 38, 38))
	B.texte(panneau, 88, 44, str(Etoile.NOMS[cat]).to_upper(), 30, Charte.IVOIRE, 800, zone.size.x - 112)
	Visages.serrer(B.texte(panneau, 88, 74, _sous_titre(app, cat), 23, Charte.IVOIRE_2, 600, zone.size.x - 104))
	var par_ligne := maxi(1, int(zone.size.x / 540.0))
	var dispo := zone.size.y - TETE - Esp.BLOC
	var rangs := maxi(1, int((dispo + Esp.CARTE) / (CARTE + Esp.CARTE)))
	var haut := minf(290.0, (dispo - Esp.CARTE * (rangs - 1)) / rangs)
	var large := (zone.size.x - 2 * Esp.BLOC - Esp.CARTE * (par_ligne - 1)) / par_ligne
	if liste.is_empty():
		var centre := TETE + minf(dispo, 420.0) / 2.0
		B.texte(panneau, zone.size.x / 2.0, centre, "☆", 64, Charte.IVOIRE_3, 800, 200, HORIZONTAL_ALIGNMENT_CENTER)
		Visages.serrer(B.texte(panneau, zone.size.x / 2.0, centre + 52, "Personne d’autre à suivre", 27, Charte.IVOIRE_2, 700, zone.size.x - 48, HORIZONTAL_ALIGNMENT_CENTER))
		return 0
	var n := mini(liste.size(), rangs * par_ligne)
	for i in n:
		_carte(app, panneau, Rect2(Esp.BLOC + (i % par_ligne) * (large + Esp.CARTE), TETE + (i / par_ligne) * (haut + Esp.CARTE), large, haut), liste[i], cat)
	return n

static func _carte(app: Control, parent: Control, zone: Rect2, e: Dictionary, cat: String) -> void:
	var p: Dictionary = e.p
	var id := str(p.get("id", ""))
	var noeud := id.replace(":", "_")
	var w := zone.size.x
	var h := zone.size.y
	var ouvrir := func(): load("res://ui/immersive08/transfert_kit.gd").ouvrir_fiche(app, id, "suivi")
	var carte := B.zone_ligne(parent, zone, "SuiviPiste_" + noeud, str(p.get("name", "")) + " · fiche joueur", ouvrir, Charte.PANNEAU_2, Charte.RAYON_CARTE)
	carte.set_meta("player_id", id)
	carte.gui_input.connect(func(ev: InputEvent): if Etoile.touche_y(app, ev, carte, cat): carte.accept_event())
	var cote := minf(h - 48.0, 136.0)
	Visuel.portrait(carte, Rect2(16, (h - cote) / 2.0, cote, cote), p, Charte.VERT_CLAIR if e.notre else Charte.DORE, true)
	var x := cote + 36.0
	var haut := (h - 168.0) / 2.0
	Visages.serrer(B.texte(carte, x, haut + 34, Kit.casse(str(p.get("name", ""))), 31, Charte.IVOIRE, 800, w - x - 84)).name = "SuiviPisteNom"
	if e.notre or Vides.observe(p): Notation.pastille_centree(carte, w - 46, haut + 24, Notation.lettre_niveau(app.model, p, e.notre), 54, "SuiviPisteNiveau")
	else: Notation.pastille_centree(carte, w - 46, haut + 24, {"bas": -1, "haut": -1, "u": 0.0, "conf": "inconnue"}, 54, "SuiviPisteNiveau")
	Visages.serrer(B.texte(carte, x, haut + 68, "%s · %s ans" % [str(p.get("pos", "")), G.n(p.get("age", "—"))], 24, Charte.IVOIRE_2, 600, w - x - 16))
	var info := "Libre · " + G.salary(p.get("salary", 0))
	var teinte := B.VERT
	if e.get("en_vente", false):
		info = "En vente"
		teinte = B.ORANGE
	elif e.notre or e.get("adverse", false):
		info = "Contrat " + G.contract_year(p.get("contractEnd")) if p.get("contractEnd") != null else "Contrat inconnu"
		teinte = B.ORANGE if cat == "a_vendre" else Charte.IVOIRE
	Visages.serrer(B.texte(carte, x, haut + 100, info, 24, teinte, 700, w - x - 16))
	var bouton := B.pilule(carte, Rect2(x, haut + 118, minf(210.0, w - x - 16), 50), "☆  Suivre", "SuiviSuivre_" + noeud, func():
		app.management_ui.suivi.focus_id = id
		app.management_ui.suivi.choisi = id
		Etoile.basculer(app, id, cat), false, 25, Color.TRANSPARENT, Charte.IVOIRE, Charte.IVOIRE_3)
	bouton.accessibility_name = "Suivre : " + str(p.get("name", ""))
	bouton.set_meta("player_id", id)
	if not app.waiting: Ferme.si(bouton, Etoile.bloquee(app, id), Etoile.motif(app), "", Ferme.ICONE)
	Ferme.occupe(bouton, app.waiting)
