## Vue en direct de l'expédition. Les secondes, les coups, les récompenses et
## les rencontres appartiennent exclusivement à Partie. Seuls les mouvements
## de respiration et la durée de l'éclat ont une horloge graphique.
extends Control

const Partie := preload("res://scripts/jeu/partie.gd")
const Creature := preload("res://scripts/jeu/creature_jeu.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")
const SOCLE := preload("res://assets/caravane/socle.png")
const MENTHE := Color("54eaa4")
const ORANGE := Color("ff864f")
const DUREE_IMPACT := 0.52
## Proportions de jeu.css .tm.x6. Chaque rectangle décrit gauche, bas, largeur,
## hauteur en fractions du cadre, dans l'ordre u0, u1, u2 et boss.
const PLACES := [
	Rect2(0.38, 0.15, 0.25, 0.54), Rect2(0.192, 0.30, 0.20, 0.46),
	Rect2(0.01, 0.22, 0.20, 0.46), Rect2(0.685, 0.15, 0.30, 0.51)
]

var partie: Partie
var equipe: Array[Creature] = []
var adversaire := Creature.new()
var gisement := TextureRect.new()
var degats := 0
var vie := 0
var restant := 0
var total := 0
var niveau := 0
var etape := 0
var titre := ""
var gain := ""
var _nom_equipe := ""
var _repos := ""
var _temps := 0.0
var _impact := 0.0
var _rencontre := -1
var _precedent := 0
var _socles: Array[TextureRect] = []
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
	for i: int in PLACES.size():
		var socle := TextureRect.new()
		socle.texture = SOCLE
		socle.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		socle.mouse_filter = MOUSE_FILTER_IGNORE
		socle.draw.connect(_ombre.bind(socle))
		_socles.append(socle)
		add_child(socle)
		if i < Partie.Aventure.MAX_AVENTURIERS:
			equipe.append(Creature.new())
	# L'avant du triangle passe devant les deux partenaires.
	for mon: Creature in [equipe[2], equipe[1], equipe[0], adversaire]:
		mon.process_mode = PROCESS_MODE_DISABLED
		add_child(mon)
	gisement.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gisement.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gisement.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(gisement)
	_indications.mouse_filter = MOUSE_FILTER_IGNORE
	_indications.draw.connect(_dessiner)
	add_child(_indications)
	resized.connect(_placer)


func _ombre(socle: TextureRect) -> void:
	Lisse.ellipse(socle, socle.size * Vector2(0.5, 0.46), socle.size * Vector2(0.3, 0.17), Color("21361599"))


func _placer() -> void:
	for i: int in PLACES.size():
		var cadre: Rect2 = PLACES[i]
		var sol := _socles[i]
		sol.size = size * cadre.size * Vector2(1, 0.32)
		sol.position = size * Vector2(cadre.position.x, 1.0 - cadre.position.y) - Vector2(0, sol.size.y)
	_animer()
	_indications.queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_temps += delta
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
		if mon.visible and (mon.uid != c.uid or mon.stade != c.stade or mon.variante != c.variante or mon.espece_id != c.espece):
			return true
	return false


func _habiller(mon: Creature, espece: String, c: Dictionary) -> void:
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
	_lire_coup(reprise)
	var a := partie.aventure
	var g := a.dernier_gain
	var bilan := a.repos > 0 and not g.is_empty()
	_secondes_repos = a.repos
	var cible := g if bilan else a.cible
	niveau = cible.get("niveau", a.niveau)
	etape = cible.get("etape", a.etape)
	vie = cible.get("vie", a.vie)
	restant = cible.get("restant", a.restant)
	total = Partie.Aventure._resistance(a.niveaux[niveau - 1], a.etapes[etape]) if bilan else a.cible.total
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
		_nom_equipe = "%s %d/%d" % [Langues.texte("BANDE_AVENTURE"), nombre, equipe.size()]
	_socles.back().visible = nombre > 0
	adversaire.visible = nombre > 0 and cible.type != "ressource"
	gisement.visible = nombre > 0 and cible.type == "ressource"
	if adversaire.visible:
		_habiller(adversaire, cible.espece, {})
		var nom := Langues.nom_espece(partie.especes[cible.espece])
		titre = Langues.texte("AVENTURE_BOSS" if cible.type == "boss" else "AVENTURE_ENNEMI", [nom])
		if bilan:
			if g.defaite:
				titre = Langues.texte("AVENTURE_REPLI", [a.niveau])
			elif g.capture:
				titre = Langues.texte("AVENTURE_CAPTURE", [nom])
			else:
				titre = Langues.texte("CROISEMENT_VICTOIRE")
	elif gisement.visible:
		gisement.texture = Style.POSTES[cible.poste]
		titre = Langues.ressource(partie.ressource_du_poste(cible.poste))
	else:
		titre = Langues.texte("AVENTURE_VIDE")
		niveau = a.niveau
		etape = a.etape
	gain = _butin(g)
	_animer()
	_indications.queue_redraw()


func _butin(g: Dictionary) -> String:
	if g.is_empty() or g.defaite:
		return Langues.texte("AVENTURE_SANS_GAIN")
	var unite := Langues.ressource(partie.ressource_du_poste(g.poste))
	var recu := float(g.credite)
	var texte := Langues.texte("GAIN_PLEIN", [unite]) if recu == 0 else \
		Langues.texte("AVENTURE_BUTIN", [str(recu).trim_suffix(".0"), unite])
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
		var hauteur: float = PLACES[i].size.y * size.y
		var pied := socle.position + Vector2(socle.size.x * 0.5, hauteur * 0.15)
		var boite := Vector2(socle.size.x * 0.91, hauteur * 0.93)
		if i == equipe.size() and gisement.visible:
			gisement.size = boite
			gisement.position = pied - Vector2(boite.x * 0.5, boite.y * 0.94) + Vector2.RIGHT * recul * 4
			continue
		var mon := equipe[i] if i < equipe.size() else adversaire
		if mon.texture != null:
			boite /= _proportions.get(mon.texture.resource_path, Vector2.ONE)
		var cote := minf(boite.x, boite.y)
		var souffle := sin(_temps * 3.8 + i * 1.7)
		mon.position = pied + Vector2(0, (0.015 - souffle * 0.009) * cote)
		mon.scale = Vector2(1, 1 + 0.014 * souffle) * cote / Creature.HAUTEUR_IMAGE
		if mon == adversaire:
			mon.scale.x *= -1
			mon.position.x += recul * cote * 0.04
			mon.rotation = recul * 0.08
			mon.modulate = Color.WHITE.lerp(Color("ffb482"), recul * 0.65)
		else:
			mon.position += Vector2(charge * (0.085 if i == 0 else 0.034), -0.035 * sin(PI * charge)) * cote
			mon.rotation = 0.056 * charge


## Les textes et les jauges sont dessinés au-dessus des acteurs, dans le
## repère de la maquette (1 % de la largeur vaut dix unités).
func _dessiner() -> void:
	_indications.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * (size.x / 1000.0))
	_niveau()
	if not _socles.back().visible:
		_cartouche(titre, 500, 207, 820)
		return
	_jauge(Rect2(37, 351, 266, 89), _nom_equipe, vie, partie.aventure.vie_max, MENTHE)
	_jauge(Rect2(693, 20, 286, 89), titre, restant, total, ORANGE)
	_cartouche(gain, 750, 392, 425, true)
	if not _repos.is_empty():
		_cartouche(_repos, 456, 20, 428)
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


func _cartouche(texte: String, x: float, y: float, maximum: float, droite := false) -> void:
	var largeur := minf(maximum, _lettres.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 40)
	var cadre := Rect2(x - largeur * (1 if droite else 0.5), y, largeur, 48)
	_indications.draw_style_box(Style.capsule(), cadre)
	_texte(texte, cadre.grow_individual(-17, 0, -17, 0), 21, Style.CREME, true)


func _losange(point: Vector2, couleur: Color, rayon: float) -> void:
	var coins := PackedVector2Array([point + Vector2.UP * rayon, point + Vector2.RIGHT * rayon,
		point + Vector2.DOWN * rayon, point + Vector2.LEFT * rayon])
	Lisse.polygone(_indications, coins, couleur)
	Lisse.polyligne(_indications, coins, Style.OR, 2, true)


func _niveau() -> void:
	var cadre := Rect2(17, 20, 197, 54)
	_indications.draw_style_box(Style.cuir(), cadre)
	_texte(Langues.texte("AVENTURE_NIVEAU", [niveau]), Rect2(37, 20, 72, 54), 20, Style.OR)
	for i: int in partie.aventure.etapes.size():
		var centre := Vector2(121 + i * 15, 47)
		if i == partie.aventure.etapes.size() - 1:
			_losange(centre + Vector2(5, 0), Style.CREME if i <= etape else Style.CONTOUR, 9)
		else:
			Lisse.cercle(_indications, centre, 5.3, Style.OR)
			if i > etape:
				Lisse.cercle(_indications, centre, 3.6, Style.CONTOUR)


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


func _eclat() -> void:
	var facteur := size.x / 1000.0
	var centre := Vector2(618, 99 if _repos.is_empty() else 135)
	_indications.draw_set_transform(centre * facteur, deg_to_rad(-9), Vector2.ONE * facteur)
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
