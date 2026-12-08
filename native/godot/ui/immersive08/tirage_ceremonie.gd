extends RefCounted
## Tirage au sort en cérémonie (choix de Léo du 08/12/2026 : maquette A pour les coupes continentales, C pour le
## Mondial). Sous-page de la Réception, ouverte depuis son courrier ; ne bloque jamais « Continuer ». Elle ne fait que
## dérouler, boule par boule, les poules que le moteur a déjà tirées (`model.tirages`, native/engine/tirages-projection.cjs).
## État d'affichage seulement (`management_ui.tirage` : id, boules montrées, vitesse) : rien n'est envoyé au moteur.

const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Identity = preload("res://ui/player_identity.gd")

const CLE := "tirage"
const W := 2248.0
const OR := Color("ffd21e")
const BLEU := Color("5fb2ff")
const ROUGE := Color("ff6a5c")
const POULES := [Color("ffd21e"), Color("5fb2ff"), Color("5fdc8c"), Color("ff6a5c"), Color("b99aff"), Color("ffab2e")]
const LIGUES := {"elite": ["Élite FR", Color("5b9bd5")], "prem": ["Élite ANG", Color("e0604f")], "urc": ["Intercont.", Color("4fb3a9")],
	"guest": ["Invité", Color("b99aff")], "accession": ["Accession", Color("64e1e5")]}
const CHAPEAUX := {"tetes": "Têtes de série", "elite": "Élite FR", "prem": "Élite ANG", "urc": "Intercont.", "guest": "Invités"}
## Pause entre deux boules de « Tout tirer » (secondes) : Lent, Normal, Rapide.
const VITESSES := [1.1, 0.55, 0.15]
const NOMS_VITESSES := ["Lent", "Normal", "Rapide"]
const MOIS := ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]

# --- Données ----------------------------------------------------------------------------------------------------

static func ceremonies(model: Dictionary) -> Array:
	var t: Variant = model.get("tirages")
	if not t is Dictionary: return []
	var sortie: Array = []
	for genre: String in ["europe", "mondial"]:
		if t.get(genre) is Array:
			for c: Variant in t[genre]:
				if c is Dictionary and c.get("boules") is Array and not (c.boules as Array).is_empty(): sortie.append(c)
	return sortie

static func par_id(model: Dictionary, id: String) -> Dictionary:
	for c: Dictionary in ceremonies(model):
		if str(c.get("id", "")) == id: return c
	return {}

## Cérémonie d'un courrier du club « tirage » (poules de la coupe où le club est engagé, saison en cours), sinon {}.
static func pour_courrier(model: Dictionary, mail: Dictionary) -> Dictionary:
	if str(mail.get("type", "")) != "tirage": return {}
	var jour := str(mail.get("date", ""))
	for c: Dictionary in ceremonies(model):
		if c.get("genre") == "europe" and bool(c.get("engage", false)) and jour >= str(c.get("depuis", "")): return c
	return {}

## Courriers de la Réception portés par une cérémonie : le Mondial, et la coupe où le club est engagé quand le moteur
## n'a pas envoyé (ou plus gardé) son courrier « tirage » de la saison (plafond de courriers du jour, poules déjà
## mémorisées : club-mail.cjs). Lecture seule, présents tant que la cérémonie est servie, jamais en double.
static func courriers(model: Dictionary) -> Array[Dictionary]:
	var sortie: Array[Dictionary] = []
	var couvertes := {}
	for mail: Variant in load("res://ui/club_mail.gd").mails(model):
		if mail is Dictionary:
			var c := pour_courrier(model, mail)
			if not c.is_empty(): couvertes[str(c.id)] = true
	for c: Dictionary in ceremonies(model):
		if c.get("genre") == "europe":
			if not bool(c.get("engage", false)) or couvertes.has(str(c.id)): continue
			sortie.append({"id": "tirage:" + str(c.id), "subject": "Tirage · %s" % str(c.nom),
				"text": "Les %d poules de la saison %d-%d sont connues." % [(c.poules as Array).size(), int(c.annee), int(c.annee) + 1],
				"category": "Compétitions", "route": "Calendrier", "position": 300000, "jour": str(c.depuis), "tirage": c})
			continue
		if c.get("genre") != "mondial": continue
		sortie.append({"id": "tirage:" + str(c.id), "subject": "Tirage · %s %d" % [str(c.nom), int(c.annee)],
			"text": "Les six poules du %s %d sont connues." % [str(c.nom), int(c.annee)], "category": "Compétitions",
			"route": "Calendrier", "position": 300000 + int(c.annee), "jour": str(c.depuis), "tirage": c})
	return sortie

static func etat(app: Control) -> Dictionary:
	var e: Variant = app.management_ui.get(CLE)
	return e if e is Dictionary else {}

## Cérémonie ouverte (et toujours servie par le moteur), sinon {}.
static func ouverte(app: Control) -> Dictionary:
	var e := etat(app)
	if e.is_empty() or app.route != "Réception": return {}
	return par_id(app.model, str(e.get("id", "")))

static func ouvrir(app: Control, id: String) -> void:
	if par_id(app.model, id).is_empty(): return
	app.management_ui[CLE] = {"id": id, "n": 0, "vitesse": 1, "auto": false, "jeton": 0}
	app._navigate("Réception", true, true)

static func fermer(app: Control) -> void:
	app.management_ui.erase(CLE)
	app._navigate("Réception", true, true)

# --- Commandes de la cérémonie -----------------------------------------------------------------------------------

static func suivante(app: Control) -> void:
	var e := etat(app)
	var c := ouverte(app)
	if c.is_empty(): return
	e.auto = false
	e.jeton = int(e.get("jeton", 0)) + 1
	e.n = mini(int(e.get("n", 0)) + 1, (c.boules as Array).size())
	_rafraichir(app)

## « Tout tirer » : les boules tombent une à une à la vitesse choisie ; un second clic pose tout de suite le reste.
static func tout(app: Control) -> void:
	var e := etat(app)
	var c := ouverte(app)
	if c.is_empty(): return
	e.jeton = int(e.get("jeton", 0)) + 1
	if bool(e.get("auto", false)):
		e.auto = false
		e.n = (c.boules as Array).size()
		_rafraichir(app)
		return
	e.auto = true
	_pas(app, int(e.jeton))

static func _pas(app: Control, jeton: int) -> void:
	var e := etat(app)
	var c := ouverte(app)
	if c.is_empty() or int(e.get("jeton", -1)) != jeton or not bool(e.get("auto", false)): return
	var total := (c.boules as Array).size()
	e.n = mini(int(e.get("n", 0)) + 1, total)
	if int(e.n) >= total: e.auto = false
	_rafraichir(app)
	if bool(e.auto) and app.is_inside_tree():
		app.get_tree().create_timer(VITESSES[clampi(int(e.get("vitesse", 1)), 0, 2)]).timeout.connect(_pas.bind(app, jeton))

static func revoir(app: Control) -> void:
	var e := etat(app)
	e.n = 0
	e.auto = false
	e.jeton = int(e.get("jeton", 0)) + 1
	_rafraichir(app)

static func vitesse(app: Control, v: int) -> void:
	etat(app).vitesse = clampi(v, 0, 2)
	_rafraichir(app)

## Redessine la page et les chiffres de l'en-tête sur place (pas de reconstruction de toute la coque à chaque boule).
static func _rafraichir(app: Control) -> void:
	var page := instance_from_id(int(app.get_meta("tirage_page", 0))) as Control if app.has_meta("tirage_page") else null
	var entete := instance_from_id(int(app.get_meta("tirage_entete", 0))) as Control if app.has_meta("tirage_entete") else null
	if page == null or not page.is_inside_tree() or entete == null or not entete.is_inside_tree():
		app._render(false)
		return
	var c := ouverte(app)
	if c.is_empty(): return
	# Le bouton cliqué fait partie de la page : retiré puis libéré plus tard, jamais pendant son propre signal.
	for parent: Control in [page, entete]:
		for n: Node in parent.get_children():
			parent.remove_child(n)
			n.queue_free()
	_dessiner(app, page, c, _hauteur(app))
	_chiffres(app, entete, c)

# --- Page ----------------------------------------------------------------------------------------------------------

static func _hauteur(app: Control) -> float:
	var Reception: Script = load("res://ui/immersive08/reception_canvas.gd")
	return Reception._height(Reception._state(app))

static func build(app: Control) -> Control:
	var page := Control.new()
	page.name = "TirageCeremonie"
	var h := _hauteur(app)
	page.custom_minimum_size = Vector2(W, h) * C.density
	C.fill(page, true)
	page.mouse_filter = Control.MOUSE_FILTER_PASS
	var c := ouverte(app)
	if not c.is_empty(): _dessiner(app, page, c, h)
	app.set_meta("tirage_page", page.get_instance_id())
	load("res://ui/immersive08/reception_canvas.gd")._fit.call_deferred(app, page)
	return page

static func _dessiner(app: Control, page: Control, c: Dictionary, h: float) -> void:
	if c.get("genre") == "mondial": _mondial(app, page, c, h)
	else: _europe(app, page, c, h)

## Poules après `n` boules, et poule de chaque équipe tirée.
static func _situation(c: Dictionary, n: int) -> Array:
	var poules: Array = []
	for i in (c.poules as Array).size(): poules.append([])
	var tire := {}
	for i in mini(n, (c.boules as Array).size()):
		var b: Dictionary = c.boules[i]
		(poules[int(b.poule)] as Array).append(b.equipe)
		tire[cle(b.equipe)] = int(b.poule)
	return [poules, tire]

static func lettre(p: int) -> String: return "ABCDEF"[clampi(p, 0, 5)]

## Identifiant d'équipe en texte : les nombres du JSON arrivent en flottants (40.0 -> « 40 »).
static func cle(v: Variant) -> String: return str(int(v)) if v is float or v is int else str(v)

# --- En-tête (titre, pastilles, chiffres) -------------------------------------------------------------------------

static func heading(row: Control, app: Control) -> Label:
	var c := ouverte(app)
	var titre := D.text(row, -1, 58, "TIRAGE · " + str(c.get("nom", "")).to_upper(), 50, Charte.IVOIRE, 800, 1320)
	titre.add_theme_font_override("font", Charte.TITRE_FICHE)
	titre.name = "TirageTitre"
	var x := 0.0
	var mondial: bool = c.get("genre") == "mondial"
	var equipes := (c.boules as Array).size()
	var poules := (c.poules as Array).size()
	x += _pilule(row, x, 92, "%d %s" % [equipes, "nations" if mondial else "clubs"], Color("f7d35a") if mondial else Color("7fbf7a"), "TiragePastilleEquipes") + 8
	x += _pilule(row, x, 92, "%d poules de %d" % [poules, int(c.get("taille", 0))], Charte.IVOIRE_2, "TiragePastillePoules") + 8
	if mondial:
		x += _pilule(row, x, 92, str(int(c.annee)), Charte.IVOIRE_2, "TiragePastilleAnnee") + 8
		if c.get("hote") is String: x += _pilule(row, x, 92, "Hôte en poule A", Charte.IVOIRE_2, "TiragePastilleHote", _drapeau_nation(c, str(c.hote))) + 8
	elif c.get("premier") is String and str(c.premier).length() >= 10:
		x += _pilule(row, x, 92, "1er tour · %d %s" % [int(str(c.premier).substr(8, 2)), MOIS[clampi(int(str(c.premier).substr(5, 2)) - 1, 0, 11)]], Charte.IVOIRE_2, "TiragePastillePremier") + 8
	var chiffres := Control.new()
	chiffres.name = "TirageChiffres"
	chiffres.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(chiffres)
	D.place(chiffres, Rect2(0, 0, W, 112))
	app.set_meta("tirage_entete", chiffres.get_instance_id())
	_chiffres(app, chiffres, c)
	return titre

static func _chiffres(app: Control, parent: Control, c: Dictionary) -> void:
	var e := etat(app)
	var n := int(e.get("n", 0))
	var total := (c.boules as Array).size()
	var b: Dictionary = c.boules[n - 1] if n > 0 else {}
	var tuiles: Array = [["Boule", str(n), "/ %d" % total, OR, "TirageBoule"]]
	if c.get("genre") == "mondial":
		tuiles.append(["Bande", str(int(b.chapeau) + 1) if not b.is_empty() else "—", "/ %d" % (c.chapeaux as Array).size(), BLEU, "TirageBande"])
		var suivie := nation_suivie(app.model, c)
		if not suivie.is_empty():
			var t: Dictionary = _situation(c, n)[1]
			tuiles.append([_nom_nation(c, suivie), lettre(int(t[suivie])) if t.has(suivie) else "—", "", BLEU, "TirageSuivie"])
	else:
		tuiles.append(["Chapeau", str(int(b.chapeau) + 1) if not b.is_empty() else "—", "/ %d" % (c.chapeaux as Array).size(), BLEU, "TirageChapeau"])
		var club := str(int(app.model.get("club", {}).get("id", -1)))
		if bool(c.get("engage", false)):
			var t: Dictionary = _situation(c, n)[1]
			tuiles.append(["Votre poule", lettre(int(t[club])) if t.has(club) else "—", "", ROUGE, "TirageVotrePoule"])
		tuiles.append(["Restant", str(total - n), "", Charte.IVOIRE, "TirageRestant"])
	var l := 200.0
	var x := W - tuiles.size() * l - (tuiles.size() - 1) * 10.0
	for t: Array in tuiles:
		var fond := D.rect(parent, Rect2(x, 6, l, 100), Charte.PANNEAU, 12)
		fond.name = str(t[4])
		D.text(fond, 18, 30, str(t[0]).to_upper(), 16, Charte.IVOIRE_2, 700, l - 30).name = "Legende"
		var v := D.text(fond, 18, 86, str(t[1]), 46, t[3], 800, R.largeur(str(t[1]), 46, 800) + 6)
		v.add_theme_font_override("font", Charte.TITRE_EXTRA)
		v.name = "Valeur"
		if not str(t[2]).is_empty():
			D.text(fond, 26 + R.largeur(str(t[1]), 46, 800), 84, str(t[2]), 22, Charte.IVOIRE_2, 600, 80).name = "Sur"
		x += l + 10

# --- Maquette A : coupes continentales -----------------------------------------------------------------------------

static func _europe(app: Control, page: Control, c: Dictionary, h: float) -> void:
	var e := etat(app)
	var n := int(e.get("n", 0))
	var total := (c.boules as Array).size()
	var sit := _situation(c, n)
	var poules: Array = sit[0]
	var tire: Dictionary = sit[1]
	var cur: Dictionary = c.boules[n - 1] if n > 0 else {}
	var club_id := str(int(app.model.get("club", {}).get("id", -1)))
	var clubs := _clubs(app)
	# Urne : chapeaux et clubs.
	var urne := D.rect(page, Rect2(0, 0, 711, h), Charte.PANNEAU, 14)
	urne.name = "TirageUrne"
	urne.clip_contents = true
	var lignes := 0
	for ch: Array in c.chapeaux: lignes += ch.size()
	var unite := minf(54.0, (h - 8.0) / (lignes + (c.chapeaux as Array).size() * 1.07))
	var y := 4.0
	var noms: Array = c.get("chapeauxNoms", [])
	for i in (c.chapeaux as Array).size():
		var ch: Array = c.chapeaux[i]
		var tete := D.rect(urne, Rect2(0, y, 711, unite * 1.07), Charte.BANDEAU_ENTETE)
		tete.name = "TirageChapeau%d" % i
		var bas := unite * 1.07 / 2.0 + 6.5
		D.text(tete, 18, bas, "CHAPEAU %d" % (i + 1), 17, Charte.IVOIRE, 800, 130)
		D.text(tete, 150, bas, str(CHAPEAUX.get(str(noms[i]) if i < noms.size() else "", "")).to_upper(), 16, Charte.IVOIRE_2, 700, 300)
		D.text(tete, 693, bas, "%d/%d" % [ch.filter(func(id: Variant) -> bool: return tire.has(cle(id))).size(), ch.size()], 16, Charte.IVOIRE_2, 700, 80, HORIZONTAL_ALIGNMENT_RIGHT)
		y += unite * 1.07
		for k in ch.size():
			var id := cle(ch[k])
			var en_cours := not cur.is_empty() and cle(cur.equipe) == id
			var fond_couleur := Color("2b2a17") if en_cours else (Color("111e20") if k % 2 else Charte.PANNEAU)
			var ligne := D.rect(urne, Rect2(0, y, 711, unite), fond_couleur)
			ligne.name = "TirageUrne_" + id
			var bord := OR if en_cours else (Charte.CLUB_TRAIT if id == club_id else Color.TRANSPARENT)
			if bord != Color.TRANSPARENT: D.rect(ligne, Rect2(0, 0, 4, unite), bord)
			var club: Dictionary = clubs.get(id, {})
			var cote := unite * .7
			_blason(ligne, club, Rect2(18, (unite - cote) / 2.0, cote, cote))
			var drapeau := _drapeau_club(club)
			var xn := 18.0 + cote + 10.0
			if drapeau != null:
				_image(ligne, drapeau, Rect2(xn, (unite - cote * .68) / 2.0, cote, cote * .68))
				xn += cote + 10.0
			D.text(ligne, xn, unite / 2.0 + 8.0, _nom_club(club, id), 22, Charte.IVOIRE, 700, 520 - xn)
			if tire.has(id): _pilule_droite(ligne, 693, unite / 2.0, "Poule " + lettre(int(tire[id])), POULES[int(tire[id])], en_cours)
			if tire.has(id) and not en_cours: ligne.modulate.a = .45
			y += unite
	# Boule tirée.
	var haut := h * 0.786
	var boite := D.rect(page, Rect2(733, 0, 492, haut), Charte.PANNEAU, 14, OR)
	(boite.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(1, C.px(2.5)))
	boite.name = "TirageBouleTiree"
	D.text(boite, 246, 50, "BOULE %d" % maxi(1, n if n > 0 else 1), 17, Charte.IVOIRE_2, 800, 400, HORIZONTAL_ALIGNMENT_CENTER).name = "TirageBouleNumero"
	var r := minf(100.0, haut * 0.115)
	var cy := 70.0 + r
	var balle := _boule(boite, Vector2(246, cy), r)
	if cur.is_empty():
		var q := D.text(balle, r, r + 30, "?", 84, Charte.PANNEAU, 800, 2 * r, HORIZONTAL_ALIGNMENT_CENTER)
		q.add_theme_font_override("font", Charte.TITRE_EXTRA)
	else:
		var club: Dictionary = clubs.get(cle(cur.equipe), {})
		_blason(balle, club, Rect2(r * .45, r * .45, r * 1.1, r * 1.1))
		var nom := D.text(boite, 246, cy + r + 70, _nom_club(club, cle(cur.equipe)).to_upper(), 44, Charte.IVOIRE, 400, 460, HORIZONTAL_ALIGNMENT_CENTER)
		nom.add_theme_font_override("font", Charte.TITRE_FICHE)
		nom.name = "TirageBouleNom"
		D.fit_title(nom, 460, 120, 2, 26)
		nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var ligue := str(c.get("ligues", {}).get(cle(cur.equipe), ""))
		var info: Array = LIGUES.get(ligue, ["", Charte.IVOIRE_2])
		var yl := cy + r + 116
		var drapeau := _drapeau_club(club)
		var lp := R.largeur(str(info[0]).to_upper(), 17, 800) + 24.0
		var xl := 246.0 - (lp + (52.0 if drapeau != null else 0.0)) / 2.0
		if drapeau != null:
			_image(boite, drapeau, Rect2(xl, yl - 14, 40, 28))
			xl += 52
		if not str(info[0]).is_empty(): _pilule(boite, xl, yl, str(info[0]), info[1])
		var poule := int(cur.poule)
		var fleche := D.text(boite, 246, yl + 110, "→ Poule " + lettre(poule), 60, OR, 800, 460, HORIZONTAL_ALIGNMENT_CENTER)
		fleche.add_theme_font_override("font", Charte.TITRE_EXTRA)
		fleche.name = "TirageBoulePoule"
		# Poules écartées par une règle (deux clubs du même championnat, même bouclier) au moment de la boule.
		var pastilles: Array = []
		for ec: Dictionary in cur.get("ecartees", []):
			var motif := str(ec.get("motif", ""))
			var texte := lettre(int(ec.poule)) + " · " + (str(LIGUES.get(str(ec.get("ligue", "")), [""])[0]) + " ×%d" % int(ec.get("max", 2)) if motif == "ligue" else "Bouclier")
			pastilles.append(texte)
		var yp := yl + 170
		var xp := 24.0
		for i in pastilles.size():
			var lw := R.largeur(str(pastilles[i]).to_upper(), 16, 800) + 44.0
			if xp + lw > 468.0:
				xp = 24.0
				yp += 40
			if yp > haut - 20: break
			_pilule(boite, xp, yp, "✕ " + str(pastilles[i]), ROUGE, "TirageEcartee%d" % i, null, 16)
			xp += lw + 8
	# Commandes.
	var bas_y := haut + 16
	var commandes := D.rect(page, Rect2(733, bas_y, 492, h - bas_y), Charte.PANNEAU, 14)
	commandes.name = "TirageCommandes"
	var hc := h - bas_y
	var fini := n >= total
	var principal := D.button(commandes, Rect2(24, hc * .1, 444, hc * .3), "Revoir le tirage" if fini else "Boule suivante", revoir.bind(app) if fini else suivante.bind(app), true, "", false, app.accent, "TirageBouleSuivante")
	principal.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var tous := D.button(commandes, Rect2(24, hc * .45, 444, hc * .24), "Tout tirer", tout.bind(app), false, "", false, app.accent, "TirageToutTirer")
	tous.alignment = HORIZONTAL_ALIGNMENT_CENTER
	tous.disabled = fini
	_vitesses(app, commandes, Rect2(96, hc * .76, 300, hc * .18))
	# Poules.
	var ph := (h - 16.0) / 2.0
	for p in poules.size():
		var zone := Rect2(1248 + (p % 2) * 506, floorf(p / 2.0) * (ph + 16), 486, ph)
		_poule_europe(app, page, c, p, poules[p], zone, cur, club_id, clubs)

static func _poule_europe(app: Control, page: Control, c: Dictionary, p: int, equipes: Array, zone: Rect2, cur: Dictionary, club_id: String, clubs: Dictionary) -> void:
	var cadre := D.rect(page, zone, Charte.PANNEAU, 14)
	cadre.name = "TiragePoule" + lettre(p)
	cadre.clip_contents = true
	var taille := int(c.get("taille", 6))
	var hh := zone.size.y * .105
	D.rect(cadre, Rect2(0, 0, zone.size.x, hh), Charte.PANNEAU.lerp(POULES[p], .22))
	var t := D.text(cadre, 18, hh / 2.0 + 12, "POULE " + lettre(p), 32, POULES[p], 800, 300)
	t.add_theme_font_override("font", Charte.TITRE_EXTRA)
	D.text(cadre, zone.size.x - 18, hh / 2.0 + 7, "%d/%d" % [equipes.size(), taille], 16, Charte.IVOIRE_2, 700, 80, HORIZONTAL_ALIGNMENT_RIGHT).name = "TiragePoule%sCompte" % lettre(p)
	var rh := (zone.size.y - hh) / taille
	for k in taille:
		var y := hh + k * rh
		var fond := D.rect(cadre, Rect2(0, y, zone.size.x, rh), Color("111e20") if k % 2 else Charte.PANNEAU)
		if k >= equipes.size():
			D.rect(fond, Rect2(18, rh * .18, zone.size.x - 36, rh * .64), Color.TRANSPARENT, 9, Color("2f4246"))
			continue
		var id := cle(equipes[k])
		var club: Dictionary = clubs.get(id, {})
		fond.name = "TiragePoule%s_%s" % [lettre(p), id]
		if id == club_id:
			fond.add_theme_stylebox_override("panel", C.box(Color("2a1618"), Color.TRANSPARENT, 0, 0))
			D.rect(fond, Rect2(0, 0, 4, rh), Charte.CLUB_TRAIT)
		var vient := not cur.is_empty() and cle(cur.equipe) == id
		if vient:
			var halo := D.rect(fond, Rect2(6, 4, zone.size.x - 12, rh - 8), Color(OR, .14), 9, OR)
			halo.name = "TirageArrivee"
		var cote := minf(40.0, rh * .55)
		_blason(fond, club, Rect2(18, (rh - cote) / 2.0, cote, cote))
		var ligue := str(c.get("ligues", {}).get(id, ""))
		var info: Array = LIGUES.get(ligue, ["", Charte.IVOIRE_2])
		var lp := R.largeur(str(info[0]).to_upper(), 16, 800) + 24.0 if not str(info[0]).is_empty() else 0.0
		D.text(fond, 18 + cote + 12, rh / 2.0 + 8, _nom_club(club, id), 23, Charte.IVOIRE, 700, zone.size.x - 18 - cote - 12 - lp - 30)
		if lp > 0: _pilule_droite(fond, zone.size.x - 18, rh / 2.0, str(info[0]), info[1], false, 16)

static func _vitesses(app: Control, parent: Control, zone: Rect2) -> void:
	var fond := D.rect(parent, zone, Charte.PANNEAU_3, 999)
	fond.name = "TirageVitesses"
	fond.mouse_filter = Control.MOUSE_FILTER_PASS
	var choisie := int(etat(app).get("vitesse", 1))
	var l := zone.size.x / 3.0
	for i in 3:
		var case := D.rect(fond, Rect2(i * l + 3, 3, l - 6, zone.size.y - 6), Charte.IVOIRE if i == choisie else Color.TRANSPARENT, 999)
		case.name = "TirageVitesse%d" % i
		D.text(case, (l - 6) / 2.0, (zone.size.y - 6) / 2.0 + 7, NOMS_VITESSES[i].to_upper(), 18, Charte.PANNEAU if i == choisie else Charte.IVOIRE_2, 800, l - 10, HORIZONTAL_ALIGNMENT_CENTER)
		R.cliquable(case, vitesse.bind(app, i), "TirageVitesseBouton%d" % i, NOMS_VITESSES[i])

# --- Maquette C : Mondial -----------------------------------------------------------------------------------------

static func _mondial(app: Control, page: Control, c: Dictionary, h: float) -> void:
	var e := etat(app)
	var n := int(e.get("n", 0))
	var total := (c.boules as Array).size()
	var sit := _situation(c, n)
	var poules: Array = sit[0]
	var tire: Dictionary = sit[1]
	var cur: Dictionary = c.boules[n - 1] if n > 0 else {}
	var suivie := nation_suivie(app.model, c)
	# Bandes.
	var liste := D.rect(page, Rect2(0, 0, 575, h), Charte.PANNEAU, 14)
	liste.name = "TirageBandes"
	liste.clip_contents = true
	var unite := minf(54.0, (h - 8.0) / (total + (c.chapeaux as Array).size() * 0.97))
	var y := 4.0
	var rang := 0
	for i in (c.chapeaux as Array).size():
		var ch: Array = c.chapeaux[i]
		var tete := D.rect(liste, Rect2(0, y, 575, unite * .97), Charte.BANDEAU_ENTETE)
		tete.name = "TirageBande%d" % i
		D.text(tete, 18, unite * .97 / 2.0 + 6.5, "BANDE %d" % (i + 1), 17, Charte.IVOIRE, 800, 120)
		D.text(tete, 130, unite * .97 / 2.0 + 6.5, "%de – %de" % [rang + 1, rang + ch.size()], 16, Charte.IVOIRE_2, 700, 200)
		y += unite * .97
		for k in ch.size():
			var id := cle(ch[k])
			rang += 1
			var en_cours := not cur.is_empty() and cle(cur.equipe) == id
			var ligne := D.rect(liste, Rect2(0, y, 575, unite), Color("2b2a17") if en_cours else (Color("111e20") if k % 2 else Charte.PANNEAU))
			ligne.name = "TirageBandes_" + id
			var bord := OR if en_cours else (BLEU if id == suivie else Color.TRANSPARENT)
			if bord != Color.TRANSPARENT: D.rect(ligne, Rect2(0, 0, 4, unite), bord)
			D.text(ligne, 18, unite / 2.0 + 7, str(rang), 19, Charte.IVOIRE_2, 800, 34)
			var dw := unite * .72
			var drapeau := _drapeau_nation(c, id)
			if drapeau != null: _image(ligne, drapeau, Rect2(58, (unite - dw * .68) / 2.0, dw, dw * .68))
			D.text(ligne, 58 + dw + 12, unite / 2.0 + 8, _nom_nation(c, id), 23, Charte.IVOIRE, 700, 300)
			if tire.has(id): _pilule_droite(ligne, 557, unite / 2.0, "Poule " + lettre(int(tire[id])), POULES[int(tire[id])], en_cours)
			if tire.has(id) and not en_cours: ligne.modulate.a = .45
			y += unite
	# Bandeau de la boule.
	var bh := h * .167
	var bandeau := D.rect(page, Rect2(596, 0, W - 596, bh), Charte.PANNEAU, 14, OR)
	(bandeau.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(1, C.px(2.5)))
	bandeau.name = "TirageBouleTiree"
	var r := bh * .37
	var balle := _boule(bandeau, Vector2(40 + r, bh / 2.0), r)
	if cur.is_empty():
		var q := D.text(balle, r, r + 26, "?", 70, Charte.PANNEAU, 800, 2 * r, HORIZONTAL_ALIGNMENT_CENTER)
		q.add_theme_font_override("font", Charte.TITRE_EXTRA)
	else:
		var drapeau := _drapeau_nation(c, cle(cur.equipe))
		if drapeau != null: _image(balle, drapeau, Rect2(r * .42, r * .62, r * 1.16, r * .78))
	var xt := 40 + 2 * r + 30
	D.text(bandeau, xt, bh * .32, ("BOULE %d · BANDE %d" % [n, int(cur.chapeau) + 1]) if not cur.is_empty() else "BOULE 1", 17, Charte.IVOIRE_2, 800, 500).name = "TirageBouleNumero"
	if not cur.is_empty():
		var nom := D.text(bandeau, xt, bh * .78, _nom_nation(c, cle(cur.equipe)).to_upper(), 64, Charte.IVOIRE, 400, 620)
		nom.add_theme_font_override("font", Charte.TITRE_FICHE)
		nom.name = "TirageBouleNom"
		var poule := int(cur.poule)
		var fleche := D.text(bandeau, 1400 - 596 + 40, bh / 2.0 + 26, "→ Poule " + lettre(poule), 74, POULES[poule], 800, 420)
		fleche.add_theme_font_override("font", Charte.TITRE_EXTRA)
		fleche.name = "TirageBoulePoule"
	var fini := n >= total
	var bw := 300.0
	var bx := W - 596 - bw - 30
	var principal := D.button(bandeau, Rect2(bx, bh * .14, bw, bh * .36), "Revoir le tirage" if fini else "Boule suivante", revoir.bind(app) if fini else suivante.bind(app), true, "", false, app.accent, "TirageBouleSuivante")
	principal.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var tous := D.button(bandeau, Rect2(bx, bh * .56, bw, bh * .3), "Tout tirer", tout.bind(app), false, "", false, app.accent, "TirageToutTirer")
	tous.alignment = HORIZONTAL_ALIGNMENT_CENTER
	tous.disabled = fini
	# Poules.
	var top := bh + 16
	var ph := (h - top - 16) / 2.0
	var pw := (W - 596 - 2 * 16) / 3.0
	for p in poules.size():
		var zone := Rect2(596 + (p % 3) * (pw + 16), top + floorf(p / 3.0) * (ph + 16), pw, ph)
		_poule_mondial(page, c, p, poules[p], zone, cur, suivie)

static func _poule_mondial(page: Control, c: Dictionary, p: int, equipes: Array, zone: Rect2, cur: Dictionary, suivie: String) -> void:
	var cadre := D.rect(page, zone, Charte.PANNEAU, 14)
	cadre.name = "TiragePoule" + lettre(p)
	cadre.clip_contents = true
	var taille := int(c.get("taille", 4))
	var hh := zone.size.y * .13
	D.rect(cadre, Rect2(0, 0, zone.size.x, hh), Charte.PANNEAU.lerp(POULES[p], .24))
	var t := D.text(cadre, 18, hh / 2.0 + 13, "POULE " + lettre(p), 34, POULES[p], 800, 300)
	t.add_theme_font_override("font", Charte.TITRE_EXTRA)
	D.text(cadre, zone.size.x - 18, hh / 2.0 + 7, "%d/%d" % [equipes.size(), taille], 16, Charte.IVOIRE_2, 700, 80, HORIZONTAL_ALIGNMENT_RIGHT).name = "TiragePoule%sCompte" % lettre(p)
	var rh := (zone.size.y - hh) / taille
	for k in taille:
		var y := hh + k * rh
		var fond := D.rect(cadre, Rect2(0, y, zone.size.x, rh), Color("111e20") if k % 2 else Charte.PANNEAU)
		var id := cle(equipes[k]) if k < equipes.size() else ""
		var bande := k
		if not id.is_empty():
			for i in (c.chapeaux as Array).size():
				if (c.chapeaux[i] as Array).has(id): bande = i
		D.text(fond, 18, rh / 2.0 + 6, "BANDE %d" % (bande + 1), 15, Charte.IVOIRE_2, 700, 90)
		if id.is_empty():
			D.rect(fond, Rect2(112, rh * .18, zone.size.x - 130, rh * .64), Color.TRANSPARENT, 9, Color("2f4246"))
			continue
		fond.name = "TiragePoule%s_%s" % [lettre(p), id]
		if id == suivie:
			fond.add_theme_stylebox_override("panel", C.box(Color("13263a"), Color.TRANSPARENT, 0, 0))
			D.rect(fond, Rect2(0, 0, 4, rh), BLEU)
		if not cur.is_empty() and cle(cur.equipe) == id:
			D.rect(fond, Rect2(6, 4, zone.size.x - 12, rh - 8), Color(OR, .14), 9, OR).name = "TirageArrivee"
		var dw := minf(52.0, rh * .62)
		var drapeau := _drapeau_nation(c, id)
		if drapeau != null: _image(fond, drapeau, Rect2(112, (rh - dw * .7) / 2.0, dw, dw * .7))
		var hote := c.get("hote") is String and str(c.hote) == id
		D.text(fond, 112 + dw + 14, rh / 2.0 + 10, _nom_nation(c, id), 28, Charte.IVOIRE, 700, zone.size.x - 112 - dw - 14 - (100 if hote else 18))
		if hote: _pilule_droite(fond, zone.size.x - 16, rh / 2.0, "Hôte", Color("f7d35a"), true, 16)

# --- Petites briques ------------------------------------------------------------------------------------------------

static func _pilule(parent: Control, x: float, centre: float, texte: String, couleur: Color, id: String = "", drapeau: Texture2D = null, taille: int = 17) -> float:
	var mot := texte.to_upper()
	var dl := 30.0 if drapeau != null else 0.0
	var w := R.largeur(mot, taille, 800) + 24.0 + dl
	var hp := float(taille) * 1.75
	var fond := D.rect(parent, Rect2(x, centre - hp / 2.0, w, hp), Color(couleur, .16), 6)
	fond.name = id if not id.is_empty() else "TiragePastille"
	if drapeau != null: _image(fond, drapeau, Rect2(10, (hp - 16) / 2.0, 24, 16))
	D.text(fond, 12 + dl, hp / 2.0 + taille * .36, mot, taille, couleur, 800, w - 20 - dl)
	return w

static func _pilule_droite(parent: Control, droite: float, centre: float, texte: String, couleur: Color, plein: bool = false, taille: int = 17) -> void:
	var mot := texte.to_upper()
	var w := R.largeur(mot, taille, 800) + 24.0
	var hp := float(taille) * 1.75
	var fond := D.rect(parent, Rect2(droite - w, centre - hp / 2.0, w, hp), couleur if plein else Color(couleur, .16), 6)
	D.text(fond, 12, hp / 2.0 + taille * .36, mot, taille, Charte.PANNEAU if plein else couleur, 800, w - 20)

static func _boule(parent: Control, centre: Vector2, r: float) -> Panel:
	var b := D.rect(parent, Rect2(centre - Vector2(r, r), Vector2(2 * r, 2 * r)), OR, 999)
	b.name = "TirageBalle"
	D.rect(b, Rect2(r * .3, r * .18, r * .9, r * .7), Color(1, 1, 1, .32), 999)
	return b

static func _image(parent: Control, texture: Texture2D, zone: Rect2) -> void:
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	D.place(image, zone)

static func _blason(parent: Control, club: Dictionary, zone: Rect2) -> void:
	if club.is_empty(): return
	var blason := G.crest(club, C.px(zone.size.x))
	blason.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(blason)
	D.place(blason, zone)

## Clubs connus du modèle (classements des championnats et des coupes), par identifiant.
static func _clubs(app: Control) -> Dictionary:
	var sortie := {}
	var sources: Array = []
	for ligue: Variant in app.model.get("leagues", []):
		if ligue is Dictionary: sources.append_array(ligue.get("rows", []))
	sources.append_array(app.model.get("league", []))
	for club: Variant in sources:
		if club is Dictionary and club.has("id") and not sortie.has(str(int(club.id))): sortie[str(int(club.id))] = club
	return sortie

static func _nom_club(club: Dictionary, id: String) -> String:
	return G.club_name(club) if not club.is_empty() else id

static func _drapeau_club(club: Dictionary) -> Texture2D:
	var source: Dictionary = club.get("presentation", {}) if club.get("presentation") is Dictionary else club
	var pays := str(source.get("country", "")).to_lower()
	if pays == "gb":
		var bouclier := str(source.get("shield", ""))
		pays = "gb-wls" if bouclier == "wales" else "gb-sct" if bouclier == "scotland-italy" else "gb-eng"
	return Identity.flag_texture(pays) if not pays.is_empty() else null

static func _nom_nation(c: Dictionary, id: String) -> String:
	var e: Variant = c.get("equipes", {}).get(id)
	return str(e.get("nom", id)) if e is Dictionary else id

static func _drapeau_nation(c: Dictionary, id: String) -> Texture2D:
	var e: Variant = c.get("equipes", {}).get(id)
	return Identity.flag_texture(str(e.get("drapeau", ""))) if e is Dictionary and e.get("drapeau") is String else null

## Nation suivie au Mondial : celle du sélectionneur, sinon celle du pays du club (si elle est au Mondial).
const NATION_DU_PAYS := {"FR": "FRA", "IE": "IRE", "ZA": "RSA", "IT": "ITA", "GE": "GEO"}
static func nation_suivie(model: Dictionary, c: Dictionary) -> String:
	var equipes: Dictionary = c.get("equipes", {})
	var international: Variant = model.get("international")
	if international is Dictionary and international.get("role") == "nation":
		var geree: Variant = load("res://ui/international_view.gd").managed_team(model).get("id")
		if geree is String and equipes.has(geree): return geree
	var club: Variant = model.get("club")
	var source: Dictionary = {}
	if club is Dictionary: source = club.get("presentation", club) if club.get("presentation") is Dictionary else club
	var pays := str(source.get("country", ""))
	var nation := str(NATION_DU_PAYS.get(pays, ""))
	if pays == "GB":
		var bouclier := str(source.get("shield", ""))
		nation = "WAL" if bouclier == "wales" else "SCO" if bouclier == "scotland-italy" else "ENG"
	return nation if equipes.has(nation) else ""
