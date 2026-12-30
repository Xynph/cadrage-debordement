extends RefCounted
## Club › Histoire : barre des sous-onglets (Saisons, Records, Légendes, Anciens et recrues, Succès) et
## page Records, option C validée par Léo (07/12/2026) : « Record | À ton arrivée | Aujourd'hui | Qui s'en approche ».
## Données : model.recordsClub (contrat docs/records-club-contrat.md). Rose = avec toi, gris = avant toi, « – » = inconnu.
## Un nom de joueur présent dans le jeu ouvre sa fiche (comme l'Effectif) ; sans défilement ni texte coupé.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/game_skin.gd")
const V = preload("res://ui/immersive08/histoire_visuels.gd")
const EntityLink = preload("res://ui/entity_link.gd")
const Competition = preload("res://ui/immersive08/competition_canvas.gd")

const KEY := "club_history_sub"
## Sous-onglets existants, dans l'ordre de la barre : [clé, libellé]. Les suivants s'ajoutent ici.
const SOUS_ONGLETS := [["saisons", "Saisons"], ["records", "Records"], ["legendes", "Légendes"], ["devenus", "Anciens et recrues"], ["succes", "Succès"], ["souvenirs", "Souvenirs"]]
const ROSE := Color("f07aa8")
const GRIS := Color("8f9c97")
const ORANGE := Color("f39a45")
const LARGEUR := 2248.0
const HAUTEUR := 1112.0
const ENTETE_H := 56.0
const GROUPE_H := 36.0
const LIGNE_H := 88.0
const LIB_X := 24.0
const ARR_X := 460.0
const CARTE_W := 520.0
const FLECHE_X := 980.0
const AUJ_X := 1030.0
const APP_X := 1576.0
const APP_W := 648.0
## [libellé, pictogramme, couleur] par record (ordre du contrat).
const LIBELLES := {
	"matchs": ["Matchs", "people", Color("5cb0f0")],
	"essais": ["Essais", "ball", Color("5fd07e")],
	"points": ["Points", "star", Color("e8bd4f")],
	"pointsSaison": ["Points en une saison", "star", Color("f39a45")],
	"essaisSaison": ["Essais en une saison", "ball", Color("4fd0c8")],
	"largeVictoire": ["Plus large victoire", "trophy", Color("e8bd4f")],
	"affluence": ["Affluence record", "people", Color("b08cff")],
	"pointsMarques": ["Points marqués en une saison", "target", Color("5fd07e")],
	"victoires": ["Victoires en une saison", "check", Color("5cb0f0")],
	"moinsEncaisses": ["Moins de points encaissés", "shield", Color("ef5a50")],
	"affluenceMoyenne": ["Affluence moyenne", "people", Color("4fd0c8")],
}

static func _n(etiquette: Label, nom: String) -> Label:
	etiquette.name = nom
	return etiquette

## Sous-onglets montrés : « Légendes » et « Anciens et recrues » seulement quand le moteur les fournit.
const DONNEES := {"legendes": "legendesClub", "devenus": "devenusClub"}

## « Souvenirs » reste masqué tant que le club n'a aucun souvenir.
static func onglets(app: Control) -> Array:
	var recit: Script = load("res://ui/immersive08/recit_defaite.gd")
	var souvenirs: bool = not recit.souvenirs(app.model).is_empty() or not recit.moments(app.model).is_empty()
	return SOUS_ONGLETS.filter(func(o: Array) -> bool: return (o[0] != "souvenirs" or souvenirs) and (not DONNEES.has(o[0]) or app.model.get(DONNEES[o[0]]) is Dictionary))

static func actif(app: Control) -> String:
	var cle := str(app.management_ui.get(KEY, "saisons"))
	for onglet: Array in onglets(app):
		if onglet[0] == cle: return cle
	return "saisons"

static func choisir(app: Control, cle: String) -> void:
	if app.management_ui.get(KEY) != cle and is_instance_valid(app.get("navigation_controller")):
		app.navigation_controller.nouvelle_navigation()
	app.management_ui[KEY] = cle
	app._render()
	var bouton := app.find_child("ClubHistorySub_" + cle, true, false) as Button
	if bouton != null and bouton.is_visible_in_tree(): bouton.grab_focus()

## Barre des sous-onglets, à droite de la rangée des onglets du club (y = 70, hauteur 46), dans un rail sombre.
static func barre(app: Control, canvas: Control) -> void:
	var courant := actif(app)
	var visibles := onglets(app)
	var taille := maxi(C.plancher, C.px(20))
	var largeurs: Array[float] = []
	var total := 0.0
	for onglet: Array in visibles:
		var l: float = C.DISPLAY.get_string_size(str(onglet[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x / C.density + 40
		largeurs.append(l)
		total += l
	total += 4.0 * (visibles.size() - 1)
	var x := LARGEUR - total - 4
	var rail := D.rect(canvas, Rect2(x - 4, 66, total + 8, 54), Charte.NOIR_PANNEAU, 999)
	rail.name = "ClubHistorySubTabs"
	for i in visibles.size():
		var cle: String = visibles[i][0]
		var id := "ClubHistorySub_" + cle
		var bouton := Button.new()
		bouton.name = id
		bouton.text = str(visibles[i][1])
		bouton.focus_mode = Control.FOCUS_ALL
		bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		bouton.add_theme_font_override("font", C.DISPLAY)
		bouton.add_theme_font_size_override("font_size", taille)
		D.tab_state(bouton, Vector2(largeurs[i], 46), cle == courant, "")
		bouton.icon = null
		bouton.toggle_mode = true
		bouton.button_pressed = cle == courant
		bouton.tooltip_text = "← → pour changer d’onglet"
		bouton.pressed.connect(func(): choisir(app, cle))
		bouton.gui_input.connect(func(evenement: InputEvent):
			if evenement is InputEventKey and evenement.pressed and not evenement.echo and evenement.keycode in [KEY_LEFT, KEY_RIGHT]:
				var cible := clampi(i + (1 if evenement.keycode == KEY_RIGHT else -1), 0, visibles.size() - 1)
				if cible != i: choisir(app, str(visibles[cible][0]))
				bouton.accept_event())
		canvas.add_child(bouton)
		D.place(bouton, Rect2(x, 70, largeurs[i], 46))
		x += largeurs[i] + 4

# --- Page Records ------------------------------------------------------------------------------------------------------

static func construire(app: Control, canvas: Control) -> void:
	var page := Control.new()
	page.name = "ClubRecords"
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(page)
	D.place(page, Rect2(0, 214, LARGEUR, HAUTEUR))
	var data: Dictionary = app.model.get("recordsClub") if app.model.get("recordsClub") is Dictionary else {}
	var carte := V.panneau(page, Rect2(0, 0, LARGEUR, HAUTEUR), "ClubRecordsTable")
	_entete(carte, data.get("compteurs", {}), str(data.get("libelleTombes", "")))
	var parId := {}
	for r: Variant in data.get("records", []):
		if r is Dictionary: parId[str(r.get("id", ""))] = r
	var y := ENTETE_H
	for groupe: Array in [["joueurs", "Joueurs", "people", ["matchs", "essais", "points", "pointsSaison", "essaisSaison"]],
			["equipe", "Équipe", "shield", ["largeVictoire", "affluence", "pointsMarques", "victoires", "moinsEncaisses", "affluenceMoyenne"]]]:
		D.line(carte, Vector2(LIB_X, y), Vector2(LARGEUR - 24, y), Charte.FILET)
		V.picto(carte, Rect2(LIB_X + 4, y + 9, 18, 18), str(groupe[2]), Charte.DORE)
		_n(V.ecrire(carte, LIB_X + 32, y + 25, str(groupe[1]).to_upper(), 18, Charte.DORE, 700, 300), "ClubRecordsGroup_" + str(groupe[0]))
		y += GROUPE_H
		for id: String in groupe[3]:
			_ligne(app, carte, y, id, parId.get(id, {}))
			y += LIGNE_H

static func _entete(carte: Control, compteurs: Dictionary, tombes: String) -> void:
	D.rect(carte, Rect2(0, 0, LARGEUR, ENTETE_H), Charte.BANDEAU_ENTETE, 24)
	D.rect(carte, Rect2(0, ENTETE_H / 2.0, LARGEUR, ENTETE_H / 2.0), Charte.BANDEAU_ENTETE, 0)
	for col: Array in [[LIB_X, "Record", Charte.IVOIRE_3], [ARR_X + 14, "À ton arrivée", GRIS], [AUJ_X + 14, "Aujourd’hui", ROSE], [APP_X + 8, "Qui s’en approche", ORANGE]]:
		V.ecrire(carte, float(col[0]), 37, str(col[1]).to_upper(), 19, col[2], 700, 300)
	# Compteurs : à droite de la colonne « Qui s'en approche ».
	var droite := LARGEUR - 24.0
	for c: Array in [["aPortee", "%s à portée" % G.n(int(compteurs.get("aPortee", 0))), "target", ORANGE, Color(ORANGE, .16)], ["tombes", tombes, "trophy", ROSE, Color(ROSE, .16)]]:
		var texte := str(c[1])
		var l := V.largeur_texte(texte, 18) + 18 + 8 + 28
		var puce := V.puce(carte, droite - l / 2.0, 11, texte, c[4], c[3], str(c[2]), 18, 34, "ClubRecordsCount_" + str(c[0]))
		droite -= puce.size.x / C.density + 10

static func _ligne(app: Control, carte: Control, y: float, id: String, r: Dictionary) -> void:
	var meta: Array = LIBELLES.get(id, [id, "star", Charte.IVOIRE])
	var rangee := D.rect(carte, Rect2(12, y, LARGEUR - 24, LIGNE_H), Color.TRANSPARENT, 12)
	rangee.name = "ClubRecordRow_" + id
	rangee.mouse_filter = Control.MOUSE_FILTER_PASS
	var style := rangee.get_theme_stylebox("panel") as StyleBoxFlat
	rangee.mouse_entered.connect(func(): style.bg_color = Charte.PANNEAU_2)
	rangee.mouse_exited.connect(func():
		if not rangee.get_global_rect().has_point(rangee.get_global_mouse_position()): style.bg_color = Color.TRANSPARENT)
	D.line(carte, Vector2(LIB_X, y), Vector2(LARGEUR - 24, y), Charte.FILET)
	var couleur: Color = meta[2]
	D.rect(carte, Rect2(LIB_X, y + LIGNE_H / 2.0 - 20, 40, 40), Color(couleur, .14), 999)
	V.picto(carte, Rect2(LIB_X + 9, y + LIGNE_H / 2.0 - 11, 22, 22), str(meta[1]), couleur)
	var libelle := str(meta[0]).to_upper()
	var t := V.taille_pour(libelle, 24, ARR_X - LIB_X - 70)
	_n(V.ecrire(carte, LIB_X + 56, y + LIGNE_H / 2.0 + t * .36, libelle, t, Charte.IVOIRE, 700, ARR_X - LIB_X - 66), "ClubRecordLabel_" + id)
	var toi := str(r.get("etat", "")) == "avecToi"
	var equipe := str(r.get("groupe", "")) == "equipe" or id in ["largeVictoire", "affluence", "pointsMarques", "victoires", "moinsEncaisses", "affluenceMoyenne"]
	_carte(app, carte, Rect2(ARR_X, y + 6, CARTE_W, LIGNE_H - 12), id, "arrivee", r.get("arrivee"), false, equipe)
	V.picto(carte, Rect2(FLECHE_X + 14, y + LIGNE_H / 2.0 - 11, 22, 22), "arrow", ROSE if toi else Charte.IVOIRE_3)
	_carte(app, carte, Rect2(AUJ_X, y + 6, CARTE_W, LIGNE_H - 12), id, "aujourdhui", r.get("aujourdhui"), toi, equipe)
	_approche(app, carte, Rect2(APP_X, y, APP_W, LIGNE_H), id, r.get("approche"), couleur, equipe)

## Valeur affichée d'un record : score pour la plus large victoire, nombre sinon.
static func valeur_texte(id: String, tenant: Dictionary) -> String:
	if id == "largeVictoire" and tenant.get("pour") != null and tenant.get("contre") != null:
		return "%d-%d" % [int(tenant.pour), int(tenant.contre)]
	return V.milliers(tenant.get("valeur"))

static func _carte(app: Control, parent: Control, zone: Rect2, id: String, colonne: String, tenant: Variant, toi: bool, equipe: bool) -> void:
	var nom_carte := "ClubRecord_%s_%s" % [id, colonne]
	if not tenant is Dictionary:
		var vide := D.rect(parent, zone, Color.TRANSPARENT, 12, Color(Charte.IVOIRE, .14))
		vide.name = nom_carte
		D.rect(vide, Rect2(14, zone.size.y / 2.0 - 22, 44, 44), Color.TRANSPARENT, 999, Color(Charte.IVOIRE, .18))
		_n(V.ecrire(vide, zone.size.x - 16, zone.size.y / 2.0 + 11, "–", 30, Charte.IVOIRE_3, 700, 104, HORIZONTAL_ALIGNMENT_RIGHT), "ClubRecordUnknown")
		return
	var fond := D.rect(parent, zone, Color(ROSE, .12) if toi else Color(GRIS, .10), 12)
	fond.name = nom_carte
	fond.set_meta("etat", "avecToi" if toi else "avant")
	var valeur := valeur_texte(id, tenant)
	var vt := V.taille_pour(valeur, 34, 150, 800, 22)
	var vw := V.largeur_texte(valeur, vt, 800) + 4
	_n(V.ecrire(fond, zone.size.x - 16 - vw, zone.size.y / 2.0 + vt * .36, valeur, vt, ROSE if toi else Charte.IVOIRE, 800, vw), "ClubRecordValue")
	var cote := 46.0
	var club: Dictionary = app.model.get("club", {})
	var nom := str(tenant.get("nom")) if tenant.get("nom") != null else ""
	var cible := {}
	var adverse: Variant = tenant.get("adversaire")
	# Plus large victoire et affluence d'un match : sans adversaire connu, ni nom ni blason (jamais notre club contre
	# lui-même) ; seulement l'année et la valeur.
	if id in ["largeVictoire", "affluence"] and (not adverse is Dictionary or (adverse.get("nom") == null and Competition._target_club(app, str(adverse.get("id", ""))).is_empty())):
		fond.set_meta("sans_adversaire", true)
		var annee := str(tenant.get("periode")) if tenant.get("periode") != null else "–"
		var largeur := zone.size.x - 14 - vw - 26
		_n(V.ecrire(fond, 16, zone.size.y / 2.0 + 8, annee, V.taille_pour(annee, 24, largeur, 700, 14), Charte.IVOIRE_2, 700, largeur), "ClubRecordYear")
		return
	if equipe:
		if adverse is Dictionary:
			var autre := Competition._target_club(app, str(adverse.get("id", "")))
			if not autre.is_empty(): club = autre
			nom = str(adverse.get("nom")) if adverse.get("nom") != null else (G.club_name(autre) if not autre.is_empty() else "–")
			if EntityLink.available(app, "club", adverse.get("id")): cible = EntityLink.target("club", adverse.get("id"))
		else: nom = G.club_name(club)
		var ecusson := G.crest(club, C.px(cote - 4), 7.5)
		ecusson.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ecusson.custom_minimum_size = Vector2.ZERO
		fond.add_child(ecusson)
		D.place(ecusson, Rect2(14, (zone.size.y - cote) / 2.0 + 2, cote - 4, cote - 4))
	else:
		V.visage(app, fond, Rect2(14, (zone.size.y - cote) / 2.0, cote, cote), tenant.get("id"), nom, Color.TRANSPARENT)
		if tenant.get("id") != null and EntityLink.available(app, "player", tenant.get("id")): cible = EntityLink.target("player", tenant.get("id"))
	if nom.is_empty(): nom = "–"
	var detail: Array[String] = []
	if tenant.get("poste") != null and not str(tenant.poste).is_empty(): detail.append(str(tenant.poste))
	if tenant.get("periode") != null and not str(tenant.periode).is_empty(): detail.append(str(tenant.periode))
	var texte_x := 14 + cote + 12
	var place := zone.size.x - texte_x - vw - 26
	_nom(app, fond, Rect2(texte_x - 4, zone.size.y / 2.0 - 30, place + 4, 34), nom, cible, "ClubRecordName_%s_%s" % [id, colonne], 21)
	if not detail.is_empty():
		var d := " · ".join(detail)
		V.ecrire(fond, texte_x, zone.size.y / 2.0 + 24, d, V.taille_pour(d, 16, place, 600, 13), Charte.IVOIRE_3, 600, place)

## Nom : lien vers la fiche (joueur ou club) quand il existe dans le jeu, texte simple sinon.
static func _nom(app: Control, parent: Control, zone: Rect2, texte: String, cible: Dictionary, id: String, taille: float) -> void:
	var place := zone.size.x - 8
	var affiche := texte
	var t := V.taille_pour(affiche, taille, place, 700, 14)
	if V.largeur_texte(affiche, t) > place:
		affiche = abrege(texte)
		t = V.taille_pour(affiche, taille, place, 700, 14)
	# Encore trop long : deux lignes (coupure après une espace ou un trait d’union), la zone grandit vers le haut.
	var lignes: Array[String] = [affiche]
	if V.largeur_texte(affiche, t) > place:
		# Coupures possibles : après une espace ou un trait d'union.
		var morceaux := affiche.replace(" ", " |").replace("-", "-|").split("|", false)
		var coupe := 1
		while coupe < morceaux.size() - 1 and V.largeur_texte("".join(morceaux.slice(0, coupe + 1)).strip_edges(), t) <= place: coupe += 1
		if morceaux.size() > 1: lignes = ["".join(morceaux.slice(0, coupe)).strip_edges(), "".join(morceaux.slice(coupe)).strip_edges()]
	var haut := 24.0 if lignes.size() > 1 else 0.0
	var boite := Rect2(zone.position - Vector2(0, haut * .6), zone.size + Vector2(0, haut * .6))
	var ligne := zone.size.y / 2.0 + t * .36 - haut * .4
	var large := 0.0
	for l: String in lignes: large = maxf(large, V.largeur_texte(l, t))
	if cible.is_empty():
		for i in lignes.size():
			_n(V.ecrire(parent, zone.position.x + 4, zone.position.y + ligne + haut * i, lignes[i], t, Charte.IVOIRE, 700, place), id + "_texte" + ("" if i == 0 else str(i)))
		return
	var largeur := minf(large + 8, zone.size.x)
	var lien := V.zone_cliquable(parent, Rect2(boite.position, Vector2(largeur, boite.size.y)), id, texte, 6)
	var base := zone.position.y - boite.position.y + ligne
	for i in lignes.size():
		V.ecrire(lien, 4, base + haut * i, lignes[i], t, Charte.IVOIRE, 700, largeur - 4)
	D.line(lien, Vector2(4, boite.size.y - 3), Vector2(largeur - 4, boite.size.y - 3), Color(Charte.IVOIRE, .35))
	EntityLink.bind(lien, app, cible, texte)

## « Maximilien DE LA TOUR » -> « M. DE LA TOUR ».
static func abrege(nom: String) -> String:
	var mots := nom.split(" ", false)
	if mots.size() < 2: return nom
	return mots[0].left(1) + ". " + " ".join(mots.slice(1))

static func _approche(app: Control, parent: Control, zone: Rect2, id: String, approche: Variant, couleur: Color, equipe: bool) -> void:
	if not approche is Dictionary:
		_n(V.ecrire(parent, zone.position.x + 12, zone.position.y + zone.size.y / 2.0 + 10, "–", 28, Charte.IVOIRE_3, 700, 40), "ClubRecordNoChaser_" + id)
		return
	var boite := Control.new()
	boite.name = "ClubRecordChaser_" + id
	boite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(boite)
	D.place(boite, zone)
	var cote := 44.0
	var cible := {}
	var nom := str(approche.get("nom")) if approche.get("nom") != null else ""
	if equipe or approche.get("id") == null and nom.is_empty():
		var ecusson := G.crest(app.model.get("club", {}), C.px(cote - 4), 7.5)
		ecusson.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ecusson.custom_minimum_size = Vector2.ZERO
		boite.add_child(ecusson)
		D.place(ecusson, Rect2(8, (zone.size.y - cote) / 2.0 + 2, cote - 4, cote - 4))
		nom = str(approche.get("periode")) if approche.get("periode") != null else "–"
	else:
		V.visage(app, boite, Rect2(8, (zone.size.y - cote) / 2.0, cote, cote), approche.get("id"), nom, Color(Charte.VERT_CLAIR, .7))
		if approche.get("id") != null and EntityLink.available(app, "player", approche.get("id")): cible = EntityLink.target("player", approche.get("id"))
		if nom.is_empty(): nom = "–"
	_nom(app, boite, Rect2(60, zone.size.y / 2.0 - 30, 270, 34), nom, cible, "ClubRecordChaserName_" + id, 20)
	V.ecrire(boite, 64, zone.size.y / 2.0 + 24, V.milliers(approche.get("valeur")), 16, Charte.IVOIRE_3, 600, 200)
	var ratio := clampf(float(approche.get("ratio", 0.0)), 0.0, 1.0)
	var a_portee := bool(approche.get("aPortee", false))
	var barre := Rect2(340, zone.size.y / 2.0 - 5, 150, 10)
	D.rect(boite, barre, Charte.PANNEAU_3, 999)
	if ratio > 0.0: D.rect(boite, Rect2(barre.position, Vector2(maxf(10.0, barre.size.x * ratio), barre.size.y)), ORANGE if a_portee else couleur, 999)
	var ecart := "à " + V.milliers(approche.get("ecart", 0))
	var puce := V.puce(boite, 574, zone.size.y / 2.0 - 17, ecart, Color(ORANGE, .16) if a_portee else Charte.PANNEAU_3, ORANGE if a_portee else Charte.IVOIRE_2, "target" if a_portee else "", 18, 34, "ClubRecordGap_" + id, 140)
	puce.set_meta("a_portee", a_portee)
