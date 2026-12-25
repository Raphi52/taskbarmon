## Un bureau en miniature avec la bande dans une de ses quatre dispositions (reglages.gd, VUES). Réglages en pose un sur
## chaque choix : on voit la bande avant de la lire. Rien n'y bouge.
extends Control

const Style := preload("res://scripts/interface/style.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const CreatureJeu := preload("res://scripts/jeu/creature_jeu.gd")
const BARRE := 14.0
const RANGEE := 13.0

var vue := ""
## La bande compacte se pose au-dessus de la barre des tâches, ou dedans.
var au_dessus := false:
	set(valeur):
		if valeur != au_dessus:
			au_dessus = valeur
			_poser()
var _partie: Partie
var _mons: Array[CreatureJeu] = []
var _maisons: Array[TextureRect] = []


func _init(p_vue: String, p: Partie, taille: Vector2) -> void:
	vue = p_vue
	_partie = p
	size = taille
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE
	for i: int in {"aventure": 3, "village": 0, "deux": 3, "grand": 4}[vue]:
		var mon := CreatureJeu.new()
		mon.process_mode = PROCESS_MODE_DISABLED
		mon.configurer(p.especes[["bouloche", "escarwagon", "patatou", "tricopaga"][i]], {"uid": 0, "stade": 1}, 0.0)
		add_child(mon)
		_mons.append(mon)
	for i: int in {"aventure": 0, "village": 4, "deux": 4, "grand": 4}[vue]:
		var maison := TextureRect.new()
		maison.texture = Style.illustration(["mine", "ferme", "atelier", "cuisine"][i])
		maison.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		maison.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		maison.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(maison)
		_maisons.append(maison)
	_poser()


## La place de la bande sur le bureau.
func _bande() -> Rect2:
	var sol := size.y - BARRE
	match vue:
		"grand":
			return Rect2(0, sol - 24, size.x, 24)
		"deux":
			return Rect2(38, sol - RANGEE * 2 if au_dessus else size.y - RANGEE * 2, 74, RANGEE * 2)
	return Rect2(38, sol - RANGEE if au_dessus else size.y - RANGEE - 0.5, 74, RANGEE)


func _poser() -> void:
	var bande := _bande()
	var grand := vue == "grand"
	var hauteur := bande.size.y if grand else RANGEE
	var moitie := bande.size.x * (0.5 if grand else 1.0)
	for i: int in _mons.size():
		_mons[i].scale = Vector2.ONE * (0.52 if grand else 0.32)
		_mons[i].position = Vector2(bande.position.x + moitie * (i + 0.6) / _mons.size(), bande.position.y + hauteur - 1)
	for i: int in _maisons.size():
		var cote := hauteur + (0.0 if grand else 1.0)
		_maisons[i].size = Vector2(cote, cote)
		_maisons[i].position = Vector2(bande.end.x - moitie + moitie * (i + 0.5) / _maisons.size() - cote * 0.5, bande.end.y - cote)
	queue_redraw()


func _draw() -> void:
	# Le fond d'écran, une fenêtre ouverte, la barre des tâches et ses icônes.
	Lisse.rect(self, Rect2(Vector2.ZERO, size), Style.FOND_MILIEU, 10)
	Lisse.ellipse(self, Vector2(size.x * 0.24, size.y - 4), Vector2(size.x * 0.42, 34), Style.FOND_HAUT)
	Lisse.ellipse(self, Vector2(size.x * 0.86, size.y - 2), Vector2(size.x * 0.4, 42), Style.FOND_BAS)
	Lisse.rect(self, Rect2(size.x * 0.24, 12, size.x * 0.52, size.y * 0.36), Style.BLANC, 5)
	Lisse.rect(self, Rect2(size.x * 0.24, 12, size.x * 0.52, 8), Style.RAIL_BARRE, 4)
	Lisse.rect(self, Rect2(size.x * 0.29, 27, size.x * 0.3, 3), Style.RAIL_BARRE, 1.5)
	Lisse.rect(self, Rect2(size.x * 0.29, 34, size.x * 0.38, 3), Style.RAIL_BARRE, 1.5)
	Lisse.rect(self, Rect2(0, size.y - BARRE, size.x, BARRE), Style.RAIL, 0)
	for i: int in 3:
		var teinte: Color = [Style.INFO, Style.JAUNE, Style.DANGER][i]
		Lisse.rect(self, Rect2(6 + i * 10, size.y - BARRE * 0.5 - 3, 6, 6), teinte, 2)
	Lisse.rect(self, Rect2(size.x - 16, size.y - BARRE * 0.5 - 2, 10, 4), Style.SECONDAIRE, 2)
	var bande := _bande()
	Lisse.rect(self, bande, Style.METIERS_PALES.ferme, 0 if vue == "grand" else 4)
	Lisse.rect(self, Rect2(bande.position.x, bande.end.y - 3, bande.size.x, 3), Style.REUSSITE, 0 if vue == "grand" else 1.5)
	if vue == "deux":
		Lisse.rect(self, Rect2(bande.position.x, bande.position.y + RANGEE - 2, bande.size.x, 2), Style.REUSSITE, 1)
