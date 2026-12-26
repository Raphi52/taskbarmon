## La boucle de jeu sur la bande : fait tourner la partie (scripts/jeu/partie.gd) et la montre.
##
## Postes de travail (mine, ferme, atelier, cuisine) et couveuse sont peints le long de la bande ; chaque créature
## au travail y est une scripts/jeu/creature_jeu.gd (dans le nœud Creatures de la bande, qui gère ses clics).
## Une sauvage traverse la bande, l'équipe saute autour d'elle, puis cœurs (attrapée) ou fuite.
## Clics, jamais obligatoires : caresse d'une créature, récolte d'un poste, œuf réchauffé.
## Sauvegarde du profil actif à chaque action du panneau et naissance de la nurserie,
## toutes les N secondes et à la fermeture. Rattrapage limité à 8 h, sans rares ni sauvages.
## Mode démo (« -- --demo », lancer.ps1 -Demo) : temps accéléré, état de démonstration, rien n'est enregistré.
extends Node2D

signal etat_sauvegarde_change
signal eclosion_resolue(rare: bool)

const Style := preload("res://scripts/interface/style.gd")
const Bande := preload("res://scripts/bande.gd")
const Service := preload("res://scripts/en_ligne/service_en_ligne.gd")
const Session := preload("res://scripts/session.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const Collection := preload("res://scripts/interface/collection.gd")
const AffichageAventure := preload("res://scripts/jeu/affichage_aventure.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const CreatureJeu := preload("res://scripts/jeu/creature_jeu.gd")
const Cosmetiques := preload("res://scripts/jeu/cosmetiques.gd")
const DecorationVillage := preload("res://scripts/jeu/decoration_village.gd")
## Toute forme passe par le dessin lissé : jamais de bord en escalier (AGENTS.md, Style).
const Lisse := preload("res://scripts/dessin_lisse.gd")
## Croisement des barres : les équipes-fantômes des amis traversent la bande (scripts/croisement/croisement.gd).
const SceneCroisement := preload("res://scenes/croisement/croisement.tscn")
const Croisement := preload("res://scripts/croisement/croisement.gd")

## Réglage de projet qui déplace la sauvegarde : le banc de tests le pose, la partie du joueur n'est jamais touchée.
const REGLAGE_SAUVEGARDE := "taskbar_mon/sauvegarde"
const SAUVEGARDE := "user://sauvegarde.json"
const CONTOUR := Bande.ENCRE
const RAYON_COUVEUSE := 28.0 # socle de 52 px, contour compris
const PLACE_ALERTE := 18.0
const HAUTEUR_BANDEAU := 19.0
## Une vigoureuse s'annonce en toutes lettres à son arrivée. Ses étoiles, elles, la suivent jusqu'au bout.
const DUREE_ALERTE_VIGUEUR := 2.8
const MARGE_POSTE := 2.0
const PAS_GROUPE := 0.5
const COULEURS_RESSOURCES := {"minerai": Style.METIERS.mine, "recolte": Style.METIERS.ferme,
	"outils": Style.METIERS.atelier, "plats": Style.METIERS.cuisine}

const ETOILE: PackedVector2Array = [Vector2(0, -3.6), Vector2(1.1, -1.1), Vector2(3.6, 0), Vector2(1.1, 1.1),
	Vector2(0, 3.6), Vector2(-1.1, 1.1), Vector2(-3.6, 0), Vector2(-1.1, -1.1)]

enum PhaseSauvage { AUCUNE, APPROCHE, SUSPENSE, FUITE }

@export var chemin_creatures: NodePath = ^"../Creatures"

var partie: Partie = null
## Reçu de cette session uniquement. Les stocks continueront à évoluer après le chargement.
var bilan_retour := {}
var affichage: AffichageAventure
var demo: bool = OS.get_cmdline_user_args().has("--demo")
## Le temps du jeu passe `facteur_temps` fois plus vite que l'horloge (1 hors démo).
var facteur_temps: float = 1.0
var chemin_sauvegarde: String = SAUVEGARDE
## Le carnet appartient au profil, même après la sortie de l'interface de l'arbre.
var collection: Collection
var profil_suspendu := false
var _echec_partie := false
var echec_sauvegarde: bool:
	get:
		return _echec_partie or collection.en_attente
var _sortie_preparee := false

var _creatures: Node2D = null
var _visuels: Dictionary = {}
var _occupants: Dictionary = {}
var _largeur: float = 0.0
var compacte := false
var village_visible := true
var _illustrations: Dictionary[String, Texture2D] = {}
@onready var _verger := DecorationVillage.new()
var _attente_sauvegarde: float = 0.0
var _sauvage: CreatureJeu = null
var _sauvage_donnees: Dictionary = {}
var _phase_sauvage: PhaseSauvage = PhaseSauvage.AUCUNE
var _minuteur_sauvage: float = 0.0
var _alerte_vigueur := 0.0
## Effets passagers : {genre, x, y, age, duree, texte, couleur}.
var _effets: Array[Dictionary] = []
## Dernier coup de pouce par créature, poste ou couveuse (millisecondes) : un délai entre deux gains.
var _derniers_coups: Dictionary = {}
var _temps: float = 0.0
var _service: Service
var _chemin_local: String
var _compte: String
var _derniere_victoire := 0
var _tirage := {}
## Calque au-dessus des créatures : compteurs, bulle de la sauvage, effets (jamais cachés par une créature).
# fix-ok: peints par _draw de ce nœud, ils passaient SOUS les créatures (nœud Creatures dessiné après) : le casque
# du stade 2 cachait le compteur de la mine sur le film du mode démo du 2026-12-02 (images de 16 à 28 s).
var _dessus: Node2D = null
var croisement: Croisement = null


func _ready() -> void:
	add_to_group(Bande.GROUPE_ZONES)
	material = Bande.encrage()
	add_child(_verger)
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
	_chemin_local = str(ProjectSettings.get_setting(REGLAGE_SAUVEGARDE, SAUVEGARDE))
	if _service == null:
		_service = get_node_or_null(^"/root/ServiceEnLigne") as Service
	if not demo and _service != null:
		_service.accepter_profil = _changer_profil
		_service.inventaire_lu.connect(_inventaire)
		_service.inventaire_indisponible.connect(_inventaire)
		_service.inventaire_en_verification.connect(_inventaire)
		_service.tirage_boss_termine.connect(_sur_tirage)
		_service.tirage_confirme.connect(_sur_tirage_eclosion)
		_compte = _service.compte_progression()
	_ouvrir_partie()


func _ouvrir_partie() -> void:
	# Le chemin appartient à cette partie, y compris si Steam change pendant la fermeture.
	chemin_sauvegarde = Session.chemin_profil(_chemin_local, _compte)
	collection = Collection.new()
	partie = Partie.new()
	partie.succes.especes_obtenues = collection.obtenues
	partie.succes.rares_obtenus = collection.rares
	collection.changee.connect(partie.relever_succes)
	affichage = AffichageAventure.new()
	affichage.name = "Aventure"
	affichage.partie = partie
	affichage.z_index = 4
	affichage.draw.connect(_peindre_caresses)
	add_child(affichage)
	affichage.placer(_largeur)
	if demo:
		_preparer_demo()
	else:
		var bilan: Dictionary = partie.charger(chemin_sauvegarde, Time.get_unix_time_from_system())
		if bilan.is_empty():
			partie.nouvelle()
			partie.onglets.debuter()
		else:
			# Ne pas rejouer une naissance si le jeu s'arrête dès la reprise.
			if bilan.naissances > 0:
				enregistrer()
			_montrer_bilan(bilan)
	# Ne pas monter les visuels intermédiaires de la migration, de l'absence ou de la démo.
	_derniere_victoire = partie.aventure.id_rencontre - 1
	partie.victoire_boss.connect(_sur_victoire)
	_inventaire()
	partie.creature_ajoutee.connect(_sur_creature_ajoutee)
	partie.postes_changes.connect(_synchroniser)
	partie.propriete_changee.connect(_actualiser_apparences)
	partie.evolution.connect(_sur_evolution)
	partie.niveau_gagne.connect(_sur_niveau_gagne)
	partie.sauvage_apparue.connect(_sur_sauvage_apparue)
	partie.succes_gagnes.connect(_envoyer_succes)
	_attente_sauvegarde = _periode_sauvegarde()
	_synchroniser()
	affichage.suivre_coup(0.0)
	croisement = SceneCroisement.instantiate() as Croisement
	partie.en_duel = croisement.retient
	add_child(croisement)
	croisement.ligne_des_stocks_changee.connect(_adapter_hauteur_village)
	croisement.passage_fini.connect(_adapter_hauteur_village)
	croisement.brancher(self, null if partie.version_future else _service, _largeur, affichage.position.x)


## Une coupure garde la partie ouverte. Seule une nouvelle identité vérifiée la remplace.
## Recréer aussi les vues qui conservent une référence à la partie ou des UID propres à celle-ci.
func _changer_profil() -> bool:
	var suivant := _service.compte_progression()
	if suivant.is_empty() or _sortie_preparee:
		return false
	if suivant == _compte:
		_suspendre_profil(false)
		return true
	if not _sauver_avant_depart():
		_suspendre_profil(true)
		return false
	partie.victoire_boss.disconnect(_sur_victoire)
	partie.creature_ajoutee.disconnect(_sur_creature_ajoutee)
	partie.postes_changes.disconnect(_synchroniser)
	partie.propriete_changee.disconnect(_actualiser_apparences)
	partie.evolution.disconnect(_sur_evolution)
	partie.niveau_gagne.disconnect(_sur_niveau_gagne)
	partie.sauvage_apparue.disconnect(_sur_sauvage_apparue)
	partie.succes_gagnes.disconnect(_envoyer_succes)
	partie.en_duel = Callable()
	var bande := get_parent() as Bande
	var interface := bande.get_node("Interface")
	var scene_interface := load(interface.scene_file_path) as PackedScene
	interface.free()
	_suspendre_profil(false)
	croisement.free()
	affichage.free()
	for visuel: CreatureJeu in _visuels.values():
		visuel.free()
	_visuels.clear()
	if _sauvage != null:
		_sauvage.free()
	_sauvage_donnees = {}
	_phase_sauvage = PhaseSauvage.AUCUNE
	_minuteur_sauvage = 0.0
	_alerte_vigueur = 0.0
	_derniers_coups.clear()
	_effets.clear()
	_tirage = {}
	bilan_retour = {}
	_echec_partie = false
	_compte = suivant
	_ouvrir_partie()
	bande.add_child(scene_interface.instantiate())
	bande.replacer(true)
	return true


## Seule la branche Bande s'arrête (simulation, croisement, créatures et entrées).
## Le service, frère de la bande, continue à vérifier l'identité et à réessayer.
func _suspendre_profil(suspendu: bool) -> void:
	if profil_suspendu == suspendu:
		return
	profil_suspendu = suspendu
	get_parent().process_mode = PROCESS_MODE_DISABLED if suspendu else PROCESS_MODE_INHERIT
	etat_sauvegarde_change.emit()


func _process(delta: float) -> void:
	if _sortie_preparee:
		return
	_temps += delta
	var incubation := not partie.reproduction.oeuf.is_empty()
	partie.avancer(delta * facteur_temps, true)
	# Une capture pendant avancer() réorganise aussi les visuels. Mesurer le
	# coup une seule fois après la simulation, jamais lors de ces redessins.
	affichage.suivre_coup(delta)
	if compacte:
		_actualiser_visibilite()
	affichage.animer(delta)
	_suivre_sauvage(delta)
	for effet: Dictionary in _effets:
		effet["age"] = float(effet["age"]) + delta
	var vivants: Array[Dictionary] = []
	for effet: Dictionary in _effets:
		if float(effet["age"]) < float(effet["duree"]):
			vivants.append(effet)
	_effets = vivants
	if not demo and not partie.sans_ecriture():
		_attente_sauvegarde -= delta
		if _attente_sauvegarde <= 0.0:
			_attente_sauvegarde = _periode_sauvegarde()
			var enregistre := enregistrer()
			# Classement Steam (score d'équipe) : le service décide s'il envoie (mode Steam, score monté, période).
			if enregistre and _compte_actif():
				_service.envoyer_score_equipe(partie.creatures)
				_envoyer_succes()
		elif incubation and partie.reproduction.oeuf.is_empty():
			# La simulation de cette image est complète. Le score reste périodique.
			enregistrer()
	queue_redraw()
	_dessus.queue_redraw()


func _exit_tree() -> void:
	# La fermeture Windows aboutit aussi ici. Deux écritures remplaceraient
	# le secours par la partie qu'on vient tout juste d'enregistrer.
	if _sortie_preparee or demo or partie == null:
		return
	var protege := partie.sans_ecriture()
	if not enregistrer() and (not protege or collection.en_attente):
		push_warning("Fermeture sans avoir pu enregistrer tout le profil.")


func _sauver_avant_depart() -> bool:
	# Réessayer d'abord le carnet. Ne pas faire tourner le secours de la
	# partie à chaque vérification si seul collection.json est bloqué.
	if collection.en_attente and not collection.enregistrer():
		return false
	return partie.sans_ecriture() or enregistrer()


func preparer_sortie() -> bool:
	if _sortie_preparee:
		return true
	_sortie_preparee = _sauver_avant_depart()
	if _sortie_preparee:
		croisement.set_process(false)
	return _sortie_preparee


## Écrit la partie (rien en démo, rien avant que la partie soit chargée).
func enregistrer() -> bool:
	if partie == null or demo or _sortie_preparee:
		return false
	# À la fermeture Windows, tenter les deux fichiers indépendamment.
	var carnet_ok := not collection.en_attente or collection.enregistrer()
	if partie.sans_ecriture():
		return false
	var echec := not partie.sauvegarder(chemin_sauvegarde, Time.get_unix_time_from_system())
	if _echec_partie != echec:
		_echec_partie = echec
		etat_sauvegarde_change.emit()
	return carnet_ok and not echec


func _periode_sauvegarde() -> float:
	return float((partie.reglages.get("temps", {}) as Dictionary).get("sauvegarde_auto_secondes", 30))


# --- Disposition le long de la bande ---------------------------------------------------------------------

func _sur_place_changee(taille: Vector2i) -> void:
	_largeur = float(taille.x)
	compacte = taille.y != Bande.HAUTEUR
	var vue: String = get_parent().get_node("Interface").reglages.vue if compacte else "grand"
	village_visible = vue != "aventure"
	if not village_visible:
		_illustrations.clear()
	_placer_verger()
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


func _placer_verger() -> void:
	_verger.visible = compacte and village_visible
	if not _verger.visible:
		return
	var centres: Dictionary[String, float] = {}
	for poste: Dictionary in partie.postes():
		centres[poste.id] = centre_du_poste(poste.id)
	_verger.placer(Bande.cadre_jeu(_largeur), centres, _demi_poste(), Vector2(centre_couveuse(), _sol()), _occupants)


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
	affichage.alerte_vigoureuse = affichage.alerte and _sauvage_vigoureuse()
	affichage.annonce_vigueur = affichage.alerte and _alerte_vigueur > 0.0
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
		return _village() / (2 * partie.postes().size()) - MARGE_POSTE
	return minf(float(partie.reglages.get("demi_largeur_poste", 72)), _village() * 0.089)


## Réserver le même espace à l'outil et à la zone cliquable, même aux deux
## extrémités de la marche. Les 12 % restants permettent de continuer à bouger.
static func _rayon_travail(demi_place: float) -> float:
	return minf(CreatureJeu.DEMI_LARGEUR, demi_place * 0.88)


func _redimensionner(v: CreatureJeu, poste: String) -> void:
	var occupants: Array = _occupants.get(poste, [])
	var maximum: float = CreatureJeu.ECHELLE_STADE2 if v.stade == 2 else 1.0
	if compacte:
		if _retenue(v.uid):
			return
		v.position.y = _sol()
		# Laisser un pixel pour l'encrage sous le filet des stocks au sommet du pas.
		var hauteur_pas := CreatureJeu.HAUTEUR_IMAGE * 1.08 + CreatureJeu.HAUTEUR_REBOND
		if occupants.size() >= DecorationVillage.SEUIL_GROUPE:
			# Les portraits occupent tout le parvis. La marge de clic de l'outil
			# reste dans le poste et creature_sous départage les voisins au plus proche.
			var parvis := _demi_poste()
			var demi := parvis / occupants.size()
			v.position.y += DecorationVillage.appui(parvis, occupants.size(), occupants.find(v.uid)).y
			var portrait := 2.0 * _rayon_travail(demi) / CreatureJeu.HAUTEUR_IMAGE
			var clic := (demi + MARGE_POSTE - PAS_GROUPE) / CreatureJeu.DEMI_LARGEUR
			var saut := (v.position.y - HAUTEUR_BANDEAU) / (hauteur_pas + 10.0)
			v.scale = Vector2.ONE * minf(portrait, minf(clic, saut))
			return
		maximum = 0.58 if v.sauvage else (_sol() - HAUTEUR_BANDEAU) / hauteur_pas
	elif croisement != null and croisement.bandeau.deux_lignes:
		maximum = minf(maximum, (_sol() - 2.0 * HAUTEUR_BANDEAU) / CreatureJeu.HAUTEUR_IMAGE)
	var demi_place := _demi_poste()
	if not occupants.is_empty():
		demi_place = (demi_place - _place_batiment(occupants.size()) * 0.5) / occupants.size()
		if compacte or occupants.size() > 1:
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


## En miniature, les résidents passent devant le bas de la façade. Garder son
## entrée récoltable même quand plusieurs Mons partagent le premier plan.
func _place_batiment(nombre: int) -> float:
	if compacte:
		return DecorationVillage.place_entree(_demi_poste(), nombre)
	return minf(42.0, 2.0 * _demi_poste() / (nombre + 1))


## Le poste se partage entre ses occupants. Même sur 640 px, chacun garde une petite
## zone de marche, sinon une créature née à la couveuse y reste faute de destination.
func zone_du_poste(poste_id: String, uid: int = 0) -> Vector2:
	var centre: float = centre_du_poste(poste_id)
	var demi: float = _demi_poste()
	var occupants: Array = _occupants.get(poste_id, [])
	var rang: int = occupants.find(uid)
	if rang >= 0:
		if compacte and occupants.size() >= DecorationVillage.SEUIL_GROUPE:
			centre += DecorationVillage.appui(demi, occupants.size(), rang).x
			var pas := minf(PAS_GROUPE, demi / occupants.size() * 0.08)
			return Vector2(centre - pas, centre + pas)
		var retrait := _place_batiment(occupants.size()) * 0.5
		centre += retrait * DecorationVillage.cote_ouvrier(poste_id) if compacte else retrait
		demi -= retrait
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
	var chiffres := Bande.police().get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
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
				if Bande.police().get_string_size(bilan, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x <= _demi_poste() * 2 - 16:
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


func _sauvage_vigoureuse() -> bool:
	return _sauvage != null and _sauvage_donnees.get("vigoureuse", false)


## L'annonce marche devant la vigoureuse qui entre, sous les compteurs, sans jamais la couvrir. Vide quand un ami passe : il a sa propre ligne.
func cadre_vigueur() -> Rect2:
	if _alerte_vigueur <= 0.0 or not village_visible or not _alerte_visible() or message_visible() \
			or (croisement != null and croisement.bandeau.deux_lignes):
		return Rect2()
	var taille := 11 if compacte else 14
	var largeur := Bande.police().get_string_size(Langues.texte("SAUVAGE_ALERTE"), HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x + 14
	var gauche := Bande.cadre_jeu(_largeur).position.x + 2 if compacte else 2.0
	var devant := _sauvage.position.x + CreatureJeu.HAUTEUR_IMAGE * 0.5 * _sauvage.scale.x + 5
	var x := clampf(devant, gauche, maxf(gauche, fin_postes() - largeur))
	return Rect2(x, 18 if compacte else 20, largeur, taille + 6)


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
		var annonce := cadre_vigueur()
		if annonce.has_area():
			zones.append(Vector2(annonce.position.x - 1, annonce.end.x + 1))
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
	_placer_verger()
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


func _actualiser_apparences(steam: Partie.ProprieteSteam) -> void:
	for c: Dictionary in partie.creatures:
		var v: CreatureJeu = _visuels.get(c.uid)
		if v != null and not v.montre(steam.portrait(c)):
			var taille := v.scale
			_habiller(v, c)
			v.scale = taille


func _habiller(visuel: CreatureJeu, creature: Dictionary) -> void:
	var dessin := partie.steam.portrait(creature)
	var fiche: Dictionary = partie.especes[creature.espece]
	visuel.configurer(fiche, dessin, decalage_teinte(fiche, dessin.variante))


func _creer_visuel(creature: Dictionary) -> CreatureJeu:
	var visuel: CreatureJeu = CreatureJeu.new()
	visuel.material = Bande.encrage()
	_habiller(visuel, creature)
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
			if origine == "eclosion" and partie.prendre_eclosion(creature.uid):
				_sur_eclosion(creature)
			depart = centre_couveuse()
			# La nurserie peut livrer un bébé alors que la couveuse contient encore son œuf.
			if origine == "reproduction" and not partie.oeuf.is_empty() and v != null:
				depart = cadre_couveuse().position.x - CreatureJeu.DEMI_LARGEUR * v.scale.x - 1.0
			_effet("eclosion", depart, 1.4)
		"capture":
			depart = _sauvage.position.x if _sauvage != null else -1.0
		"boss", "combinaison":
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
	_habiller(v, creature)
	if not affichage.heros.has(v.uid):
		_redimensionner(v, creature.poste)
	_effet("evolution", v.position.x, 1.6)


func _sur_niveau_gagne(creature: Dictionary) -> void:
	if compacte and affichage.heros.has(creature.uid):
		return # Les XP de l'aventure ont leur propre emplacement.
	var v: CreatureJeu = _visuels.get(int(creature["uid"]))
	if v != null:
		_effet("gain", v.position.x, 1.2, "+1", Style.JAUNE)


func _compte_actif() -> bool:
	return not _compte.is_empty() and not _sortie_preparee and not partie.sans_ecriture() \
		and _service.compte_progression() == _compte


## Le service écarte de lui-même l'app de test, un autre compte et ce que Steam a déjà enregistré.
func _envoyer_succes() -> void:
	if _compte_actif():
		_service.envoyer_succes(partie.succes.acquis.keys(), _compte)


func _sur_eclosion(mon: Dictionary) -> void:
	# Sauver l'œuf consommé et le Mon avant tout appel. La demande vit seulement
	# dans cette session et ne retarde ni le travail ni la prochaine couvée.
	if not enregistrer() or not _compte_actif() or partie.steam.compte != _compte or not partie.steam.fiable:
		return
	if _service.demander_tirage_espece(mon.espece, true):
		_tirage = {"espece": mon.espece, "compte": _compte, "bebe": mon}


func eclosion_en_attente(uid: int) -> bool:
	return _tirage.has("bebe") and _tirage.bebe.uid == uid


func _sur_tirage_eclosion(espece: String, succes: bool, objet: Dictionary) -> void:
	if not _tirage.has("bebe") or _tirage.espece != espece:
		return
	var demande := _tirage
	_tirage = {}
	var bebe: Dictionary = demande.bebe
	var rare: bool = succes and not objet.is_empty() and _compte_actif() and demande.compte == partie.steam.compte \
		and partie.steam.habiller_naissance(partie, bebe, objet)
	if rare:
		enregistrer()
		affichage.reveler(espece, objet.variante, false, bebe.uid, objet.objet)
	eclosion_resolue.emit(rare)


func _inventaire(_objets: Array[Dictionary] = []) -> void:
	if _compte.is_empty() or _sortie_preparee or partie.version_future:
		return
	# Une identité absente doit suspendre les droits, sans remplacer le propriétaire de la partie.
	var courant := _service.compte_progression()
	if not courant.is_empty() and courant != _compte:
		return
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
			var rare := partie.ajouter_rare(espece, variante)
			affichage.reveler(espece, variante, true, rare.uid)
		return
	if not _compte.is_empty() and not partie.sans_ecriture() and not _sortie_preparee:
		_inventaire()
	if not enregistrer():
		return
	if _compte_actif() and partie.steam.compte == _compte \
			and partie.aventure.tirage_rare_permis(gain) and _service.demander_tirage_boss(espece, true):
		_tirage = {"espece": espece, "compte": partie.steam.compte}


## L'annonce ne crée aucun Mon. Même si l'aventure a déjà changé de niveau,
## on montre le boss de la demande, jamais l'adversaire courant.
func _sur_tirage(espece: String, succes: bool, objet: Dictionary) -> void:
	if _tirage.is_empty() or _tirage.has("bebe") or _tirage.espece != espece or not _compte_actif():
		return
	var demande := _tirage
	_tirage = {}
	if succes and objet.get("espece") == espece and demande.compte == _service.etat_inventaire().compte:
		affichage.reveler(espece, objet.variante, false, 0, objet.objet)


func service_inventaire() -> Service:
	return null if demo or partie.sans_ecriture() else _service


# --- Sauvages --------------------------------------------------------------------------------------------

func _sur_sauvage_apparue(donnees: Dictionary) -> void:
	if _sauvage != null or _largeur <= 0.0:
		return  # une sauvage traverse déjà : celle-ci passe sans être vue
	_sauvage_donnees = donnees
	_alerte_vigueur = DUREE_ALERTE_VIGUEUR if donnees.get("vigoureuse", false) else 0.0
	_sauvage = CreatureJeu.new()
	_sauvage.material = Bande.encrage()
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
	_alerte_vigueur = maxf(0.0, _alerte_vigueur - delta)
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
	if compacte:
		if clic.position.y < 18 or (_sauvage != null and _sauvage.visible and _sauvage.contient(clic.position)):
			get_viewport().set_input_as_handled()
			return
		# Même hauteur que la caresse de la bande : le toit au-dessus reste récoltable.
		if get_parent().get_node("Interface").creature_sous(clic.position) != null:
			return
	else:
		for v: CreatureJeu in _visuels.values():
			if v.is_visible_in_tree() and not affichage.heros.has(v.uid) and v.contient(clic.position):
				return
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
	var attente: int = int(float(_regle("coup_de_pouce", "attente_secondes", 60)) * 1000.0)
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
	partie.onglets.debuter()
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
			partie.competences.automatique(creature)
			creature["xp"] = partie.xp_pour_niveau(evolution_a - 1) - 2.0
			break
	partie.preparer_aventure_demo(facteur_temps)
	var duree: float = float(_regle("couveuse", "duree_heures", 3)) * 3600.0
	partie.oeuf = {"espece": "tricopaga", "avancement": duree * float(regles.get("oeuf_avancement", 0.9)), "duree": duree}
	partie.prochain_sauvage = float(regles.get("premier_sauvage_secondes_reelles", 6)) * facteur_temps
	print("Taskbar Mon — mode démo : temps x%d, rien n'est enregistré." % int(facteur_temps))


## Le seul calcul est celui de Partie.charger. Conserver aussi les plafonds atteints au retour,
## avant qu'un achat ou une récolte en jeu ne modifie les stocks.
func _montrer_bilan(bilan: Dictionary) -> void:
	if bilan.secondes <= 0.0:
		return
	bilan_retour = bilan
	var pleins: Array[String] = []
	for ressource: String in partie.ressources:
		if partie.ressources[ressource] >= partie.plafond_ressource(ressource):
			pleins.append(ressource)
	bilan_retour["pleins"] = pleins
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


## Garder ces textures entre deux dessins, uniquement tant que le village est affiché.
func _illustration(id: String) -> Texture2D:
	if partie.village.niveaux.has(id):
		id = DecorationVillage.nom_facade(id, partie.village.niveaux[id])
	if not _illustrations.has(id):
		_illustrations[id] = Cosmetiques.image(id) if Cosmetiques.objets().has(id) \
			else DecorationVillage.image(id) if id.begins_with("facade-") else Style.illustration(id)
	return _illustrations[id]


func _draw() -> void:
	if partie == null or not village_visible or _largeur <= 0.0:
		return
	if compacte:
		for id: String in _verger.facades:
			draw_texture_rect(_illustration(id), _verger.facades[id], false)
	else:
		# Les postes du grand format gardent leurs fenêtres transparentes.
		var demi := _demi_poste()
		for poste: Dictionary in partie.postes():
			var centre := centre_du_poste(poste.id)
			var nombre: int = _occupants.get(poste.id, []).size()
			var cote := _place_batiment(nombre)
			if nombre:
				centre -= demi - cote * 0.5
			draw_texture_rect(_illustration(poste.id), Rect2(centre - cote * 0.5, _sol() - cote, cote, cote), false)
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
	if _sauvage_vigoureuse() and _sauvage.visible:
		_peindre_vigueur()
	if _alerte_visible():
		_peindre_bulle_sauvage(cadre_alerte(cadres).get_center())
	elif not cadres.is_empty() and not partie.aventuriers.is_empty() and partie.aventuriers.size() == partie.creatures.size():
		var texte := Langues.texte("BANDE_ABSENTS", [partie.aventuriers.size()])
		var taille := 11 if compacte else 14
		var largeur := Bande.police().get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x + 14
		var centre := 16 + _village() * 0.5 if compacte else (centre_du_poste("atelier") + centre_du_poste("cuisine")) * 0.5
		if largeur < _village():
			_etiquette(Rect2(centre - largeur / 2, 18 if compacte else 23, largeur, taille + 6), texte)


func _etiquette(cadre: Rect2, texte: String, fond := Style.BLANC) -> void:
	var taille := int(cadre.size.y) - 6
	Bande.carte(_dessus, cadre, fond)
	_dessus.draw_string(Bande.police(), cadre.position + Vector2(0, taille + 1), texte,
		HORIZONTAL_ALIGNMENT_CENTER, cadre.size.x, taille, CONTOUR)


## Trois étoiles jaunes tournent autour de la vigoureuse, et son nom de trait s'affiche à l'arrivée.
func _peindre_vigueur() -> void:
	var rayon := CreatureJeu.HAUTEUR_IMAGE * _sauvage.scale.y * 0.5
	var centre := _sauvage.position - Vector2(0, rayon)
	for i: int in 3:
		var angle := _temps * 2.2 + TAU * i / 3.0
		_dessus.draw_set_transform(centre + Vector2(cos(angle) * rayon, sin(angle) * rayon * 0.8), angle, Vector2.ONE)
		Lisse.polyligne(_dessus, ETOILE, CONTOUR, 2.4, true)
		Lisse.polygone(_dessus, ETOILE, Style.JAUNE)
	_dessus.draw_set_transform_matrix(Transform2D.IDENTITY)
	var cadre := cadre_vigueur()
	if cadre.has_area():
		_etiquette(cadre, Langues.texte("SAUVAGE_ALERTE"), Style.JAUNE)


## Compteur d'une ressource : la couleur de son métier et le nombre, sur une petite carte blanche.
func _peindre_compteur(cadre: Rect2, ressource: String, texte: String) -> void:
	var police := Bande.police()
	Bande.carte(_dessus, cadre.grow(1.0))
	var couleur: Color = _couleur_ressource(ressource)
	var centre := cadre.position + Vector2(7.0, 7.5)
	Lisse.cercle(_dessus, centre, 4.6, couleur)
	Lisse.cercle(_dessus, centre - Vector2(1.3, 1.4), 1.3, Color(Style.BLANC, 0.8))
	var largeur := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var facteur := minf(1.0, (cadre.size.x - 16.0) / largeur)
	_dessus.draw_set_transform(cadre.position + Vector2(14, 12), 0.0, Vector2(facteur, 1.0))
	_dessus.draw_string(police, Vector2.ZERO, texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, CONTOUR)
	_dessus.draw_set_transform_matrix(Transform2D.IDENTITY)


## Un seul socle sur la bande pour les deux places : il porte l'œuf le plus avancé, doré ou non.
func socle_couveuse() -> String:
	return Cosmetiques.de_place(Cosmetiques.COUVEUSE) if partie.steam.cosmetiques.couveuse_posee() else "socle"


## L'œuf montré sur la bande, au motif du métier de son Mon.
func _coquille() -> Texture2D:
	var metier := partie.metier_oeuf()
	var cle := "oeuf-" + metier
	if not _illustrations.has(cle):
		_illustrations[cle] = Style.oeuf(metier)
	return _illustrations[cle]


func _peindre_couveuse(c: float) -> void:
	var cadre := cadre_couveuse()
	var avancement := partie.avancement_oeuf()
	var largeur := cadre.size.x
	var pied := Vector2(c, _sol())
	var nid := _illustration(socle_couveuse())
	var haut := largeur * nid.get_height() / nid.get_width()
	draw_texture_rect(nid, Rect2(pied - Vector2(largeur * 0.5, haut - largeur * 0.04), Vector2(largeur, haut)), false)
	if avancement < 0:
		return
	# La coquille s'agite à l'approche de l'éclosion. Le socle vide ne montre jamais d'œuf.
	var tremble := sin(_temps * 18.0) * maxf(0.0, avancement - 0.75)
	var cote := largeur * 0.79
	draw_set_transform(pied - Vector2(0, largeur * 0.11), tremble)
	draw_texture_rect(_coquille(), Rect2(-cote * 0.5, -cote, cote, cote), false)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var jauge := Rect2(cadre.position.x + 2, pied.y - 3, largeur - 4, 5)
	Lisse.rect(self, jauge.grow(1), Style.BLANC, 3.5)
	Lisse.rect(self, jauge, Style.RAIL_BARRE, 2.5)
	var charge := jauge
	charge.size.x *= clampf(avancement, 0.0, 1.0)
	if charge.size.x > 0:
		Lisse.rect(self, charge, Style.METIERS.cuisine, 2.5)


func _peindre_bulle_sauvage(p: Vector2) -> void:
	Lisse.cercle(_dessus, p, 7.0, Style.BLANC)
	Lisse.cercle(_dessus, p, 5.8, Style.JAUNE if _sauvage_vigoureuse() else Style.RAIL)
	var texte: String = "!" if _phase_sauvage == PhaseSauvage.APPROCHE else "?"
	_dessus.draw_string(Bande.police(), p + Vector2(-6, 4.0), texte, HORIZONTAL_ALIGNMENT_CENTER, 12, 11,
		CONTOUR if _sauvage_vigoureuse() else Style.BLANC)


func _peindre_effet(effet: Dictionary) -> void:
	var t: float = float(effet["age"]) / float(effet["duree"])
	var x: float = float(effet["x"])
	match str(effet["genre"]):
		"gain", "gain_poste":
			if effet["genre"] == "gain_poste":
				x = centre_du_poste(str(effet["poste"]))
			var p := Vector2(x - 8.0, 38.0 - t * 8.0 if compacte else 30.0 - t * 18.0)
			var couleur: Color = effet["couleur"]
			_dessus.draw_string_outline(Bande.police(), p, str(effet["texte"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 5, Color(CONTOUR, 1.0 - t))
			_dessus.draw_string(Bande.police(), p, str(effet["texte"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(couleur, 1.0 - t))
		"coeur":
			_coeur(Vector2(x, 27.0 - t * 4.0 if compacte else 18.0 - t * 12.0), 5.0, 1.0 - t, _dessus)
		"coeurs":
			for i: int in 5:
				var dx: float = (i - 2) * 11.0 + sin(t * 6.0 + i) * 3.0
				_coeur(Vector2(x + dx, 30.0 - t * 26.0 - absf(i - 2) * 3.0), 5.0 + (i % 2), 1.0 - t * t, _dessus)
		"fuite":
			for i: int in 4:
				Lisse.cercle(_dessus, Vector2(x - 8.0 - i * 9.0 - t * 20.0, _sol() - 4.0 - i * 2.0), 4.0 + t * 4.0, Color(Style.BLANC, 0.8 * (1.0 - t)))
		"eclosion":
			for i: int in 6:
				var a: float = -PI * float(i) / 5.0
				var p: Vector2 = Vector2(x, _sol() - 22.0) + Vector2(cos(a), sin(a)) * (6.0 + t * 26.0)
				Lisse.polygone(_dessus, PackedVector2Array([p + Vector2(-3, 0), p + Vector2(0, -4), p + Vector2(3, 0)]), Color(1.0, 0.97, 0.9, 1.0 - t))
			Lisse.cercle(_dessus, Vector2(x, _sol() - 22.0), 6.0 + t * 20.0, Color(Style.JAUNE, 0.45 * (1.0 - t)))
		"evolution":
			Lisse.arc(_dessus, Vector2(x, _sol() - 22.0), 8.0 + t * 26.0, 0.0, TAU, Color(1, 1, 1, 1.0 - t), 3.0, 32)
			Lisse.arc(_dessus, Vector2(x, _sol() - 22.0), 4.0 + t * 16.0, 0.0, TAU, Color(Style.JAUNE, 1.0 - t), 2.0)


## Un cœur d'un seul contour (courbe classique du cœur) : rien ne se recouvre, il s'efface sans foncer nulle part.
func _coeur(p: Vector2, r: float, alpha: float, calque: Node2D) -> void:
	var points := PackedVector2Array()
	for i: int in 28:
		var a: float = TAU * float(i) / 28.0
		var haut: float = 13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)
		points.append(p + Vector2(16.0 * pow(sin(a), 3.0), -haut) * (r / 16.0) + Vector2(0.0, 0.2 * r))
	Lisse.polygone(calque, points, Color(Style.DANGER, alpha))


func _regle(section: String, cle: String, defaut: Variant) -> Variant:
	return (partie.reglages.get(section, {}) as Dictionary).get(cle, defaut)
