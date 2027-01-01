extends RefCounted
## Dossier d'un joueur d'un autre club ou d'une piste de la relève (refonte du 01/01/2027, accord de Léo) : une vraie fiche.
## Bandeau : visage, club (écusson), niveau et potentiel en lettres du staff, offre. Onglet Profil : contrat, qualités du
## poste face à notre meilleur joueur, rang dans notre effectif. Les autres onglets détaillent. Lecture seule : ce que le
## staff n'a pas observé reste « ? » (mêmes lectures que le rapport du recruteur et la fiche).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Echelle = preload("res://ui/echelle_attributs.gd")
const Familiarite = preload("res://ui/familiarite_poste.gd")
const Visuel = preload("res://ui/immersive08/centre_visuel.gd")
const G = preload("res://ui/game_skin.gd")
const Rapport = preload("res://ui/immersive08/rapport_recruteur.gd")
const Prospect = preload("res://ui/prospect_profile.gd")
const Commune = preload("res://ui/immersive08/fiche_commune.gd")
const Sort = preload("res://ui/recruitment_sort.gd")
const Copy = preload("res://ui/management_copy.gd")
const Ferme = preload("res://ui/ferme.gd")

const LARGEUR := 2248.0
const HAUTEUR := 1000.0
const L := 2200.0
const Y_ONGLETS := 246.0
const H := 730.0

static func construire(app: Control, cadre: Control, titre: Label, courant: Dictionary) -> void:
	D.place(cadre, Rect2(0, 146, LARGEUR, HAUTEUR))
	var source := str(courant.get("source", ""))
	var id := str(courant.get("id", ""))
	var p: Dictionary = Prospect.projected_person(app, source, id)
	if p.is_empty():
		D.text(cadre, 24, 60, "Ce dossier n’est plus disponible.", 22, Charte.IVOIRE_2, 600, 1200)
		return
	titre.text = ("Dossier · " + str(p.get("name", ""))).to_upper()
	var entre_clubs := source == "interclub"
	# Qualités lues dans la fiche du club vendeur (demandée à l'ouverture, la réponse reconstruit la page).
	if entre_clubs and not Prospect.qualites_visibles(p): Prospect.demander_qualites(app, p)
	var r: Dictionary = Rapport.lire(app, p)
	_bandeau(app, cadre, r, courant, entre_clubs)
	var onglets := TabContainer.new()
	onglets.name = "ProspectProfileTabs"
	onglets.tabs_visible = false
	onglets.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	cadre.add_child(onglets)
	D.place(onglets, Rect2(24, Y_ONGLETS, L, H))
	_profil(app, _onglet(onglets, "Profil"), r, entre_clubs)
	_observation(app, _onglet(onglets, "Observation"), r)
	if entre_clubs and Prospect.qualites_visibles(p): _qualites(_onglet(onglets, "Qualités"), p)
	_contrat(_onglet(onglets, "Contrat"), r, entre_clubs)
	_liste(app, _onglet(onglets, "Ton effectif"), r, Rect2(0, 0, L, H), true)
	_pilules(cadre, onglets)

static func _onglet(onglets: TabContainer, nom: String) -> Control:
	var page := Control.new()
	page.name = nom
	page.mouse_filter = Control.MOUSE_FILTER_PASS
	onglets.add_child(page)
	return page

## Onglets en pilules, mêmes formes que ceux du Club et du cahier de jeu ; la barre du TabContainer est cachée.
static func _pilules(cadre: Control, onglets: TabContainer) -> void:
	var boutons: Array[Button] = []
	var x := 24.0
	for i in onglets.get_tab_count():
		var mot := onglets.get_tab_title(i)
		var b := Button.new()
		b.name = "ProspectTab_%d" % i
		b.text = mot
		b.set_meta("immersive_style_applied", true)
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_font_override("font", C.BOLD)
		b.add_theme_font_size_override("font_size", C.font_px(23))
		b.pressed.connect(func(): onglets.current_tab = i)
		cadre.add_child(b)
		var large := C.BOLD.get_string_size(mot, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(23)).x / C.density + 48.0
		D.place(b, Rect2(x, Y_ONGLETS - 62, large, 46))
		x += large + 10.0
		boutons.append(b)
	var peindre := func(actif: int):
		for i in boutons.size():
			var choisi := i == actif
			for etat in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
				var fond := Charte.IVOIRE if choisi else Charte.PANNEAU_3 if etat in ["hover", "pressed", "hover_pressed"] else Color.TRANSPARENT
				if etat == "focus": fond = Color.TRANSPARENT
				var style := C.box(fond, Charte.IVOIRE if etat == "focus" else Color.TRANSPARENT if choisi else Charte.FILET, Charte.RAYON_PILULE, 0)
				boutons[i].add_theme_stylebox_override(etat, Charte.sans_ombre(style))
			for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
				boutons[i].add_theme_color_override(etat, Charte.PANNEAU if choisi else Charte.IVOIRE)
	peindre.call(onglets.current_tab)
	onglets.tab_changed.connect(peindre)

# --- Bandeau --------------------------------------------------------------------------------------------------------------

static func _bandeau(app: Control, cadre: Control, r: Dictionary, courant: Dictionary, entre_clubs: bool) -> void:
	var p: Dictionary = r.piste
	var id := str(courant.get("id", ""))
	D.rect(cadre, Rect2(24, 22, 140, 140), Charte.PANNEAU_3).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var portrait: Control = load("res://ui/carnet_skin.gd").portrait(0, C.px(140), p)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(portrait)
	D.place(portrait, Rect2(24, 22, 140, 140))
	var sur_le_marche: bool = not Commune.trouver(app, id, "market").is_empty()
	var nom := str(p.get("name", "—"))
	if sur_le_marche:
		var large := minf(620.0, Charte.TITRE_FICHE.get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(38))).x / C.density + 14.0)
		var lien := Kit.nom(app, cadre, Rect2(190, 18, large, 56), nom, id, "ProspectProfileName", Charte.IVOIRE, 38) as Control
		lien.add_theme_font_override("font", Charte.TITRE_FICHE)
	else:
		var libelle := D.text(cadre, 190, 60, nom, 38, Charte.IVOIRE, 700, 620)
		libelle.add_theme_font_override("font", Charte.TITRE_FICHE)
		libelle.name = "ProspectProfileName"
	Kit.texte(cadre, 190, 102, "%s · %s ans" % [str(p.get("pos", "—")), G.n(p.get("age", "—"))], Charte.IVOIRE_2, 620, 22)
	var Transfert: Script = load("res://ui/immersive08/transfert_kit.gd")
	if entre_clubs and p.get("clubId") != null:
		Transfert.ecusson(app, cadre, Rect2(190, 118, 44, 44), p.clubId, str(p.get("club", "—")))
		var lien_club := Kit.lien(cadre, Rect2(246, 122, minf(Kit.largeur(str(p.get("club", "—")), 23) + 14, 560), 36), str(p.get("club", "—")), func(): Transfert.ouvrir_club(app, p.clubId), "ProspectClub", 23)
		lien_club.add_theme_color_override("font_color", Charte.IVOIRE)
	else: Pieces.pastille(cadre, 190, 122, _provenance(p), "school", "ProspectOrigine", "", Pieces.TURQUOISE)
	# Lettres du staff : niveau, puis potentiel.
	var niveau: Dictionary = Notation.lettre_niveau(app.model, p, false)
	for bloc: Array in [[870.0, "NIVEAU"], [1030.0, "POTENTIEL"], [1190.0, "AU POSTE"]]: Kit.etiquette(cadre, bloc[0], 46, bloc[1], 150)
	Notation.pastille_note(cadre, 870, 110, niveau, 96, "ProspectNiveau")
	Notation.pastille(cadre, 1030, 110, int(r.notation.potentiel), 96, "ProspectPotentiel")
	Notation.pastille_note(cadre, 1190, 110, r.lettre_poste, 96, "ProspectAuPoste")
	_connaissance(cadre, p, 1340, 66)
	if float(r.note) >= 0 and int(r.numero) > 0:
		Kit.texte(cadre, 1344, 134, ("%d%s à son poste chez nous" % [int(r.rang), "er" if int(r.rang) == 1 else "e"]), Charte.IVOIRE, 400, 21).name = "ProspectRang"
	if entre_clubs and p.get("clubId") != null: _offre(app, cadre, p, id, courant)
	if sur_le_marche:
		var fiche := Kit.lien(cadre, Rect2(LARGEUR - 24, 112 if entre_clubs else 36, 0, 38), "Ouvrir la fiche complète →", func(): app.navigation_controller.open_entity({"kind":"market", "id":id}), "ProspectOpenSheet", 20, true)
		fiche.tooltip_text = ""

static func _provenance(p: Dictionary) -> String:
	var origine: Dictionary = p.get("origin", {}) if p.get("origin") is Dictionary else {}
	return Copy.notice("scouting", origine.get("label", "Origine non précisée"))

static func _connaissance(parent: Control, p: Dictionary, x: float, y: float) -> float:
	var stade := str(p.get("knowledge", {}).get("stage", "")) if p.get("knowledge") is Dictionary else ""
	var mot := {"deep": "Bien connu", "observed": "Observé"}.get(stade, "Non observé") as String
	return Pieces.pastille(parent, x, y, mot, "search", "ProspectConnaissance", "", {"deep": Pieces.VERT, "observed": Pieces.BLEU}.get(stade, Pieces.ORANGE))

## « Faire une offre » ouvre l'écran de l'offre au club (ou l'affaire déjà ouverte) : le seul bouton doré de la page.
static func _offre(app: Control, cadre: Control, p: Dictionary, id: String, courant: Dictionary) -> void:
	var Transfert: Script = load("res://ui/immersive08/transfert_kit.gd")
	var ouverte: Dictionary = Transfert.affaire_du_joueur(app, id, true)
	var retour := {"kind": "dossier", "source": "interclub", "id": id, "retour": str(courant.get("retour", "interclub"))}
	var b := Button.new()
	b.name = "TransfertFaireUneOffre"
	b.text = "Suivre l’affaire" if not ouverte.is_empty() else "Faire une offre"
	b.accessibility_name = b.text
	C.style_bouton_ivoire_plein(b, 25)
	b.add_theme_font_size_override("font_size", maxi(16, C.px(25)))
	b.set_meta("style_charte", true)
	for etat in ["normal", "hover", "pressed"]:
		var style := b.get_theme_stylebox(etat).duplicate() as StyleBoxFlat
		style.border_color = Charte.OR_VIF
		style.set_border_width_all(1)
		b.add_theme_stylebox_override(etat, style)
	b.pressed.connect(func():
		if ouverte.is_empty(): Transfert.ouvrir(app, "offre_club", {"player_id": id, "seller_id": int(float(str(p.clubId))), "retour_page": retour})
		else: Transfert.ouvrir_affaire(app, ouverte, retour))
	cadre.add_child(b)
	D.place(b, Rect2(LARGEUR - 24 - 400, 30, 400, 66))
	# Vedette qui refuse notre club : pas d'offre à monter pour rien.
	Ferme.si(b, ouverte.is_empty() and bool(p.get("vedette", false)), "refus_joueur", str(p.get("reason", "")))

# --- Profil ---------------------------------------------------------------------------------------------------------------

static func _carte(parent: Control, zone: Rect2, titre: String, id: String) -> Panel:
	var carte := D.rect(parent, zone, Charte.PANNEAU_2, Charte.RAYON_CARTE)
	carte.name = id
	carte.mouse_filter = Control.MOUSE_FILTER_PASS
	if not titre.is_empty():
		var t := D.text(carte, 24, 46, titre, 26, Charte.IVOIRE, 800, zone.size.x - 48)
		t.add_theme_font_override("font", Charte.TITRE_FICHE)
	return carte

static func _valeur(parent: Control, x: float, y: float, legende: String, valeur: String, couleur: Color, large: float, taille := 40) -> void:
	D.text(parent, x, y, legende, 20, Charte.IVOIRE_2, 600, large)
	var v := D.text(parent, x, y + taille + 6, valeur, taille, couleur, 800, large)
	v.add_theme_font_override("font", Charte.TITRE_EXTRA)

static func _profil(app: Control, page: Control, r: Dictionary, entre_clubs: bool) -> void:
	var p: Dictionary = r.piste
	var carte := _carte(page, Rect2(0, 0, 500, H), "SON CONTRAT", "ProspectCarteContrat")
	var y := 104.0
	if entre_clubs:
		_valeur(carte, 24, y, "Fin de contrat", "Juin " + G.contract_year(p.get("contractEnd")) if p.get("contractEnd") != null else "—", Charte.IVOIRE, 450)
		y += 116.0
	_valeur(carte, 24, y, "Salaire attendu", _salaire(p.get("salary")), Pieces.BLEU, 450)
	y += 116.0
	var cout := _cout(p, entre_clubs)
	_valeur(carte, 24, y, cout[0], cout[1], Pieces.ORANGE, 450)
	y += 116.0
	if not entre_clubs:
		var origine: Dictionary = p.get("origin", {}) if p.get("origin") is Dictionary else {}
		if origine.get("season") != null:
			_valeur(carte, 24, y, "Disponible depuis", G.season_label(origine.get("availableSince", origine.season)), Charte.IVOIRE, 450)
			y += 116.0
		if p.get("maxYears") != null:
			_valeur(carte, 24, y, "Durée possible", "%d à %d saisons" % [int(p.get("minYears", 1)), int(p.maxYears)], Charte.IVOIRE, 450)
			y += 116.0
	D.line(carte, Vector2(24, y - 14), Vector2(476, y - 14), Charte.FILET)
	_situation(carte, p, entre_clubs, Rect2(24, y + 4, 452, H - y - 20))
	_duel(app, page, r, Rect2(520, 0, 860, H))
	_liste(app, page, r, Rect2(1400, 0, 800, H), false)

static func _precontrat(p: Dictionary) -> Dictionary:
	return p.preContract if p.get("preContract") is Dictionary else {}

## Ce qu'il faut payer pour l'avoir : [légende, montant ou date]. En fin de contrat, pas d'indemnité : un pré-contrat.
static func _cout(p: Dictionary, entre_clubs: bool) -> Array:
	if not entre_clubs: return ["À la signature", _argent(p.get("fee"))]
	var pre := _precontrat(p)
	if not pre.is_empty():
		var prime: int = load("res://ui/immersive08/marche_entre_clubs.gd").prime_pre(p)
		return ["Prime du pré-contrat", G.euros(prime)] if prime >= 0 else ["Pré-contrat dès le", str(pre.get("opensLabel", "—"))]
	if p.get("clauseRequise", false): return ["Clause libératoire", _argent(p.get("clause"))]
	return ["À verser à son club", _argent(p.get("fee"))]

static func _salaire(v: Variant) -> String:
	return G.salary(v) if v is int or v is float else "Non communiqué"

static func _argent(v: Variant) -> String:
	return G.euros(v) if v is int or v is float else "Non communiqué"

## Où en est le transfert : une étiquette courte, jamais la phrase du moteur.
static func _situation(carte: Control, p: Dictionary, entre_clubs: bool, zone: Rect2) -> void:
	var raison := str(p.get("reason", ""))
	var ouvert := raison.is_empty()
	var mot := ("Transfert possible" if entre_clubs else "Prêt à signer") if ouvert else (Prospect.motif_court(raison) if entre_clubs else Copy.notice("scouting", raison))
	var forme := "check" if ouvert else "lock"
	var couleur := Pieces.VERT if ouvert else Pieces.ORANGE
	var pre := _precontrat(p) if entre_clubs else {}
	if raison.begins_with("Son contrat s’achève cette saison"):
		# Fin de contrat : ouvert au pré-contrat, sinon ce qui l'empêche, sinon la date d'ouverture.
		var motif := Prospect.motif_court(str(pre.get("reason", "")))
		if bool(pre.get("available", false)):
			mot = "Pré-contrat possible"; forme = "check"; couleur = Pieces.VERT
		elif motif != "Indisponible": mot = motif
		else:
			mot = "Fin de contrat cette saison"; forme = "calendar"; couleur = Pieces.BLEU
	var image := C.icon(forme, 26, couleur)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carte.add_child(image)
	D.place(image, Rect2(zone.position.x, zone.position.y + 6, 26, 26))
	var l := D.text(carte, zone.position.x + 40, zone.position.y + 27, mot.trim_suffix("."), 22, couleur, 600, zone.size.x - 40, HORIZONTAL_ALIGNMENT_LEFT, true)
	l.name = "ProspectSituation"
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	l.size.y = C.px(zone.size.y)

## Qualités du poste : les siennes face à celles de notre meilleur joueur à ce poste. Non observé : rail vide et « ? ».
static func _duel(app: Control, page: Control, r: Dictionary, zone: Rect2) -> void:
	var carte := _carte(page, zone, "FACE À NOTRE MEILLEUR", "ProspectDuel")
	var nous: Dictionary = r.autres[0].joueur if not r.autres.is_empty() else {}
	var notres: Dictionary = Commune.valeurs(nous, "squad") if not nous.is_empty() else {}
	var moitie := zone.size.x / 2.0
	_tete_duel(carte, r.piste, Rect2(24, 66, moitie - 36, 84), Charte.DORE)
	if nous.is_empty(): Kit.texte(carte, moitie + 12, 116, "Personne à ce poste chez nous", Charte.IVOIRE_2, moitie - 30, 21)
	else: _tete_duel(carte, nous, Rect2(moitie + 12, 66, moitie - 36, 84), Charte.VERT_CLAIR)
	var cles: Array = Rapport.QUALITES.get(Rapport.FAMILLE_QUALITES.get(int(r.numero), 0), [])
	var siennes := {}
	for q: Array in r.qualites: siennes[q[0]] = q
	var y := 172.0
	var pas := (zone.size.y - y - 12.0) / maxf(1.0, cles.size())
	var x_barre := 250.0
	var large := zone.size.x - x_barre - 130.0
	for cle: String in cles:
		var milieu := y + pas / 2.0
		D.line(carte, Vector2(24, y), Vector2(zone.size.x - 24, y), Charte.FILET)
		D.text(carte, 24, milieu + 8, str(Rapport.NOMS_QUALITES.get(cle, cle)), 23, Charte.IVOIRE, 600, 220, HORIZONTAL_ALIGNMENT_LEFT, true)
		var q: Array = siennes.get(cle, [])
		var nom := "ProspectQualite_" + cle
		if q.is_empty(): _barre(carte, Rect2(x_barre, milieu - 22, large, 16), 0.0, 0.0, Charte.IVOIRE_3, "?", nom, 30)
		else:
			var plage: bool = q[1] != q[2]
			_barre(carte, Rect2(x_barre, milieu - 22, large, 16), float(q[1]) if plage else 0.0, float(q[2]), Echelle.couleur((float(q[1]) + float(q[2])) / 2.0), Rapport._texte_qualite(q), nom, 30)
		var v: Variant = notres.get(cle)
		if v is int or v is float: _barre(carte, Rect2(x_barre, milieu + 12, large, 8), 0.0, float(v), Charte.IVOIRE_2, Echelle.texte(v), nom + "_nous", 21)
		y += pas

static func _tete_duel(carte: Control, p: Dictionary, zone: Rect2, couleur: Color) -> void:
	Visuel.portrait(carte, Rect2(zone.position.x, zone.position.y, zone.size.y, zone.size.y), p, couleur, true)
	D.text(carte, zone.position.x + zone.size.y + 16, zone.position.y + zone.size.y / 2.0 + 9, Kit.casse(str(p.get("name", "—"))), 25, couleur, 700, zone.size.x - zone.size.y - 16)

static func _barre(parent: Control, zone: Rect2, debut: float, fin: float, couleur: Color, texte: String, id: String, taille: int) -> void:
	D.rect(parent, zone, Charte.PANNEAU_3, Charte.RAYON_PILULE)
	var a := zone.size.x * clampf(debut / 100.0, 0.0, 1.0)
	var b := zone.size.x * clampf(fin / 100.0, 0.0, 1.0)
	if b > a: D.rect(parent, Rect2(zone.position.x + a, zone.position.y, b - a, zone.size.y), couleur, Charte.RAYON_PILULE)
	var chiffre := D.text(parent, zone.end.x + 106, zone.get_center().y + taille * .36, texte, taille, couleur, 800, 100, HORIZONTAL_ALIGNMENT_RIGHT)
	chiffre.name = id
	chiffre.add_theme_font_override("font", Charte.TITRE_EXTRA)

# --- Notre effectif au poste ----------------------------------------------------------------------------------------------

## Nos joueurs au poste, le joueur étudié à son rang (ligne verte). `complet` : onglet entier, colonnes en plus.
static func _liste(app: Control, page: Control, r: Dictionary, zone: Rect2, complet: bool) -> void:
	var carte := _carte(page, zone, "%s CHEZ NOUS" % str(r.poste).to_upper(), "ProspectEffectif" + ("Complet" if complet else ""))
	var lignes: Array = []
	var place := float(r.note) < 0
	for l: Dictionary in r.autres:
		if not place and float(r.note) > float(l.note):
			lignes.append({"joueur": r.piste, "lettre": r.lettre_poste, "piste": true})
			place = true
		lignes.append(l)
	if not lignes.any(func(l: Dictionary): return l.has("piste")): lignes.append({"joueur": r.piste, "lettre": r.lettre_poste, "piste": true})
	var colonnes: Array = [["NIVEAU", 150.0, "niveau"], ["POTENTIEL", 170.0, "potentiel"], ["AU POSTE", 300.0, "familiarite"], ["CONDITION", 170.0, "condition"], ["ÂGE", 140.0, "age"], ["CONTRAT", 190.0, "contrat"], ["SALAIRE", 260.0, "salaire"]] if complet \
		else [["NIV.", 72.0, "niveau"], ["ÂGE", 62.0, "age"], ["FIN", 78.0, "contrat"], ["SALAIRE", 150.0, "salaire"]]
	var somme := 0.0
	for c: Array in colonnes: somme += float(c[1])
	var x0 := zone.size.x - 20.0 - somme
	var x := x0
	D.text(carte, 24, 92, "NOM", 16, Charte.IVOIRE_3, 700, 200)
	for c: Array in colonnes:
		D.text(carte, x, 92, str(c[0]), 16, Charte.IVOIRE_3, 700, float(c[1]) - 6)
		x += float(c[1])
	var y := 104.0
	var libre := zone.size.y - y - 12.0
	var pas := clampf(libre / lignes.size(), 62.0, 112.0 if complet else 96.0)
	var visibles := mini(lignes.size(), int(libre / pas))
	# Le joueur étudié reste toujours visible, même loin dans la liste.
	var rang_piste := 0
	for i in lignes.size(): if lignes[i].has("piste"): rang_piste = i
	if rang_piste >= visibles: lignes[visibles - 1] = lignes[rang_piste]
	for i in visibles:
		_ligne(app, carte, Rect2(10, y, zone.size.x - 20, pas - 6), lignes[i], colonnes, x0 - 10, int(r.numero), ("Complet_" if complet else "_") + str(i))
		y += pas

static func _ligne(app: Control, carte: Control, zone: Rect2, l: Dictionary, colonnes: Array, x0: float, numero: int, suffixe: String) -> void:
	var joueur: Dictionary = l.joueur
	var piste := l.has("piste")
	var h := zone.size.y
	var b: Control
	if piste:
		# Le dossier ouvert : sa ligne ne mène nulle part, elle situe.
		b = D.rect(carte, zone, Charte.SELECTION, Charte.RAYON_PETIT)
		Kit.marqueur(b, Rect2(0, 8, 6, h - 16), Charte.VERT_CLAIR)
	else:
		var bouton := Button.new()
		Kit.styler_ligne(bouton, Color.TRANSPARENT)
		bouton.accessibility_name = str(joueur.get("name", ""))
		bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		carte.add_child(bouton)
		D.place(bouton, zone)
		var id := str(joueur.get("id", ""))
		bouton.pressed.connect(func(): app.navigation_controller.open_entity({"kind": "player", "id": id}))
		b = bouton
	b.name = "ProspectLigne" + ("Piste" if piste else "") + suffixe
	var face := h - 8.0
	Visuel.portrait(b, Rect2(14, 4, face, face), joueur, Charte.VERT_CLAIR if piste else Charte.FILET, true)
	var base := h / 2.0 + 8.0
	D.text(b, 14 + face + 14, base, Kit.casse(str(joueur.get("name", "—"))), 23, Charte.VERT_CLAIR if piste else Charte.IVOIRE, 700, x0 - face - 38)
	var x := x0
	for c: Array in colonnes:
		var large := float(c[1])
		match str(c[2]):
			"niveau": Notation.pastille_note(b, x, h / 2.0, l.get("lettre", {}), 46, "ProspectLigneNiveau" + suffixe)
			"potentiel": Notation.pastille(b, x, h / 2.0, int(Notation.resume(app.model, joueur, not piste).potentiel), 46, "ProspectLignePotentiel" + suffixe)
			"familiarite": Familiarite.poser(b, x, base, Familiarite.niveau(joueur, numero), 19, "ProspectLigneFamiliarite" + suffixe)
			"condition": _chiffre(b, x, base, "%d %%" % roundi(float(joueur.condition)) if not piste and (joueur.get("condition") is int or joueur.get("condition") is float) else "—", Charte.CONDITION if not piste else Charte.IVOIRE_3, large)
			"age": _chiffre(b, x, base, G.n(joueur.get("age", "—")), Charte.IVOIRE, large)
			"contrat": _chiffre(b, x, base, G.contract_year(joueur.get("contractEnd")), Charte.IVOIRE, large)
			"salaire": _chiffre(b, x, base, G.salary_amount(joueur.get("salary")), Pieces.BLEU, large)
		x += large
	for enfant in b.get_children():
		if enfant is Control: (enfant as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE

static func _chiffre(parent: Control, x: float, base: float, texte: String, couleur: Color, large: float) -> void:
	D.text(parent, x, base + 1, texte, 24, couleur, 700, large - 6).add_theme_font_override("font", Charte.TITRE_EXTRA)

# --- Observation, qualités, contrat -----------------------------------------------------------------------------------------

static func _observation(app: Control, page: Control, r: Dictionary) -> void:
	var p: Dictionary = r.piste
	var note: Dictionary = r.notation
	var carte := _carte(page, Rect2(0, 0, 860, H), "L’ŒIL DU STAFF", "ProspectObservation")
	var y := 130.0
	for bloc: Array in [["Niveau", int(note.niveau)], ["Potentiel", int(note.potentiel)]]:
		Notation.pastille(carte, 24, y + 30, int(bloc[1]), 120, "ProspectObs" + str(bloc[0]))
		D.text(carte, 176, y + 10, str(bloc[0]), 22, Charte.IVOIRE_2, 600, 400)
		if str(bloc[0]) == "Niveau": Notation.poser_palier(carte, 176, y + 50, note.palier, 26, 640, "ProspectPalier")
		else: D.text(carte, 176, y + 56, str(note.phrase.texte), 28, note.phrase.couleur, 700, 640)
		y += 170.0
	D.line(carte, Vector2(24, y - 30), Vector2(836, y - 30), Charte.FILET)
	var aisance := Familiarite.niveau(p, int(r.numero))
	if aisance > 0:
		D.text(carte, 24, y + 14, str(r.poste), 24, Charte.IVOIRE, 700, 300)
		Familiarite.poser(carte, 330, y + 14, aisance, 22, "ProspectObsFamiliarite")
		y += 74.0
	_connaissance(carte, p, 24, y)
	var vu: Variant = p.get("knowledge", {}).get("observedAt") if p.get("knowledge") is Dictionary else null
	var suite := Sort.report_label(p)
	if vu is Dictionary and vu.get("season") != null: suite = "Saison %s · semaine %s" % [G.season_label(vu.season), G.n(vu.get("week", "—"))]
	elif Sort.report_label(p) == "À observer": suite = _mission(p) if Prospect.qualites_visibles(p) else ""
	D.text(carte, 24, y + 74, suite, 21, Charte.IVOIRE_2, 600, 800)
	if p.get("evidence") is Dictionary and p.evidence.get("stale", false): Pieces.pastille(carte, 24, y + 96, "Rapport ancien", "warning", "ProspectRapportAncien", "", Pieces.ORANGE)
	# À droite : ce que le recruteur a relevé ; sans rapport écrit, les points forts et faibles lus dans les qualités connues.
	var bilan: Dictionary = p.get("assessment", {}) if p.get("assessment") is Dictionary else {}
	var faits: Array = bilan.get("observed", [])
	var avis: Array = bilan.get("estimates", [])
	if not faits.is_empty() or not avis.is_empty():
		_textes(_carte(page, Rect2(880, 0, 650, H), "FAITS RELEVÉS", "ProspectFaits"), faits, 602)
		_textes(_carte(page, Rect2(1550, 0, 650, H), "AVIS DU RECRUTEUR", "ProspectAvis"), avis, 602)
		return
	if not Prospect.qualites_visibles(p):
		_a_decouvrir(app, _carte(page, Rect2(880, 0, 1320, H), "À DÉCOUVRIR", "ProspectADecouvrir"), r)
		return
	_points(_carte(page, Rect2(880, 0, 650, H), "CE QU’IL FAIT LE MIEUX", "ProspectForts"), p, true)
	_points(_carte(page, Rect2(1550, 0, 650, H), "SES LIMITES", "ProspectFaibles"), p, false)

## Jamais observé : les qualités qui comptent à son poste, à « ? », et ce que coûte la mission qui les révèle.
static func _a_decouvrir(app: Control, carte: Control, r: Dictionary) -> void:
	var cles: Array = Rapport.QUALITES.get(Rapport.FAMILLE_QUALITES.get(int(r.numero), 0), [])
	var large := (1320.0 - 48.0 - 2.0 * 16.0) / 3.0
	for i in cles.size():
		var bloc := D.rect(carte, Rect2(24 + (i % 3) * (large + 16), 80 + (i / 3) * 236, large, 220), Charte.PANNEAU_3, Charte.RAYON_CARTE)
		bloc.name = "ProspectADecouvrir_" + str(cles[i])
		Notation.pastille(bloc, (large - 104.0) / 2.0, 80, -1, 104)
		D.text(bloc, large / 2.0, 186, str(Rapport.NOMS_QUALITES.get(cles[i], cles[i])), 25, Charte.IVOIRE, 700, large - 30, HORIZONTAL_ALIGNMENT_CENTER)
	D.text(carte, 24, 626, _mission(r.piste), 24, Charte.IVOIRE, 600, 760, HORIZONTAL_ALIGNMENT_LEFT, true)
	var id := str(r.piste.get("id", ""))
	if not Commune.trouver(app, id, "market").is_empty():
		Kit.bouton_ivoire(carte, Rect2(876, 588, 420, 62), "Voir sa fiche", func(): app.navigation_controller.open_entity({"kind": "market", "id": id}), "ProspectVersFiche")

static func _mission(p: Dictionary) -> String:
	var m: Variant = p.get("scouting")
	if not m is Dictionary or m.get("cost") == null: return ""
	if bool(m.get("pending", false)): return "Observation en cours"
	var semaines := int(m.get("workCycles", 0))
	return "Mission d’observation : " + ("%d semaine%s · " % [semaines, "s" if semaines > 1 else ""] if semaines > 0 else "") + G.euros(m.cost)

static func _textes(carte: Control, entrees: Array, large: float) -> void:
	var y := 70.0
	if entrees.is_empty(): D.text(carte, 24, 100, "—", 24, Charte.IVOIRE_3, 600, 100)
	for e: Variant in entrees:
		var l := D.text(carte, 24, y + 26, str(e).trim_suffix("."), 22, Charte.IVOIRE, 500, large, HORIZONTAL_ALIGNMENT_LEFT, true)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		l.size = Vector2(C.px(large), 0)
		y += l.get_minimum_size().y / C.density + 22.0
		if y > H - 60.0: break

const HORS_ARRIERES := ["scrumTechnique", "hooking", "lineoutThrow", "lineoutJump", "lineoutLift", "maul"]
const HORS_AVANTS := ["hooking", "lineoutThrow", "kickDistance", "kickAccuracy", "goalAccuracy", "kickChase"]

## Huit qualités les plus hautes (ou les plus basses) parmi celles que le staff connaît, au milieu de leur fourchette.
static func _points(carte: Control, p: Dictionary, forts: bool) -> void:
	var valeurs: Dictionary = load("res://ui/player_attributes.gd").detail(p, false)
	var plages: Dictionary = Commune.fourchettes(p)
	var liste: Array = []
	var numero := Rapport._poste(p)
	for cle: String in Rapport.NOMS_QUALITES:
		# Ses limites à son poste : on ne reproche pas la mêlée à un ailier ni le but à un pilier.
		if not forts and cle in (HORS_ARRIERES if numero >= 9 else HORS_AVANTS) and not (numero == 2 and cle in ["hooking", "lineoutThrow"]): continue
		var plage: Variant = plages.get(cle)
		if plage is Dictionary and plage.has("min") and plage.has("max"): liste.append([cle, float(plage.min), float(plage.max)])
		elif valeurs.get(cle) is int or valeurs.get(cle) is float: liste.append([cle, float(valeurs[cle]), float(valeurs[cle])])
	if liste.is_empty():
		Pieces.pastille(carte, 24, 74, "À observer", "search", str(carte.name) + "Inconnus", "", Pieces.ORANGE)
		return
	liste.sort_custom(func(a: Array, b: Array):
		var ea := float(a[1]) + float(a[2])
		var eb := float(b[1]) + float(b[2])
		if ea != eb: return ea > eb if forts else ea < eb
		return str(a[0]) < str(b[0]))
	var y := 68.0
	var pas := (H - y - 12.0) / 8.0
	for q: Array in liste.slice(0, 8):
		D.line(carte, Vector2(24, y), Vector2(626, y), Charte.FILET)
		D.text(carte, 24, y + pas / 2.0 + 8, str(Rapport.NOMS_QUALITES[q[0]]), 23, Charte.IVOIRE, 600, 258, HORIZONTAL_ALIGNMENT_LEFT, true)
		_barre(carte, Rect2(288, y + pas / 2.0 - 7, 226, 14), float(q[1]) if q[1] != q[2] else 0.0, float(q[2]), Echelle.couleur((float(q[1]) + float(q[2])) / 2.0), Rapport._texte_qualite(q), str(carte.name) + "_" + str(q[0]), 30)
		y += pas

static func _qualites(page: Control, p: Dictionary) -> void:
	var carte := _carte(page, Rect2(0, 0, L, H), "", "ProspectQualites")
	Commune.grille_attributs(carte, Vector2(28, 22), Vector2(L - 56, H - 40), load("res://ui/player_attributes.gd").detail(p, false), "ProspectAttribute_",
		{"fourchettes": Commune.fourchettes(p), "titre": 25, "libelle": 24, "valeur": 30, "pas": 70, "ecart": 56})

static func _contrat(page: Control, r: Dictionary, entre_clubs: bool) -> void:
	var p: Dictionary = r.piste
	var carte := _carte(page, Rect2(0, 0, 860, H), "CE QU’IL COÛTE", "ProspectContrat")
	_valeur(carte, 24, 118, "Indemnité au club" if entre_clubs else "Prime à la signature", _argent(p.get("fee")), Pieces.ORANGE, 800, 56)
	_valeur(carte, 24, 258, "Salaire proposé" if entre_clubs else "Salaire demandé", _salaire(p.get("salary")), Pieces.BLEU, 800, 56)
	if entre_clubs: _valeur(carte, 24, 398, "Sous contrat jusqu’en", "Juin " + G.contract_year(p.get("contractEnd")) if p.get("contractEnd") != null else "—", Charte.IVOIRE, 800, 56)
	D.line(carte, Vector2(24, 520), Vector2(836, 520), Charte.FILET)
	_situation(carte, p, entre_clubs, Rect2(24, 540, 812, 170))
	var droite := _carte(page, Rect2(880, 0, 1320, H), "", "ProspectSalaires")
	var termes: Array = p.get("terms", []) if p.get("terms") is Array and not entre_clubs else []
	if not termes.is_empty():
		_titre(droite, "SELON LA DURÉE")
		var large := (1320.0 - 48.0 - 20.0 * (termes.size() - 1)) / termes.size()
		for i in termes.size():
			var t: Dictionary = termes[i]
			var bloc := D.rect(droite, Rect2(24 + i * (large + 20), 80, large, H - 104), Charte.PANNEAU_3, Charte.RAYON_CARTE)
			bloc.name = "ProspectDuree_%d" % i
			var ans := int(t.get("years", 0))
			D.text(bloc, 20, 60, "%d %s" % [ans, "saison" if ans == 1 else "saisons"], 30, Charte.IVOIRE, 800, large - 40)
			_valeur(bloc, 20, 150, "Prime", _argent(t.get("fee")), Pieces.ORANGE, large - 40, 44)
			_valeur(bloc, 20, 310, "Salaire", _salaire(t.get("salary")), Pieces.BLEU, large - 40, 44)
			_valeur(bloc, 20, 470, "Total engagé", _argent(t.get("knownCommitment")), Charte.IVOIRE, large - 40, 44)
		return
	# Son salaire à côté de ceux du poste : ce qu'il changerait dans le vestiaire.
	_titre(droite, "LES SALAIRES DU POSTE")
	var lignes: Array = [{"joueur": p, "piste": true}]
	for l: Dictionary in r.autres: lignes.append(l)
	lignes.sort_custom(func(a: Dictionary, b: Dictionary): return float(a.joueur.get("salary", 0)) > float(b.joueur.get("salary", 0)))
	var maximum := 1.0
	for l: Dictionary in lignes: maximum = maxf(maximum, float(l.joueur.get("salary", 0)))
	var pas := clampf((H - 92.0) / lignes.size(), 62.0, 100.0)
	var y := 76.0
	for l: Dictionary in lignes.slice(0, int((H - 92.0) / pas)):
		var couleur := Charte.DORE if l.has("piste") else Pieces.BLEU
		var face := pas - 14.0
		Visuel.portrait(droite, Rect2(24, y + 4, face, face), l.joueur, couleur if l.has("piste") else Charte.FILET, true)
		D.text(droite, 24 + face + 16, y + pas / 2.0 + 6, Kit.casse(str(l.joueur.get("name", "—"))), 23, Charte.DORE if l.has("piste") else Charte.IVOIRE, 700, 330)
		D.rect(droite, Rect2(480, y + pas / 2.0 - 11, 600, 18), Charte.PANNEAU_3, Charte.RAYON_PILULE)
		D.rect(droite, Rect2(480, y + pas / 2.0 - 11, maxf(18.0, 600.0 * float(l.joueur.get("salary", 0)) / maximum), 18), couleur, Charte.RAYON_PILULE)
		var v := D.text(droite, 1296, y + pas / 2.0 + 9, _salaire(l.joueur.get("salary")), 26, couleur, 800, 200, HORIZONTAL_ALIGNMENT_RIGHT)
		v.add_theme_font_override("font", Charte.TITRE_EXTRA)
		y += pas

static func _titre(carte: Control, texte: String) -> void:
	D.text(carte, 24, 46, texte, 26, Charte.IVOIRE, 800, 900).add_theme_font_override("font", Charte.TITRE_FICHE)
