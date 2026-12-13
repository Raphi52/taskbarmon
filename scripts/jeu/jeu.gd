## La boucle de jeu sur la bande : fait tourner la partie (scripts/jeu/partie.gd) et la montre.
##
## Postes de travail (mine, ferme, atelier, cuisine) et couveuse sont peints le long de la bande ; chaque créature
## au travail y est une scripts/jeu/creature_jeu.gd (dans le nœud Creatures de la bande, qui gère ses clics).
## Une sauvage traverse la bande, l'équipe saute autour d'elle, puis cœurs (attrapée) ou fuite.
## Clics, jamais obligatoires : caresse d'une créature, récolte d'un poste, œuf réchauffé.
## Sauvegarde : user://sauvegarde.json à chaque action du panneau et naissance de la nurserie,
## toutes les N secondes et à la fermeture. Rattrapage limité à 8 h, sans rares ni sauvages.
## Mode démo (« -- --demo », lancer.ps1 -Demo) : temps accéléré, état de démonstration, rien n'est enregistré.
extends Node2D

const Bande := preload("res://scripts/bande.gd")
const Service := preload("res://scripts/en_ligne/service_en_ligne.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const AffichageAventure := preload("res://scripts/jeu/affichage_aventure.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const POLICE_BANDE := preload(Langues.CHEMIN_POLICE)
const CreatureJeu := preload("res://scripts/jeu/creature_jeu.gd")
const Apparence := preload("res://scripts/jeu/apparence.gd")
## Toute forme passe par le dessin lissé : jamais de bord en escalier (AGENTS.md, Style).
const Lisse := preload("res://scripts/dessin_lisse.gd")
## Croisement des barres : les équipes-fantômes des amis traversent la bande (scripts/croisement/croisement.gd).
const SceneCroisement := preload("res://scenes/croisement/croisement.tscn")
const Croisement := preload("res://scripts/croisement/croisement.gd")

## Réglage de projet qui déplace la sauvegarde : le banc de tests le pose, la partie du joueur n'est jamais touchée.
const REGLAGE_SAUVEGARDE := "taskbar_mon/sauvegarde"
const SAUVEGARDE := "user://sauvegarde.json"
const CONTOUR := Color("3b2a3a")
const RAYON_COUVEUSE := 28.0 # socle de 52 px, contour compris
const PLACE_ALERTE := 18.0
const HAUTEUR_BANDEAU := 19.0
const COULEURS_RESSOURCES := {"minerai": Color("7fc8f0"), "recolte": Color("8fd16a"), "outils": Color("f2a541"),
	"plats": Color("f27c8c")}

enum PhaseSauvage { AUCUNE, APPROCHE, SUSPENSE, FUITE }

@export var chemin_creatures: NodePath = ^"../Creatures"

var partie: Partie = null
@onready var affichage := AffichageAventure.new()
var demo: bool = OS.get_cmdline_user_args().has("--demo")
## Le temps du jeu passe `facteur_temps` fois plus vite que l'horloge (1 hors démo).
var facteur_temps: float = 1.0
var chemin_sauvegarde: String = SAUVEGARDE

var _creatures: Node2D = null
var _visuels: Dictionary = {}
var _occupants: Dictionary = {}
var _largeur: float = 0.0
var compacte := false
var village_visible := true
var _attente_sauvegarde: float = 0.0
var _sauvage: CreatureJeu = null
var _sauvage_donnees: Dictionary = {}
var _phase_sauvage: PhaseSauvage = PhaseSauvage.AUCUNE
var _minuteur_sauvage: float = 0.0
## Effets passagers : {genre, x, y, age, duree, texte, couleur}.
var _effets: Array[Dictionary] = []
## Dernier coup de pouce par créature, poste ou couveuse (millisecondes) : un délai entre deux gains.
var _derniers_coups: Dictionary = {}
var _temps: float = 0.0
var _service: Service
var _derniere_victoire := 0
var _tirage := {}
## Calque au-dessus des créatures : compteurs, bulle de la sauvage, effets (jamais cachés par une créature).
# fix-ok: peints par _draw de ce nœud, ils passaient SOUS les créatures (nœud Creatures dessiné après) : le casque
# du stade 2 cachait le compteur de la mine sur le film du mode démo du 2026-12-02 (images de 16 à 28 s).
var _dessus: Node2D = null
var croisement: Croisement = null


func _ready() -> void:
	add_to_group(Bande.GROUPE_ZONES)
	_dessus = Node2D.new()
	_dessus.name = "Dessus"
	_dessus.z_index = 2
	_dessus.draw.connect(_peindre_dessus)
	add_child(_dessus)
	_creatures = get_node(chemin_creatures) as Node2D
	var bande: Node = get_parent()
	if bande != null and bande.has_signal("place_changee"):
		bande.connect("place_changee", _sur_place_changee)
	_largeur = get_viewport_rect().size.x
	partie = Partie.new()
	affichage.name = "Aventure"
	affichage.partie = partie
	affichage.z_index = 4
	affichage.draw.connect(_peindre_caresses)
	add_child(affichage)
	affichage.placer(_largeur)
	if _service == null:
		_service = get_node_or_null(^"/root/ServiceEnLigne") as Service
	chemin_sauvegarde = str(ProjectSettings.get_setting(REGLAGE_SAUVEGARDE, SAUVEGARDE))
	if demo:
		_preparer_demo()
	else:
		var bilan: Dictionary = partie.charger(chemin_sauvegarde, Time.get_unix_time_from_system())
		if bilan.is_empty():
			partie.nouvelle()
		else:
			# Ne pas rejouer une naissance si le jeu s'arrête dès la reprise.
			if bilan.naissances > 0:
				enregistrer()
			_montrer_bilan(bilan)
	# Ne pas monter les visuels intermédiaires de la migration, de l'absence ou de la démo.
	_derniere_victoire = partie.aventure.id_rencontre - 1
	partie.victoire_boss.connect(_sur_victoire)
	if not demo and _service != null:
		_service.inventaire_lu.connect(_inventaire)
		_service.inventaire_indisponible.connect(_inventaire)
		_service.inventaire_en_verification.connect(_inventaire)
		_service.tirage_boss_termine.connect(_sur_tirage)
		_inventaire()
	partie.creature_ajoutee.connect(_sur_creature_ajoutee)
	partie.postes_changes.connect(_synchroniser)
	partie.evolution.connect(_sur_evolution)
	partie.niveau_gagne.connect(_sur_niveau_gagne)
	partie.sauvage_apparue.connect(_sur_sauvage_apparue)
	_attente_sauvegarde = _periode_sauvegarde()
	_synchroniser()
	croisement = SceneCroisement.instantiate() as Croisement
	partie.en_duel = croisement.retient
	add_child(croisement)
	croisement.ligne_des_stocks_changee.connect(_adapter_hauteur_village)
	croisement.brancher(self, _service, _largeur, affichage.position.x)


func _process(delta: float) -> void:
	_temps += delta
	var incubation := not partie.reproduction.oeuf.is_empty()
	partie.avancer(delta * facteur_temps, true)
	affichage.animer(delta)
	if compacte:
		_actualiser_visibilite()
	_suivre_sauvage(delta)
	for effet: Dictionary in _effets:
		effet["age"] = float(effet["age"]) + delta
	var vivants: Array[Dictionary] = []
	for effet: Dictionary in _effets:
		if float(effet["age"]) < float(effet["duree"]):
			vivants.append(effet)
	_effets = vivants
	if not demo:
		_attente_sauvegarde -= delta
		if _attente_sauvegarde <= 0.0:
			_attente_sauvegarde = _periode_sauvegarde()
			enregistrer()
			# Classement Steam (score d'équipe) : le service décide s'il envoie (mode Steam, score monté, période).
			if _service != null:
				_service.call("envoyer_score_equipe", partie.creatures)
		elif incubation and partie.reproduction.oeuf.is_empty():
			# La simulation de cette image est complète. Le score reste périodique.
			enregistrer()
	queue_redraw()
	_dessus.queue_redraw()


func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_WM_CLOSE_REQUEST:
		enregistrer()


func _exit_tree() -> void:
	enregistrer()


## Écrit la partie (rien en démo, rien avant que la partie soit chargée).
func enregistrer() -> void:
	if partie != null and not demo:
		partie.sauvegarder(chemin_sauvegarde, Time.get_unix_time_from_system())


func _periode_sauvegarde() -> float:
	return float((partie.reglages.get("temps", {}) as Dictionary).get("sauvegarde_auto_secondes", 30))


# --- Disposition le long de la bande ---------------------------------------------------------------------

func _sur_place_changee(taille: Vector2i) -> void:
	_largeur = float(taille.x)
	compacte = taille.y != Bande.HAUTEUR
	var vue: String = get_parent().get_node("Interface").reglages.vue if compacte else "grand"
	village_visible = vue != "aventure"
	affichage.visible = vue != "village"
	var y := float(Bande.LIGNE) if vue == "deux" else 0.0
	affichage.placer(_largeur, compacte, y)
	if croisement != null:
		croisement.placer(_largeur, Bande.cadre_jeu(_largeur).end.x if compacte else affichage.position.x)
	if _sauvage != null:
		_sauvage.position.y = _sol()
		_redimensionner(_sauvage, "")
		if _phase_sauvage == PhaseSauvage.APPROCHE:
			_sauvage.aller_vers(float(_regle("sauvages", "point_rencontre", 0.4)) * _village(), _sauvage.vitesse)
	_actualiser_visibilite()
	queue_redraw()
	_dessus.queue_redraw()
	for uid: int in _visuels:
		if _retenue(uid) or affichage.heros.has(uid):
			continue
		var creature: Dictionary = partie.trouver(uid)
		var zone: Vector2 = zone_du_poste(creature.poste, uid)
		(_visuels[uid] as CreatureJeu).borner(zone.x, zone.y, _sol())
		_redimensionner(_visuels[uid], creature.poste)


func _sol() -> float:
	return 44.0 if compacte else Bande.SOL


func _actualiser_visibilite() -> void:
	var duel := compacte and croisement != null and croisement.phase in [Croisement.Phase.ARRIVEE,
		Croisement.Phase.DUEL, Croisement.Phase.RESULTAT]
	for uid: int in _visuels:
		var v: CreatureJeu = _visuels[uid]
		if affichage.heros.has(uid):
			v.visible = affichage.visible
		else:
			v.visible = village_visible and (not duel or _retenue(uid))
	if _sauvage != null:
		_sauvage.visible = village_visible and (not compacte or (not duel and _sauvage.position.x > 32 \
			and _sauvage.position.x < fin_postes()))
	affichage.alerte = compacte and not village_visible and _alerte_visible()
	affichage.bandeau = compacte and not village_visible and croisement != null and croisement.bandeau.limites() != Vector2.ZERO


## Vrai pour une créature partie loin de son poste, à la rencontre d'une équipe-fantôme : le jeu ne la rappelle pas.
func _retenue(uid: int) -> bool:
	return croisement != null and croisement.retient(uid)


func _village() -> float:
	if compacte:
		return Bande.cadre_jeu(_largeur).size.x - 46.0
	return maxf(0.0, affichage.position.x - 16.0)


func _demi_poste() -> float:
	if compacte:
		return _village() / (2 * partie.postes().size()) - 2
	return minf(float(partie.reglages.get("demi_largeur_poste", 72)), _village() * 0.089)


## Réserver le même espace à l'outil et à la zone cliquable, même aux deux
## extrémités de la marche. Les 12 % restants permettent de continuer à bouger.
static func _rayon_travail(demi_place: float) -> float:
	return minf(CreatureJeu.DEMI_LARGEUR, demi_place * 0.88)


func _redimensionner(v: CreatureJeu, poste: String) -> void:
	var maximum: float = CreatureJeu.ECHELLE_STADE2 if v.stade == 2 else 1.0
	if compacte:
		maximum = minf(maximum, 0.58)
	elif croisement != null and croisement.bandeau.deux_lignes:
		maximum = minf(maximum, (_sol() - 2.0 * HAUTEUR_BANDEAU) / CreatureJeu.HAUTEUR_IMAGE)
	var occupants: Array = _occupants.get(poste, [])
	var demi_place := _demi_poste() / maxi(1, occupants.size())
	if occupants.size() > 1:
		maximum = minf(maximum, _rayon_travail(demi_place) / CreatureJeu.DEMI_LARGEUR)
	v.scale = Vector2.ONE * minf(maximum, 2.0 * demi_place / CreatureJeu.HAUTEUR_IMAGE)


func _adapter_hauteur_village() -> void:
	for uid: int in _visuels:
		if not affichage.heros.has(uid):
			_redimensionner(_visuels[uid], partie.trouver(uid).poste)
	if _sauvage != null:
		_redimensionner(_sauvage, "")


## Centre d'un poste (pixels) dans la partie gauche de la bande.
func centre_du_poste(poste_id: String) -> float:
	for poste: Dictionary in partie.postes():
		if poste["id"] == poste_id:
			if compacte:
				var postes := partie.postes()
				return Bande.cadre_jeu(_largeur).position.x + (postes.find(poste) + 0.5) * _village() / postes.size()
			return float(poste.get("position", 0.5)) * _village()
	return _village() * 0.5


## Le poste se partage entre ses occupants. Même sur 640 px, chacun garde une petite
## zone de marche, sinon une créature née à la couveuse y reste faute de destination.
func zone_du_poste(poste_id: String, uid: int = 0) -> Vector2:
	var centre: float = centre_du_poste(poste_id)
	var demi: float = _demi_poste()
	var occupants: Array = _occupants.get(poste_id, [])
	var rang: int = occupants.find(uid)
	if rang >= 0:
		demi /= occupants.size()
		centre += (2 * rang + 1 - occupants.size()) * demi
	var marche := demi - _rayon_travail(demi)
	return Vector2(centre - marche, centre + marche)


func centre_couveuse() -> float:
	if compacte:
		return Bande.cadre_jeu(_largeur).end.x - 23.0
	return float(_regle("couveuse", "position", 0.88)) * _village()


## Chaque cadre tient dans son poste, même si le nombre de chiffres change. La dernière
## colonne laisse aussi passer la bulle de la sauvage avant la cloche de la couveuse.
func _cadre_stock(poste: Dictionary, rang: int, nombre: int) -> Rect2:
	var demi := _demi_poste()
	var centre := centre_du_poste(poste.id)
	if compacte:
		return Rect2(roundf(centre - demi), 2, floorf(2 * demi), 15)
	var limite := centre_couveuse() - RAYON_COUVEUSE - PLACE_ALERTE
	var pas := minf(2.0 * demi, limite / nombre)
	var texte := _stock(poste)
	var chiffres := ThemeDB.fallback_font.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var largeur := maxf(17.0, floorf(minf(pas - 3.0, chiffres + 22.0)))
	var gauche := minf(centre - demi + 4.0, centre + demi - largeur - 1.5)
	var fin := limite - (nombre - 1 - rang) * pas
	return Rect2(roundf(minf(gauche, fin - largeur - 1.5)), 2.0, largeur, 15.0)


func _stock(poste: Dictionary) -> String:
	var valeur := str(int(partie.ressources.get(poste.ressource, 0.0)))
	if compacte:
		# Au retour d'une absence, placer le gain dans son compteur, loin du visage du résident.
		for effet: Dictionary in _effets:
			if effet.genre == "gain_poste" and effet.poste == poste.id:
				var bilan := "%s %s" % [valeur, effet.texte]
				if ThemeDB.fallback_font.get_string_size(bilan, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x <= _demi_poste() * 2 - 16:
					return bilan
				return effet.texte
	return valeur


func fin_postes() -> float:
	return centre_couveuse() - RAYON_COUVEUSE - 2.0


## Intervalle libre sur la ligne des compteurs. Le croisement mesure son propre texte
## avant de choisir entre cet intervalle et une ligne entière au-dessus des stocks.
func espace_croisement() -> Vector2:
	if compacte:
		var cadre := Bande.cadre_jeu(_largeur)
		return Vector2(cadre.position.x + 3, cadre.end.x - (36 if _alerte_visible() else 3))
	var postes := partie.postes()
	var droite := _cadre_stock(postes[-1], postes.size() - 1, postes.size()).end.x
	if _alerte_visible():
		droite += PLACE_ALERTE
	return Vector2(droite + 4.0, fin_postes())


func message_visible() -> bool:
	return compacte and croisement != null and croisement.bandeau.limites() != Vector2.ZERO


func cadres_stocks() -> Array[Rect2]:
	var postes := partie.postes()
	var cadres: Array[Rect2] = []
	if not village_visible or message_visible():
		return cadres
	var bord := 0.0
	var reserver := not compacte and _alerte_visible()
	for i: int in postes.size():
		var cadre := _cadre_stock(postes[i], i, postes.size())
		# Sur une petite bande, ouvrir un interstice au plus près de la sauvage.
		# Seuls les compteurs sans assez de place à gauche se décalent.
		if reserver and cadre.get_center().x >= _sauvage.position.x + 12.0:
			bord += PLACE_ALERTE
			reserver = false
		cadre.position.x = maxf(bord, cadre.position.x)
		bord = cadre.end.x + 3.0
		if croisement != null and croisement.bandeau.deux_lignes:
			cadre.position.y += HAUTEUR_BANDEAU
		cadres.append(cadre)
	return cadres


func _alerte_visible() -> bool:
	return _sauvage != null and _phase_sauvage != PhaseSauvage.FUITE


## La bulle suit la sauvage dans l'espace libre le plus proche, jamais sur une valeur.
func cadre_alerte(cadres: Array[Rect2]) -> Rect2:
	if not village_visible or not _alerte_visible():
		return Rect2()
	if compacte:
		return Rect2(centre_couveuse() - 7, 2, 14, 14)
	var voulu := _sauvage.position.x + 12.0
	var x := INF
	var gauche := 0.0
	for cadre: Rect2 in cadres:
		if cadre.position.x - gauche >= PLACE_ALERTE:
			var candidat := clampf(voulu, gauche + PLACE_ALERTE * 0.5, cadre.position.x - PLACE_ALERTE * 0.5)
			if absf(candidat - voulu) < absf(x - voulu):
				x = candidat
		gauche = cadre.end.x
	if absf(gauche + PLACE_ALERTE * 0.5 - voulu) < absf(x - voulu):
		x = gauche + PLACE_ALERTE * 0.5
	return Rect2(x - 7.0, cadres[0].position.y + 0.5, 14.0, 14.0)


func cadre_couveuse() -> Rect2:
	var centre := centre_couveuse()
	var bandeau := croisement.bandeau.limites() if croisement != null else Vector2.ZERO
	var echelle := 0.75 if bandeau.y > fin_postes() else 1.0
	if compacte:
		echelle = 0.5 if _alerte_visible() or message_visible() else 0.74
	return Rect2(centre - RAYON_COUVEUSE * echelle, _sol() - 50.0 * echelle,
		2.0 * RAYON_COUVEUSE * echelle, 52.0 * echelle)


func _demi_couveuse() -> float:
	var zone := minf(_demi_poste(), float(_regle("couveuse", "demi_largeur", 40)))
	return maxf(cadre_couveuse().size.x * 0.5, zone)


## Zones qui gardent les clics, donc aussi les seules dessinées (scripts/bande.gd, région de la fenêtre) :
## postes, couveuse et sauvage. Les créatures de l'équipe donnent les leurs elles-mêmes.
func intervalles_clic() -> Array[Vector2]:
	var zones: Array[Vector2] = []
	if partie == null or not village_visible:
		return zones
	var demi: float = _demi_poste()
	var cadres := cadres_stocks()
	var postes := partie.postes()
	for i: int in cadres.size():
		var centre := centre_du_poste(postes[i].id)
		zones.append(Vector2(minf(centre - demi, cadres[i].position.x - 1.0), maxf(centre + demi, cadres[i].end.x + 1.0)))
	var couveuse: float = centre_couveuse()
	var demi_couveuse := _demi_couveuse()
	zones.append(Vector2(couveuse - demi_couveuse, couveuse + demi_couveuse))
	if _sauvage != null:
		var passage := _sauvage.intervalle_clic()
		if _alerte_visible():
			var alerte := cadre_alerte(cadres)
			if alerte.position.x <= passage.y + 2.0 and alerte.end.x >= passage.x - 2.0:
				passage = Vector2(minf(passage.x, alerte.position.x), maxf(passage.y, alerte.end.x))
			else:
				zones.append(Vector2(alerte.position.x, alerte.end.x))
		zones.append(passage)
	return zones


# --- L'équipe sur la bande -------------------------------------------------------------------------------

## Un seul visuel par UID, qu'il soit au village ou parti en aventure.
func _synchroniser() -> void:
	var presents: Dictionary = {}
	_occupants.clear()
	for creature: Dictionary in partie.creatures:
		if creature.poste != "":
			if not _occupants.has(creature.poste):
				_occupants[creature.poste] = []
			_occupants[creature.poste].append(creature.uid)
	affichage.heros.clear()
	for creature: Dictionary in partie.creatures:
		var poste: String = creature["poste"]
		var uid: int = creature["uid"]
		var en_route: bool = partie.aventuriers.has(uid)
		if poste == "" and not en_route:
			continue
		presents[uid] = true
		var zone: Vector2 = zone_du_poste(poste, uid)
		var visuel: CreatureJeu = _visuels.get(uid) as CreatureJeu
		if visuel == null:
			visuel = _creer_visuel(creature)
			visuel.position = Vector2(randf_range(zone.x, zone.y), _sol())
			_creatures.add_child(visuel)
			_visuels[uid] = visuel
			visuel.borner(zone.x, zone.y, _sol())
		if en_route:
			visuel.z_index = 3
			# La marche libre le ferait repartir vers son ancien poste entre deux coups.
			visuel.process_mode = Node.PROCESS_MODE_DISABLED
			visuel._direction = 1.0
			visuel._saut = 0.0
			visuel._etirement = Vector2.ONE
			continue
		if visuel.process_mode == Node.PROCESS_MODE_DISABLED:
			# Les bornes du poste peuvent être identiques à celles d'avant le départ.
			visuel.borner(zone.x, zone.y, _sol())
			visuel.process_mode = Node.PROCESS_MODE_INHERIT
		visuel.z_index = 0
		visuel.rotation = 0.0
		_redimensionner(visuel, poste)
		# fix-ok: une naissance pendant un croisement réaffecte les postes et rappelait ici les créatures parties au duel
		# (film du mode démo du 2026-12-02, éclosion à 6 s) ; le croisement les renvoie lui-même à la fin du duel.
		if not _retenue(uid) and (not is_equal_approx(visuel.x_min, zone.x) or not is_equal_approx(visuel.x_max, zone.y)):
			visuel.rejoindre(zone.x, zone.y)
	# L'ordre d'acquisition ne doit pas déplacer les voisins lors d'un échange.
	for uid: int in partie.aventuriers:
		if presents.has(uid):
			affichage.heros[uid] = _visuels[uid]
	for uid: int in _visuels.keys():
		if not presents.has(uid):
			(_visuels[uid] as CreatureJeu).queue_free()
			_visuels.erase(uid)
	affichage.animer(0.0)
	_actualiser_visibilite()


func _creer_visuel(creature: Dictionary) -> CreatureJeu:
	var visuel: CreatureJeu = CreatureJeu.new()
	var fiche: Dictionary = partie.especes.get(creature["espece"], {})
	visuel.configurer(fiche, creature, decalage_teinte(fiche, int(creature["variante"])))
	visuel.caressee.connect(_sur_caresse)
	return visuel


## Décalage de teinte d'une variante rare : celui de especes.json s'il existe, sinon equilibrage.json (rares.teintes).
func decalage_teinte(fiche: Dictionary, variante: int) -> float:
	return partie.decalage_teinte(fiche, variante)


func visuel(uid: int) -> CreatureJeu:
	# Le croisement peut déplacer les travailleurs. Les aventuriers restent face à leur cible.
	return null if affichage.heros.has(uid) else _visuels.get(uid) as CreatureJeu


func _sur_creature_ajoutee(creature: Dictionary, origine: String) -> void:
	var v: CreatureJeu = visuel(int(creature["uid"]))
	var depart: float = -1.0
	match origine:
		"eclosion", "reproduction":
			depart = centre_couveuse()
			# La nurserie peut livrer un bébé alors que la couveuse contient encore son œuf.
			if origine == "reproduction" and not partie.oeuf.is_empty() and v != null:
				depart = cadre_couveuse().position.x - CreatureJeu.DEMI_LARGEUR * v.scale.x - 1.0
			_effet("eclosion", depart, 1.4)
		"capture":
			depart = _sauvage.position.x if _sauvage != null else -1.0
		"boss":
			if v != null:
				v.sauter()
				_effet("coeurs", v.position.x, 2.0)
	if v != null and depart >= 0.0:
		v.position.x = depart
		var zone: Vector2 = zone_du_poste(creature.poste, creature.uid)
		v.rejoindre(zone.x, zone.y)


func _sur_evolution(creature: Dictionary) -> void:
	var v: CreatureJeu = _visuels.get(int(creature["uid"]))
	if v == null:
		return
	var fiche: Dictionary = partie.especes.get(creature["espece"], {})
	v.configurer(fiche, creature, decalage_teinte(fiche, int(creature["variante"])))
	if not affichage.heros.has(v.uid):
		_redimensionner(v, creature.poste)
	_effet("evolution", v.position.x, 1.6)


func _sur_niveau_gagne(creature: Dictionary) -> void:
	if compacte and affichage.heros.has(creature.uid):
		return # Les XP de l'aventure ont leur propre emplacement.
	var v: CreatureJeu = _visuels.get(int(creature["uid"]))
	if v != null:
		_effet("gain", v.position.x, 1.2, "+1", Color("ffe066"))


func _inventaire(_objets: Array[Dictionary] = []) -> void:
	if partie.steam.synchroniser(partie, _service) and partie.steam.fiable:
		enregistrer()
	if not _tirage.is_empty() and _tirage.compte != partie.steam.compte:
		_tirage = {}
	if partie.steam.compte.is_empty():
		affichage.effacer_revelation()


func _sur_victoire(espece: String, id: int, capture: Dictionary) -> void:
	var gain := partie.aventure.dernier_gain
	if id <= _derniere_victoire or gain.is_empty() or gain.defaite or gain.type != "boss" \
			or gain.id_rencontre != id or gain.espece != espece:
		return
	_derniere_victoire = id
	if demo:
		if not capture.is_empty():
			var variante := partie.hasard.randi_range(1, 3)
			partie.ajouter_rare(espece, variante)
			affichage.reveler(espece, variante, true)
		return
	if _service != null:
		# Vérifier le compte avant de lui attribuer cette victoire, même si le
		# changement survient entre deux contrôles périodiques du service.
		_inventaire()
		partie.steam.victoire(partie, espece, _service.compte_progression())
	enregistrer()
	if _service != null and not partie.steam.compte.is_empty() and _service.demander_tirage_boss(espece, true):
		_tirage = {"espece": espece, "compte": partie.steam.compte}


## L'annonce ne crée aucun Mon. Même si l'aventure a déjà changé de niveau,
## on montre le boss de la demande, jamais l'adversaire courant.
func _sur_tirage(espece: String, succes: bool, objet: Dictionary) -> void:
	if _tirage.is_empty() or _tirage.espece != espece:
		return
	var demande := _tirage
	_tirage = {}
	if succes and objet.get("espece") == espece and demande.compte == _service.etat_inventaire().compte:
		affichage.reveler(espece, objet.variante, false)


func service_inventaire() -> Service:
	return null if demo else _service


# --- Sauvages --------------------------------------------------------------------------------------------

func _sur_sauvage_apparue(donnees: Dictionary) -> void:
	if _sauvage != null or _largeur <= 0.0:
		return  # une sauvage traverse déjà : celle-ci passe sans être vue
	_sauvage_donnees = donnees
	_sauvage = CreatureJeu.new()
	_sauvage.sauvage = true
	var fiche: Dictionary = partie.especes.get(donnees["espece"], {})
	_sauvage.configurer(fiche, {"uid": 0, "stade": 2 if int(donnees["niveau"]) >= int(_regle("niveaux", "niveau_evolution", 10)) else 1}, 0.0)
	_sauvage.z_index = 1
	_redimensionner(_sauvage, "")
	_sauvage.position = Vector2(-CreatureJeu.DEMI_LARGEUR, _sol())
	add_child(_sauvage)
	_sauvage.aller_vers(float(_regle("sauvages", "point_rencontre", 0.4)) * _village(), float(_regle("sauvages", "vitesse_pixels_seconde", 70)))
	_phase_sauvage = PhaseSauvage.APPROCHE


func _suivre_sauvage(delta: float) -> void:
	if _sauvage == null:
		return
	match _phase_sauvage:
		PhaseSauvage.APPROCHE:
			if _sauvage.est_arrivee():
				_phase_sauvage = PhaseSauvage.SUSPENSE
				_minuteur_sauvage = float(_regle("sauvages", "suspense_secondes", 1.6))
				# L'équipe l'entoure et saute : c'est elle qui l'attrape, sans rien lancer.
				for v: CreatureJeu in _visuels.values():
					if absf(v.position.x - _sauvage.position.x) < 320.0:
						v.sauter()
		PhaseSauvage.SUSPENSE:
			_minuteur_sauvage -= delta
			if _minuteur_sauvage <= 0.0:
				var x: float = _sauvage.position.x
				if partie.tenter_capture(_sauvage_donnees):
					_effet("coeurs", x, 1.8)
					_liberer_sauvage()
				else:
					_effet("fuite", x, 1.2)
					_phase_sauvage = PhaseSauvage.FUITE
					_sauvage.aller_vers(_largeur + CreatureJeu.DEMI_LARGEUR * 2.0, float(_regle("sauvages", "vitesse_pixels_seconde", 70)) * 2.5)
		PhaseSauvage.FUITE:
			if _sauvage.est_arrivee():
				_liberer_sauvage()


func _liberer_sauvage() -> void:
	_sauvage.queue_free()
	_sauvage = null
	_phase_sauvage = PhaseSauvage.AUCUNE


# --- Coups de pouce ----------------------------------------------------------------------------------------

func _sur_caresse(uid: int) -> void:
	if not _delai_passe("c%d" % uid):
		return
	var gain: Dictionary = partie.coup_de_pouce(uid)
	var v: CreatureJeu = _visuels.get(uid)
	if v != null and not gain.is_empty():
		if affichage.heros.has(uid):
			_effets.append({"genre": "caresse", "uid": uid, "age": 0.0, "duree": 1.0})
		else:
			_effet("coeur", v.position.x, 1.0)
		if float(gain["quantite"]) >= 1.0:
			_effet("gain", v.position.x, 1.4, "+%d" % int(gain["quantite"]), _couleur_ressource(str(gain["ressource"])))


func _unhandled_input(evenement: InputEvent) -> void:
	var clic := evenement as InputEventMouseButton
	if not is_visible_in_tree() or get_parent()._masquee or clic == null or not clic.pressed or clic.button_index != MOUSE_BUTTON_LEFT:
		return
	if affichage.clic(clic.position):
		get_viewport().set_input_as_handled()
		return
	if not village_visible or (compacte and not Bande.cadre_jeu(_largeur).has_point(clic.position)):
		return
	# Les compteurs peuvent quitter l'aplomb du poste pour laisser passer l'alerte.
	var cadres := cadres_stocks()
	if cadre_alerte(cadres).has_point(clic.position):
		get_viewport().set_input_as_handled()
		return
	var postes := partie.postes()
	for i: int in cadres.size():
		if cadres[i].has_point(clic.position):
			_recolter_poste(postes[i])
			return
	if compacte and (clic.position.y < 18 or (_sauvage != null and _sauvage.visible and _sauvage.contient(clic.position))):
		get_viewport().set_input_as_handled()
		return
	for v: CreatureJeu in _visuels.values():
		if v.is_visible_in_tree() and not affichage.heros.has(v.uid) and v.contient(clic.position):
			return  # la bande donne le coup de pouce à la créature
	var demi: float = _demi_poste()
	for poste: Dictionary in postes:
		if absf(clic.position.x - centre_du_poste(poste.id)) <= demi:
			_recolter_poste(poste)
			return
	if (cadre_couveuse().has_point(clic.position) if compacte else absf(clic.position.x - centre_couveuse()) <= _demi_couveuse()):
		get_viewport().set_input_as_handled()
		if _delai_passe("couveuse") and partie.rechauffer_oeuf():
			_effet("coeur", centre_couveuse(), 1.0)


func _recolter_poste(poste: Dictionary) -> void:
	get_viewport().set_input_as_handled()
	if _delai_passe("p" + poste.id):
		var quantite := partie.recolter_poste(poste.id)
		if quantite >= 1.0:
			_effet("gain", centre_du_poste(poste.id), 1.4, "+%d" % int(quantite), _couleur_ressource(poste.ressource))


func _delai_passe(cle: String) -> bool:
	var maintenant: int = Time.get_ticks_msec()
	var attente: int = int(float(_regle("coup_de_pouce", "attente_secondes", 4)) * 1000.0)
	if _derniers_coups.has(cle) and maintenant - int(_derniers_coups[cle]) < attente:
		return false
	_derniers_coups[cle] = maintenant
	return true


# --- Mode démo et retour après une absence -----------------------------------------------------------------

## Démo : temps accéléré, une équipe variée, un œuf presque prêt, une créature presque évoluée, une sauvage
## qui arrive vite. Tout vient de equilibrage.json (demo) ; rien n'est enregistré.
func _preparer_demo() -> void:
	partie.demonstration = true
	var regles: Dictionary = partie.reglages.get("demo", {})
	facteur_temps = float(regles.get("facteur_temps", 60))
	partie.hasard.seed = int(regles.get("graine", 1))
	partie.nouvelle()
	partie.creatures.clear()
	partie.aventuriers.clear()
	for espece: Variant in regles.get("especes", []):
		partie.ajouter_creature(str(espece), 1 + partie.hasard.randi_range(0, 4), 0, "depart")
	for nom: String in (regles.get("ressources", {}) as Dictionary):
		partie.ressources[nom] = float(regles["ressources"][nom])
	var presque: String = str(regles.get("niveau_presque_evolue", ""))
	for creature: Dictionary in partie.creatures:
		if creature["espece"] == presque:
			var evolution_a: int = int(_regle("niveaux", "niveau_evolution", 10))
			creature["niveau"] = evolution_a - 1
			creature["xp"] = partie.xp_pour_niveau(evolution_a - 1) - 2.0
			break
	partie._equipe_initiale()
	partie.aventure.secondes_par_coup = maxi(1, roundi(partie.aventure.secondes_demo_par_coup * facteur_temps))
	var duree: float = float(_regle("couveuse", "duree_heures", 3)) * 3600.0
	partie.oeuf = {"espece": "tricopaga", "avancement": duree * float(regles.get("oeuf_avancement", 0.9)), "duree": duree}
	partie.prochain_sauvage = float(regles.get("premier_sauvage_secondes_reelles", 6)) * facteur_temps
	print("Taskbar Mon — mode démo : temps x%d, rien n'est enregistré." % int(facteur_temps))


## Retour après une absence : les gains du temps hors ligne s'affichent au-dessus des postes.
func _montrer_bilan(bilan: Dictionary) -> void:
	print("Taskbar Mon — absence rattrapée : %d min, %d naissance(s)." % [int(float(bilan["secondes"]) / 60.0), int(bilan["naissances"])])
	var gains: Dictionary = bilan.get("gains", {})
	for poste: Dictionary in partie.postes():
		var quantite: float = float(gains.get(poste["ressource"], 0.0))
		if quantite >= 1.0:
			_effets.append({"genre": "gain_poste", "poste": poste["id"], "x": 0.0, "age": 0.0, "duree": 6.0,
				"texte": "+%d" % int(quantite), "couleur": _couleur_ressource(str(poste["ressource"]))})


# --- Dessin ------------------------------------------------------------------------------------------------

func _effet(genre: String, x: float, duree: float, texte: String = "", couleur: Color = Color.WHITE) -> void:
	_effets.append({"genre": genre, "x": x, "age": 0.0, "duree": duree, "texte": texte, "couleur": couleur})


func _couleur_ressource(ressource: String) -> Color:
	return COULEURS_RESSOURCES.get(ressource, Color.WHITE)


func _draw() -> void:
	if partie == null or not village_visible or _largeur <= 0.0:
		return
	var echelle: float = minf(1.0, _demi_poste() / 74.0)
	for poste: Dictionary in partie.postes():
		var id: String = poste["id"]
		var centre: float = centre_du_poste(id)
		draw_set_transform(Vector2(centre, _sol()) * (1.0 - echelle), 0.0, Vector2.ONE * echelle)
		match id:
			"mine":
				_peindre_mine(centre)
			"ferme":
				_peindre_ferme(centre)
			"atelier":
				_peindre_atelier(centre)
			"cuisine":
				_peindre_cuisine(centre)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_peindre_couveuse(centre_couveuse())


## Le cœur d'un aventurier suit sa rangée, sous le niveau et à côté du visage.
## Le dessiner dans Aventure évite de le laisser dans le village au changement de vue.
func _peindre_caresses() -> void:
	for effet: Dictionary in _effets:
		if effet.genre != "caresse" or not affichage.heros.has(effet.uid):
			continue
		var v: CreatureJeu = affichage.heros[effet.uid]
		var t: float = effet.age / effet.duree
		var x := v.position.x - affichage.position.x - (10.0 if compacte else 13.0)
		var y := (24.0 if compacte else 29.0) - 3.0 * t
		_coeur(Vector2(x, y), 5.0, 1.0 - t * t, affichage)


func _peindre_dessus() -> void:
	if partie == null or not village_visible or _largeur <= 0.0:
		return
	for effet: Dictionary in _effets:
		if effet.genre != "caresse" and (not compacte or effet.genre != "gain_poste"):
			_peindre_effet(effet)
	var cadres := cadres_stocks()
	var postes := partie.postes()
	for i: int in cadres.size():
		var poste: Dictionary = postes[i]
		_peindre_compteur(cadres[i], poste.ressource, _stock(poste))
	if _alerte_visible():
		_peindre_bulle_sauvage(cadre_alerte(cadres).get_center())
	elif not cadres.is_empty() and not partie.aventuriers.is_empty() and partie.aventuriers.size() == partie.creatures.size():
		var texte := Langues.texte("BANDE_ABSENTS", [partie.aventuriers.size()])
		var taille := 11 if compacte else 14
		var largeur := POLICE_BANDE.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x + 14
		var centre := 16 + _village() * 0.5 if compacte else (centre_du_poste("atelier") + centre_du_poste("cuisine")) * 0.5
		if largeur < _village():
			var y := 18 if compacte else 23
			Lisse.rect(_dessus, Rect2(centre - largeur / 2, y, largeur, taille + 6), CONTOUR, 8)
			_dessus.draw_string(POLICE_BANDE, Vector2(centre - largeur / 2, y + taille + 1), texte,
				HORIZONTAL_ALIGNMENT_CENTER, largeur, taille, Color.WHITE)


## Compteur brillant d'une ressource : pastille de couleur et nombre, dans un cadre aux coins ronds.
func _peindre_compteur(cadre: Rect2, ressource: String, texte: String) -> void:
	var police: Font = ThemeDB.fallback_font
	Lisse.rect(_dessus, cadre.grow(1.0), Color(CONTOUR, 0.85), 5.0)
	Lisse.rect(_dessus, cadre, Color("fff7ea"), 4.0)
	Lisse.rect(_dessus, Rect2(cadre.position + Vector2(2.0, 1.0), Vector2(cadre.size.x - 4.0, 4.0)), Color(1.0, 1.0, 1.0, 0.7), 2.0)
	var couleur: Color = _couleur_ressource(ressource)
	var centre := cadre.position + Vector2(7.0, 7.5)
	Lisse.cercle(_dessus, centre, 5.0, couleur.darkened(0.35))
	Lisse.cercle(_dessus, centre, 3.8, couleur)
	Lisse.cercle(_dessus, centre - Vector2(1.2, 1.3), 1.3, Color(1, 1, 1, 0.8))
	var largeur := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var facteur := minf(1.0, (cadre.size.x - 16.0) / largeur)
	_dessus.draw_set_transform(cadre.position + Vector2(14, 12), 0.0, Vector2(facteur, 1.0))
	_dessus.draw_string(police, Vector2.ZERO, texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, CONTOUR)
	_dessus.draw_set_transform_matrix(Transform2D.IDENTITY)


func _peindre_mine(c: float) -> void:
	var sol: float = _sol()
	var roche := PackedVector2Array([Vector2(c - 70, sol), Vector2(c - 62, sol - 22), Vector2(c - 44, sol - 36),
		Vector2(c - 22, sol - 40), Vector2(c - 2, sol - 30), Vector2(c + 8, sol - 14), Vector2(c + 14, sol)])
	Lisse.polygone(self, roche, Color("8d7b6c"))
	Lisse.polyligne(self, roche, Color("5b4a40"), 2.0)
	Lisse.polygone(self, PackedVector2Array([Vector2(c - 56, sol - 24), Vector2(c - 40, sol - 34),
		Vector2(c - 24, sol - 36), Vector2(c - 34, sol - 26)]), Color("a8978a"))
	# Entrée de galerie, étayée de bois.
	var galerie := PackedVector2Array()
	for i: int in 21:
		var a: float = PI + PI * float(i) / 20.0
		galerie.append(Vector2(c - 30 + cos(a) * 12.0, sol + sin(a) * 18.0))
	Lisse.polygone(self, galerie, Color("2b2230"))
	Lisse.ligne(self, Vector2(c - 43, sol), Vector2(c - 43, sol - 18), Color("a0683d"), 3.0)
	Lisse.ligne(self, Vector2(c - 17, sol), Vector2(c - 17, sol - 18), Color("a0683d"), 3.0)
	Lisse.ligne(self, Vector2(c - 46, sol - 18), Vector2(c - 14, sol - 18), Color("a0683d"), 3.0)
	for gemme: Vector3 in [Vector3(-56, -14, 0), Vector3(-6, -22, 1), Vector3(-24, -32, 0)]:
		var p := Vector2(c + gemme.x, sol + gemme.y)
		var teinte: Color = Color("7fc8f0") if gemme.z == 0 else Color("ffd34d")
		Lisse.polygone(self, PackedVector2Array([p + Vector2(0, -4), p + Vector2(3, 0), p + Vector2(0, 4), p + Vector2(-3, 0)]), teinte)
	# Wagonnet plein.
	var wagonnet := Rect2(c + 28, sol - 14, 26, 10)
	Lisse.rect(self, wagonnet, Color("6d7b8a"), 2.5)
	Lisse.cadre(self, wagonnet, CONTOUR, 1.5, 2.5)
	for i: int in 4:
		Lisse.cercle(self, Vector2(c + 33 + i * 6, sol - 15), 3.2, Color("7fc8f0") if i % 2 == 0 else Color("b7a99c"))
	Lisse.cercle(self, Vector2(c + 33, sol - 2), 3.0, CONTOUR)
	Lisse.cercle(self, Vector2(c + 49, sol - 2), 3.0, CONTOUR)


func _peindre_ferme(c: float) -> void:
	var sol: float = _sol()
	for i: int in 3:
		var x0: float = c - 64 + i * 44
		Lisse.rect(self, Rect2(x0, sol - 6, 38, 7), Color("8a5a3c"), 3.0)
		Lisse.rect(self, Rect2(x0 + 2, sol - 6, 34, 2), Color("a8744f"), 1.0)
		for j: int in 3:
			var x: float = x0 + 7 + j * 12
			var balance: float = sin(_temps * 1.6 + i + j) * 1.5
			if (i + j) % 3 == 0:
				Lisse.cercle(self, Vector2(x, sol - 9), 3.4, Color("f28c28"))
			Lisse.ligne(self, Vector2(x, sol - 6), Vector2(x + balance, sol - 16), Color("4f9e3a"), 2.0)
			Lisse.cercle(self, Vector2(x - 3 + balance, sol - 15), 3.0, Color("6cc24a"))
			Lisse.cercle(self, Vector2(x + 3 + balance, sol - 16), 3.0, Color("8fd16a"))
	# Petit épouvantail mignon.
	Lisse.ligne(self, Vector2(c + 66, sol), Vector2(c + 66, sol - 30), Color("a0683d"), 2.5)
	Lisse.ligne(self, Vector2(c + 58, sol - 22), Vector2(c + 74, sol - 22), Color("a0683d"), 2.5)
	Lisse.cercle(self, Vector2(c + 66, sol - 32), 5.0, Color("f6e6c8"))
	Lisse.rect(self, Rect2(c + 59, sol - 39, 14, 3), Color("e9c46a"), 1.5)


func _peindre_atelier(c: float) -> void:
	var sol: float = _sol()
	# Établi.
	var etabli := Rect2(c - 62, sol - 22, 62, 6)
	Lisse.rect(self, etabli, Color("b07a4a"), 2.0)
	Lisse.cadre(self, etabli, CONTOUR, 1.5, 2.0)
	Lisse.rect(self, Rect2(c - 58, sol - 16, 4, 16), Color("8a5a3c"), 1.0)
	Lisse.rect(self, Rect2(c - 8, sol - 16, 4, 16), Color("8a5a3c"), 1.0)
	# Engrenage qui tourne.
	var centre := Vector2(c - 40, sol - 32)
	var dents := PackedVector2Array()
	for i: int in 16:
		var a: float = TAU * float(i) / 16.0 + _temps * 0.8
		dents.append(centre + Vector2(cos(a), sin(a)) * (9.0 if i % 2 == 0 else 7.0))
	Lisse.polygone(self, dents, Color("9aa7b5"))
	Lisse.cercle(self, centre, 3.0, Color("5b6570"))
	Lisse.rect(self, Rect2(c - 24, sol - 30, 14, 8), Color("f2a541"), 2.0)
	# Enclume.
	Lisse.polygone(self, PackedVector2Array([Vector2(c + 24, sol - 16), Vector2(c + 60, sol - 16), Vector2(c + 54, sol - 10),
		Vector2(c + 48, sol - 10), Vector2(c + 50, sol), Vector2(c + 32, sol), Vector2(c + 34, sol - 10), Vector2(c + 28, sol - 10)]), Color("5b6570"))
	Lisse.ligne(self, Vector2(c + 24, sol - 16), Vector2(c + 60, sol - 16), Color("9aa7b5"), 2.0)


func _peindre_cuisine(c: float) -> void:
	var sol: float = _sol()
	# Feu sous la marmite.
	for i: int in 3:
		var haut: float = 9.0 + sin(_temps * 7.0 + i * 1.7) * 3.0
		var x: float = c - 40 + i * 8
		Lisse.polygone(self, PackedVector2Array([Vector2(x - 5, sol), Vector2(x, sol - haut), Vector2(x + 5, sol)]), Color("f28c28"))
		Lisse.polygone(self, PackedVector2Array([Vector2(x - 2.5, sol), Vector2(x, sol - haut * 0.55), Vector2(x + 2.5, sol)]), Color("ffd34d"))
	var marmite := Rect2(c - 50, sol - 30, 36, 20)
	Lisse.rect(self, marmite.grow(1.5), CONTOUR, 4.5)
	Lisse.rect(self, marmite, Color("c9504c"), 3.0)
	Lisse.rect(self, Rect2(c - 53, sol - 32, 42, 4), Color("e06a5f"), 2.0)
	# Vapeur qui monte.
	for i: int in 3:
		var age: float = fmod(_temps * 0.6 + i / 3.0, 1.0)
		Lisse.cercle(self, Vector2(c - 32 + sin(age * 6.0 + i) * 4.0, sol - 34 - age * 18.0), 3.0 + age * 3.0, Color(1, 1, 1, 0.55 * (1.0 - age)))
	# Comptoir et brioches.
	var comptoir := Rect2(c + 6, sol - 14, 54, 14)
	Lisse.rect(self, comptoir, Color("f6e6c8"), 2.0)
	Lisse.cadre(self, comptoir, CONTOUR, 1.5, 2.0)
	for i: int in 3:
		Lisse.cercle(self, Vector2(c + 16 + i * 17, sol - 18), 5.5, Color("f7f2e8"))
		Lisse.cercle(self, Vector2(c + 16 + i * 17, sol - 21), 1.8, Color("f29bb2"))


func _peindre_couveuse(c: float) -> void:
	var sol: float = _sol()
	var echelle := cadre_couveuse().size.x / (2.0 * RAYON_COUVEUSE)
	var base := Transform2D(0.0, Vector2.ONE * echelle, 0.0, Vector2(c, sol) * (1.0 - echelle))
	draw_set_transform_matrix(base)
	# Socle douillet.
	var socle := Rect2(c - 26, sol - 8, 52, 8)
	Lisse.rect(self, socle, Color("e9a6c0"), 3.0)
	Lisse.cadre(self, socle, CONTOUR, 1.5, 3.0)
	var avancement: float = partie.avancement_oeuf()
	if avancement >= 0.0:
		var espece: Dictionary = partie.especes.get(partie.oeuf["espece"], {})
		var tache: Color = Apparence.de(str(espece.get("id", "")), str(espece.get("metier", "")))["accent"]
		# Plus il est près d'éclore, plus il tremble.
		var tremble: float = sin(_temps * 18.0) * (0.25 * maxf(0.0, avancement - 0.75) / 0.25)
		draw_set_transform_matrix(base * Transform2D(tremble, Vector2(c, sol - 8)))
		dessiner_oeuf(self, tache)
		draw_set_transform_matrix(base)
	# Cloche de verre et anneau d'avancement doré.
	var cloche := PackedVector2Array()
	for i: int in 33:
		var a: float = PI + PI * float(i) / 32.0
		cloche.append(Vector2(c + cos(a) * 22.0, sol - 8 + sin(a) * 40.0))
	Lisse.polygone(self, cloche, Color(0.75, 0.9, 1.0, 0.25))
	Lisse.polyligne(self, cloche, Color(0.55, 0.75, 0.95, 0.9), 2.0)
	Lisse.ligne(self, Vector2(c - 12, sol - 40), Vector2(c - 16, sol - 26), Color(1, 1, 1, 0.8), 2.0)
	if avancement >= 0.0:
		Lisse.arc(self, Vector2(c, sol - 8), 25.0, PI, PI + PI * avancement, Color("ffc93c"), 3.0)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## Même coquille sur la bande et à la nurserie, origine au bas de l'œuf.
static func dessiner_oeuf(cible: CanvasItem, tache: Color) -> void:
	var oeuf := PackedVector2Array()
	for i: int in 32:
		var a: float = TAU * float(i) / 32.0
		var p := Vector2(cos(a) * 11.0, sin(a) * 14.0)
		if p.y < 0.0:
			p.x *= 0.86
		oeuf.append(p + Vector2(0, -14))
	Lisse.polygone(cible, oeuf, Color("fff7ea"))
	Lisse.polyligne(cible, oeuf, CONTOUR, 1.5, true)
	Lisse.cercle(cible, Vector2(-4, -18), 3.0, tache)
	Lisse.cercle(cible, Vector2(5, -10), 2.5, tache)
	Lisse.cercle(cible, Vector2(3, -23), 1.8, tache)


func _peindre_bulle_sauvage(p: Vector2) -> void:
	Lisse.cercle(_dessus, p, 7.0, CONTOUR)
	Lisse.cercle(_dessus, p, 5.8, Color("fff7ea"))
	var texte: String = "!" if _phase_sauvage == PhaseSauvage.APPROCHE else "?"
	_dessus.draw_string(ThemeDB.fallback_font, p + Vector2(-2.5, 4.0), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("e0483c"))


func _peindre_effet(effet: Dictionary) -> void:
	var t: float = float(effet["age"]) / float(effet["duree"])
	var x: float = float(effet["x"])
	match str(effet["genre"]):
		"gain", "gain_poste":
			if effet["genre"] == "gain_poste":
				x = centre_du_poste(str(effet["poste"]))
			var p := Vector2(x - 8.0, 38.0 - t * 8.0 if compacte else 30.0 - t * 18.0)
			var couleur: Color = effet["couleur"]
			_dessus.draw_string_outline(ThemeDB.fallback_font, p, str(effet["texte"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(CONTOUR, 1.0 - t))
			_dessus.draw_string(ThemeDB.fallback_font, p, str(effet["texte"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(couleur, 1.0 - t))
		"coeur":
			_coeur(Vector2(x, 27.0 - t * 4.0 if compacte else 18.0 - t * 12.0), 5.0, 1.0 - t, _dessus)
		"coeurs":
			for i: int in 5:
				var dx: float = (i - 2) * 11.0 + sin(t * 6.0 + i) * 3.0
				_coeur(Vector2(x + dx, 30.0 - t * 26.0 - absf(i - 2) * 3.0), 5.0 + (i % 2), 1.0 - t * t, _dessus)
		"fuite":
			for i: int in 4:
				Lisse.cercle(_dessus, Vector2(x - 8.0 - i * 9.0 - t * 20.0, _sol() - 4.0 - i * 2.0), 4.0 + t * 4.0, Color(0.85, 0.8, 0.75, 0.7 * (1.0 - t)))
		"eclosion":
			for i: int in 6:
				var a: float = -PI * float(i) / 5.0
				var p: Vector2 = Vector2(x, _sol() - 22.0) + Vector2(cos(a), sin(a)) * (6.0 + t * 26.0)
				Lisse.polygone(_dessus, PackedVector2Array([p + Vector2(-3, 0), p + Vector2(0, -4), p + Vector2(3, 0)]), Color(1.0, 0.97, 0.9, 1.0 - t))
			Lisse.cercle(_dessus, Vector2(x, _sol() - 22.0), 6.0 + t * 20.0, Color(1.0, 0.95, 0.6, 0.45 * (1.0 - t)))
		"evolution":
			Lisse.arc(_dessus, Vector2(x, _sol() - 22.0), 8.0 + t * 26.0, 0.0, TAU, Color(1, 1, 1, 1.0 - t), 3.0, 32)
			Lisse.arc(_dessus, Vector2(x, _sol() - 22.0), 4.0 + t * 16.0, 0.0, TAU, Color(1.0, 0.9, 0.4, 1.0 - t), 2.0)


## Un cœur d'un seul contour (courbe classique du cœur) : rien ne se recouvre, il s'efface sans foncer nulle part.
func _coeur(p: Vector2, r: float, alpha: float, calque: Node2D) -> void:
	var points := PackedVector2Array()
	for i: int in 28:
		var a: float = TAU * float(i) / 28.0
		var haut: float = 13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)
		points.append(p + Vector2(16.0 * pow(sin(a), 3.0), -haut) * (r / 16.0) + Vector2(0.0, 0.2 * r))
	Lisse.polygone(calque, points, Color(1.0, 0.42, 0.6, alpha))


func _regle(section: String, cle: String, defaut: Variant) -> Variant:
	return (partie.reglages.get(section, {}) as Dictionary).get(cle, defaut)
