## Croisement des barres sur la bande (AGENTS.md, Différence 3 ; sans serveur à soi) : de temps en temps, l'équipe-
## fantôme d'un ami (ou d'un rival proche au classement) entre par la droite, les meilleures créatures du joueur
## viennent à sa rencontre, un duel automatique
## se joue (scripts/croisement/duel.gd), le résultat s'affiche et donne une petite récompense, puis le classement des
## amis ; enfin les fantômes repartent par la gauche (ils traversent la bande) et l'équipe retourne au travail.
##
## Tout ce qui vient d'ailleurs passe par ServiceEnLigne : demander_fantomes (équipes des amis et classement des amis,
## ou les exemples de donnees/croisement.json sans Steam et en démo) et publier_equipe_fantome (l'équipe du joueur).
## Chaque passage frappe aussi le boss de la semaine (scripts/croisement/boss_semaine.gd, Partie.boss_semaine) : la part
## du joueur part avec son équipe, celle des amis revient avec la leur, et les paliers atteints se créditent tout seuls.
## Le classement est aussi accessible par un clic droit sur la patte.
## Monté par scripts/jeu/jeu.gd (brancher, placer) ; le temps avance par avancer(), que les tests appellent eux-mêmes.
## Hors de la région de la fenêtre rien n'est dessiné : intervalles_clic() donne tout ce qui est visible.
extends Node2D

## Une équipe-fantôme entre sur la bande : {nom, score, equipe}, plus rival = true pour un inconnu.
signal passage_commence(ami: Dictionary)
## Le duel est joué (scripts/croisement/duel.gd) et la récompense donnée ({ressource: quantité}).
signal duel_joue(resultat: Dictionary, recompense: Dictionary)
## Les fantômes ont quitté la bande.
signal passage_fini
## La hauteur laissée aux créatures change seulement quand les compteurs changent de ligne.
signal ligne_des_stocks_changee

const Bande := preload("res://scripts/bande.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const CreatureJeu := preload("res://scripts/jeu/creature_jeu.gd")
const EquipeFantome := preload("res://scripts/croisement/equipe_fantome.gd")
const Duel := preload("res://scripts/croisement/duel.gd")
## Toute forme passe par le dessin lissé : jamais de bord en escalier (AGENTS.md, Style).
const Lisse := preload("res://scripts/dessin_lisse.gd")

const CHEMIN_REGLAGES := "res://donnees/croisement.json"
const CONTOUR := Color("3b2a3a")
const CREME := Color("fff7ea")
const OR := Color("ffc93c")
## Les fantômes : un voile clair et bleuté, mignon, jamais inquiétant (AGENTS.md, Ton).
const VOILE_FANTOME := Color(0.8, 0.9, 1.0, 0.78)
const VOILE_KO := Color(0.8, 0.9, 1.0, 0.35)
const COULEUR_JOUEUR := Color("6cc24a")
const COULEUR_FANTOME := Color("7fb4f0")
## Un rival proche se reconnaît à son étiquette, et à cette couleur au lieu du bleu des amis.
const COULEUR_RIVAL := Color("ff9d5c")
const FOND_RIVAL := Color("ffe0c7")
## Au-delà, une équipe qui n'arrive pas (bande masquée, créature rappelée) n'empêche pas le duel (secondes).
const ARRIVEE_MAX := 25.0
## Distance maximale entre le VS et l'extrémité de chaque barre de vie.
const BORD_BARRE := 72.0
const BORD_MIN := 36.0
const MARGE := 4.0
const ECART_SCORE := 8.0
const ENTETE_SCORE := 24.0
## Durée du classement demandé par le joueur (secondes).
const CLASSEMENT_AU_CLIC := 6.0
const LIGNES_CLASSEMENT := 5
## Textes du croisement : traductions/interface.csv, comme toute l'interface (clés CROISEMENT_*).
const Langues := preload("res://scripts/interface/langues.gd")
const Village := preload("res://scripts/interface/village.gd")

enum Phase { ATTENTE, ARRIVEE, DUEL, RESULTAT, DEPART }

## Le dessin et les zones visibles de la fenêtre partagent les mêmes mesures.
class Bandeau:
	var passage := Rect2()
	var scores := Rect2()
	var nom := ""
	var bord := BORD_BARRE
	var lignes: Array[Dictionary] = []
	var deux_lignes := false
	## « Monde » devant des rangs mondiaux ; vide pour un classement entre amis.
	var portee := ""
	var entete := ENTETE_SCORE

	func limites() -> Vector2:
		if not scores.has_area():
			return Vector2(passage.position.x, passage.end.x)
		return Vector2(passage.position.x if passage.has_area() else scores.position.x, scores.end.x)


var reglages: Dictionary = {}
var phase: Phase = Phase.ATTENTE
## Secondes de jeu ouvert avant le prochain passage.
var prochain_passage: float = 0.0
## Dernières réponses du service : équipes-fantômes des amis et classement des amis.
var fantomes: Array[Dictionary] = []
var classement: Array[Dictionary] = []
## Le passage en cours : l'ami, le duel joué et sa récompense.
var ami: Dictionary = {}
var resultat: Dictionary = {}
var _equipe_du_duel: Array[Dictionary] = []
var recompense: Dictionary = {}
## Dégâts faits au boss de la semaine par le dernier passage (les deux équipes ensemble).
var coup_boss: int = 0
var demo: bool = false
## Les fantômes sur la bande, dans l'ordre de leur équipe.
var visuels: Array[CreatureJeu] = []
var bandeau := Bandeau.new()

var _jeu: Node = null
var _partie: Partie = null
var _service: Node = null
var _largeur: float = 0.0
var _compacte := false
var _fin_village: float = 0.0
var _pas: float = 0.0
var _hasard: RandomNumberGenerator = RandomNumberGenerator.new()
var _suivant: int = 0
var _minuteur: float = 0.0
var _manches_montrees: int = 0
## Les créatures du joueur qui se battent (dictionnaires de la partie, ordre du duel) et la vitesse de chacune.
var _champions: Array[Dictionary] = []
var _vitesses: Dictionary = {}
var _attente_amis: float = 0.0
var _attente_publication: float = 0.0
var _classement_au_clic: float = 0.0
## Éclats des coups du duel : {x, age}.
var _chocs: Array[Dictionary] = []
var _couleurs: Dictionary = {}
var _dessus: Node2D = null


func _ready() -> void:
	add_to_group(Bande.GROUPE_ZONES)
	_dessus = Node2D.new()
	_dessus.name = "Dessus"
	_dessus.z_index = 3
	_dessus.draw.connect(_peindre_dessus)
	add_child(_dessus)


## Branche le croisement sur le jeu (scripts/jeu/jeu.gd : partie, demo, visuel, zone_du_poste) et le service en ligne.
func brancher(jeu: Node, service: Node, largeur: float, fin_village: float = 0.0) -> void:
	_jeu = jeu
	_partie = jeu.get("partie") as Partie
	demo = bool(jeu.get("demo"))
	_service = service
	placer(largeur, fin_village)
	reglages = Partie.lire_json(CHEMIN_REGLAGES)
	_couleurs = (jeu.get_script() as Script).get_script_constant_map().get("COULEURS_RESSOURCES", {})
	if demo:
		_hasard.seed = int((_partie.reglages.get("demo", {}) as Dictionary).get("graine", 1))
	else:
		_hasard.randomize()
	if _service != null:
		_service.connect("fantomes_recus", _sur_fantomes_recus)
		_service.connect("classement_amis_recu", _sur_classement_recu)
	programmer(true)
	_rafraichir_amis()
	_publier()


## La bande a changé de taille.
func placer(largeur: float, fin_village: float = 0.0) -> void:
	_largeur = largeur
	_compacte = _jeu != null and _jeu.compacte
	_dessus.z_index = 6 if _compacte else 3
	for visiteur: CreatureJeu in visuels:
		visiteur.position.y = 44 if _compacte else Bande.SOL
	_fin_village = fin_village if fin_village > 0 else largeur
	if phase in [Phase.ARRIVEE, Phase.DUEL, Phase.RESULTAT]:
		_disposer_equipes(false)
	_actualiser_visiteurs()
	_actualiser_bandeau()


func _process(delta: float) -> void:
	avancer(delta)


## Fait avancer le croisement de `delta` secondes réelles (jeu ouvert).
func avancer(delta: float) -> void:
	if _partie == null:
		return
	_classement_au_clic = maxf(0.0, _classement_au_clic - delta)
	_attente_amis -= delta
	if _attente_amis <= 0.0:
		_rafraichir_amis()
	_attente_publication -= delta
	if _attente_publication <= 0.0:
		_publier()
	for choc: Dictionary in _chocs:
		choc["age"] = float(choc["age"]) + delta
	_chocs = _chocs.filter(func(choc: Dictionary) -> bool: return float(choc["age"]) < 0.5)
	match phase:
		Phase.ATTENTE:
			prochain_passage -= delta
			if prochain_passage <= 0.0 and not commencer_passage():
				programmer(false)
		Phase.ARRIVEE:
			_minuteur -= delta
			if _minuteur <= 0.0 or _tous_arrives():
				_commencer_duel()
		Phase.DUEL:
			_minuteur -= delta
			while phase == Phase.DUEL and _minuteur <= 0.0:
				_montrer_manche()
		Phase.RESULTAT:
			_minuteur -= delta
			if _minuteur <= 0.0:
				_repartir()
		Phase.DEPART:
			if visuels.all(func(v: CreatureJeu) -> bool: return v.est_arrivee()):
				_finir()
	_actualiser_visiteurs()
	if phase != Phase.ATTENTE or _classement_au_clic > 0.0 or bandeau.limites() != Vector2.ZERO:
		_actualiser_bandeau()


## Les visiteurs cachés en Aventure réapparaissent aussi en grand format.
## Le dernier portrait peut finir exactement à la limite du village.
func _actualiser_visiteurs() -> void:
	if visuels.is_empty():
		return
	var fin := _fin_duel()
	for visiteur: CreatureJeu in visuels:
		var bord := visiteur.position.x + CreatureJeu.HAUTEUR_IMAGE * 0.5 * visiteur.scale.x
		visiteur.visible = _jeu.village_visible and (not _compacte or visiteur.position.x > 30) \
			and (bord <= fin or is_equal_approx(bord, fin))


## Prochain passage : tout de suite après le lancement en démo, sinon dans intervalle_min..max minutes de jeu ouvert.
func programmer(premier: bool) -> void:
	var regles: Dictionary = reglages.get("passage", {})
	if demo:
		var regles_demo: Dictionary = reglages.get("demo", {})
		prochain_passage = float(regles_demo.get("premier_fantome_secondes" if premier else "intervalle_secondes", 45))
		return
	prochain_passage = _hasard.randf_range(float(regles.get("intervalle_min_minutes", 30)),
		float(regles.get("intervalle_max_minutes", 60))) * 60.0


## Fait entrer l'équipe-fantôme de l'ami suivant (chacun son tour). Faux sans ami connu (le service n'a rien rendu).
func commencer_passage() -> bool:
	if phase != Phase.ATTENTE or fantomes.is_empty() or _largeur <= 0.0:
		return false
	ami = fantomes[_suivant % fantomes.size()]
	_suivant += 1
	resultat = {}
	recompense = {}
	var equipe: Array = ami.get("equipe", [])
	for i: int in equipe.size():
		var membre: Dictionary = equipe[i]
		var fiche: Dictionary = _partie.especes.get(membre["espece"], {})
		var visuel: CreatureJeu = CreatureJeu.new()
		visuel.sauvage = true  # pas d'outil : un fantôme ne travaille pas ici
		visuel.configurer(fiche, {"uid": 0, "stade": _stade(int(membre["niveau"])), "variante": int(membre["variante"]),
			"accessoires": membre.get("accessoires", {})},
			float(_jeu.call("decalage_teinte", fiche, int(membre["variante"]))))
		visuel.modulate = VOILE_FANTOME
		visuel.z_index = 1
		add_child(visuel)
		visuels.append(visuel)
	# Les meilleures créatures du joueur viennent à sa rencontre (celles qui sont sur la bande, au travail).
	_champions = EquipeFantome.choisir(_partie.creatures)
	_vitesses.clear()
	phase = Phase.ARRIVEE
	_minuteur = ARRIVEE_MAX
	_disposer_equipes(true)
	_actualiser_bandeau()
	passage_commence.emit(ami)
	return true


## Vrai pour une créature du joueur partie à la rencontre de l'équipe-fantôme, jusqu'au départ des fantômes :
## scripts/jeu/jeu.gd ne la rappelle pas à son poste (une naissance réaffecte les postes en plein duel).
func retient(uid: int) -> bool:
	if phase == Phase.ATTENTE or phase == Phase.DEPART:
		return false
	for champion: Dictionary in _champions:
		if int(champion["uid"]) == uid:
			return true
	return false


func _fin_duel() -> float:
	return float(_jeu.call("fin_postes")) if _jeu != null else _fin_village


func point_rencontre() -> float:
	var regles: Dictionary = reglages.get("passage", {})
	var voulu := float(regles.get("point_rencontre", 0.56)) * _largeur
	var fin := _fin_duel()
	var equipe := EquipeFantome.TAILLE_EQUIPE * float(regles.get("ecart_pixels", 34))
	if _compacte:
		return (fin + Bande.POIGNEE + 2) * 0.5
	return minf(voulu, maxf(fin * 0.5, fin - equipe))


## Les deux équipes se font face dans l'espace des postes, sans occuper la couveuse.
func _disposer_equipes(entree: bool) -> void:
	var regles: Dictionary = reglages.get("passage", {})
	var vitesse := float(regles.get("vitesse_pixels_seconde", 85))
	var milieu := point_rencontre()
	var rayon := minf(milieu, _fin_duel() - milieu)
	var places := maxi(visuels.size(), _champions.size())
	_pas = minf(float(regles.get("ecart_pixels", 34)), rayon / maxi(1, places))
	for i: int in visuels.size():
		var visiteur := visuels[i]
		if entree:
			visiteur.position = Vector2(_largeur + CreatureJeu.DEMI_LARGEUR + i * _pas, 44 if _compacte else Bande.SOL)
		var cible := milieu + (i + 0.5) * _pas
		if phase != Phase.ARRIVEE:
			visiteur.position.x = cible
		visiteur.aller_vers(cible, vitesse)
	for i: int in _champions.size():
		var champion := _visuel_champion(i)
		if champion == null:
			continue
		champion.position.y = 44 if _compacte else Bande.SOL
		if entree:
			_vitesses[champion.uid] = champion.vitesse
		var cible := milieu - (i + 0.5) * _pas
		if phase != Phase.ARRIVEE:
			champion.position.x = cible
		champion.aller_vers(cible, vitesse)
	_redimensionner_equipes()


func _redimensionner_equipes() -> void:
	# La taille d'un résident à son poste peut être très différente de sa
	# place dans le duel, surtout après un changement de format.
	var maximum := 0.56 if _compacte else (0.50 if bandeau.deux_lignes else 1.0)
	var taille := Vector2.ONE * minf(_pas / CreatureJeu.HAUTEUR_IMAGE, maximum)
	for visiteur: CreatureJeu in visuels:
		visiteur.scale = taille
	if phase != Phase.DEPART:
		for i: int in _champions.size():
			var champion := _visuel_champion(i)
			if champion != null:
				champion.scale = taille


## Zones visibles pendant le passage ou la consultation du classement.
func intervalles_clic() -> Array[Vector2]:
	var zones: Array[Vector2] = []
	if _largeur <= 0.0:
		return zones
	for visuel: CreatureJeu in visuels:
		if visuel.visible:
			zones.append(visuel.intervalle_clic())
	var limites := _bandeau()
	if limites.y > limites.x:
		zones.append(Vector2(limites.x - 1.0, limites.y + 1.0))
	return zones


func _unhandled_input(evenement: InputEvent) -> void:
	var clic := evenement as InputEventMouseButton
	if not is_visible_in_tree() or _jeu.get_parent()._masquee or clic == null or not clic.pressed or clic.button_index != MOUSE_BUTTON_LEFT:
		return
	if bandeau.passage.has_point(clic.position) or bandeau.scores.has_point(clic.position):
		# Le bandeau est devant les postes et les créatures, même sur une seule ligne.
		get_viewport().set_input_as_handled()


## Montre le classement des amis quelques secondes.
func montrer_classement() -> void:
	_classement_au_clic = CLASSEMENT_AU_CLIC
	_rafraichir_amis()
	_actualiser_bandeau()


## Texte du croisement dans la langue du jeu.
static func texte(cle: String) -> String:
	Langues.charger_traductions()
	return Langues.texte(cle)


# --- Déroulé d'un passage ---------------------------------------------------------------------------------------

func _commencer_duel() -> void:
	_equipe_du_duel = EquipeFantome.resumer(_partie.creatures)
	resultat = Duel.jouer(_equipe_du_duel, ami.get("equipe", []), reglages.get("duel", {}),
		_niveau_evolution())
	phase = Phase.DUEL
	_manches_montrees = 0
	_minuteur = _duree_manche()
	if (resultat["manches"] as Array).is_empty():
		_conclure()


## Une manche de plus à l'écran : les deux créatures qui se battent sautent, un éclat entre elles.
func _montrer_manche() -> void:
	var manches: Array = resultat["manches"]
	var manche: Dictionary = manches[_manches_montrees]
	_manches_montrees += 1
	var fantome: int = int(manche["fantome"])
	if fantome < visuels.size():
		visuels[fantome].sauter()
	var champion: CreatureJeu = _visuel_champion(int(manche["joueur"]))
	if champion != null:
		champion.sauter()
	_chocs.append({"x": point_rencontre(), "age": 0.0})
	# Le fantôme qui ne se bat plus à la manche suivante est tombé (le dernier : si son équipe n'a plus personne).
	var suivant: int = int(manches[_manches_montrees]["fantome"]) if _manches_montrees < manches.size() else -1
	var tombe: bool = suivant != fantome if suivant >= 0 else int(resultat["restants_fantome"]) == 0
	if tombe and fantome < visuels.size():
		visuels[fantome].modulate = VOILE_KO
	if _manches_montrees >= manches.size():
		_conclure()
	else:
		_minuteur += _duree_manche()


## Le duel est fini : la récompense tombe dans la partie, le résultat s'affiche puis le classement des amis.
func _conclure() -> void:
	recompense = Duel.recompense(str(resultat["vainqueur"]), reglages.get("recompenses", {}))
	for ressource: String in recompense:
		recompense[ressource] = _partie.crediter(ressource, recompense[ressource])
	var regles: Dictionary = reglages.get("passage", {})
	phase = Phase.RESULTAT
	_minuteur = float(regles.get("resultat_secondes", 4.0)) + float(regles.get("classement_secondes", 5.0))
	if resultat["vainqueur"] == Duel.VAINQUEUR_JOUEUR:
		for i: int in _champions.size():
			var champion: CreatureJeu = _visuel_champion(i)
			if champion != null:
				champion.sauter()
	print("Croisement : duel contre %s — %s, récompense %s." % [_nom_montre(ami), resultat["vainqueur"], recompense])
	_partie.duels.enregistrer(_nom_montre(ami), _equipe_du_duel, ami.get("equipe", []), _niveau_evolution(),
		resultat, recompense)
	coup_boss = _partie.boss_semaine.frapper(_equipe_du_duel, ami.get("equipe", []), reglages.get("duel", {}),
		_niveau_evolution())
	_donner_paliers()
	duel_joue.emit(resultat, recompense)


## Les paliers du boss de la semaine que le total vient d'atteindre tombent dans la caisse, sans clic.
func _donner_paliers() -> void:
	for palier: Dictionary in _partie.boss_semaine.donner_paliers(_partie.crediter):
		print("Boss de la semaine : palier %d %% atteint, %s." % [palier["pourcent"], palier["gains"]])


## Les fantômes repartent par la gauche ; l'équipe retourne à ses postes.
func _repartir() -> void:
	var vitesse: float = float((reglages.get("passage", {}) as Dictionary).get("vitesse_pixels_seconde", 85))
	for i: int in visuels.size():
		visuels[i].aller_vers(-CreatureJeu.DEMI_LARGEUR * 2.0 - i * 4.0, vitesse)
	for i: int in _champions.size():
		var champion: CreatureJeu = _visuel_champion(i)
		if champion == null:
			continue
		champion.vitesse = float(_vitesses.get(int(_champions[i]["uid"]), champion.vitesse))
		var zone: Vector2 = _jeu.call("zone_du_poste", str(_champions[i]["poste"]), champion.uid)
		champion.rejoindre(zone.x, zone.y)
	phase = Phase.DEPART
	ligne_des_stocks_changee.emit()


func _finir() -> void:
	for visuel: CreatureJeu in visuels:
		visuel.queue_free()
	visuels.clear()
	_champions.clear()
	phase = Phase.ATTENTE
	programmer(false)
	passage_fini.emit()


func _tous_arrives() -> bool:
	for visuel: CreatureJeu in visuels:
		if not visuel.est_arrivee():
			return false
	for i: int in _champions.size():
		var champion: CreatureJeu = _visuel_champion(i)
		if champion != null and not champion.est_arrivee():
			return false
	return true


## Le visuel (sur la bande) du i-ème champion du joueur, ou null s'il se repose.
func _visuel_champion(i: int) -> CreatureJeu:
	if i < 0 or i >= _champions.size() or _jeu == null:
		return null
	return _jeu.call("visuel", int(_champions[i]["uid"])) as CreatureJeu


func _duree_manche() -> float:
	var nombre: int = maxi(1, (resultat.get("manches", []) as Array).size())
	return clampf(float((reglages.get("passage", {}) as Dictionary).get("duel_secondes", 4.0)) / nombre, 0.2, 0.7)


func _niveau_evolution() -> int:
	return int((_partie.reglages.get("niveaux", {}) as Dictionary).get("niveau_evolution", 10))


func _stade(niveau: int) -> int:
	return 2 if niveau >= _niveau_evolution() else 1


# --- Service en ligne ------------------------------------------------------------------------------------------

func _rafraichir_amis() -> void:
	_attente_amis = float((reglages.get("passage", {}) as Dictionary).get("rafraichir_amis_minutes", 15)) * 60.0
	if _service != null and _partie != null:
		_service.call("demander_fantomes", _partie.creatures, _partie.boss_semaine.semaine_courante())


func _publier() -> void:
	_attente_publication = float((reglages.get("passage", {}) as Dictionary).get("publier_minutes", 10)) * 60.0
	if _service != null and _partie != null and not demo:
		_service.call("publier_equipe_fantome", _partie.steam.parees(_partie.creatures),
			_partie.boss_semaine.publication())


func _sur_fantomes_recus(recus: Array[Dictionary]) -> void:
	fantomes = recus
	if _partie != null and _partie.boss_semaine.recevoir(recus):
		_donner_paliers()


func _sur_classement_recu(lignes: Array[Dictionary]) -> void:
	classement = lignes


# --- Dessin ------------------------------------------------------------------------------------------------------

func _peindre_dessus() -> void:
	if _largeur <= 0.0:
		return
	for choc: Dictionary in _chocs:
		if _compacte and not _jeu.village_visible:
			continue
		var hauteur := 10.0 if bandeau.deux_lignes else 22.0
		_peindre_choc(Vector2(float(choc["x"]), Bande.SOL - hauteur), float(choc["age"]) / 0.5)
	var vue := bandeau
	if vue.passage.has_area():
		match phase:
			Phase.ARRIVEE, Phase.DEPART:
				_pastille(vue.passage, FOND_RIVAL if ami.get("rival", false) else Color("e4f0ff"))
				_ecrire(Vector2(vue.passage.position.x + 6.0, 13.0), vue.nom, 10, CONTOUR)
			Phase.DUEL:
				_peindre_duel(vue)
			Phase.RESULTAT:
				_peindre_resultat(vue.passage)
	if vue.scores.has_area():
		_peindre_classement(vue)


## Zone [gauche, droite] du passage et du classement.
func _bandeau() -> Vector2:
	return bandeau.limites()


func _actualiser_bandeau() -> void:
	var decale := bandeau.deux_lignes
	bandeau = _mesurer_bandeau()
	if decale != bandeau.deux_lignes:
		ligne_des_stocks_changee.emit()
		_redimensionner_equipes()
	if _dessus != null:
		_dessus.queue_redraw()


## Utiliser le vide entre stocks et couveuse en priorité. Quand le texte ne tient pas,
## la ligne haute du village lui revient et Jeu décale les quatre stocks ensemble.
func _mesurer_bandeau() -> Bandeau:
	var vue := Bandeau.new()
	if _jeu == null or _fin_village <= 2.0 * MARGE:
		return vue
	var libre: Vector2 = _jeu.call("espace_croisement")
	var disponible := libre.y - libre.x if _compacte else _fin_village - 2.0 * MARGE
	var duree := float((reglages.get("passage", {}) as Dictionary).get("classement_secondes", 5.0))
	var automatique := phase == Phase.RESULTAT and _minuteur <= duree and not classement.is_empty()
	var au_clic := _classement_au_clic > 0.0
	var budget := disponible - (minf(150.0, disponible * 0.46) if au_clic else 0.0)
	var largeur := 0.0
	var centre := point_rencontre()
	match phase:
		Phase.ARRIVEE, Phase.DEPART:
			if not visuels.is_empty() and visuels[0].visible:
				vue.nom = _nom_etiquete(ami, budget - 12.0)
				largeur = _largeur_texte(vue.nom, 10) + 12.0
				centre = visuels[0].position.x
		Phase.DUEL:
			var fixe := 24.0 + _largeur_texte(texte("CROISEMENT_TOI"), 10)
			vue.nom = _nom_etiquete(ami, budget - fixe - 2.0 * BORD_MIN)
			var noms := fixe + _largeur_texte(vue.nom, 10)
			vue.bord = minf(BORD_BARRE, floorf((budget - noms) / 2.0))
			largeur = noms + 2.0 * vue.bord
		Phase.RESULTAT:
			if not automatique:
				largeur = _largeur_resultat()
	if _compacte and au_clic:
		# La page demandée a la priorité sur la ligne de texte, jamais sur le duel lui-même.
		largeur = 0
	var total := largeur
	if automatique or au_clic:
		var part := 1.0 - (_classement_au_clic / CLASSEMENT_AU_CLIC if au_clic else _minuteur / duree)
		if largeur > 0.0:
			total += MARGE
		if not classement.is_empty() and classement[0].get("mondial", false):
			vue.portee = texte("CROISEMENT_MONDE")
			vue.entete += _largeur_texte(vue.portee, 10) + ECART_SCORE
		vue.lignes = _page_classement(disponible - total, part, vue.entete)
		var taille := vue.entete
		for ligne: Dictionary in vue.lignes:
			taille += ligne.largeur + ECART_SCORE
		vue.scores = Rect2(total, 2.0, taille, 15.0)
		total += taille
	if total <= 0.0:
		return vue
	if total > libre.y - libre.x:
		# Même sur deux lignes, préserver la cloche entière tant que le texte tient à sa gauche.
		libre = Vector2(MARGE, maxf(libre.y, MARGE + total))
		vue.deux_lignes = true
	var x := clampf(roundf(centre - total * 0.5), libre.x, libre.y - total)
	if largeur > 0.0:
		vue.passage = Rect2(x, 2.0, largeur, 15.0)
	if vue.scores.has_area():
		vue.scores.position.x += x
	return vue


func _largeur_texte(chaine: String, taille: int) -> float:
	return ThemeDB.fallback_font.get_string_size(chaine, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x


## Une pastille aux coins ronds et au contour foncé, avec un reflet en haut (menus brillants).
func _pastille(cadre: Rect2, fond: Color) -> void:
	Lisse.rect(_dessus, cadre.grow(1.0), Color(CONTOUR, 0.85), 6.0)
	Lisse.rect(_dessus, cadre, fond, 5.0)
	Lisse.rect(_dessus, Rect2(cadre.position + Vector2(3.0, 1.0), Vector2(cadre.size.x - 6.0, 4.0)), Color(1, 1, 1, 0.55), 2.0)


func _ecrire(position_texte: Vector2, chaine: String, taille: int, couleur: Color) -> void:
	_dessus.draw_string(ThemeDB.fallback_font, position_texte, chaine, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, couleur)


func _nom_ajuste(nom: String, place: float) -> String:
	if _largeur_texte(nom, 10) <= place:
		return nom
	while not nom.is_empty() and _largeur_texte(nom + "…", 10) > place:
		nom = nom.left(-1)
	return nom + "…"


## Un nom que Steam ne connaît pas encore est remplacé dans la langue du jeu, jamais laissé vide.
static func _nom_montre(joueur: Dictionary) -> String:
	var nom := str(joueur.get("nom", ""))
	return texte("CROISEMENT_INCONNU") if nom.is_empty() else nom


## Un ami garde son nom seul ; un rival proche est annoncé comme tel, même quand son nom n'a plus la place.
## Sans place pour l'étiquette entière (classement ouvert à côté du résultat, sur 640), la couleur orange suffit.
func _nom_etiquete(joueur: Dictionary, place: float) -> String:
	if not joueur.get("rival", false):
		return _nom_ajuste(_nom_montre(joueur), place)
	var etiquette := texte("CROISEMENT_RIVAL")
	if _largeur_texte(etiquette, 10) > place:
		return ""
	var nom := _nom_ajuste(_nom_montre(joueur), place - _largeur_texte(etiquette + " · ", 10))
	return etiquette if nom == "…" else etiquette + " · " + nom


## Bandeau du duel : « Toi » et sa barre de vie, VS, la barre de vie de l'ami et son nom.
func _peindre_duel(vue: Bandeau) -> void:
	var p := vue.passage.position.x + 12.0 + _largeur_texte(texte("CROISEMENT_TOI"), 10) + vue.bord
	_pastille(vue.passage, CREME)
	var manches: Array = resultat.get("manches", [])
	var pv_joueur: float = float(resultat.get("pv_max_joueur", 1))
	var pv_fantome: float = float(resultat.get("pv_max_fantome", 1))
	if _manches_montrees > 0:
		pv_joueur = float(manches[_manches_montrees - 1]["pv_joueur"])
		pv_fantome = float(manches[_manches_montrees - 1]["pv_fantome"])
	_ecrire(Vector2(vue.passage.position.x + 6.0, 13.5), texte("CROISEMENT_TOI"), 10, CONTOUR)
	_barre(Rect2(p - vue.bord, 7.0, vue.bord - 16.0, 5.0), pv_joueur / maxf(1.0, float(resultat.get("pv_max_joueur", 1))), COULEUR_JOUEUR, true)
	_barre(Rect2(p + 16.0, 7.0, vue.bord - 16.0, 5.0), pv_fantome / maxf(1.0, float(resultat.get("pv_max_fantome", 1))),
		COULEUR_RIVAL if ami.get("rival", false) else COULEUR_FANTOME, false)
	_ecrire(Vector2(p + vue.bord + 6.0, 13.5), vue.nom, 10, CONTOUR)
	Lisse.cercle(_dessus, Vector2(p, 9.5), 9.0, CONTOUR)
	Lisse.cercle(_dessus, Vector2(p, 9.5), 7.8, OR)
	Lisse.cercle(_dessus, Vector2(p - 2.5, 6.5), 2.2, Color(1, 1, 1, 0.6))
	_ecrire(Vector2(p - 6.5, 13.0), texte("CROISEMENT_VS"), 9, CONTOUR)


## Barre de vie : la part restante se vide vers le centre du bandeau.
func _barre(cadre: Rect2, part: float, couleur: Color, vers_la_droite: bool) -> void:
	Lisse.rect(_dessus, cadre.grow(1.0), Color(CONTOUR, 0.7), 3.0)
	Lisse.rect(_dessus, cadre, Color("d9cfc4"), 2.5)
	var plein: float = cadre.size.x * clampf(part, 0.0, 1.0)
	if plein > 0.5:
		var x: float = cadre.position.x if vers_la_droite else cadre.end.x - plein
		Lisse.rect(_dessus, Rect2(x, cadre.position.y, plein, cadre.size.y), couleur, 2.5)
		Lisse.rect(_dessus, Rect2(x + 1.0, cadre.position.y + 0.5, maxf(0.0, plein - 2.0), 1.5), Color(1, 1, 1, 0.5), 0.7)


func _titre_resultat() -> String:
	match str(resultat.get("vainqueur", "")):
		Duel.VAINQUEUR_JOUEUR:
			return texte("CROISEMENT_VICTOIRE")
		Duel.VAINQUEUR_FANTOME:
			return texte("CROISEMENT_DEFAITE")
	return texte("CROISEMENT_EGALITE")


## Le stock peut plafonner en plein gain. Garder les centièmes du village,
## sans annoncer +0 quand la dernière fraction créditée est plus petite.
static func _gain_duel(quantite: float) -> String:
	if quantite > 0 and quantite < 0.01:
		return "<" + Langues.nombre(0.01)
	return "+" + Village.stock(quantite)


func _largeur_resultat() -> float:
	var largeur: float = 28.0 + _largeur_texte(_titre_resultat(), 11) + 6.0
	for ressource: String in recompense:
		largeur += _largeur_texte(_gain_duel(recompense[ressource]), 10) + 16.0
	return largeur + 4.0


## Résultat : couronne (victoire), titre, puis la récompense, ressource par ressource.
func _peindre_resultat(cadre: Rect2) -> void:
	var x := cadre.position.x
	var victoire: bool = resultat.get("vainqueur", "") == Duel.VAINQUEUR_JOUEUR
	_pastille(cadre, Color("fff2c2") if victoire else CREME)
	if victoire:
		_peindre_couronne(Vector2(x + 13.0, 10.0))
	else:
		_peindre_etoile(Vector2(x + 13.0, 9.5), 5.5, Color("b9c3d3"))
	var curseur: float = x + 26.0
	var titre: String = _titre_resultat()
	_ecrire(Vector2(curseur, 14.0), titre, 11, Color("b5651d") if victoire else CONTOUR)
	curseur += _largeur_texte(titre, 11) + 8.0
	for ressource: String in recompense:
		var couleur: Color = _couleurs.get(ressource, Color.WHITE)
		Lisse.cercle(_dessus, Vector2(curseur + 4.0, 9.5), 4.6, couleur.darkened(0.35))
		Lisse.cercle(_dessus, Vector2(curseur + 4.0, 9.5), 3.5, couleur)
		var gain := _gain_duel(recompense[ressource])
		_ecrire(Vector2(curseur + 10.0, 13.5), gain, 10, CONTOUR)
		curseur += _largeur_texte(gain, 10) + 16.0


## Les rangs et scores restent entiers. Si les cinq entrées ne tiennent pas ensemble,
## répartir les pages sur la durée d'affichage, sans nécessiter un autre clic.
func _page_classement(place: float, part: float, entete: float) -> Array[Dictionary]:
	if classement.is_empty():
		var message := _nom_ajuste(texte("CROISEMENT_SANS_SCORE"), place - entete - ECART_SCORE)
		return [{"texte": message, "largeur": _largeur_texte(message, 10), "moi": false, "rival": false}]
	var pages: Array[Array] = []
	var page: Array[Dictionary] = []
	var reste := place - entete
	for ligne: Dictionary in _lignes_montrees():
		var moi := bool(ligne.get("moi", false))
		var rival := bool(ligne.get("rival", false))
		var rang := ("#%d " if ligne.get("mondial", false) else "%d. ") % int(ligne.rang)
		var score := " %d" % int(ligne.score)
		var budget := place - entete - ECART_SCORE - _largeur_texte(rang + score, 10)
		var chaine := rang + (_nom_ajuste(texte("CROISEMENT_TOI"), budget) if moi else _nom_etiquete(ligne, budget)) + score
		var largeur := _largeur_texte(chaine, 10)
		if largeur + ECART_SCORE > reste and not page.is_empty():
			pages.append(page)
			page = []
			reste = place - entete
		page.append({"texte": chaine, "largeur": largeur, "moi": moi, "rival": rival})
		reste -= largeur + ECART_SCORE
	pages.append(page)
	return pages[clampi(floori(part * pages.size()), 0, pages.size() - 1)]


## Entre amis, les cinq premiers. Au rang mondial, le joueur, ses amis, puis les rivaux les plus proches de lui :
## sans cela, un joueur au milieu de ses voisins ne se verrait pas lui-même.
func _lignes_montrees() -> Array[Dictionary]:
	if not classement[0].get("mondial", false):
		return classement.slice(0, LIGNES_CLASSEMENT)
	var rang := 0
	for ligne: Dictionary in classement:
		if ligne.moi:
			rang = ligne.rang
	var lignes := classement.duplicate()
	lignes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if bool(a.rival) != bool(b.rival):
			return not a.rival
		return absi(a.rang - rang) < absi(b.rang - rang))
	lignes = lignes.slice(0, LIGNES_CLASSEMENT)
	lignes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.rang < b.rang)
	return lignes


func _peindre_classement(vue: Bandeau) -> void:
	var gauche := vue.scores.position.x
	_pastille(vue.scores, CREME)
	_peindre_petite_coupe(Vector2(gauche + 11.0, 9.5))
	_ecrire(Vector2(gauche + ENTETE_SCORE - 4.0, 13.5), vue.portee, 10, Color("8a5a3c"))
	var curseur := gauche + vue.entete - 2.0
	for ligne: Dictionary in vue.lignes:
		if ligne.moi:
			Lisse.rect(_dessus, Rect2(curseur - 3.0, 4.0, ligne.largeur + 6.0, 11.0), Color("ffe08a"), 4.0)
		elif ligne.rival:
			Lisse.rect(_dessus, Rect2(curseur - 3.0, 4.0, ligne.largeur + 6.0, 11.0), FOND_RIVAL, 4.0)
		_ecrire(Vector2(curseur, 13.5), ligne.texte, 10, CONTOUR)
		curseur += ligne.largeur + ECART_SCORE


func _peindre_petite_coupe(c: Vector2) -> void:
	var bol := PackedVector2Array()
	for i: int in 13:
		var a: float = PI * float(i) / 12.0
		bol.append(c + Vector2(cos(a) * 5.0, -4.0 + sin(a) * 6.5))
	Lisse.polygone(_dessus, bol, OR)
	Lisse.polyligne(_dessus, bol, Color("b07a12"), 1.0, true)
	Lisse.rect(_dessus, Rect2(c.x - 1.0, c.y + 2.0, 2.0, 2.5), Color("d9a21b"), 0.5)
	Lisse.rect(_dessus, Rect2(c.x - 3.5, c.y + 4.0, 7.0, 2.0), Color("8a5a3c"), 0.8)


func _peindre_couronne(c: Vector2) -> void:
	var couronne := PackedVector2Array([c + Vector2(-7, 4), c + Vector2(-7, -3), c + Vector2(-3.5, 0), c + Vector2(0, -5),
		c + Vector2(3.5, 0), c + Vector2(7, -3), c + Vector2(7, 4)])
	Lisse.polygone(_dessus, couronne, OR)
	Lisse.polyligne(_dessus, couronne, Color("b07a12"), 1.0, true)
	Lisse.cercle(_dessus, c + Vector2(0, 1), 1.4, Color("e0483c"))


func _peindre_etoile(c: Vector2, r: float, couleur: Color) -> void:
	var points := PackedVector2Array()
	for i: int in 10:
		var a: float = -PI / 2.0 + TAU * float(i) / 10.0
		points.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
	Lisse.polygone(_dessus, points, couleur)


## Éclat d'un coup du duel : une étoile qui grandit et s'efface.
func _peindre_choc(c: Vector2, t: float) -> void:
	var rayon := 5.0 + (4.0 if bandeau.deux_lignes else 7.0) * t
	_peindre_etoile(c, rayon, Color(1.0, 0.93, 0.45, 1.0 - t))
	_peindre_etoile(c, 2.5 + 3.0 * t, Color(1.0, 1.0, 1.0, 1.0 - t))
