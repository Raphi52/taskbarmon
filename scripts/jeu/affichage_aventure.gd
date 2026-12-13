## À droite du village, entre la couveuse et les boutons de la bande. La simulation reste dans Partie.
extends Node2D

const Bande := preload("res://scripts/bande.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const CreatureJeu := preload("res://scripts/jeu/creature_jeu.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")
const ENCRE := Color("3b2a3a")
const CREME := Color("fff7ea")
const OR := Color("ffd45c")
const VERT := Color("67ddaa")
const ROSE := Color("f67383")
const MARGE_DROITE := 118.0
const TAILLE_MIN := 9

var partie: Partie
var heros: Dictionary = {}
var adversaire := CreatureJeu.new()
var revelation := CreatureJeu.new()
var _duree_revelation := 0.0
var _demo := false
var largeur := 0.0
var compacte := false
var bandeau := false
var alerte := false
## Libellé court fourni par le choix de destination (sans effet sur la simulation).
var objectif := ""
var unite_objectif := ""
var _terrain := 0.0
var _temps := 0.0
var _impact := 0.0
var _point := Vector2.ZERO
var _police: Font = preload(Langues.CHEMIN_POLICE) as Font


func _ready() -> void:
	add_to_group(Bande.GROUPE_ZONES)
	adversaire.sauvage = true
	adversaire.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(adversaire)
	revelation.sauvage = true
	revelation.process_mode = Node.PROCESS_MODE_DISABLED
	revelation.hide()
	add_child(revelation)


func reveler(espece: String, variante: int, demo: bool) -> void:
	var fiche: Dictionary = partie.especes[espece]
	revelation.configurer(fiche, {"uid": 0, "stade": 1, "variante": variante}, partie.decalage_teinte(fiche, variante))
	_demo = demo
	_duree_revelation = 5.0
	revelation.show()
	animer(0.0)


func effacer_revelation() -> void:
	_duree_revelation = 0.0
	revelation.hide()
	queue_redraw()


func placer(ecran: float, reduite := false, y := 0.0) -> void:
	compacte = reduite
	position.y = y
	if compacte:
		var cadre := Bande.cadre_jeu(ecran, y)
		position = cadre.position
		largeur = cadre.size.x
		_terrain = clampf(largeur * 0.56, 125.0, 205.0)
		animer(0.0)
		return
	largeur = clampf(ecran * 0.39, 240.0, 322.0)
	position.x = maxf(0.0, ecran - MARGE_DROITE - largeur)
	_terrain = largeur - clampf(largeur * 0.46, 120.0, 158.0)
	animer(0.0)


func intervalles_clic() -> Array[Vector2]:
	var zones: Array[Vector2] = []
	if not heros.is_empty():
		zones.append(Vector2(position.x, position.x + largeur))
	return zones


func _bouton() -> Rect2:
	if compacte:
		return Rect2(_terrain - 78, 1, 43, 14)
	return Rect2(42, 1, minf(66.0, _terrain - 83.0), 16)


func clic(point: Vector2) -> bool:
	if not is_visible_in_tree() or bandeau or heros.is_empty() or partie.aventure.niveau <= 1 or not _bouton().has_point(point - position):
		return false
	return partie.aventure.rejouer(partie.aventure.niveau - 1)


## La charge et le recul s'alignent sur le vrai coup, même après rechargement. Les héros restent
## dans Creatures pour garder les caresses et les infobulles de la bande.
func animer(delta: float) -> void:
	if _duree_revelation > 0.0:
		_duree_revelation -= delta
		revelation.position = Vector2(_terrain + 25, 51 - 3 * absf(sin(_temps * 5)))
		revelation.scale = Vector2.ONE * (0.87 + 0.08 * sin(_temps * 5))
		if compacte:
			revelation.position = Vector2(_terrain + 17, 38 - 2 * absf(sin(_temps * 5)))
			revelation.scale = Vector2.ONE * 0.75
		if _duree_revelation <= 0.0:
			effacer_revelation()
	if heros.is_empty() or largeur <= 0.0:
		adversaire.hide()
		queue_redraw()
		return
	_temps += delta
	var a := partie.aventure
	var phase: float = (a.secondes + partie.fraction_seconde) / a.secondes_par_coup
	var charge: float = smoothstep(0.74, 1.0, phase) if phase > 0.5 else 1.0 - smoothstep(0.0, 0.16, phase)
	_impact = 1.0 - smoothstep(0.0, 0.19, phase) if a.restant < int(a.cible.total) else 0.0
	if a.repos > 0:
		charge = 0.0
	var espace: float = _terrain - 60.0
	var pas: float = minf(43.0, espace / heros.size())
	if compacte:
		espace = _terrain - 47.0
		pas = minf(47, (espace - 4) / heros.size())
	var membres: Array = heros.values()
	for i: int in membres.size():
		var v: CreatureJeu = membres[i]
		var x: float = position.x + espace - pas * (i + 0.5) + charge * 13.0
		var taille: float = minf(0.97 if v.stade == 2 else 0.86, pas / 39.0)
		if compacte:
			x = position.x + espace - pas * (i + 0.5) + charge * 4.0
			taille = minf(0.73 if v.stade == 2 else 0.69, pas / 45.0)
			if bandeau:
				taille = minf(taille, 0.56)
		v.scale = Vector2.ONE * taille
		v._angle_outil = -0.15 + charge * 0.82
		v._joie = maxf(0, v._joie - delta)
		v.queue_redraw()
		v.rotation = charge * 0.16
		v.position = Vector2(x, Bande.SOL - 3.0 - 4.0 * sin(charge * PI) - absf(sin(_temps * 4.8 + i)) * 2.0)
		if compacte:
			v.position.y = position.y + 40 - 2 * sin(charge * PI) - absf(sin(_temps * 4.8 + i)) * 1.8
			v.position.y -= 2 * sin(PI * v._joie / 0.6)
	var bilan: bool = a.repos > 0 and not a.dernier_gain.defaite
	var espece: String = a.dernier_gain.espece if bilan else a.cible.espece
	_point = Vector2(_terrain - 29.0 + _impact * 3.0, Bande.SOL - 1.0)
	if compacte:
		_point = Vector2(_terrain - 22 + _impact * 2, 44)
	adversaire.visible = espece != ""
	if adversaire.visible:
		if adversaire.espece_id != espece:
			adversaire.configurer(partie.especes[espece], {"uid": 0, "stade": 1}, 0.0)
		var taille: float = 1.07 if bilan or a.cible.type == "boss" else 0.89
		if compacte:
			taille = 0.78 if bilan or a.cible.type == "boss" else 0.76
			if bandeau:
				taille = 0.63
		adversaire.position = _point - Vector2(0, absf(sin(_temps * 4.0)) * (5.0 if bilan else 2.0))
		adversaire.scale = Vector2(-taille * (1.0 + _impact * 0.1), taille * (1.0 - _impact * 0.18))
		adversaire.rotation = _impact * 0.23
		adversaire.modulate = Color.WHITE.lerp(ROSE, _impact * 0.55)
	queue_redraw()


func titre() -> String:
	var a := partie.aventure
	if a.repos > 0:
		if a.dernier_gain.defaite:
			return Langues.texte("AVENTURE_REPLI", [a.niveau])
		if a.dernier_gain.capture:
			return Langues.texte("AVENTURE_CAPTURE", [Langues.nom_espece(partie.especes[a.dernier_gain.espece])])
		return Langues.texte("CROISEMENT_VICTOIRE")
	if a.cible.type == "ressource":
		return Langues.ressource(partie.ressource_du_poste(a.cible.poste))
	var nom: String = Langues.nom_espece(partie.especes[a.cible.espece])
	return Langues.texte("AVENTURE_BOSS" if a.cible.type == "boss" else "AVENTURE_ENNEMI", [nom])


## Le gain reste prioritaire si le libellé complet ne tient pas dans la langue du joueur.
func _texte_gain(gain: Dictionary, place: float) -> String:
	var quantite := Langues.gain(partie.ressource_du_poste(gain.poste), gain.quantite)
	var complet := quantite + " · " + Langues.texte("AVENTURE_XP", [gain.xp])
	return complet if _police.get_string_size(complet, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x <= place else quantite


## L'objectif ne disparaît pas quand le rejeu, la couronne ou l'alerte prend de la place.
func _objectif_compact(place: float, avec_unite := false) -> String:
	var court := objectif.replace(" → ", "→").replace(" · ", " ")
	var but := objectif.get_slice(" · ", 0).replace(" → ", "→")
	var formats: Array[String] = []
	if avec_unite and not unite_objectif.is_empty():
		formats.append(objectif + " " + unite_objectif)
		formats.append(court + " " + unite_objectif)
	formats.append_array([objectif, court, but])
	for texte: String in formats:
		if _police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, TAILLE_MIN).x <= place:
			return texte
	return but.left(3) + "…" + but.substr(but.find("→")) if but.contains("→") else but


func _xp_a_part(gain: Dictionary, recu: String) -> String:
	var xp := Langues.texte("AVENTURE_XP", [gain.xp])
	return "" if recu.ends_with(xp) else xp


func _texte(texte: String, x: float, y: float, place: float, taille: int, couleur: Color) -> void:
	while taille > TAILLE_MIN and _police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x > place:
		taille -= 1
	draw_string(_police, Vector2(x, y), texte, HORIZONTAL_ALIGNMENT_CENTER, place, taille, couleur)


func _jauge(rect: Rect2, proportion: float, teinte: Color) -> void:
	Lisse.rect(self, rect, ENCRE, rect.size.y * 0.5)
	var barre: Rect2 = rect.grow(-1.5)
	barre.size.x *= proportion
	if barre.size.x > 0.0:
		Lisse.rect(self, barre, teinte, minf(barre.size.x, barre.size.y) * 0.5)


func _draw() -> void:
	if heros.is_empty() or largeur <= 0.0:
		return
	if compacte:
		_dessiner_compact()
		return
	var a := partie.aventure
	var bilan: bool = a.repos > 0
	var boss: bool = a.cible.type == "boss"
	var couleur: Color = VERT if a.cible.type == "ressource" else (OR if boss else ROSE)
	var panneau := Rect2(_terrain, 3.0, largeur - _terrain - 2.0, 56.0)
	Lisse.rect(self, panneau.grow(1.5), ENCRE, 12.0)
	Lisse.rect(self, panneau, CREME, 10.5)
	Lisse.rect(self, Rect2(1, 1, 39, 16), ENCRE, 8.0)
	_texte(Langues.texte("AVENTURE_NIVEAU", [a.niveau]), 2, 13, 37, 11, OR)
	if a.niveau > 1:
		var bouton := _bouton()
		Lisse.rect(self, bouton, ENCRE, 8.0)
		_texte(Langues.texte("AVENTURE_REJOUER", [a.niveau - 1]), bouton.position.x, 13, bouton.size.x, 10, CREME)
	_jauge(Rect2(3.0, 56.5, _terrain - 61.0, 6), float(a.vie) / a.vie_max, VERT)
	if bilan:
		couleur = ROSE if a.dernier_gain.defaite else VERT
		Lisse.rect(self, Rect2(_terrain + 3, 6, panneau.size.x - 6, 21), couleur, 8.0)
		_texte(titre(), _terrain + 4, 21, panneau.size.x - 8, 13, ENCRE)
		_texte(Langues.texte("AVENTURE_NIVEAU", [a.niveau]), _terrain, 39, panneau.size.x, 11, ENCRE)
	else:
		_texte(titre(), _terrain + 4, 18, panneau.size.x - 8, 13, ENCRE)
		_jauge(Rect2(_terrain + 6, 22, panneau.size.x - 12, 15), float(a.restant) / int(a.cible.total), couleur)
		var pv := "%d / %d" % [a.restant, a.cible.total]
		var pos := Vector2(_terrain, 33)
		draw_string_outline(_police, pos, pv, HORIZONTAL_ALIGNMENT_CENTER, panneau.size.x, 10, 3, ENCRE)
		draw_string(_police, pos, pv, HORIZONTAL_ALIGNMENT_CENTER, panneau.size.x, 10, CREME)
	var gain: Dictionary = a.dernier_gain
	if not gain.is_empty() and not gain.defaite:
		var place := panneau.size.x - 6
		_texte(_texte_gain(gain, place), _terrain + 3, 53, place, 11, ENCRE)
	elif not objectif.is_empty():
		_texte(objectif, _terrain + 3, 53, panneau.size.x - 6, 12, ENCRE)
	else:
		for i: int in a.etapes.size():
			var p := Vector2(_terrain + panneau.size.x * 0.5 + (i - 2) * 13, 48)
			Lisse.cercle(self, p, 4, ENCRE)
			Lisse.cercle(self, p, 2.7, couleur if i <= a.etape else CREME)
	# La révélation occupe uniquement le cartel des gains. La rencontre et
	# ses points de vie poursuivent leur progression à gauche.
	if revelation.visible:
		Lisse.rect(self, panneau, OR, 10.5)
		Lisse.rect(self, panneau.grow(-3), CREME, 8)
		var x := _terrain + 48
		var place := panneau.size.x - 52
		var fiche: Dictionary = partie.especes[revelation.espece_id]
		_texte(Langues.texte("SHINY_DEMO" if _demo else "SHINY_GAIN"), x, 18, place, 12, ENCRE)
		_texte(Langues.nom_espece(fiche), x, 34, place, 13, ENCRE)
		_texte(Langues.texte("SHINY_TYPE", [["I", "II", "III"][revelation.variante - 1]]), x, 50, place, 12, ENCRE)
	if not adversaire.visible:
		_gisement(_point, str(a.cible.poste))
	elif boss or (bilan and not gain.defaite):
		_couronne(Vector2(_point.x, 10.0))
	if _impact > 0.0:
		for i: int in 5:
			var axe := Vector2.from_angle(2.0 + i * 0.55)
			var p := _point + Vector2(-17, -19)
			Lisse.ligne(self, p + axe * 5, p + axe * (6 + _impact * 10), OR, 2.5)


## L'en-tête peut céder sa place au bandeau d'un duel, sans déplacer l'équipe.
func _dessiner_compact() -> void:
	var a := partie.aventure
	var bilan := a.repos > 0
	var gain := a.dernier_gain
	var boss: bool = a.cible.type == "boss" and not bilan
	var ressource: bool = a.cible.type == "ressource"
	var teinte: Color = VERT if ressource else (OR if boss else ROSE)
	var panneau := Rect2(_terrain, 2, largeur - _terrain - 2, 44)
	Lisse.rect(self, panneau, CREME, 7)
	var butin: bool = not gain.is_empty() and not gain.defaite
	if alerte:
		var c := Vector2(largeur - 18 if bandeau else _terrain - 7, 8)
		Lisse.cercle(self, c, 6, ROSE)
		_texte("!", c.x - 6, 12, 12, 12, ENCRE)
	if not bandeau:
		var niveau := Langues.texte("AVENTURE_NIVEAU", [a.niveau])
		var etape := "%d/%d" % [a.etape + 1, a.etapes.size()]
		var place := _terrain - 35.0 if boss or bilan else _terrain - (15.0 if alerte else 4.0)
		if a.niveau > 1:
			var bouton := _bouton()
			Lisse.rect(self, bouton, Color("685775"), 6)
			_texte(Langues.texte("AVENTURE_REJOUER", [a.niveau - 1]), bouton.position.x, 12, bouton.size.x, 10, CREME)
			place = bouton.position.x - 2
		if place < 55:
			niveau = str(a.niveau) + " ·"
		var titre_terrain := niveau + "  " + etape
		if butin and not objectif.is_empty():
			titre_terrain = _objectif_compact(place - 1)
		_texte(titre_terrain, 1, 12, place - 1, 11, OR)
		var nom := titre()
		if not bilan:
			if ressource:
				nom = Langues.texte("BANDE_CHAMPS") if a.cible.poste == "ferme" else Langues.texte("BANDE_RECOLTE", [nom])
			elif not boss:
				nom = Langues.texte("BANDE_COMBAT", [Langues.nom_espece(partie.especes[a.cible.espece])])
		_texte(nom, _terrain + 2, 14, panneau.size.x - 4, 12, ENCRE)
	_jauge(Rect2(7, 42, _terrain - 53, 5), float(a.vie) / a.vie_max, VERT)
	var jauge := Rect2(_terrain + 4, 17, panneau.size.x - 8, 13)
	var recu := _texte_gain(gain, panneau.size.x - 4) if butin else ""
	var xp := _xp_a_part(gain, recu) if butin else ""
	if not xp.is_empty():
		var largeur_xp := _police.get_string_size(xp, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		jauge.size.x -= largeur_xp + 3
		_texte(xp, jauge.end.x + 3, 27, largeur_xp, 10, ENCRE)
	var statut := "%d / %d" % [a.restant, a.cible.total]
	if bilan:
		teinte = ROSE if gain.defaite else VERT
		statut = Langues.texte("AVENTURE_NIVEAU", [a.niveau])
	_jauge(jauge, float(a.restant) / int(a.cible.total), teinte)
	var pos := Vector2(jauge.position.x, 27)
	draw_string_outline(_police, pos, statut, HORIZONTAL_ALIGNMENT_CENTER, jauge.size.x, 10, 3, ENCRE)
	draw_string(_police, pos, statut, HORIZONTAL_ALIGNMENT_CENTER, jauge.size.x, 10, CREME)
	if butin:
		_texte(recu, _terrain + 2, 42, panneau.size.x - 4, 12, ENCRE)
	elif not objectif.is_empty():
		var place := panneau.size.x - 4
		_texte(_objectif_compact(place, true), _terrain + 2, 42, place, 11, ENCRE)
	else:
		for i: int in a.etapes.size():
			var p := Vector2(_terrain + panneau.size.x * 0.5 + (i - 2) * 13, 38)
			Lisse.cercle(self, p, 4, ENCRE)
			Lisse.cercle(self, p, 2.7, teinte if i <= a.etape else CREME)
	if not adversaire.visible:
		_gisement(_point, str(a.cible.poste))
	elif not bandeau and (boss or (bilan and not gain.defaite)):
		_couronne(Vector2(_terrain - 24, 9))
	if revelation.visible:
		Lisse.rect(self, panneau, OR, 7)
		var place := panneau.size.x - 35
		_texte(Langues.texte("SHINY_DEMO" if _demo else "SHINY_GAIN"), _terrain + 33, 14, place, 11, ENCRE)
		_texte(Langues.nom_espece(partie.especes[revelation.espece_id]), _terrain + 33, 28, place, 12, ENCRE)
		_texte(Langues.texte("SHINY_TYPE", [["I", "II", "III"][revelation.variante - 1]]), _terrain + 33, 41, place, 10, ENCRE)


func _couronne(c: Vector2) -> void:
	var couronne := PackedVector2Array([c + Vector2(-8, 2), c + Vector2(-10, -6), c + Vector2(-4, -2),
		c + Vector2(0, -8), c + Vector2(4, -2), c + Vector2(10, -6), c + Vector2(8, 2)])
	Lisse.polygone(self, couronne, OR)
	Lisse.polyligne(self, couronne, ENCRE, 1.5, true)


## Chaque métier a une silhouette propre. Le gisement se réduit à chaque prélèvement.
func _gisement(p: Vector2, poste: String) -> void:
	var a := partie.aventure
	var echelle: float = 0.67 + 0.33 * float(a.restant) / int(a.cible.total)
	if compacte:
		echelle *= 0.62 if bandeau else 0.80
	draw_set_transform(p, _impact * 0.12, Vector2.ONE * echelle)
	Lisse.ellipse(self, Vector2.ZERO, Vector2(22, 3), Color(ENCRE, 0.45))
	if poste == "mine":
		for i: int in 3:
			var x: float = (i - 1) * 12.0
			var h: float = 38.0 if i == 1 else 25.0
			var cristal := PackedVector2Array([Vector2(x - 6, 0), Vector2(x - 8, -h + 9), Vector2(x, -h),
				Vector2(x + 8, -h + 9), Vector2(x + 6, 0)])
			Lisse.polygone(self, cristal, Color("69ceff"))
			Lisse.polyligne(self, cristal, ENCRE, 2.0, true)
			Lisse.ligne(self, Vector2(x - 3, -h + 9), Vector2(x - 2, -h * 0.4), CREME, 2.5)
	elif poste == "ferme":
		for i: int in 3:
			var p0 := Vector2((i - 1) * 12, -9 - (i % 2) * 11)
			Lisse.ellipse(self, p0 + Vector2(3, -12), Vector2(5, 8), Color("7dc953"))
			Lisse.cercle(self, p0, 10, ENCRE)
			Lisse.cercle(self, p0, 8, ROSE)
			Lisse.cercle(self, p0 - Vector2(3, 3), 2, CREME)
	elif poste == "atelier":
		for i: int in 2:
			var x: float = (i - 0.5) * 19
			Lisse.rect(self, Rect2(x - 4, -36 + i * 6, 8, 34 - i * 6), ENCRE, 2)
			Lisse.rect(self, Rect2(x - 8, -37 + i * 6, 16, 11), OR, 3)
			Lisse.cadre(self, Rect2(x - 8, -37 + i * 6, 16, 11), ENCRE, 1.5, 3)
	else:
		Lisse.ellipse(self, Vector2(0, -14), Vector2(21, 14), ROSE)
		Lisse.ellipse(self, Vector2(0, -19), Vector2(22, 9), ENCRE)
		Lisse.ellipse(self, Vector2(0, -19), Vector2(19, 7), OR)
		for i: int in 3:
			Lisse.cercle(self, Vector2((i - 1) * 8, -31 - i * 3), 4, CREME)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
