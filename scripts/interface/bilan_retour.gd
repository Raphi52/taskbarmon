## Le reçu garde les variations de la reprise. Seule la proposition du bas suit le stock en direct.
extends Panel

const Partie := preload("res://scripts/jeu/partie.gd")
const Style := preload("res://scripts/interface/style.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Village := preload("res://scripts/interface/village.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")

## Même grille que les quatre postes de Ressources.
const MARGE := 27
const LARGEUR := 273
const ECART := 10
const PAS := LARGEUR + ECART

var poste := ""
var action := Button.new()
var _partie: Partie
var _bilan: Dictionary
var _titre: Label
var _duree: Label
var _naissances: Label
var _ressources := {}
var _variations := {}
var _legende: Label
var _conseil: Label


func _init(partie: Partie, bilan: Dictionary) -> void:
	_partie = partie
	_bilan = bilan
	position = Vector2(MARGE, 337)
	size = Vector2(PAS * partie.postes().size() - ECART, 188)
	add_theme_stylebox_override("panel", Style.boite(Style.CREME, Style.CONTOUR, 3, 14, 0, 0))
	_titre = _texte(Rect2(24, 7, 345, 43), 25, HORIZONTAL_ALIGNMENT_LEFT)
	_duree = _texte(Rect2(369, 7, 456, 43), 19)
	_naissances = _texte(Rect2(825, 7, 273, 43), 19, HORIZONTAL_ALIGNMENT_RIGHT)

	# Sous chaque stock, sa variation nette sur le papier.
	var chiffres := Style.police("Segoe UI")
	var x := 0
	for lieu: Dictionary in partie.postes():
		var id: String = lieu.ressource
		_ressources[id] = _texte(Rect2(x, 56, LARGEUR, 27), 17)
		var variation := _texte(Rect2(x, 78, LARGEUR, 41), 27)
		variation.add_theme_font_override("font", chiffres)
		var net: float = bilan.gains[id]
		var couleur := Style.GRIS_DOUX
		if net > 0:
			couleur = Style.VERT.darkened(0.52)
		elif net < 0:
			couleur = Style.ROSE.darkened(0.28)
		variation.text = _variation(net)
		variation.add_theme_color_override("font_color", couleur)
		_variations[id] = variation
		x += PAS

	_legende = _texte(Rect2(24, 130, 475, 44), 16, HORIZONTAL_ALIGNMENT_LEFT)
	_legende.add_theme_color_override("font_color", Style.GRIS_DOUX)
	_conseil = _texte(Rect2(500, 130, 410, 44), 17, HORIZONTAL_ALIGNMENT_RIGHT)
	action.position = Vector2(926, 131)
	action.size = Vector2(172, 42)
	action.add_theme_font_size_override("font_size", 17)
	action.add_theme_stylebox_override("normal", Style.dore())
	action.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	add_child(action)


func _texte(cadre: Rect2, taille: int, alignement := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var label := Label.new()
	label.position = cadre.position
	label.size = cadre.size
	label.add_theme_font_override("font", Style.theme().get_font("font", "Button"))
	label.add_theme_font_size_override("font_size", taille)
	label.horizontal_alignment = alignement
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(label)
	return label


func _draw() -> void:
	for y: int in [51, 124]:
		Lisse.ligne(self, Vector2(24, y), Vector2(size.x - 24, y), Style.ORANGE, 1.0)
	for i: int in range(1, _ressources.size()):
		var x := i * PAS - ECART * 0.5
		Lisse.ligne(self, Vector2(x, 62), Vector2(x, 113), Style.OR, 2.0)


## Même précision que le stock en haut de page, sans masquer les variations sous le centième.
static func _variation(net: float) -> String:
	var montant := String.num(net, 9) if net != 0 and absf(net) < 0.01 else Village.stock(net)
	return ("+" if net > 0 else "") + montant


static func _temps(secondes: float) -> String:
	if secondes < 1:
		return "< " + Langues.texte("VILLAGE_TEMPS", [1])
	var morceaux := PackedStringArray()
	if secondes >= 3600:
		morceaux.append(Langues.texte("RETOUR_HEURES", [int(secondes / 3600.0)]))
	var minutes := int(secondes / 60.0) % 60
	if minutes > 0:
		morceaux.append(Langues.texte("RETOUR_MINUTES", [minutes]))
	if int(secondes) % 60 > 0:
		morceaux.append(Langues.texte("VILLAGE_TEMPS", [int(secondes) % 60]))
	return " ".join(morceaux)


func traduire() -> void:
	_titre.text = Langues.texte("RETOUR_TITRE")
	var limite := float(_partie.reglages.temps.hors_ligne_max_heures) * 3600.0
	if _bilan.secondes >= limite:
		_duree.text = Langues.texte("RETOUR_PLAFOND", [_temps(_bilan.secondes)])
	else:
		_duree.text = Langues.texte("RETOUR_TEMPS", [_temps(_bilan.secondes), _temps(limite)])
	_naissances.text = Langues.texte("RETOUR_NAISSANCES", [_bilan.naissances])
	for id: String in _ressources:
		var nom := Langues.ressource(id)
		_ressources[id].text = Langues.texte("GAIN_PLEIN", [nom]) if id in _bilan.pleins else nom
	_legende.text = Langues.texte("RETOUR_NET")


func actualiser_conseil(objectif: String) -> void:
	poste = _amelioration(objectif)
	if poste.is_empty():
		_conseil.text = Langues.texte("RETOUR_TAMPONS")
		action.text = Langues.texte("CARNET_OUVRIR")
	else:
		var niveau := Langues.texte("FICHE_NIVEAU", [_partie.village.niveaux[poste] + 1])
		_conseil.text = Langues.texte("RETOUR_PRET", [Village.nom(poste), niveau])
		action.text = Langues.texte("ONGLET_VILLAGE") + " →"


## Même offre et même vérification que le bouton du village. Respecter l'objectif choisi s'il est prêt.
func _amelioration(objectif: String) -> String:
	var premier := ""
	for lieu: Dictionary in _partie.postes():
		var offre := _partie.village.amelioration(lieu.id)
		if not offre.is_empty() and _partie.peut_payer(offre.cout):
			if lieu.id == objectif:
				return objectif
			if premier.is_empty():
				premier = lieu.id
	return premier
