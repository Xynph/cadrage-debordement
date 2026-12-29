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
	var fond := _ouvrir_fenetre(FENETRE_CLUB, S.G.club_name(club).to_upper(), 960, 490 if cote >= 0 else 300)
	fond.set_meta("club_id", id)
	var ecusson := ecusson_club(club, C.px(150))
	ecusson.name = "MatchFenetreClubEcusson"
	ecusson.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.add_child(ecusson)
	D.place(ecusson, Rect2(36, 84, 150, 150))
	var rang := int(ligne.get("rank", club.get("rank", 0)))
	var nous: bool = app.model.get("club") is Dictionary and str(app.model.club.get("id", "")) == str(id)
	Pieces.tuile(fond, Rect2(216, 84, 176, 108), ("1er" if rang == 1 else "%de" % rang) if rang > 0 else "—", "classement", Charte.IVOIRE, "MatchFenetreClubRang", 46, "", "trophy")
	Pieces.tuile(fond, Rect2(406, 84, 176, 108), str(int(ligne.get("points", club.get("points", 0)))), "points", Charte.IVOIRE, "MatchFenetreClubPoints", 46)
	# Forme : les cinq derniers résultats de championnat, le plus récent à droite.
	var forme: Array = ligne.get("form", []) if ligne.get("form") is Array else []
	forme = forme.slice(maxi(0, forme.size() - 5))
	var bloc := D.rect(fond, Rect2(596, 84, 328, 108), Charte.PANNEAU_2, Charte.RAYON_CARTE)
	bloc.name = "MatchFenetreClubForme"
	bloc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	D.text(bloc, 14, 98, "FORME", 14, Charte.IVOIRE_2, 600, 200)
	for i in forme.size():
		var code := str(forme[i])
		var teinte: Color = FORME_TEINTES.get(code, Charte.IVOIRE_2)
		var case := D.rect(bloc, Rect2(14 + i * 62, 14, 52, 52), Color(teinte, .2), Charte.RAYON_PETIT, teinte)
		case.name = "MatchFenetreClubForme%d" % i
		case.mouse_filter = Control.MOUSE_FILTER_IGNORE
		D.text(case, 26, 38, code, 26, teinte, 800, 52, HORIZONTAL_ALIGNMENT_CENTER)
	if forme.is_empty(): D.text(bloc, 14, 52, "—", 30, Charte.IVOIRE_3, 700, 100)
	# Où il joue ce match, et notre club.
	var x := 216.0
	if cote >= 0:
		var lieu := "Domicile" if cote == 0 else "Extérieur"
		x += Pieces.pastille(fond, x, 208, lieu, "home" if cote == 0 else "bus", "MatchFenetreClubLieu") + 10.0
	if nous: Pieces.pastille(fond, x, 208, "Nous", "star", "MatchFenetreClubNous", "", Charte.GAIN)
	if cote < 0: return
	# Le match en cours, jamais en avance sur l'image (le moteur a une minute d'avance en temps forts) : le score du
	# bandeau, la minute de l'horloge, les essais et chiffres du direct borné (tiroir Statistiques).
	var live := _live()
	var marque := score_affiche()
	var pour := marque[cote]
	var contre := marque[1 - cote]
	var minute := clock.text.strip_edges()
	D.text(fond, 36, 300, "MATCH · %s" % (minute if not minute.is_empty() else "%d’" % maxi(1, int(live.get("minute", 0)))), 16, Charte.IVOIRE_2, 700, 400)
	var tuiles: Array = [["%d – %d" % [pour, contre], "score", Charte.GAIN if pour > contre else Charte.PERTE if pour < contre else Charte.IVOIRE, "Score"]]
	tuiles.append([str(_essais_montres(cote)), "essais", Charte.IVOIRE, "Essais"])
	for libelle: Array in [["Possession", "possession"], ["Territoire", "territoire"], ["Pénalités concédées", "pénalités"]]:
		tuiles.append([_chiffre_match(str(libelle[0]), cote), str(libelle[1]), Charte.IVOIRE, str(libelle[0]).get_slice(" ", 0)])
	var largeur := (960.0 - 72.0 - 4 * 12.0) / 5.0
	for i in tuiles.size():
		var t: Array = tuiles[i]
		Pieces.tuile(fond, Rect2(36 + i * (largeur + 12.0), 318, largeur, 128), str(t[0]), str(t[1]), t[2], "MatchFenetreClub" + str(t[3]), 50 if i > 0 else 46)
	fond.set_meta("cote", cote)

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
	var fond := _ouvrir_fenetre(FENETRE_JOUEUR, str(joueur.get("name", "")).to_upper(), 900, 420)
	fond.set_meta("player_id", id)
	# Portrait (carte rayon 12, image recadrée).
	var cadre := D.rect(fond, Rect2(36, 84, 190, 236), Charte.PANNEAU_2, Charte.RAYON_CARTE)
	cadre.name = "MatchFenetreJoueurPortrait"
	cadre.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var image: TextureRect = S.G.portrait_lazy(int(joueur.get("portraitIndex", 0)), C.px(236), joueur)
	image.tooltip_text = ""
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.custom_minimum_size = Vector2.ZERO
	cadre.add_child(image)
	D.place(image, Rect2(-23, 0, 236, 264))
	# Poste, numéro, état : pastilles.
	var x := 254.0
	var poste := str(joueur.get("pos", ""))
	if not poste.is_empty(): x += Pieces.pastille(fond, x, 84, poste, "people", "MatchFenetreJoueurPoste") + 10.0
	if numero > 0: x += Pieces.pastille(fond, x, 84, "N° %d" % numero, "", "MatchFenetreJoueurNumero") + 10.0
	if bool(d.get("blesse", false)): Pieces.pastille(fond, x, 84, "Blessé", "warning", "MatchFenetreJoueurEtat", "", Charte.PERTE)
	elif bool(d.get("carton", false)): Pieces.pastille(fond, x, 84, "Carton jaune", "warning", "MatchFenetreJoueurEtat", "", Charte.INTENSIF)
	elif numero > 0: Pieces.pastille(fond, x, 84, "Sur le terrain" if titulaire else "Banc", "check" if titulaire else "", "MatchFenetreJoueurEtat", "", Charte.GAIN if titulaire else Charte.IVOIRE_2)
	# Note du match (barème de l'entracte), énergie, niveau.
	var largeur := (900.0 - 254.0 - 36.0 - 2 * 12.0) / 3.0
	var note_connue := notes.has(id)
	var note := float(d.get("note", 6.5))
	var teinte_note: Color = load("res://ui/contextual/match_between.gd")._teinte_note(note) if note_connue else Charte.IVOIRE_3
	Pieces.tuile(fond, Rect2(254, 136, largeur, 116), ("%.1f" % note).replace(".", ",") if note_connue else "—", "note du match", teinte_note, "MatchFenetreJoueurNote", 50, "", "rating")
	var energie := clampf(float(d.get("energie", 100.0)), 0.0, 100.0)
	var teinte_energie := Charte.CONDITION if energie >= 75.0 else Charte.INTENSIF if energie >= 55.0 else Charte.PERTE
	var tuile_energie := Pieces.tuile(fond, Rect2(254 + largeur + 12.0, 136, largeur, 116), "%d %%" % roundi(energie), "énergie", teinte_energie, "MatchFenetreJoueurEnergie", 50, "", "heart")
	D.bar(tuile_energie, Rect2(12, 12, largeur - 52, 8), energie, teinte_energie)
	# Niveau : lettre du staff (notation façon FM), jamais le chiffre du moteur.
	var fiche_niv: Dictionary = joueur
	for p: Variant in app.model.get("squad", []):
		if p is Dictionary and str(p.get("id", "")) == str(joueur.get("id", "")): fiche_niv = p
	var Notation: Script = load("res://ui/notation_staff.gd")
	var l_niv: Dictionary = Notation.lettre_champ(fiche_niv, "rating", true, app.model)
	var niveau_connu := int(l_niv.bas) >= 0
	Pieces.tuile(fond, Rect2(254 + 2 * (largeur + 12.0), 136, largeur, 116), Notation.texte_note(l_niv) if niveau_connu else "—", "niveau", Notation.couleur(int(l_niv.haut)).lightened(.15) if niveau_connu else Charte.IVOIRE, "MatchFenetreJoueurNiveau", 50)
	# Ses chiffres du match.
	for i in 3:
		var cle: String = ["essais", "plaquages", "metres"][i]
		var valeur := str(int(d.get(cle, 0))) if note_connue or not feuille.is_empty() else "—"
		Pieces.tuile(fond, Rect2(254 + i * (largeur + 12.0), 264, largeur, 100), valeur, ["essais", "plaquages", "mètres"][i], Charte.IVOIRE, "MatchFenetreJoueur" + cle.capitalize(), 42)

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
