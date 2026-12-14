extends RefCounted
## Carte « Prêt » de la fiche d'un de nos joueurs prêtés (source « pret », fiche_commune.gd) : son club d'accueil, ses
## matchs et minutes là-bas, ses dernières notes, et « Rappeler » en un clic quand le prêt le permet (sinon la raison
## courte donnée par le moteur). Données : la ligne `pret` posée par prets_page.gd (`joueurs_prets`) ; rien n'est écrit ici.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const Charte = preload("res://ui/charte.gd")
const Prets = preload("res://ui/immersive08/prets_page.gd")

static func carte(card: Panel, app: Control, player: Dictionary) -> void:
	var l: Dictionary = player.get("pret", {}) if player.get("pret") is Dictionary else {}
	if l.is_empty(): return
	var largeur := card.size.x / C.density
	var titre := D.text(card, 24, 40, "PRÊT", 26, Charte.IVOIRE, 800, largeur * .5)
	titre.add_theme_font_override("font", Charte.TITRE_FICHE)
	titre.name = "CardTitle"
	D.line(card, Vector2(20, 56), Vector2(largeur - 20, 56), Color(Charte.FILET, .9))
	var blason: Control = G.crest(Prets.rang_club(app.model, int(l.get("club", -1))), C.px(44), 7.5)
	card.add_child(blason)
	D.place(blason, Rect2(24, 72, 44, 44))
	D.text(card, 82, 104, str(player.get("club", "")), 26, Charte.IVOIRE_2, 700, largeur - 106).name = "PretsClubAccueil"
	var tuile := (largeur - 48.0 - 24.0) / 3.0
	R.tuile(card, Rect2(24, 132, tuile, 84), str(int(l.get("matchs", 0))), "matchs", Color("4da3ff"), "PretsFenetreMatchs")
	R.tuile(card, Rect2(36 + tuile, 132, tuile, 84), str(int(l.get("minutes", 0))), "minutes", R.ORANGE if Prets._peu_joue(l) else Color("3fcf7e"), "PretsFenetreMinutes")
	R.tuile(card, Rect2(48 + tuile * 2.0, 132, tuile, 84), "%d %%" % int(l.get("partPreteur", 0)), "on paie", Color("ecca35"), "PretsFenetrePaie")
	var x := 24.0
	var notes: Array = l.get("notes", [])
	for note: Variant in notes.slice(maxi(0, notes.size() - 5)): x += Prets.note_match(card, x, 236, float(note)) + 8.0
	if notes.is_empty(): R.pastille(card, 24, 260, "PAS ENCORE JOUÉ", Charte.IVOIRE_2, "", "PretsPasJoue", 18)
	if bool(l.get("rappelable", false)):
		D.button(card, Rect2(24, 288, 360, 64), "Rappeler", func(): _rappeler(app, str(player.get("id", "")), str(l.get("id", ""))), true, "arrow", false, app.accent, "PretsRappeler")
	else:
		var pourquoi := str(l.get("raison", ""))
		R.pastille(card, 24, 330, pourquoi if not pourquoi.is_empty() else "RETOUR IMPOSSIBLE", Charte.IVOIRE_2, "", "PretsSansRetour", 20)

## Rappel en un clic (le moteur a déjà vérifié date, place et clause) : le joueur revient dans l'effectif, sa fiche d'effectif
## s'ouvre à la réponse.
static func _rappeler(app: Control, id: String, pret: String) -> void:
	if app.waiting: return
	app.management_ui.erase("fiche_joueur")
	app.selected_player = id
	app.set_meta("immersive08_full_player", true)
	Prets.decider(app, "pret_pro_rappeler", {"pretId": pret})
