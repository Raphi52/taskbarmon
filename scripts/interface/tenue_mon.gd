## Les six pièces du Mon affiché dans Mon équipe. Cliquer une case ouvre l'inventaire sur ce Mon, à cette place :
## un seul écran sert à choisir, comparer et retirer.
extends Control

signal inventaire(uid: int, place: String)

const Partie := preload("res://scripts/jeu/partie.gd")
const Objets := preload("res://scripts/interface/objets_equipement.gd")
const CaseObjet := preload("res://scripts/interface/case_objet.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const Pose := preload("res://scripts/interface/pose.gd")

const LARGEUR := 98.0
const COTE := 46.0
const RANGEE := 67.0

var partie: Partie
var emplacements := {}
var _noms := {}
var _uid := 0


## Mon équipe les range par trois ; la fiche, large et basse, les aligne toutes.
func _init(p: Partie, colonnes := 3, largeur := LARGEUR, avec_noms := true) -> void:
	partie = p
	mouse_filter = MOUSE_FILTER_IGNORE
	var rangee := RANGEE if avec_noms else COTE
	size = Vector2(largeur * colonnes, rangee * ceili(float(Objets.PLACES.size()) / colonnes))
	for place: String in Objets.PLACES:
		var rang := emplacements.size()
		var coin := Vector2(largeur * (rang % colonnes), rangee * floori(float(rang) / colonnes))
		var c := CaseObjet.new(COTE)
		c.name = place
		c.position = coin + Vector2((largeur - COTE) / 2.0, 0)
		c.pressed.connect(func() -> void: inventaire.emit(_uid, place))
		add_child(c)
		emplacements[place] = c
		_noms[place] = Pose.texte(self, Rect2(coin + Vector2(0, COTE), Vector2(largeur, 17)), 12, Style.SECONDAIRE)
		# Sans la place d'écrire, l'infobulle et le lecteur d'écran gardent le nom.
		_noms[place].visible = avec_noms


func actualiser(uid: int) -> void:
	_uid = uid
	var tenue := partie.equipements(uid)
	visible = not tenue.is_empty()
	if not visible:
		return
	for place: String in emplacements:
		var c: CaseObjet = emplacements[place]
		var id: int = tenue[place]
		_noms[place].text = Objets.emplacement(place)
		Pose.ajuster(_noms[place], 12)
		c.set_pressed_no_signal(false)
		if id == 0:
			c.afficher(Objets.illustration(Objets.PLACES[place]), CaseObjet.VIDE, {"pale": true})
			_eclaircir(c)
			c.tooltip_text = _noms[place].text + " · " + Langues.texte("TENUE_VIDE")
		else:
			var recette: String = partie.atelier.pieces[id]
			c.afficher(Objets.illustration(recette), partie.atelier.rang(id))
			c.tooltip_text = "%s · %s\n%s\n%s" % [_noms[place].text, Objets.nom(recette),
				Objets.qualite(partie.atelier.rang(id), partie.atelier.qualites),
				Objets.bonus(partie.atelier.recettes[recette], partie.atelier.bonus_piece(id))]
		c.accessibility_name = c.tooltip_text.replace("\n", " · ")


## Une place vide, claire comme la carte qui la porte.
static func _eclaircir(c: CaseObjet) -> void:
	for etat: String in CaseObjet.ETATS:
		var fond := Style.RAIL_BARRE if etat.contains("hover") else Style.BOUTON_CLAIR
		c.add_theme_stylebox_override(etat, Style.boite(fond, Style.ETOILE_VIDE, 2, 12, 0, 0))
