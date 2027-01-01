extends RefCounted
## Écran de conversation (lot 2 des vraies conversations, forme F choisie par Léo le 05/12/2026) : un panneau pleine
## hauteur à DROITE (≈ 41 % de la largeur), la page d'où l'on vient restant visible mais assombrie à gauche. Haut : bandeau
## « ENTRETIEN EN COURS » et fiche du joueur (conversation_fiche.gd) ; milieu : fil de bulles (lui à gauche avec son geste en
## italique, nous à droite aux couleurs de la nature) ; bas : trois pilules de réponse, ou, l'entretien fini, le bilan en
## tendances ▲ / ▼ et un bouton « Fermer ».
## Données : model.clubLife.conversations = {sujets, courante} (native/engine/conversations.cjs). Commandes :
## conversation_ouvrir {context, playerId, sujet} et conversation_dire {context, id, phrase}, context =
## model.clubLife.relationships.context. Règles de Léo : un clic sur une pilule dit la phrase tout de suite (aucun bouton
## Confirmer), aucun chiffre d'effet avant ni pendant l'échange, aucune phrase d'aide.
## SCÈNE OBLIGATOIRE : tant que l'entretien n'est pas fini, « Continuer » devient « ACTION À FAIRE » (action_obligatoire.gd,
## type « conversation ») et rouvre ce panneau ; le panneau avale souris et clavier (conversation_ecran.gd) et Échap ne le
## ferme qu'une fois l'entretien fini. Un jeu rechargé en pleine conversation retrouve `courante` telle que le moteur l'a gardée.
## Lot 4 : le MÊME panneau parle aussi au staff (adjoint, médecin, préparateur). Clé d'état `cible: "staff"` ; données
## model.clubLife.conversationsStaff = {context, discussions, courante} (native/engine/conversations-staff.cjs) ; commandes
## conversation_staff_ouvrir {context, staffId, sujet[, invitation]} et conversation_staff_dire {context, id, phrase}. La phrase
## « CONSEIL » est appliquée par le moteur lui-même : l'interface n'envoie rien d'autre. Fiche : conversation_fiche.fiche_staff.
## Lot 5 : un courrier où le joueur demande à te voir (temps de jeu, relance, promesse rompue, cadre après une série) ouvre ce
## panneau par « Le recevoir » (Réception) : conversation_ouvrir {..., courrier: id du mail} ; model.clubLife.conversations.courriers
## liste ceux qu'on peut recevoir cette semaine. Le moteur répond lui-même au courrier à la fin de l'entretien.
## Lot 6 : la « Réunion du groupe » (invitation de la Réception après une série) se tient dans le MÊME panneau, cible « groupe » :
## le capitaine parle au nom du groupe (fiche du haut), un joueur mécontent peut prendre la parole (sa bulle porte son visage et
## son nom) ; au plus 2 échanges ; la 1re pilule nomme la décision (Rassembler, Exiger, Apaiser), appliquée par le moteur comme
## l'ancien écran. Données model.clubLife.conversationsGroupe = {context, reunions, courante} (native/engine/conversations-groupe.cjs) ;
## commandes conversation_groupe_ouvrir {context, invitation} et conversation_groupe_dire {context, id, phrase}.
const C =preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const Pastilles = preload("res://ui/immersive08/pastilles_club.gd")
const Discussion = preload("res://ui/discussion_joueur.gd")
const Fiche = preload("res://ui/conversation_fiche.gd")
const V = preload("res://ui/relationships_visuals.gd")
const G = preload("res://ui/carnet_skin.gd")
const Ecran = preload("res://ui/conversation_ecran.gd")
const Echelle = preload("res://ui/echelle_ecran.gd")
const ITALIQUE = preload("res://ui/immersive08/fonts/BarlowCondensed-SemiBoldItalic.ttf")

const NOM := "ConversationEcran"
const CLE := "conversation"
const MAX_ECHANGES := 4
## Réunion du groupe : au plus deux échanges.
const MAX_ECHANGES_GROUPE := 2
## Part de la largeur utile donnée au dossier de la personne (gauche), le reste à la conversation.
const DOSSIER := 0.34
## Visage à côté d'une bulle.
const VISAGE_BULLE := 76
const PAGE := Color("121c1e")
## Nos bulles : vert du club assombri, texte crème (maquette A).
const TOI := Color("2b5a44")
const FOND := Color("0c1719")
const BULLE_LUI := Color("d6d1c1")
## Nature d'une phrase : [étiquette, icône, couleur de la charte].
const NATURES := {
	"ecoute": ["Écoute", "heart", Color("5b9bd5")], "soutien": ["Soutien", "shield", Color("7fbf7a")],
	"franchise": ["Franchise", "target", Color("d4e35c")], "exigence": ["Exigence", "flag", Color("e0a04a")],
	"promesse": ["Promesse", "check", Color("a88bd6")], "conclure": ["Conclure", "home", Color("abb7b1")],
	"collectif": ["Collectif", "people", Color("4fb3a9")], "eloge": ["Éloge", "star", Color("4ec9c0")]}
const TITRES := {"temps_jeu": "Temps de jeu", "mecontent": "Moral", "blesse": "Blessure", "banc": "Banc", "en_forme": "Forme", "normal": "Point de situation", "cadre": "Mot des cadres"}
## Sujets qu'un joueur demande lui-même (courrier, humeur) ; les autres sont ceux d'un « Discuter » voulu par le manager.
const SUJETS_DEMANDES := ["temps_jeu", "mecontent", "cadre"]
## Fin de l'entretien, en deux mots (jamais une phrase).
const ISSUES := {"conclue": "Entretien conclu", "close": "Sujet clos", "rupture": "Il se lève", "limite": "On s'arrête là", "interrompue": "Interrompu", "refus": "Il refuse"}
## Verbe de chaque nature de phrase sur les cartes de réponse et dans le fil.
const VERBES := {"ecoute": "Écouter", "soutien": "Rassurer", "eloge": "Valoriser", "franchise": "Contredire", "exigence": "Exiger",
	"collectif": "Rassembler", "promesse": "Promettre", "conclure": "Conclure"}
## Staff : titre de l'entretien selon le rôle (en attendant la réponse du moteur, qui donne le sien).
const TITRES_STAFF := {"adjoint": "Point sur le groupe", "medical": "Point médical", "preparateur": "Point forme"}
## Réunion du groupe : titre selon la série (en attendant la réponse du moteur).
const TITRES_GROUPE := {"consolider": "Bonne série", "repartir": "Série noire", "rebond": "Le rebond"}

# ---- Données ------------------------------------------------------------------------------------------------------

static func donnees(model: Dictionary) -> Dictionary:
	var vie: Variant = model.get("clubLife")
	var d: Variant = vie.get("conversations") if vie is Dictionary else null
	return d if d is Dictionary else {}

static func courante(model: Dictionary) -> Dictionary:
	var c: Variant = donnees(model).get("courante")
	return c if c is Dictionary else {}

## Sujet de conversation possible avec ce joueur maintenant ("" sinon).
static func sujet_de(model: Dictionary, id: String) -> String:
	for s: Variant in donnees(model).get("sujets", []):
		if s is Dictionary and str(s.get("playerId", "")) == id: return str(s.get("sujet", ""))
	return ""

## Action obligatoire (action_obligatoire.gd) : un entretien commencé et pas fini.
static func en_attente(model: Dictionary) -> Array:
	var l: Array = []
	var c := courante(model)
	if not c.is_empty() and not bool(c.get("fini", false)): l.append({"type": "conversation", "id": str(c.get("id", "")), "ouvrir": "conversation"})
	var s := courante_staff(model)
	if not s.is_empty() and not bool(s.get("fini", false)): l.append({"type": "conversation", "id": str(s.get("id", "")), "ouvrir": "conversation_staff"})
	var g := courante_groupe(model)
	if not g.is_empty() and not bool(g.get("fini", false)): l.append({"type": "conversation", "id": str(g.get("id", "")), "ouvrir": "conversation_groupe"})
	return l

static func etat(app: Control) -> Dictionary:
	if not (app.management_ui.get(CLE) is Dictionary): app.management_ui[CLE] = {}
	return app.management_ui[CLE]

static func ouvert(app: Node) -> Variant:
	return app.get_node_or_null(NOM)

static func _contexte(app: Control) -> Dictionary:
	if est_staff(app): return _contexte_staff(app.model)
	if est_groupe(app): return _contexte_groupe(app.model)
	var rel: Variant = app.model.get("clubLife", {}).get("relationships", {})
	return rel.get("context", {}) if rel is Dictionary else {}

# ---- Staff (lot 4) ------------------------------------------------------------------------------------------------

static func donnees_staff(model: Dictionary) -> Dictionary:
	var vie: Variant = model.get("clubLife")
	var d: Variant = vie.get("conversationsStaff") if vie is Dictionary else null
	return d if d is Dictionary else {}

static func courante_staff(model: Dictionary) -> Dictionary:
	var c: Variant = donnees_staff(model).get("courante")
	return c if c is Dictionary else {}

static func _contexte_staff(model: Dictionary) -> Dictionary:
	var ctx: Variant = donnees_staff(model).get("context")
	return ctx if ctx is Dictionary else {}

## Vrai quand le panneau parle à un membre du staff.
static func est_staff(app: Control) -> bool:
	var st: Variant = app.management_ui.get(CLE) if app.get("management_ui") is Dictionary else null
	return st is Dictionary and str(st.get("cible", "")) == "staff"

## Conversation montrée par le panneau : celle du staff ou celle d'un joueur, selon la cible.
static func actuelle(app: Control) -> Dictionary:
	if est_groupe(app): return courante_groupe(app.model)
	return courante_staff(app.model) if est_staff(app) else courante(app.model)

## Identifiants d'un membre du staff (id de carrière et id de la source commune) : la projection peut donner l'un ou l'autre.
static func _ids_staff(person: Dictionary) -> Array:
	var ids: Array = []
	for cle: String in ["id", "sourceStaffId", "staffId", "sourceId"]:
		var v := str(person.get(cle, "")) if person.get(cle) != null else ""
		if not v.is_empty() and not ids.has(v): ids.append(v)
	return ids

static func meme_staff(a: Dictionary, b: Dictionary) -> bool:
	var ib := _ids_staff(b)
	return _ids_staff(a).any(func(v: String): return ib.has(v))

## Discussion possible cette semaine avec ce membre ({staffId, sourceId, role, sujet}), {} sinon.
static func discussion_staff(model: Dictionary, person: Dictionary) -> Dictionary:
	for d: Variant in donnees_staff(model).get("discussions", []):
		if d is Dictionary and meme_staff(d, person): return d
	return {}

## Courrier « il demande à te voir » (lot 5) : {mailId, playerId, sujet} s'il peut être reçu cette semaine, avec « reprise » si son
## entretien est commencé et pas fini ; {} sinon (déjà répondu, discussion de la semaine tenue, ancienne partie sans conversations).
static func courrier(model: Dictionary, mail_id: String) -> Dictionary:
	if mail_id.is_empty(): return {}
	var c := courante(model)
	if not c.is_empty() and str(c.get("courrier", "")) == mail_id:
		if bool(c.get("fini", false)): return {}
		return {"mailId": mail_id, "playerId": str(c.get("playerId", "")), "sujet": str(c.get("sujet", "")), "reprise": true}
	for d: Variant in donnees(model).get("courriers", []):
		if d is Dictionary and str(d.get("mailId", "")) == mail_id: return d
	return {}

## Courrier « il demande à te voir » encore sans réponse de ce joueur, qu'on peut recevoir cette semaine ({mailId, playerId, sujet}), {} sinon.
## Reste B du lot 6 : le recevoir au Vestiaire (« Le recevoir », « Discuter ») passe par ce courrier, que le moteur répond à la fin.
static func courrier_du_joueur(model: Dictionary, id: String) -> Dictionary:
	for d: Variant in donnees(model).get("courriers", []):
		if d is Dictionary and str(d.get("playerId", "")) == id and not str(d.get("mailId", "")).is_empty(): return d
	return {}

## Sujet de « Discuter » (le manager fait venir le joueur) : toujours un sujet, "" si la discussion de la semaine est déjà tenue.
static func sujet_discuter(model: Dictionary, id: String) -> String:
	for s: Variant in donnees(model).get("discussions", []):
		if s is Dictionary and str(s.get("playerId", "")) == id: return str(s.get("sujet", ""))
	return ""

# ---- Invitations de la Réception (le fil, 10/12/2026) ----------------------------------------------------------------

## Entretien individuel demandé par la Réception, tenable dans le fil : {invitation, playerId, sujet, titre} ou {invitation, staffId,
## sourceId, role, sujet} ; {} sinon (déjà tenu, négociation en cours, ancienne partie : l'ancien écran, sans décor).
static func invitation(model: Dictionary, id: String) -> Dictionary:
	if id.is_empty(): return {}
	for d: Variant in donnees(model).get("invitations", []):
		if d is Dictionary and str(d.get("invitation", "")) == id: return d
	for d: Variant in donnees_staff(model).get("invitations", []):
		if d is Dictionary and str(d.get("invitation", "")) == id: return d
	return {}

## Tient l'entretien d'une invitation dans le fil (reprend celui qui est commencé). Rend faux si le fil ne peut pas le tenir.
static func parler_invitation(app: Control, id: String) -> bool:
	for c: Dictionary in [courante(app.model), courante_staff(app.model)]:
		if not c.is_empty() and str(c.get("invitation", "")) == id and not bool(c.get("fini", false)):
			ouvrir(app, c.has("staffId"))
			return true
	var d := invitation(app.model, id)
	if d.is_empty(): return false
	if d.has("staffId"): parler_staff(app, str(d.staffId), str(d.get("sujet", "")), str(d.get("role", "")), id)
	else: parler(app, str(d.get("playerId", "")), str(d.get("sujet", "")), "", id, str(d.get("titre", "")))
	return true

# ---- Réunion du groupe (lot 6) ------------------------------------------------------------------------------------

static func donnees_groupe(model: Dictionary) -> Dictionary:
	var vie: Variant = model.get("clubLife")
	var d: Variant = vie.get("conversationsGroupe") if vie is Dictionary else null
	return d if d is Dictionary else {}

static func courante_groupe(model: Dictionary) -> Dictionary:
	var c: Variant = donnees_groupe(model).get("courante")
	return c if c is Dictionary else {}

static func _contexte_groupe(model: Dictionary) -> Dictionary:
	var ctx: Variant = donnees_groupe(model).get("context")
	return ctx if ctx is Dictionary else {}

## Vrai quand le panneau tient la réunion du groupe.
static func est_groupe(app: Control) -> bool:
	var st: Variant = app.management_ui.get(CLE) if app.get("management_ui") is Dictionary else null
	return st is Dictionary and str(st.get("cible", "")) == "groupe"

## Réunion du groupe tenable dans le panneau pour cette invitation ({invitation, sujet}), avec « reprise » si elle est
## commencée et pas finie ; {} sinon (ancienne partie, pas de capitaine, réunion de la semaine déjà tenue : l'ancien écran).
static func reunion_groupe(model: Dictionary, invitation: String) -> Dictionary:
	if invitation.is_empty(): return {}
	var c := courante_groupe(model)
	if not c.is_empty() and str(c.get("invitation", "")) == invitation and not bool(c.get("fini", false)):
		return {"invitation": invitation, "sujet": str(c.get("sujet", "")), "reprise": true}
	for d: Variant in donnees_groupe(model).get("reunions", []):
		if d is Dictionary and str(d.get("invitation", "")) == invitation: return d
	return {}

## Tient la réunion du groupe : reprend celle en cours, sinon l'ouvre (conversation_groupe_ouvrir) et affiche le panneau.
static func parler_groupe(app: Control, invitation: String) -> void:
	var c := courante_groupe(app.model)
	if not c.is_empty() and not bool(c.get("fini", false)):
		ouvrir(app, false, true)
		return
	var d := reunion_groupe(app.model, invitation)
	if d.is_empty(): return
	var st := etat(app)
	st.erase("envoi")
	st["cible"] = "groupe"
	st["attend"] = {"invitation": invitation, "sujet": str(d.get("sujet", "")), "ancien": str(c.get("id", "")), "t": Time.get_ticks_msec()}
	app._command("conversation_groupe_ouvrir", {"context": _contexte_groupe(app.model), "invitation": invitation})
	ouvrir(app, false, true)

# ---- Entrée et sortie ---------------------------------------------------------------------------------------------

## Carte « Le recevoir » (Vestiaire › Entretiens) : seulement pour un joueur qui a un sujet, ou dont l'entretien attend.
static func carte(app: Control, p: Dictionary) -> Control:
	var id := str(p.get("id", ""))
	var c := courante(app.model)
	var reprise := not c.is_empty() and not bool(c.get("fini", false)) and str(c.get("playerId", "")) == id
	var sujet := sujet_de(app.model, id)
	if not reprise and sujet.is_empty(): return null
	var ligne := C.h(12)
	var lisere := ColorRect.new()
	lisere.color = Pastilles.ORANGE
	lisere.custom_minimum_size = Vector2(C.px(5), C.px(40))
	ligne.add_child(lisere)
	var icone := C.icon("clock", 28, Pastilles.ORANGE)
	icone.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(icone)
	var mot := C.label("Reprendre l'entretien" if reprise else "Le recevoir", 22, Charte.IVOIRE, true, 700)
	mot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(mot)
	var titre := str(c.get("titre", "")) if reprise else str(TITRES.get(sujet, ""))
	var pastille := Pastilles.pastille(titre, Pastilles.ORANGE, "", "Sujet de l'entretien", 16)
	pastille.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(pastille)
	var fleche := C.label("›", 26, Charte.IVOIRE_2, true, 700)
	fleche.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(fleche)
	var mail := courrier_du_joueur(app.model, id)
	if not reprise and not mail.is_empty(): return V.carte(ligne, func(): parler(app, id, str(mail.sujet), str(mail.mailId)), "ConversationOuvrir", "Recevoir le joueur", Pastilles.ORANGE)
	return V.carte(ligne, func(): parler(app, id, sujet), "ConversationOuvrir", "Recevoir le joueur", Pastilles.ORANGE)

## Carte « Discuter » : le même écran que l'entretien. Reprend ou rouvre la conversation de ce joueur ; sinon l'ouvre sur son sujet.
## Sans sujet (discussion déjà tenue avec l'ancienne commande, joueur non suivi), la petite fenêtre d'avant s'ouvre : anciennes parties comprises.
static func discuter(app: Control, id: String) -> void:
	var c := courante(app.model)
	if not c.is_empty() and str(c.get("playerId", "")) == id:
		ouvrir(app)
		return
	# Un courrier de lui attend : la discussion le reçoit (sujet du courrier, réponse posée par le moteur à la fin).
	var mail := courrier_du_joueur(app.model, id)
	if not mail.is_empty():
		parler(app, id, str(mail.sujet), str(mail.mailId))
		return
	var sujet := sujet_de(app.model, id)
	if sujet.is_empty(): sujet = sujet_discuter(app.model, id)
	if sujet.is_empty():
		Discussion.ouvrir(app, id)
		return
	parler(app, id, sujet)

## Reçoit le joueur : reprend l'entretien en cours, sinon l'ouvre (commande conversation_ouvrir) et affiche le panneau.
## `courrier` : id du mail de la Réception où il demande à te voir (lot 5).
static func parler(app: Control, id: String, sujet: String, courrier: String = "", invitation: String = "", titre: String = "") -> void:
	var c := courante(app.model)
	if not c.is_empty() and not bool(c.get("fini", false)):
		ouvrir(app)
		return
	if sujet.is_empty(): return
	var st := etat(app)
	st.erase("envoi")
	st.erase("cible")
	st["attend"] = {"playerId": id, "sujet": sujet, "courrier": courrier, "invitation": invitation, "ancien": str(c.get("id", "")), "t": Time.get_ticks_msec()}
	if not titre.is_empty(): st.attend["titre"] = titre
	var charge := {"context": _contexte(app), "playerId": id, "sujet": sujet}
	if not courrier.is_empty(): charge["courrier"] = courrier
	if not invitation.is_empty(): charge["invitation"] = invitation
	app._command("conversation_ouvrir", charge)
	ouvrir(app)

## Carte « Discuter » de la fiche d'un membre du staff (lot 4) : seulement s'il peut être reçu cette semaine, ou si son
## entretien attend (« Reprendre l'entretien ») ; sinon rien (anciennes parties sans conversationsStaff comprises).
static func carte_staff(app: Control, person: Dictionary) -> Control:
	var c := courante_staff(app.model)
	var reprise := not c.is_empty() and not bool(c.get("fini", false)) and meme_staff(c, person)
	var d := discussion_staff(app.model, person)
	if not reprise and d.is_empty(): return null
	var ligne := C.h(12)
	var lisere := ColorRect.new()
	lisere.color = Pastilles.BLEU
	lisere.custom_minimum_size = Vector2(C.px(5), C.px(40))
	ligne.add_child(lisere)
	var icone := C.icon("people", 28, Pastilles.BLEU)
	icone.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(icone)
	var mot := C.label("Reprendre l'entretien" if reprise else "Discuter", 22, Charte.IVOIRE, true, 700)
	mot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(mot)
	var titre := str(c.get("titre", "")) if reprise else str(TITRES_STAFF.get(str(d.get("role", "")), ""))
	if not titre.is_empty():
		var pastille := Pastilles.pastille(titre, Pastilles.BLEU, "", "Sujet de l'entretien", 16, "ConversationStaffSujetCarte")
		pastille.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ligne.add_child(pastille)
	var fleche := C.label("›", 26, Charte.IVOIRE_2, true, 700)
	fleche.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(fleche)
	var staff_id := str(c.get("staffId", "")) if reprise else str(d.get("staffId", ""))
	var sujet := str(d.get("sujet", ""))
	var role := str(d.get("role", c.get("role", "")))
	return V.carte(ligne, func(): parler_staff(app, staff_id, sujet, role), "ConversationStaffOuvrir", "Discuter", Pastilles.BLEU)

## Reçoit un membre du staff : reprend son entretien en cours, sinon l'ouvre (conversation_staff_ouvrir) et affiche le panneau.
## `invitation` : id du courrier « private_staff » de la Réception qui l'a demandé.
static func parler_staff(app: Control, staff_id: String, sujet: String, role: String = "", invitation: String = "") -> void:
	var c := courante_staff(app.model)
	if not c.is_empty() and not bool(c.get("fini", false)):
		ouvrir(app, true)
		return
	if staff_id.is_empty() or sujet.is_empty(): return
	var st := etat(app)
	st.erase("envoi")
	st["cible"] = "staff"
	st["attend"] = {"staffId": staff_id, "sujet": sujet, "role": role, "invitation": invitation, "ancien": str(c.get("id", "")), "t": Time.get_ticks_msec()}
	var charge := {"context": _contexte_staff(app.model), "staffId": staff_id, "sujet": sujet}
	if not invitation.is_empty(): charge["invitation"] = invitation
	app._command("conversation_staff_ouvrir", charge)
	ouvrir(app, true)

## Ouvre (ou reconstruit) le panneau sur la conversation courante (`staff` : celle du staff ; `groupe` : la réunion du groupe).
## Rend faux s'il n'y a rien à montrer.
static func ouvrir(app: Control, staff: bool = false, groupe: bool = false) -> bool:
	var st := etat(app)
	if groupe: st["cible"] = "groupe"
	elif staff: st["cible"] = "staff"
	else: st.erase("cible")
	if actuelle(app).is_empty() and not st.has("attend"): return false
	var ecran: Variant = ouvert(app)
	if ecran == null:
		ecran = Ecran.new()
		ecran.name = NOM
		ecran.app = app
		app.add_child(ecran)
		ecran.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	app.move_child(ecran, app.get_child_count() - 1)
	_pied(app, false)
	rendre(app, ecran)
	return true

## Pied de page des raccourcis (Espace, 1 à 9, Échap...) : caché tant que le panneau est ouvert, ces touches ne font plus rien.
static func _pied(app: Node, visible: bool) -> void:
	var pied := app.find_child("ImmersiveShortcuts", true, false) as Control
	if pied == null: return
	if not visible: pied.visible = false
	else:
		# Réaffichage : le pied de page se replace lui-même (selon la largeur) une fois le panneau retiré.
		var etat := app.find_child("ImmersiveSaveStatus", true, false)
		if etat != null and etat.has_meta("refit"): etat.get_meta("refit").call_deferred()

static func fermer(app: Node) -> void:
	var ecran: Variant = ouvert(app)
	if ecran == null: return
	_pied(app, true)
	app.remove_child(ecran)
	ecran.queue_free()
	if app.get("management_ui") is Dictionary: app.management_ui.erase(CLE)

# ---- Surveillance : le panneau suit le modèle du moteur -----------------------------------------------------------

static func surveiller(ecran) -> void:
	var app: Control = ecran.app
	if not is_instance_valid(app):
		return
	var c := actuelle(app)
	var st := etat(app)
	if st.has("envoi"):
		var e: Dictionary = st.envoi
		var avance := not c.is_empty() and (int(c.get("echange", 0)) > int(e.get("echange", 0)) or bool(c.get("fini", false)))
		if avance or (not app.waiting and Time.get_ticks_msec() - int(e.get("t", 0)) > 900): st.erase("envoi")
	if st.has("attend"):
		# « ancien » : conversation finie d'avant (staff), qui ne compte pas comme la réponse attendue.
		if not c.is_empty() and str(c.get("id", "")) != str(st.attend.get("ancien", "")): st.erase("attend")
		elif not app.waiting and Time.get_ticks_msec() - int(st.attend.get("t", 0)) > 1500:
			fermer(app)
			return
	# Plus de conversation (autre semaine, autre carrière) : rien à montrer.
	if c.is_empty() and not st.has("attend"):
		fermer(app)
		return
	var signature := "%s|%s|%s|%s" % [str(c), app.waiting, st.has("envoi"), ecran.get_viewport_rect().size]
	if signature != ecran.signature: rendre(app, ecran)

# ---- Dessin -------------------------------------------------------------------------------------------------------

static func _fond(couleur: Color, rayon: int, marge_x: int = 0, marge_y: int = 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = couleur
	style.set_corner_radius_all(maxi(3, C.px(rayon)) if rayon < 900 else 999)
	style.anti_aliasing = true
	style.content_margin_left = C.px(marge_x)
	style.content_margin_right = C.px(marge_x)
	style.content_margin_top = C.px(marge_y)
	style.content_margin_bottom = C.px(marge_y)
	return style

static func _marge(contenu: Control, x: int, y: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", C.px(x))
	m.add_theme_constant_override("margin_right", C.px(x))
	m.add_theme_constant_override("margin_top", C.px(y))
	m.add_theme_constant_override("margin_bottom", C.px(y))
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(contenu)
	return m

static func rendre(app: Control, ecran) -> void:
	for enfant in ecran.get_children():
		ecran.remove_child(enfant)
		enfant.queue_free()
	var vue: Vector2 = ecran.get_viewport_rect().size
	var k := Echelle.facteur(vue)
	# 4K : le calque grandit comme la coque ; en dessous de 2560 × 1440 il reste plein cadre, sans échelle.
	if k > 1.0:
		ecran.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		ecran.position = Vector2.ZERO
		ecran.size = vue / k
		ecran.scale = Vector2.ONE * k
	else:
		ecran.scale = Vector2.ONE
		ecran.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var taille: Vector2 = vue / k
	ecran.signature = "%s|%s|%s|%s" % [str(actuelle(app)), app.waiting, etat(app).has("envoi"), vue]
	var st := etat(app)
	var staff := est_staff(app)
	var groupe := est_groupe(app)
	var c := actuelle(app)
	if st.has("attend") and (c.is_empty() or str(c.get("id", "")) == str(st.attend.get("ancien", ""))):
		if groupe:
			c = {"groupe": true, "playerId": "", "nom": "", "sujet": str(st.attend.get("sujet", "")),
				"titre": str(TITRES_GROUPE.get(str(st.attend.get("sujet", "")), "")), "echange": 0, "attitude": 2, "attitudeAvant": 2, "caractere": "", "fil": [], "phrases": [], "fini": false}
		elif staff:
			var sid := str(st.attend.get("staffId", ""))
			var membre := Fiche.membre_staff(app.model, sid)
			var role := str(st.attend.get("role", ""))
			c = {"staffId": sid, "nom": str(membre.get("name", "")), "role": role, "roleLabel": str(membre.get("roleLabel", "")), "niveau": membre.get("level"),
				"titre": str(TITRES_STAFF.get(role, "")), "echange": 0, "attitude": 2, "attitudeAvant": 2, "temperament": "", "fil": [], "phrases": [], "fini": false}
			if not str(st.attend.get("invitation", "")).is_empty(): c["invitation"] = st.attend.invitation
		else:
			var id := str(st.attend.get("playerId", ""))
			c = {"playerId": id, "nom": str(Fiche.joueur(app.model, id).get("name", "")), "sujet": str(st.attend.get("sujet", "")), "titre": str(st.attend.get("titre", TITRES.get(str(st.attend.get("sujet", "")), ""))), "echange": 0, "attitude": 2, "attitudeAvant": 2, "caractere": "", "fil": [], "phrases": [], "fini": false}
	var p := Fiche.visage_staff(app.model, c) if staff else Fiche.joueur(app.model, str(c.get("playerId", "")))
	var fini := bool(c.get("fini", false))
	var envoi: Dictionary = st.get("envoi", {}) if st.get("envoi") is Dictionary else {}
	# Le fil (proposition A) : la barre de gauche reste visible mais inerte ; à droite, le dossier de la personne et la conversation.
	var voile := ColorRect.new()
	voile.name = NOM + "Voile"
	voile.color = Color(0, 0, 0, .18)
	voile.mouse_filter = Control.MOUSE_FILTER_STOP
	ecran.add_child(voile)
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var gauche := _gauche(app, ecran)
	var panneau := PanelContainer.new()
	panneau.name = NOM + "Panneau"
	panneau.add_theme_stylebox_override("panel", _fond(PAGE, 0))
	panneau.mouse_filter = Control.MOUSE_FILTER_STOP
	ecran.add_child(panneau)
	panneau.anchor_left = 0.0
	panneau.anchor_right = 1.0
	panneau.anchor_top = 0.0
	panneau.anchor_bottom = 1.0
	panneau.offset_left = gauche
	panneau.offset_right = 0.0
	panneau.offset_top = 0.0
	panneau.offset_bottom = 0.0
	var marge_x := 26
	var page := C.v(16)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panneau.add_child(_marge_xy(page, marge_x, 16, 20))
	# Haut : fil d'Ariane, état de l'entretien.
	var haut := C.h(18)
	haut.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ariane := C.label(_ariane(c, staff, groupe), 24, Charte.IVOIRE_2, false, 600)
	ariane.name = "ConversationAriane"
	ariane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ariane.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ariane.clip_text = true
	ariane.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	haut.add_child(ariane)
	haut.add_child(Fiche.bandeau(c, MAX_ECHANGES_GROUPE if groupe else MAX_ECHANGES))
	page.add_child(haut)
	# Corps : dossier à gauche, échange à droite.
	var corps := C.h(22)
	corps.size_flags_vertical = Control.SIZE_EXPAND_FILL
	corps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(corps)
	var utile := taille.x - gauche - float(C.px(marge_x * 2))
	var large_dossier := roundf(clampf(utile * DOSSIER, float(C.px(560)), float(C.px(760))))
	var dossier := PanelContainer.new()
	dossier.name = "ConversationDossier"
	dossier.add_theme_stylebox_override("panel", _carte_style())
	dossier.custom_minimum_size.x = large_dossier
	dossier.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Écran bas : le visage cède de la place ; les faits qui ne tiennent pas défilent (molette), le panneau ne dépasse jamais.
	Fiche.visage = clampf(300.0 - (1300.0 - taille.y / C.density) * .5, 190.0, 300.0)
	var pile := C.v(20)
	pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pile.add_child(Fiche.fiche_staff(app.model, c, p) if staff else Fiche.fiche(app.model, c, p))
	var faits := Fiche.dossier_staff(app.model, c) if staff else Fiche.dossier_joueur(app.model, c, p, groupe)
	if faits.get_child_count() > 0:
		var defile := ScrollContainer.new()
		defile.name = "ConversationDossierDefile"
		defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		defile.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		defile.size_flags_vertical = Control.SIZE_EXPAND_FILL
		defile.mouse_filter = Control.MOUSE_FILTER_PASS
		var cadre_faits := _marge(faits, 20, 0)
		cadre_faits.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		defile.add_child(cadre_faits)
		pile.add_child(defile)
	else: faits.free()
	dossier.add_child(_marge(pile, 2, 2))
	corps.add_child(dossier)
	var echange := PanelContainer.new()
	echange.name = "ConversationEchange"
	echange.add_theme_stylebox_override("panel", _carte_style())
	echange.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	echange.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corps.add_child(echange)
	echange.add_child(_lieu(c, staff, groupe))
	var colonne := VBoxContainer.new()
	colonne.add_theme_constant_override("separation", 0)
	colonne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	echange.add_child(colonne)
	colonne.add_child(_bande(_jauges(c, groupe), 24, 16, true))
	colonne.add_child(_filet())
	var fil_largeur := utile - large_dossier - float(C.px(22)) - float(C.px(24 * 2))
	colonne.add_child(_fil(app, c, p, fil_largeur, envoi))
	colonne.add_child(_filet())
	# Pied : quatre réponses (1 à 4), ou, l'entretien fini, le bilan et Fermer.
	var pied := _bilan(app, c) if fini else _pilules(app, c, envoi)
	colonne.add_child(_bande(pied, 20, 16, false))
	# Raccourcis du pied de page, comme sur la maquette (aucune phrase d'aide).
	var touches := C.label(_rappel_touches(c, envoi, fini), 20, Charte.IVOIRE_3, false, 500)
	touches.name = "ConversationTouches"
	page.add_child(touches)
	_focaliser.call_deferred(ecran, fini)

## Lieu de l'entretien derrière les bulles (salle de soins, vestiaire, salle du staff), assombri : photos du jeu.
static func _lieu(c: Dictionary, staff: bool, groupe: bool) -> Control:
	var fond := Panel.new()
	fond.name = "ConversationLieu"
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	fond.add_theme_stylebox_override("panel", _fond(Charte.NOIR_PANNEAU, 12))
	var id := "vestiaire-avant-match" if groupe else "fond-effectif"
	if staff: id = "fond-medical" if str(c.get("role", "")) == "medical" else "fond-staff"
	var photo := C.photo(id, Vector2.ZERO, true, .5)
	photo.tooltip_text = ""
	fond.add_child(photo)
	# Le mobilier est à droite sur ces photos : on garde le bord droit, le mur nu à gauche passe hors cadre.
	photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	photo.anchor_left = -.34
	var voile := ColorRect.new()
	voile.color = Color(Charte.NOIR_PANNEAU, .26)
	voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.add_child(voile)
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var marge := _marge(fond, 2, 2)
	return marge

## Bande pleine du haut (jauges) ou du bas (réponses) : elle couvre la photo du lieu.
static func _bande(contenu: Control, x: int, y: int, haut: bool) -> Control:
	var bande := PanelContainer.new()
	var style := _fond(Color(Charte.NOIR_PANNEAU, .94), 0, x, y)
	for coin in ([CORNER_TOP_LEFT, CORNER_TOP_RIGHT] if haut else [CORNER_BOTTOM_LEFT, CORNER_BOTTOM_RIGHT]): style.set_corner_radius(coin, C.px(12))
	bande.add_theme_stylebox_override("panel", style)
	bande.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bande.add_child(contenu)
	return bande

## Bord droit de la barre de gauche (elle reste visible derrière le voile) ; 0 sans barre.
static func _gauche(app: Control, ecran: Control) -> float:
	var rail := app.find_child("ImmersiveSidebar", true, false) as Control
	if rail == null or not rail.is_visible_in_tree(): return 0.0
	var bord := rail.get_global_rect().end.x - ecran.get_global_rect().position.x
	var vue: Vector2 = ecran.get_viewport_rect().size
	var k := Echelle.facteur(vue)
	return clampf(bord / k, 0.0, vue.x / k * .3)

static func _ariane(c: Dictionary, staff: bool, groupe: bool) -> String:
	var nom := str(Fiche.noms(str(c.get("nom", "")))[1])
	if groupe: return "Réception  /  Réunion du groupe"
	var lieu := "Staff" if staff else ("Réception" if not str(c.get("invitation", c.get("courrier", ""))).is_empty() else "Effectif")
	return "%s  /  Entretien%s" % [lieu, (" · " + _casse_nom(nom)) if not nom.is_empty() else ""]

static func _casse_nom(nom: String) -> String:
	var t := nom.to_lower()
	return t.substr(0, 1).to_upper() + t.substr(1)

static func _carte_style() -> StyleBoxFlat:
	var style := _fond(Charte.NOIR_PANNEAU, 14)
	style.set_border_width_all(maxi(1, C.px(2)))
	style.border_color = Charte.FILET
	return style

static func _filet() -> ColorRect:
	var filet := ColorRect.new()
	filet.color = Charte.FILET
	filet.custom_minimum_size.y = maxi(1, C.px(2))
	filet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return filet

static func _marge_xy(contenu: Control, x: int, haut: int, bas: int) -> MarginContainer:
	var m := _marge(contenu, x, haut)
	m.add_theme_constant_override("margin_bottom", C.px(bas))
	return m

## Jauges : ACCORD (attitude, cinq crans) et son mot ; PATIENCE (ce qu'il lui en reste) et le tour. Aucun chiffre d'effet.
static func _jauges(c: Dictionary, groupe: bool) -> Control:
	var ligne := C.h(14)
	ligne.name = "ConversationJauges"
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var a := clampi(int(c.get("attitude", 2)), 0, Discussion.ATTITUDES.size() - 1)
	var att: Array = Discussion.ATTITUDES[a]
	ligne.add_child(_titre_jauge("ACCORD"))
	ligne.add_child(_crans("ConversationAccord", a, Discussion.ATTITUDES.size() - 1, att[1]))
	ligne.add_child(Fiche._attitude(c, not str(c.get("staffId", "")).is_empty()))
	var vide := Control.new()
	vide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.add_child(vide)
	var max_tours := MAX_ECHANGES_GROUPE if groupe else int(c.get("tours", MAX_ECHANGES))
	if c.has("patienceMax"):
		ligne.add_child(_titre_jauge("PATIENCE"))
		ligne.add_child(_crans("ConversationPatience", clampi(int(c.get("patience", 0)), 0, 4), clampi(int(c.get("patienceMax", 4)), 1, 4), Pastilles.BLEU))
	var dits := int(c.get("echange", 0))
	var tour := dits if bool(c.get("fini", false)) else mini(dits + 1, max_tours)
	ligne.add_child(Pastilles.pastille("TOUR %d / %d" % [maxi(tour, 1), max_tours], Charte.IVOIRE_2, "", "Tour", 20, "ConversationTour"))
	return ligne

static func _titre_jauge(texte: String) -> Label:
	var mot := C.label(texte, 26, Charte.CREME, true, 800)
	mot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return mot

static func _crans(nom: String, pleins: int, total: int, couleur: Color) -> Control:
	var rangee := C.h(6)
	rangee.name = nom
	rangee.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in total:
		var cran := PanelContainer.new()
		cran.name = "%sCran%d" % [nom, i]
		cran.add_theme_stylebox_override("panel", _fond(couleur if i < pleins else Charte.PANNEAU_3, 3))
		cran.custom_minimum_size = Vector2(C.px(58), maxi(4, C.px(14)))
		cran.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rangee.add_child(cran)
	rangee.set_meta("pleins", pleins)
	return rangee

static func _focaliser(ecran, fini: bool) -> void:
	if not is_instance_valid(ecran) or not ecran.is_inside_tree(): return
	# Le bouton Fermer a le focus (Entrée ou Espace) ; les pilules se prennent à la souris ou à Tab : un anneau sur la première la ferait croire choisie.
	var cible: Control = ecran.find_child("ConversationFermer", true, false) if fini else null
	if cible != null and cible.is_visible_in_tree(): cible.grab_focus()

# ---- Fil ----------------------------------------------------------------------------------------------------------

## Largeur d'un texte à la ligne dans `max_px` (celle de sa plus longue ligne) : la bulle épouse son texte.
static func _largeur_texte(texte: String, police: Font, corps: int, max_px: float) -> float:
	return minf(max_px, ceilf(police.get_multiline_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, max_px, corps).x) + 4.0)

static func _fil(app: Control, c: Dictionary, p: Dictionary, largeur: float, envoi: Dictionary) -> Control:
	var defile := ScrollContainer.new()
	defile.name = "ConversationFil"
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defile.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER  # la molette défile ; jamais de barre grise sur la fiche
	defile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	defile.mouse_filter = Control.MOUSE_FILTER_PASS
	var liste := C.v(18)
	liste.name = "ConversationFilListe"
	# Les bulles se posent en bas, près des réponses.
	liste.alignment = BoxContainer.ALIGNMENT_END
	liste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	liste.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var messages: Array = c.get("fil", []) if c.get("fil") is Array else []
	var derniere_lui := -1
	for i in messages.size():
		if str(messages[i].get("qui", "")) == "lui": derniere_lui = i
	var fini := bool(c.get("fini", false))
	var max_bulle := largeur * 0.82 - float(C.px(VISAGE_BULLE + 14))
	for i in messages.size():
		var m: Dictionary = messages[i]
		if str(m.get("qui", "")) == "lui":
			# Réunion du groupe : chaque bulle porte le visage et le nom de celui qui parle (capitaine ou voix discordante).
			var qui := p
			if bool(c.get("groupe", false)) and not str(m.get("playerId", "")).is_empty(): qui = Fiche.joueur(app.model, str(m.playerId))
			liste.add_child(_bulle_lui(c, qui, m, i, i == derniere_lui and not fini and envoi.is_empty(), max_bulle))
		else: liste.add_child(_bulle_toi(m, i, max_bulle))
	if not envoi.is_empty():
		liste.add_child(_bulle_toi({"id": str(envoi.get("id", "")), "texte": str(envoi.get("texte", "")), "nature": str(envoi.get("nature", "")), "promesse": envoi.get("promesse", false), "conseil": envoi.get("conseil", false), "impose": envoi.get("impose", false), "decision": envoi.get("decision", "")}, messages.size(), max_bulle))
	# La décision finale s'affiche dans le fil, avec ses effets réels (jamais un effet qui n'existe pas).
	var bandeau := _decision(app, c)
	if bandeau != null: liste.add_child(bandeau)
	var marge := _marge(liste, 24, 22)
	marge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	marge.size_flags_vertical = Control.SIZE_EXPAND_FILL
	defile.add_child(marge)
	var barre := defile.get_v_scroll_bar()
	var descendre := func():
		if is_instance_valid(defile): defile.scroll_vertical = int(barre.max_value)
	barre.changed.connect(descendre)
	return defile

static func _visage(p: Dictionary, c: Dictionary, cote: float) -> Control:
	var identite: Dictionary = p if not p.is_empty() else {"id": str(c.get("playerId", "")), "name": str(c.get("nom", ""))}
	# Staff (portraitRole « staff ») : même visage que sa fiche (index 0, l'apparence décide).
	var index := 0 if str(identite.get("portraitRole", "")) == "staff" else int(identite.get("portraitIndex", posmod(str(c.get("playerId", "")).hash(), 32)))
	var rond := Fiche.petit_visage(identite, cote, index)
	rond.size_flags_vertical = Control.SIZE_SHRINK_END
	return rond

static func _bulle_lui(c: Dictionary, p: Dictionary, m: Dictionary, rang: int, derniere: bool, max_px: float) -> Control:
	var ligne := C.h(14)
	ligne.name = "ConversationBulleLui%d" % rang
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.add_child(_visage(p, c, VISAGE_BULLE))
	var bulle := PanelContainer.new()
	bulle.name = ligne.name + "Bulle"
	var style := _fond(Charte.CREME if derniere else BULLE_LUI, 22, 24, 16)
	if derniere:
		style.set_border_width_all(maxi(2, C.px(4)))
		style.border_color = Charte.OR
	bulle.add_theme_stylebox_override("panel", style)
	bulle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bulle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dedans := C.v(6)
	dedans.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if bool(c.get("groupe", false)) and not str(m.get("nom", "")).is_empty():
		var qui := C.label(str(Fiche.noms(str(m.nom))[1]).to_upper(), 22, Color(Charte.ENCRE, .72), true, 800)
		qui.name = ligne.name + "Qui"
		dedans.add_child(qui)
	var texte := C.wrap(str(m.get("texte", "")), 32, Charte.ENCRE, false, 500)
	texte.name = ligne.name + "Texte"
	var geste := str(m.get("geste", ""))
	var corps := C.font_px(32)
	var utile := max_px - float(C.px(48))
	var largeur_texte := _largeur_texte(str(m.get("texte", "")), C.BODY, corps, utile)
	if not geste.is_empty(): largeur_texte = maxf(largeur_texte, _largeur_texte(geste, ITALIQUE, C.font_px(26), utile))
	texte.custom_minimum_size.x = largeur_texte
	dedans.add_child(texte)
	if not geste.is_empty():
		var g := C.wrap(geste, 26, Color(Charte.ENCRE, .62), true, 600)
		g.name = ligne.name + "Geste"
		g.add_theme_font_override("font", ITALIQUE)
		g.custom_minimum_size.x = largeur_texte
		dedans.add_child(g)
	bulle.add_child(dedans)
	ligne.add_child(bulle)
	return ligne

static func _bulle_toi(m: Dictionary, rang: int, max_px: float) -> Control:
	var nat: Array = NATURES.get(str(m.get("nature", "")), NATURES.conclure)
	var couleur: Color = nat[2]
	var ligne := C.h(0)
	ligne.name = "ConversationBulleToi%d" % rang
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vide := Control.new()
	vide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.add_child(vide)
	var bulle := PanelContainer.new()
	bulle.name = ligne.name + "Bulle"
	bulle.add_theme_stylebox_override("panel", _fond(TOI, 18, 22, 12))
	bulle.size_flags_horizontal = Control.SIZE_SHRINK_END
	bulle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dedans := C.v(2)
	dedans.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var etiquette := C.label(_etiquette(m, nat), 20, couleur.lerp(Charte.DORE, .55), true, 800)
	etiquette.name = ligne.name + "Nature"
	dedans.add_child(etiquette)
	var texte := C.wrap(str(m.get("texte", "")), 31, Charte.CREME, false, 500)
	texte.name = ligne.name + "Texte"
	texte.custom_minimum_size.x = _largeur_texte(str(m.get("texte", "")), C.BODY, C.font_px(31), max_px - float(C.px(48)))
	dedans.add_child(texte)
	bulle.add_child(dedans)
	ligne.add_child(bulle)
	return ligne

## Rappel des touches : autant de réponses qu'il y a de pilules ; entretien fini, seulement Échap.
static func _rappel_touches(c: Dictionary, envoi: Dictionary, fini: bool) -> String:
	if fini: return "Échap Fermer"
	var phrases: Array = c.get("phrases", []) if c.get("phrases") is Array else []
	var n := phrases.filter(func(x): return x is Dictionary).size()
	if n == 0 and not envoi.is_empty(): n = 1
	if n > 1: return "1 à %d Réponses" % n
	return "1 Réponse" if n == 1 else ""

# ---- Pied : pilules ou bilan --------------------------------------------------------------------------------------

static func _pilules(app: Control, c: Dictionary, envoi: Dictionary) -> Control:
	var rangee := C.h(12)
	rangee.name = "ConversationPilules"
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var libre: bool = envoi.is_empty() and not app.waiting
	var phrases: Array = c.get("phrases", []) if c.get("phrases") is Array else []
	if not envoi.is_empty() and phrases.is_empty(): phrases = [envoi]
	var rang := 0
	for ph: Variant in phrases:
		if not (ph is Dictionary): continue
		rang += 1
		var choisi := not envoi.is_empty() and str(envoi.get("id", "")) == str(ph.get("id", ""))
		rangee.add_child(_pilule(app, c, ph, libre, choisi, rang))
	return rangee

static func _pilule(app: Control, c: Dictionary, ph: Dictionary, libre: bool, choisi: bool, rang: int = 1) -> Control:
	var nat: Array = NATURES.get(str(ph.get("nature", "")), NATURES.conclure)
	var couleur: Color = nat[2]
	var pile := C.v(6)
	pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mot := C.label("%d · %s" % [rang, _etiquette(ph, nat)], 24, couleur, true, 800)
	mot.name = "ConversationPhraseNature"
	mot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tete := C.h(10)
	tete.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var signe := C.icon(str(nat[1]), 26, couleur)
	signe.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tete.add_child(signe)
	tete.add_child(mot)
	pile.add_child(tete)
	var phrase := C.wrap(str(ph.get("texte", "")), 26, Charte.CREME, false, 600)
	phrase.name = "ConversationPhraseTexte"
	phrase.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pile.add_child(phrase)
	var id := str(ph.get("id", ""))
	var carte := V.carte(pile, func(): _dire(app, c, ph), "ConversationPhrase_" + id.replace(".", "_"), str(ph.get("texte", "")), couleur, libre, choisi)
	carte.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	carte.size_flags_stretch_ratio = 1.0
	carte.custom_minimum_size.y = C.px(132)
	var fond := carte.get_theme_stylebox("panel") as StyleBoxFlat
	if fond != null:
		fond.set_border_width_all(maxi(2, C.px(3)) if choisi else maxi(1, C.px(2)))
		fond.border_color = couleur if choisi else Color(couleur, .45)
	if not libre and not choisi: carte.modulate = Color(1, 1, 1, .5)
	carte.set_meta("rang", rang)
	return carte

## Verbe d'une phrase, comme sur la maquette du fil : ÉCOUTER, CREUSER, CONTREDIRE, CONCLURE… ; le staff : CONCLURE (suivre son
## conseil) et TRANCHER (décider autrement) ; la réunion du groupe : sa décision (RASSEMBLER, EXIGER, APAISER).
static func _etiquette(ph: Dictionary, nat: Array) -> String:
	if not str(ph.get("decision", "")).is_empty(): return str(ph.decision).to_upper()
	if bool(ph.get("impose", false)): return "TRANCHER"
	if bool(ph.get("conseil", false)): return "CONCLURE"
	if bool(ph.get("promesse", false)): return "PROMETTRE"
	if str(ph.get("id", "")).ends_with("ecoute_bis"): return "CREUSER"
	return str(VERBES.get(str(ph.get("nature", "")), nat[0])).to_upper()

## Touche 1 à 4 : la n-ième réponse proposée (même effet qu'un clic).
static func choisir(app: Control, rang: int) -> void:
	var c := actuelle(app)
	if c.is_empty() or bool(c.get("fini", false)): return
	var phrases: Array = c.get("phrases", []) if c.get("phrases") is Array else []
	var dicts := phrases.filter(func(x): return x is Dictionary)
	if rang >= 1 and rang <= dicts.size(): _dire(app, c, dicts[rang - 1])

## Bandeau de décision dans le fil (entretien fini) : décision ou promesse, et ses effets réels en pastilles.
static func _decision(app: Control, c: Dictionary) -> Control:
	if not bool(c.get("fini", false)): return null
	var marque := ""
	var titre := ""
	var effets: Array = []
	var couleur := Charte.DORE
	var bilan: Dictionary = c.get("bilan", {}) if c.get("bilan") is Dictionary else {}
	if est_groupe(app):
		if str(c.get("decision", "")).is_empty(): return null
		marque = "✓ DÉCIDÉ"
		titre = str(c.decision)
		effets = [["Moral", str(bilan.get("moral", "="))], ["Cohésion", str(bilan.get("cohesion", "="))]]
	elif c.get("decision") is Dictionary:
		var d: Dictionary = c.decision
		titre = str(d.get("texte", ""))
		if bool(d.get("refus", false)):
			marque = "✗ REFUSÉ"
			couleur = Pastilles.ROUGE
		else: marque = "✓ TRANCHÉ" if bool(d.get("impose", false)) else "✓ DÉCIDÉ"
		for e: Variant in d.get("effets", []):
			if e is Dictionary: effets.append([str(e.get("libelle", "")), str(e.get("signe", ""))])
	elif c.get("promesse") is Dictionary and bool(c.promesse.get("ici", false)):
		var pr: Dictionary = c.promesse
		marque = "✓ PROMESSE"
		titre = "%s · %d matchs" % [str(pr.get("libelle", "")), int(pr.get("sur", 3))]
		effets = [["Humeur", str(bilan.get("satisfaction", "="))], ["%d / %d" % [int(pr.get("joues", 0)), int(pr.get("sur", 3))], "suivie"]]
		if bilan.has("moral"): effets.insert(1, ["Moral", str(bilan.moral)])
	elif not str(c.get("playerId", "")).is_empty():
		marque = "✓ " + str(ISSUES.get(str(c.get("issue", "")), "Entretien terminé")).to_upper()
		titre = str(c.get("titre", ""))
		effets = [["Humeur", str(bilan.get("satisfaction", "="))]]
		if bilan.has("moral"): effets.append(["Moral", str(bilan.moral)])
	else:
		return null
	var cadre := PanelContainer.new()
	cadre.name = "ConversationDecisionFil"
	var style := _fond(Color(couleur, .08), 12, 18, 12)
	style.set_border_width_all(maxi(2, C.px(3)))
	style.border_color = couleur
	cadre.add_theme_stylebox_override("panel", style)
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ligne := C.h(16)
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tag := Pastilles.pastille(marque, couleur, "", "Décision", 20, "ConversationDecisionMarque")
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(tag)
	var mot := C.label(titre.to_upper(), 30, Charte.CREME, true, 800)
	mot.name = "ConversationDecisionTitre"
	mot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mot.clip_text = true
	mot.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ligne.add_child(mot)
	var i := 0
	for e: Array in effets:
		var signe := str(e[1])
		var teinte: Color = Pastilles.VERT if signe.begins_with("▲") else (Pastilles.ROUGE if signe.begins_with("▼") else Pastilles.VIOLET)
		# Condition qui baisse, fatigue qui monte, rechute : lus dans le bon sens.
		var libelle := str(e[0])
		if libelle in ["Fatigue", "Rechute"]: teinte = Pastilles.ROUGE if signe.begins_with("▲") or signe == "risque" else Pastilles.VERT
		var pastille := Pastilles.pastille(("%s %s" % [libelle, signe]).to_upper(), teinte, "", libelle, 20, "ConversationEffet%d" % i)
		pastille.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ligne.add_child(pastille)
		i += 1
	cadre.add_child(ligne)
	return cadre

## Un clic dit la phrase : elle s'affiche aussitôt dans le fil, le moteur répond, le panneau suit le modèle. Aucun bouton Confirmer.
## Staff : la phrase « CONSEIL » est finale et le moteur applique lui-même la décision conseillée (aucune autre commande ici).
static func _dire(app: Control, c: Dictionary, ph: Dictionary) -> void:
	if app.waiting or etat(app).has("envoi"): return
	etat(app)["envoi"] = {"id": str(ph.get("id", "")), "texte": str(ph.get("texte", "")), "nature": str(ph.get("nature", "")), "promesse": bool(ph.get("promesse", false)),
		"conseil": bool(ph.get("conseil", false)), "impose": bool(ph.get("impose", false)), "decision": str(ph.get("decision", "")), "echange": int(c.get("echange", 0)), "t": Time.get_ticks_msec()}
	var ecran: Variant = ouvert(app)
	if ecran != null: rendre(app, ecran)
	app._command("conversation_groupe_dire" if est_groupe(app) else ("conversation_staff_dire" if est_staff(app) else "conversation_dire"), {"context": _contexte(app), "id": str(c.get("id", "")), "phrase": str(ph.get("id", ""))})

## Tendance ▲ / ▼ (jamais un chiffre) : pastille colorée, avec le mot.
static func tendance(libelle: String, signe: String, id: String) -> Control:
	var fleche := signe.substr(0, 1)
	var couleur: Color = Pastilles.VERT if fleche == "▲" else (Pastilles.ROUGE if fleche == "▼" else Charte.IVOIRE_2)
	return Pastilles.pastille("%s %s" % [libelle, signe], couleur, "", libelle, 28, id)

static func _bilan(app: Control, c: Dictionary) -> Control:
	var colonne := C.h(16)
	colonne.name = "ConversationBilan"
	colonne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var etats := HFlowContainer.new()
	etats.add_theme_constant_override("h_separation", C.px(12))
	etats.add_theme_constant_override("v_separation", C.px(8))
	etats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	etats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	etats.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var issue := str(c.get("issue", ""))
	var fin := "Réunion terminée" if est_groupe(app) else str(ISSUES.get(issue, "Entretien terminé"))
	etats.add_child(Pastilles.pastille(fin, Charte.DORE, "check", "Fin de l'entretien", 28, "ConversationIssue"))
	var bilan: Dictionary = c.get("bilan", {}) if c.get("bilan") is Dictionary else {}
	if est_groupe(app):
		# Réunion : la décision prise, puis les tendances du groupe (moral, cohésion) et l'humeur de la voix discordante.
		if not str(c.get("decision", "")).is_empty(): etats.add_child(Pastilles.pastille(str(c.decision), Charte.DORE, "people", "Décision", 28, "ConversationDecision"))
		etats.add_child(tendance("Moral", str(bilan.get("moral", "=")), "ConversationTendanceMoral"))
		etats.add_child(tendance("Cohésion", str(bilan.get("cohesion", "=")), "ConversationTendanceCohesion"))
		if bilan.has("voix") and not str(c.get("voixNom", "")).is_empty():
			etats.add_child(tendance("Humeur " + str(Fiche.noms(str(c.voixNom))[1]), str(bilan.voix), "ConversationTendanceVoix"))
		colonne.add_child(etats)
		colonne.add_child(_bouton_fermer(app))
		return colonne
	if est_staff(app):
		# Staff : sa tendance d'attitude et, s'il a été écouté, « Conseil suivi » (jamais l'effet chiffré de la décision).
		etats.add_child(tendance("Attitude", str(bilan.get("attitude", "=")), "ConversationTendance"))
		if bool(c.get("suivi", false)): etats.add_child(Pastilles.pastille("Conseil suivi", Pastilles.VERT, "check", "Conseil suivi", 28, "ConversationConseilSuivi"))
		colonne.add_child(etats)
		colonne.add_child(_bouton_fermer(app))
		return colonne
	etats.add_child(tendance("Humeur", str(bilan.get("satisfaction", "=")), "ConversationTendance"))
	var apres := clampi(int(c.get("attitude", 2)), 0, Discussion.ATTITUDES.size() - 1)
	var avant := clampi(int(c.get("attitudeAvant", apres)), 0, Discussion.ATTITUDES.size() - 1)
	if apres != avant:
		var a: Array = Discussion.ATTITUDES[apres]
		var ancien: Array = Discussion.ATTITUDES[avant]
		etats.add_child(Pastilles.pastille("%s → %s" % [str(ancien[0]), str(a[0])], a[1], str(a[2]), "Attitude", 28, "ConversationAttitudeBilan"))
	colonne.add_child(etats)
	colonne.add_child(_bouton_fermer(app))
	return colonne

static func _bouton_fermer(app: Control) -> Button:
	var fermer_bouton := C.button("Fermer", func(): fermer(app), true)
	fermer_bouton.name = "ConversationFermer"
	fermer_bouton.focus_mode = Control.FOCUS_ALL
	fermer_bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	fermer_bouton.size_flags_horizontal = Control.SIZE_SHRINK_END
	fermer_bouton.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fermer_bouton.custom_minimum_size.x = C.px(320)
	return fermer_bouton
