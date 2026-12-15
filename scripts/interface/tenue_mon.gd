## Trois places sur le portrait. La colonne des renforts accueille le choix en
## cours. Les boutons désignent des numéros de l'atelier, jamais un stock local.
extends Control

signal modification
signal fabrication(uid: int, recette: String)

const Partie := preload("res://scripts/jeu/partie.gd")
const Objets := preload("res://scripts/interface/objets_equipement.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")
const Carnet := preload("res://scripts/interface/carnet_voyage.gd")
const Village := preload("res://scripts/interface/village.gd")

const PAR_PAGE := 4
const SLOTS := {
	"main": {"cadre": Rect2(1, 3, 113, 80), "exemple": "maillet", "ancre": Vector2(867, 202)},
	"corps": {"cadre": Rect2(119, 3, 83, 80), "exemple": "plastron", "ancre": Vector2(1099, 202)},
	"tete": {"cadre": Rect2(207, 3, 80, 80), "exemple": "casque", "ancre": Vector2(1099, 82)},
}

var partie: Partie
var zone_objets := Control.new()
var emplacements := {}
var apercu := {}
var choix := Control.new()
var lignes: Array[Button] = []
var retour: Button
var action: Button
var fabriquer: Button
var avant: Button
var apres: Button
var comparaison: Label
var place := ""
var _titre: Label
var _pages: Label
var _effet: Label
var _uid := 0
var _role := ""
var _porte := 0
var _selection := {}
var _apres_fabrication := 0
var _page := 0


func _init(p: Partie) -> void:
	partie = p
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(1176, 541)
	zone_objets.name = "Objets"
	zone_objets.position = Vector2(866, 306)
	zone_objets.size = Vector2(288, 86)
	add_child(zone_objets)
	for cle: String in SLOTS:
		var b := _bouton(zone_objets, SLOTS[cle].cadre, _ouvrir.bind(cle), 12)
		b.name = cle
		b.toggle_mode = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 44)
		var plus := Label.new()
		plus.text = "+"
		plus.position = Vector2(b.size.x - 20, 4)
		plus.size = Vector2(17, 18)
		plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plus.mouse_filter = MOUSE_FILTER_IGNORE
		plus.add_theme_stylebox_override("normal", Style.boite(Style.OR, Style.FAUVE, 1, 10, 0, 0))
		plus.add_theme_font_size_override("font_size", 13)
		b.add_child(plus)
		emplacements[cle] = b
		# Les sprites peints incluent déjà oreilles, couvre-chefs et accessoires.
		# Réserver deux côtés au lieu de recouvrir les yeux ou les oreilles.
		var medaillon := TextureRect.new()
		medaillon.mouse_filter = MOUSE_FILTER_IGNORE
		medaillon.position = SLOTS[cle].ancre
		medaillon.size = Vector2(54, 54)
		medaillon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		medaillon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		add_child(medaillon)
		apercu[cle] = medaillon
	choix.hide()
	choix.position = Vector2(12, 10)
	choix.size = Vector2(308, 521)
	add_child(choix)
	retour = _bouton(choix, Rect2(12, 12, 96, 35), fermer, 14)
	_titre = _texte(Rect2(110, 10, 186, 39), 18, Style.OR)
	for i: int in PAR_PAGE:
		var b := _bouton(choix, Rect2(12, 52 + i * 55, 284, 51), _choisir.bind(i), 14)
		b.toggle_mode = true
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 48)
		lignes.append(b)
	avant = _bouton(choix, Rect2(12, 272, 49, 35), _feuilleter.bind(-1), 18)
	avant.text = "←"
	_pages = _texte(Rect2(62, 272, 184, 35), 13, Style.CREME)
	apres = _bouton(choix, Rect2(247, 272, 49, 35), _feuilleter.bind(1), 18)
	apres.text = "→"
	_effet = _texte(Rect2(9, 309, 290, 26), 15, Style.OR)
	# Cinq aptitudes peuvent varier ensemble (maillet → panier).
	comparaison = _texte(Rect2(10, 336, 288, 127), 13, Style.CREME)
	comparaison.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	action = _bouton(choix, Rect2(12, 466, 138, 42), _appliquer, 15, Style.VERT)
	fabriquer = _bouton(choix, Rect2(156, 466, 140, 42), _fabriquer, 15, Style.OR)


func _bouton(parent: Control, cadre: Rect2, rappel: Callable, taille: int, fond := Style.CREME) -> Button:
	var b := Button.new()
	b.position = cadre.position
	b.size = cadre.size
	Carnet.rendre_accessible(b)
	b.add_theme_font_size_override("font_size", taille)
	b.add_theme_stylebox_override("normal", Style.boite(fond, Style.FAUVE, 2, 12, 3, 1))
	b.add_theme_stylebox_override("hover", Style.boite(Style.PECHE_SURVOL, Style.OR, 2, 12, 3, 1))
	for etat: String in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(etat, Style.boite(Style.OR, Style.ORANGE, 3, 12, 3, 1))
	b.pressed.connect(rappel)
	parent.add_child(b)
	return b


func _texte(cadre: Rect2, taille: int, couleur: Color) -> Label:
	var l := Label.new()
	l.position = cadre.position
	l.size = cadre.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", Style.theme().get_font("font", "Button"))
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_constant_override("line_spacing", 0)
	l.add_theme_color_override("font_color", couleur)
	choix.add_child(l)
	return l


func _draw() -> void:
	for image: TextureRect in apercu.values():
		if image.visible:
			var centre := image.position + image.size * 0.5
			Lisse.cercle(self, centre, 28, Style.OR)
			Lisse.cercle(self, centre, 26, Style.CREME)


func _ouvrir(cle: String) -> void:
	if place == cle:
		fermer()
		return
	place = cle
	_selection = {}
	_apres_fabrication = 0
	choix.show()
	actualiser(_uid, _role)
	cibler_selection()


func fermer() -> void:
	if place != "" and zone_objets.is_visible_in_tree():
		emplacements[place].grab_focus()
	place = ""
	choix.hide()
	_selection = {}
	for b: Button in emplacements.values():
		b.set_pressed_no_signal(false)


func cibler_selection() -> void:
	for b: Button in lignes:
		if b.visible and b.button_pressed:
			b.grab_focus()
			return


func actualiser(uid: int, role: String) -> void:
	if _uid != uid:
		_selection = {}
		_apres_fabrication = 0
	_uid = uid
	_role = role
	var mon := partie.trouver(uid)
	zone_objets.visible = not mon.is_empty()
	if mon.is_empty():
		fermer()
		hide()
		return
	show()
	for cle: String in SLOTS:
		var id: int = mon.equipements[cle]
		var modele: String = partie.atelier.pieces.get(id, SLOTS[cle].exemple)
		var b: Button = emplacements[cle]
		b.text = Objets.emplacement(cle)
		b.icon = Objets.illustration(modele)
		var plus := b.get_child(0) as Label
		if plus.visible != (id == 0) or not b.has_theme_color_override("icon_normal_color"):
			plus.visible = id == 0
			var teinte := Color(1, 1, 1, 0.42 if id == 0 else 1.0)
			for couleur: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color"]:
				b.add_theme_color_override(couleur, teinte)
		b.set_pressed_no_signal(place == cle)
		var objet := Langues.texte("TENUE_VIDE") if id == 0 else "%s #%d" % [Objets.nom(modele), id]
		b.accessibility_name = b.text + " · " + objet
		b.tooltip_text = b.accessibility_name
		var image: TextureRect = apercu[cle]
		image.texture = b.icon if id != 0 else null
		if image.visible != (id != 0):
			image.visible = id != 0
			queue_redraw()
	if place != "":
		_porte = mon.equipements[place]
		_actualiser_choix(mon)


## Portée ici, disponibles, portées ailleurs, puis les modèles à fabriquer.
## Une nouvelle pièce remplace la ligne de sa recette sans perdre la sélection.
func _options() -> Array[Dictionary]:
	var porteurs := partie.porteurs()
	var presents := {}
	var options: Array[Dictionary] = []
	var prises: Array[Dictionary] = []
	for id: int in partie.atelier.pieces:
		if partie.atelier.emplacement(id) != place:
			continue
		var recette: String = partie.atelier.pieces[id]
		presents[recette] = true
		var ligne := {"id": id, "recette": recette, "porteur": porteurs.get(id, 0)}
		if id == _porte:
			options.push_front(ligne)
		elif ligne.porteur == 0:
			options.append(ligne)
		else:
			prises.append(ligne)
	options.append_array(prises)
	for recette: String in partie.atelier.recettes:
		if partie.atelier.recettes[recette].emplacement == place and not presents.has(recette):
			options.append({"id": 0, "recette": recette, "porteur": 0})
	return options


func _choisir(i: int) -> void:
	_apres_fabrication = 0
	_selection = lignes[i].get_meta("piece")
	actualiser(_uid, _role)


func _feuilleter(pas: int) -> void:
	var options := _options()
	var index := (_page + pas) * PAR_PAGE
	if index >= 0 and index < options.size():
		_apres_fabrication = 0
		_selection = options[index]
	actualiser(_uid, _role)
	cibler_selection()


func _etat(option: Dictionary) -> String:
	if option.id == 0:
		return Langues.texte("TENUE_CREER")
	if option.porteur == 0:
		return Langues.texte("TENUE_LIBRE")
	var c := partie.fiche(option.porteur)
	var nom := Langues.nom_espece(partie.especes[c.espece], c.stade)
	return Langues.texte("TENUE_PORTE", ["%s #%d" % [nom, c.uid]])


func _actualiser_choix(mon: Dictionary) -> void:
	retour.text = Langues.texte("CARNET_RETOUR")
	_titre.text = Objets.emplacement(place)
	var options := _options()
	var index := 0
	if not _selection.is_empty():
		for i: int in options.size():
			var o := options[i]
			if _apres_fabrication > 0 and o.id > _apres_fabrication and o.recette == _selection.recette and o.porteur in [0, _uid]:
				index = i
				_apres_fabrication = 0
				break
			if o.recette == _selection.recette and (_selection.id == 0 or o.id == _selection.id):
				index = i
				if _apres_fabrication == 0:
					break
	_selection = options[index]
	_page = floori(float(index) / PAR_PAGE)
	var pages := ceili(float(options.size()) / PAR_PAGE)
	avant.visible = pages > 1
	apres.visible = pages > 1
	Style.desactiver(avant, _page == 0)
	Style.desactiver(apres, _page == pages - 1)
	if pages > 1:
		_pages.text = "%d / %d" % [_page + 1, pages]
	else:
		var libres := 0
		var portes := 0
		for o: Dictionary in options:
			if o.porteur != 0:
				portes += 1
			elif o.id != 0:
				libres += 1
		_pages.text = Langues.texte("ATELIER_STOCK", [libres, portes])
	_pages.size.x = 184 if pages > 1 else 284
	_pages.position.x = 62 if pages > 1 else 12
	for i: int in lignes.size():
		var b := lignes[i]
		var rang := _page * PAR_PAGE + i
		b.visible = rang < options.size()
		if not b.visible:
			continue
		var o := options[rang]
		b.set_meta("piece", o)
		b.icon = Objets.illustration(o.recette)
		var numero := " #%d" % o.id if o.id != 0 else ""
		b.text = Objets.nom(o.recette) + numero + "\n" + _etat(o)
		b.tooltip_text = Objets.description(o.recette, partie.atelier.recettes[o.recette])
		b.set_pressed_no_signal(rang == index)
	_actualiser_effet(mon)


func _actualiser_effet(mon: Dictionary) -> void:
	var retire: bool = _selection.porteur == _uid
	var cle := "ATELIER_REMPLACER" if _porte != 0 else "ATELIER_EQUIPER"
	action.text = Langues.texte("ATELIER_RETIRER" if retire else cle)
	Style.desactiver(action, _selection.id == 0 or (_selection.porteur != 0 and not retire))
	fabriquer.text = Langues.texte("ATELIER_CREER") + " →"
	var modele: Dictionary = partie.atelier.recettes[_selection.recette]
	_effet.text = Objets.bonus(modele)
	var lignes_effet: PackedStringArray = []
	if _selection.id == 0:
		var actuel := Langues.texte("TENUE_VIDE")
		if _porte != 0:
			actuel = Objets.bonus(partie.atelier.recettes[partie.atelier.pieces[_porte]])
		lignes_effet.append(actuel + " → " + Objets.bonus(modele, true))
		lignes_effet.append(Objets.detail(_selection.recette))
	else:
		# Calcul du jeu, avec la priorité du brouillon et les deux autres pièces.
		var essai := mon.duplicate()
		essai.equipements = partie.equipements(_uid)
		essai.equipements[place] = 0 if retire else _selection.id
		var source := partie.forces_aventure(mon, _role)
		var cible := partie.forces_aventure(essai, _role)
		lignes_effet.append(Langues.texte("TENUE_AVANT_APRES", [action.text]))
		for stat: String in source:
			# Deux exemplaires identiques doivent aussi montrer la valeur conservée.
			var recolte: bool = modele.effet == Partie.Aventure.RECOLTE and stat != Partie.Aventure.COMBAT
			if stat == modele.effet or recolte or not is_equal_approx(source[stat], cible[stat]):
				lignes_effet.append("%s   %.1f → %.1f" % [Village.nom(stat), source[stat], cible[stat]])
	comparaison.text = "\n".join(lignes_effet)


func _appliquer() -> void:
	var piece: int = _selection.id
	# Une fabrication ou une mise à jour Steam peut intervenir entre deux gestes.
	# Ne jamais transformer un retrait en remplacement ni retirer le nouvel objet.
	var valide: bool = partie.equipements(_uid).get(place) == _porte and partie.atelier.pieces.get(piece) == _selection.recette
	var change := false
	if valide and _porte == piece:
		change = partie.retirer(_uid, place)
	elif valide and _selection.porteur == 0:
		change = partie.equiper(_uid, piece, _porte != 0)
	if change:
		modification.emit()
	else:
		actualiser(_uid, _role)
	if visible and place != "":
		emplacements[place].grab_focus()


func _fabriquer() -> void:
	if not partie.trouver(_uid).is_empty():
		# La pièce consultée peut appartenir à un autre Mon. Attendre la
		# nouvelle commande sans changer de sélection si le joueur revient sans achat.
		if _selection.porteur not in [0, _uid]:
			_apres_fabrication = partie.atelier.pieces.keys().max()
			for commande: Dictionary in partie.atelier.file:
				_apres_fabrication = maxi(_apres_fabrication, commande.id)
		fabrication.emit(_uid, _selection.recette)
