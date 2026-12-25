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
const Pose := preload("res://scripts/interface/pose.gd")
const Paysage := preload("res://scripts/interface/paysage_aventure.gd")
const Objets := preload("res://scripts/interface/objets_equipement.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")
const DUREE_IMPACT := 0.52
const DUREE_ACCUEIL := 1.65
## Le panneau pose la page sur toute sa surface (panneau.gd, _loger) : le paysage en est le fond.
var page_refaite := true
const REPERE := Paysage.CADRE
## Les quatre cartes blanches posées sur le paysage (art/cible/aventure.png).
const CADRE_NIVEAU := Rect2(112, 14, 356, 98)
const CADRE_CIBLE := Rect2(802, 14, 290, 66)
const CADRE_EQUIPE := Rect2(112, 522, 250, 66)
const CADRE_CARNET := Rect2(802, 522, 384, 66)
## Le reçu passe entre l'équipe et le carnet, sous les pieds.
const CADRE_GAIN := Rect2(374, 556, 416, 32)
enum Etat { VIDE, COMBAT, GISEMENT, CAPTURE, VICTOIRE, REVERS }
## Milieu des pieds puis place laissée au dessin (largeur, hauteur), dans l'ordre u0, u1, u2 et boss.
const PLACES: Array[Rect2] = [
	Rect2(605, 494, 236, 244), Rect2(410, 500, 172, 178), Rect2(230, 468, 150, 166), Rect2(975, 490, 226, 204)
]
## Le trio se resserre pour accueillir le compagnon. Ce tableau ne modifie
## jamais la composition de l'équipe de combat.
const ACCUEIL: Array[Rect2] = [
	Rect2(520, 494, 200, 224), Rect2(334, 500, 142, 166), Rect2(194, 468, 128, 154), Rect2(704, 492, 196, 204)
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
var _impact := 0.0
var _rencontre := -1
var _precedent := 0
var _socles: Array[Control] = []
## Largeur et hauteur laissées à chaque dessin, à la taille de la page.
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


func _init(p: Partie) -> void:
	partie = p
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
		add_child(socle)
		if i < Partie.Aventure.MAX_AVENTURIERS:
			equipe.append(Creature.new())
	# L'avant du triangle passe devant les deux partenaires.
	adversaire.scale.x = -1
	for mon: Creature in [equipe[2], equipe[1], equipe[0], adversaire, compagnon]:
		mon.process_mode = PROCESS_MODE_DISABLED
		# La page pose la sienne, qui reste au sol pendant les bonds.
		mon.avec_ombre = false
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
	Lisse.ellipse(socle, socle.size * 0.5, socle.size * 0.5, Style.OMBRE_SOL)


func _placer_socles() -> void:
	var trajet := smoothstep(0.16, 0.98, _accueil) if etat == Etat.CAPTURE else 0.0
	for i: int in PLACES.size():
		var place := PLACES[i]
		if trajet > 0:
			place = Rect2(place.position.lerp(ACCUEIL[i].position, trajet), place.size.lerp(ACCUEIL[i].size, trajet))
		var sol := _socles[i]
		# Bords entiers : l'ombre se dessine de la même façon à la fin du déplacement et après réouverture de la page.
		sol.size = (size / REPERE * Vector2(place.size.x * 0.76, 30)).round()
		sol.position = (size / REPERE * place.position - sol.size * 0.5).round()
		_places[i] = place.size * size / REPERE


func _placer() -> void:
	carnet.position = size / REPERE * CADRE_CARNET.position
	carnet.size = CADRE_CARNET.size
	carnet.scale = size / REPERE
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


func _animer() -> void:
	var a := partie.aventure
	var progression := (a.secondes + partie.fraction_seconde) / a.secondes_par_coup
	var recul := smoothstep(0, DUREE_IMPACT, _impact)
	var charge := 0.0 if a.repos > 0 else maxf(smoothstep(0.78, 1, progression), recul)
	for i: int in PLACES.size():
		var socle := _socles[i]
		if not socle.visible:
			continue
		var pied := socle.get_rect().get_center()
		var boite := _places[i]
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
				mon.modulate = Color.WHITE.lerp(Style.DANGER.lightened(0.4), recul * 0.65)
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


## Les textes et les jauges sont dessinés au-dessus des acteurs, dans le repère 1200 × 602 de la page.
func _dessiner() -> void:
	_indications.draw_set_transform(Vector2.ZERO, 0, size / REPERE)
	_niveau()
	if etat == Etat.VIDE:
		_cartouche(titre, 641, 270, 760, 19)
		return
	if etat != Etat.REVERS:
		var nom := _nom_equipe.rsplit(" ", true, 1) if _nom_equipe.ends_with("/%d" % equipe.size()) else PackedStringArray([_nom_equipe])
		_jauge(CADRE_EQUIPE, nom[0], Style.ENCRE, " " + nom[1] if nom.size() > 1 else "", Style.SECONDAIRE, vie,
			partie.aventure.vie_max, Style.VIE_EQUIPE)
	match etat:
		Etat.CAPTURE:
			_souvenir()
		Etat.VICTOIRE, Etat.REVERS:
			_resultat()
		Etat.GISEMENT:
			_jauge(CADRE_CIBLE, titre, Style.ENCRE, " · " + Langues.texte("EXP_FILON"), Style.SECONDAIRE, restant, total, Style.RECOLTE)
		Etat.COMBAT:
			var morceaux := titre.split(" · ", true, 1)
			_jauge(CADRE_CIBLE, morceaux[0] + " · ", Style.SECONDAIRE, morceaux[1], Style.ENCRE, restant, total, Style.VIE_ENNEMI)
	if _palier_ouvert > 0:
		_annoncer_palier()
	if etat != Etat.REVERS and not partie.aventure.dernier_gain.is_empty():
		_pastille(gain, CADRE_GAIN, 14, Style.ENCRE)
	if degats > 0:
		_eclat()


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
		var pos := Vector2(704, 350) + direction * (73 + 134 * t)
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
		"%d / %d" % [valeur, maximum])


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


## Le coup éclate entre l'équipe et sa cible.
func _eclat() -> void:
	_indications.draw_set_transform(Vector2(818, 268) * (size / REPERE), deg_to_rad(-9), size / REPERE)
	for couche: Array in [[1.0, Style.TRAIT], [0.88, Style.JAUNE], [0.62, Style.BLANC]]:
		var pointes := PackedVector2Array()
		for i: int in 22:
			pointes.append(Vector2.UP.rotated(i * PI / 11) * Vector2(80, 62) * float(couche[0]) * (1.0 if i % 2 == 0 else 0.7))
		Lisse.polygone(_indications, pointes, couche[1])
	var texte := str(degats)
	var taille := 54 if texte.length() <= 2 else 40
	var origine := Vector2(-60, taille * 0.36)
	_indications.draw_string_outline(_titres, origine, texte, HORIZONTAL_ALIGNMENT_CENTER, 120, taille, 12, Style.TRAIT)
	_indications.draw_string(_titres, origine, texte, HORIZONTAL_ALIGNMENT_CENTER, 120, taille, Style.BLANC)
