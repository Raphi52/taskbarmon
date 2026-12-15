## Les trois pièces du Mon affiché dans Mon équipe. Cliquer une case ouvre l'inventaire sur ce Mon, à cette place :
## un seul écran sert à choisir, comparer et retirer.
extends Control

signal inventaire(uid: int, place: String)

const Partie := preload("res://scripts/jeu/partie.gd")
const Objets := preload("res://scripts/interface/objets_equipement.gd")
const CaseObjet := preload("res://scripts/interface/case_objet.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const Pose := preload("res://scripts/interface/pose.gd")

const LARGEUR := 96
const COTE := 64
const PLACES := {"tete": "casque", "corps": "plastron", "main": "maillet"}

var partie: Partie
var emplacements := {}
var _noms := {}
var _uid := 0


func _init(p: Partie) -> void:
	partie = p
	mouse_filter = MOUSE_FILTER_IGNORE
	position = Vector2(866, 306)
	size = Vector2(LARGEUR * PLACES.size(), 86)
	var x := 0
	for place: String in PLACES:
		var c := CaseObjet.new(COTE)
		c.name = place
		c.position = Vector2(x + (LARGEUR - COTE) / 2.0, 0)
		c.pressed.connect(func() -> void: inventaire.emit(_uid, place))
		add_child(c)
		emplacements[place] = c
		_noms[place] = Pose.texte(self, Rect2(x, COTE + 2, LARGEUR, 20), 12, Style.CREME)
		x += LARGEUR


func actualiser(uid: int) -> void:
	_uid = uid
	var tenue := partie.equipements(uid)
	visible = not tenue.is_empty()
	if not visible:
		return
	for place: String in PLACES:
		var c: CaseObjet = emplacements[place]
		var id: int = tenue[place]
		_noms[place].text = Objets.emplacement(place)
		Pose.ajuster(_noms[place], 12)
		c.set_pressed_no_signal(false)
		if id == 0:
			c.afficher(Objets.illustration(PLACES[place]), CaseObjet.VIDE, {"pale": true})
			c.tooltip_text = _noms[place].text + " · " + Langues.texte("TENUE_VIDE")
		else:
			var recette: String = partie.atelier.pieces[id]
			c.afficher(Objets.illustration(recette), partie.atelier.rang(id))
			c.tooltip_text = "%s · %s\n%s\n%s" % [_noms[place].text, Objets.nom(recette),
				Objets.qualite(partie.atelier.rang(id), partie.atelier.qualites),
				Objets.bonus(partie.atelier.recettes[recette], partie.atelier.bonus_piece(id))]
		c.accessibility_name = c.tooltip_text.replace("\n", " · ")
