## Les cibles acceptent le même UID par clic ou glisser-déposer. Les quatre
## rendements montrent aussi ce que perd le poste de départ.
extends VBoxContainer

signal modification

const Partie := preload("res://scripts/jeu/partie.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const Portrait := preload("res://scripts/jeu/creature_jeu.gd")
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
var tout_auto := Button.new()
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


## Éléments communs aux trois pages métier.
static func cuir(x: int, y: int) -> StyleBoxTexture:
	var fond := Style.cuir().duplicate() as StyleBoxTexture
	fond.content_margin_left = x
	fond.content_margin_right = x
	fond.content_margin_top = y
	fond.content_margin_bottom = y
	return fond


static func portrait(p: Partie, dessin: Portrait, c: Dictionary, taille: float, inverse := false) -> void:
	dessin.visible = not c.is_empty()
	if not dessin.visible:
		return
	var stade := int(c.get("stade", 1))
	var variante := int(c.get("variante", 0))
	if dessin.uid != c.uid or dessin.espece_id != c.espece or dessin.stade != stade or dessin.variante != variante:
		var espece: Dictionary = p.especes[c.espece]
		dessin.configurer(espece, c, p.decalage_teinte(espece, variante))
	dessin.scale = Vector2(-1 if inverse else 1, 1) * taille / Portrait.HAUTEUR_IMAGE


static func jauge(barre: ProgressBar) -> void:
	barre.show_percentage = false
	barre.custom_minimum_size.y = 11
	barre.add_theme_stylebox_override("background", Style.boite(Style.NUIT, Style.OR, 1, 6, 0, 0))
	barre.add_theme_stylebox_override("fill", Style.boite(Style.VERT, Style.NUIT, 1, 6, 0, 0))


func _init(p: Partie) -> void:
	partie = p
	add_theme_constant_override("separation", 4)
	tout_auto.pressed.connect(_automatique)
	var batiments := HBoxContainer.new()
	batiments.size_flags_vertical = SIZE_EXPAND_FILL
	batiments.add_theme_constant_override("separation", 12)
	add_child(batiments)
	for poste: Dictionary in p.postes():
		_batiment(batiments, poste.id)
	var fond := PanelContainer.new()
	fond.add_theme_stylebox_override("panel", cuir(16, 9))
	add_child(fond)
	var bas := VBoxContainer.new()
	fond.add_child(bas)
	var commandes := HBoxContainer.new()
	bas.add_child(commandes)
	for role: String in ["aventure", "reserve", "auto"]:
		commandes.add_child(_cible(role))
	parcours.custom_minimum_size.x = 434
	parcours.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parcours.add_theme_color_override("font_color", Style.OR)
	commandes.add_child(parcours)
	var conseils := HBoxContainer.new()
	bas.add_child(conseils)
	for texte: Label in [aide, _effet]:
		texte.size_flags_horizontal = SIZE_EXPAND_FILL
		texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		texte.add_theme_font_size_override("font_size", 13)
		conseils.add_child(texte)
	_effet.hide()
	_effet.add_theme_font_override("font", Style.theme().get_font("font", "Button"))
	_effet.add_theme_color_override("font_color", Style.VERT.lightened(0.4))


func _batiment(rangee: HBoxContainer, id: String) -> void:
	var colonne := VBoxContainer.new()
	colonne.size_flags_horizontal = SIZE_EXPAND_FILL
	colonne.add_theme_constant_override("separation", 0)
	rangee.add_child(colonne)
	# Le bâtiment entier reçoit le dépôt, ouvriers et enseigne compris.
	var bouton := _cible(id)
	bouton.icon = Style.illustration(id)
	bouton.expand_icon = true
	bouton.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bouton.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	bouton.add_theme_font_size_override("font_size", 22)
	bouton.add_theme_constant_override("h_separation", 7)
	var decale := colonne.get_index() % 2 == 0
	var vide := StyleBoxEmpty.new()
	vide.content_margin_top = 12 if decale else 0
	vide.content_margin_bottom = 7
	for etat: String in ["normal", "hover", "pressed"]:
		bouton.add_theme_stylebox_override(etat, vide)
	bouton.add_theme_color_override("font_color", Style.CREME)
	bouton.add_theme_color_override("font_focus_color", Style.CREME)
	bouton.add_theme_color_override("font_hover_color", Style.OR)
	bouton.add_theme_color_override("font_pressed_color", Style.ORANGE)
	bouton.custom_minimum_size.y = 182 if decale else 170
	bouton.size_flags_vertical = SIZE_EXPAND_FILL
	colonne.add_child(bouton)
	var plaque := Panel.new()
	plaque.mouse_filter = MOUSE_FILTER_IGNORE
	plaque.show_behind_parent = true
	plaque.add_theme_stylebox_override("panel", Style.cuir())
	bouton.add_child(plaque)
	plaque.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	plaque.offset_left = 14
	plaque.offset_right = -14
	plaque.offset_top = -43
	var equipe := Node2D.new()
	bouton.add_child(equipe)
	var taux := Label.new()
	taux.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	taux.size_flags_horizontal = SIZE_SHRINK_CENTER
	taux.custom_minimum_size.x = 154
	taux.add_theme_stylebox_override("normal", cuir(10, 4))
	taux.add_theme_font_override("font", Style.theme().get_font("font", "Button"))
	taux.add_theme_font_size_override("font_size", 16)
	colonne.add_child(taux)
	var etat := Label.new()
	etat.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	etat.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	etat.custom_minimum_size.y = 42 if decale else 54
	etat.add_theme_constant_override("line_spacing", 0)
	etat.add_theme_font_size_override("font_size", 13)
	etat.add_theme_color_override("font_color", Style.CREME)
	etat.add_theme_stylebox_override("normal", Style.boite(Color(Style.CONTOUR, 0.94), Style.OR, 1, 8, 3, 1))
	colonne.add_child(etat)
	var hausse := Button.new()
	hausse.custom_minimum_size.y = 44
	hausse.add_theme_font_size_override("font_size", 14)
	hausse.pressed.connect(_ameliorer.bind(id))
	colonne.add_child(hausse)
	lignes[id] = {"taux": taux, "etat": etat, "hausse": hausse, "equipe": equipe}
	bouton.resized.connect(_placer_ouvriers.bind(id))


func _placer_ouvriers(id: String) -> void:
	var equipe: Node2D = lignes[id].equipe
	var cible: Button = cibles[id]
	var nombre := equipe.get_child_count()
	var taille := minf(110.0, (cible.size.x - 12) / maxf(1, 0.8 * nombre + 0.2))
	for i: int in nombre:
		var dessin := equipe.get_child(i) as Portrait
		dessin.position = Vector2(cible.size.x - taille * (0.5 + 0.8 * i) - 6, cible.size.y - 44)
		dessin.scale = Vector2.ONE * taille / Portrait.HAUTEUR_IMAGE


func _ouvriers(id: String, affectes: Array[Dictionary]) -> void:
	var equipe: Node2D = lignes[id].equipe
	while equipe.get_child_count() > affectes.size():
		equipe.get_child(-1).free()
	for i: int in affectes.size():
		if i >= equipe.get_child_count():
			var dessin := Portrait.new()
			dessin.process_mode = PROCESS_MODE_DISABLED
			equipe.add_child(dessin)
		portrait(partie, equipe.get_child(i), affectes[i], Portrait.HAUTEUR_IMAGE)
	_placer_ouvriers(id)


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
	tout_auto.text = Langues.texte("VILLAGE_AUTO")
	tout_auto.tooltip_text = Langues.texte("VILLAGE_AUTO_AIDE")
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
	aide.add_theme_color_override("font_color", Style.CREME if refus == "" else Style.ROSE.lightened(0.55))
	for poste: Dictionary in partie.postes():
		var id: String = poste.id
		var village := partie.village
		var affectes: Array[Dictionary] = []
		for c: Dictionary in partie.creatures:
			if c.poste == id:
				affectes.append(c)
		_ouvriers(id, affectes)
		var niveau := Langues.texte("FICHE_NIVEAU", [village.niveaux[id]])
		cibles[id].text = nom(id)
		cibles[id].tooltip_text = Langues.texte("VILLAGE_BOSS", [roundi(village.bonus_boss(id) * 100)])
		var ressource := Langues.ressource(poste.ressource)
		var gain := "%.2f" % float(taux[id])
		var difference: float = apres[id] - taux[id]
		if not is_zero_approx(difference):
			gain += " → %.2f" % float(apres[id])
		var label: Label = lignes[id].taux
		label.text = Langues.texte("VILLAGE_TAUX", [gain])
		label.add_theme_color_override("font_color", Style.OR if is_zero_approx(difference) else
			(Style.VERT.lightened(0.4) if difference > 0 else Style.ROSE.lightened(0.55)))
		lignes[id].etat.text = "%d/%d  ·  %s  +%d%%\n%s · %s" % [affectes.size(), village.places(id),
			niveau, roundi(village.bonus(id) * 100), ressource, stock(partie.ressources[poste.ressource])]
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
		Style.desactiver(hausse, offre.is_empty() or not partie.peut_payer(offre.cout))
		if offre.is_empty():
			hausse.text = Langues.texte("VILLAGE_MAX")
		else:
			var cout: int = offre.cout[poste.ressource]
			hausse.text = "%s\n%s" % [Langues.texte("VILLAGE_AMELIORER", [offre.places, roundi(offre.bonus * 100)]),
				Langues.texte("EXP_PRIX", [cout, ressource]) if not hausse.disabled else
				"%s / %d %s" % [stock(partie.ressources[poste.ressource]), cout, ressource]]


static func benefice(places: int, apres: int, bonus: int, futur: int) -> String:
	return Langues.texte("EXP_BENEFICE", [places, apres, bonus, futur])
