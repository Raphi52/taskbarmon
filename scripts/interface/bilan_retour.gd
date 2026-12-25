## Le reçu garde les variations de la reprise. Seule la proposition du bas suit le stock en direct.
extends Panel

const Partie := preload("res://scripts/jeu/partie.gd")
const Style := preload("res://scripts/interface/style.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Village := preload("res://scripts/interface/village.gd")

## Même grille que les quatre postes de Ressources.
const MARGE := 112
const LARGEUR := 258
const ECART := 14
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
var _cases: Array = []


func _init(partie: Partie, bilan: Dictionary) -> void:
	_partie = partie
	_bilan = bilan
	position = Vector2(MARGE, 402)
	size = Vector2(PAS * partie.postes().size() - ECART, 188)
	add_theme_stylebox_override("panel", Style.carte())
	_titre = _texte(Rect2(20, 8, 330, 38), 20, HORIZONTAL_ALIGNMENT_LEFT)
	_duree = _texte(Rect2(350, 8, 440, 38), 15)
	_naissances = _texte(Rect2(794, 8, 260, 38), 15, HORIZONTAL_ALIGNMENT_RIGHT)

	# Sous chaque stock, sa variation nette sur la couleur pâle de son métier.
	var x := 10
	for lieu: Dictionary in partie.postes():
		var id: String = lieu.ressource
		var largeur := (size.x - 20 - 3 * 10) / 4
		_cases.append([Rect2(x, 50, largeur, 72), Style.METIERS_PALES[lieu.id]])
		_ressources[id] = _texte(Rect2(x, 54, largeur, 24), 14)
		var variation := _texte(Rect2(x, 78, largeur, 38), 26)
		variation.add_theme_font_override("font", Style.fonte(900))
		var net: float = bilan.gains[id]
		var couleur := Style.SECONDAIRE
		if net > 0:
			couleur = Style.REUSSITE_TEXTE
		elif net < 0:
			couleur = Style.DANGER_TEXTE
		variation.text = _variation(net)
		variation.add_theme_color_override("font_color", couleur)
		_variations[id] = variation
		x += int(largeur) + 10

	_legende = _texte(Rect2(20, 132, 430, 44), 13, HORIZONTAL_ALIGNMENT_LEFT)
	_legende.add_theme_color_override("font_color", Style.SECONDAIRE)
	_conseil = _texte(Rect2(452, 132, 410, 44), 15, HORIZONTAL_ALIGNMENT_RIGHT)
	action.position = Vector2(876, 132)
	action.size = Vector2(184, 44)
	Style.bouton_principal(action)
	add_child(action)


func _texte(cadre: Rect2, taille: int, alignement := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var label := Label.new()
	label.position = cadre.position
	label.size = cadre.size
	label.add_theme_font_override("font", Style.fonte(800))
	label.add_theme_font_size_override("font_size", taille)
	label.horizontal_alignment = alignement
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(label)
	return label


func _draw() -> void:
	for case: Array in _cases:
		draw_style_box(Style.boite(case[1], Color.TRANSPARENT, 0, 14, 0, 0), case[0])


## Même précision que le stock en haut de page, sans masquer les variations sous le centième.
static func _variation(net: float) -> String:
	var montant := Langues.nombre(net, 9) if net != 0 and absf(net) < 0.01 else Village.stock(net)
	return ("+" if net > 0 else "") + montant


func traduire() -> void:
	_titre.text = Langues.texte("RETOUR_TITRE")
	var limite := float(_partie.reglages.temps.hors_ligne_max_heures) * 3600.0
	if _bilan.secondes >= limite:
		_duree.text = Langues.texte("RETOUR_PLAFOND", [Langues.duree(_bilan.secondes)])
	else:
		_duree.text = Langues.texte("RETOUR_TEMPS", [Langues.duree(_bilan.secondes), Langues.duree(limite)])
	_naissances.text = Langues.texte("RETOUR_NAISSANCES", [_bilan.naissances])
	for id: String in _ressources:
		var nom := Langues.ressource(id)
		_ressources[id].text = Langues.texte("GAIN_PLEIN", [nom]) if id in _bilan.pleins else nom
		# Les chiffres aussi suivent la langue (virgule en français).
		_variations[id].text = _variation(_bilan.gains[id])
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
