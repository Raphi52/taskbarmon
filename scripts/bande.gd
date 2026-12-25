## Fenêtre Windows du jeu. Sans inventaire fiable de la barre, rester dans la zone utile.
## Godot applique la région de clic au dessin aussi sous Windows (SetWindowRgn).
extends Node2D

## La bande vient d'être posée ou reposée (taille en pixels) : le jeu y range ses postes et ses créatures.
signal place_changee(taille: Vector2i)

const Reglages := preload("res://scripts/interface/reglages.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")
const VERGER := preload("res://assets/caravane/verger.png")
const ENCRE := Color("39221c")
const FAUVE := Color("8a4224")
const OR := Color("ffdc89")
const IVOIRE := Color("fff5d4")
static var _cuir: GradientTexture2D
static var _police: SystemFont
static var _encrage: ShaderMaterial
const LIGNE := 48
const POIGNEE := 14
## Patte et poignée droite, avec le même écart de 2 px qu'à gauche.
const COMMANDES := 53
var _compacte := false
var _lignes := 1
var _barre: Dictionary = {}
var _contour_a_mesurer := true

const PleinEcran := preload("res://scripts/plein_ecran.gd")
## Posé par le banc de tests seulement : une vidéo ou un Bureau à distance en plein écran sur le PC masquait la bande et
## fermait le panneau au milieu d'un test.
const REGLAGE_IGNORER_PLEIN_ECRAN := "taskbar_mon/ignorer_plein_ecran"
const Session := preload("res://scripts/session.gd")
const CreatureProvisoire := preload("res://scripts/creature_provisoire.gd")
const CreatureJeu := preload("res://scripts/jeu/creature_jeu.gd")

## Hauteur du grand format.
const HAUTEUR := 64
## Les créatures marchent sur cette ligne (pixels depuis le haut de la bande).
const SOL := 58.0
## Les zones cliquables suivent une grille : la région de la fenêtre ne change que tous les quelques pas.
const GRILLE_CLIC := 8
## Position d'une bande masquée : en dehors de tout écran.
const POSITION_MASQUEE := Vector2i(-32000, -32000)
## Nœuds de ce groupe (scripts/jeu/jeu.gd) : intervalles_clic() donne leurs zones visibles et cliquables en plus
## des créatures (postes, couveuse, sauvage), car hors de la région de la fenêtre rien n'est dessiné.
const GROUPE_ZONES := &"zones_de_clic"
## Toutes les secondes : plein écran ? zone utile changée (barre des tâches déplacée, autre résolution) ? jeu relancé ?
const PERIODE_SURVEILLANCE := 1.0
## Deux sondages stables avec un DPI différent de Godot avant de relancer proprement (laisse finir une reconnexion RDP).
const SEUIL_RELANCE_DPI := 2
## Transmis au processus relancé pour couper toute boucle si Windows force malgré tout le DPI précédent.
const ENV_RELANCE_DPI := "TASKBARMON_RELANCE_DPI"

@onready var _creatures: Node2D = $Creatures
@onready var _fermeture_auto := get_tree().auto_accept_quit

var _rect_bande: Rect2i = Rect2i()
var _sonde: PleinEcran = PleinEcran.new()
var _masquee: bool = false
var _attente: float = 0.0
var _polygone: PackedVector2Array = PackedVector2Array()
## « --zones » après « -- » : la bande se teinte, pour voir les zones qui gardent les clics.
var _montrer_zones: bool = OS.get_cmdline_user_args().has("--zones")
var _echelle_decalee: bool = false
var _dpi_observe: int = 0
var _decalages_dpi: int = 0
var _dpi_relance_echec: int = 0
var _relance_demandee: bool = false
var _lanceur_relance: Callable = Callable()


## Rectangle de la bande, en coordonnées d'écran, à partir de la zone utile (écran moins barre des tâches).
## La barre des tâches est le côté de l'écran que la zone utile laisse libre : la bande se colle à elle,
## en bas d'ordinaire, en haut si la barre est en haut. Barre à gauche, à droite ou masquée : en bas.
static func calculer_rect_bande(zone_utile: Rect2i, ecran: Rect2i, hauteur: int) -> Rect2i:
	var h: int = mini(hauteur, zone_utile.size.y)
	var barre_en_haut: bool = zone_utile.position.y > ecran.position.y and zone_utile.end.y >= ecran.end.y
	var y: int = zone_utile.position.y if barre_en_haut else zone_utile.end.y - h
	return Rect2i(zone_utile.position.x, y, zone_utile.size.x, h)


## Formes réservées à des contrôles disjoints. Un rectangle arrondi, y compris un disque,
## ne doit pas intercepter un clic dans les coins transparents de son cadre.
class ZoneArrondie:
	var cadre: Rect2
	var rayon: float

	func _init(rect: Rect2, r: float) -> void:
		cadre = rect
		rayon = r


## Région de la fenêtre qui garde les clics : une bande verticale [gauche, droite] par créature, sur toute la
## hauteur, élargie à la grille. Godot ne prend qu'UN polygone, rempli en mode « pair-impair » (un recouvrement
## y ferait un trou) : les bandes sont donc fusionnées, puis reliées par des allers-retours d'épaisseur nulle
## le long du bas de la fenêtre. Liste vide : un seul pixel garde les clics (un polygone vide, pour Godot,
## voudrait dire « toute la fenêtre garde les clics »).
static func polygone_clics(intervalles: Array, largeur: int, hauteur: int, grille: int) -> PackedVector2Array:
	var bandes: Array[Vector2i] = []
	var contours: Array[ZoneArrondie] = []
	for zone: Variant in intervalles:
		if zone is ZoneArrondie:
			contours.append(zone)
			continue
		var intervalle: Vector2 = zone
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
	if fusion.is_empty() and contours.is_empty():
		return PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	var points := PackedVector2Array()
	for bande: Vector2i in fusion:
		points.append(Vector2(bande.x, hauteur))
		points.append(Vector2(bande.x, 0))
		points.append(Vector2(bande.y, 0))
		points.append(Vector2(bande.y, hauteur))
	if not points.is_empty() and not contours.is_empty():
		points.append(points[0])
	for zone: ZoneArrondie in contours:
		ajouter_contour(points, zone.cadre, zone.rayon)
	return points


## La portion libre est calculée en pixels physiques, à partir de la barre réellement observée.
## Les conteneurs et les boutons peuvent se recouvrir. Ne jamais supposer que le centre est libre.
static func emplacements(barre: Dictionary, largeur: int, dpi: int) -> Array[Vector2i]:
	var libres: Array[Vector2i] = []
	var commandes: Array[Vector2i] = []
	var marge := maxi(4, ceili(dpi / 24.0))
	for plage: Variant in barre.get("occupes", []):
		if not plage is Array or plage.size() != 2 or plage[1] <= plage[0]:
			return libres
		commandes.append(Vector2i(int(plage[0]) - marge, int(plage[1]) + marge))
	if commandes.is_empty():
		return libres
	commandes.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x)
	var gauche := marge
	for zone: Vector2i in commandes:
		if zone.x > gauche:
			libres.append(Vector2i(gauche, mini(zone.x, largeur - marge)))
		gauche = maxi(gauche, zone.y)
	if gauche < largeur - marge:
		libres.append(Vector2i(gauche, largeur - marge))
	return libres


## Hauteur physique d'une rangée compacte pour cette échelle Windows (48 à 100 %, 72 à 150 %, 96 à 200 %).
static func hauteur_ligne(dpi: int) -> int:
	return roundi(LIGNE * maxf(1.0, float(dpi) / 96.0))


## Plus grande hauteur <= plafond qui conserve au moins Reglages.LARGEUR_MIN pixels logiques dans cette largeur.
static func _hauteur_adaptee(largeur: int, plafond: int) -> int:
	var max_sans_ecraser := floori(float(largeur) * LIGNE / Reglages.LARGEUR_MIN)
	var min_ligne := mini(LIGNE, plafond)
	return clampi(max_sans_ecraser, min_ligne, plafond)


## Vrai DPI de l'écran principal rapporté par la sonde native (0 si absent ou invalide).
static func dpi_sonde(etat: Dictionary) -> int:
	var dpi: int = int(etat.get("dpi_principal", 0))
	if dpi <= 0:
		var barre: Variant = etat.get("barre", {})
		if barre is Dictionary:
			dpi = int((barre as Dictionary).get("dpi", 0))
	return dpi if dpi >= 48 and dpi <= 960 else 0


## Vrai si l'échelle réelle de Windows ne correspond plus à celle figée par Godot au démarrage.
static func echelle_decalee(etat: Dictionary, dpi_godot: int) -> bool:
	var reel := dpi_sonde(etat)
	return reel > 0 and dpi_godot > 0 and reel != dpi_godot


static func position_compacte(utile: Rect2i, ecran: Rect2i, barre: Dictionary, r: Reglages, dpi: int) -> Rect2i:
	var lignes := 2 if r.vue == "deux" else 1
	var h_echelle := hauteur_ligne(dpi)
	var hauteur := ecran.end.y - utile.end.y
	if not r.au_dessus and hauteur >= 40 and hauteur == int(barre.get("hauteur", 0)) \
			and utile.size.x == ecran.size.x and int(barre.get("largeur", ecran.size.x)) == ecran.size.x \
			and dpi == int(barre.get("dpi", 0)):
		var h_barre := mini(h_echelle, hauteur)
		var facteur_barre := maxf(1.0, float(h_barre) / float(LIGNE))
		var w_barre := mini(roundi(r.largeur * facteur_barre), utile.size.x)
		var libres := emplacements(barre, utile.size.x, dpi)
		# Garder la largeur souhaitée si un emplacement la permet. Sinon,
		# ajuster seulement la fenêtre, sans modifier la préférence du joueur.
		if not r.largeur_manuelle:
			var disponible := 0
			for libre: Vector2i in libres:
				disponible = maxi(disponible, libre.y - libre.x)
			if disponible >= Reglages.LARGEUR_MIN:
				w_barre = mini(w_barre, disponible)
		var h := _hauteur_adaptee(w_barre, h_barre) * lignes
		if h <= ecran.size.y:
			var x_cible := clampi(r.decalage, 0, utile.size.x - w_barre)
			var meilleur := -1
			for libre: Vector2i in libres:
				if libre.y - libre.x < w_barre:
					continue
				var candidat := clampi(x_cible, libre.x, libre.y - w_barre)
				if meilleur < 0 or absi(candidat - x_cible) < absi(meilleur - x_cible):
					meilleur = candidat
			if meilleur >= 0:
				return Rect2i(ecran.position.x + meilleur, ecran.end.y - h, w_barre, h)
	var facteur_repli := maxf(1.0, float(h_echelle) / float(LIGNE))
	var w := mini(roundi(r.largeur * facteur_repli), utile.size.x)
	var h_repli := _hauteur_adaptee(w, h_echelle) * lignes
	var x := clampi(r.decalage, 0, utile.size.x - w)
	var rect := calculer_rect_bande(utile, ecran, h_repli)
	rect.position.x += x
	rect.size.x = w
	return rect


## Les poignées, le décor et les deux boutons ont chacun leur contour. Le trajet entre
## deux formes est parcouru dans les deux sens : il n'ajoute aucun pixel sous Windows.
static func ajouter_contour(polygone: PackedVector2Array, cadre: Rect2, rayon: float) -> void:
	var coins := cadre.grow(-rayon)
	var centres := [coins.position, Vector2(coins.end.x, coins.position.y), coins.end,
		Vector2(coins.position.x, coins.end.y)]
	var debut := polygone.size()
	for i: int in 4:
		for j: int in 7:
			var angle := PI + (i + j / 6.0) * PI * 0.5
			polygone.append((centres[i] + Vector2.from_angle(angle) * rayon).round())
	polygone.append(polygone[debut])
	if debut > 0:
		polygone.append(polygone[0])


static func cadre_jeu(largeur: float, y: float = 0.0) -> Rect2:
	return Rect2(POIGNEE + 2, y, largeur - POIGNEE - 2 - COMMANDES, LIGNE)


static func cadre_poignee(largeur: float, droite: bool, y: float) -> Rect2:
	return Rect2(largeur - POIGNEE if droite else 0.0, y + 6, POIGNEE, LIGNE - 12)


static func police() -> Font:
	if _police == null:
		_police = SystemFont.new()
		_police.font_names = PackedStringArray(["Georgia"])
		_police.font_weight = 700
		_police.fallbacks = [preload(Reglages.Langues.CHEMIN_POLICE)]
	return _police


## À vingt pixels, le trait original du portrait se fond dans le verger.
## Reprendre l'alpha filtré à un pixel de la silhouette, sans toucher aux
## étoiles, à la teinte des rares ou aux portraits des autres fenêtres.
static func encrage() -> ShaderMaterial:
	if _encrage == null:
		_encrage = CreatureJeu.materiau_portrait(true, 0.0)
	return _encrage


## Le cadrage du verger suit le format de la rangée. Les coins restent réellement
## transparents, y compris dans le masque de clics que Windows déduit des pixels.
static func placer_verger(fond: Polygon2D, cadre: Rect2, parcours := 0.0) -> void:
	fond.texture = VERGER
	fond.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# Au-delà du tableau, la prairie se poursuit en miroir, sans coupure.
	fond.texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	fond.antialiased = true
	fond.z_index = -1
	fond.z_as_relative = false
	fond.polygon = Lisse.points_rect(cadre, 9.0)
	defiler_verger(fond, cadre, parcours)


## Le paysage glisse vers la gauche quand l'équipe avance : `parcours` en pixels
## de bande. Seuls les UV changent, ni la forme ni la texture.
static func defiler_verger(fond: Polygon2D, cadre: Rect2, parcours: float) -> void:
	var taille := VERGER.get_size()
	# Cadrer la clairière sous les pieds même à 320 px : en réduisant tout
	# le paysage à cette largeur, les feuillages recouvrent les silhouettes.
	var zoom := maxf(cadre.size.x / taille.x, 0.66)
	var origine := (taille - cadre.size / zoom) * Vector2(0.35, 0.73)
	origine.x += fposmod(parcours / zoom, taille.x * 2.0)
	var uv := PackedVector2Array()
	for point: Vector2 in fond.polygon:
		uv.append(origine + (point - cadre.position) / zoom)
	fond.uv = uv


static func cuir(cible: CanvasItem, cadre: Rect2, bord := OR) -> void:
	if _cuir == null:
		_cuir = GradientTexture2D.new()
		_cuir.gradient = Gradient.new()
		_cuir.gradient.colors = PackedColorArray([FAUVE, ENCRE])
		_cuir.fill_to = Vector2.DOWN
	Lisse.rect(cible, cadre, ENCRE, 5)
	Lisse.rect(cible, cadre.grow(-1), bord, 4)
	Lisse.rect(cible, cadre.grow(-2), FAUVE, 3)
	cible.draw_texture_rect(_cuir, cadre.grow(-2.5), false)


func _ready() -> void:
	# Une fermeture Windows doit aussi attendre l'écriture complète du profil.
	get_tree().auto_accept_quit = false
	# La fenêtre racine est bornée à 64 × 64 à sa création par SceneTree.
	# https://github.com/godotengine/godot/blob/master/scene/main/scene_tree.cpp
	get_window().min_size = Vector2i(64, 32)
	_lire_relance_dpi()
	if DisplayServer.get_name() != "headless":
		RenderingServer.frame_post_draw.connect(_apres_dessin)
	_sonde.demarrer(PleinEcran.chemin_sonde())
	replacer()


func _lire_relance_dpi(dpi_actuel: int = -1) -> void:
	var cible := OS.get_environment(ENV_RELANCE_DPI).to_int()
	if cible <= 0:
		return
	OS.set_environment(ENV_RELANCE_DPI, "")
	var courant := dpi_actuel if dpi_actuel > 0 else DisplayServer.screen_get_dpi(DisplayServer.get_primary_screen())
	if courant > 0 and cible != courant:
		_dpi_relance_echec = cible


func echelle_est_decalee() -> bool:
	return _echelle_decalee


func _process(delta: float) -> void:
	_attente -= delta
	if _attente <= 0.0:
		_attente = PERIODE_SURVEILLANCE
		var etat := _sonde.interroger()
		_barre = etat.get("barre", {})
		if _suivre_echelle(etat):
			return
		_masquer(not bool(ProjectSettings.get_setting(REGLAGE_IGNORER_PLEIN_ECRAN, false)) and PleinEcran.est_plein_ecran(etat))
		replacer()
		if Session.repondre():
			$Interface.ouvrir_panneau()
	if _montrer_zones and not _masquee and not _compacte:
		_mettre_a_jour_clics()


## Surveille l'échelle réelle Windows (sonde PerMonitorV2) face à celle figée par Godot.
## Retourne vrai si une relance propre vient d'être déclenchée.
func _suivre_echelle(etat: Dictionary, dpi_actuel: int = -1) -> bool:
	var dpi_godot := dpi_actuel if dpi_actuel > 0 else DisplayServer.screen_get_dpi(DisplayServer.get_primary_screen())
	var reel := dpi_sonde(etat)
	var decale := reel > 0 and dpi_godot > 0 and reel != dpi_godot
	_echelle_decalee = decale
	if not decale:
		_dpi_observe = 0
		_decalages_dpi = 0
		return false
	$Interface.annuler_geste(false)
	if _relance_demandee or reel == _dpi_relance_echec:
		return false
	if reel == _dpi_observe:
		_decalages_dpi += 1
	else:
		_dpi_observe = reel
		_decalages_dpi = 1
	if _decalages_dpi < SEUIL_RELANCE_DPI:
		return false
	return _relancer_pour_echelle(reel)


func _peut_relancer() -> bool:
	if _lanceur_relance.is_valid():
		return true
	if DisplayServer.get_name() == "headless" or not OS.has_feature("template"):
		return false
	return not OS.get_cmdline_user_args().has("--demo")


func _arguments_relance() -> PackedStringArray:
	var user_args := OS.get_cmdline_user_args()
	if user_args.is_empty():
		return PackedStringArray()
	var args := PackedStringArray(["--"])
	args.append_array(user_args)
	return args


func _relancer_pour_echelle(dpi_cible: int) -> bool:
	if not _peut_relancer():
		return false
	var jeu: Node = get_node_or_null("Jeu")
	if jeu == null or bool(jeu.get("profil_suspendu")):
		return false
	var tirage: Variant = jeu.get("_tirage")
	if tirage is Dictionary and not (tirage as Dictionary).is_empty():
		return false
	var exe := OS.get_executable_path()
	if not _lanceur_relance.is_valid() and not FileAccess.file_exists(exe):
		return false
	if not bool(jeu.call("preparer_sortie")):
		return false
	_relance_demandee = true
	$Interface.fermer_panneau()
	$Interface.annuler_geste(false)
	_sonde.arreter()
	Session.liberer()
	var env_precedent := OS.get_environment(ENV_RELANCE_DPI)
	OS.set_environment(ENV_RELANCE_DPI, str(dpi_cible))
	var args := _arguments_relance()
	var pid: int = int(_lanceur_relance.call(exe, args)) if _lanceur_relance.is_valid() else OS.create_process(exe, args)
	if _lanceur_relance.is_valid():
		OS.set_environment(ENV_RELANCE_DPI, env_precedent)
		return pid > 0
	if pid <= 0:
		push_warning("Relance automatique après changement d'échelle impossible : %s" % exe)
		return false
	get_tree().quit()
	return true


## Les contours de la vue compacte sont fixes. En grand format, le fond est transparent
## et les silhouettes bougent. Prendre l'image finale, effets et trous compris, sans
## réintroduire les anciens rectangles de clic sur toute la hauteur des postes.
func _apres_dessin() -> void:
	if _masquee or _montrer_zones:
		return
	if not _contour_a_mesurer and (_compacte or $Interface.reglages.bande_masquee):
		return
	var image := get_viewport().get_texture().get_image()
	if image != null and image.get_size() == _rect_bande.size:
		_appliquer_contour(contour_image(image))
		_contour_a_mesurer = false


## Le masque de Godot se lit par plages de pixels opaques (0 ou 255 en L8).
## Les segments de retour sur la même ligne n'ont pas d'épaisseur dans la région Windows.
static func contour_image(image: Image) -> PackedVector2Array:
	var masque := BitMap.new()
	masque.create_from_image_alpha(image, 0.0)
	var pixels := masque.convert_to_image().get_data()
	var largeur := image.get_width()
	var points := PackedVector2Array()
	# Prolonger les rectangles identiques sur les lignes contiguës limite le
	# nombre de sommets transmis à Windows à chaque image du grand format.
	var bas := {}
	var ligne := -1
	var debut := pixels.find(255)
	while debut >= 0:
		var fin := pixels.find(0, debut)
		if fin < 0:
			fin = pixels.size()
		while debut < fin:
			var x := debut % largeur
			var y := floori(float(debut) / largeur)
			var nombre := mini(fin - debut, largeur - x)
			var plage := Vector2i(x, x + nombre)
			var index: int = bas.get(plage, -1)
			if index >= 0 and points[index].y == y:
				points[index] = Vector2(x, y + 1)
				points[index + 1] = Vector2(x + nombre, y + 1)
			else:
				if ligne != y:
					if ligne >= 0:
						points.append(Vector2(0, ligne))
					points.append(Vector2(0, y))
					ligne = y
				points.append(Vector2(x, y))
				bas[plage] = points.size()
				points.append(Vector2(x, y + 1))
				points.append(Vector2(x + nombre, y + 1))
				points.append(Vector2(x + nombre, y))
			debut += nombre
		debut = pixels.find(255, fin) if fin < pixels.size() else -1
	# Un tableau vide signifie « toute la fenêtre » pour Godot.
	if points.is_empty():
		return PackedVector2Array([Vector2(-2, -2), Vector2(-1, -2), Vector2(-1, -1)])
	points.append(Vector2(0, ligne))
	return points


func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_WM_CLOSE_REQUEST:
		$Interface._quitter()


func _exit_tree() -> void:
	get_tree().auto_accept_quit = _fermeture_auto
	_sonde.arreter()


func _unhandled_input(evenement: InputEvent) -> void:
	var clic := evenement as InputEventMouseButton
	if _masquee or clic == null or not clic.pressed or clic.button_index != MOUSE_BUTTON_LEFT:
		return
	var creature = $Interface.creature_sous(clic.position)
	if creature != null and not creature.sauvage:
		creature.coup_de_pouce()
		get_viewport().set_input_as_handled()


func _draw() -> void:
	if _montrer_zones:
		draw_rect(Rect2(Vector2.ZERO, Vector2(_rect_bande.size)), Color(1.0, 0.85, 0.2, 0.35))


## L'écran, son échelle et les commandes de la barre sont relus même après le lancement.
func replacer(force := false) -> void:
	var numero := DisplayServer.get_primary_screen()
	var utile := DisplayServer.screen_get_usable_rect(numero)
	if not utile.has_area():
		return
	var ecran := Rect2i(DisplayServer.screen_get_position(numero), DisplayServer.screen_get_size(numero))
	var r: Reglages = $Interface.reglages
	var rect := calculer_rect_bande(utile, ecran, HAUTEUR) if r.vue == "grand" else \
		position_compacte(utile, ecran, _barre, r, DisplayServer.screen_get_dpi(numero))
	if force or rect != _rect_bande or get_window().size != rect.size or (not _masquee and get_window().position != rect.position):
		poser(rect)


func poser(rect: Rect2i) -> void:
	_rect_bande = rect
	_compacte = $Interface.reglages.vue != "grand"
	_lignes = 2 if $Interface.reglages.vue == "deux" else 1
	var fenetre := get_window()
	var logique := rect.size
	if _compacte:
		logique.y = LIGNE * _lignes
		logique.x = maxi(Reglages.LARGEUR_MIN, roundi(float(rect.size.x) * logique.y / rect.size.y))
	fenetre.content_scale_size = logique
	fenetre.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS if logique != rect.size else Window.CONTENT_SCALE_MODE_DISABLED
	if fenetre.size != rect.size:
		fenetre.size = rect.size
	if not _masquee:
		fenetre.position = rect.position
	queue_redraw()
	place_changee.emit(logique)
	_mettre_a_jour_clics()


func _masquer(masquer: bool) -> void:
	if masquer == _masquee:
		return
	_masquee = masquer
	get_window().position = POSITION_MASQUEE if masquer else _rect_bande.position
	if masquer:
		$Interface.annuler_geste()


## Seul ce qui est visible garde les clics : une zone cachée (bande masquée par le joueur, interface) les rend.
func _mettre_a_jour_clics() -> void:
	_contour_a_mesurer = true
	if _compacte:
		var taille := get_window().content_scale_size
		var contour := polygone_clics($Interface.intervalles_clic(), taille.x, taille.y, 1)
		if taille != _rect_bande.size:
			for i: int in contour.size():
				contour[i] = (contour[i] * Vector2(_rect_bande.size) / Vector2(taille)).round()
		_appliquer_contour(contour)
		return
	if not _montrer_zones and DisplayServer.get_name() != "headless":
		# Avant le premier dessin du grand format, seule la patte accepte les clics.
		_appliquer_contour(polygone_clics($Interface.intervalles_clic(), _rect_bande.size.x, HAUTEUR, 1))
		return
	var intervalles: Array = []
	for creature: CreatureProvisoire in _liste_creatures():
		if creature.is_visible_in_tree():
			intervalles.append(creature.intervalle_clic())
	for zone: Node in get_tree().get_nodes_in_group(GROUPE_ZONES):
		if zone is CanvasItem and not (zone as CanvasItem).is_visible_in_tree():
			continue
		intervalles.append_array(zone.call("intervalles_clic"))
	var polygone: PackedVector2Array = polygone_clics(intervalles, _rect_bande.size.x, _rect_bande.size.y, GRILLE_CLIC)
	_appliquer_contour(polygone)


func _appliquer_contour(polygone: PackedVector2Array) -> void:
	if polygone != _polygone:
		_polygone = polygone
		get_window().mouse_passthrough_polygon = polygone


func _liste_creatures() -> Array[CreatureProvisoire]:
	var liste: Array[CreatureProvisoire] = []
	for enfant: Node in _creatures.get_children():
		if enfant is CreatureProvisoire:
			liste.append(enfant as CreatureProvisoire)
	return liste
