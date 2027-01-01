extends "res://ui/contextual/live_view_plaques.gd"
## Écran 13 « Match en direct » (live_view.gd), morceau : petites fenêtres du direct : club, joueur, consignes.

## Nom d'un de nos joueurs cliqué (journal, bannière d'essai, fenêtre Équipe, entracte) : sa petite fenêtre par-dessus
## le match (`ouvrir_fenetre_joueur`).
func ouvrir_joueur(id: String) -> void:
	ouvrir_fenetre_joueur(id)

func oublier_demandes_panneaux() -> void:
	_pause_voulue = 0
	_pause_clic = false
	_reprendre_apres = false
	_reprise_en_route = false
	if is_instance_valid(equipe): equipe.oublier_demandes_pause()
	if is_instance_valid(regie): regie.oublier_demandes_panneaux()

## Reprise envoyée par la fenêtre Équipe à sa fermeture : une petite fenêtre ouverte avant la réponse redemande la pause.
func noter_reprise() -> void:
	_reprise_en_route = true

func _suspendre() -> void:
	var live := _live()
	if live.is_empty() or live.get("finished", false): return
	# Fenêtre Équipe tout juste fermée, reprise pas encore envoyée : le match reste en pause et repartira avec cette fenêtre.
	if is_instance_valid(equipe) and equipe.reprise_attendue() and bool(live.get("paused", false)) and not bool(live.get("atBreak", false)):
		equipe.oublier_demandes_pause()
		_reprendre_apres = true
		return
	var etat := _etat_bandeau()
	# Une petite fenêtre rouverte juste après en avoir fermé une : la reprise demandée à la fermeture n'a pas encore de
	# réponse (envoyée, ou en file derrière une minute en route, bandeau toujours sur « Reprendre ») ; la pause est
	# redemandée dès la réponse du jeu, aussi lente soit-elle.
	if _reprise_en_route and (app.waiting or _pause_voulue < 0):
		_reprendre_apres = true
		_pause_voulue = 1
		_pause_clic = false
		return
	if str(etat.pause) != "PAUSE" or not bool(etat.pause_possible): return
	_reprendre_apres = true
	# Minute du direct en route (la 3D attend la suite d'un temps fort) : la pause prend la file du jeu et part
	# dans la même réponse, avant que la minute suivante ne se lance derrière la page ou la fenêtre.
	if app.waiting and str(app.get("last_command")) == "tick" and (app.get("queued_action") as Dictionary).is_empty():
		app._command("pause", {"paused": true})
		director._refresh_controls()
	elif app.waiting or app.closing or app.connection_error:
		_pause_voulue = 1
		_pause_clic = false
	else: director.command("pause", {"paused": true})

## Relance le match s'il est en pause (et pas fini).
func _relancer() -> void:
	_reprendre_apres = false
	var live := _live()
	if live.is_empty() or live.get("finished", false) or not director._talk().is_empty(): return
	if app.waiting or app.closing or app.connection_error:
		_pause_voulue = -1
		_pause_clic = false
		_reprise_en_route = true
	elif live.get("paused", false):
		_reprise_en_route = true
		director.command("pause", {"paused": false})

# --- Menu du match (Échap) ----------------------------------------------------------

## Plaque du club `cote` (0 : recevant, 1 : visiteur) : sa petite fenêtre.
func ouvrir_fiche_club(cote: int) -> void:
	var teams: Array = _live().get("teams", [])
	if cote < 0 or cote >= teams.size() or not teams[cote] is Dictionary or teams[cote].get("id") == null: return
	ouvrir_fiche_club_id(int(float(teams[cote].id)))

## Petite fenêtre d'un club par son identifiant (plaques, autres matchs et classement en direct de l'entracte) :
## écusson ou logo, rang et points, forme récente en pastilles ; s'il joue ce match, score et chiffres du match en tuiles.
func ouvrir_fiche_club_id(id: int) -> void:
	if id < 0: return
	var teams: Array = _live().get("teams", [])
	var cote := -1
	for i in teams.size():
		if teams[i] is Dictionary and teams[i].get("id") != null and int(float(teams[i].id)) == id: cote = i
	var ligne := _ligne_classement(id)
	var club: Dictionary = _club_complet(teams[cote] if cote >= 0 else ligne if not ligne.is_empty() else {"id": id})
	if cote < 0 and ligne.is_empty() and not club.has("name"): return
	var rencontre := {} if cote >= 0 else _match_du_club(id)
	var meilleurs := _meilleurs_du_match(cote) if cote >= 0 else []
	var hauteur := (646.0 if not meilleurs.is_empty() else 500.0) if cote >= 0 else (520.0 if not rencontre.is_empty() else 320.0)
	var fond := _ouvrir_fenetre(FENETRE_CLUB, S.G.club_name(club).to_upper(), 1040, hauteur)
	fond.set_meta("club_id", id)
	_bande(fond, 160, [_couleur_club(club, 1)])
	_blason_fenetre(fond, club, Rect2(28, 10, 140, 140), "MatchFenetreClubEcusson")
	_titre_bande(fond, FENETRE_CLUB, 196, 84, 46, 730)
	var nous: bool = app.model.get("club") is Dictionary and str(app.model.club.get("id", "")) == str(id)
	# Où il joue ce match, et notre club.
	var x := 196.0
	if cote >= 0:
		var lieu := "Domicile" if cote == 0 else "Extérieur"
		x += Pieces.pastille(fond, x, 106, lieu, "home" if cote == 0 else "bus", "MatchFenetreClubLieu") + 10.0
	if nous: Pieces.pastille(fond, x, 106, "Nous", "star", "MatchFenetreClubNous", "", Charte.GAIN)
	# Saison : rang et points officiels, forme, puis la place si les scores du moment en restaient là.
	var rang := int(ligne.get("rank", club.get("rank", 0)))
	var direct := _place_en_direct(id)
	Pieces.tuile(fond, Rect2(32, 180, 160, 112), ("1er" if rang == 1 else "%de" % rang) if rang > 0 else "—", "classement", Charte.IVOIRE, "MatchFenetreClubRang", 50, "", "trophy")
	Pieces.tuile(fond, Rect2(204, 180, 140, 112), str(int(ligne.get("points", club.get("points", 0)))), "points", Charte.IVOIRE, "MatchFenetreClubPoints", 50)
	_forme_club(fond, Rect2(356, 180, 356.0 if not direct.is_empty() else 652.0, 112), ligne.get("form", []) if ligne.get("form") is Array else [])
	if not direct.is_empty():
		var place := int(direct.get("rang", 0))
		var officiel: int = int(direct.rangOfficiel) if direct.get("rangOfficiel") != null else place
		Pieces.tuile(fond, Rect2(724, 180, 284, 112), "%s · %d pts" % ["1er" if place == 1 else "%de" % place, int(direct.get("points", 0))], "si ça finit ainsi",
			Charte.GAIN if place < officiel else Charte.PERTE if place > officiel else Charte.IVOIRE, "MatchFenetreClubDirect", 42)
	if cote < 0:
		if not rencontre.is_empty(): _affiche_du_club(fond, rencontre, Rect2(32, 348, 976, 140))
		return
	# Le match en cours, jamais en avance sur l'image (le moteur a une minute d'avance en temps forts) : le score du
	# bandeau, la minute de l'horloge, les essais et chiffres du direct borné (tiroir Statistiques).
	var live := _live()
	var marque := score_affiche()
	var pour := marque[cote]
	var contre := marque[1 - cote]
	var minute := clock.text.strip_edges()
	_surtitre_fenetre(fond, 32, 332, "CE MATCH · %s" % (minute if not minute.is_empty() else "%d’" % maxi(1, int(live.get("minute", 0)))))
	var tuiles: Array = [["%d – %d" % [pour, contre], "score", Charte.GAIN if pour > contre else Charte.PERTE if pour < contre else Charte.IVOIRE, "Score"]]
	tuiles.append([str(_essais_montres(cote)), "essais", Charte.IVOIRE, "Essais"])
	for libelle: Array in [["Possession", "possession"], ["Territoire", "territoire"], ["Pénalités concédées", "pénalités"]]:
		tuiles.append([_chiffre_match(str(libelle[0]), cote), str(libelle[1]), Charte.IVOIRE, str(libelle[0]).get_slice(" ", 0)])
	var gauche := 32.0
	for i in tuiles.size():
		var t: Array = tuiles[i]
		var largeur := 248.0 if i == 0 else 170.0
		Pieces.tuile(fond, Rect2(gauche, 348, largeur, 120), str(t[0]), str(t[1]), t[2], "MatchFenetreClub" + str(t[3]), 60 if i == 0 else 48)
		gauche += largeur + 12.0
	fond.set_meta("cote", cote)
	if meilleurs.is_empty(): return
	_surtitre_fenetre(fond, 32, 506, "SES MEILLEURS DU MATCH" if not nous else "NOS MEILLEURS DU MATCH")
	for i in meilleurs.size(): _carte_meilleur(fond, Rect2(32 + i * 329.3, 520, 317.3, 102), meilleurs[i], club, i)

# --- Pièces communes des petites fenêtres : bande aux couleurs du club, blason, visages --------------------------------

## Bande de tête aux couleurs d'un club (deux clubs : l'un puis l'autre), dans l'arrondi haut de la fenêtre.
func _bande(fond: Panel, hauteur: float, couleurs: Array) -> void:
	var bande := Panel.new()
	bande.name = "MatchFenetreBande"
	bande.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bande.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var style := StyleBoxFlat.new()
	style.bg_color = Charte.PANNEAU
	style.corner_radius_top_left = Charte.RAYON_PANNEAU - 1
	style.corner_radius_top_right = Charte.RAYON_PANNEAU - 1
	style.anti_aliasing = true
	bande.add_theme_stylebox_override("panel", style)
	fond.add_child(bande)
	fond.move_child(bande, 0)
	bande.position = Vector2.ONE
	bande.size = Vector2(fond.size.x - 2.0, C.px(hauteur))
	var gradient := Gradient.new()
	var premiere := C.readable_primary_fill(couleurs[0])
	gradient.set_color(0, premiere)
	gradient.set_color(1, C.readable_primary_fill(couleurs[1]) if couleurs.size() > 1 else premiere.darkened(0.62))
	if couleurs.size() > 1: gradient.add_point(0.5, Charte.PANNEAU)
	var image := GradientTexture2D.new()
	image.gradient = gradient
	image.width = 256
	image.height = 4
	var teinte := TextureRect.new()
	teinte.texture = image
	teinte.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	teinte.stretch_mode = TextureRect.STRETCH_SCALE
	teinte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bande.add_child(teinte)
	teinte.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

## Titre de la fenêtre, en grand sur la bande : corps réduit si le nom est long.
func _titre_bande(fond: Panel, nom: String, x: float, base: float, taille: int, largeur: float, couleur: Color = Charte.IVOIRE) -> Label:
	var titre := fond.find_child(nom + "Titre", false, false) as Label
	if titre == null: return null
	var corps := maxi(C.plancher, C.px(taille))
	while corps > maxi(C.plancher, C.px(20)) and Charte.TITRE_FICHE.get_string_size(titre.text, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x > largeur * C.density: corps -= 1
	titre.add_theme_font_override("font", Charte.TITRE_FICHE)
	titre.add_theme_font_size_override("font_size", corps)
	titre.add_theme_color_override("font_color", couleur)
	titre.position = Vector2(C.px(x), C.px(base) - Charte.TITRE_FICHE.get_ascent(corps))
	titre.size = Vector2(C.px(largeur), Charte.TITRE_FICHE.get_height(corps))
	return titre

func _surtitre_fenetre(parent: Node, x: float, base: float, texte: String) -> Label:
	return D.text(parent, x, base, texte, 17, Charte.IVOIRE_2, 700, 600)

func _blason_fenetre(parent: Node, club: Dictionary, zone: Rect2, nom: String) -> Control:
	var ecusson := ecusson_club(club, C.px(zone.size.x))
	ecusson.name = nom
	ecusson.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(ecusson)
	D.place(ecusson, zone)
	return ecusson

## Cinq derniers résultats de championnat, le plus récent à droite ; les matchs pas encore joués restent en creux.
func _forme_club(fond: Panel, zone: Rect2, resultats: Array) -> void:
	var forme := resultats.slice(maxi(0, resultats.size() - 5))
	var bloc := D.rect(fond, zone, Charte.PANNEAU_2, Charte.RAYON_CARTE)
	bloc.name = "MatchFenetreClubForme"
	bloc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	D.text(bloc, 14, 103, "FORME", 14, Charte.IVOIRE_2, 600, 200)
	for i in 5:
		var joue := i < forme.size()
		var code := str(forme[i]) if joue else ""
		var teinte: Color = FORME_TEINTES.get(code, Charte.IVOIRE_2)
		var case := D.rect(bloc, Rect2(14 + i * 66, 16, 56, 56), Color(teinte, .22) if joue else Charte.PANNEAU_3, Charte.RAYON_PETIT, teinte if joue else Color.TRANSPARENT)
		case.name = "MatchFenetreClubForme%d" % i
		case.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if joue: D.text(case, 28, 41, code, 30, teinte, 800, 56, HORIZONTAL_ALIGNMENT_CENTER)

## Journée en direct telle que l'écran la montre (multiplex et classement de l'entracte), {} sans elle.
func _journee_montree() -> Dictionary:
	var vue: Variant = regie.between.journee_vue if regie != null and is_instance_valid(regie.between) else null
	return vue if vue is Dictionary else {}

func _place_en_direct(id: int) -> Dictionary:
	for r: Variant in _journee_montree().get("classement", []):
		if r is Dictionary and r.get("clubId") != null and int(float(r.clubId)) == id: return r
	return {}

## Match de la journée que joue ce club en ce moment (jamais le nôtre : il a sa propre vue), {} sinon.
func _match_du_club(id: int) -> Dictionary:
	for m: Variant in _journee_montree().get("matchs", []):
		if not m is Dictionary: continue
		for cle: String in ["home", "away"]:
			if m.get(cle) is Dictionary and m[cle].get("id") != null and int(float(m[cle].id)) == id: return m
	return {}

func _club_de_journee(c: Dictionary) -> Dictionary:
	return _club_complet({"id": c.get("id"), "name": c.get("nom", ""), "abbr": c.get("abbr", "")}) if c.get("id") != null else c

## Affiche du match d'un club : deux blasons, le score en grand, la minute.
func _affiche_du_club(fond: Panel, rencontre: Dictionary, zone: Rect2) -> void:
	var fini := bool(rencontre.get("fini", false))
	_surtitre_fenetre(fond, zone.position.x, zone.position.y - 16, "SON MATCH · %s" % ("TERMINÉ" if fini else "%d′" % int(rencontre.get("minute", 0))))
	var carte := D.rect(fond, zone, Charte.PANNEAU_2, Charte.RAYON_CARTE)
	carte.name = "MatchFenetreClubAffiche"
	var cotes: Array = [rencontre.get("home", {}), rencontre.get("away", {})]
	D.text(carte, zone.size.x / 2.0, 98, "%d – %d" % [int(cotes[0].get("score", 0)), int(cotes[1].get("score", 0))], 76, Charte.IVOIRE, 800, 280, HORIZONTAL_ALIGNMENT_CENTER).name = "MatchFenetreClubAfficheScore"
	for k in 2:
		var c := _club_de_journee(cotes[k])
		_blason_fenetre(carte, c, Rect2(20 if k == 0 else zone.size.x - 116, 22, 96, 96), "MatchFenetreClubAfficheEcusson%d" % k)
		var nom := D.text(carte, 132 if k == 0 else zone.size.x - 132, 80, S.G.club_name(c).to_upper(), 24, Charte.IVOIRE, 700, 210, HORIZONTAL_ALIGNMENT_LEFT if k == 0 else HORIZONTAL_ALIGNMENT_RIGHT)
		D.fit_title(nom, 210, 60)
	Pieces.rendre_cliquable(carte, zone.size, func(): call("ouvrir_fenetre_match", rencontre), "MatchFenetreClubAfficheLien", "Voir ce match", "", Charte.RAYON_CARTE)

## Trois meilleures notes montrées d'un club du match : [{id, nom, note}]. Un joueur sans aucun fait de jeu n'y est pas.
func _meilleurs_du_match(cote: int) -> Array:
	var live := _montre()
	var direct: Dictionary = live.get("direct", {}) if live.get("direct") is Dictionary else {}
	var liste: Array = []
	if cote == _camp_stats(live):
		var notes: Dictionary = direct.get("notes", {}) if direct.get("notes") is Dictionary else {}
		for p: Variant in app.model.get("squad", []):
			if not p is Dictionary: continue
			var n: Variant = notes.get(str(p.get("id", "")))
			if n is Dictionary and int(n.get("faits", 0)) > 0: liste.append({"id": str(p.id), "nom": str(p.get("name", "")), "note": float(n.get("note", 0.0))})
	else:
		for j: Variant in direct.get("adversaire", []) if direct.get("adversaire") is Array else []:
			if j is Dictionary and int(j.get("faits", 0)) > 0 and not str(j.get("nom", "")).is_empty(): liste.append({"id": str(j.get("joueur", "")), "nom": str(j.nom), "note": float(j.get("note", 0.0))})
	liste.sort_custom(func(a: Dictionary, b: Dictionary): return a.note > b.note or (a.note == b.note and a.id < b.id))
	return liste.slice(0, 3) if liste.size() >= 3 else []

func _carte_meilleur(fond: Panel, zone: Rect2, j: Dictionary, club: Dictionary, index: int) -> void:
	var carte := D.rect(fond, zone, Charte.PANNEAU_2, Charte.RAYON_CARTE)
	carte.name = "MatchFenetreClubMeilleur%d" % index
	_visage_fenetre(carte, Rect2(0, 0, 102, zone.size.y), j.id, club)
	var nom := D.text(carte, 118, 44, ApresMatch.famille(j.nom), 24, Charte.IVOIRE, 700, zone.size.x - 128)
	D.fit_title(nom, zone.size.x - 128, 34, 1)
	_note_fenetre(carte, Rect2(118, 58, 58, 32), j.note)
	if not (load("res://ui/immersive08/fiche_commune.gd").trouver(app, j.id, "squad") as Dictionary).is_empty():
		Pieces.rendre_cliquable(carte, zone.size, func(): ouvrir_fenetre_joueur(j.id), carte.name + "Lien", j.nom, "", Charte.RAYON_CARTE)

func _note_fenetre(parent: Node, zone: Rect2, note: float) -> void:
	var pilule := D.rect(parent, zone, Charte.couleur_note(note), Charte.RAYON_PETIT)
	D.text(pilule, zone.size.x / 2.0, zone.size.y * 0.78, ("%.1f" % note).replace(".", ","), roundi(zone.size.y * 0.75), Charte.encre_note(note), 800, zone.size.x, HORIZONTAL_ALIGNMENT_CENTER)

## Visage d'un joueur des deux camps, recadré dans une carte arrondie ; jamais vu : le maillot de son club.
func _visage_fenetre(parent: Node, zone: Rect2, id: String, club: Dictionary) -> Panel:
	var cadre := D.rect(parent, zone, Charte.PANNEAU_3, Charte.RAYON_CARTE)
	cadre.name = "MatchFenetreVisage"
	cadre.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	var Commune: Script = load("res://ui/immersive08/fiche_commune.gd")
	var trouve: Dictionary = Commune.trouver(app, id, "squad")
	if trouve.is_empty(): trouve = Commune.trouver(app, id, "adverse")
	var image: TextureRect
	if trouve.is_empty():
		image = load("res://ui/tenue_club.gd").maillot(club)
		if image == null: return cadre
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	else:
		image = S.G.portrait_lazy(int(trouve.joueur.get("portraitIndex", 0)), C.px(maxf(zone.size.x, zone.size.y)), trouve.joueur)
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		image.set_meta("sans_bulle", true)
	image.tooltip_text = ""
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.custom_minimum_size = Vector2.ZERO
	cadre.add_child(image)
	D.place(image, Rect2(Vector2.ZERO, zone.size))
	return cadre

## Fenêtre d'un club du match ouverte pendant la minute en cours (la pause part dès que le jeu est libre) : son score
## et ses essais suivent le bandeau si un point y est montré avant la pause.
func _suivre_score_fenetre_club() -> void:
	if not is_instance_valid(fenetre_hote): return
	var fond: Control = fenetre_hote.find_child("MatchFenetreClubPanneau", true, false)
	if fond == null or not fond.has_meta("cote"): return
	var valeur: Label = fond.find_child("MatchFenetreClubScoreValeur", true, false)
	if valeur == null: return
	var cote := int(fond.get_meta("cote"))
	var marque := score_affiche()
	var texte := "%d – %d" % [marque[cote], marque[1 - cote]]
	if valeur.text == texte: return
	valeur.text = texte
	valeur.add_theme_color_override("font_color", Charte.GAIN if marque[cote] > marque[1 - cote] else Charte.PERTE if marque[cote] < marque[1 - cote] else Charte.IVOIRE)
	var essais: Label = fond.find_child("MatchFenetreClubEssaisValeur", true, false)
	if essais != null: essais.text = str(_essais_montres(cote))

## Petite fenêtre d'un de nos joueurs : portrait, poste et numéro, note du match, énergie (jauge), niveau, puis ses
## essais, plaquages et mètres du match en tuiles. Rien pour un adversaire (pas de fiche).
func ouvrir_fenetre_joueur(id: String) -> void:
	_mini_fiche().cacher(app)
	var trouve: Dictionary = load("res://ui/immersive08/fiche_commune.gd").trouver(app, id, "squad")
	if trouve.is_empty(): return
	var joueur: Dictionary = (trouve.joueur as Dictionary).duplicate()
	var live := _montre()
	var numero := -1
	var titulaire := false
	for liste: String in ["lineup", "reserves"]:
		var rangs: Array = live.get(liste, []) if live.get(liste) is Array else []
		for n in rangs.size():
			if rangs[n] is Dictionary and str(rangs[n].get("id", "")) == id:
				joueur.merge(rangs[n], true)
				titulaire = liste == "lineup"
				numero = n + 1 if titulaire else n + 16
	var direct: Dictionary = live.get("direct", {}) if live.get("direct") is Dictionary else {}
	var notes: Dictionary = direct.get("notes", {}) if direct.get("notes") is Dictionary else {}
	var cartons := {}
	var liste_cartons: Array = direct.get("cartons", []) if direct.get("cartons") is Array else []
	for carton: Variant in liste_cartons:
		if carton is Dictionary: cartons[str(carton.get("id", ""))] = carton
	var feuille: Dictionary = direct.get("feuille", {}) if direct.get("feuille") is Dictionary else {}
	var d := Tableau.donnees_joueur(joueur, notes, cartons, feuille)
	var fond := _ouvrir_fenetre(FENETRE_JOUEUR, str(joueur.get("name", "")).to_upper(), 960, 420)
	fond.set_meta("player_id", id)
	var club := _club_complet(S.Base.equipe_dirigee(app.model))
	_bande(fond, 150, [_couleur_club(club, 0)])
	# Portrait en grand, à cheval sur la bande et les chiffres.
	_visage_fenetre(fond, Rect2(32, 28, 250, 360), id, club).name = "MatchFenetreJoueurPortrait"
	_titre_bande(fond, FENETRE_JOUEUR, 310, 78, 42, 560)
	# Poste, numéro, état : pastilles.
	var x := 310.0
	var poste := str(joueur.get("pos", ""))
	if not poste.is_empty(): x += Pieces.pastille(fond, x, 98, poste, "people", "MatchFenetreJoueurPoste") + 10.0
	if numero > 0: x += Pieces.pastille(fond, x, 98, "N° %d" % numero, "", "MatchFenetreJoueurNumero") + 10.0
	if bool(d.get("blesse", false)): Pieces.pastille(fond, x, 98, "Blessé", "warning", "MatchFenetreJoueurEtat", "", Charte.PERTE)
	elif bool(d.get("carton", false)): Pieces.pastille(fond, x, 98, "Carton jaune", "warning", "MatchFenetreJoueurEtat", "", Charte.INTENSIF)
	elif numero > 0: Pieces.pastille(fond, x, 98, "Sur le terrain" if titulaire else "Banc", "check" if titulaire else "", "MatchFenetreJoueurEtat", "", Charte.GAIN if titulaire else Charte.IVOIRE_2)
	# Note du match (barème de l'entracte), énergie, niveau.
	var largeur := (960.0 - 310.0 - 32.0 - 2 * 12.0) / 3.0
	var note_connue := notes.has(id)
	var note := float(d.get("note", 6.5))
	var teinte_note: Color = load("res://ui/contextual/match_between.gd")._teinte_note(note) if note_connue else Charte.IVOIRE_3
	Pieces.tuile(fond, Rect2(310, 168, largeur, 112), ("%.1f" % note).replace(".", ",") if note_connue else "—", "note du match", teinte_note, "MatchFenetreJoueurNote", 50, "", "rating")
	var energie := clampf(float(d.get("energie", 100.0)), 0.0, 100.0)
	var teinte_energie := Charte.CONDITION if energie >= 75.0 else Charte.INTENSIF if energie >= 55.0 else Charte.PERTE
	var tuile_energie := Pieces.tuile(fond, Rect2(310 + largeur + 12.0, 168, largeur, 112), "%d %%" % roundi(energie), "énergie", teinte_energie, "MatchFenetreJoueurEnergie", 50, "", "heart")
	D.bar(tuile_energie, Rect2(12, 12, largeur - 52, 8), energie, teinte_energie)
	# Niveau : lettre du staff (notation façon FM), jamais le chiffre du moteur.
	var fiche_niv: Dictionary = joueur
	for p: Variant in app.model.get("squad", []):
		if p is Dictionary and str(p.get("id", "")) == str(joueur.get("id", "")): fiche_niv = p
	var Notation: Script = load("res://ui/notation_staff.gd")
	var l_niv: Dictionary = Notation.lettre_champ(fiche_niv, "rating", true, app.model)
	var niveau_connu := int(l_niv.bas) >= 0
	Pieces.tuile(fond, Rect2(310 + 2 * (largeur + 12.0), 168, largeur, 112), Notation.texte_note(l_niv) if niveau_connu else "—", "niveau", Notation.couleur(int(l_niv.haut)).lightened(.15) if niveau_connu else Charte.IVOIRE, "MatchFenetreJoueurNiveau", 50)
	# Ses chiffres du match.
	for i in 3:
		var cle: String = ["essais", "plaquages", "metres"][i]
		var valeur := str(int(d.get(cle, 0))) if note_connue or not feuille.is_empty() else "—"
		Pieces.tuile(fond, Rect2(310 + i * (largeur + 12.0), 292, largeur, 96), valeur, ["essais", "plaquages", "mètres"][i], Charte.IVOIRE, "MatchFenetreJoueur" + cle.capitalize(), 42)

## Ouvre le calque d'une petite fenêtre du direct et rend son panneau (unités du gabarit 2248 × 1230, centré).
## Une fenêtre déjà ouverte est remplacée. Le match se met en pause (sauf sous la fenêtre Équipe, qui tient la pause),
## sauf `pause` faux : le match continue derrière (fenêtre d'un joueur, idée 32).
func _ouvrir_fenetre(nom: String, titre: String, largeur: float, hauteur: float, pause: bool = true) -> Panel:
	_mini_fiche().cacher(app)
	if drawer.visible: _fermer_tiroir()
	_retirer_fenetre()
	if pause and not (is_instance_valid(equipe) and equipe.visible): _suspendre()
	var hote := Control.new()
	hote.name = "MatchFenetre"
	hote.mouse_filter = Control.MOUSE_FILTER_STOP
	hote.z_index = 5
	S.full(hote)
	add_child(hote)
	fenetre_hote = hote
	# Voile sur tout l'écran (le cadre commun ne couvre que la toile au gabarit) : clic à côté = fermer.
	var voile := Button.new()
	voile.name = "MatchFenetreACote"
	voile.focus_mode = Control.FOCUS_NONE
	for etat: String in ["normal", "hover", "pressed", "focus"]:
		var fond_voile := StyleBoxFlat.new()
		fond_voile.bg_color = Color(Charte.NUIT, .45)
		voile.add_theme_stylebox_override(etat, fond_voile)
	voile.pressed.connect(func(): PetiteFenetre.fermer_derniere(get_tree()))
	S.full(voile)
	hote.add_child(voile)
	var toile := Control.new()
	toile.name = "MatchFenetreToile"
	toile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var taille := Vector2(2248, 1230) * C.density
	toile.set_anchors_preset(Control.PRESET_CENTER)
	toile.offset_left = -taille.x / 2.0
	toile.offset_right = taille.x / 2.0
	toile.offset_top = -taille.y / 2.0
	toile.offset_bottom = taille.y / 2.0
	hote.add_child(toile)
	var fond := FenetreVisuelle.ouvrir(toile, nom, titre, "", largeur, hauteur, func(): _apres_fenetre(hote))
	# Le voile du cadre commun reste cliquable (fermer) mais transparent : celui de l'écran le remplace.
	var voile_cadre := toile.find_child(nom + "Voile", true, false) as Button
	if voile_cadre != null:
		for etat: String in ["normal", "hover", "pressed", "focus"]: voile_cadre.add_theme_stylebox_override(etat, StyleBoxEmpty.new())
	# Toutes les petites fenêtres du direct en ardoise claire (teinte D), comme la fenêtre d'un joueur (Léo, 23/11).
	preload("res://ui/contextual/match_menu_joueur.gd").habiller(fond, nom)
	director._refresh_controls()
	return fond

## Fenêtre refermée (Échap, ✕, clic à côté) : le match repart s'il jouait.
func _apres_fenetre(hote: Control) -> void:
	if is_instance_valid(hote): hote.queue_free()
	if hote != fenetre_hote: return
	fenetre_hote = null
	if _reprendre_apres and not (is_instance_valid(equipe) and equipe.visible): _relancer()
	director._refresh_controls()

## Retire la fenêtre ouverte sans relancer le match (une autre la remplace).
func _retirer_fenetre() -> void:
	if not is_instance_valid(fenetre_hote): return
	for noeud: Node in fenetre_hote.find_children("*", "", true, false):
		if noeud.is_in_group(PetiteFenetre.GROUPE): noeud.remove_from_group(PetiteFenetre.GROUPE)
	remove_child(fenetre_hote)
	fenetre_hote.queue_free()
	fenetre_hote = null

## Ferme la petite fenêtre ouverte comme Échap (tests, fin de match).
func fermer_fenetre() -> void:
	if not fenetre_ouverte(): return
	for noeud: Node in fenetre_hote.find_children("*", "", true, false):
		if noeud.is_in_group(PetiteFenetre.GROUPE):
			noeud.remove_from_group(PetiteFenetre.GROUPE)
			var fermer: Variant = noeud.get_meta(PetiteFenetre.FERMER, Callable())
			if fermer is Callable and (fermer as Callable).is_valid(): (fermer as Callable).call()
			return

# --- Statistiques détaillées du match (lien « Stats » de la barre du match 2D) ---------------------------------------

## Grande fenêtre des statistiques par-dessus le match (✕, Échap, clic à côté) : le match continue derrière, les
## chiffres suivent l'image (jamais en avance sur elle, jamais en recul).
const STATS_MEMOIRE := &"match_stats_memoire"
## Temps laissé à la fiche du club adverse avant de répartir sans ses qualités.
const STATS_ATTENTE_MS := 8000
const Stats = preload("res://ui/contextual/match_stats_detail.gd")
const FicheClubStats = preload("res://ui/immersive08/club_sheet_canvas.gd")

func ouvrir_fenetre_stats_detail() -> void:
	_demander_fiche_adverse()
	var d := _donnees_stats()
	if d.is_empty(): return
	# Échelle de la taille actuelle de l'écran (le jeu a pu changer de taille depuis le coup d'envoi) : la page tient
	# toujours entière, sans défilement ni coupe.
	var ecran := get_viewport_rect().size
	C.configure(ecran.y, ecran.x)
	var fond := _ouvrir_fenetre(Stats.NOM, "", Stats.LARGEUR, Stats.HAUTEUR, false)
	Stats.construire(fond, d)
	var jeu: Control = app
	# La croix reste au-dessus du contenu ; elle ferme la fenêtre d'un seul clic, mini-fiche comprise (retirée à l'appui).
	var croix := fond.find_child(Stats.NOM + "Fermer", false, false) as Button
	if croix != null:
		fond.move_child(croix, -1)
		croix.button_down.connect(func(): _fermer_fiche_stats(jeu))
	# La mini-fiche ouverte d'ici part avec la fenêtre (Échap, remplacement, causerie).
	fond.tree_exiting.connect(func(): _fermer_fiche_stats(jeu))
	var veille := Timer.new()
	veille.name = "MatchStatsDetailVeille"
	veille.wait_time = 0.2
	veille.autostart = true
	veille.ignore_time_scale = true
	fond.add_child(veille)
	fond.set_meta("signature", Stats.signature(d))
	veille.timeout.connect(func():
		# Pas de redessin entre l'appui et le relâchement : le clic sur un nom serait perdu.
		if not is_instance_valid(fond) or bool(app.get("pointer_held")): return
		_demander_fiche_adverse()
		_completer_fiche_stats()
		var nouvelles := _donnees_stats()
		if nouvelles.is_empty() or Stats.signature(nouvelles) == str(fond.get_meta("signature", "")): return
		fond.set_meta("signature", Stats.signature(nouvelles))
		Stats.actualiser(fond, nouvelles)
		_rattacher_fiche_stats(fond))

func fenetre_stats_ouverte() -> bool:
	return fenetre_ouverte() and fenetre_hote.find_child(Stats.NOM + "Corps", true, false) != null

## Après-match : la fenêtre des statistiques ne reste jamais par-dessus.
func ranger_fenetre_stats() -> void:
	if fenetre_stats_ouverte():
		_fermer_fiche_stats(app)
		fermer_fenetre()

## Camp du moteur du club dirigé.
func _camp_stats(live: Dictionary) -> int:
	var direct: Variant = live.get("direct")
	var camp := int(direct.get("camp", 0)) if direct is Dictionary else 0
	return camp if camp in [0, 1] else 0

func _club_adverse() -> int:
	var live := _live()
	var teams: Array = live.get("teams", [])
	var eux := 1 - _camp_stats(live)
	# Sélection : l'adversaire est une nation (identifiant de rencontre, pas un club) : aucune fiche de club.
	if teams.size() >= 2 and teams[eux] is Dictionary and not str(teams[eux].get("nation", "")).is_empty(): return -1
	return int(float(str(teams[eux].get("id", -1)))) if teams.size() >= 2 and teams[eux] is Dictionary else -1

## Fiche du club adverse (lecture seule, la même que l'avant-match) : mini-fiches et qualités d'avant-match.
func _demander_fiche_adverse() -> void:
	var id := _club_adverse()
	if id < 0 or not FicheClubStats.cached(app, id).is_empty(): return
	var cle := "%d|%s" % [id, FicheClubStats.stamp(app)]
	if str(app.get_meta("club_sheet_requested", "")) == cle or bool(app.waiting): return
	if app._command("club_sheet", {"club": id}): app.set_meta("club_sheet_requested", cle)

## Mémoire du match : borne montrée (elle ne recule pas), qualités figées, répartitions déjà faites, noms.
func _memoire_stats(live: Dictionary) -> Dictionary:
	var direct: Variant = live.get("direct")
	var rencontre := str(direct.get("rencontre", "")) if direct is Dictionary else ""
	var n: int = (live.get("events", []) as Array).size()
	var m: Variant = app.get_meta(STATS_MEMOIRE, {})
	if not (m is Dictionary and str(m.get("rencontre", "?")) == rencontre and n >= int(m.get("n", 0))):
		m = {"rencontre": rencontre, "n": 0, "limite": 0, "attribues": {}, "valeurs": {}, "noms": {}, "pret": false, "depuis": Time.get_ticks_msec()}
		app.set_meta(STATS_MEMOIRE, m)
	m.n = n
	return m

## Qualités d'avant-match des deux clubs, lues une fois puis figées pour le match.
func _figer_qualites(m: Dictionary) -> void:
	if m.pret: return
	var id := _club_adverse()
	var fiche: Dictionary = FicheClubStats.cached(app, id) if id >= 0 else {}
	if fiche.is_empty() and id >= 0 and Time.get_ticks_msec() - int(m.depuis) < STATS_ATTENTE_MS: return
	for liste: Variant in [app.model.get("squad", []), fiche.get("squad", [])]:
		for j: Variant in (liste if liste is Array else []):
			if not j is Dictionary: continue
			var pid := Stats.id_texte(j.get("id"))
			m.valeurs[pid] = Stats.valeurs_de(j)
			m.noms[pid] = str(j.get("name", ""))
	m.pret = true

## Premier fait du journal que l'image n'a pas montré. 2D : le fait que le terrain rejoue (ou le dernier joué) ; 3D :
## les faits de l'action à l'écran ; attente : le temps fort joué. La mémoire ne le laisse jamais reculer.
func _limite_image(live: Dictionary) -> int:
	var n: int = (live.get("events", []) as Array).size()
	if regie == null or not live.get("direct") is Dictionary or regie.between == null: return n
	if regie.etat == regie.INTER:
		var terrain: Control = regie.between.terrain
		var borne: int = regie.between.limite_montree(live)
		if not terrain.en_retard(): borne = mini(borne, int(terrain.joue_i) + 1)
		return mini(borne, (regie.montre(live).get("events", []) as Array).size())
	if regie.etat == regie.JEU:
		if regie.index < 0 or regie.index >= (regie.tf.get("plans", []) as Array).size(): return 0
		return (regie.montre(live).get("events", []) as Array).size()
	if regie.etat == regie.ATTENTE: return int(regie.tf.get("fin", -1)) + 1
	return regie.between.limite_montree(live)

## Données de la fenêtre des statistiques : faits montrés, deux XV (noms, identifiants), couleurs.
func _donnees_stats() -> Dictionary:
	var live := _live()
	var teams: Array = live.get("teams", [])
	if teams.size() < 2: return {}
	var montre := _montre()
	var direct: Dictionary = montre.get("direct", {}) if montre.get("direct") is Dictionary else {}
	var nous := _camp_stats(live)
	var m := _memoire_stats(live)
	_figer_qualites(m)
	var events: Array = live.get("events", []) if live.get("events") is Array else []
	m.limite = clampi(maxi(int(m.limite), _limite_image(live)), 0, events.size())
	var xv: Array = [[], []]
	var lineup: Array = montre.get("lineup", []) if montre.get("lineup") is Array else []
	for j: Variant in lineup.slice(0, 15):
		xv[0].append({"nom": str(j.get("name", "")), "id": j.get("id")} if j is Dictionary else {})
	var eux: Array = direct.get("adversaire", []) if direct.get("adversaire") is Array else []
	for j: Variant in eux.slice(0, 15):
		xv[1].append({"nom": str(j.get("nom", "")), "id": j.get("joueur")} if j is Dictionary else {})
	# Noms gardés pour le match : un exclu ou un sorti ne perd pas le sien.
	for liste: Variant in [lineup, montre.get("reserves", [])]:
		for j: Variant in (liste if liste is Array else []):
			if j is Dictionary: m.noms[Stats.id_texte(j.get("id"))] = str(j.get("name", ""))
	for j: Variant in eux:
		if j is Dictionary and not str(j.get("nom", "")).is_empty(): m.noms[Stats.id_texte(j.get("joueur"))] = str(j.nom)
	var jeu: Control = app
	var clic := func(id: String, source: String, ancre: Control) -> void: _clic_nom_stats(jeu, id, source, ancre)
	var clubs: Array = []
	var teintes: Array = []
	for k in 2:
		var club: Dictionary = _club_complet(teams[nous if k == 0 else 1 - nous])
		clubs.append(str(S.G.identity(club).get("abbr", club.get("abbr", S.G.club_name(club)))))
		var brute: Color = Charte.club_trait(_couleur_club(club, k))
		# Couleurs franches : la teinte du club, plus saturée et plus claire.
		teintes.append(Color.from_hsv(brute.h, maxf(brute.s, .72), maxf(brute.v, .82)) if brute.s > .15 else brute)
	# Couleurs trop proches : l'adversaire passe en bleu franc.
	if Vector3(teintes[0].r - teintes[1].r, teintes[0].g - teintes[1].g, teintes[0].b - teintes[1].b).length() < 0.35: teintes[1] = Color("55a6ee")
	# La minute est celle du bandeau, arrêts de jeu compris (« 40+1 »).
	var minute := minute_de(clock.text).trim_suffix("'")
	if minute.is_empty(): minute = str(int(montre.get("minute", 0)))
	# Un choix attend, moteur arrêté, et la fenêtre le cache.
	var decision: bool = regie != null and regie.etat == regie.INTER and (not regie.arret.is_empty() or (not regie._arret_attendu.is_empty() and bool(live.get("paused", false))))
	return Stats.donnees(events.slice(0, m.limite), nous, xv, teintes, clubs, minute + "’", clic,
		{"valeurs": m.valeurs, "attribues": m.attribues, "deduire": m.pret, "noms": m.noms, "decision": decision, "fermer": fermer_fenetre})

## Clic sur un nom de la fenêtre : sa mini-fiche, pour les deux équipes ; recliqué, elle se ferme.
func _clic_nom_stats(jeu: Control, id: String, source: String, ancre: Control) -> void:
	var MiniFiche: Script = _mini_fiche()
	var ouverte: Control = MiniFiche.actuelle(jeu)
	var fermee: Variant = jeu.get_meta("carte_fermee_clic") if jeu.has_meta("carte_fermee_clic") else null
	if fermee is Dictionary and fermee.get("ancre", null) == ancre and Time.get_ticks_msec() - int(fermee.get("t", 0)) < 250:
		jeu.remove_meta("carte_fermee_clic")
		return
	if ouverte != null and str(ouverte.get_meta("player_id", "")) == id:
		MiniFiche.cacher(jeu)
		return
	_montrer_fiche_stats(id, source, ancre)

func _montrer_fiche_stats(id: String, source: String, ancre: Control) -> void:
	var MiniFiche: Script = _mini_fiche()
	var fiche: Control = MiniFiche.montrer(app, id, source, ancre)
	if fiche == null:
		# Fiche du club pas (encore) lue : ce que le match en dit ; elle sera complétée à l'arrivée.
		fiche = MiniFiche.poser(app, _joueur_du_match(id), source, id, ancre)
		if fiche != null: fiche.set_meta("repli", true)
	if fiche == null: return
	fiche.z_index = 200
	fiche.set_meta("stats_source", source)
	# Échap la ferme avant la fenêtre (ui/petite_fenetre.gd).
	var jeu: Control = app
	PetiteFenetre.enregistrer(fiche, func(): MiniFiche.cacher(jeu))

func _joueur_du_match(id: String) -> Dictionary:
	var live := _live()
	var nous := _camp_stats(live)
	var teams: Array = live.get("teams", [])
	var direct: Dictionary = live.get("direct", {}) if live.get("direct") is Dictionary else {}
	var joueur := {"id": id, "name": str(app.get_meta(STATS_MEMOIRE, {}).get("noms", {}).get(id, "—"))}
	if teams.size() >= 2 and teams[1 - nous] is Dictionary: joueur["club"] = S.G.club_name(_club_complet(teams[1 - nous]))
	for j: Variant in (direct.get("adversaire", []) if direct.get("adversaire") is Array else []):
		if j is Dictionary and Stats.id_texte(j.get("joueur")) == id:
			joueur["name"] = str(j.get("nom", joueur.name))
			joueur["pos"] = str(j.get("poste", ""))
	return joueur

## La fiche du club est arrivée : la mini-fiche ouverte « sur le match » devient la vraie.
func _completer_fiche_stats() -> void:
	var ouverte: Control = _mini_fiche().actuelle(app)
	if ouverte == null or not ouverte.has_meta("repli"): return
	var id := str(ouverte.get_meta("player_id", ""))
	var source := str(ouverte.get_meta("stats_source", "adverse"))
	var ancre: Variant = ouverte.get_meta("ancre", null)
	if not is_instance_valid(ancre) or load("res://ui/immersive08/fiche_commune.gd").trouver(app, id, source).is_empty(): return
	_montrer_fiche_stats(id, source, ancre)

## La fenêtre redessinée a de nouveaux noms : la mini-fiche ouverte se rattache au sien.
func _rattacher_fiche_stats(fond: Control) -> void:
	var ouverte: Control = _mini_fiche().actuelle(app)
	if ouverte == null or not ouverte.has_meta("stats_source"): return
	for b: Node in fond.find_children("*", "Button", true, false):
		if b.has_meta("player_id") and str(b.get_meta("player_id")) == str(ouverte.get_meta("player_id", "")):
			ouverte.set_meta("ancre", b)
			return

func _fermer_fiche_stats(jeu: Control) -> void:
	if not is_instance_valid(jeu): return
	var ouverte: Control = _mini_fiche().actuelle(jeu)
	if ouverte != null and ouverte.has_meta("stats_source"): _mini_fiche().cacher(jeu)

# --- Idée FM27 n° 33 : consignes en petite fenêtre, le match continue derrière ------------------------------------

## Ouvre la petite fenêtre des consignes (sans pause) ; `envoyer(axe, valeur)` demande un cran, qui part au
## prochain arrêt de jeu. Une veille la redessine quand le moteur change ce qu'elle montre (arrêt de jeu, bilan…).
func ouvrir_fenetre_consignes(envoyer: Callable = Callable()) -> void:
	if envoyer.is_valid(): _consignes_envoyer = envoyer
	var p: Dictionary = Pilotage.pilotage(_montre())
	var fond := _ouvrir_fenetre(ConsignesFenetre.NOM, "", ConsignesFenetre.LARGEUR, ConsignesFenetre.HAUTEUR, false)
	# Même cadre que la fenêtre d'un joueur (ardoise claire, idée 32).
	JoueurFenetre.habiller(fond, ConsignesFenetre.NOM)
	var choisir := func(axe: String):
		consignes_axe = axe
		ouvrir_fenetre_consignes()
	var demander := func(axe: String, valeur: String):
		consignes_axe = axe
		if _consignes_envoyer.is_valid(): _consignes_envoyer.call(axe, valeur)
		else: app._command(Pilotage.COMMANDE, Pilotage.charge(axe, valeur))
		_suivre_consignes()
	var minute := int(_montre().get("minute", 0))
	# Mémoire des consignes (consignes-capitaine.cjs) : tout remettre au neutre, ici et pour les matchs suivants.
	var vie: Variant = app.model.get("clubLife")
	var au_neutre := func():
		app._command("consignes_match", {"neutre": true})
		_suivre_consignes()
	ConsignesFenetre.construire(fond, p, consignes_axe, choisir, demander, minute, au_neutre if vie is Dictionary and vie.get("consignesCapitaine") is Dictionary else Callable())
	var veille := Timer.new()
	veille.name = "MatchFenetreConsignesVeille"
	veille.wait_time = 0.4
	veille.autostart = true
	veille.ignore_time_scale = true
	fond.add_child(veille)
	var empreinte := ConsignesFenetre.signature(p, minute)
	veille.timeout.connect(func():
		if bool(app.waiting): return
		if ConsignesFenetre.signature(Pilotage.pilotage(_montre()), int(_montre().get("minute", 0))) != empreinte: ouvrir_fenetre_consignes())

## Redessine la fenêtre des consignes dès que la réponse du moteur est là.
func _suivre_consignes() -> void:
	var attendre := func(rappel: Callable) -> void:
		if not is_instance_valid(self) or not fenetre_ouverte() or fenetre_hote.find_child(ConsignesFenetre.NOM, true, false) == null: return
		if bool(app.waiting):
			get_tree().process_frame.connect(rappel.bind(rappel), CONNECT_ONE_SHOT)
			return
		ouvrir_fenetre_consignes()
	get_tree().process_frame.connect(attendre.bind(attendre), CONNECT_ONE_SHOT)

# --- Petites fenêtres de l'écran 2D : fait, chiffre, match du multiplex -----------------------------------------
