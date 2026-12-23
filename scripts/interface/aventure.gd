## Vue en direct de l'expédition. Les secondes, les coups, les récompenses et
## les rencontres appartiennent exclusivement à Partie. L'arrivée est jouée
## uniquement si la page était ouverte lors du dernier coup.
extends Control

signal voir_carnet(numero: int)

const Partie := preload("res://scripts/jeu/partie.gd")
const Affichage := preload("res://scripts/jeu/affichage_aventure.gd")
const CarnetVoyage := preload("res://scripts/interface/carnet_voyage.gd")
const Creature := preload("res://scripts/jeu/creature_jeu.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const Paysage := preload("res://scripts/interface/paysage_aventure.gd")
const Objets := preload("res://scripts/interface/objets_equipement.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")
const MENTHE := Color("54eaa4")
const ORANGE := Color("ff864f")
const DUREE_IMPACT := 0.52
const DUREE_ACCUEIL := 1.65
const REPERE := Paysage.CADRE
## Entre les pieds du trio et le bandeau « Premiers pas », même avant son acquittement.
const CADRE_GAIN := Rect2(270, 350, 438, 28)
enum Etat { VIDE, COMBAT, GISEMENT, CAPTURE, VICTOIRE, REVERS }
## Proportions de jeu.css .tm.x6. Chaque rectangle décrit gauche, bas, largeur,
## hauteur en fractions du cadre, dans l'ordre u0, u1, u2 et boss.
const PLACES := [
	Rect2(0.38, 0.15, 0.25, 0.54), Rect2(0.192, 0.30, 0.20, 0.46),
	Rect2(0.01, 0.24, 0.20, 0.46), Rect2(0.685, 0.15, 0.30, 0.51)
]
## Le trio se resserre pour accueillir le compagnon. Ce tableau ne modifie
## jamais la composition de l'équipe de combat.
const ACCUEIL := [
	Rect2(0.26, 0.154, 0.184, 0.46), Rect2(0.146, 0.34, 0.17, 0.40),
	Rect2(0.008, 0.24, 0.16, 0.395), Rect2(0.458, 0.16, 0.23, 0.48)
]

var partie: Partie
var equipe: Array[Creature] = []
var adversaire := Creature.new()
var compagnon := Creature.new()
var gisement := TextureRect.new()
var degats := 0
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
var _impact := 0.0
var _rencontre := -1
var _precedent := 0
var _socles: Array[TextureRect] = []
var _coeurs := Node2D.new()
var _indications := Control.new()
var _lettres := Style.theme().get_font("font", "Button")
var _chiffres := Style.police("Segoe UI")
var _frappe := Style.police("Segoe UI", 900, true)
var _secondes_repos := 0
## Les PNG HD sont carrés. La maquette ajuste la silhouette, sans le blanc
## transparent. Un seul relevé par dessin, jamais pendant l'animation.
static var _proportions: Dictionary[String, Vector2] = {}


func _init(p: Partie) -> void:
	partie = p
	name = "Aventure"
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	add_child(_paysage)
	_paysage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var voile := TextureRect.new()
	var ombres := GradientTexture2D.new()
	ombres.gradient = Gradient.new()
	ombres.gradient.offsets = PackedFloat32Array([0.0, 0.23, 0.77, 1.0])
	ombres.gradient.colors = PackedColorArray([Color("07193122"), Color("07193100"), Color("07193100"), Color("07193155")])
	ombres.fill_to = Vector2.DOWN
	voile.texture = ombres
	voile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	voile.mouse_filter = MOUSE_FILTER_IGNORE
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(voile)
	_coeurs.draw.connect(_envol)
	add_child(_coeurs)
	for i: int in PLACES.size():
		var socle := TextureRect.new()
		socle.texture = _paysage.ilot
		socle.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		socle.mouse_filter = MOUSE_FILTER_IGNORE
		socle.draw.connect(_ombre.bind(socle))
		_socles.append(socle)
		add_child(socle)
		if i < Partie.Aventure.MAX_AVENTURIERS:
			equipe.append(Creature.new())
	# L'avant du triangle passe devant les deux partenaires.
	adversaire.scale.x = -1
	for mon: Creature in [equipe[2], equipe[1], equipe[0], adversaire, compagnon]:
		mon.process_mode = PROCESS_MODE_DISABLED
		add_child(mon)
	gisement.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gisement.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gisement.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(gisement)
	_indications.mouse_filter = MOUSE_FILTER_IGNORE
	_indications.draw.connect(_dessiner)
	add_child(_indications)
	_installer_carnet()
	partie.butin_obtenu.connect(_sur_butin)
	resized.connect(_placer)
	visibility_changed.connect(_visibilite)


func _sur_butin(details: Dictionary) -> void:
	dernier_butin = details
	_indications.queue_redraw()


func _installer_carnet() -> void:
	carnet.name = "Carnet"
	CarnetVoyage.rendre_accessible(carnet)
	carnet.add_theme_font_size_override("font_size", 15)
	carnet.add_theme_constant_override("line_spacing", 0)
	var fonds := {"normal": Style.CREME, "hover": Style.PECHE_SURVOL, "pressed": Style.OR}
	for style: String in fonds:
		var boite := Style.boite(fonds[style], Style.CONTOUR, 3, 12, 9, 3)
		boite.content_margin_left = 54
		carnet.add_theme_stylebox_override(style, boite)
	_embleme.mouse_filter = MOUSE_FILTER_IGNORE
	_embleme.draw.connect(func() -> void:
		CarnetVoyage._embleme(_embleme, Vector2.ZERO, _destination == 0)
		if not partie.succes.a_lire.is_empty():
			Lisse.cercle(_embleme, Vector2(18, -17), 11, Style.CONTOUR)
			Lisse.cercle(_embleme, Vector2(18, -17), 9.5, Style.OR)
			CarnetVoyage.PageSucces.coupe(_embleme, Vector2(18, -17), 0.75, Style.FAUVE))
	carnet.add_child(_embleme)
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


func _ombre(socle: TextureRect) -> void:
	Lisse.ellipse(socle, socle.size * Vector2(0.5, 0.46), socle.size * Vector2(0.3, 0.17), Color("21361599"))


func _placer_socles() -> void:
	var trajet := smoothstep(0.16, 0.98, _accueil) if etat == Etat.CAPTURE else 0.0
	for i: int in PLACES.size():
		var cadre: Rect2 = PLACES[i]
		if trajet > 0:
			var fin: Rect2 = ACCUEIL[i]
			cadre = Rect2(cadre.position.lerp(fin.position, trajet), cadre.size.lerp(fin.size, trajet))
		var sol := _socles[i]
		# Bords entiers pour que la texture soit échantillonnée de la même
		# façon à la fin du déplacement et après réouverture de la page.
		sol.size = (size * cadre.size * Vector2(1, 0.32)).round()
		sol.position = (size * Vector2(cadre.position.x, 1.0 - cadre.position.y)).round() - Vector2(0, sol.size.y)


func _placer() -> void:
	carnet.position = (size * Vector2(687, 392) / REPERE).round()
	# Le minimum dépend de la langue et du tampon. Réduire ensemble le
	# bouton et son emblème si ce minimum dépasse le coin réservé au carnet.
	var cadre := (size * Vector2(297, 53) / REPERE).round()
	carnet.size = cadre.max(carnet.get_combined_minimum_size())
	var rapport := cadre / carnet.size
	carnet.scale = Vector2.ONE * minf(rapport.x, rapport.y)
	carnet.position += (cadre - carnet.size * carnet.scale) * 0.5
	_embleme.position = Vector2(30, carnet.size.y / 2)
	_placer_socles()
	_animer()
	_coeurs.scale = size / REPERE
	_coeurs.visible = _accueil < DUREE_ACCUEIL
	_indications.queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_temps += delta
	_paysage.animer(_temps)
	if _accueil < DUREE_ACCUEIL:
		_accueil = minf(DUREE_ACCUEIL, _accueil + delta)
		_placer_socles()
		_coeurs.visible = _accueil < DUREE_ACCUEIL
		_coeurs.queue_redraw()
		_indications.queue_redraw()
	if _impact > 0:
		_impact = maxf(0, _impact - delta)
		if _impact == 0:
			degats = 0
			_indications.queue_redraw()
	var a := partie.aventure
	if a.id_rencontre != _rencontre or a.restant != _precedent or a.repos != _secondes_repos or _equipe_changee():
		actualiser()
	else:
		_animer()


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
		if mon.visible and (mon.uid != c.uid or mon.stade != c.stade or mon.variante != partie.steam.portrait(c).variante or mon.espece_id != c.espece):
			return true
	return false


func _habiller(mon: Creature, espece: String, c: Dictionary) -> void:
	c = partie.steam.portrait(c)
	var variante := int(c.get("variante", 0))
	if mon.espece_id == espece and mon.uid == c.get("uid", 0) and mon.stade == c.get("stade", 1) and mon.variante == variante:
		return
	var fiche: Dictionary = partie.especes[espece]
	mon.configurer(fiche, c, partie.decalage_teinte(fiche, variante))
	if mon.texture != null and not _proportions.has(mon.texture.resource_path):
		var dessin := mon.texture.get_image()
		if dessin != null:
			var contenu := dessin.get_used_rect()
			if contenu.has_area():
				_proportions[mon.texture.resource_path] = Vector2(contenu.size) / dessin.get_height()


## Au coup fatal la partie pointe déjà sur la rencontre suivante. Le reçu
## conserve le numéro et le reliquat de l'ancienne, y compris après un revers.
func _lire_coup(reprise: bool) -> void:
	var a := partie.aventure
	var apres := a.restant
	if a.id_rencontre != _rencontre or reprise:
		_impact = 0
		degats = 0
		apres = a.dernier_gain.get("restant", _precedent) if a.dernier_gain.get("id_rencontre") == _rencontre else _precedent
	if not reprise and apres < _precedent:
		degats = _precedent - apres
		_impact = DUREE_IMPACT
	_precedent = a.restant
	_rencontre = a.id_rencontre


func actualiser(reprise := false) -> void:
	var a := partie.aventure
	var g := a.dernier_gain
	var bilan := a.repos > 0 and not g.is_empty()
	var vu: bool = not reprise and is_visible_in_tree() and g.get("id_rencontre") == _rencontre
	_lire_coup(reprise)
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
			_nom_equipe = Langues.nom_espece(partie.especes[c.espece], c.stade)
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
	_placer()


func _actualiser_carnet() -> void:
	var a := partie.aventure
	var prochaine := a.carnet.prochain()
	_destination = prochaine.get("numero", 0)
	# Les rubans de la coupe sont plus larges que le livre.
	_embleme.scale = Vector2.ONE * (0.72 if _destination == 0 else 0.86)
	_embleme.queue_redraw()
	var cible := Langues.texte("CARNET_TROPHEE")
	if _destination > 0:
		cible = Langues.texte("CARNET_CARTE", [_destination]) + " · " + CarnetVoyage._objectif(partie, prochaine)
	carnet.text = "%s · %s →\n%s" % [Langues.texte("CARNET_TITRE"),
		Langues.texte("CARNET_TOTAL", [a.carnet.total()]), cible]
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
	for i: int in partie.aventure.etapes.size():
		var type: String = partie.aventure.etapes[i].type
		if type == "ressource":
			_parcours.append(Style.illustration(Partie.Aventure._poste(carte, i)))
		else:
			var id: String = carte.boss if type == "boss" else carte.ennemis[i >> 1]
			_parcours.append(Creature.charger_image(partie.especes[id], 1, 0))


func _butin(g: Dictionary) -> String:
	if g.is_empty() or g.defaite:
		return Langues.texte("AVENTURE_SANS_GAIN")
	var texte := Langues.recu(partie.ressource_du_poste(g.poste), g, "AVENTURE_BUTIN")
	return texte + " · " + Langues.texte("AVENTURE_XP", [g.xp])


func _animer() -> void:
	var a := partie.aventure
	var progression := (a.secondes + partie.fraction_seconde) / a.secondes_par_coup
	var recul := smoothstep(0, DUREE_IMPACT, _impact)
	var charge := 0.0 if a.repos > 0 else maxf(smoothstep(0.78, 1, progression), recul)
	for i: int in PLACES.size():
		var socle := _socles[i]
		if not socle.visible:
			continue
		var hauteur := socle.size.y / 0.32
		var pied := socle.position + Vector2(socle.size.x * 0.5, hauteur * 0.15)
		# Même une silhouette très haute (ex. Tricopaga au second rang)
		# garde de la place sous le trajet pour sa charge ou son salut.
		var plafond := 0.29 if etat == Etat.CAPTURE else 0.26
		var disponible := pied.y - plafond * size.y if i == 1 else hauteur
		var boite := Vector2(socle.size.x * 0.91, minf(hauteur * 0.93, disponible))
		if i == equipe.size() and gisement.visible:
			gisement.size = boite
			gisement.position = pied - Vector2(boite.x * 0.5, boite.y * 0.94) + Vector2.RIGHT * recul * 4
			continue
		var mon := equipe[i] if i < equipe.size() else (compagnon if compagnon.visible else adversaire)
		if mon.texture != null:
			boite /= _proportions.get(mon.texture.resource_path, Vector2.ONE)
		var cote := minf(boite.x, boite.y)
		var souffle := sin(_temps * 3.8 + i * 1.7)
		mon.position = pied + Vector2(0, (0.015 - souffle * 0.009) * cote)
		mon.scale = Vector2(1, 1 + 0.014 * souffle) * cote / Creature.HAUTEUR_IMAGE
		mon.rotation = 0.0
		mon.modulate = Color.WHITE
		if etat == Etat.CAPTURE:
			_rejoindre(mon, i, cote)
		elif mon == adversaire:
			mon.scale.x *= -1
			if etat == Etat.VICTOIRE:
				mon.rotation = -0.10
			else:
				mon.position.x += recul * cote * 0.04
				mon.rotation = recul * 0.08
				mon.modulate = Color.WHITE.lerp(Color("ffb482"), recul * 0.65)
		elif etat == Etat.REVERS:
			mon.rotation = 0.12
			mon.scale.y *= 0.89
		else:
			mon.position += Vector2(charge * (0.085 if i == 0 else 0.034), -0.035 * sin(PI * charge)) * cote
			mon.rotation = 0.056 * charge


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


## Les textes et les jauges sont dessinés au-dessus des acteurs. Le coin
## inférieur droit (690..980, 395..440) reste libre pour le carnet.
func _dessiner() -> void:
	_indications.draw_set_transform(Vector2.ZERO, 0, size / REPERE)
	_niveau()
	if etat == Etat.VIDE:
		_cartouche(titre, 500, 207, 820)
		return
	if etat != Etat.REVERS:
		_jauge(Rect2(16, 355, 235, 89), _nom_equipe, vie, partie.aventure.vie_max, MENTHE)
	var droite := Rect2(679, 15, 305, 89)
	match etat:
		Etat.CAPTURE:
			_souvenir()
		Etat.VICTOIRE, Etat.REVERS:
			_resultat(droite)
		Etat.GISEMENT:
			var action := "%s · %s" % [titre, Langues.texte("EXP_FILON")]
			_jauge(droite, action, restant, total, Color("50d6f2"))
		Etat.COMBAT:
			_jauge(droite, titre, restant, total, ORANGE)
	if _palier_ouvert > 0:
		_annoncer_palier()
	if etat != Etat.REVERS and not partie.aventure.dernier_gain.is_empty():
		_indications.draw_style_box(Style.boite(Style.CONTOUR, Style.OR, 2, 14, 0, 0), CADRE_GAIN)
		_texte(gain, CADRE_GAIN.grow_individual(-12, 0, -12, 0), 18, Style.CREME, true)
	if degats > 0:
		_eclat()


func _taille(texte: String, largeur: float, taille: int) -> int:
	var mesure := _lettres.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
	return mini(taille, floori(taille * largeur / maxf(1, mesure)))


func _texte(texte: String, cadre: Rect2, taille: int, couleur: Color, centre := false) -> void:
	var t := _taille(texte, cadre.size.x, taille)
	var y := cadre.get_center().y + (_lettres.get_ascent(t) - _lettres.get_descent(t)) * 0.5
	_indications.draw_string(_lettres, Vector2(cadre.position.x, y), texte,
		HORIZONTAL_ALIGNMENT_CENTER if centre else HORIZONTAL_ALIGNMENT_LEFT, cadre.size.x, t, couleur)


func _cartouche(texte: String, x: float, y: float, maximum: float) -> void:
	var largeur := minf(maximum, _lettres.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 40)
	var cadre := Rect2(x - largeur * 0.5, y, largeur, 48)
	_indications.draw_style_box(Style.capsule(), cadre)
	_texte(texte, cadre.grow_individual(-17, 0, -17, 0), 21, Style.CREME, true)


func _losange(point: Vector2, couleur: Color, rayon: float) -> void:
	var coins := PackedVector2Array([point + Vector2.UP * rayon, point + Vector2.RIGHT * rayon,
		point + Vector2.DOWN * rayon, point + Vector2.LEFT * rayon])
	Lisse.polygone(_indications, coins, couleur)
	Lisse.polyligne(_indications, coins, Style.OR, 2, true)


func _niveau() -> void:
	_indications.draw_style_box(Style.cuir(), Rect2(16, 15, 376, 89))
	var titre_carte := Rect2(32, 23, 268, 29)
	if essence != null:
		_indications.draw_texture_rect(essence, Rect2(26, 21, 32, 32), false)
		titre_carte = Rect2(62, 23, 238, 29)
	var titre_complet := "%02d  ·  %s" % [niveau, nom_carte]
	if ascension > 1:
		titre_complet = Affichage.sigle(ascension) + "  ·  " + titre_complet
	_texte(titre_complet, titre_carte, 22, Style.CREME)
	_texte("%d / %d" % [etape + 1, _parcours.size()], Rect2(306, 23, 73, 29), 19, Style.OR, true)
	var origine := Vector2(49, 73)
	var pas := Vector2.RIGHT * 45
	var gagne := etat in [Etat.CAPTURE, Etat.VICTOIRE]
	Lisse.ligne(_indications, origine, origine + pas * (_parcours.size() - 1), Color("a4754b"), 5)
	if etape > 0:
		Lisse.ligne(_indications, origine, origine + pas * etape, MENTHE, 4)
	for i: int in _parcours.size():
		var centre := origine + i * pas
		var ici := etape == i and not gagne
		var passe := i < etape or gagne
		var couleur := MENTHE if passe else (Style.OR if ici else Color("b6855d"))
		Lisse.cercle(_indications, centre, 20 if ici else 17, couleur)
		Lisse.cercle(_indications, centre, 15.5, Style.ORANGE if ici else Style.CONTOUR)
		if _parcours[i]:
			var rayon := 16 if ici else 14
			_indications.draw_texture_rect(_parcours[i], Rect2(centre - Vector2.ONE * rayon, Vector2.ONE * rayon * 2), false)
		if passe:
			var coche := centre + Vector2(10, 10)
			Lisse.cercle(_indications, coche, 7, MENTHE)
			Lisse.polyligne(_indications, PackedVector2Array([coche + Vector2(-4, 0), coche + Vector2(-1, 3),
				coche + Vector2(4, -3)]), Style.CONTOUR, 2)
	_couronne(Vector2(265, 73))
	_texte(_boss, Rect2(281, 56, 96, 34), 17, Style.OR, true)
	if not dernier_butin.is_empty():
		var ligne := Objets.butin(dernier_butin, partie.atelier.qualites)
		var largeur := minf(376, _lettres.get_string_size(ligne, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 28)
		var cadre := Rect2(16, 108, largeur, 28)
		_indications.draw_style_box(Style.boite(Color(Style.CONTOUR, 0.82), Style.OR, 1, 14, 0, 0), cadre)
		_texte(ligne, cadre.grow_individual(-14, 0, -14, 0), 16, MENTHE, true)


func _couronne(c: Vector2) -> void:
	var points := PackedVector2Array([c + Vector2(-10, 5), c + Vector2(-13, -7), c + Vector2(-5, -2),
		c + Vector2(0, -11), c + Vector2(5, -2), c + Vector2(13, -7), c + Vector2(10, 5)])
	Lisse.polygone(_indications, points, Style.ORANGE)
	Lisse.polyligne(_indications, points, Style.OR, 1.6)
	Lisse.ligne(_indications, c + Vector2(-9, 8), c + Vector2(9, 8), Style.OR, 2)


func _resultat(cadre: Rect2) -> void:
	if not _tampons.is_empty():
		_recu_tampons()
		return
	var repli := etat == Etat.REVERS
	_indications.draw_style_box(Style.cuir(), cadre)
	_texte(titre, Rect2(696, 25, 271, 32), 25, Style.PECHE if repli else MENTHE, true)
	_texte(_repos, Rect2(695, 57, 273, 33), 19, Style.CREME, true)
	if repli:
		_cartouche(Langues.texte("EXP_REVERS", [restant]), 271, 394, 508)
	else:
		_couronne(Vector2(727, 42))
		_couronne(Vector2(936, 42))


## Même reçu tant que le repos dure, y compris si le joueur rouvre la
## fenêtre ou prépare déjà une boucle sur une autre carte.
func _recu_tampons() -> void:
	_indications.draw_style_box(Style.cuir(), Rect2(665, 12, 319, 82))
	var ligne := Affichage.gain_tampons(_tampons.size())
	if etat == Etat.VICTOIRE:
		ligne = titre + "  ·  " + ligne
	_texte(ligne, Rect2(676, 18, 297, 23), 20, MENTHE, true)
	_texte(" · ".join(_tampons), Rect2(676, 41, 297, 23), 18, Style.OR, true)
	_texte(_repos, Rect2(676, 64, 297, 22), 16, Style.CREME, true)


func _souvenir() -> void:
	if _tampons.is_empty():
		_cartouche(_repos, 825, 16, 322)
	else:
		_recu_tampons()
	if _accueil < 0.55:
		return
	# Le bâtiment remplace le boss quand celui-ci quitte son socle.
	var ouvert := smoothstep(0.55, 1.03, _accueil)
	var centre := Vector2(842, 212)
	var zoom := 0.15 + 0.85 * ouvert
	_indications.draw_set_transform(centre * (size / REPERE), 0, size / REPERE * zoom)
	var ici := Vector2(0, -37)
	Lisse.cercle(_indications, ici, 78, Style.CONTOUR)
	Lisse.cercle(_indications, ici, 74, Style.OR)
	Lisse.cercle(_indications, ici, 70, Color("ffeec6"))
	_indications.draw_texture_rect(_batiment, Rect2(-72, -111, 144, 144), false)
	_indications.draw_style_box(Style.cuir(), Rect2(-142, 10, 284, 97))
	_texte(titre, Rect2(-126, 20, 252, 37), 25, Style.CREME, true)
	_texte(specialite, Rect2(-118, 56, 236, 36), 23, MENTHE, true)
	_indications.draw_set_transform(Vector2.ZERO, 0, size / REPERE)


func _envol() -> void:
	if _accueil <= 0.7 or _accueil >= DUREE_ACCUEIL:
		return
	var t := inverse_lerp(0.7, DUREE_ACCUEIL, _accueil)
	for i: int in 7:
		var direction := Vector2.UP.rotated((i - 3) * 0.34)
		var pos := Vector2(569, 234) + direction * (73 + 134 * t)
		var r := 10 * sin(PI * t)
		var rouge := Color("ff6170")
		Lisse.cercle(_coeurs, pos + Vector2(-0.4, 0) * r, r * 0.59, rouge)
		Lisse.cercle(_coeurs, pos + Vector2(0.4, 0) * r, r * 0.59, rouge)
		Lisse.polygone(_coeurs, PackedVector2Array([pos + Vector2(-0.94, 0.2) * r,
			pos + Vector2(0.94, 0.2) * r, pos + Vector2.DOWN * r * 1.2]), rouge)
		Lisse.cercle(_coeurs, pos - Vector2(0.45, 0.16) * r, 0.18 * r, Color.WHITE)


func _jauge(cadre: Rect2, nom: String, valeur: int, maximum: int, couleur: Color) -> void:
	var p := cadre.position
	var largeur := cadre.size.x
	_indications.draw_style_box(Style.cuir(), cadre)
	_texte(nom, Rect2(p + Vector2(19, 11), Vector2(largeur - 67, 33)), 22, Style.OR if couleur == ORANGE else Style.CREME)
	_losange(p + Vector2(largeur - 32, 29), Color("eea531"), 11)
	var barre := Rect2(p + Vector2(18, 46), Vector2(largeur - 36, 25))
	Lisse.rect(_indications, barre.grow(1.3), Color("bdaf9d"), 13)
	Lisse.rect(_indications, barre, Style.NUIT, 12)
	var remplie := barre.grow(-1.5)
	remplie.size.x *= clampf(float(valeur) / maximum, 0, 1)
	if remplie.size.x > 0:
		Lisse.rect(_indications, remplie, couleur.darkened(0.22), 11)
		var reflet := remplie
		reflet.size.y *= 0.5
		Lisse.rect(_indications, reflet, couleur.lightened(0.18), 6)
	var texte := "%d / %d" % [valeur, maximum]
	var origine := barre.position + Vector2(0, 20)
	_indications.draw_string_outline(_chiffres, origine, texte, HORIZONTAL_ALIGNMENT_CENTER, barre.size.x, 20, 5, Style.NUIT)
	_indications.draw_string(_chiffres, origine, texte, HORIZONTAL_ALIGNMENT_CENTER, barre.size.x, 20, Color.WHITE)


## Bannière du palier ouvert, tant que dure le repos.
func _annoncer_palier() -> void:
	var texte := Langues.texte("ASCENSION_DEBLOQUE", [_palier_ouvert])
	# Entre l'itinéraire et le bilan, sans couvrir l'équipe.
	var cadre := Rect2(402, 15, 253, 80)
	_indications.draw_style_box(Style.dore(), cadre)
	_texte(texte, Rect2(436, 22, 185, 36), 26, Style.CONTOUR, true)
	_texte(Langues.texte("ASCENSION_PROMESSE"), Rect2(436, 58, 185, 26), 16, Style.CONTOUR, true)
	for x: float in [cadre.position.x + 18, cadre.end.x - 18]:
		_etoile(Vector2(x, 55), 15, Style.CONTOUR)
		_etoile(Vector2(x, 55), 11, Color("fffeda"))


func _etoile(centre: Vector2, rayon: float, couleur: Color) -> void:
	var points := PackedVector2Array()
	for i: int in 10:
		points.append(centre + Vector2.UP.rotated(i * PI / 5) * rayon * (1.0 if i % 2 == 0 else 0.48))
	Lisse.polygone(_indications, points, couleur)


func _eclat() -> void:
	var centre := Vector2(618, 99 if _repos.is_empty() else 135)
	_indications.draw_set_transform(centre * (size / REPERE), deg_to_rad(-9), size / REPERE)
	# Contour de .tm .impact:before dans jeu.css, centré sur les dégâts.
	var pointes := PackedVector2Array()
	for point: Vector2 in [Vector2(47,25), Vector2(55,0), Vector2(57,26), Vector2(84,8),
			Vector2(71,33), Vector2(98,26), Vector2(74,44), Vector2(100,52), Vector2(74,59),
			Vector2(98,79), Vector2(65,68), Vector2(66,91), Vector2(51,69), Vector2(33,100),
			Vector2(38,70), Vector2(5,90), Vector2(26,62), Vector2(0,63), Vector2(26,49),
			Vector2(1,25), Vector2(36,38), Vector2(23,4)]:
		pointes.append((point - Vector2(50, 50)) * Vector2(1.42, 1.14))
	Lisse.polygone(_indications, pointes, Style.OR)
	Lisse.polygone(_indications, Transform2D(0.15, Vector2.ZERO).scaled(Vector2.ONE * 0.7) * pointes, Color("fffeda"))
	var texte := str(degats)
	var taille := 60 if texte.length() <= 2 else 43
	var origine := Vector2(-60, taille * 0.36)
	_indications.draw_string_outline(_frappe, origine + Vector2(1, 3), texte, HORIZONTAL_ALIGNMENT_CENTER, 120, taille, 9, Style.CONTOUR)
	_indications.draw_string_outline(_frappe, origine, texte, HORIZONTAL_ALIGNMENT_CENTER, 120, taille, 7, Color("5b2b11"))
	_indications.draw_string(_frappe, origine, texte, HORIZONTAL_ALIGNMENT_CENTER, 120, taille, Color("ffdd4a"))
