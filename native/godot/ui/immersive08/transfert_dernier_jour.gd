extends RefCounted
## « Dernière minute » : le dernier jour des transferts (maquette C choisie par Léo le 08/12/2026, « appelle ça des transferts »).
## Sous-page du Recrutement (recruitment_pages.gd, page "dernier_jour"), ouverte par le courrier « Dernier jour des transferts »
## (club-mail.json, transferts_dernier_jour). Données : model.mutations.dernierJour (native/engine/dernier-jour-mutations.cjs).
## Bandeau jaune (compte à rebours en jours : le jeu n'a pas d'heure), « Pour tes joueurs » (offres de dernière minute,
## Accepter / Refuser en un clic par `sale_answer`, la commande des offres reçues), fil filtrable (Tout, Accords, Rumeurs,
## Mon club) avec les pastilles des autres échéances, bandeau défilant en pied. Le fil est daté (jour), jamais à l'heure.
## Page sans défilement : le fil garde les lignes qui tiennent (les plus récentes). Noms de nœuds `DernierJour_<id>`.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const T = preload("res://ui/immersive08/transfert_kit.gd")
const G = preload("res://ui/game_skin.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Ferme = preload("res://ui/ferme.gd")

const LARGEUR := 2248.0
const BAS := 1146.0
## Jaune du bandeau de la maquette C (choix de Léo), encre sombre dessus.
const JAUNE := Color("ffd21e")
const ORANGE := Color("ffab2e")
const LIGNE_OFFRE := 84.0
const LIGNE_FIL := 60.0
const TICKER := 56.0
const FILTRES := [["tout", "Tout"], ["accords", "Accords"], ["rumeurs", "Rumeurs"], ["mon_club", "Mon club"]]
const COULEUR_TYPE := {"temps-fort": Pieces.BLEU, "offre": ORANGE, "rumeur": Pieces.VIOLET, "accord": Pieces.VERT, "accepte": Pieces.VERT,
	"refuse": Pieces.ROUGE, "expiree": Charte.IVOIRE_3, "retiree": Charte.IVOIRE_3, "dementi": Charte.IVOIRE_3}
const MOT_ETAT := {"acceptee": "Acceptée", "refusee": "Refusée", "expiree": "Sans réponse", "retiree": "Retirée"}
const COULEUR_ETAT := {"acceptee": Pieces.VERT, "refusee": Pieces.ROUGE, "expiree": Charte.IVOIRE_3, "retiree": Charte.IVOIRE_3}

static func vue(app: Control) -> Dictionary:
	var calendrier: Variant = app.model.get("mutations")
	var d: Variant = calendrier.get("dernierJour") if calendrier is Dictionary else null
	return d if d is Dictionary else {}

static func filtre(app: Control) -> String:
	return str(app.management_ui.get("dernier_jour_filtre", "tout"))

## Page entière, posée sous le lien « ← Retour » (y 0-44) : 2248 × 1146 unités comme les écrans de transfert ; le bandeau
## défilant est ensuite calé sur le bas visible de la zone de contenu (_caler, après la mise en page de la coque).
static func construire(app: Control, page: Control) -> void:
	var d := vue(app)
	page.set_meta("dernier_jour", {"etat": str(d.get("etat", "")), "offres": (d.get("offres", []) as Array).size() if d.get("offres") is Array else 0})
	var y := _bandeau(page, d)
	y = _offres(app, page, d, y + 26.0)
	_fil(app, page, d, y + 24.0, BAS - TICKER - 12.0)
	_ticker(app, page, d)

## Bandeau défilant posé au bas visible de la zone qui défile (jamais plus haut que BAS, jamais au-delà du visible : aucun
## défilement, la taille minimale de la page ne change pas). La coque est reconstruite à chaque rendu : on attend sa mise en page.
static func _caler(fond: Control) -> void:
	for i in 2:
		if not is_instance_valid(fond) or not fond.is_inside_tree(): return
		await fond.get_tree().process_frame
	if not is_instance_valid(fond) or not fond.is_inside_tree(): return
	var zone: Node = fond.get_parent()
	while zone != null and not zone is ScrollContainer: zone = zone.get_parent()
	if zone == null: return
	var page := fond.get_parent() as Control
	var bas_local := (page.get_global_transform().affine_inverse() * Vector2(0, (zone as ScrollContainer).get_global_rect().end.y)).y
	var y := bas_local - fond.size.y - C.px(8)
	if y > fond.position.y: fond.position.y = y

# --- Bandeau jaune ---------------------------------------------------------------------------------------------------------

static func _bandeau(page: Control, d: Dictionary) -> float:
	var zone := Rect2(0, 56, LARGEUR, 120)
	var fond := D.rect(page, zone, JAUNE, Charte.RAYON_CARTE)
	fond.name = "DernierJour_bandeau"
	var titre := D.text(fond, 34, 94, "DERNIÈRE MINUTE", 76, Charte.ENCRE, 800, 760)
	titre.add_theme_font_override("font", Charte.TITRE_EXTRA)
	titre.name = "DernierJour_titre"
	var etat := str(d.get("etat", ""))
	var restants := int(d.get("restants", 0)) if d.get("restants") != null else -1
	var mot := "TRANSFERTS · CLOS" if etat == "clos" else "TRANSFERTS · J-%d" % maxi(0, restants)
	var largeur := Charte.TITRE_EXTRA.get_string_size(mot, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(30))).x / C.density + 36.0
	var x_pilule := 34.0 + Charte.TITRE_EXTRA.get_string_size("DERNIÈRE MINUTE", HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(76))).x / C.density + 36.0
	var pilule := D.rect(fond, Rect2(x_pilule, 34, largeur, 52), Charte.ENCRE, Charte.RAYON_PETIT)
	pilule.name = "DernierJour_pastille"
	var texte := D.text(pilule, 18, 38, mot, 30, JAUNE, 800, largeur)
	texte.add_theme_font_override("font", Charte.TITRE_EXTRA)
	texte.name = "DernierJour_pastilleTexte"
	# Compte à rebours en jours (le jeu n'a pas d'heure) : « MINUIT CE SOIR » le dernier jour, « J-n » avant, « CLOS » après.
	var grand := "MINUIT" if etat == "dernier-jour" and restants <= 0 else "CLOS" if etat == "clos" else "J-%d" % maxi(0, restants)
	var petit := "CE SOIR" if grand == "MINUIT" else str(d.get("finLabel", "")).to_upper()
	var petit_l := Charte.TITRE_EXTRA.get_string_size(petit, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(30))).x / C.density
	var bord := LARGEUR - 34.0 - petit_l
	var p := D.text(fond, bord, 86, petit, 30, Charte.ENCRE, 800, petit_l + 8)
	p.add_theme_font_override("font", Charte.TITRE_EXTRA)
	p.name = "DernierJour_reboursMot"
	var g_l := Charte.TITRE_EXTRA.get_string_size(grand, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(84))).x / C.density
	var g := D.text(fond, bord - 26.0 - g_l, 100, grand, 84, Charte.ENCRE, 800, g_l + 8)
	g.add_theme_font_override("font", Charte.TITRE_EXTRA)
	g.name = "DernierJour_rebours"
	return zone.end.y

# --- Pour tes joueurs ------------------------------------------------------------------------------------------------------

static func _offres(app: Control, page: Control, d: Dictionary, y: float) -> float:
	var offres: Array = d.get("offres", []) if d.get("offres") is Array else []
	var ouvertes := offres.filter(func(o: Variant) -> bool: return o is Dictionary and str(o.get("etat", "")) == "ouverte").size()
	var entete := D.text(page, 24, y + 26, "POUR TES JOUEURS", 24, ORANGE, 800, 400)
	entete.add_theme_font_override("font", Charte.TITRE_EXTRA)
	entete.name = "DernierJour_offresTitre"
	var compte := D.rect(page, Rect2(24 + Kit.largeur("POUR TES JOUEURS", 24) * 1.02 + 12, y, 40, 36), ORANGE, Charte.RAYON_PETIT)
	compte.name = "DernierJour_offresCompte"
	compte.set_meta("n", ouvertes)
	D.text(compte, 20, 27, str(ouvertes), 22, Charte.ENCRE, 800, 40, HORIZONTAL_ALIGNMENT_CENTER).mouse_filter = Control.MOUSE_FILTER_IGNORE
	y += 50.0
	if offres.is_empty():
		var vide := D.rect(page, Rect2(0, y, LARGEUR, 70), Charte.PANNEAU, Charte.RAYON_CARTE)
		vide.name = "DernierJour_offres"
		T.pastille(vide, 24, 18, "Aucune offre", Charte.IVOIRE_3, "clock", "DernierJour_offresVide")
		return y + 70.0
	var visibles := mini(offres.size(), 3)
	var cadre := D.rect(page, Rect2(0, y, LARGEUR, visibles * LIGNE_OFFRE), Charte.PANNEAU, Charte.RAYON_CARTE)
	cadre.name = "DernierJour_offres"
	for i in visibles:
		if i > 0: D.line(cadre, Vector2(20, i * LIGNE_OFFRE), Vector2(LARGEUR - 20, i * LIGNE_OFFRE), Charte.FILET)
		_offre(app, cadre, i, i * LIGNE_OFFRE, offres[i])
	return y + visibles * LIGNE_OFFRE

static func _offre(app: Control, cadre: Control, i: int, y: float, o: Dictionary) -> void:
	var id := str(o.get("playerId", ""))
	var ligne := Control.new()
	ligne.name = "DernierJour_offre_%d" % i
	ligne.set_meta("offer_id", str(o.get("offerId", "")))
	ligne.set_meta("etat", str(o.get("etat", "")))
	ligne.mouse_filter = Control.MOUSE_FILTER_PASS
	cadre.add_child(ligne)
	D.place(ligne, Rect2(0, y, LARGEUR, LIGNE_OFFRE))
	# Visage cerclé d'orange, note du staff, nom (fiche) puis poste · âge · fin de contrat.
	D.rect(ligne, Rect2(22, 10, 64, 64), Color.TRANSPARENT, Charte.RAYON_PILULE, ORANGE)
	T.visage(app, ligne, Rect2(26, 14, 56, 56), id, {"nom": str(o.get("nom", ""))})
	var p := T.personne(app, id)
	var x := 104.0
	if not p.is_empty():
		Notation.pastille_note(ligne, x, 42, Notation.lettre_niveau(app.model, p, true), 40, "DernierJour_offre_%d_note" % i)
		x += 54.0
	var nom := Kit.casse(str(o.get("nom", "—")))
	T.nom(app, ligne, Rect2(x, 8, minf(Kit.largeur(nom, 24) + 16, 420), 40), nom, id, "DernierJour_offre_%d_nom" % i, 24, Charte.IVOIRE, Charte.TITRE_GRAS)
	var age: Variant = o.get("age")
	var fin: Variant = o.get("contractEnd")
	var details := str(o.get("poste", "")).to_upper()
	if age != null: details += " · %s ANS" % G.n(age)
	if fin != null: details += " · " + G.contract_year(fin)
	T.texte(ligne, x, 70, details, Charte.IVOIRE_2, 17, 440, HORIZONTAL_ALIGNMENT_LEFT, 600)
	# Club acheteur (écusson, nom vers sa fiche), montant, échéance de l'offre (le dernier jour à minuit).
	T.club(app, ligne, 700, 22, o.get("clubId"), str(o.get("club", "")), 40, 22, "DernierJour_offre_%d_club" % i)
	var montant := T.chiffre(ligne, 1180, 56, T.argent(o.get("montant", 0)), ORANGE, 36, 300, HORIZONTAL_ALIGNMENT_RIGHT)
	montant.name = "DernierJour_offre_%d_montant" % i
	var etat := str(o.get("etat", ""))
	if etat == "ouverte":
		T.pastille(ligne, 1500, 25, "Minuit", Pieces.ROUGE, "clock", "DernierJour_offre_%d_echeance" % i)
		var accepter := _bouton(ligne, Rect2(LARGEUR - 24 - 200 - 16 - 200, 18, 200, 50), "Accepter", Pieces.VERT, true, "DernierJour_offre_%d_accepter" % i, func():
			T.envoyer(app, "sale_answer", {"offerId": str(o.get("offerId", "")), "action": "accept", "confirmed": true}))
		var accord: Variant = o.get("accept")
		if accord is Dictionary and not bool(accord.get("available", true)):
			Ferme.si(accepter, true, load("res://ui/immersive08/transfert_vente.gd").motif_accepter(str(accord.get("reason", ""))), T.sans_mutations(str(accord.get("reason", ""))))
		_bouton(ligne, Rect2(LARGEUR - 24 - 200, 18, 200, 50), "Refuser", Pieces.ROUGE, false, "DernierJour_offre_%d_refuser" % i, func():
			T.envoyer(app, "sale_answer", {"offerId": str(o.get("offerId", "")), "action": "decline"}))
	else:
		var mot := str(MOT_ETAT.get(etat, etat.capitalize()))
		var forme := "check" if etat == "acceptee" else "glyphe:×" if etat == "refusee" else "clock"
		var largeur := Pieces.largeur_pastille(mot, "x")
		T.pastille(ligne, LARGEUR - 24 - largeur, 25, mot, COULEUR_ETAT.get(etat, Charte.IVOIRE_3), forme, "DernierJour_offre_%d_etat" % i)

## Bouton de la maquette : plein (Accepter, vert) ou à contour (Refuser, rouge), un clic envoie.
static func _bouton(parent: Control, zone: Rect2, libelle: String, couleur: Color, plein: bool, id: String, action: Callable) -> Button:
	var bouton := Kit.bouton_ivoire(parent, zone, libelle, action, id)
	bouton.accessibility_name = libelle
	bouton.add_theme_font_override("font", Charte.TITRE_EXTRA)
	for etat in ["normal", "hover", "pressed", "disabled"]:
		var fond := couleur if plein else Color.TRANSPARENT
		if etat in ["hover", "pressed"]: fond = couleur.lightened(.15) if plein else Color(couleur, .14)
		if etat == "disabled": fond = Charte.PANNEAU_3 if plein else Color.TRANSPARENT
		var style := C.box(fond, couleur if etat != "disabled" else Charte.FILET, Charte.RAYON_PILULE, 18)
		style.content_margin_top = C.px(6)
		style.content_margin_bottom = C.px(6)
		bouton.add_theme_stylebox_override(etat, Charte.sans_ombre(style))
	var encre := Charte.ENCRE if plein else couleur
	for cle in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: bouton.add_theme_color_override(cle, encre)
	bouton.add_theme_color_override("font_disabled_color", Charte.IVOIRE_3)
	return bouton

# --- Fil ---------------------------------------------------------------------------------------------------------------------

static func _garde(app: Control, x: Dictionary) -> bool:
	match filtre(app):
		"accords": return str(x.get("filtre", "")) == "accords"
		"rumeurs": return str(x.get("filtre", "")) == "rumeurs"
		"mon_club": return bool(x.get("monClub", false))
	return true

static func _fil(app: Control, page: Control, d: Dictionary, y: float, bas: float) -> void:
	var tous: Array = d.get("fil", []) if d.get("fil") is Array else []
	# Filtres (segments) : « FIL » puis Tout / Accords / Rumeurs / Mon club ; un clic filtre.
	var etiquette := D.text(page, 24, y + 30, "FIL", 22, Charte.IVOIRE_3, 800, 60)
	etiquette.add_theme_font_override("font", Charte.TITRE_EXTRA)
	var fond_filtres := D.rect(page, Rect2(80, y, 4, 44), Charte.PANNEAU, Charte.RAYON_PILULE)
	fond_filtres.name = "DernierJour_filtres"
	var x := 6.0
	var actif := filtre(app)
	for f: Array in FILTRES:
		var mot := str(f[1]).to_upper()
		var l := Charte.TITRE_EXTRA.get_string_size(mot, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(22))).x / C.density + 36.0
		var choisi := actif == str(f[0])
		var segment := D.rect(fond_filtres, Rect2(x, 4, l, 36), Charte.IVOIRE if choisi else Color.TRANSPARENT, Charte.RAYON_PILULE)
		segment.name = "DernierJour_filtre_" + str(f[0])
		segment.set_meta("actif", choisi)
		var t := D.text(segment, 18, 27, mot, 22, Charte.ENCRE if choisi else Charte.IVOIRE_2, 800, l)
		t.add_theme_font_override("font", Charte.TITRE_EXTRA)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cle := str(f[0])
		Pieces.rendre_cliquable(segment, Vector2(l, 36), func():
			app.management_ui["dernier_jour_filtre"] = cle
			app._render(false), "DernierJour_filtre_%s_lien" % cle, str(f[1]), "", Charte.RAYON_PILULE)
		x += l + 4.0
	D.place(fond_filtres, Rect2(80, y, x + 2.0, 44))
	# Autres échéances : pastilles grises, de la plus proche à la plus lointaine, calées à droite.
	var echeances: Array = d.get("echeances", []) if d.get("echeances") is Array else []
	var droite := LARGEUR
	for i in range(echeances.size() - 1, -1, -1):
		var e: Variant = echeances[i]
		if not e is Dictionary: continue
		var mot := "%s · %s" % [str(e.get("libelle", "")).to_upper(), T.date_courte(e.get("fin")).to_upper()]
		var l := Charte.TITRE_EXTRA.get_string_size(mot, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(20))).x / C.density + 28.0
		if droite - l < 80.0 + x + 40.0: break
		droite -= l
		var pilule := D.rect(page, Rect2(droite, y + 5, l, 34), Charte.PANNEAU_3, Charte.RAYON_PETIT)
		pilule.name = "DernierJour_echeance_" + str(e.get("id", i))
		var t := D.text(pilule, 14, 25, mot, 20, Charte.IVOIRE_2, 800, l)
		t.add_theme_font_override("font", Charte.TITRE_EXTRA)
		droite -= 8.0
	# Lignes : les plus récentes d'abord ; celles qui ne tiennent pas restent hors de l'écran (aucun défilement).
	var lignes: Array = tous.filter(func(e: Variant) -> bool: return e is Dictionary and _garde(app, e))
	var haut := y + 58.0
	var place := maxi(1, int((bas - haut) / LIGNE_FIL))
	var montrees := mini(place, lignes.size())
	var cadre := D.rect(page, Rect2(0, haut, LARGEUR, maxf(LIGNE_FIL, montrees * LIGNE_FIL)), Charte.PANNEAU, Charte.RAYON_CARTE)
	cadre.name = "DernierJour_fil"
	cadre.set_meta("lignes", montrees)
	cadre.set_meta("total", lignes.size())
	if lignes.is_empty():
		T.pastille(cadre, 24, 13, "Rien pour l’instant", Charte.IVOIRE_3, "clock", "DernierJour_filVide")
		return
	for i in montrees:
		_ligne_fil(app, cadre, i, i * LIGNE_FIL, lignes[i])

static func _ligne_fil(app: Control, cadre: Control, i: int, y: float, x: Dictionary) -> void:
	var type := str(x.get("type", ""))
	var mien := bool(x.get("monClub", false)) and type in ["offre", "accepte", "refuse", "expiree", "retiree"]
	var ligne := D.rect(cadre, Rect2(0, y, LARGEUR, LIGNE_FIL), Color(ORANGE, .07) if mien else Color.TRANSPARENT, Charte.RAYON_PETIT)
	ligne.name = "DernierJour_fil_%d" % i
	ligne.set_meta("type", type)
	ligne.set_meta("filtre", str(x.get("filtre", "")))
	ligne.mouse_filter = Control.MOUSE_FILTER_PASS
	if i > 0: D.line(cadre, Vector2(0, y), Vector2(LARGEUR, y), Charte.FILET)
	var date := D.text(ligne, 24, 39, T.date_courte(x.get("date")).to_upper(), 22, Charte.IVOIRE_2, 800, 110)
	date.add_theme_font_override("font", Charte.TITRE_EXTRA)
	var couleur: Color = COULEUR_TYPE.get(type, Charte.IVOIRE_2)
	var tag := D.rect(ligne, Rect2(150, 13, 124, 34), Charte.PANNEAU_3.lerp(couleur, .22), Charte.RAYON_PETIT)
	tag.name = "DernierJour_fil_%d_tag" % i
	var mot := D.text(tag, 62, 25, str(x.get("etiquette", "")), 18, couleur, 800, 124, HORIZONTAL_ALIGNMENT_CENTER)
	mot.add_theme_font_override("font", Charte.TITRE_EXTRA)
	mot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var titre := D.text(ligne, 296, 30, str(x.get("titre", "")), 24, Charte.IVOIRE, 800, 1500)
	titre.add_theme_font_override("font", Charte.TITRE_GRAS)
	titre.name = "DernierJour_fil_%d_titre" % i
	var sous := D.text(ligne, 296, 52, str(x.get("sous", "")), 15, Charte.IVOIRE_2, 700, 1500)
	sous.add_theme_font_override("font", Charte.TITRE_GRAS)
	var montant := int(x.get("montant", 0))
	if montant > 0:
		var somme := T.chiffre(ligne, LARGEUR - 24 - 300, 42, T.argent(montant), ORANGE if mien or type == "offre" else Charte.IVOIRE, 28, 300, HORIZONTAL_ALIGNMENT_RIGHT)
		somme.name = "DernierJour_fil_%d_montant" % i
	# Un clic sur la ligne ouvre la fiche du joueur concerné.
	var joueur := str(x.get("playerId", "")) if x.get("playerId") != null else ""
	if not joueur.is_empty():
		Pieces.rendre_cliquable(ligne, Vector2(LARGEUR, LIGNE_FIL), func(): T.ouvrir_fiche(app, joueur), "DernierJour_fil_%d_lien" % i, str(x.get("titre", "")), "", Charte.RAYON_PETIT)

# --- Bandeau défilant ----------------------------------------------------------------------------------------------------------

static func _ticker(app: Control, page: Control, d: Dictionary) -> void:
	var fond := D.rect(page, Rect2(0, BAS - TICKER, LARGEUR, TICKER), Charte.NUIT, 0)
	_caler(fond)
	fond.name = "DernierJour_ticker"
	fond.clip_contents = true
	D.rect(fond, Rect2(0, 0, LARGEUR, 4), JAUNE, 0)
	var fil: Array = d.get("fil", []) if d.get("fil") is Array else []
	var morceaux: Array[String] = []
	for x: Variant in fil.slice(0, 8):
		if x is Dictionary: morceaux.append("%s · %s" % [T.date_courte(x.get("date")).to_upper(), str(x.get("titre", "")).to_upper()])
	if morceaux.is_empty(): morceaux.append("DERNIÈRE MINUTE")
	var bande := Control.new()
	bande.name = "DernierJour_tickerBande"
	bande.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.add_child(bande)
	var x := 30.0
	# Deux tours de texte : la bande glisse d'un tour puis repart, sans saut visible.
	var tour := 0.0
	for passe in 2:
		for m: String in morceaux:
			var point := D.text(bande, x, 38, "●", 18, JAUNE, 800, 30)
			point.mouse_filter = Control.MOUSE_FILTER_IGNORE
			x += 40.0
			var t := D.text(bande, x, 38, m, 22, Charte.IVOIRE, 800, 1400)
			t.add_theme_font_override("font", Charte.TITRE_EXTRA)
			t.mouse_filter = Control.MOUSE_FILTER_IGNORE
			x += Charte.TITRE_EXTRA.get_string_size(m, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(22))).x / C.density + 40.0
		if passe == 0: tour = x - 30.0
	D.place(bande, Rect2(0, 0, x, TICKER))
	bande.set_meta("tour", tour)
	# Mouvement réduit (réglage d'accessibilité) : la bande reste immobile.
	var preferences: Variant = app.get("user_preferences")
	if preferences != null and bool(preferences.data.get("reduced_motion", false)): return
	var tween := bande.create_tween().set_loops()
	tween.tween_property(bande, "position:x", -C.px(tour), maxf(8.0, tour / 90.0)).from(0.0)
