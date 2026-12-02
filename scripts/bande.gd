## La bande du jeu : une fenêtre sans bordure, transparente, toujours au-dessus, posée juste au-dessus de la
## barre des tâches de l'écran principal, sur toute la largeur de sa zone utile.
##
## Clics : la fenêtre ne garde que des bandes verticales autour des créatures (passthrough de la souris) ;
## ailleurs, les clics vont aux fenêtres de dessous. Sous Windows, Godot réalise ce passthrough par une
## région de fenêtre (SetWindowRgn) : hors de ces bandes, rien n'est dessiné non plus — le fond est transparent,
## c'est voulu. Plein écran : la bande sort de l'écran (Godot refuse de cacher la fenêtre principale,
## scene/main/window.cpp « Can't change visibility of main window ») et ses créatures s'arrêtent.
extends Node2D

## La bande vient d'être posée ou reposée (taille en pixels) : le jeu y range ses postes et ses créatures.
signal place_changee(taille: Vector2i)

const PleinEcran := preload("res://scripts/plein_ecran.gd")
const CreatureProvisoire := preload("res://scripts/creature_provisoire.gd")

## Hauteur de la bande (pixels). La barre des tâches de Windows 11 en fait 48.
const HAUTEUR := 64
## Les créatures marchent sur cette ligne (pixels depuis le haut de la bande).
const SOL := 58.0
## Les créatures ne vont pas plus près des bords de l'écran (pixels).
const MARGE_BORDS := 40.0
## Les zones cliquables suivent une grille : la région de la fenêtre ne change que tous les quelques pas.
const GRILLE_CLIC := 8
## Position d'une bande masquée : en dehors de tout écran.
const POSITION_MASQUEE := Vector2i(-32000, -32000)
## Nœuds de ce groupe (scripts/jeu/jeu.gd) : intervalles_clic() donne leurs zones visibles et cliquables en plus
## des créatures (postes, couveuse, sauvage), car hors de la région de la fenêtre rien n'est dessiné.
const GROUPE_ZONES := &"zones_de_clic"
## Toutes les secondes : plein écran ? zone utile changée (barre des tâches déplacée, autre résolution) ?
const PERIODE_SURVEILLANCE := 1.0

@onready var _creatures: Node2D = $Creatures

var _rect_bande: Rect2i = Rect2i()
var _sonde: PleinEcran = PleinEcran.new()
var _masquee: bool = false
var _attente: float = 0.0
var _polygone: PackedVector2Array = PackedVector2Array()
## « --zones » après « -- » : la bande se teinte, pour voir les zones qui gardent les clics.
var _montrer_zones: bool = OS.get_cmdline_user_args().has("--zones")


## Rectangle de la bande, en coordonnées d'écran, à partir de la zone utile (écran moins barre des tâches).
## La barre des tâches est le côté de l'écran que la zone utile laisse libre : la bande se colle à elle,
## en bas d'ordinaire, en haut si la barre est en haut. Barre à gauche, à droite ou masquée : en bas.
static func calculer_rect_bande(zone_utile: Rect2i, ecran: Rect2i, hauteur: int) -> Rect2i:
	var h: int = mini(hauteur, zone_utile.size.y)
	var barre_en_haut: bool = zone_utile.position.y > ecran.position.y and zone_utile.end.y >= ecran.end.y
	var y: int = zone_utile.position.y if barre_en_haut else zone_utile.end.y - h
	return Rect2i(zone_utile.position.x, y, zone_utile.size.x, h)


## Région de la fenêtre qui garde les clics : une bande verticale [gauche, droite] par créature, sur toute la
## hauteur, élargie à la grille. Godot ne prend qu'UN polygone, rempli en mode « pair-impair » (un recouvrement
## y ferait un trou) : les bandes sont donc fusionnées, puis reliées par des allers-retours d'épaisseur nulle
## le long du bas de la fenêtre. Liste vide : un seul pixel garde les clics (un polygone vide, pour Godot,
## voudrait dire « toute la fenêtre garde les clics »).
static func polygone_clics(intervalles: Array[Vector2], largeur: int, hauteur: int, grille: int) -> PackedVector2Array:
	var bandes: Array[Vector2i] = []
	for intervalle: Vector2 in intervalles:
		var gauche: int = clampi(floori(intervalle.x / grille) * grille, 0, largeur)
		var droite: int = clampi(ceili(intervalle.y / grille) * grille, 0, largeur)
		if droite > gauche:
			bandes.append(Vector2i(gauche, droite))
	bandes.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x)
	var fusion: Array[Vector2i] = []
	for bande: Vector2i in bandes:
		if not fusion.is_empty() and bande.x <= fusion[-1].y:
			fusion[-1] = Vector2i(fusion[-1].x, maxi(fusion[-1].y, bande.y))
		else:
			fusion.append(bande)
	if fusion.is_empty():
		return PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	var points := PackedVector2Array()
	for bande: Vector2i in fusion:
		points.append(Vector2(bande.x, hauteur))
		points.append(Vector2(bande.x, 0))
		points.append(Vector2(bande.y, 0))
		points.append(Vector2(bande.y, hauteur))
	return points


func _ready() -> void:
	_placer()
	_sonde.demarrer(PleinEcran.chemin_sonde())


func _process(delta: float) -> void:
	_attente -= delta
	if _attente <= 0.0:
		_attente = PERIODE_SURVEILLANCE
		_placer()
		_masquer(PleinEcran.est_plein_ecran(_sonde.interroger()))
	if not _masquee:
		_mettre_a_jour_clics()


func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_WM_CLOSE_REQUEST or quoi == NOTIFICATION_PREDELETE:
		_sonde.arreter()


func _unhandled_input(evenement: InputEvent) -> void:
	var clic := evenement as InputEventMouseButton
	if clic == null or not clic.pressed or clic.button_index != MOUSE_BUTTON_LEFT:
		return
	for creature: CreatureProvisoire in _liste_creatures():
		if creature.contient(clic.position):
			creature.coup_de_pouce()
			return


func _draw() -> void:
	if _montrer_zones:
		draw_rect(Rect2(Vector2.ZERO, Vector2(_rect_bande.size)), Color(1.0, 0.85, 0.2, 0.35))


## Pose (ou repose) la fenêtre sur la zone utile de l'écran principal.
func _placer() -> void:
	var ecran: int = DisplayServer.get_primary_screen()
	var rect: Rect2i = calculer_rect_bande(
		DisplayServer.screen_get_usable_rect(ecran),
		Rect2i(DisplayServer.screen_get_position(ecran), DisplayServer.screen_get_size(ecran)),
		HAUTEUR)
	if rect == _rect_bande:
		return
	_rect_bande = rect
	var fenetre: Window = get_window()
	fenetre.size = rect.size
	if not _masquee:
		fenetre.position = rect.position
	for creature: CreatureProvisoire in _liste_creatures():
		creature.borner(MARGE_BORDS, maxf(MARGE_BORDS, rect.size.x - MARGE_BORDS), SOL)
	_polygone = PackedVector2Array()
	queue_redraw()
	place_changee.emit(rect.size)


func _masquer(masquer: bool) -> void:
	if masquer == _masquee:
		return
	_masquee = masquer
	get_window().position = POSITION_MASQUEE if masquer else _rect_bande.position
	_creatures.process_mode = Node.PROCESS_MODE_DISABLED if masquer else Node.PROCESS_MODE_INHERIT


## Seul ce qui est visible garde les clics : une zone cachée (bande masquée par le joueur, interface) les rend.
func _mettre_a_jour_clics() -> void:
	var intervalles: Array[Vector2] = []
	for creature: CreatureProvisoire in _liste_creatures():
		if creature.is_visible_in_tree():
			intervalles.append(creature.intervalle_clic())
	for zone: Node in get_tree().get_nodes_in_group(GROUPE_ZONES):
		if zone is CanvasItem and not (zone as CanvasItem).is_visible_in_tree():
			continue
		for intervalle: Vector2 in zone.call("intervalles_clic"):
			intervalles.append(intervalle)
	var polygone: PackedVector2Array = polygone_clics(intervalles, _rect_bande.size.x, _rect_bande.size.y, GRILLE_CLIC)
	if polygone != _polygone:
		_polygone = polygone
		get_window().mouse_passthrough_polygon = polygone


func _liste_creatures() -> Array[CreatureProvisoire]:
	var liste: Array[CreatureProvisoire] = []
	for enfant: Node in _creatures.get_children():
		if enfant is CreatureProvisoire:
			liste.append(enfant as CreatureProvisoire)
	return liste
