## Vue en direct de l'expédition. Les secondes, les coups, les récompenses et
## les rencontres appartiennent exclusivement à Partie. L'arrivée est jouée
## uniquement si la page était ouverte lors du dernier coup.
extends Control

signal voir_carnet(numero: int)
signal voir_fiche(uid: int)

const Partie := preload("res://scripts/jeu/partie.gd")
const Affichage := preload("res://scripts/jeu/affichage_aventure.gd")
const CarnetVoyage := preload("res://scripts/interface/carnet_voyage.gd")
const Creature := preload("res://scripts/jeu/creature_jeu.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const Pose := preload("res://scripts/interface/pose.gd")
const Paysage := preload("res://scripts/interface/paysage_aventure.gd")
const Objets := preload("res://scripts/interface/objets_equipement.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")
const Lueur := preload("res://scripts/interface/lueur.gd")
const Pousse := preload("res://scripts/interface/pousse.gd")
const Combat := preload("res://scripts/interface/mise_en_scene.gd")
const DUREE_ACCUEIL := 1.65
const REPERE := Paysage.CADRE
## Les quatre cartes blanches posées sur le paysage (art/cible/aventure.png).
const CADRE_NIVEAU := Rect2(112, 14, 356, 98)
const CADRE_CIBLE := Rect2(802, 14, 290, 66)
const CADRE_EQUIPE := Rect2(112, 522, 250, 66)
const CADRE_CARNET := Rect2(802, 522, 384, 66)
## Le reçu passe entre l'équipe et le carnet, sous les pieds.
const CADRE_GAIN := Rect2(374, 556, 416, 32)
enum Etat { VIDE, COMBAT, GISEMENT, CAPTURE, VICTOIRE, REVERS }
## Milieu des pieds puis place laissée au dessin (largeur, hauteur), dans l'ordre u0, u1, u2 et cible.
const PLACES: Array[Rect2] = [
	Rect2(622, 500, 250, 272), Rect2(392, 504, 203, 236), Rect2(200, 412, 176, 200), Rect2(968, 500, 330, 330)
]
## À un ou deux, chacun prend la place libre.
const SEUL: Array[Rect2] = [Rect2(500, 500, 330, 330), PLACES[1], PLACES[2], PLACES[3]]
const DUO: Array[Rect2] = [Rect2(606, 500, 280, 300), Rect2(300, 502, 240, 270), PLACES[2], PLACES[3]]
## Seul un boss occupe toute sa place.
const PART_ENNEMI := 0.86
const PART_GISEMENT := 0.70
## Un Mon qui respire ou sautille ne touche pas ce qui flotte au-dessus de lui.
const MARGE_REPERE := 20.0
## Le trio se resserre pour accueillir le compagnon. Ce tableau ne modifie
## jamais la composition de l'équipe de combat.
const ACCUEIL: Array[Rect2] = [
	Rect2(545, 496, 205, 230), Rect2(362, 502, 158, 190), Rect2(200, 440, 150, 172), Rect2(735, 494, 190, 225)
]

var partie: Partie
var equipe: Array[Creature] = []
var adversaire := Creature.new()
var compagnon := Creature.new()
## Un bouton invisible sur chacun de nos Mons, le trio puis le compagnon recueilli.
var prises: Array[Prise] = []
var gisement := TextureRect.new()
## Dégâts du coup à l'écran, 0 dès que son chiffre s'efface.
var degats: int:
	get:
		return combat.degats_affiches()
var combat: Combat
var vie := 0
var restant := 0
var total := 0
var niveau := 0
var etape := 0
var titre := ""
var gain := ""
var carnet := Button.new()
var _embleme := Control.new()
var _destination := 0
var _tampons := PackedStringArray()
var etat := Etat.VIDE
var nom_carte := ""
var specialite := ""
var _batiment: Texture2D
var _boss := ""
var _parcours: Array[Texture2D] = []
## Métier de chaque étape de récolte, vide pour un combat, et son icône.
var _metiers: Array[String] = []
var _icones: Array[Texture2D] = []
var _paysage := Paysage.new()
var _accueil := DUREE_ACCUEIL
var _nom_equipe := ""
## Palier de la carte montrée, et palier ouvert par la victoire en cours de bilan (0 sinon).
var ascension := 1
var _palier_ouvert := 0
## Essence du biome de la carte jouée (donnees/aventure.json, biomes), null hors biome.
var essence: Texture2D
## Le dernier butin de biome (Essence ou pièce tombée sur un boss), vide tant que rien n'est tombé.
var dernier_butin := {}
var _repos := ""
var _temps := 0.0
var _delta := 0.0
var _acteurs: Array[Combat.Acteur] = []
## Place de chaque ombre avant l'élan de son Mon.
var _sols: Array[Rect2] = [Rect2(), Rect2(), Rect2(), Rect2()]
var _affiche := []
var _rencontre := -1
var _vu := 0
var _socles: Array[Control] = []
## Largeur et hauteur laissées à chaque dessin, dans le repère de la page.
var _places: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var _coeurs := Node2D.new()
var _indications := Control.new()
var _lettres := Style.fonte(800)
var _titres := Style.fonte(900)
## Les deux lignes et le livre du bouton Carnet ; `carnet.text` les répète pour le lecteur d'écran.
var ligne_carnet := Pose.texte(carnet, Rect2(70, 11, 278, 24), 15, Style.ENCRE, true, HORIZONTAL_ALIGNMENT_LEFT)
var ligne_objectif := Pose.texte(carnet, Rect2(70, 33, 278, 22), 14, Style.SECONDAIRE, false, HORIZONTAL_ALIGNMENT_LEFT)
var _secondes_repos := 0
## Les PNG HD sont carrés. La page ajuste la silhouette, sans le blanc
## transparent. Un seul relevé par dessin, jamais pendant l'animation.
static var _proportions: Dictionary[String, Vector2] = {}
static var _cadres: Dictionary[String, Rect2] = {}
static var _couleurs: Dictionary[String, Color] = {}


## Un bouton invisible sur un de nos Mons : la souris l'éclaire, un clic ouvre sa fiche.
class Prise extends Button:
	var mon: Creature
	var _lueur := Lueur.new()

	func _init(p_mon: Creature) -> void:
		mon = p_mon
		mon.add_child(_lueur)
		focus_mode = FOCUS_NONE
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		for etat_bouton: String in ["normal", "hover", "pressed"]:
			add_theme_stylebox_override(etat_bouton, StyleBoxEmpty.new())
		Pousse.relier(self, func() -> int: return mon.uid)

	func suivre(forme: Vector2, delta: float) -> void:
		visible = mon.visible and mon.uid != 0
		size = forme * Creature.HAUTEUR_IMAGE * mon.scale.abs()
		position = mon.position - Vector2(size.x * 0.5, size.y)
		_lueur.visible = visible and is_hovered()
		if _lueur.visible:
			_lueur.suivre(mon, delta)


func _init(p: Partie) -> void:
	partie = p
	combat = Combat.new(p)
	name = "Aventure"
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	add_child(_paysage)
	_paysage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_paysage.rayon = 26
	_coeurs.draw.connect(_envol)
	add_child(_coeurs)
	for i: int in PLACES.size():
		var socle := Control.new()
		socle.mouse_filter = MOUSE_FILTER_IGNORE
		socle.draw.connect(_ombre.bind(socle))
		_socles.append(socle)
		_acteurs.append(Combat.Acteur.new())
		add_child(socle)
		if i < Partie.Aventure.MAX_AVENTURIERS:
			equipe.append(Creature.new())
	combat.cible = _acteurs.back()
	# L'avant du triangle passe devant les deux partenaires.
	adversaire.scale.x = -1
	for mon: Creature in [equipe[2], equipe[1], equipe[0], adversaire, compagnon]:
		mon.process_mode = PROCESS_MODE_DISABLED
		# La page pose la sienne, qui reste au sol pendant les bonds.
		mon.avec_ombre = false
		add_child(mon)
		combat.adopter(mon)
	for mon: Creature in [equipe[0], equipe[1], equipe[2], compagnon]:
		prises.append(Prise.new(mon))
	# Même ordre que les portraits : l'avant du triangle prend le clic.
	for i: int in [2, 1, 0, 3]:
		prises[i].pressed.connect(func() -> void: voir_fiche.emit(prises[i].mon.uid))
		add_child(prises[i])
	gisement.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gisement.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gisement.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(gisement)
	_indications.mouse_filter = MOUSE_FILTER_IGNORE
	_indications.draw.connect(_dessiner)
	add_child(_indications)
	_installer_carnet()
	add_child(combat)
	partie.coup_porte.connect(_sur_coup)
	partie.butin_obtenu.connect(_sur_butin)
	resized.connect(_placer)
	visibility_changed.connect(_visibilite)


func _sur_butin(details: Dictionary) -> void:
	dernier_butin = details
	_indications.queue_redraw()


## La prise suit la silhouette, sans le vide de l'image.
func _placer_prises(delta: float) -> void:
	for prise: Prise in prises:
		var forme := Vector2.ONE
		if prise.mon.texture != null:
			forme = _proportions.get(prise.mon.texture.resource_path, Vector2.ONE)
		prise.suivre(forme, delta)


## Page cachée, le coup compte dans la partie mais la scène ne le joue pas.
func _sur_coup(coup: Dictionary) -> void:
	if not is_visible_in_tree() or coup.id_rencontre != _rencontre:
		return
	combat.recevoir(coup)
	var porteur := equipe.find_custom(func(m: Creature) -> bool: return m.visible and m.uid == coup.porteur)
	if porteur >= 0:
		# Celui qui joue passe devant ses partenaires.
		move_child(equipe[porteur], adversaire.get_index() - 1)


func _installer_carnet() -> void:
	carnet.name = "Carnet"
	CarnetVoyage.rendre_accessible(carnet)
	# Ses deux lignes ont deux teintes : le bouton garde son texte pour le lecteur d'écran, ses Label le montrent.
	carnet.clip_text = true
	for propriete: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		carnet.add_theme_color_override(propriete, Color.TRANSPARENT)
	carnet.add_theme_stylebox_override("normal", Style.carte(20))
	for etat_bouton: String in ["hover", "pressed"]:
		carnet.add_theme_stylebox_override(etat_bouton, Style.boite(Style.PALE_SURVOL, Color.TRANSPARENT, 0, 20, 0, 0))
	carnet.add_theme_stylebox_override("focus", Style.boite(Color.TRANSPARENT, Style.INFO, 3, 20, 0, 0))
	_embleme.mouse_filter = MOUSE_FILTER_IGNORE
	_embleme.position = Vector2(14, 11)
	_embleme.size = Vector2(44, 44)
	_embleme.draw.connect(func() -> void:
		CarnetVoyage.dessiner_tuile(_embleme, _embleme.size, _destination == 0)
		if not partie.succes.a_lire.is_empty():
			Lisse.cercle(_embleme, Vector2(42, 3), 11, Style.BLANC)
			Lisse.cercle(_embleme, Vector2(42, 3), 9.5, Style.JAUNE)
			CarnetVoyage.PageSucces.coupe(_embleme, Vector2(42, 3), 0.75, Style.ENCRE))
	carnet.add_child(_embleme)
	carnet.draw.connect(func() -> void:
		Lisse.polyligne(carnet, PackedVector2Array([Vector2(364, 28), Vector2(369, 33), Vector2(364, 38)]), Style.ENCRE, 1.6)
		Lisse.ligne(carnet, Vector2(353, 33), Vector2(368, 33), Style.ENCRE, 1.6))
	carnet.pressed.connect(func() -> void: voir_carnet.emit(_destination))
	add_child(carnet)


func _ready() -> void:
	set_process(is_visible_in_tree())
	if is_visible_in_tree() and niveau == 0:
		actualiser(true)


func _visibilite() -> void:
	set_process(is_visible_in_tree())
	if is_visible_in_tree() and is_node_ready():
		actualiser(true)


func _ombre(socle: Control) -> void:
	var centre := socle.size * 0.5
	Lisse.ellipse(socle, centre, centre, Color(Combat.NUIT, 0.20))
	# Plus sombre sous les pieds : c'est elle qui le pose au sol.
	Lisse.ellipse(socle, centre, centre * Vector2(0.74, 0.62), Color(Combat.NUIT, 0.30))


func _placer_socles() -> void:
	var trajet := smoothstep(0.16, 0.98, _accueil) if etat == Etat.CAPTURE else 0.0
	var nombre := equipe.filter(func(m: Creature) -> bool: return m.visible).size()
	var places := SEUL if nombre == 1 else (DUO if nombre == 2 else PLACES)
	var rang := 0
	for i: int in PLACES.size():
		# Un absent au milieu ne laisse pas de trou.
		var place := places[rang if i < equipe.size() else i]
		if i == equipe.size() and etat != Etat.CAPTURE:
			place.size *= PART_GISEMENT if etat == Etat.GISEMENT else (1.0 if _face_au_boss() else PART_ENNEMI)
		if i < equipe.size() and _socles[i].visible:
			rang += 1
		if trajet > 0:
			place = Rect2(place.position.lerp(ACCUEIL[i].position, trajet), place.size.lerp(ACCUEIL[i].size, trajet))
		var sol := _socles[i]
		# Bords entiers : l'ombre se dessine de la même façon à la fin du déplacement et après réouverture de la page.
		sol.size = (size / REPERE * Vector2(place.size.x * 0.80, 30)).round()
		sol.position = (size / REPERE * place.position - sol.size * 0.5).round()
		_sols[i] = Rect2(sol.position, sol.size)
		_places[i] = place.size


func _face_au_boss() -> bool:
	return etape >= 0 and etape < partie.aventure.etapes.size() and partie.aventure.etapes[etape].type == "boss"


func _placer() -> void:
	carnet.position = size / REPERE * CADRE_CARNET.position
	carnet.size = CADRE_CARNET.size
	carnet.scale = size / REPERE
	_placer_socles()
	combat.adapter(size)
	_animer()
	_placer_prises(0.0)
	_coeurs.scale = size / REPERE
	_coeurs.visible = _accueil < DUREE_ACCUEIL
	_indications.queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_temps += delta
	_delta = delta
	_paysage.animer(_temps)
	if _accueil < DUREE_ACCUEIL:
		_accueil = minf(DUREE_ACCUEIL, _accueil + delta)
		_placer_socles()
		_coeurs.visible = _accueil < DUREE_ACCUEIL
		_coeurs.queue_redraw()
		_indications.queue_redraw()
	var a := partie.aventure
	if a.id_rencontre != _rencontre or a.restant != _vu or a.repos != _secondes_repos or _equipe_changee():
		actualiser()
	else:
		_animer()
	_placer_prises(delta)


func _equipe_changee() -> bool:
	for i: int in equipe.size():
		var mon := equipe[i]
		if i >= partie.aventuriers.size():
			if mon.visible:
				return true
			continue
		var c := partie.trouver(partie.aventuriers[i])
		if mon.visible != (not c.is_empty() and c.poste == ""):
			return true
		if mon.visible and not mon.montre(partie.steam.portrait(c)):
			return true
	return false


func _habiller(mon: Creature, espece: String, c: Dictionary) -> void:
	c = partie.steam.portrait(c)
	var variante := int(c.get("variante", 0))
	if mon.espece_id == espece and mon.uid == c.get("uid", 0) and mon.stade == c.get("stade", 1) and mon.variante == variante \
			and mon.accessoires == c.get("accessoires", {}):
		return
	var fiche: Dictionary = partie.especes[espece]
	mon.configurer(fiche, c, partie.decalage_teinte(fiche, variante))


func actualiser(reprise := false) -> void:
	var a := partie.aventure
	var g := a.dernier_gain
	var bilan := a.repos > 0 and not g.is_empty()
	var vu: bool = not reprise and is_visible_in_tree() and g.get("id_rencontre") == _rencontre
	if reprise:
		combat.oublier()
	_rencontre = a.id_rencontre
	_vu = a.restant
	_secondes_repos = a.repos
	var cible := g if bilan else a.cible
	niveau = cible.get("niveau", a.niveau)
	etape = cible.get("etape", a.etape)
	vie = cible.get("vie", a.vie)
	restant = cible.get("restant", a.restant)
	total = Partie.Aventure._resistance(a.paliers.cartes(g.get("ascension", 1))[niveau - 1], a.etapes[etape]) if bilan else a.cible.total
	_repos = Langues.texte("EXP_REPOS", [a.repos, a.niveau]) if bilan else ""
	var nombre := 0
	for i: int in equipe.size():
		var c := partie.trouver(partie.aventuriers[i]) if i < partie.aventuriers.size() else {}
		var mon := equipe[i]
		mon.visible = not c.is_empty() and c.poste == ""
		_socles[i].visible = mon.visible
		if mon.visible:
			_habiller(mon, c.espece, c)
			_nom_equipe = Langues.nom_mon(partie.especes[c.espece], c)
			nombre += 1
	if nombre != 1:
		_nom_equipe = "%s %d/%d" % [Langues.texte("ROLE_AVENTURE"), nombre, equipe.size()]
	specialite = ""
	_batiment = null
	if nombre == 0:
		etat = Etat.VIDE
		titre = Langues.texte("AVENTURE_VIDE")
		niveau = a.niveau
		etape = a.etape
	elif cible.type == "ressource":
		etat = Etat.GISEMENT
		gisement.texture = Style.illustration(cible.poste)
		titre = Langues.ressource(partie.ressource_du_poste(cible.poste))
	else:
		_presenter_mon(cible, bilan)
	if reprise or etat != Etat.CAPTURE:
		_accueil = DUREE_ACCUEIL
	elif vu:
		_accueil = 0.0
	gisement.visible = etat == Etat.GISEMENT
	adversaire.visible = etat in [Etat.COMBAT, Etat.VICTOIRE, Etat.REVERS]
	# Un échange dans Expédition pendant le repos peut déjà l'avoir mis dans le trio.
	compagnon.visible = etat == Etat.CAPTURE and not partie.aventuriers.has(compagnon.uid)
	_socles.back().visible = adversaire.visible or gisement.visible or compagnon.visible
	_itineraire(a.niveaux[niveau - 1])
	ascension = g.get("ascension", 1) if bilan and nombre > 0 else a.ascension
	_palier_ouvert = Affichage.palier_du_repos(a)
	var id_essence := a.essence_de_carte(niveau)
	essence = Objets.illustration(id_essence) if id_essence != "" else null
	gain = _butin(g)
	_actualiser_carnet()
	combat.annoncer()
	_placer()


func _actualiser_carnet() -> void:
	var a := partie.aventure
	var prochaine := a.carnet.prochain()
	_destination = prochaine.get("numero", 0)
	_embleme.queue_redraw()
	var cible := Langues.texte("CARNET_TROPHEE")
	if _destination > 0:
		cible = Langues.texte("CARNET_CARTE", [_destination]) + " · " + CarnetVoyage._objectif(partie, prochaine)
	ligne_carnet.text = "%s · %s" % [Langues.texte("CARNET_TITRE"), Langues.texte("CARNET_TOTAL", [a.carnet.total()])]
	ligne_objectif.text = cible
	carnet.text = "%s →\n%s" % [ligne_carnet.text, cible]
	Pose.ajuster(ligne_carnet, 15)
	Pose.ajuster(ligne_objectif, 14)
	_tampons = Affichage.details_tampons(a)


func _presenter_mon(cible: Dictionary, bilan: bool) -> void:
	var a := partie.aventure
	var nom := Langues.nom_espece(partie.especes[cible.espece])
	if not bilan:
		etat = Etat.COMBAT
		titre = Langues.texte("AVENTURE_BOSS" if cible.type == "boss" else "AVENTURE_ENNEMI", [nom])
	elif cible.defaite:
		etat = Etat.REVERS
		titre = Langues.texte("AVENTURE_REPLI", [a.niveau])
	elif cible.capture:
		etat = Etat.CAPTURE
		titre = Langues.texte("AVENTURE_CAPTURE", [nom])
		var exemplaire := partie.trouver(a.boss_vaincus.get(cible.espece, 0))
		var metier := partie.metier(cible)
		_batiment = Style.illustration(metier)
		specialite = Langues.metier(metier)
		if exemplaire.get("boss", false):
			specialite += " +%d%%" % roundi(100 * float(a.specialites[cible.espece]))
		_habiller(compagnon, cible.espece, exemplaire)
		return
	else:
		etat = Etat.VICTOIRE
		titre = Langues.texte("CROISEMENT_VICTOIRE")
	_habiller(adversaire, cible.espece, {})


func _itineraire(carte: Dictionary) -> void:
	nom_carte = Langues.texte(carte.nom)
	_boss = Langues.nom_espece(partie.especes[carte.boss])
	if _paysage.lieu == carte.nom:
		return
	_paysage.ouvrir(carte.nom)
	_parcours.clear()
	_metiers.clear()
	_icones.clear()
	for i: int in partie.aventure.etapes.size():
		var type: String = partie.aventure.etapes[i].type
		if type == "ressource":
			var poste := Partie.Aventure._poste(carte, i)
			_parcours.append(Style.illustration(poste))
			_metiers.append(poste)
			_icones.append(Style.icone("metier-" + poste))
		else:
			var id: String = carte.boss if type == "boss" else carte.ennemis[i >> 1]
			_parcours.append(Creature.charger_image(partie.especes[id], 1, 0))
			_metiers.append("")
			_icones.append(null)


func _butin(g: Dictionary) -> String:
	if g.is_empty() or g.defaite:
		return Langues.texte("AVENTURE_SANS_GAIN")
	var texte := Langues.recu(partie.ressource_du_poste(g.poste), g, "AVENTURE_BUTIN")
	return texte + " · " + Langues.texte("AVENTURE_XP", [g.xp])


## Le combat suit les coups du moteur (mise_en_scene.gd) ; l'accueil, la victoire et le repli gardent leurs poses.
func _animer() -> void:
	var a := partie.aventure
	var echelle := size / REPERE
	var en_combat := etat in [Etat.COMBAT, Etat.GISEMENT]
	combat.equipe.clear()
	for i: int in PLACES.size():
		var acteur := _acteurs[i]
		acteur.cote = 0.0
		if not _socles[i].visible:
			continue
		var recolte := i == equipe.size() and gisement.visible
		acteur.mon = null if recolte else (equipe[i] if i < equipe.size() else (compagnon if compagnon.visible else adversaire))
		var texture := gisement.texture if recolte else acteur.mon.texture
		acteur.contenu = _cadrer(texture)
		acteur.couleur = _teinter(texture, acteur.mon, Style.JAUNE)
		acteur.pied = _sols[i].get_center() / echelle
		acteur.cote = minf(_places[i].x / acteur.contenu.size.x, _places[i].y / acteur.contenu.size.y)
		if i < equipe.size():
			combat.equipe[acteur.mon.uid] = acteur
	var reste := INF
	if en_combat and not combat.equipe.is_empty():
		reste = combat.duree() * (1.0 - (a.secondes + partie.fraction_seconde) / a.secondes_par_coup)
	combat.suivre(_delta, reste)
	_delta = 0.0
	var joue := en_combat or combat.en_cours()
	for i: int in PLACES.size():
		var acteur := _acteurs[i]
		if acteur.cote == 0.0:
			continue
		var trajet := Vector2.ZERO
		var mon := acteur.mon
		if mon == null:
			trajet = _poser_gisement(acteur) * echelle
		elif joue and mon != compagnon:
			trajet = combat.poser(acteur, _temps, i, i < equipe.size())
		else:
			_poser_au_repos(acteur, i)
		_socles[i].position = _sols[i].position + trajet
	var ombre := combat.obscurite()
	var sombre := Color.WHITE.lerp(Combat.OMBRE, ombre)
	_paysage.modulate = sombre
	for socle: Control in _socles:
		socle.modulate = sombre
	for couche: CanvasItem in [_indications, carnet]:
		couche.modulate = Color.WHITE.lerp(Combat.OMBRE_CARTES, ombre)
	_paysage.secousse = combat.secousse()
	# La vie baisse quand la riposte touche, le nom de la cible apparaît quand elle arrive.
	var affiche := [combat.vie_en_attente(), combat.arrivee() > 0.9, combat.en_cours() and etat == Etat.REVERS]
	if affiche != _affiche:
		_affiche = affiche
		_indications.queue_redraw()


func _poser_gisement(acteur: Combat.Acteur) -> Vector2:
	var p := Combat.Choregraphie.encaisse(combat.apres, 0.7)
	var decalage := Vector2(p.recul * acteur.cote + 330.0 * (1.0 - combat.arrivee()), 0)
	var cote := acteur.cote * p.etire
	gisement.size = cote * size / REPERE
	gisement.position = (acteur.pied + decalage - Vector2(cote.x * acteur.contenu.get_center().x, cote.y * acteur.contenu.end.y)) * size / REPERE
	return decalage


func _poser_au_repos(acteur: Combat.Acteur, i: int) -> void:
	var mon := acteur.mon
	var cote := acteur.cote * size.y / REPERE.y
	var souffle := sin(_temps * 2.7 + i * 1.7)
	combat.relacher(mon, mon == compagnon)
	mon.position = _sols[i].get_center() + Vector2(0, (1.0 - acteur.contenu.end.y) * cote)
	mon.scale = Vector2(1, 1 + 0.018 * souffle) * cote / Creature.HAUTEUR_IMAGE
	mon.rotation = 0.0
	if etat == Etat.CAPTURE:
		_rejoindre(mon, i, cote)
	elif mon == adversaire:
		mon.scale.x *= -1
		if etat == Etat.VICTOIRE:
			mon.rotation = -0.10
	elif etat == Etat.REVERS:
		mon.rotation = 0.12
		mon.scale.y *= 0.89


## Part du dessin réellement peinte, puis sa couleur dominante : un seul relevé par image.
static func _cadrer(texture: Texture2D) -> Rect2:
	if texture == null:
		return Rect2(0, 0, 1, 1)
	var chemin := texture.resource_path
	if not _cadres.has(chemin):
		var dessin := texture.get_image()
		var contenu := dessin.get_used_rect() if dessin != null else Rect2i()
		_cadres[chemin] = Rect2(0, 0, 1, 1)
		if contenu.has_area():
			_cadres[chemin] = Rect2(Vector2(contenu.position) / Vector2(dessin.get_size()), Vector2(contenu.size) / Vector2(dessin.get_size()))
			_couleurs[chemin] = Combat.couleur_du_dessin(dessin, Color.TRANSPARENT)
		_proportions[chemin] = _cadres[chemin].size
	return _cadres[chemin]


static func _teinter(texture: Texture2D, mon: Creature, defaut: Color) -> Color:
	var couleur: Color = _couleurs.get(texture.resource_path, Color.TRANSPARENT) if texture != null else Color.TRANSPARENT
	if couleur.a == 0.0:
		couleur = mon.couleur if mon != null else defaut
	# Une variante sans dessin à elle tourne la teinte de celui de l'espèce.
	var rendu := mon.material as ShaderMaterial if mon != null else null
	if rendu != null and rendu.get_shader_parameter(&"rotation_hsv") != null:
		couleur.h = fposmod(couleur.h + float(rendu.get_shader_parameter(&"rotation_hsv")), 1.0)
	return couleur


func _rejoindre(mon: Creature, i: int, cote: float) -> void:
	if mon != compagnon:
		# Salut décalé des trois partenaires à la réception.
		var joie := sin(PI * clampf((_accueil - 0.80 - 0.13 * i) / 0.43, 0, 1))
		mon.position.y -= joie * cote * 0.083
		mon.rotation = -joie * 0.08
		return
	var envol := clampf((_accueil - 0.16) / 0.82, 0, 1)
	var bond := sin(PI * envol)
	var salut := sin(PI * clampf((_accueil - 1.10) / 0.42, 0, 1))
	var appui := sin(PI * minf(1, _accueil / 0.16)) + sin(PI * clampf((_accueil - 0.98) / 0.12, 0, 1))
	mon.position.y -= cote * (0.18 * bond + 0.075 * salut)
	mon.rotation = 0.19 * sin(TAU * envol) - 0.10 * salut
	mon.scale.y *= 1.0 + 0.05 * bond - 0.14 * appui
	mon.scale.x *= (-1.0 if envol < 0.5 else 1.0) * (1.0 + 0.09 * appui - 0.35 * pow(bond, 8))


## Les textes et les jauges sont dessinés au-dessus des acteurs, dans le repère 1200 × 602 de la page.
func _dessiner() -> void:
	_indications.draw_set_transform(Vector2.ZERO, 0, size / REPERE)
	_niveau()
	if etat == Etat.VIDE:
		_cartouche(titre, 641, 270, 760, 19)
		return
	var en_repli := etat == Etat.REVERS and not combat.en_cours()
	if not en_repli:
		var nom := _nom_equipe.rsplit(" ", true, 1) if _nom_equipe.ends_with("/%d" % equipe.size()) else PackedStringArray([_nom_equipe])
		_jauge(CADRE_EQUIPE, nom[0], Style.ENCRE, " " + nom[1] if nom.size() > 1 else "", Style.SECONDAIRE,
			mini(partie.aventure.vie_max, vie + combat.vie_en_attente()),
			partie.aventure.vie_max, Style.VIE_EQUIPE)
	match etat:
		Etat.CAPTURE:
			_souvenir()
		Etat.VICTOIRE, Etat.REVERS:
			if etat == Etat.VICTOIRE or en_repli:
				_resultat()
		Etat.GISEMENT:
			_jauge(CADRE_CIBLE, titre, Style.ENCRE, " · " + Langues.texte("EXP_FILON"), Style.SECONDAIRE, restant, total, Style.RECOLTE)
			_reperes_du_combat()
		Etat.COMBAT:
			_reperes_du_combat()
	if _palier_ouvert > 0:
		_annoncer_palier()
	if etat != Etat.REVERS and not partie.aventure.dernier_gain.is_empty():
		_pastille(gain, CADRE_GAIN, 14, Style.ENCRE)


## Au-dessus de chaque tête : l'adversaire et sa vie, puis le niveau et la charge de l'attaque spéciale des nôtres.
func _reperes_du_combat() -> void:
	for i: int in equipe.size():
		if not _socles[i].visible or _acteurs[i].cote == 0.0:
			continue
		var c := partie.trouver(equipe[i].uid)
		var charge := partie.aventure.charge_speciale(combat.forces, equipe[i].uid)
		var large := 124.0 if charge >= 0.0 else 34.0
		var haut := _acteurs[i].haut() - Vector2(large * 0.5, MARGE_REPERE + 34)
		if charge >= 0.0:
			_indications.draw_style_box(Style.boite(Combat.NUIT, Color.TRANSPARENT, 0, 8, 0, 0), Rect2(haut + Vector2(24, 9), Vector2(large - 24, 16)))
			var plein := Rect2(haut + Vector2(27, 12), Vector2((large - 30) * clampf(charge, 0.1, 1.0), 10))
			_indications.draw_style_box(Style.boite(Style.JAUNE if charge >= 1.0 else Color("ffb545"), Color.TRANSPARENT, 0, 5, 0, 0), plein)
		_medaille(haut + Vector2(17, 17), str(int(c.get("niveau", 1))))
	if etat != Etat.GISEMENT and combat.arrivee() > 0.9 and _acteurs.back().cote > 0.0:
		var cadre := cadre_adversaire()
		_indications.draw_style_box(Style.boite(Combat.NUIT, Color.TRANSPARENT, 0, 17, 0, 0), cadre)
		var nom := Langues.nom_espece(partie.especes[adversaire.espece_id])
		if _face_au_boss():
			nom = Langues.texte("AVENTURE_BOSS", [nom])
		_texte(nom, Rect2(cadre.position + Vector2(14, 4), Vector2(cadre.size.x - 28, 22)), 16, Style.BLANC, HORIZONTAL_ALIGNMENT_CENTER, _titres)
		Style.dessiner_barre(_indications, Rect2(cadre.position + Vector2(10, 27), Vector2(cadre.size.x - 20, 18)), float(restant) / total,
			Style.VIE_ENNEMI, "%d / %d" % [restant, total], 14)


## Au-dessus de sa tête, sans jamais passer sous les boutons de la page.
func cadre_adversaire() -> Rect2:
	var tete: Vector2 = _acteurs.back().haut()
	return Rect2(clampf(tete.x - 125, 480, 936), maxf(56, tete.y - 1.5 * MARGE_REPERE - 52), 250, 52)


func _medaille(centre: Vector2, texte: String) -> void:
	Lisse.cercle(_indications, centre, 17, Style.JAUNE)
	Lisse.cercle(_indications, centre, 14, Combat.NUIT)
	_texte(texte, Rect2(centre - Vector2(13, 13), Vector2(26, 26)), 16, Style.BLANC, HORIZONTAL_ALIGNMENT_CENTER, _titres)


func _taille(texte: String, largeur: float, taille: int, police: Font = _lettres) -> int:
	var mesure := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
	return mini(taille, floori(taille * largeur / maxf(1, mesure)))


func _texte(texte: String, cadre: Rect2, taille: int, couleur: Color, sens := HORIZONTAL_ALIGNMENT_LEFT, police: Font = _lettres) -> void:
	var t := _taille(texte, cadre.size.x, taille, police)
	var y := cadre.get_center().y + (police.get_ascent(t) - police.get_descent(t)) * 0.5
	_indications.draw_string(police, Vector2(cadre.position.x, y), texte, sens, cadre.size.x, t, couleur)


## Un libellé et sa précision sur la même ligne, chacun sa teinte.
func _deux_tons(debut: String, teinte: Color, suite: String, seconde: Color, cadre: Rect2, taille: int, police: Font = _lettres) -> void:
	var t := _taille(debut + suite, cadre.size.x, taille, police)
	_texte(debut, cadre, t, teinte, HORIZONTAL_ALIGNMENT_LEFT, police)
	var large := police.get_string_size(debut, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x
	if suite != "":
		_texte(suite, cadre.grow_individual(-large, 0, 1, 0), t, seconde, HORIZONTAL_ALIGNMENT_LEFT, police)


func _cartouche(texte: String, x: float, y: float, maximum: float, taille: int) -> void:
	var largeur := minf(maximum, _lettres.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x + 44)
	var cadre := Rect2(x - largeur * 0.5, y, largeur, 50)
	_indications.draw_style_box(Style.carte(20), cadre)
	_texte(texte, cadre.grow_individual(-20, 0, -20, 0), taille, Style.ENCRE, HORIZONTAL_ALIGNMENT_CENTER)


## Étiquette blanche resserrée sur son texte, centrée dans la place prévue.
func _pastille(texte: String, place: Rect2, taille: int, couleur: Color, gauche := false) -> void:
	var largeur := minf(place.size.x, _lettres.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x + 28)
	var cadre := Rect2(place.position + Vector2(0.0 if gauche else (place.size.x - largeur) * 0.5, 0), Vector2(largeur, place.size.y))
	_indications.draw_style_box(Style.carte(14), cadre)
	_texte(texte, cadre.grow_individual(-13, 0, -13, 0), taille, couleur, HORIZONTAL_ALIGNMENT_CENTER)


func _niveau() -> void:
	_indications.draw_style_box(Style.carte(20), CADRE_NIVEAU)
	var numero := "%02d " % niveau
	if ascension > 1:
		numero = Affichage.sigle(ascension) + " · " + numero
	_deux_tons(numero, Style.SECONDAIRE, nom_carte, Style.ENCRE, Rect2(127, 22, 250, 30), 21, _titres)
	_texte("%d / %d" % [etape + 1, _parcours.size()], Rect2(410, 22, 43, 30), 14, Style.SECONDAIRE, HORIZONTAL_ALIGNMENT_RIGHT)
	if essence != null:
		_indications.draw_texture_rect(essence, Rect2(382, 25, 24, 24), false)
	var gagne := etat in [Etat.CAPTURE, Etat.VICTOIRE]
	for i: int in _parcours.size():
		var centre := Vector2(146 + 47 * i, 75)
		var ici := etape == i and not gagne
		var passe := i < etape or gagne
		var fond := Style.JAUNE if ici else (Style.METIERS_PALES.ferme as Color if passe else Style.BOUTON_CLAIR)
		Lisse.cercle(_indications, centre, 19, fond)
		if _metiers[i] != "":
			Style.dessiner_puce(_indications, Rect2(centre - Vector2.ONE * 11, Vector2.ONE * 22), _metiers[i], _icones[i])
		elif _parcours[i] != null:
			_indications.draw_texture_rect(_parcours[i], Rect2(centre - Vector2.ONE * 16, Vector2.ONE * 32), false)
		if passe:
			var coche := centre + Vector2(13, 13)
			Lisse.cercle(_indications, coche, 8, Style.BLANC)
			Lisse.cercle(_indications, coche, 6.5, Style.REUSSITE)
			Lisse.polyligne(_indications, PackedVector2Array([coche + Vector2(-3, 0), coche + Vector2(-1, 2.4),
				coche + Vector2(3.4, -2.4)]), Style.BLANC, 1.8)
	_texte(_boss, Rect2(366, 60, 87, 30), 13, Style.SECONDAIRE, HORIZONTAL_ALIGNMENT_RIGHT)
	if not dernier_butin.is_empty():
		_pastille(Objets.butin(dernier_butin, partie.atelier.qualites), Rect2(112, 118, 440, 28), 13, Style.REUSSITE_TEXTE, true)


func _resultat() -> void:
	if not _tampons.is_empty():
		_recu_tampons()
		return
	var repli := etat == Etat.REVERS
	_indications.draw_style_box(Style.carte(20), CADRE_CIBLE)
	_texte(titre, Rect2(817, 20, 260, 30), 19, Style.DANGER_TEXTE if repli else Style.REUSSITE_TEXTE,
		HORIZONTAL_ALIGNMENT_CENTER, _titres)
	_texte(_repos, Rect2(817, 49, 260, 22), 14, Style.SECONDAIRE, HORIZONTAL_ALIGNMENT_CENTER)
	if repli:
		_cartouche(Langues.texte("EXP_REVERS", [restant]), 457, 536, 660, 16)


## Même reçu tant que le repos dure, y compris si le joueur rouvre la
## fenêtre ou prépare déjà une boucle sur une autre carte.
func _recu_tampons() -> void:
	_indications.draw_style_box(Style.carte(20), CADRE_CIBLE.grow_individual(0, 0, 0, 22))
	var ligne := Affichage.gain_tampons(_tampons.size())
	if etat == Etat.VICTOIRE:
		ligne = titre + "  ·  " + ligne
	_texte(ligne, Rect2(817, 20, 260, 28), 18, Style.REUSSITE_TEXTE, HORIZONTAL_ALIGNMENT_CENTER, _titres)
	_texte(" · ".join(_tampons), Rect2(817, 47, 260, 24), 15, Style.ENCRE, HORIZONTAL_ALIGNMENT_CENTER)
	_texte(_repos, Rect2(817, 71, 260, 22), 14, Style.SECONDAIRE, HORIZONTAL_ALIGNMENT_CENTER)


func _souvenir() -> void:
	if _tampons.is_empty():
		_cartouche(_repos, CADRE_CIBLE.get_center().x, 14, CADRE_CIBLE.size.x, 15)
	else:
		_recu_tampons()
	if _accueil < 0.55:
		return
	# Le bâtiment remplace le boss quand celui-ci quitte sa place.
	var ouvert := smoothstep(0.55, 1.03, _accueil)
	var echelle := size / REPERE
	_indications.draw_set_transform(Vector2(975, 330) * echelle, 0, echelle * (0.15 + 0.85 * ouvert))
	Lisse.cercle(_indications, Vector2(0, -60), 82, Style.BLANC)
	Lisse.cercle(_indications, Vector2(0, -60), 75, Style.JAUNE)
	Lisse.cercle(_indications, Vector2(0, -60), 70, Style.BOUTON_CLAIR)
	_indications.draw_texture_rect(_batiment, Rect2(-64, -126, 128, 128), false)
	_indications.draw_style_box(Style.carte(20), Rect2(-150, 32, 300, 84))
	_texte(titre, Rect2(-134, 38, 268, 38), 23, Style.ENCRE, HORIZONTAL_ALIGNMENT_CENTER, _titres)
	_texte(specialite, Rect2(-134, 74, 268, 32), 18, Style.REUSSITE_TEXTE, HORIZONTAL_ALIGNMENT_CENTER)
	_indications.draw_set_transform(Vector2.ZERO, 0, echelle)


func _envol() -> void:
	if _accueil <= 0.7 or _accueil >= DUREE_ACCUEIL:
		return
	var t := inverse_lerp(0.7, DUREE_ACCUEIL, _accueil)
	for i: int in 7:
		var direction := Vector2.UP.rotated((i - 3) * 0.34)
		var pos := Vector2(735, 350) + direction * (73 + 134 * t)
		var r := 12 * sin(PI * t)
		for contour: bool in [true, false]:
			var teinte := Style.TRAIT if contour else Style.DANGER
			var marge := 2.5 if contour else 0.0
			Lisse.cercle(_coeurs, pos + Vector2(-0.4, 0) * r, r * 0.59 + marge, teinte)
			Lisse.cercle(_coeurs, pos + Vector2(0.4, 0) * r, r * 0.59 + marge, teinte)
			Lisse.polygone(_coeurs, PackedVector2Array([pos + Vector2(-0.94, 0.2) * r - Vector2(marge, 0),
				pos + Vector2(0.94, 0.2) * r + Vector2(marge, 0), pos + Vector2.DOWN * (r * 1.2 + marge * 1.3)]), teinte)
		Lisse.cercle(_coeurs, pos - Vector2(0.45, 0.16) * r, 0.18 * r, Style.BLANC)


func _jauge(cadre: Rect2, debut: String, teinte: Color, suite: String, seconde: Color, valeur: int, maximum: int,
		couleurs: Array[Color]) -> void:
	_indications.draw_style_box(Style.carte(20), cadre)
	var p := cadre.position + Vector2(15, 0)
	var largeur := cadre.size.x - 30
	_deux_tons(debut, teinte, suite, seconde, Rect2(p + Vector2(0, 7), Vector2(largeur, 27)), 17)
	Style.dessiner_barre(_indications, Rect2(p + Vector2(0, 37), Vector2(largeur, 18)), float(valeur) / maximum, couleurs,
		"%s / %s" % [Langues.nombre(valeur), Langues.nombre(maximum)])


## Bannière du palier ouvert, tant que dure le repos : entre l'itinéraire et le bilan, sans couvrir l'équipe.
func _annoncer_palier() -> void:
	var cadre := Rect2(480, 14, 310, 66)
	_indications.draw_style_box(Style.boite(Style.JAUNE, Color.TRANSPARENT, 0, 20, 0, 0), cadre)
	_texte(Langues.texte("ASCENSION_DEBLOQUE", [_palier_ouvert]), Rect2(524, 19, 222, 32), 21, Style.ENCRE,
		HORIZONTAL_ALIGNMENT_CENTER, _titres)
	_texte(Langues.texte("ASCENSION_PROMESSE"), Rect2(524, 49, 222, 22), 14, Style.ENCRE, HORIZONTAL_ALIGNMENT_CENTER)
	for x: float in [cadre.position.x + 24, cadre.end.x - 24]:
		_etoile(Vector2(x, 47), 16, Style.TRAIT)
		_etoile(Vector2(x, 47), 11, Style.BLANC)


func _etoile(centre: Vector2, rayon: float, couleur: Color) -> void:
	var points := PackedVector2Array()
	for i: int in 10:
		points.append(centre + Vector2.UP.rotated(i * PI / 5) * rayon * (1.0 if i % 2 == 0 else 0.48))
	Lisse.polygone(_indications, points, couleur)
