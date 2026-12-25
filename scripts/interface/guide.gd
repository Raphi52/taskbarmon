## Trois repères de la partie en cours. Les raccourcis ouvrent les pages
## existantes sans appliquer un choix d'équipe ni acheter une amélioration.
extends Control

const Partie := preload("res://scripts/jeu/partie.gd")
const Creature := preload("res://scripts/jeu/creature_jeu.gd")
const Carnet := preload("res://scripts/interface/carnet_voyage.gd")
const Expedition := preload("res://scripts/interface/expedition.gd")
const Style := preload("res://scripts/interface/style.gd")
const Langues := preload("res://scripts/interface/langues.gd")

## Reçoit le panneau entier et pose son contenu dans Panneau.ZONE_PAGE.
var page_refaite := true
const LARGEUR := 346.0
const PAS := 364.0
## Fond de l'image : le Mon à accueillir, le bâtiment à agrandir, l'œuf.
const FONDS: Array[Color] = [Color("dfe8ff"), Color("ffeedc"), Color("e2f8ea")]

var carnet := Button.new()
var village := Button.new()
var ressources := Button.new()
var poste := ""
var _page: Label
var _titre := Label.new()
var _images: Array[TextureRect] = []
var _objectifs: Array[Label] = []
var _aides: Array[Label] = []
var _progres: Array[Label] = []


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	_page = Style.titre_page(self)
	_titre.position = Vector2(112, 62)
	_titre.size = Vector2(1074, 40)
	Style.pastille_sombre(_titre, 17)
	_titre.add_theme_stylebox_override("normal", Style.boite(Style.RAIL, Color.TRANSPARENT, 0, 16, 14, 2))
	add_child(_titre)
	carnet.name = "GuideCarnet"
	for bouton: Button in [carnet, village, ressources]:
		_etape(bouton)


func _etape(bouton: Button) -> void:
	var fiche := Panel.new()
	fiche.position = Vector2(112 + PAS * _images.size(), 116)
	fiche.size = Vector2(LARGEUR, 474)
	fiche.add_theme_stylebox_override("panel", Style.carte())
	add_child(fiche)
	var fond := Panel.new()
	fond.position = Vector2(14, 14)
	fond.size = Vector2(LARGEUR - 28, 176)
	fond.add_theme_stylebox_override("panel", Style.boite(FONDS[_images.size()], Color.TRANSPARENT, 0, 14, 0, 0))
	fiche.add_child(fond)
	var image := TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.position = Vector2((LARGEUR - 164) * 0.5, 20)
	image.size = Vector2(164, 164)
	fiche.add_child(image)
	_images.append(image)
	var titre := _texte(fiche, 200, 36, 21)
	titre.add_theme_font_override("font", Style.fonte(800))
	_objectifs.append(titre)
	var aide := _texte(fiche, 238, 96, 16)
	aide.add_theme_color_override("font_color", Style.SECONDAIRE)
	_aides.append(aide)
	var progression := _texte(fiche, 342, 52, 15)
	Style.pastille(progression, Style.BOUTON_CLAIR, Style.ENCRE, 15)
	progression.add_theme_constant_override("line_spacing", 0)
	_progres.append(progression)
	bouton.position = Vector2(18, 410)
	bouton.size = Vector2(LARGEUR - 36, 46)
	# Une seule action principale : la prochaine étape du voyage.
	if bouton == carnet:
		Style.bouton_principal(bouton, 17)
	else:
		Style.bouton_secondaire(bouton, 17)
	Carnet.rendre_accessible(bouton)
	fiche.add_child(bouton)


func _texte(fiche: Control, y: int, hauteur: int, taille: int) -> Label:
	var label := Label.new()
	label.position = Vector2(18, y)
	label.size = Vector2(LARGEUR - 36, hauteur)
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
	_page.text = Langues.texte("GUIDE_AIDE")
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
