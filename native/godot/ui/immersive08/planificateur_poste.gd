extends RefCounted
## Planificateur : le poste choisi (liste classée, profondeur, « Recruter ») et son titulaire sur les 3 saisons.
## En colonne à droite du terrain ; sous 1600 px de large, dans une petite fenêtre ouverte par un clic sur le poste.
## Maquette du 07/12/2026.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const Charte = preload("res://ui/charte.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Familiarite = preload("res://ui/familiarite_poste.gd")
const CarteSurvol = preload("res://ui/carte_joueur_survol.gd")
const SurvolLigne = preload("res://ui/survol_ligne.gd")
const PersonName = preload("res://ui/person_name.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
const Plan = preload("res://ui/immersive08/planificateur.gd")
const Terrain = preload("res://ui/immersive08/planificateur_terrain.gd")

const HAUT_SAISONS := 446.0
## Postes à deux titulaires : deux visages par saison, panneau plus haut.
const HAUT_SAISONS_PAIRE := 530.0
const RANGEE := 84.0
const HAUT_ENTETE := 92.0

static func colonne(page: Control, app: Control, o: Dictionary, doubles: Dictionary, i: int, decalage: int, saison: int, zone: Rect2) -> void:
	# La liste prend la hauteur de ses lignes (entières) ; les trois saisons reçoivent le reste.
	var saisons_min := HAUT_SAISONS_PAIRE if int(o.titulaires) > 1 else HAUT_SAISONS
	var lignes: int = (o.liste as Array).size() + (o.partis as Array).size()
	var entieres := int((zone.size.y - saisons_min - 18.0 - HAUT_ENTETE - 10.0) / RANGEE)
	var haut := HAUT_ENTETE + clampi(lignes, 1, maxi(1, entieres)) * RANGEE + 10.0
	liste(page, app, o, doubles, i, decalage, saison, Rect2(zone.position, Vector2(zone.size.x, haut)))
	saisons(page, app, i, decalage, Rect2(zone.position.x, zone.position.y + haut + 18.0, zone.size.x, zone.size.y - haut - 18.0))

## Petite fenêtre (écran étroit) : voile, liste à gauche, saisons à droite ; croix, voile ou Échap pour fermer.
static func fenetre(page: Control, app: Control, o: Dictionary, doubles: Dictionary, i: int, decalage: int, saison: int, bas: float) -> void:
	var voile := Plan._bouton(page, Rect2(0, 0, Plan.LARGEUR_PAGE, bas), Plan.fermer_fenetre.bind(app), "PlanFenetreVoile", "", 22)
	var sombre := StyleBoxFlat.new()
	sombre.bg_color = Color(0, 0, 0, .6)
	sombre.set_corner_radius_all(C.px(22))
	for etat: String in ["normal", "hover", "pressed"]: voile.add_theme_stylebox_override(etat, sombre)
	voile.mouse_default_cursor_shape = Control.CURSOR_ARROW
	voile.accessibility_name = "Fermer"
	# La fenêtre ne prend que la hauteur utile (lignes du poste, au moins celle des trois saisons), centrée.
	var lignes: int = (o.liste as Array).size() + (o.partis as Array).size()
	var saisons_min := HAUT_SAISONS_PAIRE if int(o.titulaires) > 1 else HAUT_SAISONS
	var entieres := int((bas - 48.0 - 32.0 - HAUT_ENTETE - 10.0) / RANGEE)
	var hauteur := minf(bas - 48.0, maxf(saisons_min + 60.0, HAUT_ENTETE + clampi(lignes, 1, entieres) * RANGEE + 10.0) + 32.0)
	var cadre := D.rect(page, Rect2((Plan.LARGEUR_PAGE - 1500.0) / 2.0, (bas - hauteur) / 2.0, 1500, hauteur), Charte.FOND, 24, Color(Charte.DORE, .6))
	cadre.name = "PlanFenetre"
	cadre.mouse_filter = Control.MOUSE_FILTER_STOP
	liste(cadre, app, o, doubles, i, decalage, saison, Rect2(16, 16, 900, hauteur - 32.0))
	saisons(cadre, app, i, decalage, Rect2(932, 16, 552, hauteur - 32.0))
	var fermer := Plan._bouton(cadre, Rect2(1500 - 80, 26, 52, 52), Plan.fermer_fenetre.bind(app), "PlanFenetreFermer", "Fermer", 999)
	D.text(fermer, 26, 37, "✕", 30, Charte.IVOIRE, 800, 52, HORIZONTAL_ALIGNMENT_CENTER)
	# Échap ferme d’abord la petite fenêtre (règle commune).
	PetiteFenetre.enregistrer(cadre, Plan.fermer_fenetre.bind(app))

# ---------------------------------------------------------------- liste du poste

static func liste(parent: Control, app: Control, o: Dictionary, doubles: Dictionary, i: int, decalage: int, saison: int, zone: Rect2) -> void:
	var panneau := D.rect(parent, zone, Charte.PANNEAU, Charte.RAYON_PANNEAU)
	panneau.name = "PlanListe"
	var nom := str(Plan.POSTES[i].nom).to_upper()
	var ln := R.largeur(nom, 36, 800)
	var titre := D.text(panneau, 24, 56, nom, 36, Charte.IVOIRE, 800, ln + 4)
	titre.name = "PlanListeTitre"
	var prof: int = Plan.profondeur(o)
	var cp := Plan.couleur_profondeur(prof, int(o.titulaires))
	var x := 24.0 + ln + 18.0
	x += Terrain.barres(panneau, x, 55, prof, cp, 22, "PlanListeProfondeurBarres") + 8.0
	var chiffre := D.text(panneau, x, 55, str(prof), 30, cp, 800, 48)
	chiffre.name = "PlanListeProfondeur"
	chiffre.tooltip_text = "Naturels et Confirmés · %d" % prof
	chiffre.mouse_filter = Control.MOUSE_FILTER_PASS
	var largeur_recruter := R.largeur("Recruter", 20) + 2.0 + 24.0 + 29.0
	var recruter := R.pastille(panneau, zone.size.x - 22.0 - largeur_recruter, 50, "Recruter", Charte.IVOIRE, "search", "PlanRecruter", 20)
	R.cliquable(recruter, Plan.recruter.bind(app, o, i, decalage, saison), "PlanRecruterOuvrir", "Recrutement · " + str(Plan.POSTES[i].nom))
	# Les départs restent visibles : ils se placent juste avant le bas de la partie visible, la suite défile.
	var visibles := maxi(2, int((zone.size.y - HAUT_ENTETE - 10.0) / RANGEE))
	var actifs: Array = o.liste
	var partis: Array = o.partis
	var avant := mini(actifs.size(), maxi(mini(actifs.size(), int(o.titulaires)), visibles - partis.size()))
	var defile := ScrollContainer.new()
	defile.name = "PlanListeDefile"
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defile.follow_focus = true
	panneau.add_child(defile)
	D.place(defile, Rect2(16, HAUT_ENTETE, zone.size.x - 32, visibles * RANGEE + 1.0))
	# Même hauteur de ligne en pixels entiers que les rangées : jamais de barre pour un reste d'arrondi.
	defile.size.y = visibles * floorf(RANGEE * C.density) + 1.0
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 0)
	pile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	defile.add_child(pile)
	var large := zone.size.x - 32.0 - (14.0 if actifs.size() + partis.size() > visibles else 0.0)
	for rang in avant: _ligne(pile, app, actifs[rang], rang, int(o.titulaires), doubles, i, decalage, large)
	for d: Dictionary in partis: _ligne_partie(pile, app, d, large)
	for rang in range(avant, actifs.size()): _ligne(pile, app, actifs[rang], rang, int(o.titulaires), doubles, i, decalage, large)
	if actifs.is_empty() and partis.is_empty():
		D.text(panneau, 40, HAUT_ENTETE + 48, "—", 30, Plan.ROUGE_FRANC, 800, 80)

static func _rangee(pile: VBoxContainer, nom: String, largeur: float) -> Control:
	var ligne := Control.new()
	ligne.name = nom
	ligne.custom_minimum_size = Vector2(largeur * C.density, floorf(RANGEE * C.density))
	pile.add_child(ligne)
	var fond: Variant = SurvolLigne.poser(ligne)
	fond.sans_rayure = true
	D.line(ligne, Vector2.ZERO, Vector2(largeur, 0), Color(Charte.IVOIRE, .09), 1).mouse_filter = Control.MOUSE_FILTER_IGNORE
	return ligne

## Nom cliquable (fiche complète) et son (i) : mini-fiche seulement sur le (i).
static func _nom(ligne: Control, app: Control, p: Dictionary, x: float, base: float, largeur_max: float, couleur: Color, id_bouton: String, espoir: bool, barre: bool) -> void:
	var nom := str(p.get("name", ""))
	if R.largeur(nom, 24, 700) > largeur_max: nom = PersonName.initial_and_surname(nom)
	var l := minf(largeur_max, R.largeur(nom, 24, 700) + 2.0)
	var etiquette := D.text(ligne, x, base, nom, 24, couleur, 700, l + 2.0)
	etiquette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if barre: D.line(ligne, Vector2(x, base - 8), Vector2(x + l, base - 8), couleur, 2).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var id := str(p.get("id", ""))
	var lien := Plan._bouton(ligne, Rect2(x - 4, base - 26, l + 8, 34), Plan.ouvrir_nom.bind(app, id, espoir), id_bouton + id.validate_node_name(), "", 8)
	lien.accessibility_name = "Fiche · " + str(p.get("name", ""))
	CarteSurvol.lier_info(app, lien, id, "academy" if espoir else "squad")

static func _role(rang: int, titulaires: int) -> String:
	var r := Plan.role(rang, titulaires).to_upper()
	return r if not r.is_empty() else "%dE" % (rang + 1)

## Pastille d'état calée à droite de la ligne, cliquable.
static func _statut(ligne: Control, droite: float, texte: String, couleur: Color, action: Callable, id: String, aide: String) -> void:
	var l := R.largeur(texte, 19) + 2.0 + 24.0
	var pastille := R.pastille(ligne, droite - l, RANGEE / 2.0 + 7.0, texte, couleur, "", id, 19)
	R.cliquable(pastille, action, id + "Ouvrir", aide)

static func _ligne(pile: VBoxContainer, app: Control, item: Dictionary, rang: int, titulaires: int, doubles: Dictionary, i: int, decalage: int, largeur: float) -> void:
	var e: Dictionary = item.e
	var p: Dictionary = e.p
	var id := str(p.get("id", ""))
	var ligne := _rangee(pile, "PlanLigne_%d" % rang, largeur)
	var milieu := RANGEE / 2.0
	var cr := Charte.IVOIRE if rang < titulaires else Charte.IVOIRE_2 if rang < titulaires * 2 else Charte.IVOIRE_3
	var ovale := D.rect(ligne, Rect2(4, milieu - 16, 32, 32), cr if rang < titulaires else Color.TRANSPARENT, 999, cr)
	D.text(ovale, 16, 23, str(rang + 1), 19, Charte.ENCRE if rang < titulaires else cr, 800, 34, HORIZONTAL_ALIGNMENT_CENTER)
	D.text(ligne, 40, milieu + 7, _role(rang, titulaires), 17, cr, 700, 50)
	Terrain.visage(ligne, Rect2(92, milieu - 28, 56, 56), p, Plan.couleur_anneau(e), false, "PlanListeVisage")
	var x_note := largeur - 244.0
	var x := 162.0
	_nom(ligne, app, p, x, milieu - 4, x_note - x - 36.0, Charte.IVOIRE, "PlanNom_", bool(e.espoir), false)
	var age := "%d ans" % int(e.age) if int(e.age) >= 0 else "—"
	var la := R.largeur(age, 19, 600)
	D.text(ligne, x, milieu + 27, age, 19, Plan.couleur_age(int(e.age)), 600, la + 4)
	Familiarite.poser(ligne, x + la + 12.0, milieu + 27, int(item.niveau), 17, "PlanFamiliarite")
	var lettre: Dictionary = Plan.lettre_poste(app.model, p, Plan.POSTES[i].n, float(item.note), int(item.niveau))
	Notation.pastille_note(ligne, x_note, milieu, lettre, 34, "PlanNote")
	if decalage > 0:
		var s: Array = Plan.sens(app.model, item, Plan.POSTES[i].n)
		if not str(s[0]).is_empty():
			var t := Terrain.puce_sens(ligne, Rect2(x_note + Notation.largeur_note(lettre, 34) + 5.0, milieu - 15, 46, 30), s, 18, "PlanStable" if str(s[0]) == "=" else "PlanEcart")
			t.tooltip_text = "Aujourd’hui · " + Notation.texte_note(Plan.lettre_poste(app.model, p, Plan.POSTES[i].n, float(item.actuelle), int(item.niveau)))
			t.mouse_filter = Control.MOUSE_FILTER_PASS
	var nom := str(p.get("name", ""))
	if e.espoir: _statut(ligne, largeur - 2, "▲ Espoir", Plan.VERT_FRANC, func(): app._navigate("Formation"), "PlanEspoir", "Formation")
	elif e.nego: _statut(ligne, largeur - 2, "En négociation", Plan.BLEU_FRANC, Plan._fiche.bind(app, id, "contract"), "PlanNego", "Prolongation · " + nom)
	elif e.derniere: _statut(ligne, largeur - 2, "⧗ " + str(G.contract_year(p.get("contractEnd"))), Plan.JAUNE_FRANC, Plan._fiche.bind(app, id, "contract"), "PlanDerniere", "Prolonger · " + nom)
	else: _statut(ligne, largeur - 2, str(G.contract_year(p.get("contractEnd"))), Charte.IVOIRE_2, Plan._fiche.bind(app, id, "contract"), "PlanContrat", "Contrat · " + nom)
	if doubles.has(id):
		var autres: Array = (doubles[id] as Array).filter(func(k: int): return k != i)
		var rond := D.rect(ligne, Rect2(130, milieu - 32, 26, 26), Plan.ORANGE_FRANC, 999)
		rond.name = "PlanDoubleFond"
		D.text(rond, 13, 20, str((doubles[id] as Array).size()), 18, Plan.FOND_PUCE, 800, 26, HORIZONTAL_ALIGNMENT_CENTER).name = "PlanDouble"
		R.cliquable(rond, Plan.choisir_poste.bind(app, int(autres[0]) if not autres.is_empty() else i), "PlanDoubleOuvrir", "Titulaire aussi · " + Plan._noms_postes(doubles[id], i))

static func _ligne_partie(pile: VBoxContainer, app: Control, d: Dictionary, largeur: float) -> void:
	var p: Dictionary = d.d.p
	var id := str(p.get("id", ""))
	var ligne := _rangee(pile, "PlanParti", largeur)
	var milieu := RANGEE / 2.0
	Terrain.croix(ligne, Rect2(8, milieu - 14, 28, 28))
	Terrain.visage(ligne, Rect2(92, milieu - 28, 56, 56), p, Color.TRANSPARENT, true, "PlanListeVisage")
	var x_note := largeur - 244.0
	var gris := Charte.IVOIRE_3
	_nom(ligne, app, p, 162, milieu - 4, x_note - 198.0, gris, "PlanPartiNom_", false, true)
	var x := 162.0
	if p.get("age") != null:
		var age := "%d ans" % int(p.age)
		var la := R.largeur(age, 19, 600)
		D.text(ligne, x, milieu + 27, age, 19, gris, 600, la + 4)
		x += la + 12.0
	Familiarite.poser(ligne, x, milieu + 27, int(d.niveau), 17, "PlanPartiFamiliarite")
	Notation.pastille_note(ligne, x_note, milieu, Plan.lettre_poste(app.model, p, d.numeros, float(d.note), int(d.niveau)), 34, "PlanPartiNote")
	var texte := "Vendu" if d.d.vente else "Fin " + str(G.contract_year(d.d.fin))
	_statut(ligne, largeur - 2, texte, Plan.ROUGE_FRANC, Plan._fiche.bind(app, id, "contract"), "PlanPartiMotif", "Contrat · " + str(p.get("name", "")))

# ---------------------------------------------------------------- les 3 saisons

## Titulaire(s) du poste et profondeur pour la saison actuelle, la prochaine et la suivante. Un clic affiche la saison.
static func saisons(parent: Control, app: Control, i: int, decalage: int, zone: Rect2) -> void:
	var panneau := D.rect(parent, zone, Charte.PANNEAU, Charte.RAYON_PANNEAU)
	panneau.name = "PlanSaisons"
	D.text(panneau, 24, 46, "3 SAISONS", 28, Charte.IVOIRE, 800, 300)
	var saison := int(app.model.get("meta", {}).get("season", 1))
	var projections: Array = [Plan.projection(app.model, 0), Plan.projection(app.model, 1), Plan.projection(app.model, 2)]
	var l := (zone.size.x - 36.0 - 20.0) / 3.0
	var h := zone.size.y - 68.0 - 16.0
	for k in 3:
		var o: Dictionary = Plan.ordre(projections[k], i)
		var actif := k == decalage
		var col := D.rect(panneau, Rect2(18 + k * (l + 10.0), 68, l, h), Color(Charte.DORE, .12) if actif else Color(Charte.CREME, .04), 18, Color(Charte.DORE, .55) if actif else Color.TRANSPARENT)
		col.name = "PlanColonne%d" % k
		Plan._bouton(col, Rect2(0, 0, l, h), Plan._changer.bind(app, Plan.CLE_SAISON, k), "PlanColonneOuvrir%d" % k, "", 18).accessibility_name = "Saison " + str(G.season_label(saison + k))
		D.text(col, l / 2.0, 34, Plan.saison_courte(saison + k), 20, Charte.DORE if actif else Charte.IVOIRE_3, 800, l, HORIZONTAL_ALIGNMENT_CENTER)
		var partants: Array = projections[k + 1].partis.map(func(d: Dictionary) -> String: return str(d.p.get("id", ""))) if k < 2 else []
		var nombre := mini(int(o.titulaires), (o.liste as Array).size())
		var corps := h - 48.0 - 72.0
		var bloc := corps / maxf(1.0, float(nombre))
		for n in nombre:
			_titulaire(col, app, o.liste[n], i, k, str(o.liste[n].e.p.get("id", "")) in partants, Rect2(0, 48 + n * bloc, l, bloc), nombre > 1)
		if nombre == 0: D.text(col, l / 2.0, 48 + corps / 2.0, "—", 36, Plan.ROUGE_FRANC, 800, l, HORIZONTAL_ALIGNMENT_CENTER)
		D.line(col, Vector2(l * .1, h - 66), Vector2(l * .9, h - 66), Color(Charte.IVOIRE, .14), 1).mouse_filter = Control.MOUSE_FILTER_IGNORE
		var prof: int = Plan.profondeur(o)
		var cp := Plan.couleur_profondeur(prof, int(o.titulaires))
		var lc := R.largeur(str(prof), 38, 800)
		var x := (l - 33.0 - 10.0 - lc) / 2.0
		Terrain.barres(col, x, h - 20, prof, cp, 24, "PlanColonneBarres")
		D.text(col, x + 43.0, h - 20, str(prof), 38, cp, 800, lc + 4).name = "PlanColonneProfondeur%d" % k

static func _titulaire(col: Control, app: Control, item: Dictionary, i: int, k: int, part: bool, r: Rect2, double: bool) -> void:
	var e: Dictionary = item.e
	var p: Dictionary = e.p
	var id := str(p.get("id", ""))
	var cx := r.size.x / 2.0
	var d := minf(128.0, r.size.y - (62.0 if double else 100.0))
	if double: d = minf(d, 80.0)
	d = maxf(48.0, d)
	var total := d + (62.0 if double else 92.0)
	var y := r.position.y + maxf(0.0, (r.size.y - total) / 2.0)
	var anneau := Plan.ROUGE_FRANC if part else Plan.couleur_anneau(e)
	Terrain.visage(col, Rect2(cx - d / 2.0, y, d, d), p, anneau, part, "PlanColonneVisage%d" % k)
	y += d + 4.0
	var taille := 21 if double else 24
	var nom := Plan.nom_court(p)
	var ln := minf(r.size.x - 6.0, R.largeur(nom, taille, 800) + 8.0)
	var base := y + 24.0
	var gris := Charte.IVOIRE_3 if part else Charte.IVOIRE
	var etiquette := D.text(col, cx, base, nom, taille, gris, 800, ln, HORIZONTAL_ALIGNMENT_CENTER)
	etiquette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if part: D.line(col, Vector2(cx - ln / 2.0 + 3, base - 8), Vector2(cx + ln / 2.0 - 3, base - 8), gris, 2).mouse_filter = Control.MOUSE_FILTER_IGNORE
	Plan._bouton(col, Rect2(cx - ln / 2.0, y, ln, 32), Plan.ouvrir_nom.bind(app, id, bool(e.espoir)), "PlanColonneNom%d_%s" % [k, id.validate_node_name()], "", 8).accessibility_name = "Fiche · " + str(p.get("name", ""))
	y += 34.0
	var dl := 26.0 if double else 34.0
	var lettre: Dictionary = Plan.lettre_poste(app.model, p, Plan.POSTES[i].n, float(item.note), int(item.niveau))
	var signe: Array = Plan.sens(app.model, item, Plan.POSTES[i].n) if k > 0 else ["", Charte.IVOIRE_3]
	var avec := not str(signe[0]).is_empty()
	var w: float = Notation.largeur_note(lettre, dl) + (46.0 + 6.0 if avec else 0.0)
	Notation.pastille_note(col, cx - w / 2.0, y + dl / 2.0, lettre, dl, "PlanColonneNote%d" % k)
	if avec: Terrain.puce_sens(col, Rect2(cx - w / 2.0 + Notation.largeur_note(lettre, dl) + 6.0, y, 46, dl), signe, 18, ("PlanColonneStable%d" if str(signe[0]) == "=" else "PlanColonneEcart%d") % k).mouse_filter = Control.MOUSE_FILTER_IGNORE
