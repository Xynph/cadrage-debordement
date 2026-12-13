extends RefCounted
## Display convention only. Every engine wage and monetary ledger stays unchanged.
const PERIODS := ["weekly","monthly","annual"]
const CONVENTION := "Montants affichés arrondis à la centaine d’euros. Mois = salaire hebdomadaire × 52 ÷ 12 ; année = salaire hebdomadaire × 52. Les semaines comptables et les débits de la carrière restent inchangés."
static var period := "weekly"

static func configure(value: String) -> bool:
	if value not in PERIODS: return false
	period = value
	return true

static func factor(unit: String = "") -> float:
	var chosen := period if unit.is_empty() else unit
	return 52.0/12.0 if chosen == "monthly" else 52.0 if chosen == "annual" else 1.0

static func period_label(short: bool = false) -> String:
	return {"weekly":"/sem.","monthly":"/mois","annual":"/an"}[period] if short else {"weekly":"par semaine","monthly":"par mois","annual":"par an"}[period]

static func field_label() -> String:
	return "Salaire " + period_label()

static func amount(weekly: Variant) -> String:
	if not (weekly is int or weekly is float) or not is_finite(float(weekly)): return "—"
	return _euros(roundf(float(weekly)*factor()/100.0)*100.0)

## Négociation d’un contrat : le montant affiché est celui qui part au moteur (jamais « 400 € » pour 380 €). La centaine ne
## reste que si la saisir enverrait le même salaire hebdomadaire (affichage au mois ou à l’année).
static func exact_value(weekly: float, unit: String = "") -> float:
	var rate := factor(unit)
	var converted := weekly * rate
	var hundred := roundf(converted / 100.0) * 100.0
	return hundred if roundi(hundred / rate) == roundi(weekly) else roundf(converted)

static func exact_amount(weekly: Variant) -> String:
	if not (weekly is int or weekly is float) or not is_finite(float(weekly)): return "—"
	return _euros(exact_value(float(weekly)))

static func exact(weekly: Variant) -> String:
	return exact_amount(weekly) + " " + period_label(true)

static func _euros(converted: float) -> String:
	var digits := "%.0f" % absf(converted)
	var grouped := ""
	for index in digits.length():
		if index > 0 and (digits.length()-index)%3 == 0: grouped += " "
		grouped += digits[index]
	return ("−" if converted < 0 else "") + grouped + " €"

## Champ d’une négociation (après bind_input) : saisie et crans à l’euro près, le champ montre le montant envoyé.
static func bind_input_exact(input: SpinBox) -> void:
	var weekly := float(input.get_meta("salary_initial_weekly"))
	var rate := factor(str(input.get_meta("salary_period",period)))
	input.set_meta("salary_exact",true)
	input.min_value = floorf(float(input.get_meta("salary_minimum_weekly"))*rate)
	input.max_value = ceilf(float(input.get_meta("salary_maximum_weekly"))*rate)
	input.step = 1.0
	input.custom_arrow_step = 10.0
	input.tooltip_text = ""
	_apply_input_weekly(input,weekly,false)

## Écart à un plafond : jamais « 0 € » quand il reste un montant sous l’arrondi à la centaine.
static func gap(weekly: Variant) -> String:
	if weekly is int or weekly is float:
		var converted := absf(float(weekly))*factor()
		if converted > 0.0 and converted < 50.0: return "moins de 100 € "+period_label(true)
	return format(weekly)

static func format(weekly: Variant) -> String:
	return amount(weekly)+" "+period_label(true)

static func bind_input(input: SpinBox, weekly: float, minimum: float, maximum: float, _step: float = 100) -> void:
	var rate := factor()
	input.set_meta("salary_period",period)
	input.set_meta("salary_minimum_weekly",minimum)
	input.set_meta("salary_maximum_weekly",maximum)
	input.step = 100.0
	input.min_value = snappedf(minimum*rate,100.0)
	input.max_value = snappedf(maximum*rate,100.0)
	_apply_input_weekly(input,weekly,false)
	input.suffix = "€ "+period_label(true)
	input.tooltip_text = CONVENTION + " La saisie est arrondie à l’euro hebdomadaire le plus proche avant confirmation."

static func input_weekly(input: SpinBox) -> int:
	var unit := str(input.get_meta("salary_period",period))
	var minimum := roundi(float(input.get_meta("salary_minimum_weekly",input.min_value/factor(unit))))
	var maximum := roundi(float(input.get_meta("salary_maximum_weekly",input.max_value/factor(unit))))
	if input.has_meta("salary_initial_display") and input.value == float(input.get_meta("salary_initial_display")):
		return clampi(roundi(float(input.get_meta("salary_initial_weekly"))),minimum,maximum)
	# Converted endpoint labels are rounded too; they still denote the exact
	# weekly bounds, rather than 992 or 99992 euros in the monthly convention.
	if input.value <= input.min_value: return minimum
	if input.value >= input.max_value: return maximum
	return clampi(roundi(input.value/factor(unit)),minimum,maximum)

static func set_input_weekly(input: SpinBox, weekly: float) -> void:
	_apply_input_weekly(input,weekly,true)

static func _apply_input_weekly(input: SpinBox, weekly: float, notify: bool) -> void:
	var unit := str(input.get_meta("salary_period",period))
	var rate := factor(unit)
	var source := clampf(weekly,float(input.get_meta("salary_minimum_weekly",input.min_value/rate)),float(input.get_meta("salary_maximum_weekly",input.max_value/rate)))
	input.set_value_no_signal(exact_value(source,unit) if input.get_meta("salary_exact",false) else snappedf(source*rate,100.0))
	# Keep the exact source and actual clamped display together. A copied
	# counteroffer may have the same displayed hundred as the preceding offer.
	input.set_meta("salary_initial_weekly",source)
	input.set_meta("salary_initial_display",input.value)
	if notify: input.value_changed.emit(input.value)
