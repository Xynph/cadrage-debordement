extends Control
## Récap de la saison passée (scène plein écran obligatoire, maquette retenue par Léo le 30/11/2026) : sept écrans (huit avec le récit du moteur)
## (soirée, récit, résultats, XV de la saison, joueurs, relève et santé, finances, conseil) en « photo et bulletin côte à
## côte ». Bandeau des étapes en haut, pied avec Précédent / pastilles / touches / Suivant (seul aplat doré). Touches
## ← → Espace. Tout se clique : petites fenêtres visuelles par-dessus la scène (Échap les ferme, director.gd) ; on ne
## sort que par « Nouvelle saison → », à maintenir (anneau or), qui lance la saison suivante puis l'écran de passage
## (passage_saison_view.gd) ; plus de boîte « Confirmer » (choix 54 de Léo, 07/12/2026).
## Données : `model.seasonRecap` (contrat temp/recap-saison-contrat.md) ; un bloc sans donnée n'est pas dessiné.

const Charte = preload("res://ui/charte.gd")
const Outils = preload("res://ui/contextual/recap_saison_outils.gd")
## Un fichier par écran (socle commun : recap_saison_ecran.gd).
const ECRANS := {"rec":"res://ui/contextual/recap_saison_ecran_recit.gd", "res":"res://ui/contextual/recap_saison_ecran_resultats.gd",
	"xv":"res://ui/contextual/recap_saison_ecran_xv.gd", "jou":"res://ui/contextual/recap_saison_ecran_joueurs.gd",
	"rel":"res://ui/contextual/recap_saison_ecran_releve.gd", "fin":"res://ui/contextual/recap_saison_ecran_finances.gd",
	"con":"res://ui/contextual/recap_saison_ecran_conseil.gd"}
const FONCTIONS := {"rec":"recit", "res":"resultats", "xv":"xv", "jou":"joueurs", "rel":"releve", "fin":"finances", "con":"conseil"}
const Fenetres = preload("res://ui/contextual/recap_saison_fenetres.gd")
const Soiree = preload("res://ui/contextual/recap_saison_soiree.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")

## Matières du bulletin : clé de note, numéro, libellé d'étape, photo de repli, rôle et mots du staff cherché.
const MATIERES := {
	"res": [1, "Résultats", "staff-president", "Conseil", ["présiden", "presiden"]],
	"jou": [2, "Joueurs", "staff-recruteur", "Recruteur", ["recrut", "scout"]],
	"rel": [3, "Relève", "staff-medecin", "Médecin", ["médec", "medec", "medical", "médical"]],
	"fin": [4, "Finances", "sponsor-dirigeant", "Partenaires", ["secrétaire", "secretaire", "financ"]],
	"sup": [5, "Supporters", "supporter-ancien", "Supporters", []],
	"con": [6, "Conseil", "staff-president", "Conseil", ["présiden", "presiden"]],
}

var director: Node
var app: Control
var model: Dictionary = {}
var recap: Dictionary = {}
var page := 0
## Écran Joueurs : joueur mis en scène à gauche ("" = joueur de la saison).
var joueur_vu := ""
## Écran du conseil : page de la liste des contrats qui expirent.
var page_contrats := 0
var etapes: Array = []
var ui: Control
var toile: Control
var o: Outils
var _empreinte := ""
var _fenetre: Control
var _fiche: Control
var _jingle_joue := false

func _ready() -> void:
	name = "ContextualRecapSaison"
	app = director.app
	get_viewport().size_changed.connect(_taille_changee)

## Jingle d'ouverture du récap, une fois : titre (champion), saison ratée (relégué ou non qualifié), sinon fin de saison.
## Bus Musique : rien ne joue musique coupée ou fichier absent.
func _jingle_de_saison() -> void:
	if _jingle_joue or recap.is_empty() or app == null or not is_instance_valid(app.get("soundscape")) or not app.soundscape.has_method("play_jingle"): return
	_jingle_joue = true
	var verdict: Variant = recap.get("verdict")
	var code := str(verdict.get("code", "")) if verdict is Dictionary else ""
	app.soundscape.play_jingle("titre" if code == "champion" else ("saison-ratee" if code in ["relegated", "eliminated"] else "fin-saison"))

func _taille_changee() -> void:
	_empreinte = ""
	_rafraichir()

func update_frame(value: Dictionary, _data: Dictionary = {}) -> void:
	model = value
	var r: Variant = value.get("seasonRecap")
	recap = Outils.entiers(r) if r is Dictionary else {}
	_jingle_de_saison()
	_rafraichir()

func _rafraichir() -> void:
	etapes = _etapes()
	page = clampi(page, 0, etapes.size() - 1)
	var empreinte := JSON.stringify([recap, page, joueur_vu, page_contrats, get_viewport_rect().size])
	if empreinte == _empreinte: return
	_empreinte = empreinte
	_dessiner()

func _etapes() -> Array:
	var notes: Dictionary = recap.get("grades", {}) if recap.get("grades") is Dictionary else {}
	var liste := [{"cle":"soiree", "libelle":"Soirée", "note":str(notes.get("gen", ""))}]
	# Récit de la saison (moteur : recap.recit) : absent d'une ancienne sauvegarde ou d'une saison sans match, le récap garde alors ses sept étapes.
	if (load(ECRANS["rec"]) as Script).call("present", recap): liste.append({"cle":"rec", "libelle":"Récit", "note":""})
	liste.append({"cle":"res", "libelle":"Résultats", "note":str(notes.get("res", ""))})
	if not club_xv_joueurs().is_empty() or not xv_joueurs().is_empty(): liste.append({"cle":"xv", "libelle":"XV de la saison", "note":"XV"})
	for cle in ["jou", "rel", "fin", "con"]: liste.append({"cle":cle, "libelle":MATIERES[cle][1], "note":str(notes.get(cle, ""))})
	return liste

## Notre XV de la saison (écran 3), un joueur par numéro pourvu.
func club_xv_joueurs() -> Array:
	var xv: Variant = recap.get("clubXv")
	return xv.players if xv is Dictionary and xv.get("players") is Array else []

## Joueurs du XV du championnat, chacun avec ses matchs dits par périmètre : `matchsChamp` (championnat, celui du XV)
## et, pour nos joueurs présents dans la liste de l'effectif, `matchs` (toutes compétitions) et leurs chiffres de la saison.
func xv_joueurs() -> Array:
	var xv: Variant = recap.get("xv")
	if not (xv is Dictionary and xv.get("players") is Array): return []
	var effectif := {}
	var bloc: Variant = recap.get("players")
	if bloc is Dictionary and bloc.get("list") is Array:
		for j: Variant in bloc.list:
			if j is Dictionary: effectif[str(j.get("id", ""))] = j
	var sortie: Array = []
	for j: Variant in xv.players:
		if not j is Dictionary:
			continue
		var c: Dictionary = j.duplicate()
		if c.has("matchs"):
			c["matchsChamp"] = c.matchs
			c.erase("matchs")
		var connu: Variant = effectif.get(str(c.get("id", "")))
		if bool(c.get("mine", false)) and connu is Dictionary:
			for cle: String in ["matchs", "moyenne", "essais", "points"]:
				if Outils.a(connu, cle): c[cle] = connu[cle]
		sortie.append(c)
	return sortie

func cle_page() -> String:
	return str(etapes[page].cle) if page < etapes.size() else ""

# --- Dessin ---

func _dessiner() -> void:
	if not is_node_ready(): return
	fermer_fenetre()
	if is_instance_valid(ui):
		remove_child(ui)
		ui.queue_free()
	var vp := get_viewport_rect().size
	var k := minf(vp.x / 2560.0, vp.y / 1440.0)
	o = Outils.new(k)
	ui = Control.new()
	ui.name = "RecapSaisonUi"
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(ui)
	var nuit := ColorRect.new()
	nuit.color = Outils.NUIT_PHOTO
	nuit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(nuit)
	toile = Control.new()
	toile.name = "RecapToile"
	toile.size = Vector2(2560.0, 1440.0) * k
	toile.position = ((vp - toile.size) * 0.5).floor()
	toile.clip_contents = true
	ui.add_child(toile)
	var corps := o.boite(toile, 0, 0, 2560, 1440, "RecapPage_" + cle_page())
	if cle_page() == "soiree":
		var soiree: Control = Soiree.new()
		soiree.name = "RecapSoiree"
		corps.add_child(soiree)
		soiree.monter(self, corps)
	elif ECRANS.has(cle_page()): (load(ECRANS[cle_page()]) as Script).call(FONCTIONS[cle_page()], self, corps)
	_bandeau()
	_pied()
	# Soirée : aucune bulle de survol (règle de Léo), bandeau compris.
	if cle_page() == "soiree":
		for c: Node in toile.find_children("*", "Control", true, false): (c as Control).tooltip_text = ""
	if is_instance_valid(director) and director.has_method("_refresh_controls"): director._refresh_controls()

func _bandeau() -> void:
	o.aplat(toile, 0, 0, 2560, 100, Outils.BANDEAU)
	var club: Dictionary = recap.get("club", {}) if recap.get("club") is Dictionary else {}
	var ecu := o.zone(toile, 40, 18, 64, 64, func() -> void: Fenetres.club(self, club), "RecapEcussonClub")
	o.ecusson(ecu, 4, 4, 56, club)
	var titre := o.texte(toile, "RÉCAP DE SAISON ", Outils.ANTON, 44, Charte.CREME, 124, 18)
	o.texte(toile, str(recap.get("label", "")), Outils.ANTON, 44, Charte.GRIS_VERT, 124 + titre.size.x / o.k, 18)
	# Compteur k / n, puis les étapes de droite à gauche.
	var total := etapes.size()
	var w_total := o.largeur("/ %d" % total, Outils.BARLOW, 24)
	o.texte(toile, "/ %d" % total, Outils.BARLOW, 24, Charte.GRIS_VERT, 2520 - w_total, 42)
	var w_n := o.largeur(str(page + 1), Outils.ANTON, 34)
	o.texte(toile, str(page + 1), Outils.ANTON, 34, Charte.CREME, 2512 - w_total - w_n, 26)
	var x := 2382.0
	for i in range(total - 1, -1, -1):
		var e: Dictionary = etapes[i]
		var w := 6.0 + 50.0 + 12.0 + o.largeur(str(e.libelle), Outils.BARLOW_GRAS, 23) + 18.0
		x -= w
		var actif := i == page
		var b := o.zone(toile, x, 19, w, 62, aller.bind(i), "RecapEtape_" + str(e.cle), 999)
		o.aplat(b, 0, 0, w, 62, Charte.CREME if actif else Outils.ETAPE, 999)
		if str(e.cle) == "xv":
			o.rond(b, 31, 31, 50, Charte.CONFIANCE)
			o.texte(b, "XV", Outils.ANTON, 22, Charte.ENCRE, 6, 31 - o.hauteur(Outils.ANTON, 22) * 0.5, 50, HORIZONTAL_ALIGNMENT_CENTER)
		elif str(e.cle) == "rec":
			o.rond(b, 31, 31, 50, Charte.ENCRE_2 if actif else Charte.PANNEAU_3)
			o.icone(b, "calendrier", 17, 17, 28, Charte.CREME, 2.0)
		elif not str(e.note).is_empty(): o.lettre(b, 31, 31, 50, str(e.note))
		o.texte(b, str(e.libelle), Outils.BARLOW_GRAS, 23, Charte.ENCRE if actif else Charte.GRIS_VERT, 68, 31 - o.hauteur(Outils.BARLOW_GRAS, 23) * 0.5)
		x -= 10.0

func _pied() -> void:
	o.aplat(toile, 0, 1336, 2560, 104, Outils.BANDEAU)
	# Première page : rien avant elle, « Continuer » est son seul bouton.
	var premier := page == 0
	if not premier:
		var prec := o.zone(toile, 40, 1356, 228, 64, precedent, "RecapPrecedent", 999)
		prec.disabled = premier
		prec.set_meta("contextual_enabled", not premier)
		o.aplat(prec, 0, 0, 228, 64, Color.TRANSPARENT, 999, false, Outils.CONTOUR, 2)
		o.icone(prec, "gauche", 36, 18, 28, Charte.CREME, 2.2)
		o.texte(prec, "Précédent", Outils.BARLOW, 30, Charte.CREME, 76, 32 - o.hauteur(Outils.BARLOW, 30) * 0.5)
	var n := etapes.size()
	var x := 1280.0 - (n * 46.0 + (n - 1) * 14.0) * 0.5
	for i in n:
		var p := o.zone(toile, x, 1365, 46, 46, aller.bind(i), "RecapPoint_%d" % (i + 1), 999)
		var fond := Charte.CREME if i == page else (Outils.POINT_FAIT if i < page else Color.TRANSPARENT)
		o.aplat(p, 0, 0, 46, 46, fond, 999, false, Color.TRANSPARENT if i <= page else Outils.POINT_BORD, 2)
		o.texte(p, str(i + 1), Outils.BARLOW, 22, Charte.ENCRE if i == page else (Charte.CREME if i < page else Charte.GRIS_VERT), 0, 23 - o.hauteur(Outils.BARLOW, 22) * 0.5, 46, HORIZONTAL_ALIGNMENT_CENTER)
		x += 60.0
	var dernier := page >= n - 1
	if dernier:
		_pied_maintien()
		return
	var touches := [["←", 44.0], ["→", 44.0], ["Espace", 0.0]]
	var tx := 1896.0
	for t: Array in touches:
		var w: float = t[1] if float(t[1]) > 0.0 else o.largeur(str(t[0]), Outils.BARLOW_GRAS, 20) + 24.0
		o.aplat(toile, tx, 1372, w, 34, Charte.PANNEAU_3, 6)
		o.texte(toile, str(t[0]), Outils.BARLOW_GRAS, 20, Charte.GRIS_VERT, tx, 1389 - o.hauteur(Outils.BARLOW_GRAS, 20) * 0.5, w, HORIZONTAL_ALIGNMENT_CENTER)
		tx += w + 8.0
	var suivant_b := Button.new()
	suivant_b.name = "RecapSuivant"
	suivant_b.focus_mode = Control.FOCUS_NONE
	suivant_b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	suivant_b.set_meta("contextual_enabled", true)
	for etat in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var st := StyleBoxFlat.new()
		st.bg_color = Charte.OR_VIF if etat in ["hover", "pressed", "hover_pressed"] else Charte.DORE
		st.set_corner_radius_all(9999)
		st.anti_aliasing = true
		suivant_b.add_theme_stylebox_override(etat, st)
	suivant_b.position = Vector2(o.pf(2100), o.pf(1354))
	suivant_b.size = Vector2(o.pf(420), o.pf(68))
	suivant_b.pressed.connect(suivant)
	toile.add_child(suivant_b)
	var libelle := "Continuer" if premier else "Suivant"
	var wl := o.largeur(libelle, Outils.BARLOW, 34)
	var x0 := (420.0 - wl - 16.0 - 30.0) * 0.5
	o.texte(suivant_b, libelle, Outils.BARLOW, 34, Color("2a1f08"), x0, 34 - o.hauteur(Outils.BARLOW, 34) * 0.5)
	o.icone(suivant_b, "droite", x0 + wl + 16.0, 19, 30, Color("2a1f08"), 2.4)

## Dernier écran (choix 54 de Léo) : « Nouvelle saison » se MAINTIENT (souris ou Espace) ; l'anneau or et le bouton se
## remplissent, relâcher avant la fin annule. Un clic distrait ne passe jamais la saison ; aucune boîte de confirmation.
const MAINTIEN_S := 1.0
const OR_SOMBRE := Color("9c7a3a")
var _maintien := 0.0
var _appui := false
var _anneau: Control
var _remplissage: Control
var _bouton_maintien: Button

class Anneau extends Control:
	var frac := 0.0
	var epaisseur := 6.0
	func _draw() -> void:
		var r := minf(size.x, size.y) * 0.5 - epaisseur * 0.5
		var c := size * 0.5
		draw_arc(c, r, 0.0, TAU, 64, Charte.PANNEAU_3, epaisseur, true)
		if frac > 0.0: draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * clampf(frac, 0.0, 1.0), 64, Charte.DORE, epaisseur, true)

func _pied_maintien() -> void:
	_appui = false
	_maintien = 0.0
	var a := Anneau.new()
	a.name = "RecapAnneauMaintien"
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	a.epaisseur = o.pf(7)
	a.position = Vector2(o.pf(1990), o.pf(1344))
	a.size = Vector2(o.pf(88), o.pf(88))
	toile.add_child(a)
	_anneau = a
	o.icone(a, "souris", 26, 22, 36, Charte.CREME, 1.8)
	var b := Button.new()
	b.name = "RecapSuivant"
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.set_meta("contextual_enabled", true)
	b.set_meta("maintien", true)
	for etat in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var st := StyleBoxFlat.new()
		st.bg_color = OR_SOMBRE.lightened(0.08) if etat in ["hover", "hover_pressed"] else OR_SOMBRE
		st.border_color = Charte.DORE
		st.set_border_width_all(maxi(1, o.px(2)))
		st.set_corner_radius_all(9999)
		st.anti_aliasing = true
		b.add_theme_stylebox_override(etat, st)
	b.position = Vector2(o.pf(2100), o.pf(1354))
	b.size = Vector2(o.pf(420), o.pf(68))
	b.clip_contents = true
	b.button_down.connect(_debut_maintien)
	b.button_up.connect(_fin_maintien)
	b.mouse_exited.connect(_fin_maintien)
	toile.add_child(b)
	_bouton_maintien = b
	var plein := Panel.new()
	plein.name = "RecapMaintienPlein"
	plein.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sp := StyleBoxFlat.new()
	sp.bg_color = Charte.DORE
	sp.set_corner_radius_all(9999)
	sp.anti_aliasing = true
	plein.add_theme_stylebox_override("panel", sp)
	plein.size = Vector2(0.0, b.size.y)
	b.add_child(plein)
	_remplissage = plein
	var libelle := "Nouvelle saison"
	var wl := o.largeur(libelle, Outils.BARLOW, 34)
	var x0 := (420.0 - wl - 16.0 - 30.0) * 0.5
	o.texte(b, libelle, Outils.BARLOW, 34, Color("1c1405"), x0, 34 - o.hauteur(Outils.BARLOW, 34) * 0.5)
	o.icone(b, "droite", x0 + wl + 16.0, 19, 30, Color("1c1405"), 2.4)
	_peindre_maintien()

func _debut_maintien() -> void:
	if not _maintien_possible(): return
	_appui = true

func _fin_maintien() -> void:
	_appui = false

func _maintien_possible() -> bool:
	if page < etapes.size() - 1 or not is_instance_valid(_bouton_maintien) or _bouton_maintien.disabled: return false
	if app != null and bool(app.get("waiting")): return false
	return is_instance_valid(director) and not director.passage_en_cours()

func _process(delta: float) -> void:
	if not is_instance_valid(_bouton_maintien): return
	var avant := _maintien
	if _appui and _maintien_possible(): _maintien = minf(1.0, _maintien + delta / MAINTIEN_S)
	else:
		_appui = false
		_maintien = maxf(0.0, _maintien - delta * 3.0 / MAINTIEN_S)
	if _maintien != avant: _peindre_maintien()
	if _appui and _maintien >= 1.0:
		_appui = false
		director.nouvelle_saison()

func _peindre_maintien() -> void:
	if is_instance_valid(_anneau):
		_anneau.frac = _maintien
		_anneau.queue_redraw()
	if is_instance_valid(_remplissage) and is_instance_valid(_bouton_maintien):
		# Au repos, une pastille or au départ du bouton (seul aplat doré de l'écran) ; maintenue, elle le remplit.
		var h := _bouton_maintien.size.y
		_remplissage.size = Vector2(lerpf(h, _bouton_maintien.size.x, _maintien), h)

# --- Navigation ---

func aller(i: int) -> void:
	if i < 0 or i >= etapes.size() or i == page: return
	page = i
	joueur_vu = ""
	page_contrats = 0
	_empreinte = ""
	_rafraichir()

func precedent() -> void:
	aller(page - 1)

## Page suivante ; sur le dernier écran, rien : la nouvelle saison se maintient (_pied_maintien).
func suivant() -> void:
	if app != null and bool(app.get("waiting")): return
	if page < etapes.size() - 1: aller(page + 1)

func _fenetre_systeme() -> bool:
	if app == null: return false
	for enfant in app.get_children():
		if enfant is Window and (enfant as Window).visible: return true
	return false

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey: return
	var touche: int = event.keycode if event.keycode != 0 else event.physical_keycode
	# Espace, Entrée (et A à la manette, rejoué en Entrée) : page suivante ; sur le dernier écran, maintenir comme le bouton (relâcher annule).
	if touche in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER] and page >= etapes.size() - 1:
		if not event.pressed: _fin_maintien()
		elif not event.echo and not (event.alt_pressed or event.ctrl_pressed or event.meta_pressed) and PetiteFenetre.ouverte(get_tree()) == null and not _fenetre_systeme(): _debut_maintien()
		get_viewport().set_input_as_handled()
		return
	if not event.pressed or event.echo: return
	if event.alt_pressed or event.ctrl_pressed or event.meta_pressed: return
	if PetiteFenetre.ouverte(get_tree()) != null or _fenetre_systeme(): return
	var code: int = event.keycode if event.keycode != 0 else event.physical_keycode
	match code:
		KEY_LEFT: precedent()
		KEY_RIGHT: aller(page + 1)
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER: suivant()
		_: return
	get_viewport().set_input_as_handled()

## Écran Joueurs : un clic sur une ligne du mur met ce joueur en scène ("" = retour au joueur de la saison).
func voir_joueur(id: String) -> void:
	joueur_vu = id
	_empreinte = ""
	# Différé : l'écran est redessiné après le clic du bouton qui l'a demandé.
	_rafraichir.call_deferred()

func tourner_contrats(n: int) -> void:
	page_contrats = n
	_empreinte = ""
	_rafraichir.call_deferred()

## Écran du conseil : un clic choisit et transmet la décision au moteur (appliquée au passage de saison).
func choisir_contrat(id: String, choix: String) -> void:
	if app == null or bool(app.get("waiting")): return
	app._command.call_deferred("recap_contract", {"playerId":id, "choice":choix})

# --- Staff qui signe chaque matière ---

## Signature d'une matière : {nom, role, joueur (portrait du staff) ou photo (banque), citation}.
func signature(cle: String) -> Dictionary:
	var m: Array = MATIERES.get(cle, [0, "", "", "", []])
	var quotes: Dictionary = recap.get("quotes", {}) if recap.get("quotes") is Dictionary else {}
	var sortie := {"nom":"", "role":str(m[3]), "photo":str(m[2]), "citation":str(quotes.get(cle, ""))}
	if cle in ["res", "con"]:
		sortie.nom = "La présidence"
		var president: Dictionary = load("res://ui/visages.gd").dirigeant("pres")
		if not president.is_empty(): sortie["joueur"] = president
	elif cle == "sup": sortie.nom = "Club des supporters"
	elif cle == "fin": sortie.nom = "Les partenaires"
	var membre := _staff(m[4])
	if not membre.is_empty():
		sortie.nom = str(membre.get("name", sortie.nom))
		sortie.role = role_fr(membre, str(m[3]))
		sortie["joueur"] = membre
	elif str(sortie.nom).is_empty(): sortie.nom = str(m[3])
	return sortie

## Libellé de rôle en français, toujours tiré de cette table (rôles des données en français, anglais ou italien :
## « Medico », « Fisioterapista », « Head of S&C »…) ; un rôle inconnu prend le rôle générique de la matière, jamais le
## libellé brut des données. Ordre : du plus précis au plus général.
const ROLES := [
	[["nutrition"], "Nutritionniste"],
	[["ostéo", "osteo"], "Ostéopathe"],
	[["kiné", "kine", "physio", "fisioterap", "rehab", "rééduc", "reeduc", "massag", "masseur", "massaggi"], "Kinésithérapeute"],
	[["médec", "medec", "doctor", "medico", "médico", "dottor", "docteur"], "Médecin"],
	[["médical", "medical", "medica", "paramédical", "santé"], "Staff médical"],
	[["prépar", "prepar", "strength", "s&c", "conditioning", "athletic", "sport scien", "fitness", "physique", "atletic"], "Préparateur physique"],
	[["recrut", "recruit", "scout", "osservator"], "Recruteur"],
	[["analy", "vidéo", "video", "data"], "Analyste"],
	[["présiden", "presiden"], "Président"],
	[["secrétaire", "secretaire", "segretari"], "Secrétaire général"],
	[["financ", "trésor", "tresor"], "Directeur financier"],
	[["logisti", "intendan", "magazzin"], "Intendant"],
	[["director of rugby", "directeur du rugby", "directeur sportif", "direttore sportivo", "general manager", "manager sportif", "head of rugby"], "Directeur sportif"],
	[["performance"], "Responsable de la performance"],
	[["head coach", "entraîneur principal", "entraineur principal", "senior coach", "first team coach", "allenatore capo", "capo allenatore"], "Entraîneur principal"],
	[["forwards", "avants", "scrum", "mêlée", "melee", "mischia", "lineout", "touche"], "Entraîneur des avants"],
	[["defen", "défense", "difesa"], "Entraîneur de la défense"],
	[["attack", "attaque", "attacco"], "Entraîneur de l’attaque"],
	[["backs", "arrières", "trois-quarts", "3/4", "skills", "kicking", "jeu au pied", "trequarti"], "Entraîneur des arrières"],
	[["academy", "académie", "academie", "espoirs", "pathway", "development", "accademia"], "Responsable de la formation"],
	[["coach", "entraîneur", "entraineur", "allenatore", "intervenant"], "Entraîneur"],
	[["manager"], "Manager"],
	[["assistant", "assistente"], "Assistant"],
]
static func role_fr(membre: Dictionary, defaut: String) -> String:
	var bas := (str(membre.get("roleLabel", "")) + " " + str(membre.get("role", ""))).strip_edges().to_lower()
	if bas.is_empty(): return defaut
	for ligne: Array in ROLES:
		for mot: String in ligne[0]:
			if mot in bas: return str(ligne[1])
	return defaut

func _staff(mots: Array) -> Dictionary:
	if mots.is_empty(): return {}
	var staff: Variant = model.get("staff", {})
	var club_id := str(model.get("club", {}).get("id", "")) if model.get("club") is Dictionary else ""
	if not staff is Dictionary: return {}
	for equipe: Variant in staff.get("teams", []):
		if not equipe is Dictionary or str(equipe.get("id", "")) != club_id: continue
		for membre: Variant in equipe.get("members", []):
			if not membre is Dictionary: continue
			var role := (str(membre.get("role", "")) + " " + str(membre.get("roleLabel", ""))).to_lower()
			for mot: String in mots:
				if mot in role: return membre
	return {}

## En-tête de la page de bulletin (côté droit, repère local de `droite`) : note-lettre, matière, titre, mention, staff.
func bulletin(droite: Control, cle: String, titre: String) -> void:
	var notes: Dictionary = recap.get("grades", {}) if recap.get("grades") is Dictionary else {}
	var mentions: Dictionary = recap.get("mentions", {}) if recap.get("mentions") is Dictionary else {}
	var note := str(notes.get(cle, ""))
	var z := o.zone(droite, 36, 22, 212, 212, func() -> void: Fenetres.note(self, cle), "RecapNote_" + cle, 999)
	if not note.is_empty(): o.lettre(z, 106, 106, 190, note, true)
	o.texte(droite, "MATIÈRE %d / 6" % int(MATIERES[cle][0]), Outils.BARLOW_GRAS, 22, Charte.GRIS_VERT, 266, 52, 0, HORIZONTAL_ALIGNMENT_LEFT, 1)
	o.texte(droite, titre, Outils.ANTON, 58, Charte.CREME, 266, 74, 420)
	if mentions.has(cle): o.texte(droite, str(mentions[cle]).to_upper(), Outils.ANTON, 46, Outils.couleur_lettre(note), 266, 148, 420)
	carte_signature(droite, 708, 36 if o.k < 0.6 else 56, 400, 200 if o.k < 0.6 else 150, cle)
	o.filet(droite, 44, 245, 1064)

func carte_signature(parent: Control, x: float, y: float, w: float, h: float, cle: String) -> void:
	var s := signature(cle)
	var notes: Dictionary = recap.get("grades", {}) if recap.get("grades") is Dictionary else {}
	var z := o.zone(parent, x, y, w, h, func() -> void: Fenetres.note(self, cle), "RecapSignature_" + cle)
	o.aplat(z, 0, 0, w, h, Charte.PANNEAU_2, 12, true)
	var anneau := Outils.couleur_lettre(str(notes.get(cle, "")))
	# Petite fenêtre : la police a son plancher, la citation prend trois lignes ; visage réduit et carte plus haute.
	var serre := o.k < 0.6
	var visage := 64.0 if serre else 84.0
	var gauche := 98.0 if serre else 124.0
	if s.has("joueur"): o.portrait(z, 18 if serre else 22, (h - visage) * 0.5, visage, s.joueur, anneau, 3)
	else: o.photo_ronde(z, 18 if serre else 22, (h - visage) * 0.5, visage, str(s.photo), anneau, 3)
	var cite := str(s.citation)
	var y0 := (10.0 if serre else 16.0) if not cite.is_empty() else (h - 56.0) * 0.5
	o.texte(z, str(s.nom), Outils.BARLOW, 25, Charte.CREME, gauche, y0, w - gauche - 16)
	o.texte(z, str(s.role), Outils.DM, 20, Charte.GRIS_VERT, gauche, y0 + 31, w - gauche - 16)
	if not cite.is_empty(): o.paragraphe(z, "« " + cite + " »", Outils.DM, 21, Charte.CREME, gauche, y0 + 60, w - gauche - (10 if serre else 18), 3 if serre else 2, true)

# --- Petites fenêtres ---

## Ouvre une petite fenêtre (w × h unités de la maquette, centrée) ; `construire(boite)` y pose son contenu.
func ouvrir_fenetre(nom: String, w: float, h: float, construire: Callable) -> Control:
	fermer_fenetre()
	var calque := Control.new()
	calque.name = "RecapFenetre_" + nom
	calque.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(calque)
	var voile := ColorRect.new()
	voile.color = Color(0, 0, 0, 0.55)
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	voile.gui_input.connect(_clic_voile)
	calque.add_child(voile)
	var repere := Control.new()
	repere.mouse_filter = Control.MOUSE_FILTER_IGNORE
	repere.position = toile.position
	repere.size = toile.size
	calque.add_child(repere)
	var cadre := o.aplat(repere, (2560 - w) * 0.5, (1440 - h) * 0.5, w, h, Charte.PANNEAU, 18, true)
	cadre.name = "RecapFenetreCadre"
	cadre.mouse_filter = Control.MOUSE_FILTER_STOP
	var fermer := o.zone(cadre, w - 64, 16, 48, 48, fermer_fenetre, "RecapFenetreFermer", 999)
	o.aplat(fermer, 0, 0, 48, 48, Charte.PANNEAU_3, 999)
	o.texte(fermer, "×", Outils.BARLOW, 30, Charte.GRIS_VERT, 0, 24 - o.hauteur(Outils.BARLOW, 30) * 0.5, 48, HORIZONTAL_ALIGNMENT_CENTER)
	construire.call(cadre)
	_fenetre = calque
	PetiteFenetre.enregistrer(calque, fermer_fenetre)
	return calque

func _clic_voile(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: fermer_fenetre()

func fermer_fenetre() -> void:
	if is_instance_valid(_fenetre): _fenetre.queue_free()
	_fenetre = null

## Clic sur le nom d'un joueur : toujours une petite fenêtre visuelle par-dessus la scène (jamais de fiche plein écran ni de lien
## qui quitte le récap). Les infos du joueur connues du jeu (note, âge, poste) complètent celles du récap.
func nom_joueur(joueur: Dictionary) -> void:
	var id := str(joueur.get("id", ""))
	var complet := joueur.duplicate()
	if not id.is_empty():
		var trouve: Dictionary = load("res://ui/immersive08/fiche_commune.gd").trouver(app, id, "squad")
		var connu: Variant = trouve.get("joueur", {}) if not trouve.is_empty() else {}
		if connu is Dictionary:
			for cle: String in ["age", "pos", "poste"]:
				if not Outils.a(complet, cle) and Outils.a(connu, cle): complet[cle] = connu[cle]
			if not Outils.a(complet, "rating"):
				var note: Variant = connu.get("rating")
				if note is float or note is int: complet["rating"] = int(note)
	Fenetres.joueur(self, complet)
