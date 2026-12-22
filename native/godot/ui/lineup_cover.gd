extends RefCounted

const G = preload("res://ui/carnet_skin.gd")
const Ferme = preload("res://ui/ferme.gd")

static func data(app: Control) -> Dictionary:
	return app.model.get("selection", {}).get("coverage", {})

static func caption(quote: Dictionary) -> String:
	var places := int(quote.places)
	if places == 0 or places < quote.slots.size():
		var capacity := "Effectif complet" if places == 0 else "%d/%d places libres" % [places, quote.slots.size()]
		if quote.get("reviewAfterTraining", false):
			return capacity + " · Revoir après entraînement"
		return "Renforts · " + capacity.to_lower()
	return "Renforts · +%s" % G.salary(quote.totalWeeklySalary)

static func configure(button: Button, quote: Dictionary, feuille: String = "") -> void:
	# Le libellé du lien dit déjà la capacité (caption) : il garde son dessin.
	Ferme.si(button, int(quote.places) < quote.slots.size(), "complet", "Le groupe professionnel compte trop peu de places libres.", Ferme.ECRAN)
	button.tooltip_text = "" if button.disabled else "Voir les salaires avant de signer." if feuille == "manuel" else "Voir les places et les salaires avant de signer."

## Texte de la décision (places, salaires, réserve après entraînement), commun à la fenêtre de l'ancienne feuille et à la
## sous-page « Renforts d'urgence » de la Composition. `feuille` = réglage de la feuille de match : en « Je fais
## moi-même » (« manuel »), personne ne place les recrues, aucune place n'est donc annoncée.
static func detail(quote: Dictionary, feuille: String = "") -> String:
	var slots: Array = quote.slots
	var count := slots.size()
	var players := "un nouvel Espoir" if count == 1 else "%d nouveaux Espoirs" % count
	var contracts: Array = quote.get("contracts", [])
	if contracts.any(func(c): return c.joker):
		players = "un joker" if count == 1 else "%d renforts" % count
	var numbers := ", ".join(slots.map(func(slot): return str(int(slot))))
	var places := "la place %s" % numbers if count == 1 else "les places %s" % numbers
	var destination := "" if feuille == "manuel" else " pour %s de la feuille" % places
	var text := "Le club signera %s%s.\n\n" % [players, destination]
	if quote.get("weeklySalary") != null:
		text += "Salaires supplémentaires de %s, soit %s par joueur." % [G.salary(quote.totalWeeklySalary), G.salary(quote.weeklySalary)]
	else:
		var amounts := ", ".join(contracts.map(func(c): return G.salary(c.salary) if feuille == "manuel" else "n°%d · %s" % [c.slot, G.salary(c.salary)]))
		text += "Salaires supplémentaires de %s (%s)." % [G.salary(quote.totalWeeklySalary), amounts]
	if quote.get("reviewAfterTraining", false):
		text += "\n\nUn retour de blessure pourrait réduire le besoin. Si tu prévois une séance, revérifie la feuille ensuite avant de signer."
	return text

## Commande de signature (confirmée) : le moteur vérifie que les places attendues sont toujours les mêmes.
static func sign(app: Control, quote: Dictionary) -> void:
	signer(app, quote)

static func signer(app: Control, quote: Dictionary) -> void:
	var offer := {"confirmed": true, "expectedSlots": quote.slots.duplicate(), "expectedTotalWeeklySalary": quote.totalWeeklySalary}
	if quote.has("contracts"):
		offer.expectedContracts = quote.contracts.duplicate(true)
	app._command("promote_cover", offer)

static func confirm(app: Control, quote: Dictionary) -> void:
	var offer := quote.duplicate(true)
	app.confirm("Renforts d’urgence", detail(offer, str(app.model.get("meta", {}).get("feuilleMode", ""))), func(): signer(app, offer), true)
