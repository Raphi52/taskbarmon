## Les recettes et le stock de pièces restent consultables pendant la fabrication.
extends VBoxContainer

signal modification

const Partie := preload("res://scripts/jeu/partie.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const Village := preload("res://scripts/interface/village.gd")
const NOMS := {"brassard": "OBJET_BRASSARD", "panier": "OBJET_PANIER", "casque": "OBJET_CASQUE",
	"gants": "OBJET_GANTS", "tablier": "OBJET_TABLIER", "toque": "OBJET_TOQUE"}

const IMAGES := ["brassard", "casque"]

var partie: Partie
var uid := 0
var recette: String
var boutons := {}
var file := Label.new()
var cout := Label.new()
var equiper := Button.new()
var retirer := Button.new()
var attente := Label.new()
var objets := Label.new()
var _avancement := ProgressBar.new()
var _piece := 0
var _effets := {}
var _commandes := {}
var _autre_effet := Label.new()
var _autre_commande := Button.new()
var fabriquer: Button:
	get: return _commandes.get(recette, _autre_commande)
var effet: Label:
	get: return _effets.get(recette, _autre_effet)


func _init(p: Partie) -> void:
	partie = p
	recette = partie.atelier.recettes.keys()[0]
	add_theme_constant_override("separation", 6)
	var duo := HBoxContainer.new()
	duo.alignment = BoxContainer.ALIGNMENT_CENTER
	duo.size_flags_vertical = SIZE_EXPAND_FILL
	duo.add_theme_constant_override("separation", 82)
	add_child(duo)
	var fond := PanelContainer.new()
	fond.add_theme_stylebox_override("panel", Village.cuir(18, 11))
	add_child(fond)
	var inventaire := VBoxContainer.new()
	inventaire.add_theme_constant_override("separation", 5)
	fond.add_child(inventaire)
	var autres := HBoxContainer.new()
	inventaire.add_child(autres)
	var groupe := ButtonGroup.new()
	for id: String in partie.atelier.recettes:
		var bouton := Button.new()
		bouton.toggle_mode = true
		bouton.button_group = groupe
		bouton.size_flags_horizontal = SIZE_EXPAND_FILL
		bouton.pressed.connect(_selectionner.bind(id))
		boutons[id] = bouton
		if IMAGES.has(id):
			_carte(duo, id, bouton)
		else:
			autres.add_child(bouton)
	var infos := HBoxContainer.new()
	inventaire.add_child(infos)
	infos.add_child(_autre_effet)
	infos.add_child(cout)
	objets.add_theme_constant_override("line_spacing", 0)
	infos.add_child(objets)
	var commandes := HBoxContainer.new()
	inventaire.add_child(commandes)
	for bouton: Button in [_autre_commande, equiper, retirer]:
		bouton.custom_minimum_size.x = 115
		commandes.add_child(bouton)
	_autre_commande.pressed.connect(_commander)
	equiper.pressed.connect(_equiper)
	retirer.pressed.connect(_retirer)
	commandes.add_child(attente)
	for label: Label in [_autre_effet, cout, objets, attente]:
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 13)
		label.add_theme_color_override("font_color", Style.CREME)
	attente.add_theme_color_override("font_color", Style.OR)
	Village.jauge(_avancement)
	inventaire.add_child(_avancement)


func _carte(duo: HBoxContainer, id: String, bouton: Button) -> void:
	var cadre := PanelContainer.new()
	cadre.custom_minimum_size.x = 324
	cadre.add_theme_stylebox_override("panel", Village.cuir(14, 14))
	duo.add_child(cadre)
	var contenu := VBoxContainer.new()
	cadre.add_child(contenu)
	bouton.icon = Style.illustration(id)
	bouton.expand_icon = true
	bouton.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bouton.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	bouton.custom_minimum_size.y = 125
	bouton.size_flags_vertical = SIZE_EXPAND_FILL
	bouton.add_theme_font_size_override("font_size", 22)
	for etat: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var alpha := 0.13 if etat.contains("hover") else 0.0
		var couleur := Style.OR if etat.contains("pressed") else Color.TRANSPARENT
		bouton.add_theme_stylebox_override(etat, Style.boite(Color(Style.OR, alpha), couleur, 1, 8, 0, 3))
		bouton.add_theme_color_override("font_color" if etat == "normal" else "font_" + etat + "_color", Style.OR)
	contenu.add_child(bouton)
	var bonus := Label.new()
	bonus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bonus.add_theme_color_override("font_color", Style.CREME)
	bonus.add_theme_font_override("font", Style.theme().get_font("font", "Button"))
	contenu.add_child(bonus)
	_effets[id] = bonus
	var action := Button.new()
	action.size_flags_horizontal = SIZE_SHRINK_CENTER
	action.custom_minimum_size = Vector2(158, 33)
	action.add_theme_stylebox_override("normal", Style.dore())
	action.pressed.connect(_commander.bind(id))
	contenu.add_child(action)
	_commandes[id] = action


func _selectionner(id: String) -> void:
	recette = id
	actualiser(uid)


func _commander(id := "") -> void:
	if not id.is_empty():
		recette = id
	if partie.fabriquer(recette):
		modification.emit()
	else:
		actualiser(uid)


func _decrire(id: String, bonus: Label, action: Button) -> void:
	var definition: Dictionary = partie.atelier.recettes[id]
	var cible := Langues.texte("ATELIER_RECOLTE") if definition.effet == "recolte" else Village.nom(definition.effet)
	bonus.text = Langues.texte("ATELIER_EFFET", [cible, roundi(100 * float(definition.bonus)), definition.secondes])
	var disponible := partie.atelier.disponible(id)
	action.text = Langues.texte("ATELIER_CREER" if disponible else "ATELIER_PLEIN")
	action.disabled = not disponible or not partie.peut_payer(definition.cout)
	action.tooltip_text = _cout(definition)


func _cout(definition: Dictionary) -> String:
	var besoins: Array[String] = []
	for nom: String in definition.cout:
		besoins.append("%s %d/%d" % [Langues.ressource(nom), int(partie.ressources[nom]), definition.cout[nom]])
	return Langues.texte("ATELIER_COUT", ["   ·   ".join(besoins)])


func _equiper() -> void:
	if partie.equiper(uid, _piece):
		modification.emit()


func _retirer() -> void:
	if partie.retirer(uid, partie.atelier.recettes[recette].emplacement):
		modification.emit()


static func _nom(id: String) -> String:
	return Langues.texte(NOMS[id])


func objet_porte(c: Dictionary) -> String:
	var noms: Array[String] = []
	for id: int in c.equipements.values():
		if id != 0:
			noms.append("%s #%d" % [_nom(partie.atelier.pieces[id]), id])
	return Langues.texte("ATELIER_SANS") if noms.is_empty() else ", ".join(noms)


func actualiser(id_mon: int) -> void:
	uid = id_mon
	var c := partie.trouver(uid)
	if c.is_empty():
		return
	var atelier := partie.atelier
	var fiche: Dictionary = atelier.recettes[recette]
	var libres := {}
	var utilises := {}
	var porteurs := partie.porteurs()
	_piece = 0
	for id: int in atelier.pieces:
		var type: String = atelier.pieces[id]
		var porteur: int = porteurs.get(id, 0)
		if porteur == 0:
			libres[type] = int(libres.get(type, 0)) + 1
			if type == recette and _piece == 0:
				_piece = id
		elif type == recette:
			utilises[porteur] = true
	for id: String in boutons:
		boutons[id].text = "%s ×%d" % [_nom(id), libres.get(id, 0)]
		boutons[id].set_pressed_no_signal(recette == id)
	for id: String in _commandes:
		_decrire(id, _effets[id], _commandes[id])
	_autre_effet.visible = not _commandes.has(recette)
	_autre_commande.visible = _autre_effet.visible
	if _autre_effet.visible:
		_decrire(recette, effet, fabriquer)
	cout.text = _cout(fiche)
	var porte: int = c.equipements[fiche.emplacement]
	equiper.text = Langues.texte("ATELIER_EQUIPER")
	equiper.disabled = porte != 0 or _piece == 0
	retirer.text = Langues.texte("ATELIER_RETIRER")
	retirer.disabled = atelier.pieces.get(porte) != recette
	objets.text = Langues.texte("ATELIER_STOCK", [_nom(recette), libres.get(recette, 0)])
	if not utilises.is_empty():
		var ids: Array = utilises.keys()
		# La troisième colonne partage la ligne avec l'effet des recettes sans dessin.
		objets.text += ("\n" if _autre_effet.visible else "  ·  ") + Langues.texte("ATELIER_PORTEURS", [", ".join(ids.slice(0, 4))])
		if ids.size() > 4:
			objets.text += " +%d" % (ids.size() - 4)
	_avancement.value = 0.0
	file.text = Langues.texte("ATELIER_FILE", [atelier.file.size(), atelier.capacite])
	attente.visible = not atelier.file.is_empty()
	_avancement.visible = attente.visible
	if not atelier.file.is_empty():
		var tete: Dictionary = atelier.file[0]
		var secondes := atelier.secondes_restantes()
		_avancement.value = 100.0 * (1.0 - secondes / float(atelier.recettes[tete.recette].secondes))
		var ordre: Array[String] = []
		for commande: Dictionary in atelier.file:
			ordre.append(_nom(commande.recette))
		attente.text = Village.temps(ceili(secondes)) + "  ·  " + " → ".join(ordre)
