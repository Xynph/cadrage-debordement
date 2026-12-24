extends RefCounted
## Effectif › Planificateur › « Après le 1er juillet » (suite de l'alerte « Effectif au 1er juillet », choix de Léo du 14/12/2026,
## maquette A'). Mode de la saison PROCHAINE : le tableau de l'effectif tel qu'il sera après la bascule, qui reste, qui part, qui
## arrive (pré-contrats compris) et, à droite, les trous par poste. « Prolonger » est sur la ligne du joueur en fin de contrat
## (négociation existante : SquadViews.contract) ; au retour, le tableau se relit.
## Les chiffres sont ceux de l'alerte : une seule source, la projection du moteur (native/engine/effectif-juillet.cjs), lue par la
## commande de lecture `effectif_juillet` à toute date de la saison. Ici, seulement la mise en page.
## Chaque joueur est une seule ligne (un polyvalent n'est jamais compté deux fois), une seule note par joueur : la lettre du staff
## de sa fiche (Niveau). Ni phrase, ni bulle, ni son ; repère = forme + couleur + mot ; aucun aplat doré.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const Charte = preload("res://ui/charte.gd")
const Ferme = preload("res://ui/ferme.gd")
const Notation = preload("res://ui/notation_staff.gd")
const PersonName = preload("res://ui/person_name.gd")
const Plan = preload("res://ui/immersive08/planificateur.gd")
const Terrain = preload("res://ui/immersive08/planificateur_terrain.gd")
const FicheClub = preload("res://ui/immersive08/club_sheet_canvas.gd")

## Filtre par poste (indice dans la liste des postes du moteur) ; -1 : tout l'effectif.
const CLE_FILTRE := "plan_filtre_juillet"
## Corps du texte : 24 unités = 12 px réels à 1280×720 (le plancher de lisibilité de la coque).
const TAILLE := 24
const RANGEE := 64.0
const LARGEUR_TABLE := 1500.0
const X_COTE := 1518.0
const LARGEUR_COTE := 730.0
const HAUT_BARRE := 104.0
const HAUT_COLONNES := 48.0
const NOTE := 44.0
const REPERES := {
	"trou": {"signe": "▲", "mot": "Trou", "mots": "trous", "couleur": Charte.PERTE},
	"juste": {"signe": "◆", "mot": "Juste", "mots": "justes", "couleur": Charte.OR},
	"couvert": {"signe": "●", "mot": "Couvert", "mots": "couverts", "couleur": Charte.VERT_CLAIR},
}
## Mot de chaque départ (les mêmes que l'alerte) ; « libre » = pré-contrat signé avec un autre club, jamais une vente.
const MOTIFS := {"fin": "FIN DE CONTRAT", "retraite": "RETRAITE", "vente": "VENDU", "libre": "PRÉ-CONTRAT", "pret": "FIN DE PRÊT"}
## Seconde ligne d'un départ : « Prolonger » choisi au récap de fin de saison (négocié au passage, rien n'est acquis), fin de contrat que le directeur sportif n'a pas encore tranchée (il peut la prolonger ; la lecture ne dit rien de
## sa décision), ou prolongation déjà en discussion (il part tant que rien n'est signé).
const MOT_DIRECTEUR := "AU DIRECTEUR SPORTIF"
const MOT_VOULU := "PROLONGATION VOULUE"
const MOT_DISCUSSION := "EN DISCUSSION"
const GROUPES := [
	{"etat": "part", "titre": "PARTENT", "couleur": Charte.PERTE},
	{"etat": "arrive", "titre": "ARRIVENT", "couleur": Charte.VERT_CLAIR},
	{"etat": "reste", "titre": "RESTENT", "couleur": Charte.IVOIRE},
	{"etat": "jeune", "titre": "DU CENTRE", "couleur": Charte.ROLE_ESPOIR},
]
## Ordre des postes dans le tableau (avants puis trois-quarts), pour lire un poste d'un coup d'œil.
const ORDRE_POSTES := ["Pilier gauche", "Talonneur", "Pilier droit", "Deuxième ligne", "Troisième ligne", "Numéro 8", "Demi de mêlée", "Demi d’ouverture", "Centre", "Ailier", "Arrière"]

# ---------------------------------------------------------------- lecture du moteur

## Empreinte de ce qui change la projection : le jour, les contrats, les négociations, les ventes, les accords et pré-contrats
## (marché, ventes), les prêts, le centre. Un autre moment, une autre lecture.
static func instant(app: Control) -> String:
	var modele: Dictionary = app.model
	var effectif := ""
	for p: Variant in modele.get("squad", []):
		var renouvellement: Variant = p.get("renewal")
		var nego: Variant = renouvellement.get("negotiation") if renouvellement is Dictionary else null
		effectif += "%s:%s:%s:%s;" % [p.get("id", ""), p.get("contractEnd", ""), str(nego.get("status", "")) if nego is Dictionary else "", p.get("sale", {}).get("pending") != null if p.get("sale") is Dictionary else false]
	var vie: Variant = modele.get("clubLife")
	var prets: Variant = vie.get("pretsPros") if vie is Dictionary else null
	var academie: Variant = modele.get("decisions", {}).get("development", {}).get("academy", []) if modele.get("decisions") is Dictionary else []
	var ids := ""
	for j: Variant in academie: ids += str(j.get("id", "")) + ";"
	return "%s|%d|%d|%d|%d|%d|%d" % [FicheClub.stamp(app), hash(effectif), hash(str(prets)), hash(ids), hash(str(modele.get("mutations"))), hash(str(modele.get("sales"))), modele.get("ledger", []).size() + modele.get("messages", []).size()]

## Projection gardée pour l'instant courant, sinon {} (la page la redemande).
static func lue(app: Control) -> Dictionary:
	var fraiche: Variant = app.model.get("effectifJuillet")
	if fraiche is Dictionary: app.set_meta("plan_juillet", {"instant": instant(app), "projection": fraiche})
	var garde: Dictionary = app.get_meta("plan_juillet", {})
	return garde.get("projection", {}) if garde.get("instant", "") == instant(app) else {}

static func _demander(app: Control) -> void:
	var cle := instant(app)
	if app.get_meta("plan_juillet_demande", "") == cle or app.waiting: return
	app.set_meta("plan_juillet_demande", cle)
	# Jamais pendant la construction de la page : la réponse la reconstruit.
	app.call_deferred("_command", "effectif_juillet", {})

# ---------------------------------------------------------------- données du tableau (pures)

## Joueurs du modèle par identifiant : effectif, puis centre de formation.
static func _index(modele: Dictionary) -> Dictionary:
	var index := {}
	var academie: Variant = modele.get("decisions", {}).get("development", {}).get("academy", []) if modele.get("decisions") is Dictionary else []
	for liste: Variant in [academie, modele.get("squad", [])]:
		if not liste is Array: continue
		for v: Variant in liste:
			if v is Dictionary and not str(v.get("id", "")).is_empty(): index[str(v.id)] = v
	return index

static func _rang_poste(pos: String) -> int:
	var k := ORDRE_POSTES.find(pos)
	if k >= 0: return k
	for i in ORDRE_POSTES.size():
		if pos.begins_with(str(ORDRE_POSTES[i]).left(6)): return i
	return ORDRE_POSTES.size()

## Âge à la bascule (un an de plus qu'aujourd'hui) ; -1 si inconnu.
static func _age(valeur: Variant) -> int:
	return int(valeur) + 1 if (valeur is int or valeur is float) else -1

## Une ligne par joueur : {id, nom, pos, age, etat (part / arrive / reste / jeune), motif, source, precontrat, nego, joueur}.
static func _ligne(index: Dictionary, d: Dictionary, etat: String, extra: Dictionary = {}) -> Dictionary:
	var id := str(d.get("id", ""))
	var joueur: Dictionary = index.get(id, {})
	var nom := str(joueur.get("name", d.get("nom", "")))
	var age: Variant = d.get("age") if d.get("age") != null else joueur.get("age")
	var ligne := {"id": id, "nom": nom, "pos": str(d.get("pos", "")), "age": _age(age), "etat": etat, "motif": str(d.get("motif", "")), "source": str(d.get("source", "")), "precontrat": bool(d.get("precontrat", false)), "nego": bool(d.get("nego", false)), "voulu": bool(d.get("voulu", false)), "ds": bool(d.get("ds", false)), "joueur": joueur}
	ligne.merge(extra, true)
	return ligne

## Les quatre groupes du tableau, vides compris : partent, arrivent, restent, jeunes du centre qui couvrent un poste (hors du total).
## `filtre` : indice d'un poste, -1 pour tout l'effectif. Chaque joueur n'est qu'une ligne, quel que soit son nombre de postes.
static func groupes(modele: Dictionary, p: Dictionary, filtre: int = -1) -> Array:
	var index := _index(modele)
	var postes: Array = p.get("postes", []) if p.get("postes") is Array else []
	var admis := {}
	if filtre >= 0 and filtre < postes.size():
		var q: Dictionary = postes[filtre]
		for d: Variant in q.get("partent", []): admis[str((d as Dictionary).id)] = true
		for cle: String in ["restent", "arrivent", "jeunes"]:
			for id: Variant in q.get(cle, []): admis[str(id)] = true
	var sorties := {"part": [], "arrive": [], "reste": [], "jeune": []}
	for d: Variant in p.get("partants", []): sorties.part.append(_ligne(index, d, "part"))
	for d: Variant in p.get("arrivants", []): sorties.arrive.append(_ligne(index, d, "arrive"))
	for d: Variant in p.get("restent", []): sorties.reste.append(_ligne(index, d, "reste"))
	var connus: Dictionary = p.get("joueurs", {}) if p.get("joueurs") is Dictionary else {}
	var vus := {}
	for q: Variant in postes:
		for id: Variant in (q as Dictionary).get("jeunes", []):
			if vus.has(str(id)): continue
			vus[str(id)] = true
			var info: Dictionary = connus.get(str(id), {})
			sorties.jeune.append(_ligne(index, {"id": str(id), "nom": info.get("nom", ""), "pos": info.get("pos", ""), "age": index.get(str(id), {}).get("age", null)}, "jeune"))
	var sortie: Array = []
	for g: Dictionary in GROUPES:
		var lignes: Array = (sorties[g.etat] as Array).filter(func(l: Dictionary) -> bool: return admis.is_empty() or admis.has(str(l.id)))
		# Les fins de contrat d'abord (c'est là que « Prolonger » sert), puis par poste, puis par nom.
		lignes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var ma := 0 if str(a.motif) == "fin" else 1
			var mb := 0 if str(b.motif) == "fin" else 1
			if ma != mb: return ma < mb
			var ra := _rang_poste(str(a.pos))
			var rb := _rang_poste(str(b.pos))
			return ra < rb or (ra == rb and str(a.nom) < str(b.nom)))
		sortie.append({"etat": g.etat, "titre": g.titre, "couleur": g.couleur, "lignes": lignes})
	return sortie

## « Prolonger » : joueur de l'effectif en fin de contrat (prolongation en discussion ou fin encore ouverte au directeur sportif comprises).
static func prolongeable(l: Dictionary) -> bool:
	return not (l.joueur as Dictionary).is_empty() and str(l.etat) == "part" and str(l.motif) == "fin"

# ---------------------------------------------------------------- mise en page

static func _etiquette(parent: Control, x: float, milieu: float, texte: String, couleur: Color, largeur: float, nom: String = "", poids := 700, taille := TAILLE, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := D.text(parent, x, milieu + float(taille) * .36, texte, taille, couleur, poids, largeur, align)
	l.tooltip_text = ""
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not nom.is_empty(): l.name = nom
	return l

static func construire(page: Control, app: Control, zone: Rect2) -> void:
	var p := lue(app)
	var gauche := D.rect(page, Rect2(zone.position.x, zone.position.y, LARGEUR_TABLE, zone.size.y), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	gauche.name = "PlanJuilletTableau"
	if p.is_empty() or bool(p.get("indisponible", false)):
		_attente(gauche, app, bool(p.get("indisponible", false)))
		return
	var filtre := clampi(int(app.management_ui.roster.get(CLE_FILTRE, -1)), -1, (p.postes as Array).size() - 1)
	_barre(gauche, p)
	_colonnes(gauche)
	var liste := groupes(app.model, p, filtre)
	_tableau(gauche, app, liste, Rect2(16, HAUT_BARRE + HAUT_COLONNES, LARGEUR_TABLE - 32.0, zone.size.y - HAUT_BARRE - HAUT_COLONNES - 12.0))
	_postes(page, app, p, filtre, Rect2(zone.position.x + X_COTE, zone.position.y, LARGEUR_COTE, zone.size.y))
	# Ni bulle ni infobulle au survol : rien de ce mode n'en porte (D.text pose le texte en bulle par défaut).
	for c: Node in gauche.find_children("*", "Control", true, false): (c as Control).tooltip_text = ""
	for c: Node in page.find_children("PlanJuilletPostes", "Control", true, false):
		for e: Node in c.find_children("*", "Control", true, false): (e as Control).tooltip_text = ""

## Projection pas encore lue (ou refusée) : le cadre et rien d'autre ; « Réessayer » si le moteur n'a pas pu répondre.
static func _attente(cadre: Control, app: Control, indisponible: bool) -> void:
	_etiquette(cadre, 28, 52, "APRÈS LE 1ER JUILLET", Charte.IVOIRE, 700, "PlanJuilletTitre", 800, 34)
	var rate: bool = app.get_meta("plan_juillet_demande", "") == instant(app) and not app.waiting
	if indisponible: _etiquette(cadre, 28, 120, "—", Charte.IVOIRE_3, 200, "PlanJuilletAbsent", 800, 34)
	elif rate:
		var b := _bouton(cadre, Rect2(28, 92, 240, 52), "Réessayer", Charte.IVOIRE, "PlanJuilletReessayer", func() -> void:
			app.remove_meta("plan_juillet_demande")
			app._render(false))
		b.name = "PlanJuilletReessayer"
	else: _demander(app)

## 36 → 28 en grand (aujourd'hui → après la bascule), puis les repères : ▲ trous, ◆ justes (forme, couleur et mot).
static func _barre(cadre: Control, p: Dictionary) -> void:
	var total: Dictionary = p.get("total", {})
	var x := 28.0
	var a := str(int(total.get("aujourdhui", 0)))
	# Un « + » derrière le total quand des fins de contrat restent à trancher par le directeur sportif : c'est un plancher (comme à l'alerte).
	var j := str(int(total.get("juillet", 0))) + ("+" if int(p.get("ouverts", 0)) > 0 else "")
	var grand := 64
	_etiquette(cadre, x, 54, a, Charte.IVOIRE, R.largeur(a, grand, 800) + 6.0, "PlanJuilletAujourdhui", 800, grand)
	x += R.largeur(a, grand, 800) + 20.0
	_etiquette(cadre, x, 54, "→", Charte.IVOIRE_3, 60, "PlanJuilletFleche", 800, 48)
	x += 66.0
	_etiquette(cadre, x, 54, j, Charte.IVOIRE, R.largeur(j, grand, 800) + 6.0, "PlanJuilletJuillet", 800, grand)
	x += R.largeur(j, grand, 800) + 44.0
	for cle: String in ["trou", "juste"]:
		var n := int(p.get(cle + "s", 0))
		if n == 0: continue
		var r: Dictionary = REPERES[cle]
		var texte := "%s  %d %s" % [r.signe, n, str(r.mot).to_lower() if n == 1 else str(r.mots)]
		var l := R.largeur(texte, 26, 800) + 36.0
		var pastille := D.rect(cadre, Rect2(x, 24, l, 60), Color(r.couleur, .16), Charte.RAYON_PILULE, Color(r.couleur, .55))
		pastille.name = "PlanJuilletRepere_" + cle
		_etiquette(pastille, 18, 30, texte, r.couleur, l - 24.0, "PlanJuilletRepereTexte_" + cle, 800, 26)
		x += l + 14.0
	D.line(cadre, Vector2(16, HAUT_BARRE - 2.0), Vector2(LARGEUR_TABLE - 16.0, HAUT_BARRE - 2.0), Color(Charte.IVOIRE, .12), 1)

static func _colonnes(cadre: Control) -> void:
	var y := HAUT_BARRE + HAUT_COLONNES / 2.0
	for c: Array in [[84.0, "JOUEUR"], [452.0, "POSTE"], [742.0, "ÂGE"], [882.0, "NOTE"], [984.0, "STATUT"]]:
		_etiquette(cadre, 16.0 + float(c[0]), y, str(c[1]), Charte.IVOIRE_3, 280, "PlanJuilletEntete", 700, 22)

static func _tableau(cadre: Control, app: Control, liste: Array, zone: Rect2) -> void:
	var defile := ScrollContainer.new()
	defile.name = "PlanJuilletDefile"
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defile.follow_focus = true
	cadre.add_child(defile)
	D.place(defile, zone)
	var pile := VBoxContainer.new()
	pile.name = "PlanJuilletPile"
	pile.add_theme_constant_override("separation", 0)
	pile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	defile.add_child(pile)
	var largeur := zone.size.x - 14.0
	for g: Dictionary in liste:
		if (g.lignes as Array).is_empty(): continue
		_titre_groupe(pile, g, largeur)
		for l: Dictionary in g.lignes: _ligne_joueur(pile, app, l, largeur)

static func _rangee(pile: VBoxContainer, nom: String, largeur: float, haut: float = RANGEE) -> Control:
	var ligne := Control.new()
	ligne.name = nom
	ligne.custom_minimum_size = Vector2(largeur * C.density, floorf(haut * C.density))
	ligne.mouse_filter = Control.MOUSE_FILTER_PASS
	pile.add_child(ligne)
	return ligne

static func _titre_groupe(pile: VBoxContainer, g: Dictionary, largeur: float) -> void:
	var ligne := _rangee(pile, "PlanJuilletGroupe_" + str(g.etat), largeur, 56.0)
	var milieu := 36.0
	var t := _etiquette(ligne, 8, milieu, str(g.titre), g.couleur, 260, "PlanJuilletGroupeTitre", 800, 24)
	_etiquette(ligne, 8.0 + R.largeur(str(g.titre), 24, 800) + 14.0, milieu, str((g.lignes as Array).size()), g.couleur, 90, "PlanJuilletGroupeCompte", 800, 24)
	D.line(ligne, Vector2(0, 54), Vector2(largeur, 54), Color(g.couleur, .35), 1).mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.name = "PlanJuilletGroupeTitre"

static func _ligne_joueur(pile: VBoxContainer, app: Control, l: Dictionary, largeur: float) -> void:
	var id := str(l.id)
	var ligne := _rangee(pile, "PlanJuilletLigne_" + id.validate_node_name(), largeur)
	var milieu := RANGEE / 2.0
	var etat := str(l.etat)
	var joueur: Dictionary = l.joueur
	D.line(ligne, Vector2.ZERO, Vector2(largeur, 0), Color(Charte.IVOIRE, .09), 1).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var anneau := Color.TRANSPARENT
	if etat == "part": anneau = Charte.PERTE
	elif etat == "arrive" or etat == "jeune": anneau = Charte.VERT_CLAIR
	_visage(ligne, Rect2(16, milieu - 24.0, 48, 48), joueur, str(l.nom), anneau, etat == "part")
	var nom := str(l.nom)
	if R.largeur(nom, TAILLE, 700) > 350.0: nom = PersonName.initial_and_surname(nom)
	var couleur := Charte.IVOIRE_3 if etat == "part" else Charte.IVOIRE
	var etiquette := _etiquette(ligne, 84, milieu, nom if not nom.is_empty() else "—", couleur, 358.0, "PlanJuilletNom", 700)
	# Un joueur de l'effectif ou du centre ouvre sa fiche ; un arrivant d'un autre club n'en a pas dans ce modèle.
	if not joueur.is_empty():
		var lien := Plan._bouton(ligne, Rect2(78, 8, 366, 48), func() -> void: Plan.ouvrir_nom(app, id, etat == "jeune"), "PlanJuilletFiche_" + id.validate_node_name(), "", 8)
		lien.accessibility_name = "Fiche · " + str(l.nom)
		lien.tooltip_text = ""
	_etiquette(ligne, 452, milieu, str(l.pos), Charte.IVOIRE_2, 280, "PlanJuilletPoste", 600)
	_etiquette(ligne, 742, milieu, "%d ans" % int(l.age) if int(l.age) >= 0 else "—", Charte.IVOIRE_2, 130, "PlanJuilletAge", 600)
	# Une seule note par joueur : la lettre de sa fiche (Niveau). Sans fiche dans le modèle (arrivant d'un autre club), pas de lettre.
	if not joueur.is_empty(): Notation.pastille_note(ligne, 882, milieu, Notation.lettre_niveau(app.model, joueur, true), NOTE, "PlanJuilletNote")
	var mot := ""
	var second := ""
	var couleur_mot := Charte.IVOIRE_2
	var couleur_second := Charte.IVOIRE_2
	match etat:
		"part":
			mot = "✕ " + str(MOTIFS.get(str(l.motif), "PART"))
			couleur_mot = Charte.PERTE
			# Un « Prolonger » choisi au récap prime : c'est le choix du manager, négocié au passage de saison (rien n'est acquis).
			if bool(l.voulu):
				second = MOT_VOULU
				couleur_second = Charte.OR
			elif bool(l.nego):
				second = MOT_DISCUSSION
				couleur_second = Plan.BLEU_FRANC
			elif bool(l.ds): second = MOT_DIRECTEUR
		"arrive":
			mot = "+ RETOUR DE PRÊT" if str(l.source) == "pret" else "+ PRÉ-CONTRAT" if bool(l.precontrat) else "+ ARRIVE"
			couleur_mot = Charte.VERT_CLAIR
		"jeune":
			mot = "▲ JEUNE"
			couleur_mot = Charte.VERT_CLAIR
		_: mot = "RESTE"
	# Une seconde ligne seulement pour un départ qui n'est pas acquis : le mot du départ monte, la marque se lit dessous.
	_etiquette(ligne, 984, milieu - (12.0 if not second.is_empty() else 0.0), mot, couleur_mot, 300, "PlanJuilletStatut", 800)
	if not second.is_empty(): _etiquette(ligne, 984, milieu + 14.0, second, couleur_second, 270, "PlanJuilletStatutSecond", 700, 22)
	if prolongeable(l): _prolonger(ligne, app, joueur, Rect2(1262, milieu - 24.0, 172, 48))

## « Prolonger » : la négociation existante. Fermée (négociation close, match en cours), la commande reste là mais inactive.
static func _prolonger(ligne: Control, app: Control, joueur: Dictionary, zone: Rect2) -> void:
	var id := str(joueur.get("id", ""))
	var devis: Dictionary = joueur.get("renewal", {}) if joueur.get("renewal") is Dictionary else {}
	var ouverte: bool = bool(devis.get("available", false)) and app._live().is_empty()
	var b := _bouton(ligne, zone, "Prolonger", Charte.INTENSIF, "PlanJuilletProlonger_" + id.validate_node_name(), func() -> void:
		app.selected_player = id
		app.SquadViews.contract(app, joueur, false))
	var motif := str(devis.get("reason", ""))
	Ferme.si(b, not ouverte, "match" if not app._live().is_empty() else "part_libre" if motif.contains("pré-contrat") else "nego_close" if motif.contains("close") else "en_pret" if joueur.get("pretEntrant") != null else "ferme", motif)

## Bouton plat à la charte : voile de la couleur, contour de la couleur, texte de la couleur ; jamais d'aplat doré.
static func _bouton(parent: Control, zone: Rect2, texte: String, couleur: Color, nom: String, action: Callable) -> Button:
	var b := Button.new()
	b.name = nom
	b.text = texte
	b.focus_mode = Control.FOCUS_ALL
	b.tooltip_text = ""
	b.accessibility_name = texte
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", C.font(800))
	b.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(TAILLE)))
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(c, couleur)
	b.add_theme_color_override("font_disabled_color", Charte.IVOIRE_3)
	for etat: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		var s := StyleBoxFlat.new()
		var ton := Charte.IVOIRE_3 if etat == "disabled" else couleur
		s.bg_color = Color(ton, {"normal": .16, "hover": .30, "pressed": .38, "focus": .16, "disabled": .06}[etat])
		s.border_color = Charte.IVOIRE if etat == "focus" else Color(ton, .6)
		s.set_border_width_all(2 if etat == "focus" else 1)
		s.set_corner_radius_all(Charte.RAYON_PILULE)
		b.add_theme_stylebox_override(etat, s)
	parent.add_child(b)
	D.place(b, zone)
	b.pressed.connect(action)
	return b

## Visage rond : portrait du jeu ; sans fiche dans le modèle (arrivant d'un autre club), l'initiale.
static func _visage(parent: Control, zone: Rect2, joueur: Dictionary, nom: String, anneau: Color, parti: bool) -> void:
	if not joueur.is_empty():
		Terrain.visage(parent, zone, joueur, anneau, parti, "PlanJuilletVisage")
		return
	var fond := D.rect(parent, zone, Color("2b3d3a"), 999)
	fond.name = "PlanJuilletVisage"
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var initiale := PersonName.surname(nom).left(1).to_upper() if not nom.is_empty() else "?"
	_etiquette(fond, zone.size.x / 2.0, zone.size.y / 2.0, initiale, Charte.IVOIRE_2, zone.size.x, "", 800, 26, HORIZONTAL_ALIGNMENT_CENTER)
	if anneau.a > 0.0:
		var bague := D.rect(parent, zone, Color.TRANSPARENT, 999, anneau)
		(bague.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(2, C.px(zone.size.x * .055)))
		bague.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bague.name = "PlanJuilletVisageAnneau"

## Les postes à droite : repère (forme + couleur + mot), départs et arrivées. Un clic choisit le poste : le tableau n'en garde que
## les joueurs ; un second clic le rend à tout l'effectif.
static func _postes(page: Control, app: Control, p: Dictionary, filtre: int, zone: Rect2) -> void:
	var panneau := D.rect(page, zone, Charte.PANNEAU, Charte.RAYON_PANNEAU)
	panneau.name = "PlanJuilletPostes"
	_etiquette(panneau, 28, 52, "POSTES", Charte.IVOIRE, 300, "PlanJuilletPostesTitre", 800, 30)
	var postes: Array = p.postes
	var haut := minf(RANGEE, (zone.size.y - 92.0) / maxf(1.0, float(postes.size())))
	for k in postes.size():
		var q: Dictionary = postes[k]
		var r: Dictionary = REPERES[str(q.repere)]
		var y := 84.0 + k * haut
		var choisi := k == filtre
		var fond := D.rect(panneau, Rect2(12, y, zone.size.x - 24.0, haut - 4.0), Charte.PANNEAU_3 if choisi else Color.TRANSPARENT, 12, Color(Charte.IVOIRE, .6) if choisi else Color.TRANSPARENT)
		fond.name = "PlanJuilletPoste_" + str(q.id)
		var milieu := (haut - 4.0) / 2.0
		_etiquette(fond, 18, milieu, str(r.signe), r.couleur, 40, "PlanJuilletPosteSigne", 800)
		_etiquette(fond, 64, milieu, str(q.nom), Charte.IVOIRE, 330, "PlanJuilletPosteNom", 700)
		_etiquette(fond, 404, milieu, str(r.mot).to_upper(), r.couleur, 150, "PlanJuilletPosteRepere", 800, 22)
		var partent := (q.partent as Array).size()
		var arrivent := (q.arrivent as Array).size()
		var mouv_x := zone.size.x - 24.0 - 24.0
		if arrivent > 0:
			_etiquette(fond, mouv_x - 70.0, milieu, "+%d" % arrivent, Charte.VERT_CLAIR, 70, "PlanJuilletPosteArrivent", 800, 24, HORIZONTAL_ALIGNMENT_RIGHT)
		if partent > 0:
			_etiquette(fond, mouv_x - 70.0 - (78.0 if arrivent > 0 else 0.0), milieu, "−%d" % partent, Charte.PERTE, 70, "PlanJuilletPostePartent", 800, 24, HORIZONTAL_ALIGNMENT_RIGHT)
		var bouton := Plan._bouton(fond, Rect2(0, 0, zone.size.x - 24.0, haut - 4.0), _filtrer.bind(app, -1 if choisi else k), "PlanJuilletPosteOuvrir_" + str(q.id), "", 12)
		bouton.accessibility_name = str(q.nom)
		bouton.tooltip_text = ""

static func _filtrer(app: Control, k: int) -> void:
	app.management_ui.roster[CLE_FILTRE] = k
	app._render(false)
