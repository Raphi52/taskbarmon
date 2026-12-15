## Les trois colonnes restent accessibles pendant la fabrication et le changement de Mon.
extends VBoxContainer

signal modification
signal actualisation_demandee

const Partie := preload("res://scripts/jeu/partie.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const Village := preload("res://scripts/interface/village.gd")
const Objets := preload("res://scripts/interface/objets_equipement.gd")

var partie: Partie
var uid := 0
var recette: String
var boutons := {}
var file := Label.new()
var cout := Label.new()
var effet := Label.new()
var objets := Label.new()
var attente := Label.new()
var fabriquer := Button.new()
var equiper := Button.new()
var retirer := Button.new()
var _titres := {}
var _illustration := TextureRect.new()
var _nom := Label.new()
var _detail := Label.new()
var _manque := Label.new()
var _avancement := ProgressBar.new()
var _piece := 0
var _piece_portee := 0


func _init(p: Partie) -> void:
	partie = p
	recette = partie.atelier.recettes.keys()[0]
	add_theme_constant_override("separation", 5)
	var catalogue := HBoxContainer.new()
	catalogue.size_flags_vertical = SIZE_EXPAND_FILL
	catalogue.add_theme_constant_override("separation", 6)
	add_child(catalogue)
	var groupe := ButtonGroup.new()
	for place: String in Partie.Atelier.TENUE_VIDE:
		var colonne := _cadre(catalogue, 7, 9)
		colonne.get_parent().size_flags_horizontal = SIZE_EXPAND_FILL
		var titre := Label.new()
		_titres[place] = titre
		_texte(colonne, titre, 17, Style.OR, true)
		for id: String in partie.atelier.recettes:
			if partie.atelier.recettes[id].emplacement == place:
				_ajouter_recette(colonne, groupe, id)
	_construire_fiche(_cadre(catalogue, 13, 10))
	var bas := _cadre(self, 15, 7)
	bas.get_parent().custom_minimum_size.y = 52
	bas.alignment = BoxContainer.ALIGNMENT_CENTER
	_texte(bas, attente, 14, Style.OR, true)
	Village.jauge(_avancement)
	bas.add_child(_avancement)


func _cadre(parent: Container, x: int, y: int) -> VBoxContainer:
	var cadre := PanelContainer.new()
	cadre.add_theme_stylebox_override("panel", Village.cuir(x, y))
	parent.add_child(cadre)
	var contenu := VBoxContainer.new()
	contenu.add_theme_constant_override("separation", 4)
	cadre.add_child(contenu)
	return contenu


func _texte(parent: Container, texte: Label, taille: int, couleur: Color, gras := false) -> void:
	texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texte.add_theme_constant_override("line_spacing", 0)
	texte.add_theme_font_size_override("font_size", taille)
	texte.add_theme_color_override("font_color", couleur)
	if gras:
		texte.add_theme_font_override("font", Style.theme().get_font("font", "Button"))
	parent.add_child(texte)


func _ajouter_recette(colonne: VBoxContainer, groupe: ButtonGroup, id: String) -> void:
	var bouton := Button.new()
	bouton.toggle_mode = true
	bouton.button_group = groupe
	bouton.icon = Objets.illustration(id)
	bouton.expand_icon = true
	bouton.add_theme_constant_override("icon_max_width", 52)
	bouton.add_theme_font_size_override("font_size", 13)
	bouton.add_theme_constant_override("h_separation", 4)
	bouton.size_flags_vertical = SIZE_EXPAND_FILL
	bouton.add_theme_stylebox_override("normal", Style.boite(Style.CREME, Style.OR, 1, 8, 4, 3))
	bouton.add_theme_stylebox_override("hover", Style.boite(Style.PECHE_SURVOL, Style.OR, 2, 8, 4, 3))
	for etat: String in ["pressed", "hover_pressed"]:
		bouton.add_theme_stylebox_override(etat, Style.dore())
	bouton.add_theme_stylebox_override("focus", Style.boite(Color.TRANSPARENT, Style.FAUVE, 2, 8, 0, 0))
	bouton.pressed.connect(_selectionner.bind(id))
	colonne.add_child(bouton)
	boutons[id] = bouton


func _construire_fiche(fiche: VBoxContainer) -> void:
	# Réserver la largeur du prix et les deux lignes de stock pour que les
	# cibles ne bougent ni à la sélection ni quand une pièce devient libre.
	fiche.get_parent().custom_minimum_size.x = 324
	fiche.add_theme_constant_override("separation", 2)
	_illustration.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_illustration.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_illustration.size_flags_vertical = SIZE_EXPAND_FILL
	_illustration.custom_minimum_size.y = 90
	fiche.add_child(_illustration)
	_texte(fiche, _nom, 21, Style.OR, true)
	_texte(fiche, effet, 13, Style.CREME, true)
	_texte(fiche, _detail, 13, Style.CREME)
	_texte(fiche, cout, 13, Style.OR)
	_texte(fiche, _manque, 13, Style.ROSE.lightened(0.55), true)
	fabriquer.custom_minimum_size.y = 33
	fabriquer.add_theme_stylebox_override("normal", Style.dore())
	fabriquer.pressed.connect(_commander)
	fiche.add_child(fabriquer)
	_texte(fiche, objets, 13, Style.CREME)
	objets.custom_minimum_size.y = 40
	objets.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var actions := HBoxContainer.new()
	fiche.add_child(actions)
	for bouton: Button in [equiper, retirer]:
		bouton.size_flags_horizontal = SIZE_EXPAND_FILL
		actions.add_child(bouton)
	equiper.pressed.connect(_changer_piece.bind(false))
	retirer.pressed.connect(_changer_piece.bind(true))


func _selectionner(id: String) -> void:
	recette = id
	actualiser(uid)


func _commander() -> void:
	if partie.fabriquer(recette):
		modification.emit()
	else:
		actualiser(uid)


func _changer_piece(retrait: bool) -> void:
	var place: String = partie.atelier.recettes[recette].emplacement
	var change := false
	if partie.equipements(uid).get(place) == _piece_portee:
		if retrait:
			change = partie.retirer(uid, place)
		elif partie.atelier.pieces.get(_piece) == recette:
			change = partie.equiper(uid, _piece, _piece_portee != 0)
	if change:
		modification.emit()
	else:
		# La tenue et ses bonus figurent aussi au bas de la fiche. Les relire
		# ensemble sans déclencher de sauvegarde sur un clic refusé.
		actualisation_demandee.emit()


func objet_porte(c: Dictionary) -> String:
	var noms: Array[String] = []
	for id: int in c.equipements.values():
		if id != 0:
			noms.append("%s #%d" % [Objets.nom(partie.atelier.pieces[id]), id])
	return Langues.texte("ATELIER_SANS") if noms.is_empty() else ", ".join(noms)


func actualiser(id_mon: int) -> void:
	uid = id_mon
	var tenue := partie.equipements(uid)
	if tenue.is_empty():
		return
	var fiche: Dictionary = partie.atelier.recettes[recette]
	for place: String in _titres:
		_titres[place].text = Objets.emplacement(place)
	for id: String in boutons:
		var modele: Dictionary = partie.atelier.recettes[id]
		var bouton: Button = boutons[id]
		bouton.text = Objets.nom(id) + "\n" + Objets.bonus(modele, true)
		bouton.tooltip_text = Objets.description(id, modele)
		bouton.set_pressed_no_signal(recette == id)
	_illustration.texture = boutons[recette].icon
	_nom.text = Objets.nom(recette)
	effet.text = Langues.texte("ATELIER_EFFET", [Objets.bonus(fiche), fiche.secondes])
	_detail.text = Objets.detail(recette)
	_actualiser_cout(fiche)
	_actualiser_stock(tenue[fiche.emplacement])
	_actualiser_file()


func _actualiser_cout(fiche: Dictionary) -> void:
	var besoins: Array[String] = []
	var manquants: Array[String] = []
	for id: String in fiche.cout:
		var stock: float = partie.ressources[id]
		var prix := int(fiche.cout[id])
		var disponible := Village.stock(stock).trim_suffix(".00") if stock < prix else str(int(stock))
		besoins.append("%s %s/%d" % [Langues.ressource(id), disponible, prix])
		if stock < prix:
			var manque := Village.stock(prix - stock, true)
			manquants.append("%s %s" % [manque.trim_suffix(".00"), Langues.ressource(id)])
	cout.text = Langues.texte("ATELIER_COUT", ["  ·  ".join(besoins)])
	_manque.visible = not manquants.is_empty()
	if _manque.visible:
		_manque.text = Langues.texte("ATELIER_MANQUE", [" + ".join(manquants)])
	var place := partie.atelier.disponible(recette)
	fabriquer.text = Langues.texte("ATELIER_CREER" if place else "ATELIER_PLEIN")
	Style.desactiver(fabriquer, not place or not partie.peut_payer(fiche.cout))


func _actualiser_stock(porte: int) -> void:
	var porteurs := partie.porteurs()
	var ids: Array[int] = []
	var libres := 0
	_piece = 0
	for id: int in partie.atelier.pieces:
		if partie.atelier.pieces[id] != recette:
			continue
		if porteurs.has(id):
			ids.append(porteurs[id])
		else:
			libres += 1
			if _piece == 0:
				_piece = id
	var meme_piece: bool = partie.atelier.pieces.get(porte) == recette
	_piece_portee = porte
	equiper.text = Langues.texte("ATELIER_REMPLACER" if porte != 0 and not meme_piece else "ATELIER_EQUIPER")
	Style.desactiver(equiper, meme_piece or _piece == 0)
	retirer.text = Langues.texte("ATELIER_RETIRER")
	Style.desactiver(retirer, not meme_piece)
	objets.text = Langues.texte("ATELIER_STOCK", [libres, ids.size()])
	if not ids.is_empty():
		objets.text += "\n" + Langues.texte("ATELIER_PORTEURS", [", ".join(ids.slice(0, 4))])
		if ids.size() > 4:
			objets.text += " +%d" % (ids.size() - 4)


func _actualiser_file() -> void:
	var atelier := partie.atelier
	file.text = Langues.texte("ATELIER_FILE", [atelier.file.size(), atelier.capacite])
	_avancement.visible = not atelier.file.is_empty()
	if atelier.file.is_empty():
		attente.text = Langues.texte("ATELIER_VIDE")
		return
	var secondes := atelier.secondes_restantes()
	var tete: Dictionary = atelier.file[0]
	_avancement.value = 100.0 * (1.0 - secondes / float(atelier.recettes[tete.recette].secondes))
	var ordre: Array[String] = []
	for commande: Dictionary in atelier.file:
		ordre.append(Objets.nom(commande.recette))
	attente.text = Village.temps(ceili(secondes)) + "  ·  " + " → ".join(ordre)
