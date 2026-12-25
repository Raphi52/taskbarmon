## À droite du village, entre la couveuse et la patte. La simulation reste dans Partie.
extends Node2D

## L'alerte sur la patte survit à l'aperçu de cinq secondes, même dans la vue village.
signal rare_revelee(espece: String, variante: int, demo: bool, uid: int, objet: String)
## Clic sur le titre qui annonce un bâtiment prêt : l'interface paie l'amélioration du bâtiment suivi.
signal amelioration_demandee

const Style := preload("res://scripts/interface/style.gd")
const Bande := preload("res://scripts/bande.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const CreatureJeu := preload("res://scripts/jeu/creature_jeu.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")
const PageSucces := preload("res://scripts/interface/succes.gd")
const ENCRE := Style.ENCRE
const BLANC := Style.BLANC
const JAUNE := Style.JAUNE
const VERT := Style.REUSSITE
const CORAIL := Style.COMBAT
## Texte secondaire et gain, lisibles sur une carte blanche.
const DISCRET := Style.SECONDAIRE
const GAIN := Style.REUSSITE_TEXTE
const OMBRE := Color(Style.ENCRE, 0.24)
## La patte occupe les 55 derniers pixels. Garder un intervalle libre même après arrondi à la grille de clic.
const MARGE_DROITE := 64.0
const TAILLE_MIN := 9
## À 10 px, « 第7关 » occupe 13 lignes entre le haut de 第 et la pointe du 7.
## Garder une ligne libre de chaque côté de l'encre, en plus des deux bords de 2 px.
const HAUTEUR_TITRE_COMPACT := 19.0
const TAILLE_TITRE_COMPACT := 10
## Sur la bande de 48 px, le titre ne descend que sur un événement (carte ou palier changé, bâtiment
## suivi qui change ou devient prêt, sauvage au village) ou sous le pointeur. Le reste du temps, les
## Mons montent jusqu'à PLAFOND_LIBRE au lieu de rester sous la rangée du titre (21 px au plus).
const DUREE_TITRE := 5.0
const ENTREE_TITRE := 0.25
const PLAFOND_LIBRE := 2.0
## Marge gauche du trio, recul à l'élan (récolte, combat) et inclinaison la plus forte à l'élan.
const MARGE_TRIO := 3.0
const RECUL_RECOLTE := 1.0
const RECUL_COMBAT := 2.4
const PENTE_ELAN := 0.17
## Deux pixels à gauche, deux bords de deux et un pixel entre les cartels.
const MARGE_OBJECTIF := 7
const DUREE_ACCUEIL := 2.4
const DUREE_TAMPON := 2.15
const DUREE_SUCCES := 3.6
## À mi-impact, le chiffre et la cible sortante ont libéré la place.
const FIN_SORTIE := 0.56
const TETE_MAILLET := Rect2(-4, -8.5, 8, 5)
## Marche vers la cible suivante, en part du premier coup de la rencontre :
## l'ancienne cible a fini de sortir, la nouvelle est en place avant l'élan (0,73).
const DEBUT_MARCHE := 0.15
const FIN_MARCHE := 0.62

var partie: Partie
var heros: Dictionary = {}
var adversaire := CreatureJeu.new()
var revelation := CreatureJeu.new()
var _duree_revelation := 0.0
var _origine_revelation := ""
var largeur := 0.0
var compacte := false
var bandeau := false
var alerte := false
## La sauvage qui passe au village a le trait « vigoureuse » : pastille jaune, puis son annonce à la place du titre.
var alerte_vigoureuse := false
var annonce_vigueur := false
## Pointeur au-dessus de la vue : le titre et le rejeu restent posés.
var survol := false
## Le bâtiment suivi peut être payé : un clic sur le titre l'améliore.
var objectif_pret := false
var _titre := 0.0
## 0 : titre rangé au-dessus de la bande. 1 : titre posé, Mons sous sa rangée.
var _part_titre := 1.0
var _signature_titre := []
## Libellé court fourni par le choix de destination (sans effet sur la simulation).
var objectif := "":
	set(valeur):
		objectif = valeur
		_objectif_court = valeur.replace(" → ", "→").replace(" · ", " ")
		_largeur_courte = _police.get_string_size(_objectif_court, HORIZONTAL_ALIGNMENT_LEFT, -1, TAILLE_MIN).x
		_largeur_etroite = _police_etroite.get_string_size(_objectif_court, HORIZONTAL_ALIGNMENT_LEFT, -1, TAILLE_MIN).x
var _objectif_court := ""
var _largeur_courte := 0.0
var _largeur_etroite := 0.0
var _titre_etroit := ""
var unite_objectif := ""
## Avec deux ingrédients, l'unité reste indispensable même à côté de Rejouer.
var besoin_objectif := PackedStringArray()
var _terrain := 0.0
var _separe := false
var _hauteur := 0.0
var _verger := Polygon2D.new()
## Une ombre ronde sous chaque Mon, entre le pré et leurs pieds.
var _ombres := Node2D.new()
var _temps := 0.0
var _impact := 0.0
var _annonces: Array[Dictionary] = []
var _speciales: Dictionary[int, Array] = {}
var _etourdi := false
var _decalage_outil := 0.0
var _etoile := PackedVector2Array([Vector2(0, -3), Vector2(0.9, -0.9), Vector2(3, 0), Vector2(0.9, 0.9),
	Vector2(0, 3), Vector2(-0.9, 0.9), Vector2(-3, 0), Vector2(-0.9, -0.9)])
var _sortant: Texture2D
var _gisement: Texture2D
var _poste_gisement := ""
var _accueil := 0.0
var _age_tampons := -1.0
var _rang_tampon := 0
var _total_tampons := 0
## Les succès de l'annonce en cours. Plusieurs d'un coup n'en font qu'une.
var _succes_annonces: Array[String] = []
var _elan := 0.0
var _frappe := 0.0
var _recolte := false
var _cadre_coup := Rect2()
var _cadre_objet := Rect2()
## Part du gisement déjà sortie de derrière les cartels, depuis sa gauche.
var _part_objet := 1.0
## 0 : la cible attend hors champ à droite. 1 : l'équipe est face à elle.
var _arrivee := 1.0
## Allure du trio, nulle à l'arrêt.
var _marche := 0.0
## Chemin parcouru d'une cible à la suivante, en pixels de bande.
var _trajet := 0.0
var _parcours := NAN
var _degats := 0
var _rencontre := -1
var _precedent := 0
var _point := Vector2.ZERO
var _centre_coup := Vector2.ZERO
var _police := Bande.police()
var _police_etroite := Style.police("Calibri")


func _ready() -> void:
	add_to_group(Bande.GROUPE_ZONES)
	partie.speciale_declenchee.connect(_annoncer_speciale)
	visibility_changed.connect(_visibilite_changee)
	add_child(_verger)
	_ombres.z_index = -1
	_ombres.z_as_relative = false
	_ombres.draw.connect(_dessiner_ombres)
	add_child(_ombres)
	adversaire.material = Bande.encrage()
	revelation.material = Bande.encrage()
	adversaire.sauvage = true
	adversaire.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(adversaire)
	revelation.sauvage = true
	revelation.process_mode = Node.PROCESS_MODE_DISABLED
	revelation.hide()
	add_child(revelation)


func reveler(espece: String, variante: int, demo: bool, uid: int = 0, objet: String = "") -> void:
	_effacer_coup()
	var fiche: Dictionary = partie.especes[espece]
	revelation.configurer(fiche, {"uid": 0, "stade": 1, "variante": variante}, partie.decalage_teinte(fiche, variante))
	_origine_revelation = "SHINY_DEMO" if demo else ("SHINY_ECLOSION" if uid > 0 else "SHINY_GAIN")
	_duree_revelation = 5.0
	revelation.show()
	animer(0.0)
	rare_revelee.emit(espece, variante, demo, uid, objet)


func effacer_revelation() -> void:
	_duree_revelation = 0.0
	revelation.hide()
	queue_redraw()


func placer(ecran: float, reduite := false, y := 0.0) -> void:
	compacte = reduite
	_hauteur = Bande.LIGNE if compacte else Bande.HAUTEUR
	if compacte:
		var cadre := Bande.cadre_jeu(ecran, y)
		position = cadre.position
		largeur = cadre.size.x
	else:
		largeur = clampf(roundf(ecran * 0.39), 240.0, 720.0)
		position = Vector2(maxf(0.0, ecran - MARGE_DROITE - largeur), y)
	Bande.placer_verger(_verger, Rect2(0, 0, largeur, _hauteur))
	_parcours = NAN
	# Deux cartels dès que la place suffit. Sinon, le reçu rejoint la troisième
	# ligne sous les PV, avec sa propre colonne d'XP pour les langues longues.
	_separe = largeur >= 408
	var texte := clampf(roundf(largeur * 0.41), 112, 160)
	if _separe:
		texte = clampf(roundf(largeur * 0.45), 230, 318)
	_terrain = largeur - texte
	animer(0.0)


func intervalles_clic() -> Array[Vector2]:
	var zones: Array[Vector2] = []
	if not heros.is_empty():
		zones.append(Vector2(position.x, position.x + largeur))
	return zones


## Sur la bande basse, l'insigne du palier prend la place du rejeu, toujours possible dans Expédition.
func _rejeu_visible() -> bool:
	return partie.aventure.niveau > 1 and not (compacte and partie.aventure.ascension > 1)


func _bouton() -> Rect2:
	var w := 51.0 if compacte else 62.0
	var fin := _terrain - (16 if alerte else 2)
	var gain := partie.aventure.dernier_gain
	var x := fin - w
	if not objectif.is_empty() and besoin_objectif.is_empty() and not gain.is_empty() and not gain.defaite:
		x = maxf(x, _largeur_courte + MARGE_OBJECTIF)
		if x + w > fin:
			var texte := Langues.texte("AVENTURE_REJOUER", [partie.aventure.niveau - 1])
			w = maxf(fin - x, _mesure(texte, TAILLE_MIN) + 4)
			if compacte and x + w > fin:
				# Laisser l'alerte devant le butin sans comprimer le titre, même pour Workshop.
				x = maxf(fin - w, _largeur_etroite + MARGE_OBJECTIF)
	return Rect2(x, 2, w, 13 if compacte else 16)


## Rien ne se clique sous un titre rangé : ni le rejeu, ni le paiement.
func clic(point: Vector2) -> bool:
	if not is_visible_in_tree() or bandeau or heros.is_empty() or not titre_affiche():
		return false
	var local := point - position
	if _rejeu_visible() and _bouton().has_point(local):
		var ok := partie.aventure.rejouer(partie.aventure.niveau - 1)
		if ok:
			suivre_coup(0.0)
			animer(0.0)
		return ok
	if objectif_pret and _titre_montre_objectif() and _zone_titre_cliquable().has_point(local):
		amelioration_demandee.emit()
		return true
	return false


## Après un butin, le titre suit le bâtiment choisi ; sinon il donne la carte et l'étape.
func _titre_montre_objectif() -> bool:
	var gain := partie.aventure.dernier_gain
	return not objectif.is_empty() and not gain.is_empty() and not gain.defaite and not annonce_vigueur


## Toute la rangée du titre, insigne du palier compris, jusqu'au rejeu ou à l'alerte.
func _zone_titre_cliquable() -> Rect2:
	var fin := _bouton().position.x - 1 if _rejeu_visible() else _terrain - (16 if alerte else 3)
	return Rect2(2, 0, maxf(0, fin - 2), HAUTEUR_TITRE_COMPACT if compacte else 18.0)


func _effacer_coup() -> void:
	_impact = 0.0
	_speciales.clear()
	_etourdi = false
	_accueil = 0.0
	_degats = 0
	_sortant = null
	_cadre_coup = Rect2()


func _visibilite_changee() -> void:
	_annonces.clear()
	_effacer_coup()
	_oublier_gisement()
	_age_tampons = -1.0
	if is_visible_in_tree() and partie != null:
		suivre_coup(0.0)
		animer(0.0)


func _a_l_ecran() -> bool:
	return is_visible_in_tree() and get_window().position != Bande.POSITION_MASQUEE


## Le titre de la bande compacte : posé sur un événement récent, une alerte ou sous le pointeur.
## Le grand format et la ligne d'un ami qui passe le gardent toujours.
func titre_affiche() -> bool:
	return not compacte or bandeau or survol or alerte or _titre > 0.0


func survoler(point: Vector2) -> void:
	survol = point.x >= 0.0 and largeur > 0.0 and Rect2(position, Vector2(largeur, _hauteur)).has_point(point)


## Carte, palier ou bâtiment suivi changés, ou bâtiment devenu prêt : le titre redescend DUREE_TITRE secondes.
## Les étapes d'une carte, elles, se suivent sans le rappeler.
func _suivre_titre(delta: float) -> void:
	var a := partie.aventure
	var signature := [a.niveau, a.ascension, objectif.get_slice(" → ", 0).get_slice(" · ", 0), objectif_pret]
	var pret_avant: bool = _signature_titre.size() == signature.size() and _signature_titre[-1]
	if signature.slice(0, -1) != _signature_titre.slice(0, -1) or (objectif_pret and not pret_avant):
		_titre = DUREE_TITRE
	_signature_titre = signature
	_titre = maxf(0.0, _titre - delta)
	var cible := 1.0 if titre_affiche() else 0.0
	_part_titre = move_toward(_part_titre, cible, delta / ENTREE_TITRE) if delta > 0.0 else cible


## Le signal précède la mesure du coup, parfois même le remplacement de la cible.
func _annoncer_speciale(attaque: Dictionary) -> void:
	if heros.has(attaque.uid) and _a_l_ecran() and not revelation.visible:
		_annonces.append(attaque)


## Un soin arrive déjà plafonné aux PV rendus (Aventure.avancer).
func _lancer_speciales() -> void:
	_speciales.clear()
	for attaque: Dictionary in _annonces:
		_speciales.get_or_add(attaque.uid, []).append(attaque)


## Les membres frappent ensemble. Deux gestes du même Mon se partagent
## l'impact (0,85 s), ou seulement la sortie de l'ancienne cible avant la marche.
func _instant_special(uid: int) -> float:
	var duree := 1.0 if _sortant == null else 1.0 - FIN_SORTIE
	return (1.0 - _impact) / duree * _speciales[uid].size()


## Mesurer le coup dans la rencontre qui l'a reçu, y compris les derniers PV
## d'un boss. Une partie chargée, un changement de carte ou un rejeu ne frappe pas.
func suivre_coup(delta: float) -> void:
	var a := partie.aventure
	var fin := a.dernier_gain
	_suivre_tampons(delta, fin)
	_impact = maxf(0, _impact - delta / 0.85)
	_accueil = maxf(0, _accueil - delta)
	var perte := 0
	var changement := _rencontre != a.id_rencontre
	var montre := _a_l_ecran() and not revelation.visible
	if changement or not montre:
		_effacer_coup()
	if delta > 0 and montre:
		if not changement:
			perte = _precedent - a.restant
		elif _rencontre > 0 and fin.get("id_rencontre") == _rencontre:
			perte = _precedent - int(fin.restant)
	if perte > 0:
		_degats = perte
		_impact = 1.0
		_sortant = null
		_lancer_speciales()
		if changement and fin.type != "boss" and not fin.defaite:
			# Le reçu et les PV sont déjà ceux du nouvel écran. Seul l'ancien
			# dessin encaisse le dernier coup, puis laisse entrer le suivant.
			_sortant = _image_poste(fin.poste) if fin.type == "ressource" else adversaire.texture
		elif changement and fin.capture and a.repos > 0:
			_accueil = DUREE_ACCUEIL
	elif _impact == 0:
		_degats = 0
		_sortant = null
	if not _speciales.is_empty() and _impact <= (FIN_SORTIE if _sortant != null else 0.0):
		_speciales.clear()
	_annonces.clear()
	_rencontre = a.id_rencontre
	_precedent = a.restant


## Les deux vues relisent le reçu du tour gagné, jamais les records cumulés.
## En particulier, une meilleure marque sans nouveau tampon ne fait rien.
static func _tampons_du_repos(a: Partie.Aventure) -> Array:
	var g := a.dernier_gain
	if a.repos <= 0 or g.get("type") != "boss" or g.get("defaite", false):
		return []
	return g.get("nouveaux_tampons", [])


static func sigle(palier: int) -> String:
	return Langues.texte("ASCENSION_SIGLE", [palier])


## Le palier ouvert par la victoire dont on lit le bilan, 0 le reste du temps.
static func palier_du_repos(a: Partie.Aventure) -> int:
	return int(a.dernier_gain.get("palier_debloque", 0)) if a.repos > 0 else 0


## Les tampons d'abord, puis le palier : la bande n'a la place que d'une annonce à la fois.
static func _annonces_du_repos(a: Partie.Aventure) -> Array:
	var liste := _tampons_du_repos(a).duplicate()
	if palier_du_repos(a) > 0:
		liste.append("palier")
	return liste


## Un succès attend lui aussi le repos : il n'y prend que la place du compte à rebours, jamais celle du combat,
## du butin ou de l'objectif. Interrompu, il revient au repos suivant.
func _annonces_a_montrer() -> Array:
	var liste := _annonces_du_repos(partie.aventure)
	if not _succes_annonces.is_empty():
		liste.append("succes")
	return liste


static func details_tampons(a: Partie.Aventure) -> PackedStringArray:
	var lignes := PackedStringArray()
	for id: String in _tampons_du_repos(a):
		lignes.append(_detail_tampon(id, a.dernier_gain))
	return lignes


static func _detail_tampon(id: String, gain: Dictionary) -> String:
	match id:
		"boss":
			return Langues.texte("CARNET_BOSS")
		"vitesse":
			return Langues.texte("CARNET_CHRONO") + " " + Langues.texte("VILLAGE_TEMPS", [gain.temps_parcours])
		"recolte":
			return Langues.texte("CARNET_BUTIN") + " " + str(gain.recolte_parcours)
	return ""


static func gain_tampons(nombre: int) -> String:
	return Langues.texte("CARNET_GAIN") if nombre == 1 else Langues.texte("CARNET_GAINS", [nombre])


## Seul le passage du dernier coup au repos lance l'animation. Charger une
## partie, redimensionner ou changer de destination relit un reçu déjà passé.
func _suivre_tampons(delta: float, gain: Dictionary) -> void:
	var a := partie.aventure
	if a.repos <= 0 or not _a_l_ecran():
		_age_tampons = -1.0
		return
	if delta <= 0:
		return
	if _rencontre > 0 and gain.get("id_rencontre", -1) >= _rencontre:
		_succes_annonces = partie.succes.a_annoncer.duplicate()
	var nouveaux := _annonces_a_montrer()
	if _rencontre > 0 and gain.get("id_rencontre", -1) >= _rencontre and not nouveaux.is_empty():
		_total_tampons = a.carnet.total() - _tampons_du_repos(a).size()
		_rang_tampon = 0
		_age_tampons = 0.0
		return
	if _age_tampons < 0 or _rang_tampon >= nouveaux.size():
		_age_tampons = -1.0
		return
	# La prise, une révélation ou le passage d'un ami ont leur propre temps.
	# Répartir le repos disponible entre les empreintes restant à montrer.
	var occupe := revelation.visible or bandeau
	if not occupe:
		_age_tampons += maxf(0, delta - _accueil)
	if _age_tampons == 0:
		return
	var restants := nouveaux.size() - _rang_tampon
	var disponible := a.repos - partie.fraction_seconde + _age_tampons
	var succes: bool = nouveaux[_rang_tampon] == "succes"
	var duree := minf(DUREE_SUCCES if succes else DUREE_TAMPON, disponible / restants)
	if occupe or _age_tampons >= duree:
		if succes and not occupe:
			for id: String in _succes_annonces:
				partie.succes.a_annoncer.erase(id)
		# Une empreinte déjà montrée ne revient pas après une interruption.
		_rang_tampon += 1
		_age_tampons = 0.0 if occupe else _age_tampons - duree
		if restants == 1:
			_age_tampons = -1.0


func _tampon_visible() -> String:
	var annonce := _annonce_visible()
	return "" if annonce == "succes" else annonce


## Tampon, palier ou succès : ce que le cartel du repos montre en ce moment.
func _annonce_visible() -> String:
	if _age_tampons < 0 or _accueil > 0 or revelation.visible or bandeau:
		return ""
	var nouveaux := _annonces_a_montrer()
	return nouveaux[_rang_tampon] if _rang_tampon < nouveaux.size() else ""


## Avancée de l'équipe vers la cible du moment, de 0 (cible hors champ, à droite)
## à 1 (face à face). Seul le premier coup d'une rencontre la porte. L'horloge de
## la partie décide : une réouverture retrouve le même instant, rien n'est simulé ici.
func _progres_marche() -> float:
	var a := partie.aventure
	if a.repos > 0 or revelation.visible or a.restant < int(a.cible.total):
		return 1.0
	var phase := (a.secondes + partie.fraction_seconde) / a.secondes_par_coup
	return clampf((phase - DEBUT_MARCHE) / (FIN_MARCHE - DEBUT_MARCHE), 0.0, 1.0)


## Rotation autour du centre du dessin. Même à l'oblique le carré entier
## tient dans sa place et conserve ses proportions.
static func _poser(v: CreatureJeu, pied: Vector2, place: float, angle: float, miroir := false) -> void:
	var cote := place / (cos(angle) + absf(sin(angle)))
	v.position = pied + Vector2.UP * place * 0.5 + Vector2.DOWN.rotated(angle) * cote * 0.5
	v.rotation = angle
	v.scale = Vector2(-1 if miroir else 1, 1) * (cote / CreatureJeu.HAUTEUR_IMAGE)


## Les héros restent dans Creatures pour les caresses et infobulles.
func animer(delta: float) -> void:
	if _duree_revelation > 0.0:
		_duree_revelation -= delta
		if _duree_revelation <= 0.0:
			effacer_revelation()
	if not _a_l_ecran():
		return
	_verger.visible = not heros.is_empty()
	_ombres.visible = _verger.visible
	if heros.is_empty() or largeur <= 0.0:
		adversaire.hide()
		queue_redraw()
		return
	_temps += delta
	var a := partie.aventure
	var bilan := a.repos > 0
	var phase := 0.0 if bilan or revelation.visible else (a.secondes + partie.fraction_seconde) / a.secondes_par_coup
	var recul := smoothstep(0.42, 0.95, _impact)
	_elan = smoothstep(0.73, 0.91, phase) * (1.0 - smoothstep(0.91, 1.0, phase))
	_frappe = maxf(recul, smoothstep(0.91, 1.0, phase))
	_recolte = (a.dernier_gain if _sortant != null else a.cible).type == "ressource"
	var espace := clampf((_terrain - 100) * 0.45, 10, 52)
	var pas := (_terrain - espace - 4.0) / (heros.size() + 1)
	_decalage_outil = clampf(pas * 0.5 - (10 if compacte else 18), 0, 27)
	var sol := _hauteur - 5.5
	_suivre_titre(delta)
	var plafond := 18.5
	if compacte and not bandeau:
		plafond = lerpf(PLAFOND_LIBRE, HAUTEUR_TITRE_COMPACT + 0.5, _part_titre)
	# Réserver le rebond pour que la cible garde sa taille pendant son entrée.
	var hauteur := minf(sol - plafond - 1.6, pas - 1.0)
	if compacte:
		hauteur = minf(hauteur, _hauteur_au_bord(pas))
	_centre_coup = Vector2(_terrain - pas - 2 - espace * 0.5, (sol + plafond) * 0.5)
	_point = Vector2(_terrain - 2 - pas * 0.5, sol)
	# Le chemin défile sous le trio : la cible suivante attend plus loin, cachée
	# par les cartels, et entre au rythme du paysage.
	var progres := _progres_marche()
	_arrivee = smoothstep(0.0, 1.0, progres)
	_marche = clampf(7.2 * progres * (1.0 - progres), 0.0, 1.0)
	_trajet = maxf(_terrain * 0.5, _terrain - _point.x + pas)
	var parcours := (a.id_rencontre + _arrivee) * _trajet
	if parcours != _parcours:
		_parcours = parcours
		Bande.defiler_verger(_verger, Rect2(0, 0, largeur, _hauteur), parcours)
	var etroit := 1.0 - smoothstep(10, 25, espace)
	var appui := maxf(smoothstep(0, 0.25, _impact), smoothstep(0.78, 0.98, phase))
	var accueil := DUREE_ACCUEIL - _accueil
	var approche := smoothstep(0.50, 1.02, accueil) * smoothstep(0, 0.45, _accueil)
	var membres := heros.values()
	_etourdi = false
	for i: int in membres.size():
		var v: CreatureJeu = membres[i]
		var x := MARGE_TRIO + pas * (membres.size() - i - 0.5)
		# Combat en avant, récolte à la verticale. Le chef mène, le
		# deuxième bondit et le dernier prend appui au ras du sol.
		# En marche, chacun trottine à son pas, sans pencher : une rotation
		# déplacerait les pieds et rapprocherait les silhouettes à 320 px.
		var foulee := sin(_temps * 7.0 + i * 2.1)
		var angle := (_frappe * (0.20 - 0.06 * i) - _elan * PENTE_ELAN) * (-1 if _recolte else 1)
		x -= _elan * (RECUL_RECOLTE if _recolte else RECUL_COMBAT)
		if not _recolte:
			x += _frappe * (1.0 - etroit) * minf(espace * 0.16, 5)
		var taille := hauteur if v.stade == 2 else hauteur * 0.96
		v._joie = maxf(0, v._joie - delta)
		var bond := 4.8 if i == 1 else 2.8 - i
		var saut := bond * (_elan if _recolte else _frappe)
		if _speciales.has(v.uid):
			var instant := _instant_special(v.uid)
			var attaque: Dictionary = _speciales[v.uid][floori(instant)]
			_etourdi = _etourdi or attaque.effet == "etourdissement"
			var envol := sin(PI * sqrt(fmod(instant, 1.0)))
			saut = maxf(saut, envol * (10.5 if attaque.id.ends_with("_a2") else 8.5))
		saut += 4.5 * sin(PI * clampf((accueil - 0.8 - i * 0.14) / 0.5, 0, 1))
		saut += _marche * 2.6 * absf(foulee)
		saut = maxf(saut, sin(PI * v._joie / 0.6) * 0.7) + absf(sin(_temps * 4.8 + i)) * 0.9
		taille = minf(taille, sol - plafond - saut)
		var retrait := 3.4 * appui if i == 0 else 0.0
		taille = minf(taille, pas - 1 - etroit * maxf(retrait, 3.8 * _elan))
		_poser(v, position + Vector2(x, sol - saut), taille, angle)
		if v.texture == null:
			v._angle_outil = -0.15 + _frappe * 0.82
			v.queue_redraw()
	_animer_cible(pas, hauteur, plafond, recul, smoothstep(0, 0.25, _impact) * etroit, approche)
	queue_redraw()
	_ombres.queue_redraw()


## La zone de clic d'un Mon (DEMI_LARGEUR) est plus large que son dessin. Sur la bande compacte, le dernier du trio
## la garde dans la vue, sans empiéter sur la poignée : au repos, et à l'élan de la récolte, où il recule et penche
## vers la gauche (le combat le penche vers la droite). Sous le titre, les Mons restaient sous cette borne.
func _hauteur_au_bord(pas: float) -> float:
	var depart := MARGE_TRIO + pas * 0.5
	var large := CreatureJeu.DEMI_LARGEUR / CreatureJeu.HAUTEUR_IMAGE
	var penche := (sin(PENTE_ELAN) * 0.5 + large) / (cos(PENTE_ELAN) + sin(PENTE_ELAN))
	return minf(depart / large, (depart - RECUL_RECOLTE) / penche)


func _animer_cible(pas: float, hauteur: float, plafond: float, recul: float, marge: float, approche: float) -> void:
	var a := partie.aventure
	var bilan := a.repos > 0
	var espece: String = a.dernier_gain.espece if bilan else a.cible.espece
	adversaire.visible = espece != "" and not revelation.visible
	if _gisement != null and espece != "":
		_oublier_gisement()
	if espece != "" and adversaire.espece_id != espece:
		adversaire.configurer(partie.especes[espece], {"uid": 0, "stade": 1}, 0.0)
	var portrait := revelation if revelation.visible else adversaire
	var grand: bool = bilan or revelation.visible or a.cible.type == "boss"
	var cote := minf(pas - 1, _point.y - plafond) if grand else hauteur
	var pied := _point
	var chef: CreatureJeu = heros.values()[0]
	var x := chef.position.x - position.x
	var choc := recul if _sortant == null else 0.0
	pied.x += 3 * marge + (1 - marge) * recul * 2.5
	pied.x = lerpf(pied.x, x + minf(pas, 28), approche)
	pied.y -= absf(sin(_temps * 4.0)) * 1.2 + sin(approche * PI) * 5 + recul * (4 if _recolte else 2)
	cote = minf(cote - 3.6 * marge, pied.y - plafond)
	if _etourdi and _sortant == null:
		cote = minf(cote, pied.y - plafond - 6)
	# La nouvelle cible attend sur le chemin et glisse avec le paysage. Pendant
	# ce temps, l'ancienne finit de sortir à sa place, au pied du trio.
	var bord := _terrain - 1.0
	var entree := pied + Vector2.RIGHT * _trajet * (1.0 - _arrivee)
	var vertige := sin((1 - _impact) * TAU * 2) * 0.25 if _etourdi and _sortant == null else 0.0
	_poser(portrait, entree, cote, choc * 0.22 + vertige, approche < 0.6)
	portrait.modulate = Color.WHITE.lerp(CORAIL, choc * 0.38)
	adversaire.coupe_droite = bord if _arrivee < 1.0 and portrait == adversaire else INF
	var objet := 0.0
	var centre := pied
	if _sortant != null and _impact > FIN_SORTIE:
		objet = cote * smoothstep(FIN_SORTIE, 0.94, _impact)
	elif not adversaire.visible and not revelation.visible:
		objet = cote * (0.8 + 0.2 * a.restant / float(a.cible.total))
		centre = entree
	_cadre_objet = Rect2(centre - Vector2(objet * 0.5, objet), Vector2.ONE * objet)
	_part_objet = 1.0
	if objet > 0.0 and _cadre_objet.end.x > bord:
		_part_objet = clampf((bord - _cadre_objet.position.x) / objet, 0.0, 1.0)
		_cadre_objet.size.x = objet * _part_objet
	_cadre_coup = Rect2()
	if _impact > (FIN_SORTIE if _sortant != null or _accueil > 0 else 0.25):
		var h := CreatureJeu.HAUTEUR_IMAGE
		var droite := (chef.transform * Rect2(-h / 2, -h, h, h)).end.x - position.x
		var gauche := pied.x - cote / 2
		var place := minf(22, gauche - droite - 1)
		_cadre_coup = Rect2((droite + gauche - place) / 2, _centre_coup.y - 7 - 3 * (1 - _impact), place, 14)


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
	var quantite := Langues.recu(partie.ressource_du_poste(gain.poste), gain)
	var complet := quantite + " · " + Langues.texte("AVENTURE_XP", [gain.xp])
	return complet if _police.get_string_size(complet, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x <= place else quantite


## Garder le rapport stock/prix tant qu'il tient, puis le manque avec son unité.
func _objectif_compact(place: float, avec_unite := false) -> String:
	_titre_etroit = ""
	var court := _objectif_court
	if avec_unite and not unite_objectif.is_empty():
		for texte: String in [objectif + " " + unite_objectif, court + " " + unite_objectif]:
			if _mesure(texte, TAILLE_MIN) <= place:
				return texte
	if _mesure(objectif, TAILLE_MIN) <= place:
		return objectif
	if _largeur_courte <= place:
		return court
	if not compacte:
		return court if besoin_objectif.is_empty() else besoin_objectif[0]
	for texte: String in besoin_objectif:
		if _mesure(texte, TAILLE_MIN) <= place:
			return texte
	_titre_etroit = court if besoin_objectif.is_empty() else besoin_objectif[-1]
	return _titre_etroit


func _xp_a_part(gain: Dictionary, recu: String) -> String:
	var xp := Langues.texte("AVENTURE_XP", [gain.xp])
	return "" if recu.ends_with(xp) else xp


## Si même la forme courte déborde à côté de Rejouer, garder les chiffres
## entiers et les deux décimales dans une police naturellement plus étroite.
func _police_texte(texte: String, taille: int) -> Font:
	return _police_etroite if taille == TAILLE_MIN and texte == _titre_etroit else _police


func _mesure(texte: String, taille: int) -> float:
	return _police_texte(texte, taille).get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x


func _ligne_de_base(cadre: Rect2, taille: int, police: Font = _police) -> float:
	return roundf(cadre.get_center().y + (police.get_ascent(taille) - police.get_descent(taille)) * 0.5)


## Les noms et les quantités sont indivisibles. À la taille minimale, comprimer
## seulement la largeur des glyphes si la police de secours prend plus de place.
func _texte(texte: String, cadre: Rect2, taille: int, couleur := ENCRE, contour := 0) -> void:
	if texte.is_empty() or cadre.size.x <= 0:
		return
	while taille > TAILLE_MIN and _mesure(texte, taille) > cadre.size.x:
		taille -= 1
	var police := _police_texte(texte, taille)
	var w := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
	var ratio := minf(1, cadre.size.x / maxf(1, w))
	var p := Vector2(roundf(cadre.get_center().x - w * ratio * 0.5), _ligne_de_base(cadre, taille, police))
	draw_set_transform(p, 0, Vector2(ratio, 1))
	if contour > 0:
		draw_string_outline(police, Vector2.ZERO, texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, contour, ENCRE)
	draw_string(police, Vector2.ZERO, texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, couleur)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _jauge(rect: Rect2, proportion: float, teinte: Color, rail := Style.RAIL_BARRE) -> void:
	var r := rect.size.y * 0.5
	Lisse.rect(self, rect, rail, r)
	rect.size.x *= clampf(proportion, 0.0, 1.0)
	if rect.size.x > 0.0:
		Lisse.rect(self, rect, teinte, r)


## La forme ne change jamais : seule sa place suit le Mon, le dessin lissé la garde en mémoire.
func _dessiner_ombres() -> void:
	var pieds: Array[Vector3] = []
	for v: CreatureJeu in heros.values():
		pieds.append(Vector3(v.position.x - position.x, _point.y, absf(v.scale.x)))
	var cible := revelation if revelation.visible else adversaire
	if cible.visible and _arrivee >= 1.0:
		pieds.append(Vector3(cible.position.x, _point.y, absf(cible.scale.x)))
	for pied: Vector3 in pieds:
		_ombres.draw_set_transform(Vector2(pied.x, pied.y), 0, Vector2.ONE * pied.z)
		Lisse.ellipse(_ombres, Vector2.ZERO, Vector2(17, 3.6), OMBRE)
	_ombres.draw_set_transform_matrix(Transform2D.IDENTITY)


func _losange(c: Vector2, r: float, couleur: Color) -> void:
	var points := PackedVector2Array([c + Vector2.UP * r, c + Vector2.RIGHT * r,
		c + Vector2.DOWN * r, c + Vector2.LEFT * r])
	Lisse.polygone(self, points, couleur)
	Lisse.polyligne(self, points, BLANC, 1.2, true)


func _maillet(v: CreatureJeu) -> Transform2D:
	var main := v.position - position + Vector2(5 - 4 * _frappe, -6)
	var t := Transform2D(0.26 + _frappe, main).scaled_local(Vector2.ONE * (_elan + _frappe))
	if _cadre_coup.has_area():
		t.origin.x -= maxf(0, (t * TETE_MAILLET).end.x + 1 - _cadre_coup.position.x)
	return t


func _eclat(centre: Vector2, rayon: float, teinte: Color) -> void:
	# fix-ok: 80 contours ajoutés sur une a2 à 320 px, les positions mobiles servaient de clés à Lisse.
	draw_set_transform(centre, 0, Vector2.ONE * (rayon / 3.0))
	Lisse.polyligne(self, _etoile, ENCRE, 2, true)
	Lisse.polygone(self, _etoile, teinte)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _dessiner_speciale(v: CreatureJeu) -> void:
	var instant := _instant_special(v.uid)
	var attaque: Dictionary = _speciales[v.uid][floori(instant)]
	var t := fmod(instant, 1.0)
	var seconde: bool = attaque.id.ends_with("_a2")
	var teinte := Color("78f5ff") if seconde else JAUNE
	var corps := v.transform * Vector2(0, -CreatureJeu.HAUTEUR_IMAGE / 2) - position
	var centre := Vector2(corps.x - _decalage_outil, _centre_coup.y + (2 if compacte else 0))
	var echelle := (0.82 if compacte else 1.5) * (1.0 - smoothstep(0.38, 0.72, t))
	if echelle > 0:
		var course := smoothstep(0, 0.48, t)
		var angle := lerpf(-0.45, -1.95, 1.0 - course if seconde else course)
		draw_set_transform(centre, angle, Vector2.ONE * echelle)
		Lisse.arc(self, Vector2.ZERO, 10, -3.4, -1.35, ENCRE, 4)
		Lisse.arc(self, Vector2.ZERO, 10, -3.4, -1.35, teinte, 2)
		v.dessiner_outil_special(self, teinte)
		draw_set_transform_matrix(Transform2D.IDENTITY)
	var rayon := 2.0 + 2.0 * sin(t * PI)
	_eclat(centre + Vector2(-5, -8), rayon, teinte)
	if seconde:
		_eclat(centre + Vector2(5, 6), rayon, BLANC)
	if attaque.effet in ["soin", "gisement"] and t >= 0.4:
		var cadre := Rect2(corps.x - 10, _point.y - 12 - 3 * t, 20, 12)
		var couleur := VERT if attaque.effet == "soin" else JAUNE
		draw_set_transform(cadre.position)
		Lisse.rect(self, Rect2(Vector2.ZERO, cadre.size), Style.RAIL, 4)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		_texte("+%d" % attaque.valeur, cadre, 12, couleur)


func _dessiner_gestes() -> void:
	var intensite := _elan + _frappe
	if intensite <= 0 and _speciales.is_empty():
		return
	for v: CreatureJeu in heros.values():
		if _speciales.has(v.uid):
			_dessiner_speciale(v)
			continue
		if intensite <= 0:
			continue
		var p := v.position - position
		if _recolte:
			# Maillet tenu au flanc, du lever à la frappe.
			draw_set_transform_matrix(_maillet(v))
			Lisse.ligne(self, Vector2.ZERO, Vector2.UP * 6, ENCRE, 3.5)
			Lisse.ligne(self, Vector2.ZERO, Vector2.UP * 6, BLANC, 1.5)
			Lisse.rect(self, TETE_MAILLET, ENCRE, 1.6)
			Lisse.rect(self, TETE_MAILLET.grow(-1), VERT, 1)
			draw_set_transform_matrix(Transform2D.IDENTITY)
		elif _frappe > 0:
			# Deux traits courts au talon, sans projectile.
			for j: int in 2:
				var fin := p + Vector2(-4 - j, -3 - 3 * j)
				var debut := fin + Vector2(-6 + j, 1) * _frappe
				Lisse.ligne(self, debut, fin, ENCRE, 3 * _frappe)
				Lisse.ligne(self, debut, fin, BLANC, 1.5 * _frappe)


func _oublier_gisement() -> void:
	_gisement = null
	_poste_gisement = ""


## Ne garder que le gisement courant. Le dernier coup garde sa propre image
## jusqu’à la fin du mouvement, même si la cible a déjà changé.
func _image_poste(id: String) -> Texture2D:
	if _poste_gisement != id:
		_poste_gisement = id
		_gisement = Style.illustration(id)
	return _gisement


func _dessiner_action() -> void:
	if _cadre_objet.has_area():
		var sortie := _sortant != null and _impact > FIN_SORTIE
		var image: Texture2D = _sortant if sortie else _image_poste(partie.aventure.cible.poste)
		var sens := -1.0 if sortie and not _recolte else 1.0
		var angle := _frappe * 0.22 * sens if sortie or (_sortant == null and _impact > 0) else 0.0
		if _part_objet < 1.0:
			# Gisement qui arrive, droit : seule sa part sortie des cartels.
			var taille := image.get_size()
			draw_texture_rect_region(image, _cadre_objet, Rect2(0, 0, taille.x * _part_objet, taille.y))
		else:
			var cote := _cadre_objet.size.x / (cos(angle) + absf(sin(angle)))
			draw_set_transform(_cadre_objet.get_center(), angle, Vector2(sens, 1))
			draw_texture_rect(image, Rect2(Vector2.ONE * (-cote / 2), Vector2.ONE * cote), false)
			draw_set_transform_matrix(Transform2D.IDENTITY)
	_dessiner_gestes()
	if _etourdi:
		var haut := 2 * _centre_coup.y - _point.y + 5
		for i: int in 3:
			var angle := (1 - _impact) * TAU + i * TAU / 3
			_eclat(Vector2(_point.x + 7 * cos(angle), haut + 1.5 * sin(angle)), 3, JAUNE)
	if _cadre_coup.has_area():
		var couleur := VERT if _recolte else CORAIL
		Lisse.rect(self, _cadre_coup, BLANC, 6)
		Lisse.rect(self, _cadre_coup.grow(-1), couleur, 5)
		_texte(str(_degats), _cadre_coup.grow(-1), 12, BLANC, 3)
	elif _accueil > 0.42 and _accueil < DUREE_ACCUEIL - 0.93:
		var c := Vector2(minf(adversaire.position.x + 19, _terrain - 7), _centre_coup.y - 4)
		var coeur := PackedVector2Array([c + Vector2(-4, 0), c + Vector2(-4, -2),
			c + Vector2(-2, -3), c, c + Vector2(2, -3), c + Vector2(4, -2),
			c + Vector2(4, 0), c + Vector2(0, 5)])
		Lisse.polyligne(self, coeur, ENCRE, 3, true)
		Lisse.polygone(self, coeur, Style.DANGER)
		Lisse.cercle(self, c + Vector2(-2, -1), 1, BLANC)


func _draw() -> void:
	if heros.is_empty() or largeur <= 0.0:
		return
	var a := partie.aventure
	var gain := a.dernier_gain
	var butin: bool = not gain.is_empty() and not gain.defaite
	# Seul le titre de la cible partage la rangée du haut avec le rejeu
	# et l'alerte. La jauge, les XP et le reçu conservent leur largeur.
	var bouton := _bouton() if not bandeau and _rejeu_visible() and _part_titre > 0.0 else Rect2()
	var fin := maxf(_terrain, bouton.end.x + (16 if alerte else 2))
	_dessiner_action()
	_dessiner_cartels(butin, fin)
	_dessiner_equipe(butin, bouton, fin)


func _dessiner_equipe(butin: bool, bouton: Rect2, fin_entete: float) -> void:
	var a := partie.aventure
	var fin := _centre_coup.x - 8
	var vie: int = a.dernier_gain.vie if a.repos > 0 else a.vie
	var jauge := Rect2(5, _hauteur - 5, fin - 6, 4)
	Lisse.rect(self, jauge.grow(1), BLANC, 3)
	_jauge(jauge, float(vie) / a.vie_max, Style.DANGER if vie < a.vie_max * Style.BarreVie.ROUGE_SOUS else VERT, Color("a9b0d3"))
	var combattants := 0
	for v: CreatureJeu in heros.values():
		var combat: bool = partie.trouver(v.uid).priorite == Partie.Aventure.COMBAT
		if combat:
			combattants += 1
		_losange(Vector2(v.position.x - position.x, _hauteur - 3), 2.4, CORAIL if combat else Style.METIERS.ferme)
	if alerte:
		var x := largeur - 19 if bandeau else fin_entete - 8
		Lisse.cercle(self, Vector2(x, 8), 7, BLANC)
		Lisse.cercle(self, Vector2(x, 8), 5.8, JAUNE if alerte_vigoureuse else Style.RAIL)
		_texte("!", Rect2(x - 6, 1, 12, 14), 12, ENCRE if alerte_vigoureuse else BLANC)
	if bandeau or _part_titre <= 0.0:
		return
	# Le titre glisse depuis le haut de la bande, en même temps que les Mons se baissent.
	var glisse := -(1.0 - _part_titre) * (HAUTEUR_TITRE_COMPACT + 2)
	var place := _terrain - (16 if alerte else 3) - 5
	if bouton.has_area():
		var pose := Rect2(bouton.position + Vector2(0, glisse), bouton.size)
		Bande.carte(self, pose, Style.RAIL)
		_texte(Langues.texte("AVENTURE_REJOUER", [a.niveau - 1]), pose.grow(-2), 10 if compacte else 11, BLANC)
		place = bouton.position.x - MARGE_OBJECTIF
	var insigne := _dessiner_insigne(a.ascension, glisse) if a.ascension > 1 else 0.0
	place -= insigne
	var niveau := Langues.texte("AVENTURE_NIVEAU", [a.niveau])
	var etape := "%d/%d" % [a.etape + 1, a.etapes.size()]
	var texte := niveau + "  " + etape
	if butin and not objectif.is_empty():
		texte = _objectif_compact(place)
		if _mesure(niveau + " · " + texte, 10) <= place:
			texte = niveau + " · " + texte
	elif _mesure(texte, TAILLE_MIN) > place:
		texte = niveau
	var roles := Langues.texte("EXP_EQUIPE", [combattants, heros.size() - combattants])
	if _mesure(texte + " · " + roles, 10) <= place:
		texte += " · " + roles
	if annonce_vigueur:
		texte = Langues.texte("SAUVAGE_ALERTE")
	var cadre := _cadre_titre(texte, place)
	cadre.position += Vector2(insigne, glisse)
	# Le jaune dit qu'un clic paie : seul le titre d'un bâtiment prêt le porte, avec l'annonce d'une vigoureuse.
	var appel := annonce_vigueur or (objectif_pret and _titre_montre_objectif())
	Bande.carte(self, cadre, JAUNE if appel else BLANC)
	_texte(texte, _zone_titre(cadre), TAILLE_TITRE_COMPACT if compacte else 11)


## Pastille du palier, devant le titre. Rend la largeur prise.
func _dessiner_insigne(palier: int, glisse := 0.0) -> float:
	var texte := sigle(palier)
	var haut := HAUTEUR_TITRE_COMPACT if compacte else 16.0
	var cadre := Rect2(2, (0.0 if compacte else 2.0) + glisse, _mesure(texte, 11) + 10, haut)
	Bande.carte(self, cadre, Style.RAIL)
	_texte(texte, _zone_titre(cadre), 11, JAUNE)
	return cadre.size.x + 1


func _cadre_titre(texte: String, place: float) -> Rect2:
	var w := minf(place + 4, _mesure(texte, 11) + 10)
	return Rect2(2, 0, w, HAUTEUR_TITRE_COMPACT) if compacte else Rect2(2, 2, w, 16)


func _zone_titre(cadre: Rect2) -> Rect2:
	var interieur := cadre.grow(-2)
	if compacte:
		# Un pixel plus haut : le bas des chiffres ne touche pas l'arrondi de la carte.
		interieur.position.y -= 1
	return interieur


func _nom_cible() -> String:
	var a := partie.aventure
	if a.repos > 0 or a.cible.type == "boss":
		return titre()
	if a.cible.type == "ressource":
		return Langues.texte("BANDE_CHAMPS") if a.cible.poste == "ferme" else Langues.texte("BANDE_RECOLTE", [titre()])
	return Langues.texte("BANDE_COMBAT", [Langues.nom_espece(partie.especes[a.cible.espece])])


## État de la cible et reçu ne sont jamais confondus : le poste crédité peut
## être différent de celui qui est maintenant à l'écran.
func _dessiner_cartels(butin: bool, fin_entete: float) -> void:
	var a := partie.aventure
	var gain := a.dernier_gain
	var y := 18 if bandeau else 2
	var zone := Rect2(_terrain, y, largeur - _terrain - 2, _hauteur - y - 2)
	var cible := zone
	var recu := zone
	if _separe:
		cible.size.x = roundf(zone.size.x * 0.44)
		cible.size.y = minf(48, zone.size.y)
		cible.position.y = roundf(zone.get_center().y - cible.size.y * 0.5)
		recu = zone.grow_side(SIDE_LEFT, -cible.size.x - 5)
	else:
		recu.size.y = roundf(zone.size.y / (2 if bandeau else 3))
		recu.position.y = zone.end.y - recu.size.y
		cible.size.y -= recu.size.y
	var place := recu.size.x - 4
	var ligne := _texte_gain(gain, place) if butin else _objectif_compact(place, true)
	var xp := _xp_a_part(gain, ligne) if butin else ""
	if _separe:
		Bande.carte(self, cible)
		recu.size.y = minf(zone.size.y, 30 if xp.is_empty() else 41)
		recu.position.y = roundf(zone.get_center().y - recu.size.y * 0.5)
		Bande.carte(self, recu)
		if not xp.is_empty():
			var demi := recu.size.y * 0.5
			_texte(xp, recu.grow_side(SIDE_TOP, -demi), 12, DISCRET)
			recu.size.y = demi
			xp = ""
	else:
		Bande.carte(self, zone)
		recu.position.y -= 1
		if (bandeau or revelation.visible) and not xp.is_empty():
			ligne += " · " + xp
			xp = ""
	_texte(ligne, recu.grow(-3), 14 if _separe else 11, GAIN if butin else ENCRE)
	_dessiner_cible(cible, xp, fin_entete)


func _dessiner_cible(cadre: Rect2, xp: String, fin_entete: float) -> void:
	var a := partie.aventure
	var bilan := a.repos > 0
	var ressource: bool = a.cible.type == "ressource"
	var nom := _nom_cible()
	var statut := "%d / %d" % [a.restant, a.cible.total]
	if bilan:
		statut = Langues.texte("EXP_REPOS", [a.repos, a.niveau]).get_slice(" · ", 0)
	if revelation.visible:
		nom = Langues.nom_espece(partie.especes[revelation.espece_id])
		statut = Langues.texte(_origine_revelation) + " · " + Langues.texte(
			"SHINY_TYPE", [["I", "II", "III"][revelation.variante - 1]])
	var haut := cadre.grow_individual(-5, -2, -5, 0)
	var jauge := haut
	if bandeau and not _separe:
		jauge.size.x = roundf(haut.size.x * 0.4)
		jauge.position.x = haut.end.x - jauge.size.x
		haut.size.x -= jauge.size.x + 2
		statut = statut.replace(" / ", "/")
		if revelation.visible:
			statut = statut.get_slice(" · ", 1)
		elif not bilan and a.cible.type == "ennemi":
			nom = Langues.nom_espece(partie.especes[a.cible.espece])
	else:
		haut.size.y = roundf(haut.size.y * 0.5)
		jauge.position.y = haut.end.y
		jauge.size.y = minf(16, cadre.end.y - jauge.position.y - (3 if _separe else 0))
	var tampon := _annonce_visible()
	# L'annonce d'un palier est rare : elle prend toute la largeur.
	if not xp.is_empty() and tampon != "palier":
		var espace := _mesure(xp, 10) + 3
		_texte(xp, Rect2(jauge.end.x - espace, jauge.position.y, espace, jauge.size.y), 10, DISCRET)
		jauge.size.x -= espace
	haut = haut.grow_side(SIDE_LEFT, minf(0, haut.position.x - fin_entete))
	if tampon != "":
		_dessiner_tampon(tampon, haut, jauge)
		return
	if bilan or revelation.visible:
		_texte(statut, jauge, 11, DISCRET)
	else:
		_jauge(jauge, float(a.restant) / int(a.cible.total), VERT if ressource else CORAIL)
		_texte(statut, jauge.grow(-1), 11 if _separe else 10, BLANC, 4)
	_texte(nom, haut, 14 if _separe and not bandeau else 11)


## Un seul tampon à la fois, même dans les 48 px. L'empreinte descend
## de deux pixels et sa coche se pose sans déplacer le butin ni les XP.
func _dessiner_tampon(id: String, haut: Rect2, bas: Rect2) -> void:
	var a := partie.aventure
	if id == "palier":
		_dessiner_palier(haut, bas)
		return
	if id == "succes":
		_dessiner_succes(haut, bas)
		return
	var total := _total_tampons + _rang_tampon + 1
	var pose := smoothstep(0, 0.26, _age_tampons)
	var centre := Vector2(haut.position.x + 6, haut.get_center().y - 2 * (1 - pose))
	Lisse.cercle(self, centre, 4.5 + 1.2 * sin(PI * pose), VERT)
	Lisse.polyligne(self, PackedVector2Array([centre + Vector2(-2.7, 0), centre + Vector2(-0.7, 2),
		centre + Vector2(2.6, -2)]), BLANC, 1.6)
	var ligne := "%s · %d/30" % [gain_tampons(1), total]
	_texte(ligne, haut.grow_side(SIDE_LEFT, -13), 12, GAIN)
	_texte(_detail_tampon(id, a.dernier_gain), bas, 12)


## Le nom du succès sur toute la ligne, ou leur nombre s'il y en a plusieurs.
func _dessiner_succes(haut: Rect2, bas: Rect2) -> void:
	var nombre := _succes_annonces.size()
	var pose := smoothstep(0, 0.3, _age_tampons)
	PageSucces.coupe(self, Vector2(haut.position.x + 6, haut.get_center().y), 0.62 + 0.25 * sin(PI * pose), Style.ETOILE)
	haut = haut.grow_side(SIDE_LEFT, -14)
	_texte(Langues.texte(_succes_annonces[0]) if nombre == 1 else Langues.texte("SUCCES_GROUPE", [nombre]), haut, 12)
	_texte(Langues.texte("SUCCES_ANNONCE" if nombre == 1 else "CARNET_TITRE"), bas, 11, DISCRET)


## Le nouveau palier : deux lignes, et des éclats qui s'ouvrent au-dessus du trio.
func _dessiner_palier(haut: Rect2, bas: Rect2) -> void:
	_texte(Langues.texte("ASCENSION_DEBLOQUE", [palier_du_repos(partie.aventure)]), haut, 12)
	_texte(Langues.texte("ASCENSION_PROMESSE"), bas, 11, DISCRET)
	var ouverture := smoothstep(0, 0.7, _age_tampons)
	var centre := Vector2(_terrain * 0.45, _hauteur * 0.62)
	for i: int in 9:
		var direction := Vector2.LEFT.rotated(PI * i / 8.0)
		var point := centre + direction * Vector2(_terrain * 0.42, _hauteur * 0.36) * ouverture
		_eclat(point, 2.4 + 1.4 * sin(_age_tampons * 6.0 + i * 1.7), JAUNE if i % 2 == 0 else BLANC)
