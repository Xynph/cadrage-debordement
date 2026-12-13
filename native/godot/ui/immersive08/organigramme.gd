extends RefCounted
## Club › Organigramme (maquette C « les cercles rangés », choix de Léo du 08/12/2026) : les cinq services en cercles
## autour de toi, sièges vides « + Recruter » ; un clic sur un visage ouvre sa fiche à droite avec les réglages de son
## service. Sous 1600 px de large, les cercles réduisent et la fiche passe en petite fenêtre. Panneaux :
## organigramme_fiche.gd ; données : organigramme_donnees.gd ; dessins : organigramme_pieces.gd.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Pastilles = preload("res://ui/immersive08/pastilles_club.gd")
const StaffServices = preload("res://ui/immersive08/staff_services.gd")
const Donnees = preload("res://ui/immersive08/organigramme_donnees.gd")
const Pieces = preload("res://ui/immersive08/organigramme_pieces.gd")
const Panneaux = preload("res://ui/immersive08/organigramme_fiche.gd")
const FenetreVisuelle = preload("res://ui/immersive08/fenetre_visuelle.gd")
const VisageManager = preload("res://ui/visage_manager.gd")
const Notation = preload("res://ui/notation_staff.gd")
const ConversationFiche = preload("res://ui/conversation_fiche.gd")

const CLE := "orga"
const W := 2248.0
const HAUT_Y := 214.0
const H_CARTE := 1136.0
const L_CARTE := 1580.0
const LARGE_MINI := 1600.0
const ANGLES := {"direction": -90.0, "coaching": -18.0, "fitness": 54.0, "medical": 126.0, "club": 198.0}
## Au plus huit sièges autour du responsable ; au-delà, « +N » ouvre tout le service.
const SIEGES := 8

static func etat(app: Control) -> Dictionary:
	if not app.management_ui.get(CLE) is Dictionary: app.management_ui[CLE] = {}
	return app.management_ui[CLE]

static func compact(app: Control) -> bool:
	return app.get_viewport_rect().size.x < LARGE_MINI

## Échap sur la fiche (ou le contrat) ouverte depuis l'organigramme : retour à l'organigramme.
static func retour(app: Control) -> bool:
	if app.route != "Staff": return false
	var lecture: Variant = app.management_ui.get("staff")
	var fiche := str(lecture.get("navigation_id", "")) if lecture is Dictionary else ""
	var page: Variant = app.management_ui.get("club_page")
	if fiche.is_empty() and not (page is Dictionary and page.get("kind") == "contrat"): return false
	var navigation: Node = app.get("navigation_controller")
	if not is_instance_valid(navigation) or int(navigation.cursor) < 1: return false
	var avant: Dictionary = navigation.history[int(navigation.cursor) - 1]
	if str(avant.get("route", "")) != "Club" or str(avant.get("reading", {}).get("ui", {}).get("immersive08_club_tab", "")) != "organigramme": return false
	return navigation.revenir()

static func build(app: Control, corps: Control) -> void:
	var gens := Donnees.membres(app)
	var serre := compact(app)
	var largeur := W if serre else L_CARTE
	_entete(app, corps)
	var fond := D.rect(corps, Rect2(0, HAUT_Y, largeur, H_CARTE), Charte.PANNEAU, 24)
	fond.name = "OrgaFond"
	fond.mouse_filter = Control.MOUSE_FILTER_PASS
	var carte := Pieces.Carte.new()
	carte.name = "OrgaCarte"
	carte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.add_child(carte)
	D.place(carte, Rect2(0, 0, largeur, H_CARTE))
	_disposer(app, corps, carte, gens, serre)
	_vues(app, carte, largeur)
	var choix := etat(app)
	if choix.get("id", "") == "" or _membre(gens, str(choix.get("id", ""))).is_empty():
		var premiers := gens.filter(func(e: Dictionary): return e.service == str(choix.get("service", "coaching")))
		if premiers.is_empty(): premiers = gens.filter(func(e: Dictionary): return e.service != "direction")
		if premiers.is_empty(): premiers = gens
		choix.id = str(premiers[0].p.get("id", ""))
		if str(choix.get("service", "")).is_empty(): choix.service = str(premiers[0].service)
	if serre:
		var bas := C.h(20)
		carte.add_child(bas)
		Panneaux.liens(app, bas)
		D.place(bas, Rect2(24, H_CARTE - 60, 460, 44))
		if choix.has("fenetre"): _fenetre(app, corps, carte, str(choix.fenetre))
	else:
		_colonne(app, corps, carte)

static func _membre(gens: Array, id: String) -> Dictionary:
	for e: Dictionary in gens:
		if str(e.p.get("id", "")) == id: return e
	return {}

## « 18 en poste · … / sem. » et les candidats, à droite des onglets du Club.
static func _entete(app: Control, corps: Control) -> void:
	var rangee := C.h(16)
	rangee.name = "OrgaEntete"
	rangee.alignment = BoxContainer.ALIGNMENT_END
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corps.add_child(rangee)
	D.place(rangee, Rect2(1450, 154, W - 1450, 42))
	var texte := "%d en poste" % StaffServices.membres(app).size()
	var masse := Donnees.masse(app)
	if not masse.is_empty(): texte += " · " + masse
	var l := C.label(texte, 19, Charte.IVOIRE_2, false, 500)
	l.name = "OrgaEffectif"
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rangee.add_child(l)
	var carriere: Dictionary = app.model.get("clubLife", {}).get("staffCareer", {})
	if carriere.get("active", false):
		var b := Button.new()
		b.name = "OrgaCandidats"
		b.text = "Candidats · %d" % carriere.get("candidates", []).size()
		C.style_bouton_contour(b, 19)
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.pressed.connect(func(): Panneaux.recruter(app, ""))
		rangee.add_child(b)

## « Vue en cercles » est cet écran ; « Vue en liste » est le tableau de l'onglet Staff (aucun doublon).
static func _vues(app: Control, carte: Control, largeur: float) -> void:
	var rangee := C.h(8)
	rangee.name = "OrgaVues"
	rangee.alignment = BoxContainer.ALIGNMENT_END
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carte.add_child(rangee)
	D.place(rangee, Rect2(largeur - 380, H_CARTE - 56, 364, 42))
	for item: Array in [["OrgaVueListe", "Vue en liste", false], ["OrgaVueCercles", "Vue en cercles", true]]:
		var b := Button.new()
		b.name = item[0]
		b.text = item[1]
		b.toggle_mode = true
		b.button_pressed = item[2]
		b.add_theme_font_override("font", C.DISPLAY)
		b.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(19)))
		if item[2]:
			D.tab_state(b, Vector2(160, 38), true, "")
			b.icon = null
		else:
			C.style_bouton_contour(b, 19)
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if item[2]: b.pressed.connect(func(): b.set_pressed_no_signal(true))
		else: b.pressed.connect(func(): Panneaux.recruter(app, "", 0))
		rangee.add_child(b)

# --- Les cercles ------------------------------------------------------------------------------------------------------

static func _disposer(app: Control, corps: Control, carte: Pieces.Carte, gens: Array, serre: bool) -> void:
	var largeur := W if serre else L_CARTE
	var centre := Vector2(largeur / 2.0, 602)
	var ecart := Vector2(745 if serre else 470, 380)
	var rayon := Vector2(236 if serre else 205, 192)
	var moteur := Donnees.services_moteur(app)
	for s: Array in Donnees.SERVICES:
		var sid: String = s[0]
		var a := deg_to_rad(float(ANGLES[sid]))
		var c := centre + Vector2(cos(a) * ecart.x, sin(a) * ecart.y)
		var membres := gens.filter(func(e: Dictionary): return e.service == sid)
		var libres: Array = Donnees.postes_libres(moteur.get(sid, {}))
		carte.liens.append([centre, c, s[2], sid])
		carte.guides.append([c, rayon.x, rayon.y, s[2], sid])
		var titre := _titre(app, corps, carte, s, c - Vector2(0, rayon.y), membres.size(), moteur.get(sid, {}))
		_cercle(app, corps, carte, s, c, rayon, membres, libres, titre, serre)
	_toi(app, carte, centre)

## Pastille du service posée sur le haut du cercle : nom, effectif, note moyenne en lettre. Clic : ses réglages.
static func _titre(app: Control, corps: Control, carte: Pieces.Carte, s: Array, haut: Vector2, nombre: int, moteur: Dictionary) -> Rect2:
	var sid: String = s[0]
	var texte := "%s %d" % [str(s[1]).to_upper(), nombre]
	var moyenne := int(moteur.get("avis", {}).get("moyenne", 0))
	var corps_px := maxi(C.plancher, C.px(20))
	var l := C.EXTRA_BOLD.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps_px).x / C.density
	var h := maxf(36.0, C.EXTRA_BOLD.get_height(corps_px) / C.density + 4.0)
	var pastille := h - 8.0
	var large := l + 36.0 + (pastille + 8.0 if moyenne > 0 else 0.0)
	var zone := Rect2(haut.x - large / 2.0, haut.y - h / 2.0, large, h)
	var b := Button.new()
	b.name = "OrgaCercle_" + sid
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var style := C.box(Charte.PANNEAU, s[2], Charte.RAYON_PILULE, 0)
	style.set_border_width_all(maxi(1, C.px(2)))
	for etat_bouton: String in ["normal", "pressed"]: b.add_theme_stylebox_override(etat_bouton, style)
	var survol := style.duplicate() as StyleBoxFlat
	survol.bg_color = Charte.PANNEAU_3
	b.add_theme_stylebox_override("hover", survol)
	b.add_theme_stylebox_override("focus", survol)
	b.accessibility_name = "%s · %d" % [s[1], nombre]
	b.pressed.connect(func(): _choisir_service(app, corps, carte, sid))
	b.mouse_entered.connect(func(): carte.surligner(sid))
	b.mouse_exited.connect(func(): carte.surligner(""))
	carte.add_child(b)
	D.place(b, zone)
	var mot := D.text(b, 18, h / 2.0 + C.EXTRA_BOLD.get_height(corps_px) / C.density * .32, texte, 20, s[2], 800, l + 4)
	mot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if moyenne > 0:
		var lettre: Dictionary = ConversationFiche.lettre_staff(moyenne)
		Notation.pastille(b, large - pastille - 5.0, h / 2.0, int(lettre.bas), pastille, "OrgaCercleLettre")
	return zone

## Un visage ou un siège : {genre (membre, vide, plus), e, lignes [[texte, taille, couleur]], d}.
static func _siege(genre: String, e: Dictionary, lignes: Array, d: float) -> Dictionary:
	var large := d
	var haut := d + 2.0
	for ligne: Array in lignes:
		var px := maxi(C.plancher, C.px(ligne[1]))
		large = maxf(large, C.font(700).get_string_size(str(ligne[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / C.density + 6.0)
		haut += C.font(700).get_height(px) / C.density * .9
	return {"genre": genre, "e": e, "lignes": lignes, "d": d, "taille": Vector2(large, haut)}

static func _boite(s: Dictionary, point: Vector2) -> Rect2:
	return Rect2(point - Vector2(s.taille.x / 2.0, s.d / 2.0), s.taille)

## Place les sièges autour du responsable sans qu'aucun visage ni mot n'en recouvre un autre ; réduit le nombre de
## sièges montrés (le reste passe dans « +N ») tant qu'il le faut.
static func _placer(sieges: Array, tete: Dictionary, rayon: Vector2, titre: Rect2, c: Vector2) -> Array:
	var occupe: Array = [_boite(tete, c + Vector2(0, -14)), Rect2(titre.position, titre.size)]
	var k := sieges.size()
	# D'abord tout à l'intérieur du cercle ; sinon un mot peut mordre un peu sur le bas de l'anneau.
	for essai: Array in [[.68, -4.0], [.62, -4.0], [.56, -4.0], [.74, -4.0], [.68, 20.0], [.74, 20.0], [.80, 20.0]]:
		var part: float = essai[0]
		var marge: float = essai[1]
		for phase: float in [.5, .0, .25, .75]:
			var points: Array = []
			var libre := true
			var rects: Array = occupe.duplicate()
			for i in k:
				var t := deg_to_rad(-90.0 + (i + phase) * 360.0 / k)
				var point := c + Vector2(cos(t) * rayon.x * part, sin(t) * rayon.y * part)
				var r := _boite(sieges[i], point)
				if r.end.y > minf(c.y + rayon.y + marge, H_CARTE - 4.0) or rects.any(func(o: Rect2): return o.grow(-1.0).intersects(r.grow(-1.0))):
					libre = false
					break
				rects.append(r)
				points.append(point)
			if libre: return points
	return []

static func _cercle(app: Control, corps: Control, carte: Pieces.Carte, s: Array, c: Vector2, rayon: Vector2, membres: Array, libres: Array, titre: Rect2, serre: bool) -> void:
	var sid: String = s[0]
	var teinte: Color = s[2]
	var visage := func(e: Dictionary, d: float, avec_role: bool) -> Dictionary:
		var lignes: Array = [[Donnees.nom_court(str(e.p.get("name", ""))), 17, Charte.IVOIRE]]
		if avec_role: lignes.append([Donnees.court(e), 15, teinte])
		return _siege("membre", e, lignes, d)
	var vide := func(d: float) -> Dictionary: return _siege("vide", {}, [["Recruter", 15, Charte.IVOIRE_2]], d)
	var autres := membres.slice(1)
	var vacants := libres.size()
	if membres.is_empty() and vacants == 0: return
	var tete: Dictionary = visage.call(membres[0], 86.0, true) if not membres.is_empty() else vide.call(64.0)
	if membres.is_empty(): vacants -= 1
	var total := autres.size() + vacants
	var pose: Array = []
	var sieges: Array = []
	var montres := mini(total, SIEGES)
	while montres >= 0:
		var d := 56.0 if montres <= 5 else 48.0
		sieges = []
		var places := montres - (1 if total > montres else 0)
		var sieges_vides := mini(vacants, 1 if total > montres else vacants)
		var places_membres := clampi(places - sieges_vides, 0, autres.size())
		for i in places_membres: sieges.append(visage.call(autres[i], d, not serre))
		for i in clampi(places - places_membres, 0, vacants): sieges.append(vide.call(d - 8.0))
		if total > montres and montres > 0: sieges.append(_siege("plus", {}, [["Voir", 15, Charte.IVOIRE_2]], d))
		if sieges.is_empty(): break
		pose = _placer(sieges, tete, rayon, titre, c)
		if not pose.is_empty(): break
		montres -= 1
	_poser(app, corps, carte, s, tete, c + Vector2(0, -14), 0)
	var reste := total - sieges.filter(func(x: Dictionary): return x.genre != "plus").size()
	for i in pose.size():
		_poser(app, corps, carte, s, sieges[i], pose[i], reste)

static func _poser(app: Control, corps: Control, carte: Pieces.Carte, s: Array, siege: Dictionary, point: Vector2, reste: int) -> void:
	var sid: String = s[0]
	var teinte: Color = s[2]
	var d: float = siege.d
	var zone := _boite(siege, point)
	var e: Dictionary = siege.e
	var n := Pieces.Noeud.new()
	n.couleur = teinte
	n.service = sid
	n.carte = carte
	match str(siege.genre):
		"membre":
			n.membre = str(e.p.get("id", ""))
			n.name = _nom_noeud(carte, e)
			n.accessibility_name = "%s · %s" % [e.role, e.p.get("name", "")]
		"vide":
			n.name = "OrgaVide_%s_%d" % [sid, carte.noeuds.size()]
			n.accessibility_name = "%s · poste libre · candidats" % s[1]
		_:
			n.name = "OrgaPlus_" + sid
			n.accessibility_name = "%s · %d de plus" % [s[1], reste]
	carte.add_child(n)
	D.place(n, zone)
	n.pivot_offset = n.size / 2.0
	var gauche := (zone.size.x - d) / 2.0
	if str(siege.genre) == "membre":
		n.anneau = Pieces.disque(n, Rect2(gauche, 0, d, d), e.p, teinte, 4.0 if d >= 80 else 3.0)
		if "billetterie" in e.tags:
			var pastille := D.rect(n, Rect2(gauche + d * .66, d * .66, d * .36, d * .36), Pastilles.ORANGE, int(d))
			var icone := C.icon("money", int(d * .24), Charte.PANNEAU)
			icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pastille.add_child(icone)
			D.place(icone, Rect2(d * .06, d * .06, d * .24, d * .24))
	else:
		var siege_vide := Pointille.new()
		siege_vide.texte = "+" if str(siege.genre) == "vide" else "+%d" % reste
		siege_vide.mouse_filter = Control.MOUSE_FILTER_IGNORE
		n.add_child(siege_vide)
		D.place(siege_vide, Rect2(gauche, 0, d, d))
	_mots(n, siege.lignes, d + 1.0, zone.size.x)
	match str(siege.genre):
		"membre": n.pressed.connect(func(): _choisir(app, corps, carte, e))
		"vide": n.pressed.connect(func(): Panneaux.recruter(app, sid))
		_: n.pressed.connect(func(): StaffServices._fenetre_service(app, Donnees.services_moteur(app).get(sid, {"id": sid}), StaffServices.repartition(app)))
	carte.noeuds.append(n)

class Pointille extends Control:
	var texte := "+"
	func _draw() -> void:
		var r := minf(size.x, size.y) / 2.0
		for i in 14:
			draw_arc(size / 2.0, r - 2.0, TAU * i / 14.0, TAU * (i + .55) / 14.0, 8, Color(Charte.IVOIRE, .5), maxf(1.0, r * .08), true)
		var police: Font = C.BOLD
		var px := maxi(C.plancher, int(r * .8))
		var l := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_string(police, Vector2(size.x / 2.0 - l / 2.0, size.y / 2.0 + police.get_ascent(px) / 2.0 - police.get_descent(px) / 4.0), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Charte.IVOIRE_2)

static func _mots(n: Control, lignes: Array, haut: float, largeur: float) -> void:
	var y := haut
	for ligne: Array in lignes:
		var px := maxi(C.plancher, C.px(ligne[1]))
		var police := C.font(700)
		var l := D.text(n, largeur / 2.0, y + police.get_ascent(px) / C.density * .92, ligne[0], ligne[1], ligne[2], 700, largeur, HORIZONTAL_ALIGNMENT_CENTER)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		y += police.get_height(px) / C.density * .9

## Le président et le premier médecin ont un nom fixe (visite filmée, tests), les autres leur rang.
static func _nom_noeud(carte: Pieces.Carte, e: Dictionary) -> String:
	if str(e.cle) == "president": return "OrgaPresident"
	if str(e.cle) == "doctor" and not carte.noeuds.any(func(n: Node): return n.name == &"OrgaMedecin"): return "OrgaMedecin"
	return "OrgaMembre_%d" % carte.noeuds.size()

## Prénom et nom du manager saisis à la création ; vide dans une carrière d'avant.
static func _nom_manager(app: Control) -> String:
	var identite: Variant = app.model.get("meta", {}).get("identiteManager")
	if not identite is Dictionary: return ""
	return ("%s %s" % [identite.get("prenom", ""), identite.get("nom", "")]).strip_edges()

static func _surnom_manager(app: Control) -> String:
	var identite: Variant = app.model.get("meta", {}).get("identiteManager")
	if not identite is Dictionary or not identite.get("personnage") is Dictionary: return ""
	return str(identite.personnage.get("surnom", ""))

## Toi, au centre : ton visage (ou l'icône), ton nom ; un clic ouvre Carrière.
static func _toi(app: Control, carte: Pieces.Carte, centre: Vector2) -> void:
	var d := 156.0
	var n := Pieces.Noeud.new()
	n.name = "OrgaManager"
	n.carte = carte
	n.couleur = Charte.IVOIRE
	n.accessibility_name = "Manager · %s" % (_nom_manager(app) if not _nom_manager(app).is_empty() else "Toi")
	carte.add_child(n)
	D.place(n, Rect2(centre - Vector2(d, d) / 2.0, Vector2(d, d)))
	n.pivot_offset = n.size / 2.0
	var halo := D.rect(n, Rect2(-14, -14, d + 28, d + 28), Color(Charte.IVOIRE, .08), int(d))
	halo.name = "OrgaHalo"
	D.rect(n, Rect2(0, 0, d, d), Charte.IVOIRE, int(d))
	var visage := VisageManager.texture(app.model)
	var nom := _nom_manager(app)
	if visage != null:
		var disque: Control = VisageManager.disque(visage, d - 14, Color.TRANSPARENT, 0.0, "OrgaManagerVisage")
		# Taille posée par D.place (unités de la carte mises à l'échelle), jamais par un minimum en unités brutes.
		disque.custom_minimum_size = Vector2.ZERO
		n.add_child(disque)
		D.place(disque, Rect2(7, 7, d - 14, d - 14))
	else:
		var icone := C.icon("people", 40, Charte.PANNEAU)
		icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
		n.add_child(icone)
		D.place(icone, Rect2((d - 40) / 2.0, 22, 40, 40))
		var toi := D.text(n, d / 2.0, 98, "TOI", 28, Charte.PANNEAU, 800, d - 20, HORIZONTAL_ALIGNMENT_CENTER)
		toi.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var role := D.text(n, d / 2.0, 126, "manager", 18, Charte.PANNEAU, 600, d - 20, HORIZONTAL_ALIGNMENT_CENTER)
		role.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Nom et surnom sous le disque, sur un fond sombre (posés sur les liens).
	var lignes: Array = []
	if visage != null: lignes.append(["MANAGER", 15, Charte.IVOIRE_2, ""])
	if not nom.is_empty(): lignes.append([Donnees.nom_court(nom), 18, Charte.IVOIRE, ""])
	if not _surnom_manager(app).is_empty(): lignes.append(["« %s »" % _surnom_manager(app), 17, Charte.DORE, "OrgaManagerSurnom"])
	var y := d + 12.0
	for ligne: Array in lignes:
		var px := maxi(C.plancher, C.px(ligne[1]))
		var police := C.font(700)
		var large := police.get_string_size(ligne[0], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / C.density + 18.0
		var haut := police.get_height(px) / C.density
		D.rect(n, Rect2(d / 2.0 - large / 2.0, y, large, haut), Color(Charte.PANNEAU, .85), 8)
		var l := D.text(n, d / 2.0, y + police.get_ascent(px) / C.density, ligne[0], ligne[1], ligne[2], 700, large, HORIZONTAL_ALIGNMENT_CENTER)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not str(ligne[3]).is_empty(): l.name = ligne[3]
		y += haut + 2.0
	n.pressed.connect(func(): app._navigate("Carrière"))
	carte.noeuds.append(n)

# --- Sélection : colonne de droite, ou petite fenêtre --------------------------------------------------------------------

static func _choisir(app: Control, corps: Control, carte: Pieces.Carte, e: Dictionary) -> void:
	var choix := etat(app)
	choix.id = str(e.p.get("id", ""))
	choix.service = str(e.service)
	if compact(app): _fenetre(app, corps, carte, "membre")
	else: _colonne(app, corps, carte)

static func _choisir_service(app: Control, corps: Control, carte: Pieces.Carte, sid: String) -> void:
	var choix := etat(app)
	if choix.get("service", "") != sid:
		choix.service = sid
		var premiers := Donnees.membres(app).filter(func(e: Dictionary): return e.service == sid)
		if not premiers.is_empty(): choix.id = str(premiers[0].p.get("id", ""))
	if compact(app): _fenetre(app, corps, carte, "service")
	else: _colonne(app, corps, carte)

static func _colonne(app: Control, corps: Control, carte: Pieces.Carte) -> void:
	var ancienne := corps.get_node_or_null("OrgaColonne")
	if ancienne != null:
		corps.remove_child(ancienne)
		ancienne.queue_free()
	var colonne := Control.new()
	colonne.name = "OrgaColonne"
	colonne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corps.add_child(colonne)
	var x := L_CARTE + 18.0
	var largeur := W - x
	D.place(colonne, Rect2(x, HAUT_Y, largeur, H_CARTE))
	var choix := etat(app)
	var e := _membre(Donnees.membres(app), str(choix.get("id", "")))
	if not e.is_empty(): Panneaux.fiche(app, colonne, Rect2(0, 0, largeur, Panneaux.H_FICHE), e)
	var y := Panneaux.H_FICHE + Panneaux.ECART
	Panneaux.panneau_service(app, colonne, Rect2(0, y, largeur, Panneaux.H_SERVICE), str(choix.get("service", "coaching")))
	y += Panneaux.H_SERVICE + Panneaux.ECART
	Panneaux.liste_services(app, colonne, Rect2(0, y, largeur, H_CARTE - y),
		func(sid: String): _choisir_service(app, corps, carte, sid),
		func(sid: String): carte.surligner(sid))
	carte.choisir(str(choix.get("id", "")))

## 1280 : la fiche et les réglages du service côte à côte dans une petite fenêtre (`genre` : membre ou service).
static func _fenetre(app: Control, corps: Control, carte: Pieces.Carte, genre: String) -> void:
	var page := corps.get_parent() as Control
	var choix := etat(app)
	var sid := str(choix.get("service", "coaching"))
	var s := Donnees.service(sid)
	var e := _membre(Donnees.membres(app), str(choix.get("id", ""))) if genre == "membre" else {}
	var l := 690.0
	var largeur := 24.0 + l + (0.0 if e.is_empty() else l + 18.0) + 24.0
	var fond := FenetreVisuelle.ouvrir(page, "OrgaFenetre", str(s[1]).to_upper(), str(s[3]), largeur, 84 + Panneaux.H_FICHE + 24,
		func():
			choix.erase("fenetre")
			carte.choisir(""))
	var fermer := func(): FenetreVisuelle.fermer(page, "OrgaFenetre")
	# Un réglage envoie une commande : la page est refaite à la réponse, la fenêtre se rouvre.
	var reglage := func(): choix.fenetre = genre
	var x := 24.0
	if not e.is_empty():
		Panneaux.fiche(app, fond, Rect2(x, 84, l, Panneaux.H_FICHE), e, fermer)
		x += l + 18.0
	Panneaux.panneau_service(app, fond, Rect2(x, 84, l, Panneaux.H_FICHE if not e.is_empty() else Panneaux.H_FICHE), sid, fermer, reglage)
	carte.choisir(str(choix.get("id", "")) if genre == "membre" else "")
