extends RefCounted
## Jauges réglementaires de la barre haute (maquette A choisie par Léo, 07/12/2026) : masse salariale / plafond et
## joueurs formés localement (JIFF, EQP) moyenne / exigé ; clic → petite fenêtre des trois saisons. Données :
## clubLife.jauges (native/engine/jauges-reglement.cjs), absent sans aucune des deux règles.
## Écrans de signature : appeler `apres_signature` pendant la construction de la page (la barre existe déjà) ; la jauge
## montre « avant › après » et sa fenêtre « APRÈS SIGNATURE ». Le rendu suivant de la coque l'efface.
const LF = preload("res://ui/libelles_finance.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/game_skin.gd")
const Outils = preload("res://ui/immersive08/shell_outils.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
const Selections = preload("res://ui/international_view.gd")

const NOEUD := "ImmersiveGauges"
const FENETRE := "GaugeWindow"
const LARGEUR_MASSE := 190.0
const LARGEUR_QUOTA := 168.0
const ECART := 8.0
const HAUTEUR := 56.0
const FENETRE_L := 640.0
const SEMAINES := 52.0
const FEUILLE := 23.0
const FOND := Color("172527")
const CREUX := Color("2a3637")

## Barre remplie : part pleine, supplément hachuré (« après »), repère ivoire du plafond ou de l'exigence.
class Jauge extends Control:
	var part := 0.0
	var ajout := 0.0
	var repere := 0.0
	var couleur := Color.WHITE
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _pilule(rect: Rect2, teinte: Color) -> void:
		var box := StyleBoxFlat.new()
		box.bg_color = teinte
		box.set_corner_radius_all(ceili(rect.size.y / 2.0))
		draw_style_box(box, rect)
	func _draw() -> void:
		var haut := size.y * .6
		var y := (size.y - haut) / 2.0
		_pilule(Rect2(0, y, size.x, haut), CREUX)
		var plein := size.x * clampf(part, 0.0, 1.0)
		if plein > 0.0: _pilule(Rect2(0, y, maxf(haut, plein), haut), couleur)
		if ajout > 0.0:
			var fin := size.x * clampf(part + ajout, 0.0, 1.0)
			var debut := minf(plein, fin - haut)
			draw_rect(Rect2(debut, y, fin - debut, haut), couleur)
			var x := debut
			while x < fin:
				draw_line(Vector2(x, y + haut), Vector2(minf(x + haut * .6, fin), y), Charte.IVOIRE, maxf(1.0, haut * .3))
				x += maxf(4.0, haut * .8)
		if repere > 0.0:
			var large := maxf(2.0, size.y * .22)
			draw_rect(Rect2(size.x * clampf(repere, 0.0, 1.0) - large / 2.0, 0, large, size.y), Charte.IVOIRE)

# --- Données -------------------------------------------------------------------------------------------------------------

static func _nombre(valeur: Variant) -> bool:
	return valeur is int or valeur is float

static func donnees(app: Control) -> Dictionary:
	if Selections.nation_only(app.model): return {}
	var vie: Variant = app.model.get("clubLife")
	var vue: Variant = (vie as Dictionary).get("jauges") if vie is Dictionary else null
	if not vue is Dictionary or not (vue as Dictionary).get("seasons") is Array or (vue.seasons as Array).is_empty(): return {}
	return vue

static func a_masse(vue: Dictionary) -> bool:
	return not vue.is_empty() and _nombre(vue.seasons[0].get("wageBill")) and _nombre(vue.seasons[0].get("cap"))

static func a_quota(vue: Dictionary) -> bool:
	return vue.get("quota") is Dictionary

## Place prise dans la barre (0 : aucune règle, la barre ne change pas).
static func largeur(vue: Dictionary) -> float:
	var total := 0.0
	if a_masse(vue): total += LARGEUR_MASSE
	if a_quota(vue): total += LARGEUR_QUOTA + (ECART if total > 0.0 else 0.0)
	return total

## Statut du joueur pour le quota du club : true, false, ou null si inconnu.
static func local_de(app: Control, player_id: String) -> Variant:
	for liste: String in ["market", "squad"]:
		for p: Variant in app.model.get(liste, []):
			if p is Dictionary and str(p.get("id", "")) == player_id and p.get("quota") is Dictionary: return bool(p.quota.get("ok", false))
	var vue := donnees(app)
	# Joueur d'un autre club (achat, pré-contrat) : jauges.locaux.
	var locaux: Variant = vue.get("locaux")
	if locaux is Dictionary and locaux.has(player_id): return bool(locaux[player_id])
	if not a_quota(vue) or str(vue.quota.get("kind", "jiff")) != "jiff": return null
	var centre: Variant = app.model.get("clubLife", {}).get("academyFollowUp", {}).get("players", [])
	for p: Variant in centre:
		if p is Dictionary and str(p.get("id", "")) == player_id and p.get("jiff") is Dictionary: return bool(p.jiff.get("status", false))
	return null

static func teinte_masse(masse: float, plafond: float) -> Color:
	if masse > plafond: return Pieces.ROUGE
	return Pieces.ORANGE if masse >= plafond * .9 else Pieces.VERT

static func teinte_quota(valeur: float, exige: float) -> Color:
	if valeur < exige: return Pieces.ROUGE
	return Pieces.ORANGE if valeur <= exige + 2.0 else Pieces.VERT

static func millions(valeur: float, decimales: int = 1) -> String:
	return ("%.*f" % [decimales, valeur / 1000000.0]).replace(".", ",")

static func moyenne(valeur: float) -> String:
	return ("%.1f" % valeur).replace(".", ",")

static func saison_courte(saison: Variant) -> String:
	var texte := G.season_label(int(saison) if _nombre(saison) else saison)
	return texte.substr(0, 4) + "-" + texte.substr(7, 2) if texte.length() == 9 else texte

## La feuille affichée est celle du club (la feuille de la sélection a sa propre route, « Sélections »).
static func _sur_composition(app: Control) -> bool:
	return str(app.route) == "Composition"

## Saisons touchées par une signature : immédiate de d saisons → 0 à d−1 ; différée → 1 à d.
static func _touchee(apercu: Dictionary, decalage: int) -> bool:
	if apercu.is_empty(): return false
	var debut := 1 if bool(apercu.differe) else 0
	return decalage >= debut and decalage < debut + int(apercu.saisons)

## Joueur déjà compté la saison `decalage` (prolongation).
static func _deja(apercu: Dictionary, decalage: int) -> bool:
	return not apercu.is_empty() and decalage < int(apercu.sous_contrat)

## Ce que la signature ajoute à la masse annuelle de la saison `decalage`.
static func _ajout(apercu: Dictionary, decalage: int) -> float:
	if not _touchee(apercu, decalage): return 0.0
	return float(apercu.annuel) - (float(apercu.ancien) if _deja(apercu, decalage) else 0.0)

static func _signe(valeur: float) -> String:
	return ("−" if valeur < 0.0 else "+") + millions(absf(valeur), 2)

# --- Barre haute ---------------------------------------------------------------------------------------------------------

## Pose les jauges dans la barre, bord droit `droite` ; renvoie la largeur prise.
static func poser(barre: Control, app: Control, droite: float, haut_barre: float) -> float:
	var vue := donnees(app)
	var total := largeur(vue)
	if total <= 0.0: return 0.0
	var zone := Control.new()
	zone.name = NOEUD
	zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	barre.add_child(zone)
	D.place(zone, Rect2(droite - total, (haut_barre - HAUTEUR) / 2.0, total, HAUTEUR))
	_remplir(zone, app, {})
	return total

## Point d'entrée des écrans de signature. `salaire_hebdo` en euros par semaine ; `local` : true/false (formé
## localement) ou null ; `differe` : arrivée à la saison suivante. `ouvrir` : ouvre aussitôt la fenêtre.
## Prolongation : `ancien` {salaire (hebdo), saisons (déjà sous contrat, saison en cours comprise)} : sur ces saisons le
## joueur est déjà compté, seul l'écart de salaire s'ajoute.
## `hors_plafond` (joker médical) : le joueur compte au quota, son salaire pas à la masse.
static func apres_signature(app: Control, salaire_hebdo: float, saisons: int, local: Variant, differe: bool = false, ouvrir: bool = false, ancien: Dictionary = {}, hors_plafond: bool = false) -> void:
	if salaire_hebdo <= 0.0 or saisons < 1 or not is_instance_valid(app.root_content): return
	var zone := app.root_content.find_child(NOEUD, true, false) as Control
	if zone == null: return
	var apercu := {"annuel": 0.0 if hors_plafond else salaire_hebdo * SEMAINES, "saisons": saisons, "local": local, "differe": differe,
		"ancien": float(ancien.get("salaire", 0)) * SEMAINES, "sous_contrat": int(ancien.get("saisons", 0))}
	_remplir(zone, app, apercu)
	if ouvrir: _ouvrir.call_deferred(app, zone.get_child(0) as Button, "masse" if a_masse(donnees(app)) else "quota", apercu)

## Engagement abandonné sans changer de page : la barre revient à l'état du club.
static func retirer(app: Control) -> void:
	if not is_instance_valid(app) or not is_instance_valid(app.root_content): return
	var zone := app.root_content.find_child(NOEUD, true, false) as Control
	if zone != null and not zone.is_queued_for_deletion(): _remplir(zone, app, {})

static func _remplir(zone: Control, app: Control, apercu: Dictionary) -> void:
	for enfant: Node in zone.get_children():
		zone.remove_child(enfant)
		enfant.queue_free()
	var vue := donnees(app)
	var x := 0.0
	if a_masse(vue):
		_jauge_masse(zone, app, vue, x, apercu)
		x += LARGEUR_MASSE + ECART
	if a_quota(vue): _jauge_quota(zone, app, vue, x, apercu)

static func _bouton(zone: Control, app: Control, id: String, x: float, large: float, genre: String, apercu: Dictionary) -> Button:
	var bouton := Outils._shell_button(id, false, 14.0)
	var allume := not apercu.is_empty()
	var fond := Outils._style(FOND.lightened(.06) if allume else FOND, 14.0, Charte.IVOIRE if allume else Color.TRANSPARENT, 2)
	bouton.add_theme_stylebox_override("normal", fond)
	bouton.add_theme_stylebox_override("hover", Outils._style(FOND.lightened(.1), 14.0, Charte.IVOIRE if allume else Charte.FILET, 2))
	bouton.set_meta("apercu", apercu)
	zone.add_child(bouton)
	D.place(bouton, Rect2(x, 0, large, HAUTEUR))
	bouton.pressed.connect(func(): _ouvrir(app, bouton, genre, apercu))
	return bouton

## Ligne de chiffres de la jauge : [nom, texte, couleur, taille] ; resserrée jusqu'au plancher pour tenir.
static func _chiffres(bouton: Button, large: float, icone: String, morceaux: Array) -> void:
	var image := C.icon(icone, 20, Charte.IVOIRE_2)
	bouton.add_child(image)
	D.place(image, Rect2(10, 9, 20, 20))
	var place := large - 36.0 - 8.0
	var reduction := 0.0
	while reduction < 10.0 and _largeur_morceaux(morceaux, reduction) > place: reduction += 1.0
	# Plancher des polices atteint (1280) : le rappel « / plafond » tombe, il reste dans la fenêtre.
	if morceaux.size() > 2 and _largeur_morceaux(morceaux, reduction) > place: morceaux.pop_back()
	var x := 36.0
	for m: Array in morceaux:
		var taille := float(m[3]) - reduction
		var police: Font = Charte.TITRE_EXTRA
		var l := Outils._rw(police, str(m[1]), taille) + 2.0
		var etiquette := Outils._label(bouton, Rect2(x, 2, l, 34), str(m[1]), taille, m[2], police)
		etiquette.name = str(m[0])
		x += l + 4.0

static func _largeur_morceaux(morceaux: Array, reduction: float) -> float:
	var total := 0.0
	for m: Array in morceaux: total += Outils._rw(Charte.TITRE_EXTRA, str(m[1]), float(m[3]) - reduction) + 6.0
	return total

static func _barre(parent: Control, rect: Rect2, part: float, repere: float, couleur: Color, ajout: float = 0.0) -> Jauge:
	var barre := Jauge.new()
	barre.name = "JaugeBarre"
	barre.part = part
	barre.ajout = ajout
	barre.repere = repere
	barre.couleur = couleur
	parent.add_child(barre)
	D.place(barre, rect)
	return barre

## Échelle de la masse : le plafond à 11/12 de la barre, ou la masse elle-même au-delà.
static func _echelle(masse: float, plafond: float) -> float:
	return maxf(plafond * 12.0 / 11.0, maxf(masse, 1.0))

static func _jauge_masse(zone: Control, app: Control, vue: Dictionary, x: float, apercu: Dictionary) -> void:
	var bouton := _bouton(zone, app, "ImmersiveGaugeWage", x, LARGEUR_MASSE, "masse", apercu)
	# La saison montrée est la première que la signature touche (la suivante pour une arrivée différée).
	var decalage := 0
	if not apercu.is_empty() and bool(apercu.differe) and vue.seasons.size() > 1 and _nombre(vue.seasons[1].get("cap")): decalage = 1
	var saison: Dictionary = vue.seasons[decalage]
	var masse := float(saison.wageBill)
	var plafond := float(saison.cap)
	var apres := masse + _ajout(apercu, decalage)
	var morceaux := []
	if _touchee(apercu, decalage):
		var decimales := 2 if millions(masse) == millions(apres) else 1
		morceaux.append(["JaugeValeur", millions(masse, decimales), Charte.IVOIRE, 26])
		morceaux.append(["JaugeFleche", "›", Charte.IVOIRE_3, 22])
		morceaux.append(["JaugeApres", millions(apres, decimales), teinte_masse(apres, plafond), 26])
		morceaux.append(["JaugeUnite", saison_courte(saison.season).substr(2) if decalage > 0 else "/ " + millions(plafond).trim_suffix(",0"), Charte.IVOIRE_2, 19])
	else:
		morceaux.append(["JaugeValeur", millions(masse), teinte_masse(masse, plafond), 26])
		morceaux.append(["JaugeUnite", "/ %s M€" % millions(plafond), Charte.IVOIRE_2, 19])
	_chiffres(bouton, LARGEUR_MASSE, "money", morceaux)
	var echelle := _echelle(apres, plafond)
	_barre(bouton, Rect2(12, 37, LARGEUR_MASSE - 24, 14), masse / echelle, plafond / echelle, teinte_masse(apres, plafond), (apres - masse) / echelle)
	bouton.accessibility_name = "Masse salariale · joueurs · %s sur %s M€" % [millions(apres), millions(plafond)]
	bouton.tooltip_text = bouton.accessibility_name

## Moyenne de saison et, sur la Composition avant une journée de championnat, la moyenne après ce match.
static func _jauge_quota(zone: Control, app: Control, vue: Dictionary, x: float, apercu: Dictionary) -> void:
	var bouton := _bouton(zone, app, "ImmersiveGaugeQuota", x, LARGEUR_QUOTA, "quota", apercu)
	var quota: Dictionary = vue.quota
	var exige := float(quota.target)
	var connue := _nombre(quota.get("average"))
	var actuelle := float(quota.average) if connue else 0.0
	var match_compte := _sur_composition(app) and bool(quota.get("nextIsLeague", false)) and apercu.is_empty()
	var morceaux := [["JaugeValeur", moyenne(actuelle) if connue else "—", teinte_quota(actuelle, exige) if connue else Charte.IVOIRE_2, 26]]
	var valeur := actuelle
	if match_compte:
		valeur = float(quota.averageAfter)
		morceaux.append(["JaugeFleche", "›", Charte.IVOIRE_3, 22])
		morceaux.append(["JaugeApres", moyenne(valeur), teinte_quota(valeur, exige), 26])
	else:
		morceaux.append(["JaugeUnite", "/ %d" % int(exige), Charte.IVOIRE_2, 19])
	_chiffres(bouton, LARGEUR_QUOTA, "shield", morceaux)
	_barre(bouton, Rect2(12, 37, LARGEUR_QUOTA - 24, 14), valeur / FEUILLE, exige / FEUILLE, teinte_quota(valeur, exige) if connue or match_compte else CREUX)
	bouton.accessibility_name = "%s · moyenne %s, %d exigés" % [str(quota.label), moyenne(valeur) if connue or match_compte else "à venir", int(exige)]
	bouton.tooltip_text = bouton.accessibility_name

# --- Petite fenêtre ------------------------------------------------------------------------------------------------------

static func _pastille(parent: Control, id: String, droite: float, y: float, texte: String, couleur: Color, pleine: bool = false, a_gauche: bool = false) -> float:
	var l := Outils._rw(Charte.TITRE_EXTRA, texte, 20) + 22.0
	var fond := Panel.new()
	fond.name = id
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.add_theme_stylebox_override("panel", Outils._style(couleur if pleine else Charte.PANNEAU.lerp(couleur, .2), Charte.RAYON_PILULE))
	parent.add_child(fond)
	D.place(fond, Rect2(droite if a_gauche else droite - l, y, l, 30))
	var etiquette := Outils._label(fond, Rect2(0, 0, l, 30), texte, 20, Charte.PANNEAU if pleine else couleur, Charte.TITRE_EXTRA, HORIZONTAL_ALIGNMENT_CENTER)
	etiquette.name = "Texte"
	return l

static func _entete(parent: Control, x: float, y: float, l: float, texte: String, id: String = "") -> void:
	var etiquette := Outils._label(parent, Rect2(x, y, l, 30), texte.to_upper(), 17, Charte.IVOIRE_2, C.BOLD)
	if not id.is_empty(): etiquette.name = id

static func _ouvrir(app: Control, source: Button, genre: String, apercu: Dictionary) -> void:
	if not is_instance_valid(source) or not is_instance_valid(app.root_content): return
	var plan := app.root_content.find_child("ImmersiveLayout", true, false) as Control
	var vue := donnees(app)
	if plan == null or vue.is_empty(): return
	var ancienne := plan.find_child(FENETRE, false, false)
	if ancienne != null:
		ancienne.name = FENETRE + "Fermee"
		ancienne.remove_from_group(PetiteFenetre.GROUPE)
		ancienne.queue_free()
	var masse := a_masse(vue)
	var quota: Dictionary = vue.quota if a_quota(vue) else {}
	var composition := apercu.is_empty() and genre == "quota" and _sur_composition(app)
	var tete := 60.0 + (56.0 if apercu.is_empty() and genre == "quota" else 0.0)
	var hauteur: float = tete + 34.0 + 48.0 * vue.seasons.size() + 8.0
	var large := FENETRE_L if masse and not quota.is_empty() else (FENETRE_L - 140.0 if masse else 400.0)

	var calque := Control.new()
	calque.name = FENETRE
	calque.z_index = 20
	plan.add_child(calque)
	calque.size = plan.size
	var allume := source.get_theme_stylebox("normal")
	source.add_theme_stylebox_override("normal", Outils._style(FOND.lightened(.06), 14.0, Charte.IVOIRE, 2))
	var fermer := func():
		if is_instance_valid(source):
			source.add_theme_stylebox_override("normal", allume)
			source.grab_focus()
		if is_instance_valid(calque): calque.queue_free()
	PetiteFenetre.enregistrer(calque, fermer)
	var voile := Button.new()
	voile.name = FENETRE + "Voile"
	voile.focus_mode = Control.FOCUS_NONE
	for etat: String in ["normal", "hover", "pressed"]:
		var sombre := StyleBoxFlat.new()
		sombre.bg_color = Color(Charte.NUIT, .3)
		voile.add_theme_stylebox_override(etat, sombre)
	voile.pressed.connect(func(): PetiteFenetre.fermer_derniere(calque.get_tree()))
	calque.add_child(voile)
	voile.size = plan.size

	var repere := plan.get_global_transform().affine_inverse() * source.get_global_transform() * Vector2(source.size.x / 2.0, source.size.y)
	var centre := repere.x / C.density
	var bas := repere.y / C.density
	var x := clampf(centre - large / 2.0, 12.0, plan.size.x / C.density - large - 12.0)
	var fond := Panel.new()
	fond.name = FENETRE + "Panneau"
	fond.mouse_filter = Control.MOUSE_FILTER_STOP
	var cadre := Outils._style(Charte.PANNEAU, 16.0, Charte.FILET, 2)
	cadre.shadow_color = Color(0, 0, 0, .55)
	cadre.shadow_size = C.px(24)
	fond.add_theme_stylebox_override("panel", cadre)
	calque.add_child(fond)
	D.place(fond, Rect2(x, bas + 12.0, large, hauteur))
	var bec := Polygon2D.new()
	bec.color = Charte.FILET
	bec.polygon = PackedVector2Array([Vector2(centre - 12, bas + 13) * C.density, Vector2(centre, bas + 1) * C.density, Vector2(centre + 12, bas + 13) * C.density])
	calque.add_child(bec)

	var titre := "APRÈS SIGNATURE" if not apercu.is_empty() else ("AVEC CE XV" if composition else (LF.libelle("salaires_contrats").to_upper() if genre == "masse" else str(quota.label)))
	var image := C.icon("money" if genre == "masse" and apercu.is_empty() else "shield", 24, Charte.IVOIRE)
	fond.add_child(image)
	D.place(image, Rect2(18, 18, 24, 24))
	var intitule := Outils._label(fond, Rect2(50, 10, Outils._rw(Charte.TITRE_EXTRA, titre, 28) + 4, 42), titre, 28, Charte.IVOIRE, Charte.TITRE_EXTRA)
	intitule.name = FENETRE + "Titre"
	var droite := large - 16.0
	if not apercu.is_empty():
		if not quota.is_empty() and apercu.local != null:
			droite -= _pastille(fond, "GaugeSignatureQuota", droite, 16, str(quota.label) + " ✓" if bool(apercu.local) else "Non " + str(quota.label), Pieces.VERT if bool(apercu.local) else Charte.IVOIRE_2, bool(apercu.local)) + 8.0
		if masse: _pastille(fond, "GaugeSignatureWage", droite, 16, "%s M€" % _signe(_ajout(apercu, 1 if bool(apercu.differe) else 0)), Pieces.ORANGE)
	elif composition:
		_pastille(fond, "GaugeSheet", droite, 16, "%d %s / %d" % [int(quota.effective), str(quota.label), int(FEUILLE)], teinte_quota(float(quota.effective), float(quota.target)), true)
	elif genre == "masse":
		var marge := float(vue.seasons[0].cap) - float(vue.seasons[0].wageBill)
		_pastille(fond, "GaugeMargin", droite, 16, "Marge %s M€" % millions(marge).replace("-", "−"), teinte_masse(float(vue.seasons[0].wageBill), float(vue.seasons[0].cap)))

	if apercu.is_empty() and genre == "quota": _ligne_moyenne(fond, large, quota, composition and bool(quota.get("nextIsLeague", false)))
	_tableau(fond, tete, large, vue, apercu)

static func _ligne_moyenne(fond: Control, large: float, quota: Dictionary, match_compte: bool) -> void:
	var exige := float(quota.target)
	var connue := _nombre(quota.get("average"))
	var actuelle := float(quota.average) if connue else 0.0
	var x := 18.0
	_entete(fond, x, 66, 100, "Moyenne")
	x += Outils._rw(C.BOLD, "MOYENNE", 17) + 12.0
	var texte := moyenne(actuelle) if connue else "—"
	var l := Outils._rw(Charte.TITRE_EXTRA, texte, 30) + 4.0
	Outils._label(fond, Rect2(x, 60, l, 42), texte, 30, Charte.IVOIRE if match_compte else teinte_quota(actuelle, exige), Charte.TITRE_EXTRA).name = "GaugeAverage"
	x += l + 8.0
	var valeur := actuelle
	if match_compte:
		valeur = float(quota.averageAfter)
		Outils._label(fond, Rect2(x, 60, 18, 42), "›", 24, Charte.IVOIRE_3, Charte.TITRE_EXTRA)
		x += 22.0
		var apres := moyenne(valeur)
		var la := Outils._rw(Charte.TITRE_EXTRA, apres, 38) + 4.0
		Outils._label(fond, Rect2(x, 56, la, 50), apres, 38, teinte_quota(valeur, exige), Charte.TITRE_EXTRA).name = "GaugeAverageAfter"
		x += la + 10.0
		if connue and absf(valeur - actuelle) >= .05:
			var monte := valeur > actuelle
			x += _pastille(fond, "GaugeDelta", x, 66, ("▲ " if monte else "▼ ") + moyenne(absf(valeur - actuelle)), Pieces.VERT if monte else Pieces.ROUGE, false, true) + 10.0
	var fin := large - 18.0 - Outils._rw(C.BOLD, "MIN %d" % int(exige), 17) - 10.0
	if fin - x > 60.0: _barre(fond, Rect2(x + 6, 74, fin - x - 12, 16), valeur / FEUILLE, exige / FEUILLE, teinte_quota(valeur, exige) if connue or match_compte else CREUX)
	_entete(fond, fin, 66, large - fin - 8.0, "Min %d" % int(exige))

static func _tableau(fond: Control, y: float, large: float, vue: Dictionary, apercu: Dictionary) -> void:
	var masse := a_masse(vue)
	var quota: Dictionary = vue.quota if a_quota(vue) else {}
	var colonne_quota := large - 140.0 if masse else 150.0
	var bandeau := ColorRect.new()
	bandeau.color = FOND
	bandeau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.add_child(bandeau)
	D.place(bandeau, Rect2(2, y, large - 4, 32))
	_entete(fond, 18, y + 1, 90, "Saison")
	if masse: _entete(fond, 130, y + 1, 260, "Masse / %s M€" % millions(float(vue.seasons[0].cap)), "GaugeColumnWage")
	if not quota.is_empty(): _entete(fond, colonne_quota, y + 1, 130, "%s / %d" % [str(quota.label), int(quota.target)], "GaugeColumnQuota")
	y += 34.0
	for i in vue.seasons.size():
		var saison: Dictionary = vue.seasons[i]
		var ligne := Control.new()
		ligne.name = "GaugeSeason%d" % i
		ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fond.add_child(ligne)
		D.place(ligne, Rect2(0, y, large, 48))
		if i % 2 == 1:
			var raie := ColorRect.new()
			raie.color = FOND
			raie.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ligne.add_child(raie)
			D.place(raie, Rect2(2, 0, large - 4, 48))
		Outils._label(ligne, Rect2(18, 0, 104, 48), saison_courte(saison.season), 24, Charte.IVOIRE, C.BOLD).name = "GaugeSeasonName"
		var touchee := _touchee(apercu, i)
		if masse:
			var valeur := float(saison.wageBill)
			var apres := valeur + _ajout(apercu, i)
			var fin_barre := large - 140.0 - (190.0 if not quota.is_empty() else 50.0)
			if quota.is_empty(): fin_barre = large - 190.0
			var depart := fin_barre + 10.0
			if _nombre(saison.get("cap")):
				var plafond := float(saison.cap)
				var echelle := _echelle(apres, plafond)
				_barre(ligne, Rect2(130, 16, fin_barre - 130, 16), valeur / echelle, plafond / echelle, teinte_masse(apres, plafond), (apres - valeur) / echelle)
			var couleur := teinte_masse(apres, float(saison.cap)) if _nombre(saison.get("cap")) else Charte.IVOIRE
			var texte := millions(apres)
			var l := Outils._rw(Charte.TITRE_EXTRA, texte, 28) + 4.0
			Outils._label(ligne, Rect2(depart, 0, l, 48), texte, 28, couleur, Charte.TITRE_EXTRA).name = "GaugeSeasonWage"
			var suite := _signe(_ajout(apercu, i)) if touchee else "M€"
			Outils._label(ligne, Rect2(depart + l + 4, 2, 80, 48), suite, 18, Charte.IVOIRE_2, C.BOLD).name = "GaugeSeasonUnit"
		if not quota.is_empty():
			var plus := 1 if touchee and apercu.local == true and not _deja(apercu, i) else 0
			var nombre := int(saison.qualified) + plus
			var pastille := Panel.new()
			pastille.name = "GaugeSeasonQuota"
			pastille.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pastille.add_theme_stylebox_override("panel", Outils._style(teinte_quota(nombre, float(quota.target)), Charte.RAYON_PILULE))
			ligne.add_child(pastille)
			D.place(pastille, Rect2(colonne_quota, 9, 52, 30))
			var chiffre := Outils._label(pastille, Rect2(0, 0, 52, 30), str(nombre), 22, Charte.PANNEAU, Charte.TITRE_EXTRA, HORIZONTAL_ALIGNMENT_CENTER)
			chiffre.name = "Texte"
			if plus > 0: _pastille(ligne, "GaugeSeasonPlus", colonne_quota + 62.0, 9, "+1", Pieces.VERT, false, true)
		y += 48.0
