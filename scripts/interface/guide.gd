## Trois repères de la partie en cours. Les raccourcis ouvrent les pages
## existantes sans appliquer un choix d'équipe ni acheter une amélioration.
extends Control

const Partie := preload("res://scripts/jeu/partie.gd")
const Creature := preload("res://scripts/jeu/creature_jeu.gd")
const Carnet := preload("res://scripts/interface/carnet_voyage.gd")
const Expedition := preload("res://scripts/interface/expedition.gd")
const Style := preload("res://scripts/interface/style.gd")
const Langues := preload("res://scripts/interface/langues.gd")

var carnet := Button.new()
var village := Button.new()
var ressources := Button.new()
var poste := ""
var _titre := Label.new()
var _images: Array[TextureRect] = []
var _objectifs: Array[Label] = []
var _aides: Array[Label] = []
var _progres: Array[Label] = []


func _init() -> void:
	size_flags_vertical = SIZE_EXPAND_FILL
	Style.verger(self)
	_titre.position = Vector2(63, 16)
	_titre.size = Vector2(1050, 60)
	_titre.add_theme_stylebox_override("normal", Style.cuir())
	_titre.add_theme_color_override("font_color", Style.CREME)
	_titre.add_theme_font_override("font", Style.police())
	_titre.add_theme_font_size_override("font_size", 23)
	_titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_titre.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_titre)
	carnet.name = "GuideCarnet"
	for bouton: Button in [carnet, village, ressources]:
		_etape(bouton)


func _etape(bouton: Button) -> void:
	var fiche := Panel.new()
	fiche.position = Vector2(63 + 356 * _images.size(), 97)
	fiche.size = Vector2(338, 418)
	fiche.add_theme_stylebox_override("panel", Style.boite(Style.CREME, Style.CONTOUR, 3, 18, 0, 0))
	add_child(fiche)
	var image := TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.position = Vector2(86, -10)
	image.size = Vector2(166, 166)
	fiche.add_child(image)
	_images.append(image)
	var titre := _texte(fiche, 159, 38, 21)
	titre.add_theme_font_override("font", Style.police())
	_objectifs.append(titre)
	_aides.append(_texte(fiche, 201, 88, 17))
	var progression := _texte(fiche, 296, 40, 16)
	if bouton == village:
		progression.position.y = 292
		progression.size.y = 48
		progression.add_theme_font_size_override("font_size", 15)
		progression.add_theme_constant_override("line_spacing", 0)
	progression.add_theme_stylebox_override("normal", Style.dore())
	progression.add_theme_font_override("font", Style.police("Segoe UI"))
	_progres.append(progression)
	bouton.position = Vector2(22, 353)
	bouton.size = Vector2(294, 44)
	bouton.add_theme_font_size_override("font_size", 17)
	Carnet.rendre_accessible(bouton)
	fiche.add_child(bouton)


func _texte(fiche: Control, y: int, hauteur: int, taille: int) -> Label:
	var label := Label.new()
	label.position = Vector2(19, y)
	label.size = Vector2(300, hauteur)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", taille)
	fiche.add_child(label)
	return label


static func _manques(montants: Dictionary) -> String:
	var lignes := PackedStringArray()
	for id: String in montants:
		var manque := Langues.texte("EXP_MANQUE", [Expedition._quantite(montants[id], true)])
		lignes.append(Langues.ressource(id) + " · " + manque)
	return "\n".join(lignes)


func actualiser(p: Partie, choix: String) -> void:
	_titre.text = Langues.texte("GUIDE_TITRE")
	var c := p.aventure.carnet
	var prochaine := c.prochain()
	var carte: Dictionary = p.aventure.niveaux[prochaine.get("numero", p.aventure.niveau) - 1]
	_images[0].texture = Creature.charger_image(p.especes[carte.boss], 1, 0)
	_objectifs[0].text = Langues.texte("CARNET_TROPHEE") if prochaine.is_empty() else Carnet._objectif(p, prochaine)
	_progres[0].text = Langues.texte("CARNET_TOTAL", [c.total()])
	if prochaine.is_empty():
		_aides[0].text = Langues.texte("CARNET_COMPLET")
	else:
		_aides[0].text = Langues.texte("GUIDE_BOSS" if prochaine.objectif == "boss" else "GUIDE_DEFIS")
		_progres[0].text = Langues.texte("CARNET_CARTE", [prochaine.numero]) + " · " + _progres[0].text
	carnet.text = Langues.texte("CARNET_TITRE") + " →"

	poste = Expedition.objectif(p, choix)
	var offre := p.besoin_amelioration(poste)
	if offre.is_empty():
		poste = Expedition.objectif(p, "")
		offre = p.besoin_amelioration(poste)
	_images[1].texture = Style.illustration(poste)
	_objectifs[1].text = Expedition.Village.nom(poste)
	_aides[1].text = Langues.texte("VILLAGE_GUIDE" if offre.is_empty() else "GUIDE_VILLAGE")
	_progres[1].text = Langues.texte("VILLAGE_MAX")
	if not offre.is_empty():
		_objectifs[1].text += " → %d" % (p.village.niveaux[poste] + 1)
		if p.peut_payer(offre.cout):
			_progres[1].text = Langues.texte("EXP_PRET")
		elif offre.cout.size() > 1:
			_progres[1].text = _manques(Langues.manques(offre.cout, p.ressources))
		else:
			_progres[1].text = "%s / %d · %s" % [Expedition.Village.stock(offre.stock),
				offre.cout[offre.ressource], Langues.ressource(offre.ressource)]
	village.text = Langues.texte("ONGLET_VILLAGE") + " →"

	_images[2].texture = Style.illustration("oeuf")
	_objectifs[2].text = Langues.texte("GUIDE_OEUF")
	var taux := p.avancement_oeuf()
	if taux < 0:
		var cout: Dictionary = p.reglages.couveuse.cout
		_aides[2].text = Langues.texte("GUIDE_COUT", [cout.minerai, cout.recolte, cout.outils])
		_progres[2].text = Langues.texte("RESSOURCES_COUVEUSE_VIDE")
	else:
		var delais := PackedStringArray()
		var en_jeu := p.secondes_avant_eclosion(true)
		if en_jeu >= 0:
			delais.append(Langues.texte("GUIDE_EN_JEU", [Langues.duree(en_jeu)]))
		if not p.demonstration:
			delais.append(Langues.texte("GUIDE_ABSENCE", [Langues.duree(p.secondes_avant_eclosion(false))]))
		_aides[2].text = "\n".join(delais)
		_progres[2].text = Langues.texte("RESSOURCES_OEUF", [int(taux * 100)])
	ressources.text = Langues.texte("ONGLET_RESSOURCES") + " →"
