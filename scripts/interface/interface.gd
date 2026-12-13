## L'interface du joueur sur la bande (AGENTS.md : aucun clic obligatoire, un clic aide).
##
## Un bouton rond (une patte) au bout droit de la bande ouvre et ferme un petit panneau posé AU-DESSUS de la bande
## (scripts/interface/panneau.gd : collection, ressources, réglages) ; une infobulle suit la créature survolée
## (scripts/interface/infobulle.gd : nom, niveau, métier). Panneau et infobulle sont des fenêtres à part : la région
## de la bande (scripts/bande.gd) ne grandit que de la bande verticale du bouton ; hors du panneau, les clics vont
## aux fenêtres de dessous. La fenêtre du panneau n'existe que tant qu'il est ouvert.
## Réglages et collection s'écrivent à côté de la partie (rien en mode démo).
extends Node2D

const Bande := preload("res://scripts/bande.gd")
const Jeu := preload("res://scripts/jeu/jeu.gd")
const CreatureJeu := preload("res://scripts/jeu/creature_jeu.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const Reglages := preload("res://scripts/interface/reglages.gd")
const Collection := preload("res://scripts/interface/collection.gd")
const DemarrageWindows := preload("res://scripts/interface/demarrage_windows.gd")
const Panneau := preload("res://scripts/interface/panneau.gd")
const Infobulle := preload("res://scripts/interface/infobulle.gd")
## Toute forme passe par le dessin lissé : jamais de bord en escalier (AGENTS.md, Style).
const Lisse := preload("res://scripts/dessin_lisse.gd")

const RAYON_BOUTON := 15.0
## Demi-largeur de la bande verticale qui garde les clics autour du bouton (pixels).
const DEMI_ZONE_BOUTON := 22.0
## Centre du bouton : à RETRAIT_BOUTON du bord droit de la bande, HAUT_BOUTON sous son haut.
const RETRAIT_BOUTON := 30.0
const HAUT_BOUTON := 34.0
## Écart entre la bande et le panneau ou l'infobulle (pixels).
const ECART := 6

@export var chemin_jeu: NodePath = ^"../Jeu"
@export var chemin_creatures: NodePath = ^"../Creatures"

var reglages: Reglages = Reglages.new()
var collection: Collection = Collection.new()
var demarrage: DemarrageWindows = DemarrageWindows.new()

var _jeu: Jeu = null
var _creatures: Node2D = null
var _largeur: float = 0.0
var _chemin_reglages: String = ""
var _fenetre_panneau: Window = null
var _panneau: Panneau = null
var _fenetre_infobulle: Window = null
var _infobulle: Infobulle = null
## Créature sous la souris (null : aucune).
var _survolee: CreatureJeu = null
## Niveau de la dernière sauvage annoncée par la partie (une sauvage sur la bande n'a pas de fiche dans l'équipe).
var _niveau_sauvage: int = 1


func _ready() -> void:
	add_to_group(Bande.GROUPE_ZONES)
	_jeu = get_node_or_null(chemin_jeu) as Jeu
	_creatures = get_node_or_null(chemin_creatures) as Node2D
	var bande: Node = get_parent()
	if bande != null and bande.has_signal("place_changee"):
		bande.connect("place_changee", _sur_place_changee)
	_largeur = get_viewport_rect().size.x
	# Panneau et infobulle : de vraies fenêtres, au-dessus de la bande. Sans écran (banc de tests), le moteur n'en a
	# pas : elles restent alors dans la fenêtre de la bande.
	if DisplayServer.has_feature(DisplayServer.FEATURE_SUBWINDOWS):
		get_tree().root.gui_embed_subwindows = false
	Langues.charger_traductions()
	var demo: bool = _jeu != null and _jeu.demo
	var dossier: String = _jeu.chemin_sauvegarde.get_base_dir() if _jeu != null else "user://"
	_chemin_reglages = "" if demo else dossier.path_join(Reglages.FICHIER)
	reglages.charger(_chemin_reglages)
	reglages.appliquer()
	if _jeu != null and _jeu.partie != null:
		collection.relire("" if demo else dossier.path_join(Collection.FICHIER))
		collection.suivre(_jeu.partie)
		_jeu.partie.sauvage_apparue.connect(_sur_sauvage_apparue)
	_appliquer_bande_masquee()


func _process(_delta: float) -> void:
	# Bande sortie de l'écran (une application en plein écran) : panneau et infobulle s'en vont avec elle.
	if get_window().position == Bande.POSITION_MASQUEE:
		fermer_panneau()
		survoler(Vector2(-1.0, -1.0))
	elif _survolee != null:
		if not is_instance_valid(_survolee) or _survolee.is_queued_for_deletion():
			survoler(Vector2(-1.0, -1.0))
		else:
			_placer_infobulle()


func _unhandled_input(evenement: InputEvent) -> void:
	var clic := evenement as InputEventMouseButton
	if clic == null or not clic.pressed or clic.button_index != MOUSE_BUTTON_LEFT:
		return
	if sur_le_bouton(clic.position):
		get_viewport().set_input_as_handled()
		basculer_panneau()


## Survol : rien n'est consommé, la bande et le jeu reçoivent aussi le mouvement.
func _input(evenement: InputEvent) -> void:
	var mouvement := evenement as InputEventMouseMotion
	if mouvement != null:
		survoler(mouvement.position)


func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_WM_MOUSE_EXIT:
		survoler(Vector2(-1.0, -1.0))


# --- Le bouton ---------------------------------------------------------------------------------------------------

func centre_du_bouton() -> Vector2:
	return Vector2(_largeur - RETRAIT_BOUTON, HAUT_BOUTON)


## Seule zone de la bande que l'interface ajoute à la région qui garde les clics (scripts/bande.gd).
func intervalles_clic() -> Array[Vector2]:
	var x: float = centre_du_bouton().x
	var zones: Array[Vector2] = [Vector2(x - DEMI_ZONE_BOUTON, x + DEMI_ZONE_BOUTON)]
	return zones


func sur_le_bouton(point: Vector2) -> bool:
	return absf(point.x - centre_du_bouton().x) <= DEMI_ZONE_BOUTON and point.y >= 0.0 and point.y <= Bande.HAUTEUR


func _draw() -> void:
	if _largeur <= 0.0:
		return
	var c: Vector2 = centre_du_bouton()
	Lisse.cercle(self, c + Vector2(0.0, 2.0), RAYON_BOUTON + 2.0, Color(0.0, 0.0, 0.0, 0.22))
	Lisse.cercle(self, c, RAYON_BOUTON + 2.0, Style.CONTOUR)
	Lisse.cercle(self, c, RAYON_BOUTON, Style.ORANGE.darkened(0.15) if panneau_ouvert() else Style.ORANGE)
	# Reflet brillant en haut du bouton.
	Lisse.ellipse(self, c + Vector2(0.0, -RAYON_BOUTON * 0.5), Vector2(RAYON_BOUTON * 0.68, RAYON_BOUTON * 0.34),
		Color(1.0, 1.0, 1.0, 0.45))
	# Une patte : la collection des créatures.
	var p: Vector2 = c + Vector2(0.0, 3.0)
	Lisse.ellipse(self, p + Vector2(0.0, 1.5), Vector2(5.4, 4.4), Color.WHITE)
	for doigt: Vector2 in [Vector2(-6.2, -3.6), Vector2(-2.3, -7.2), Vector2(2.3, -7.2), Vector2(6.2, -3.6)]:
		Lisse.cercle(self, p + doigt, 2.3, Color.WHITE)


func _sur_place_changee(taille: Vector2i) -> void:
	_largeur = float(taille.x)
	queue_redraw()
	if _fenetre_panneau != null:
		_fenetre_panneau.size = _taille_panneau()
		_fenetre_panneau.position = _position_panneau()


# --- Le panneau --------------------------------------------------------------------------------------------------

func panneau_ouvert() -> bool:
	return _fenetre_panneau != null


func panneau() -> Panneau:
	return _panneau


func fenetre_panneau() -> Window:
	return _fenetre_panneau


func basculer_panneau() -> void:
	if panneau_ouvert():
		fermer_panneau()
	else:
		ouvrir_panneau()


func ouvrir_panneau() -> void:
	if panneau_ouvert() or _jeu == null or _jeu.partie == null:
		return
	_fenetre_panneau = Window.new()
	_fenetre_panneau.name = "FenetrePanneau"
	_regler_fenetre(_fenetre_panneau)
	# Vraie fenêtre « surgissante » : un clic ailleurs sur la bande la referme (close_requested), et ce clic-là ne
	# fait rien d'autre. Intégrée à la bande (sans écran), elle reste une fenêtre simple, que seul le bouton ferme.
	_fenetre_panneau.popup_window = not get_tree().root.gui_embed_subwindows
	_fenetre_panneau.size = _taille_panneau()
	_fenetre_panneau.content_scale_size = Panneau.TAILLE
	_fenetre_panneau.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	_panneau = Panneau.new()
	_panneau.preparer(_jeu.partie, collection, reglages, demarrage)
	_panneau.fiche_mon.service = _jeu.service_inventaire()
	_panneau.fiche_mon.modification.connect(_jeu.enregistrer)
	_panneau.fermeture_demandee.connect(fermer_panneau)
	_panneau.reglage_change.connect(_sur_reglage_change)
	_fenetre_panneau.close_requested.connect(fermer_panneau)
	_fenetre_panneau.add_child(_panneau)
	add_child(_fenetre_panneau)
	_fenetre_panneau.position = _position_panneau()
	_fenetre_panneau.show()
	queue_redraw()


func fermer_panneau() -> void:
	if _fenetre_panneau == null:
		return
	_fenetre_panneau.hide()
	_fenetre_panneau.queue_free()
	_fenetre_panneau = null
	_panneau = null
	queue_redraw()


func _taille_panneau() -> Vector2i:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_SUBWINDOWS):
		return Panneau.TAILLE
	var disponible := DisplayServer.screen_get_usable_rect(DisplayServer.get_primary_screen()).size
	disponible.y -= Bande.HAUTEUR + ECART
	var facteur := minf(1.0, minf(float(disponible.x) / Panneau.TAILLE.x, float(disponible.y) / Panneau.TAILLE.y))
	return Vector2i(Vector2(Panneau.TAILLE) * facteur) if facteur > 0 else Panneau.TAILLE


## Coin haut-gauche du panneau, en coordonnées d'écran : calé à droite sur le bouton, au-dessus de la bande
## (en dessous si la barre des tâches est en haut de l'écran).
func _position_panneau() -> Vector2i:
	var droite: float = centre_du_bouton().x + DEMI_ZONE_BOUTON
	return _hors_de_la_bande(int(droite) - _fenetre_panneau.size.x, _fenetre_panneau.size)


func _hors_de_la_bande(x_bande: int, taille: Vector2i) -> Vector2i:
	var fenetre: Window = get_window()
	var ecran: int = DisplayServer.get_primary_screen()
	return position_hors_bande(Rect2i(fenetre.position, fenetre.size),
		Rect2i(DisplayServer.screen_get_position(ecran), DisplayServer.screen_get_size(ecran)), x_bande, taille)


## Coin haut-gauche (écran) d'une fenêtre de `taille` posée contre la bande `bande` (rectangle d'écran), à `x_bande`
## pixels de son bord gauche, sans en dépasser les bords : au-dessus de la bande, ou en dessous si la bande est dans
## la moitié haute de l'écran (barre des tâches en haut). Jamais par-dessus la bande.
static func position_hors_bande(bande: Rect2i, ecran: Rect2i, x_bande: int, taille: Vector2i) -> Vector2i:
	var x: int = clampi(bande.position.x + x_bande, bande.position.x, maxi(bande.position.x, bande.end.x - taille.x))
	if bande.position.y < ecran.position.y + floori(ecran.size.y / 2.0):
		return Vector2i(x, bande.end.y + ECART)
	return Vector2i(x, bande.position.y - taille.y - ECART)


func _regler_fenetre(fenetre: Window) -> void:
	fenetre.visible = false
	fenetre.title = "Taskbar Mon"
	fenetre.borderless = true
	fenetre.transparent = true
	fenetre.transparent_bg = true
	fenetre.unresizable = true
	# Rattachée à la bande : pas de bouton à elle dans la barre des tâches, toujours au-dessus de la bande.
	fenetre.transient = true
	fenetre.wrap_controls = false


func _sur_reglage_change(cle: String) -> void:
	match cle:
		"son", "langue":
			reglages.appliquer()
		"bande_masquee":
			_appliquer_bande_masquee()
	reglages.enregistrer(_chemin_reglages)


## Bande masquée : créatures, postes et couveuse cachés, et leurs zones rendent les clics (scripts/bande.gd ne
## garde que ce qui est visible). Le jeu continue ; seul le bouton reste, pour revenir.
func _appliquer_bande_masquee() -> void:
	var visible_: bool = not reglages.bande_masquee
	if _jeu != null:
		_jeu.visible = visible_
	if _creatures != null:
		_creatures.visible = visible_
	if not visible_:
		survoler(Vector2(-1.0, -1.0))


# --- L'infobulle -------------------------------------------------------------------------------------------------

## La souris est en `point` (coordonnées de la bande ; x < 0 : elle est sortie).
func survoler(point: Vector2) -> void:
	var trouvee: CreatureJeu = creature_sous(point) if point.x >= 0.0 else null
	if trouvee == _survolee:
		return
	_survolee = trouvee
	if trouvee == null or not _montrer_infobulle(trouvee):
		_survolee = null
		if _fenetre_infobulle != null:
			_fenetre_infobulle.hide()


## La créature (de l'équipe, ou la sauvage) sous ce point, la plus proche s'il y en a plusieurs.
func creature_sous(point: Vector2) -> CreatureJeu:
	var meilleure: CreatureJeu = null
	var distance: float = INF
	for c: CreatureJeu in _creatures_visibles():
		if c.contient(point) and absf(c.global_position.x - point.x) < distance:
			meilleure = c
			distance = absf(c.global_position.x - point.x)
	return meilleure


func infobulle() -> Infobulle:
	return _infobulle


func infobulle_visible() -> bool:
	return _fenetre_infobulle != null and _fenetre_infobulle.visible


func _creatures_visibles() -> Array[CreatureJeu]:
	var liste: Array[CreatureJeu] = []
	for parent: Node in [_creatures, _jeu]:
		if parent == null or not (parent as CanvasItem).is_visible_in_tree():
			continue
		for enfant: Node in parent.get_children():
			if enfant is CreatureJeu and not enfant.is_queued_for_deletion():
				liste.append(enfant as CreatureJeu)
	return liste


func _montrer_infobulle(c: CreatureJeu) -> bool:
	var fiche: Dictionary = _jeu.partie.especes.get(c.espece_id, {})
	if fiche.is_empty():
		return false
	var niveau: int = _niveau_sauvage
	var stade: int = c.stade
	var variante: int = c.variante
	if not c.sauvage:
		var creature: Dictionary = _jeu.partie.trouver(c.uid)
		if creature.is_empty():
			return false
		niveau = int(creature["niveau"])
		stade = int(creature["stade"])
		variante = int(creature["variante"])
	if _fenetre_infobulle == null:
		_fenetre_infobulle = Window.new()
		_fenetre_infobulle.name = "FenetreInfobulle"
		_regler_fenetre(_fenetre_infobulle)
		# Elle ne prend ni le focus ni les clics : la souris reste à la créature dessous.
		_fenetre_infobulle.unfocusable = true
		_fenetre_infobulle.mouse_passthrough = true
		_infobulle = Infobulle.new()
		_fenetre_infobulle.add_child(_infobulle)
		add_child(_fenetre_infobulle)
	_infobulle.montrer(fiche, niveau, stade, variante, c.sauvage)
	_fenetre_infobulle.size = Vector2i(_infobulle.get_combined_minimum_size().ceil())
	_placer_infobulle()
	_fenetre_infobulle.show()
	return true


func _placer_infobulle() -> void:
	if _fenetre_infobulle == null or _survolee == null:
		return
	var taille: Vector2i = _fenetre_infobulle.size
	_fenetre_infobulle.position = _hors_de_la_bande(int(_survolee.global_position.x) - floori(taille.x / 2.0), taille)


func _sur_sauvage_apparue(sauvage: Dictionary) -> void:
	_niveau_sauvage = int(sauvage.get("niveau", 1))
