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

const LARGEUR := 96
const COTE := 46
const RANGEE := 67
const COLONNES := 3

var partie: Partie
var emplacements := {}
var _noms := {}
var _uid := 0


func _init(p: Partie) -> void:
	partie = p
	mouse_filter = MOUSE_FILTER_IGNORE
	position = Vector2(866, 263)
	size = Vector2(LARGEUR * COLONNES, RANGEE * ceili(float(Objets.PLACES.size()) / COLONNES))
	for place: String in Objets.PLACES:
		var rang := emplacements.size()
		var coin := Vector2(LARGEUR * (rang % COLONNES), RANGEE * floori(float(rang) / COLONNES))
		var c := CaseObjet.new(COTE)
		c.name = place
		c.position = coin + Vector2((LARGEUR - COTE) / 2.0, 0)
		c.pressed.connect(func() -> void: inventaire.emit(_uid, place))
		add_child(c)
		emplacements[place] = c
		_noms[place] = Pose.texte(self, Rect2(coin + Vector2(0, COTE), Vector2(LARGEUR, 17)), 12, Style.CREME)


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
			c.tooltip_text = _noms[place].text + " · " + Langues.texte("TENUE_VIDE")
		else:
			var recette: String = partie.atelier.pieces[id]
			c.afficher(Objets.illustration(recette), partie.atelier.rang(id))
			c.tooltip_text = "%s · %s\n%s\n%s" % [_noms[place].text, Objets.nom(recette),
				Objets.qualite(partie.atelier.rang(id), partie.atelier.qualites),
				Objets.bonus(partie.atelier.recettes[recette], partie.atelier.bonus_piece(id))]
		c.accessibility_name = c.tooltip_text.replace("\n", " · ")
