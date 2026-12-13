## Temps de jeu injecté à la vraie scène. Zéro accélération de démo, zéro compte Steam.
extends "res://tests/cas_de_test.gd"

const Jeu := preload("res://scripts/jeu/jeu.gd")
const Partie := Jeu.Partie
const Marche := preload("res://tests/steam/test_marche_en_jeu.gd")
const Fantome := preload("res://scripts/croisement/equipe_fantome.gd")
const HUIT_HEURES := 28800
const GRAINE := 13

var bande: Jeu.Bande
var jeu: Jeu
var fichier: String


func _ouvrir(v1: bool = false) -> void:
	fichier = "user://tests/parcours-%d/partie.json" % Time.get_ticks_usec()
	if v1:
		DirAccess.make_dir_recursive_absolute(fichier.get_base_dir())
		var ancien := FileAccess.open(fichier, FileAccess.WRITE)
		# Format v1 de test_sauvegarde, sans date de fermeture (aucun temps à rattraper).
		ancien.store_string(JSON.stringify({"version": 1, "prochain_uid": 89, "prochain_sauvage": 321,
			"ressources": {"minerai": 35.25, "recolte": 1, "outils": 6, "plats": 12},
			"oeuf": {"espece": "capioche", "avancement": 23, "duree": 100},
			"creatures": [
				{"uid": 7, "espece": "bouloche", "niveau": 10, "xp": 2.5, "stade": 2, "variante": 3},
				{"uid": 12, "espece": "patatou", "niveau": 3, "xp": 1, "stade": 1, "variante": 0},
				{"uid": 50, "espece": "bricolin", "niveau": 4, "xp": 3, "stade": 1, "variante": 0}]}))
		ancien.close()
	_monter()
	jeu.partie.hasard.seed = GRAINE
	if not v1:
		jeu.partie.programmer_sauvage()
		verifier_egal(jeu.partie.aventuriers, [1, 2, 3], "choix par défaut")
		verifier_egal(jeu.partie.creatures.size(), 3, "départ à vide")
	# Seul l'instant aléatoire du passage est fixé, pas l'issue du duel.
	jeu.croisement.prochain_passage = 360.0


func _monter() -> void:
	var reglage: String = ProjectSettings.get_setting(Jeu.REGLAGE_SAUVEGARDE)
	ProjectSettings.set_setting(Jeu.REGLAGE_SAUVEGARDE, fichier)
	bande = (load("res://scenes/bande.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(bande)
	ProjectSettings.set_setting(Jeu.REGLAGE_SAUVEGARDE, reglage)
	bande.place_changee.emit(Vector2i(1064, Jeu.Bande.HAUTEUR))
	jeu = bande.get_node("Jeu")
	verifier(not jeu.demo and jeu.chemin_sauvegarde == fichier and jeu._service.mode == "local", "partie locale isolée")


func _seconde() -> void:
	jeu._process(1.0)
	if jeu._sauvage != null:
		jeu._sauvage._process(1.0)
	for visiteur: Jeu.CreatureJeu in jeu.croisement.visuels:
		visiteur._process(1.0)
	jeu.croisement.avancer(1.0)


func test_parcours_sans_clic_migration_et_equipe_optimisee() -> void:
	var defaut := _parcours(false, false)
	var trio := _parcours(false, true)
	var migration := _parcours(true, false)
	verifier(trio < defaut, "une équipe équipée gagne du temps")
	print("TEMPS défaut %d s, équipe %d s, écart %d s, v1 %d s" % [defaut, trio, defaut - trio, migration])


func _parcours(v1: bool, optimiser: bool) -> int:
	_ouvrir(v1)
	var p := jeu.partie
	var a := p.aventure
	if v1:
		verifier_egal([p.trouver(7).variante, p.ressources.minerai, p.oeuf.avancement, p.prochain_uid],
			[3, 35.25, 23.0, 89], "migration locale sans perte")
		verifier(p.steam.fiches().is_empty() and a.boss_vaincus.is_empty(), "ni propriété ni victoire inventée")
	var depart_boss := 0
	var recettes := {}
	var nurserie := 0
	var temps := 0
	var defaites := 0
	var carnet := not v1 and not optimiser
	var dernier := 0
	var delai_max := 0
	while temps < 3600 and a.boss_vaincus.size() < a.niveaux.size():
		var id := a.id_rencontre
		var attaque: bool = a.cible.type == "boss" and a.secondes + 1 == a.secondes_par_coup
		var avant := p.revenus() if attaque else {}
		_seconde()
		temps += 1
		if a.id_rencontre != id:
			if a.dernier_gain.defaite:
				defaites += 1
			if a.cible.type == "boss" and depart_boss == 0:
				depart_boss = temps
			if a.dernier_gain.capture:
				delai_max = maxi(delai_max, temps - dernier)
				dernier = temps
				if carnet:
					_relever_gain(p, avant, temps, depart_boss)
				if optimiser and a.boss_vaincus.size() == 1:
					verifier(p.remplacer_aventurier(2, a.boss_vaincus.tricopaga), "remplacement par le premier boss")
		if recettes.size() < p.atelier.recettes.size():
			for cle: String in p.atelier.recettes:
				if not recettes.has(cle) and p.peut_payer(p.atelier.recettes[cle].cout):
					recettes[cle] = temps
					if optimiser and cle == "brassard":
						verifier(p.fabriquer(cle), "brassard payé avec le butin")
		if optimiser and p.atelier.pieces.has(1) and p.porteur(1) == 0:
			verifier(p.equiper(3, 1), "brassard équipé")
		if carnet and nurserie == 0 and p.prevoir_reproduction(4, 5).refus == "":
			nurserie = temps
	verifier_egal(a.boss_vaincus.size(), 10, "victoire sur le dernier boss")
	verifier_egal(p.creatures.filter(func(c: Dictionary) -> bool: return c.boss).size(), 10, "dix captures uniques")
	verifier_egal(recettes.size(), p.atelier.recettes.size(), "aucune recette inabordable")
	verifier(p.steam.fiches().is_empty() and jeu._service.tirages_demandes == 0, "victoire sans Steam")
	if v1:
		verifier_egal(p.trouver(89).espece, "capioche", "l'œuf v1 a éclos au bon identifiant")
		verifier_egal(p.trouver(7).variante, 3, "la variante v1 est toujours locale")
	if carnet:
		verifier(delai_max <= 600, "aucun palier de plus de dix minutes par défaut")
		verifier(nurserie > 0, "deux parents éligibles et deux plats produits")
		verifier(not jeu.croisement.resultat.is_empty() and jeu.croisement.classement.size() == 4, "duel et classement locaux")
		print("PARCOURS accès (s) ", recettes, " nurserie ", nurserie, " défaites ", defaites, " palier max ", delai_max)
		_depenser_les_gains(p)
	bande.free()
	return temps


## Toutes les dépenses sont cumulées sur la partie qui vient de gagner.
func _depenser_les_gains(p: Partie) -> void:
	for poste: String in p.village.niveaux:
		for palier: int in p.reglages.village.ameliorations.size():
			verifier(p.ameliorer(poste), "%s amélioration %d" % [poste, palier + 1])
	for recette: String in p.atelier.recettes:
		verifier(p.fabriquer(recette), "payer " + recette)
		jeu._process(p.atelier.recettes[recette].secondes)
	verifier_egal(p.atelier.pieces.size(), p.atelier.recettes.size(), "les six objets livrés")
	verifier(p.reproduire(4, 5), "les deux premières captures peuvent rejoindre la nurserie")
	for stock: float in p.ressources.values():
		verifier(stock >= 0.0, "pas de dette")
	print("PARCOURS après bâtiments, recettes et nurserie ", p.ressources)


func _relever_gain(p: Partie, avant: Dictionary, temps: int, debut: int) -> void:
	var a := p.aventure
	var gain := a.dernier_gain
	var c := p.trouver(a.boss_vaincus[gain.espece])
	var metier := p.metier(c)
	var apres: float = p.revenus()[metier]
	verifier(c.boss and c.variante == 0 and c.poste == metier, "capture au travail " + c.espece)
	verifier(apres > avant[metier], "revenu en hausse " + c.espece)
	if a.boss_vaincus.size() == 1:
		print("PARCOURS premier combat de boss %d s, début à %d s" % [temps - debut, debut])
	print("BOSS %4d s %s +%d %s +%d XP, %s %.2f -> %.2f/h" % [temps, c.espece, gain.quantite,
		p.ressource_du_poste(gain.poste), gain.xp, metier, avant[metier], apres])


func test_reprise_apres_victoire_equipement_et_huit_heures() -> void:
	_ouvrir()
	var p := jeu.partie
	for i: int in 150:
		_seconde()
		if not p.aventure.boss_vaincus.is_empty():
			break
	var copie := Partie.new()
	var date := float(Partie.lire_json(fichier).horodatage)
	copie.charger(fichier, date)
	verifier_egal(copie.prochain_sauvage, p.prochain_sauvage, "sauvegarde de victoire après la seconde entière")
	verifier_egal(copie.aventure.vers_dict(), p.aventure.vers_dict(), "aucune seconde victoire à la reprise")
	verifier(p.fabriquer("brassard"), "première recette")
	jeu._process(12.0)
	verifier(p.equiper(3, 1), "première pièce attribuée")
	for i: int in 250:
		if p.prevoir_reproduction(4, 5).refus == "":
			break
		_seconde()
	verifier(p.reproduire(4, 5) and p.fabriquer("panier"), "nurserie et atelier payés ensemble")
	jeu._process(2.5)
	# Horloge de test en avance sur l'heure murale : la réouverture immédiate
	# ne crédite pas le temps que le banc passe à jouer la branche continue.
	date += HUIT_HEURES
	var pause := fichier + ".pause"
	verifier(p.sauvegarder(pause, date), "pause en pleine fabrication")
	var initial := p.aventure.vers_dict()
	for i: int in 180:
		jeu._process(1.0)
	bande.free()
	var court := Partie.new()
	var long := Partie.new()
	var bilan := long.charger(pause, date + 30 * 3600)
	court.charger(pause, date + HUIT_HEURES)
	verifier_egal(bilan.secondes, float(HUIT_HEURES), "trente heures plafonnées")
	verifier_egal(long.vers_dict(), court.vers_dict(), "même partie après huit ou trente heures")
	verifier_egal(long.aventure.vers_dict(), initial, "rencontre suspendue")
	verifier_egal([long.porteur(1), long.atelier.pieces, long.atelier.file.size()], [3, {1: "brassard", 2: "panier"}, 0],
		"une seule pièce au bon porteur, commande terminée")
	verifier_egal(long.creatures.filter(func(c: Dictionary) -> bool: return c.has("ascendance")).size(), 1, "un seul bébé")
	verifier(long.sauvegarder(fichier, date + 30 * 3600), "sauvegarde du retour")
	court.charger(fichier, date + 30 * 3600)
	verifier_egal(court.vers_dict(), long.vers_dict(), "pas de second rattrapage")
	print("PARCOURS après 30 h ", bilan)
	fichier = pause
	_monter()
	for i: int in 180:
		jeu._process(1.0)
	verifier_egal(jeu.partie.vers_dict(), p.vers_dict(), "continu et reprise après naissance, fabrication et combat")
	verifier_egal(jeu.partie.hasard.state, p.hasard.state, "même prochain tirage")
	bande.free()


func test_heriter_du_combat_et_du_metier_sans_achat() -> void:
	_ouvrir()
	var p := jeu.partie
	for i: int in 1200:
		if p.aventure.boss_vaincus.has("ratelou"):
			break
		_seconde()
	# Le premier parent transmet son espèce. Réunir la ferme d'Ornisoc et le combat de Ratelou.
	var a := p.trouver(p.aventure.boss_vaincus.ornisoc)
	var b := p.trouver(p.aventure.boss_vaincus.ratelou)
	var poste := p.metier(a)
	var bebe := {}
	var generations := 0
	for i: int in 40:
		if not p.reproduire(a.uid, b.uid):
			verifier(false, "ressources et parents à la génération %d" % i)
			break
		generations += 1
		for seconde: int in int(p.reglages.nurserie.duree_secondes):
			_seconde()
		bebe = p.creatures.back()
		verifier(bebe.has("ascendance") and bebe.espece == a.espece and bebe.variante == 0, "bébé commun local")
		if bebe.potentiel.combat == 100 and bebe.potentiel[poste] == 100:
			break
		if bebe.potentiel[poste] > a.potentiel[poste]:
			a = bebe
	if not bebe.is_empty():
		verifier_egal([bebe.potentiel.combat, bebe.potentiel[poste]], [100, 100], "deux maxima hérités")
		verifier(bebe.ascendance.sources.combat != bebe.ascendance.sources[poste], "un point fort de chaque parent")
		jeu.enregistrer()
		var copie := Partie.new()
		copie.charger(fichier, float(Partie.lire_json(fichier).horodatage))
		verifier_egal(copie.trouver(bebe.uid).ascendance, bebe.ascendance, "parenté relue")
		print("HERITAGE ", poste, " et combat ", bebe.potentiel, " en ", generations, " naissances, ", bebe.ascendance.sources)
	bande.free()


func test_rejouer_le_meme_niveau_ne_cumule_ni_boss_ni_stocks_sans_fin() -> void:
	_ouvrir()
	var p := jeu.partie
	var a := p.aventure
	for i: int in 90:
		_seconde()
		if not a.boss_vaincus.is_empty():
			break
	verifier_egal(a.boss_vaincus.size(), 1, "première capture avant les rejeux")
	var captures := a.boss_vaincus.duplicate()
	var bonus := p.village.bonus("atelier")
	var plafond := float(p.reglages.plafond_stock)
	verifier(is_finite(plafond) and plafond >= p.reglages.couveuse.cout.minerai, "capacité de stockage finie et utilisable")
	for nom: String in p.ressources:
		p.ressources[nom] = plafond - 0.5
	var victoires: Array[int] = []
	p.victoire_boss.connect(func(_nom: String, id: int, _c: Dictionary) -> void: victoires.append(id))
	for tour: int in 12:
		verifier(a.rejouer(1), "rejeu du premier niveau")
		for i: int in 90:
			_seconde()
			if a.niveau == 2:
				break
		verifier_egal(victoires.size(), tour + 1, "une seule victoire par rejeu")
	verifier_egal([a.boss_vaincus, p.creatures.size(), p.village.bonus("atelier")], [captures, 4, bonus],
		"pas de duplication de boss ni de bonus")
	var plein := p.ressources.duplicate()
	for nom: String in plein:
		verifier(plein[nom] <= plafond, "stock borné " + nom)
	p.ressources.minerai = plafond + 50.0
	verifier_egal(p.recolter_poste("mine"), 0.0, "aucun gain fictif au-delà du plafond")
	verifier_egal(p.ressources.minerai, plafond + 50.0, "excédent ancien préservé")
	verifier(p.fabriquer("brassard"), "même à saturation on peut dépenser")
	verifier_egal(p.ressources.minerai, plafond + 50.0 - p.atelier.recettes.brassard.cout.minerai, "paiement débité")
	print("REJEU ", victoires.size(), " victoires, stocks ", plein)
	bande.free()


func test_acheter_des_exemplaires_ne_donne_ni_points_ni_combattant_supplementaire() -> void:
	var cas := Marche.new()
	cas.faux.classements = {Jeu.Service.CLASSEMENT_EQUIPE: 77}
	cas._ouvrir()
	cas._vaincre()
	var p := cas.jeu.partie
	var score := Jeu.Service.score_equipe(p.creatures)
	var equipe := Fantome.resumer(p.creatures)
	cas.faux.inventaire = [cas._item(101), cas._item(102, Marche.BOSS, 3)]
	cas._lecture()
	verifier_egal(p.creatures.size(), 6, "les deux objets simulés sont jouables")
	verifier_egal(Jeu.Service.score_equipe(p.creatures), score, "aucun point acheté")
	cas.service.envoyer_score_equipe(p.creatures)
	verifier_egal(cas.faux.scores_envoyes, [score], "même score envoyé au classement simulé")
	verifier_egal(Fantome.resumer(p.creatures), equipe, "pas de place de duel achetée")
	var shiny := cas._instance(101)
	p.gagner_xp(shiny, p.xp_pour_niveau(1))
	verifier_egal(Jeu.Service.score_equipe(p.creatures), score + 1, "seul le niveau gagné compte")
	verifier_egal(Fantome.resumer(p.creatures).size(), equipe.size(), "un seul emplacement pour ce boss")
	cas._fermer()
	echecs.append_array(cas.echecs)
