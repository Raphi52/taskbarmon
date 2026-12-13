## Les recettes et le stock de pièces restent consultables pendant la fabrication.
extends VBoxContainer

signal modification

const Partie := preload("res://scripts/jeu/partie.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const Village := preload("res://scripts/interface/village.gd")
const NOMS := {"brassard": "OBJET_BRASSARD", "panier": "OBJET_PANIER", "casque": "OBJET_CASQUE",
	"gants": "OBJET_GANTS", "tablier": "OBJET_TABLIER", "toque": "OBJET_TOQUE"}

var partie: Partie
var uid := 0
var recette: String
var boutons := {}
var effet := Label.new()
var cout := Label.new()
var fabriquer := Button.new()
var equiper := Button.new()
var retirer := Button.new()
var attente := Label.new()
var objets := Label.new()
var _avancement := ProgressBar.new()
var _piece := 0


func _init(p: Partie) -> void:
	partie = p
	recette = partie.atelier.recettes.keys()[0]
	add_theme_constant_override("separation", 10)
	var grille := GridContainer.new()
	grille.columns = 3
	add_child(grille)
	var groupe := ButtonGroup.new()
	for id: String in partie.atelier.recettes:
		var bouton := Button.new()
		bouton.custom_minimum_size.y = 34
		bouton.toggle_mode = true
		bouton.button_group = groupe
		bouton.size_flags_horizontal = SIZE_EXPAND_FILL
		bouton.add_theme_font_size_override("font_size", 13)
		bouton.add_theme_color_override("font_pressed_color", Style.CONTOUR)
		bouton.pressed.connect(_selectionner.bind(id))
		grille.add_child(bouton)
		boutons[id] = bouton
	for label: Label in [effet, cout]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 13)
		add_child(label)
	var commandes := HBoxContainer.new()
	add_child(commandes)
	for bouton: Button in [fabriquer, equiper, retirer]:
		bouton.size_flags_horizontal = SIZE_EXPAND_FILL
		bouton.add_theme_font_size_override("font_size", 13)
		commandes.add_child(bouton)
	fabriquer.pressed.connect(_commander)
	equiper.pressed.connect(_equiper)
	retirer.pressed.connect(_retirer)
	add_child(objets)
	var fond := PanelContainer.new()
	fond.add_theme_stylebox_override("panel", Style.boite(Color.WHITE, Style.PECHE, 2, 12, 8, 8))
	add_child(fond)
	var progression := VBoxContainer.new()
	fond.add_child(progression)
	_avancement.show_percentage = false
	_avancement.custom_minimum_size.y = 8
	_avancement.add_theme_stylebox_override("background", Style.boite(Style.PECHE, Style.PECHE, 0, 4, 0, 0))
	_avancement.add_theme_stylebox_override("fill", Style.boite(Style.VERT, Style.VERT, 0, 4, 0, 0))
	progression.add_child(_avancement)
	progression.add_child(attente)
	for label: Label in [objets, attente]:
		label.add_theme_font_size_override("font_size", 12)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _selectionner(id: String) -> void:
	recette = id
	actualiser(uid)


func _commander() -> void:
	if partie.fabriquer(recette):
		modification.emit()


func _equiper() -> void:
	if partie.equiper(uid, _piece):
		modification.emit()


func _retirer() -> void:
	if partie.retirer(uid):
		modification.emit()


static func _nom(id: String) -> String:
	return Langues.texte(NOMS[id])


func objet_porte(c: Dictionary) -> String:
	if c.equipement == 0:
		return Langues.texte("ATELIER_SANS")
	return "%s #%d" % [_nom(partie.atelier.pieces[c.equipement]), c.equipement]


func actualiser(id_mon: int) -> void:
	uid = id_mon
	var c := partie.trouver(uid)
	if c.is_empty():
		return
	var atelier := partie.atelier
	var fiche: Dictionary = atelier.recettes[recette]
	var libres := {}
	var utilises := {}
	_piece = 0
	for id: int in atelier.pieces:
		var type: String = atelier.pieces[id]
		var porteur := partie.porteur(id)
		if porteur == 0:
			libres[type] = int(libres.get(type, 0)) + 1
			if type == recette and _piece == 0:
				_piece = id
		elif type == recette:
			utilises[porteur] = true
	for id: String in boutons:
		boutons[id].text = "%s ×%d" % [_nom(id), libres.get(id, 0)]
		boutons[id].set_pressed_no_signal(recette == id)
	var cible := Langues.texte("ATELIER_RECOLTE") if fiche.effet == "recolte" else Village.nom(fiche.effet)
	effet.text = Langues.texte("ATELIER_EFFET", [cible, roundi(100 * float(fiche.bonus)), fiche.secondes])
	var besoins: Array[String] = []
	for nom: String in fiche.cout:
		besoins.append("%s %d/%d" % [Langues.ressource(nom), int(partie.ressources[nom]), fiche.cout[nom]])
	cout.text = Langues.texte("ATELIER_COUT", ["   ·   ".join(besoins)])
	fabriquer.text = Langues.texte("ATELIER_CREER" if atelier.disponible(recette) else "ATELIER_PLEIN")
	fabriquer.disabled = not atelier.disponible(recette) or not partie.peut_payer(fiche.cout)
	equiper.text = Langues.texte("ATELIER_EQUIPER")
	equiper.disabled = c.equipement != 0 or _piece == 0
	retirer.text = Langues.texte("ATELIER_RETIRER")
	retirer.disabled = c.equipement == 0
	objets.text = Langues.texte("ATELIER_STOCK", [_nom(recette), libres.get(recette, 0)])
	if not utilises.is_empty():
		var ids: Array = utilises.keys()
		objets.text += "  ·  " + Langues.texte("ATELIER_PORTEURS", [", ".join(ids.slice(0, 4))])
		if ids.size() > 4:
			objets.text += " +%d" % (ids.size() - 4)
	_avancement.value = 0.0
	attente.text = Langues.texte("ATELIER_FILE", [atelier.file.size(), atelier.capacite])
	if not atelier.file.is_empty():
		var tete: Dictionary = atelier.file[0]
		var secondes := atelier.secondes_restantes()
		_avancement.value = 100.0 * (1.0 - secondes / float(atelier.recettes[tete.recette].secondes))
		var ordre: Array[String] = []
		for commande: Dictionary in atelier.file:
			ordre.append(_nom(commande.recette))
		attente.text += "  ·  " + Village.temps(ceili(secondes)) + "\n" + " → ".join(ordre)
