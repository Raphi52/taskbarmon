## Les cibles acceptent le même UID par clic ou glisser-déposer. Les quatre
## rendements montrent aussi ce que perd le poste de départ.
extends VBoxContainer

signal modification

const Partie := preload("res://scripts/jeu/partie.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const NOMS := {"mine": "BATIMENT_MINE", "ferme": "BATIMENT_FERME", "atelier": "BATIMENT_ATELIER",
	"cuisine": "BATIMENT_CUISINE", "combat": "FICHE_COMBAT"}
const REFUS := {"dernier": "VILLAGE_DERNIER", "plein": "VILLAGE_PLEIN", "trio": "VILLAGE_TRIO",
	"travail": "VILLAGE_TRAVAIL", "inconnu": "VILLAGE_GUIDE", "nurserie": "NUR_RESERVE"}

var partie: Partie
var uid := 0
var cibles := {}
var lignes := {}
var parcours := Label.new()
var aide := Label.new()
var _survol := ""
var _auto := Button.new()
var objectif := ""
var _effet := Label.new()
var _dernier_achat := ""
var _achat: Array[int] = []


static func nom(cle: String) -> String:
	return Langues.texte(NOMS[cle])


static func temps(duree: int) -> String:
	return Langues.texte("VILLAGE_REPLI") if duree < 0 else Langues.texte("VILLAGE_TEMPS", [duree])


## Tronquer les fractions évite d'annoncer un achat possible à 3,999 minerai sur 4.
static func stock(quantite: float) -> String:
	return "%.2f" % (floorf(quantite * 100.0) / 100.0)


func _init(p: Partie) -> void:
	partie = p
	add_theme_constant_override("separation", 5)
	var commandes := HBoxContainer.new()
	add_child(commandes)
	for role: String in ["aventure", "reserve", "auto"]:
		commandes.add_child(_cible(role))
	_auto.pressed.connect(_automatique)
	commandes.add_child(_auto)
	parcours.add_theme_font_size_override("font_size", 13)
	parcours.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(parcours)
	for poste: Dictionary in p.postes():
		var id: String = poste.id
		var ligne := HBoxContainer.new()
		add_child(ligne)
		var bouton := _cible(id)
		bouton.custom_minimum_size = Vector2(148, 58)
		bouton.size_flags_horizontal = SIZE_FILL
		ligne.add_child(bouton)
		var taux := Label.new()
		taux.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		taux.size_flags_horizontal = SIZE_EXPAND_FILL
		taux.add_theme_font_size_override("font_size", 14)
		taux.add_theme_constant_override("line_spacing", 0)
		ligne.add_child(taux)
		var hausse := Button.new()
		hausse.add_theme_font_size_override("font_size", 14)
		hausse.custom_minimum_size.x = 176
		hausse.pressed.connect(_ameliorer.bind(id))
		ligne.add_child(hausse)
		lignes[id] = {"taux": taux, "hausse": hausse}
	aide.add_theme_font_size_override("font_size", 12)
	aide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(aide)
	_effet.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_effet.hide()
	_effet.add_theme_font_override("font", Style.theme().get_font("font", "Button"))
	_effet.add_theme_color_override("font_color", Style.VERT.darkened(0.52))
	add_child(_effet)


func _cible(role: String) -> Button:
	var bouton := Button.new()
	bouton.name = role
	bouton.add_theme_font_size_override("font_size", 13)
	bouton.size_flags_horizontal = SIZE_EXPAND_FILL
	bouton.pressed.connect(_deplacer.bind(role))
	bouton.mouse_entered.connect(_previsualiser.bind(role))
	bouton.mouse_exited.connect(_sortir.bind(role))
	bouton.set_drag_forwarding(Callable(), _accepter, _deposer.bind(role))
	cibles[role] = bouton
	return bouton


func _previsualiser(role: String) -> void:
	_survol = role
	actualiser(uid)


func _sortir(role: String) -> void:
	if _survol == role:
		_previsualiser("")


func _accepter(_point: Vector2, donnees: Variant) -> bool:
	return donnees is int and donnees == uid and not partie.trouver(uid).is_empty()


func _deposer(point: Vector2, donnees: Variant, role: String) -> void:
	if _accepter(point, donnees):
		_deplacer(role)


func _deplacer(role: String) -> void:
	if partie.deplacer(uid, role):
		modification.emit()
	else:
		_previsualiser(role)


func _ameliorer(id: String) -> void:
	var v := partie.village
	var places := v.places(id)
	var bonus := roundi(v.bonus(id) * 100)
	if partie.ameliorer(id):
		objectif = id
		_dernier_achat = id
		_achat = [places, v.places(id), bonus, roundi(v.bonus(id) * 100)]
		modification.emit()


func _automatique() -> void:
	partie.automatique()
	modification.emit()


func actualiser(id_mon: int) -> void:
	uid = id_mon
	if partie.trouver(uid).is_empty():
		return
	cibles.aventure.text = "%s %d/%d" % [Langues.texte("ROLE_AVENTURE"), partie.aventuriers.size(), Partie.Aventure.MAX_AVENTURIERS]
	cibles.reserve.text = Langues.texte("ROLE_RESERVE")
	cibles.auto.text = Langues.texte("ROLE_AUTO")
	_auto.text = Langues.texte("VILLAGE_AUTO")
	_auto.tooltip_text = Langues.texte("VILLAGE_AUTO_AIDE")
	var taux := partie.revenus()
	var duree := partie.duree_parcours()
	var projet := partie.prevoir(uid, _survol) if _survol != "" else {}
	var refus: String = projet.get("refus", "")
	var apres: Dictionary = projet.get("revenus", taux)
	var estimation := temps(duree)
	if projet.get("duree", duree) != duree:
		estimation += " → " + temps(projet.duree)
	parcours.text = Langues.texte("VILLAGE_PARCOURS", [partie.aventure.niveau, estimation])
	parcours.tooltip_text = Langues.texte("VILLAGE_ESTIMATION")
	aide.text = Langues.texte(REFUS[refus] if refus != "" else "VILLAGE_GUIDE")
	if refus == "" and partie.creatures.size() == partie.aventuriers.size():
		aide.text = Langues.texte("EXP_TOUS")
	_effet.visible = not objectif.is_empty()
	if _effet.visible:
		_effet.text = Langues.texte("EXP_OBJECTIF", [nom(objectif)])
		if _dernier_achat == objectif:
			_effet.text = "%s · %s" % [nom(objectif), benefice(_achat[0], _achat[1], _achat[2], _achat[3])]
	aide.add_theme_color_override("font_color", Style.CONTOUR if refus == "" else Style.ROSE.darkened(0.35))
	for poste: Dictionary in partie.postes():
		var id: String = poste.id
		var village := partie.village
		var occupes := 0
		for c: Dictionary in partie.creatures:
			if c.poste == id:
				occupes += 1
		var niveau := Langues.texte("FICHE_NIVEAU", [village.niveaux[id]])
		cibles[id].text = "%s  %d/%d\n%s  +%d%%" % [nom(id), occupes, village.places(id), niveau, roundi(village.bonus(id) * 100)]
		cibles[id].tooltip_text = Langues.texte("VILLAGE_BOSS", [roundi(village.bonus_boss(id) * 100)])
		var ressource := Langues.ressource(poste.ressource)
		var gain := "%.2f" % float(taux[id])
		var difference: float = apres[id] - taux[id]
		if not is_zero_approx(difference):
			gain += " → %.2f" % float(apres[id])
		var label: Label = lignes[id].taux
		label.text = "%s · %s\n%s" % [ressource, stock(partie.ressources[poste.ressource]), Langues.texte("VILLAGE_TAUX", [gain])]
		label.add_theme_color_override("font_color", Style.CONTOUR if is_zero_approx(difference) else
			(Style.VERT.darkened(0.45) if difference > 0 else Style.ROSE.darkened(0.35)))
		var offre := village.amelioration(id)
		var hausse: Button = lignes[id].hausse
		var suivi := objectif == id
		if suivi:
			hausse.add_theme_stylebox_override("normal", Style.boite(Style.VERT.lightened(0.55), Style.CONTOUR, 2, 12, 8, 3))
			hausse.add_theme_stylebox_override("disabled", Style.boite(Style.PECHE, Style.ORANGE, 2, 12, 8, 3))
		else:
			hausse.remove_theme_stylebox_override("normal")
			hausse.remove_theme_stylebox_override("disabled")
		hausse.add_theme_color_override("font_disabled_color", Style.CONTOUR.lightened(0.2))
		hausse.disabled = offre.is_empty() or not partie.peut_payer(offre.cout)
		if offre.is_empty():
			hausse.text = Langues.texte("VILLAGE_MAX")
		else:
			var cout: int = offre.cout[poste.ressource]
			hausse.text = "%s\n%s" % [Langues.texte("VILLAGE_AMELIORER", [offre.places, roundi(offre.bonus * 100)]),
				Langues.texte("EXP_PRIX", [cout, ressource]) if not hausse.disabled else
				"%s / %d %s" % [stock(partie.ressources[poste.ressource]), cout, ressource]]


static func benefice(places: int, apres: int, bonus: int, futur: int) -> String:
	return Langues.texte("EXP_BENEFICE", [places, apres, bonus, futur])
