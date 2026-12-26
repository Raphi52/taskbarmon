## La mise en scène d'un coup d'aventure : flash, élan, impact, riposte. Le moteur donne le coup joué (Partie.coup_porte)
## et les tours à venir (Aventure.prochains_tours) ; ici, seulement du temps qui passe et des poses. Rien n'est compté,
## rien n'est rattrapé : page cachée, la scène oublie tout et reprend au coup suivant.
extends Control

const Partie := preload("res://scripts/jeu/partie.gd")
const CreatureJeu := preload("res://scripts/jeu/creature_jeu.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")
const Choregraphie := preload("res://scripts/interface/choregraphie.gd")
const Silhouette := preload("res://scripts/interface/silhouette.gd")
const Flash := preload("res://scripts/interface/flash_combat.gd")
const Effets := preload("res://scripts/interface/effets_attaque.gd")
const Ordre := preload("res://scripts/interface/ordre_des_tours.gd")
const REPERE := Vector2(1200, 602)
const NUIT := Color("1b1238")
## Ce que devient une couleur de la scène dans l'ombre d'un flash.
const OMBRE := Color(0.27, 0.23, 0.40)
const OMBRE_CARTES := Color(0.5, 0.47, 0.6)
const DUREE_CHIFFRE := 1.0
## Un boss se réserve un flash de temps en temps, jamais à chaque riposte.
const RIPOSTES_PAR_FLASH := 3
const ORDRE := Vector2(485, 14)


## Un acteur posé par la page, dans son repère 1200 × 602.
class Acteur:
	var mon: CreatureJeu
	var pied := Vector2.ZERO
	var cote := 0.0
	var contenu := Rect2(0, 0, 1, 1)
	var couleur := Color.WHITE

	func largeur() -> float:
		return contenu.size.x * cote

	func hauteur() -> float:
		return contenu.size.y * cote

	func centre() -> Vector2:
		return pied - Vector2(0, hauteur() * 0.5)

	func haut() -> Vector2:
		return pied - Vector2(0, hauteur())


## Réglage « Flashs et secousses » : sans lui, ni bande, ni éclair blanc, ni secousse, ni obscurité.
var flashs := true
var effets := Effets.new()
var flash := Flash.new()
var ordre := Ordre.new()
var suite: Array[Dictionary] = []
var forces := {}
var coup := {}
var apres := INF
var avant := INF
## Uid de chaque aventurier vers sa place, et la cible.
var equipe: Dictionary[int, Acteur] = {}
var cible := Acteur.new()
var _partie: Partie
var _chiffres := Node2D.new()
var _eclair := ColorRect.new()
var _titres := Style.fonte(900)
## Une pancarte occupe le haut de la page : ni barre d'ordre dessous, ni flash derrière elle.
var gene := false
var _flash_boss := false
var _neuf := false
## La bande a déjà nommé cette attaque.
var _nommee := false
var _ripostes := RIPOSTES_PAR_FLASH
var _prepare := ""
var _contexte := {}
var _contexte_riposte := {}
var _vaincu := CreatureJeu.new()
var _blancs: Dictionary[CreatureJeu, Silhouette] = {}
var _halos: Dictionary[CreatureJeu, Silhouette] = {}
var _echelle := Vector2.ONE


func _init(partie: Partie) -> void:
	_partie = partie
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_vaincu.process_mode = PROCESS_MODE_DISABLED
	_vaincu.avec_ombre = false
	_vaincu.visible = false
	_eclair.mouse_filter = MOUSE_FILTER_IGNORE
	_eclair.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_eclair.visible = false
	_chiffres.draw.connect(_dessiner_chiffres)
	for couche: Node in [_vaincu, effets, _eclair, _chiffres, ordre, flash]:
		add_child(couche)
	adopter(_vaincu)


## Chaque Mon de la page reçoit son halo et son éclair, muets tant qu'il ne joue pas.
func adopter(mon: CreatureJeu) -> void:
	_halos[mon] = Silhouette.new(mon, true)
	_blancs[mon] = Silhouette.new(mon, false)


func adapter(taille: Vector2) -> void:
	_echelle = taille / REPERE
	for couche: Node in [effets, _chiffres, ordre]:
		couche.scale = _echelle
	ordre.position = ORDRE * _echelle


func duree() -> float:
	return _partie.aventure.duree_du_coup()


func instant_riposte() -> float:
	return Choregraphie.RIPOSTE_BOSS if _flash_boss else minf(Choregraphie.RIPOSTE, duree() * 0.4)


func a_riposte() -> bool:
	return int(coup.get("riposte", 0)) > 0


## Les points que la riposte retirera seulement quand elle touchera.
func vie_en_attente() -> int:
	return int(coup.riposte) if a_riposte() and apres < instant_riposte() else 0


## Le dernier coup se joue encore : la page garde les poses du combat, même si la rencontre est finie.
func en_cours() -> bool:
	return not coup.is_empty() and apres < (instant_riposte() if a_riposte() else 0.0) + 0.7


func flash_permis() -> bool:
	return flashs and not gene


func degats_affiches() -> int:
	return int(coup.get("degats", 0)) if apres < DUREE_CHIFFRE else 0


func oublier() -> void:
	coup = {}
	apres = INF
	_flash_boss = false
	_ripostes = RIPOSTES_PAR_FLASH
	_vaincu.visible = false
	effets.effacer()
	flash.montrer(-1.0)
	_eclair.visible = false
	_chiffres.queue_redraw()


## Le moteur vient de jouer ce coup ; la page montre encore la rencontre qui l'a reçu.
func recevoir(joue: Dictionary) -> void:
	coup = joue
	apres = 0.0
	_neuf = true
	_nommee = flash_permis() and not _flash_boss and duree() >= Choregraphie.COUP_LENT
	_flash_boss = false
	_contexte = _decrire(coup.porteur, coup.speciale)
	_contexte_riposte = {}
	# L'ancienne cible encaisse le dernier coup pendant que la page passe à la suivante. Un boss, lui, reste en place.
	_vaincu.visible = coup.fatal and coup.type != "boss" and cible.mon != null
	if _vaincu.visible:
		_vaincu.texture = cible.mon.texture
		_vaincu.material = cible.mon.material
		_vaincu.set_meta("pied", cible.pied)
		_vaincu.set_meta("cote", cible.cote)
		_vaincu.set_meta("bas", 1.0 - cible.contenu.end.y)
		_vaincu._parures = cible.mon._parures
		_vaincu.queue_redraw()
	annoncer()
	if a_riposte() and cible.mon != null and equipe.has(coup.porteur):
		_preparer_riposte()


## Les prochains tours, relus après chaque coup et chaque changement d'équipe.
func annoncer() -> void:
	forces = _partie.forces_en_route()
	suite = _partie.aventure.prochains_tours(forces, 3)


func _preparer_riposte() -> void:
	if coup.type == "boss":
		_ripostes += 1
		if flash_permis() and _ripostes >= RIPOSTES_PAR_FLASH and duree() >= Choregraphie.COUP_LENT:
			_ripostes = 0
			_flash_boss = true
			_prepare = ""
	_contexte_riposte = _contexte_de(cible, equipe[coup.porteur], _attaque_du_boss() if _flash_boss else {})
	_contexte_riposte.boss = true


func _attaque_du_boss() -> Dictionary:
	var arbre := _partie.competences.arbre(cible.mon.espece_id)
	var rang := arbre.find_custom(func(f: Dictionary) -> bool: return f.id.ends_with("_a2"))
	return {"id": arbre[rang].id, "effet": arbre[rang].effet, "valeur": 0} if rang >= 0 else {"id": "", "effet": "", "valeur": 0}


func nom_attaque(espece: String, id: String) -> String:
	for fiche: Dictionary in _partie.competences.arbre(espece):
		if fiche.id == id:
			return str(fiche.noms[Langues.cle_des_noms()])
	return ""


func _decrire(uid: int, speciale: Dictionary) -> Dictionary:
	return _contexte_de(equipe[uid], cible, speciale) if equipe.has(uid) and cible.cote > 0.0 else {}


func _contexte_de(auteur: Acteur, touche: Acteur, speciale: Dictionary) -> Dictionary:
	var sens := signf(touche.pied.x - auteur.pied.x)
	var de := auteur.centre() + Vector2(sens * auteur.largeur() * 0.36, 0)
	if not speciale.is_empty():
		de += _trajet(auteur, touche, true)
	return {"id": speciale.get("id", ""), "espece": auteur.mon.espece_id, "metier": _partie.especes[auteur.mon.espece_id].metier,
		"effet": speciale.get("effet", ""), "valeur": speciale.get("valeur", 0), "speciale": not speciale.is_empty(), "boss": false,
		"variante": auteur.mon.variante, "couleur": auteur.couleur, "claire": auteur.couleur.lightened(0.78),
		"de": de, "vers": touche.centre(), "hauteur": touche.hauteur()}


func speciale_a_venir() -> bool:
	return not suite.is_empty() and not suite[0].speciale.is_empty() and duree() >= Choregraphie.COUP_LENT


## Celui que la lumière garde pendant l'ombre d'un flash. La cible, elle, reste toujours visible.
func _eclaire() -> int:
	if speciale_a_venir() and -avant >= (Choregraphie.FLASH_DEBUT if not _flash_boss else -0.62):
		return suite[0].porteur
	return coup.get("porteur", 0)


## 1 au plus fort de l'ombre d'un flash : la spéciale qui vient, celle qui vient de toucher, celle du boss.
func obscurite() -> float:
	if not flash_permis():
		return 0.0
	var ombre := 0.0
	if speciale_a_venir():
		ombre = Choregraphie.obscurite(-avant)
	if not coup.is_empty() and not coup.speciale.is_empty() and duree() >= Choregraphie.COUP_LENT:
		ombre = maxf(ombre, Choregraphie.obscurite(apres))
	if _flash_boss:
		ombre = maxf(ombre, Choregraphie.obscurite(apres - Choregraphie.RIPOSTE_BOSS))
	return ombre


func secousse() -> Vector2:
	if not flashs or coup.is_empty():
		return Vector2.ZERO
	var force := (15.0 if not coup.speciale.is_empty() else 3.5)
	var total := Choregraphie.secousse(apres, force)
	if a_riposte():
		total += Choregraphie.secousse(apres - instant_riposte(), 19.0 if _flash_boss else 3.0)
	return total * _echelle


## `reste` : secondes avant le prochain coup, INF s'il n'y en a pas (repos, équipe vide).
func suivre(delta: float, reste: float) -> void:
	# L'image qui reçoit le coup montre le contact.
	apres += 0.0 if _neuf else delta
	_neuf = false
	avant = reste
	effets.eclat = 1.0 if flash_permis() else 0.35
	_montrer_flash()
	_montrer_effets()
	_montrer_vaincu()
	var blanc := 0.0
	if flashs and not coup.is_empty():
		if not coup.speciale.is_empty():
			blanc = 1.0 - smoothstep(0.02, 0.16, apres)
		if _flash_boss and apres >= Choregraphie.RIPOSTE_BOSS:
			blanc = maxf(blanc, 1.0 - smoothstep(0.02, 0.16, apres - Choregraphie.RIPOSTE_BOSS))
	_eclair.visible = blanc > 0.01
	_eclair.color = Color(1, 1, 1, 0.55 * blanc)
	if apres < instant_riposte() + DUREE_CHIFFRE + 0.1:
		_chiffres.queue_redraw()
	ordre.modulate = Color.WHITE.lerp(OMBRE_CARTES, obscurite())
	ordre.visible = is_finite(avant) and not gene
	if ordre.visible:
		ordre.montrer(_ordre_du_moment())


func _montrer_flash() -> void:
	if not flash_permis():
		flash.montrer(-1.0)
		return
	if _flash_boss and apres < Choregraphie.FLASH_BOSS + Choregraphie.FLASH:
		if apres >= Choregraphie.FLASH_BOSS and _prepare != "boss" and cible.mon != null:
			_prepare = "boss"
			flash.preparer(cible.mon, cible.contenu, Langues.nom_espece(_partie.especes[cible.mon.espece_id]),
				nom_attaque(cible.mon.espece_id, _contexte_riposte.get("id", "")), cible.couleur, true)
		flash.montrer(apres - Choregraphie.FLASH_BOSS)
		return
	# Un seul flash par coup : quand le boss a eu le sien, la spéciale qui suit part sans bande.
	if _flash_boss or not speciale_a_venir() or not equipe.has(suite[0].porteur):
		flash.montrer(-1.0)
		return
	var t := -avant - Choregraphie.FLASH_DEBUT
	var cle := "%d:%s" % [suite[0].porteur, suite[0].speciale.id]
	if t <= 0.0:
		_prepare = ""
	elif _prepare != cle:
		_prepare = cle
		var auteur := equipe[suite[0].porteur]
		var c := _partie.trouver(suite[0].porteur)
		flash.preparer(auteur.mon, auteur.contenu, Langues.nom_mon(_partie.especes[c.espece], c),
			nom_attaque(c.espece, suite[0].speciale.id), auteur.couleur, false)
	flash.montrer(t)


func _montrer_effets() -> void:
	if a_riposte() and not _contexte_riposte.is_empty() and apres >= instant_riposte() + Choregraphie.DEPART \
			and apres < instant_riposte() + Effets.DUREE_CHOC:
		effets.montrer(_contexte_riposte, apres - instant_riposte())
	elif apres < Effets.DUREE_CHOC and not _contexte.is_empty():
		effets.montrer(_contexte, apres)
	elif speciale_a_venir() and -avant > Choregraphie.DEPART:
		effets.montrer(_decrire(suite[0].porteur, suite[0].speciale), -avant)
	else:
		effets.effacer()


## Projeté en arrière, il pâlit et s'en va : la cible suivante entre derrière lui.
func _montrer_vaincu() -> void:
	if not _vaincu.visible:
		return
	if apres > 0.62:
		_vaincu.visible = false
		return
	var u := Choregraphie.sortie(apres / 0.55)
	var cote: float = _vaincu.get_meta("cote") * (1.0 - 0.45 * smoothstep(0.2, 0.62, apres))
	var pied: Vector2 = _vaincu.get_meta("pied") + Vector2(150.0 * u, -90.0 * sin(PI * minf(1.0, apres / 0.55)))
	_vaincu.position = (pied + Vector2(0, _vaincu.get_meta("bas") * cote)) * _echelle + secousse()
	_vaincu.scale = Vector2(-1, 1) * cote / CreatureJeu.HAUTEUR_IMAGE * _echelle
	_vaincu.rotation = 0.5 * u
	_vaincu.modulate.a = 1.0 - smoothstep(0.32, 0.62, apres)
	_blancs[_vaincu].montrer(Color(1, 1, 1, _blancheur(apres)))


func _blancheur(t: float) -> float:
	return (1.0 - smoothstep(0.05, 0.2, t)) * (1.0 if flashs else 0.45) if t >= 0.0 else 0.0


## La nouvelle cible court prendre sa place : 0 hors champ, 1 arrivée.
func arrivee() -> float:
	if coup.is_empty() or not coup.fatal or coup.type == "boss":
		return 1.0
	return Choregraphie.sortie((apres - 0.36) / 0.5)


## Bouge un Mon autour de sa place. Rend le décalage de son ombre, qui reste au sol.
func poser(acteur: Acteur, temps: float, rang: int, attaquant: bool) -> Vector2:
	var mon := acteur.mon
	var p := Choregraphie.repos(temps, rang)
	var elan := Vector2.ZERO
	var actif := 0.0
	var touche := -1.0
	var riposte := apres - instant_riposte() if a_riposte() else -INF
	if attaquant:
		var speciale := speciale_a_venir()
		if not suite.is_empty() and suite[0].porteur == mon.uid and is_finite(avant):
			elan += _ajouter(p, Choregraphie.frappe(-avant, speciale), acteur, cible, speciale)
			actif = smoothstep(-0.75, -0.4, -avant) * (1.0 if speciale else 0.55)
		if coup.get("porteur", 0) == mon.uid:
			elan += _ajouter(p, Choregraphie.frappe(maxf(apres, 0.0), _contexte.get("speciale", false)), acteur, cible,
				_contexte.get("speciale", false))
			actif = maxf(actif, (1.0 - smoothstep(0.2, 0.7, apres)) * (1.0 if _contexte.get("speciale", false) else 0.55))
			if a_riposte():
				touche = riposte
				_ajouter(p, Choregraphie.encaisse(riposte, 1.5 if _flash_boss else 1.0), acteur, cible)
	else:
		if not coup.is_empty() and (not coup.fatal or coup.type == "boss"):
			touche = apres
			_ajouter(p, Choregraphie.encaisse(apres, 1.5 if not coup.speciale.is_empty() else 1.0), acteur, cible)
		if a_riposte() and equipe.has(coup.porteur):
			elan += _ajouter(p, Choregraphie.frappe(riposte, _flash_boss), acteur, equipe[coup.porteur], _flash_boss)
			actif = smoothstep(-0.7, -0.35, riposte) * (1.0 - smoothstep(0.2, 0.7, riposte)) * (1.0 if _flash_boss else 0.55)
		if etourdi():
			p.penche += 0.09 * sin(apres * 9.0)
		elan.x += 330.0 * (1.0 - arrivee())
	var sens := 1.0 if attaquant else -1.0
	var au_sol := elan + Vector2(-sens * p.recul * acteur.cote, 0)
	# Les pieds du dessin sur le sol, quelle que soit la marge vide sous lui.
	var bas := (1.0 - acteur.contenu.end.y) * acteur.cote * p.etire.y
	mon.position = (acteur.pied + au_sol + Vector2(0, bas - p.saut * acteur.cote)) * _echelle + secousse()
	mon.scale = Vector2(sens * p.etire.x, p.etire.y) * acteur.cote / CreatureJeu.HAUTEUR_IMAGE * _echelle
	mon.rotation = sens * p.penche
	mon.skew = sens * p.biais
	var ombre := obscurite() if attaquant and mon.uid != _eclaire() else 0.0
	mon.modulate = Color.WHITE.lerp(OMBRE, ombre)
	_halos[mon].montrer(Color(acteur.couleur.lightened(0.25), 0.85 * actif))
	_blancs[mon].montrer(Color(1, 1, 1, _blancheur(touche)))
	return au_sol * _echelle + secousse()


## Ajoute une pose à une autre et rend le trajet au sol qu'elle demande vers `vers`.
func _ajouter(p: Choregraphie.Pose, geste: Choregraphie.Pose, de: Acteur, vers: Acteur, speciale := false) -> Vector2:
	p.saut += geste.saut
	p.etire *= geste.etire
	p.penche += geste.penche
	p.biais += geste.biais
	p.recul += geste.recul
	return _trajet(de, vers, speciale) * geste.avance if geste.avance != 0.0 else Vector2.ZERO


## Jusqu'au bord de la cible, pas dedans. Une spéciale garde du champ pour qu'on la voie partir.
static func _trajet(de: Acteur, vers: Acteur, speciale: bool) -> Vector2:
	var trajet := vers.pied - de.pied
	var ecart := (de.largeur() + vers.largeur()) * 0.42
	if speciale:
		ecart = minf((de.largeur() + vers.largeur()) * 0.5 + 110.0, absf(trajet.x))
	return trajet - Vector2(signf(trajet.x) * ecart, 0)


func etourdi() -> bool:
	return not coup.is_empty() and not coup.fatal and apres > 0.4 and apres < 1.9 \
		and coup.speciales.any(func(a: Dictionary) -> bool: return a.effet == "etourdissement")


## Tout Mon retrouve une allure neutre quand la page reprend la main (accueil d'un compagnon, équipe vide).
func relacher(mon: CreatureJeu, touche := false) -> void:
	mon.skew = 0.0
	mon.modulate = Color.WHITE
	_halos[mon].montrer(Color.TRANSPARENT)
	_blancs[mon].montrer(Color(1, 1, 1, _blancheur(apres) if touche and not coup.is_empty() else 0.0))


## L'ordre réel : celui qui joue, l'adversaire qui riposte, le suivant… Un gisement ne riposte pas.
func _ordre_du_moment() -> Array[Dictionary]:
	var places: Array[Dictionary] = []
	var seul := cible.mon == null
	var ennemi := {} if seul else {"texture": cible.mon.texture, "contenu": cible.contenu, "ennemi": true, "speciale": false}
	if not seul and a_riposte() and apres > 0.42 and apres < instant_riposte() + 0.6:
		places.append(ennemi)
	for tour: Dictionary in suite:
		if equipe.has(tour.porteur):
			var acteur := equipe[tour.porteur]
			places.append({"texture": acteur.mon.texture, "contenu": acteur.contenu, "ennemi": false, "speciale": not tour.speciale.is_empty()})
			if not seul:
				places.append(ennemi)
	return places.slice(0, Ordre.PLACES if equipe.size() > 1 else 2)


func _dessiner_chiffres() -> void:
	if coup.is_empty() or _contexte.is_empty():
		return
	var speciale: bool = _contexte.speciale
	var haut: Vector2 = _contexte.vers - Vector2(0, _contexte.hauteur * 0.2)
	_chiffre("-%d" % coup.degats, haut, apres, 104 if speciale else 66, Color.WHITE, (_contexte.couleur as Color).darkened(0.62))
	if etourdi():
		var tete: Vector2 = _contexte.vers - Vector2(0, _contexte.hauteur * 0.56)
		for i: int in 4:
			var angle := apres * 5.0 + i * TAU / 4
			var cote := 26.0 + 8.0 * sin(angle)
			_chiffres.draw_texture_rect(Flash.Apparition.ETOILE, Rect2(tete + Vector2(cos(angle) * 78, sin(angle) * 18) - Vector2.ONE * cote * 0.5,
				Vector2.ONE * cote), false, Style.JAUNE)
	# Soins et rab de gisement : tous comptent, quel que soit celui qui portait le coup.
	for attaque: Dictionary in coup.speciales:
		if attaque.effet in ["soin", "gisement"] and attaque.valeur > 0 and equipe.has(attaque.uid):
			_chiffre("+%d" % attaque.valeur, equipe[attaque.uid].centre(), apres - 0.25, 54,
				Color("8dffb8") if attaque.effet == "soin" else Color("ffe14d"), Color("0f4a33") if attaque.effet == "soin" else Color("5a2f00"))
	if a_riposte() and equipe.has(coup.porteur):
		_chiffre("-%d" % coup.riposte, equipe[coup.porteur].centre() - Vector2(0, 30), apres - instant_riposte(),
			88 if _flash_boss else 58, Color("ffd7dc"), Color("8a1030"))
	if speciale and not _nommee and equipe.has(coup.porteur):
		# Sans flash, l'attaque se nomme sous les pieds de son auteur, là où rien d'autre n'est écrit.
		var auteur := equipe[coup.porteur]
		_chiffre(nom_attaque(auteur.mon.espece_id, _contexte.id), Vector2(_contexte.de.x - auteur.largeur() * 0.36, 528), apres, 30,
			_contexte.claire, NUIT)


## Il claque trop grand, se pose, monte un peu et s'efface.
func _chiffre(texte: String, ou: Vector2, t: float, corps: int, plein: Color, bord: Color) -> void:
	if t < 0.0 or t > DUREE_CHIFFRE:
		return
	var large := _titres.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x
	var x := clampf(ou.x, 116.0 + large * 0.5, 1186.0 - large * 0.5)
	var grossi := 1.0 + 0.85 * pow(1.0 - clampf(t / 0.15, 0.0, 1.0), 2.0)
	var alpha := 1.0 - smoothstep(DUREE_CHIFFRE - 0.32, DUREE_CHIFFRE, t)
	_chiffres.draw_set_transform(Vector2(x, ou.y - 34.0 * t), -0.05, Vector2.ONE * grossi)
	var origine := Vector2(-large * 0.5, corps * 0.35)
	_chiffres.draw_string_outline(_titres, origine + Vector2(0, corps * 0.05), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps, corps / 4, Color(NUIT, alpha))
	_chiffres.draw_string_outline(_titres, origine, texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps, corps / 5, Color(bord, alpha))
	_chiffres.draw_string(_titres, origine, texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps, Color(plein, alpha))
	_chiffres.draw_set_transform(Vector2.ZERO)


## La couleur la plus vive du dessin, ravivée : celle de la bande, du halo et des éclats. Gris ou blanc : `defaut`.
static func couleur_du_dessin(dessin: Image, defaut: Color) -> Color:
	var petit := dessin.duplicate() as Image
	if petit.is_compressed() and petit.decompress() != OK:
		return defaut
	petit.clear_mipmaps()
	petit.resize(40, 40, Image.INTERPOLATE_BILINEAR)
	var poids := PackedFloat32Array()
	var sommes: Array[Color] = []
	poids.resize(12)
	sommes.resize(12)
	for y: int in 40:
		for x: int in 40:
			var c := petit.get_pixel(x, y)
			var force := c.a * c.s * c.s * c.v
			if c.a < 0.6 or c.s < 0.35 or c.v < 0.25:
				continue
			var bac := floori(c.h * 12.0 + 0.5) % 12
			poids[bac] += force
			sommes[bac] += Color(c.r, c.g, c.b) * force
	var meilleur := 0
	for i: int in 12:
		if poids[i] > poids[meilleur]:
			meilleur = i
	if poids[meilleur] < 6.0:
		return defaut
	var teinte := sommes[meilleur] / poids[meilleur]
	return Color.from_hsv(teinte.h, clampf(teinte.s, 0.55, 0.74), clampf(teinte.v * 1.5, 0.86, 1.0))
