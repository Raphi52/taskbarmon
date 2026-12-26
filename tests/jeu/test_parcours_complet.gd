## Temps injecté à la vraie scène. Parties normales et démo séparées, sans compte Steam.
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Jeu := preload("res://scripts/jeu/jeu.gd")
const Partie := Jeu.Partie
const Marche := preload("res://tests/steam/test_marche_en_jeu.gd")
const Fantome := preload("res://scripts/croisement/equipe_fantome.gd")
const HUIT_HEURES := 28800
const GRAINE := 13

var bande: Jeu.Bande
var jeu: Jeu
var fichier: String
var butin := {}


func _noter_butin(gain: Dictionary) -> void:
	if gain.piece != 0:
		verifier(not butin.has(gain.piece), "identifiant de butin unique")
		butin[gain.piece] = [gain.recette, gain.qualite]


func _verifier_sac(p: Partie, commandes: Dictionary = {}, gains: Dictionary = butin) -> void:
	verifier_egal(p.atelier.pieces.size(), gains.size() + commandes.size(), "butin et commandes sans perte ni doublon")
	for id: int in gains:
		verifier_egal([p.atelier.pieces.get(id), p.atelier.rang(id)], gains[id], "butin reçu et conservé %d" % id)
	for id: int in commandes:
		verifier_egal(p.atelier.pieces.get(id), commandes[id], "commande livrée %d" % id)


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
	butin.clear()
	jeu.partie.hasard.seed = GRAINE
	jeu.partie.hasard_butin.seed = GRAINE
	if not v1:
		verifier_egal(jeu.partie.aventuriers, [1, 2, 3], "choix par défaut")
		verifier_egal(jeu.partie.creatures.size(), 3, "départ à vide")
	# Seul l'instant aléatoire du passage est fixé, pas l'issue du duel.
	jeu.croisement.prochain_passage = 360.0


func _monter(demo: bool = false) -> void:
	var reglage: String = ProjectSettings.get_setting(Jeu.REGLAGE_SAUVEGARDE)
	ProjectSettings.set_setting(Jeu.REGLAGE_SAUVEGARDE, fichier)
	bande = (load("res://scenes/bande.tscn") as PackedScene).instantiate()
	jeu = bande.get_node("Jeu")
	jeu.demo = demo
	(Engine.get_main_loop() as SceneTree).root.add_child(bande)
	DepartTrio.completer(bande.get_node("Jeu").partie)
	ProjectSettings.set_setting(Jeu.REGLAGE_SAUVEGARDE, reglage)
	bande.place_changee.emit(Vector2i(1064, Jeu.Bande.HAUTEUR))
	verifier(jeu.partie.butin_actif, "butin actif par défaut dans la scène")
	if not demo:
		jeu.partie.butin_obtenu.connect(_noter_butin)
	verifier(jeu.demo == demo and jeu.partie.demonstration == demo and jeu.chemin_sauvegarde == fichier
		and jeu._service.mode == "local" and jeu.partie.steam.compte.is_empty(), "partie locale isolée")


func _avancer(delta: float = 1.0) -> void:
	jeu._process(delta)
	if jeu._sauvage != null:
		jeu._sauvage._process(delta)
	for visiteur: Jeu.CreatureJeu in jeu.croisement.visuels:
		visiteur._process(delta)
	jeu.croisement.avancer(delta)


func test_parcours_sans_clic_migration_et_equipe_optimisee() -> void:
	var defaut := _parcours(false, false)
	var comparaison: Array[int] = []
	var equipe := _parcours(false, true, comparaison)
	verifier_egal(comparaison, [defaut, equipe], "mêmes temps en continu et après relecture de l'achat")
	var trio := _trois_brassards()
	var migration := _parcours(true, false)
	verifier(equipe > 0 and equipe < defaut, "le même trio avec un brassard gagne du temps")
	verifier(trio > 0 and trio < equipe and trio <= 0.8 * defaut, "gain des trois commandes avec les tirages naturels")
	print("TROIS BRASSARDS %d s, gain %d s" % [trio, defaut - trio])
	print("TEMPS défaut %d s, équipe %d s, écart %d s, v1 %d s" % [defaut, equipe, defaut - equipe, migration])


func _verifier_premier_boss(p: Partie, temps: int) -> void:
	var a := p.aventure
	verifier(a.boss_vaincus.size() == 1 and a.dernier_gain.capture and a.boss_vaincus.has(a.dernier_gain.espece),
		"premier boss effectivement capturé à %d s" % temps)
	verifier(temps > 0 and temps < 60, "premier boss en moins d'une minute, obtenu %d s" % temps)


## En complément des trois communs de test_economie, laisser l'atelier tirer les qualités.
func _trois_brassards() -> int:
	_ouvrir()
	var p := jeu.partie
	p.atelier.hasard.seed = GRAINE
	var temps := jusqu_au_boss(p, 1, _avancer)
	_verifier_premier_boss(p, temps)
	var prise := temps
	var commandes := {}
	for uid: int in p.aventuriers:
		if not p.fabriquer("brassard"):
			verifier(false, "trois brassards payés dès le premier boss")
			bande.free()
			return 0
		commandes[p.atelier.file.back().id] = uid
	verifier_egal(commandes.size(), 3, "trois commandes distinctes")
	var duree := int(p.atelier.recettes.brassard.secondes)
	var livraisons := {}
	# Observer le sac dès la mise en file, avant le premier pas. Le butin a ses propres identifiants.
	while true:
		for id: int in commandes:
			if p.atelier.pieces.has(id) and not livraisons.has(id):
				livraisons[id] = temps
				verifier_egal(p.atelier.pieces[id], "brassard", "pièce livrée pour la commande %d" % id)
				verifier_egal(temps - prise, duree * livraisons.size(), "délai de la livraison %d" % id)
		if temps - prise >= 3 * duree:
			break
		_avancer()
		temps += 1
	print("ATELIER premier boss %d s, recette %d s, livraisons (id → s) " % [prise, duree], livraisons)
	verifier_egal(livraisons.keys(), commandes.keys(), "trois livraisons dans l'ordre des commandes")
	verifier(p.atelier.file.is_empty(), "plus de commande en attente à la dernière échéance")
	var rangs: Array[int] = []
	for id: int in commandes:
		verifier(p.equiper(commandes[id], id), "équiper la commande, même en présence de butin")
		rangs.append(p.atelier.rang(id))
	verifier_egal(rangs, [0, 0, 1], "qualités des trois commandes avec la graine 13")
	temps += jusqu_au_boss(p, 10, _avancer)
	verifier_egal([p.aventuriers, _priorites(p.aventuriers), p.porteurs()],
		[[1, 2, 3], ["recolte", "combat", "combat"], commandes], "même trio et trois commandes portées")
	bande.free()
	return temps


func _bilan_pic() -> Dictionary:
	var p := jeu.partie
	var mon := p.trouver(p.aventuriers[0])
	var bilan := p.ressources.duplicate()
	bilan.xp = mon.xp
	for niveau: int in range(1, mon.niveau):
		bilan.xp += p.xp_pour_niveau(niveau)
	bilan.pieces = butin.size()
	bilan.creatures = p.creatures.size()
	return bilan


func test_carnet_entier_sans_clic_avec_reprise() -> void:
	var continu := _mesurer_carnet(false)
	bande.free()
	var avec_reprise := _mesurer_carnet(true)
	verifier_egal(avec_reprise, continu, "les huit jalons restent identiques après la reprise en plein gisement")
	_verifier_carnet_apres_demo(avec_reprise[-1])


func _mesurer_carnet(avec_reprise: bool) -> Array[int]:
	_ouvrir()
	verifier_egal(jeu.partie.aventure.secondes_par_coup, 3, "cadence normale")
	var temps := 0
	var trio := jeu.partie.aventuriers.duplicate()
	var roles := _priorites(trio)
	var reprise := false
	var evolution := 0
	var campagne := 0
	var neuvieme := 0
	var avant_pic := {}
	var tampons := 0
	var dernier_tampon := 0
	var attente_max := 0
	var attente_defis := 0
	var palier_defis := 0
	var onzieme := 0
	var palier := 0
	while temps < HUIT_HEURES and jeu.partie.aventure.carnet.total() < 30:
		_avancer()
		temps += 1
		var a := jeu.partie.aventure
		if evolution == 0:
			for uid: int in trio:
				if jeu.partie.trouver(uid).stade >= 2:
					evolution = temps
					break
		if neuvieme == 0 and a.boss_vaincus.size() == 9:
			neuvieme = temps
			avant_pic = _bilan_pic()
		if campagne == 0 and a.boss_vaincus.size() == a.niveaux.size():
			campagne = temps
			var gains := _bilan_pic()
			for cle: String in avant_pic:
				gains[cle] -= avant_pic[cle]
			print("PIC %d → %d s, %d s entre les boss, gains nets " % [neuvieme, temps, temps - neuvieme], gains)
			verifier(neuvieme > 0 and gains.xp > 0, "progression réelle entre les deux derniers boss")
			verifier_egal([a.carnet.total(), a.niveau], [10, 1], "les vingt défis restent à gagner")
			verifier_egal(a.niveau, a.carnet.prochain().numero, "défis enchaînés dès la dernière capture")
		var total := a.carnet.total()
		if total > tampons:
			if tampons == 0:
				_verifier_premier_boss(jeu.partie, temps)
			var delai := temps - dernier_tampon
			verifier(delai > 0 and delai <= (600 if tampons < 10 else 180),
				"%d → %d tampons en %d s" % [tampons, total, delai])
			verifier_egal(total - tampons, a.dernier_gain.nouveaux_tampons.size(), "tampons annoncés à la victoire")
			if total == 11:
				onzieme = temps
			if campagne > 0 and dernier_tampon >= campagne and temps - dernier_tampon > attente_defis:
				attente_defis = temps - dernier_tampon
				palier_defis = tampons
			if temps - dernier_tampon > attente_max:
				attente_max = temps - dernier_tampon
				palier = tampons
			dernier_tampon = temps
			tampons = total
		if avec_reprise and not reprise and a.carnet.total() >= 20 and a.etape == 1 and a.secondes == 1:
			var etat := a.vers_dict()
			var tirage := jeu.partie.hasard_butin.state
			verifier(not butin.is_empty(), "pièces tombées naturellement avant la reprise")
			_verifier_sac(jeu.partie)
			verifier(jeu.enregistrer(), "enregistrement pendant le retour sur une carte")
			bande.free()
			_monter()
			verifier_egal(jeu.partie.aventure.vers_dict(), etat, "même filon et mêmes records à la reprise")
			_verifier_sac(jeu.partie)
			verifier_egal(jeu.partie.hasard_butin.state, tirage, "même prochain tirage de biome")
			reprise = true
	var p := jeu.partie
	print("RYTHME premier stade 2 à %d s, dix boss à %d s, attente max entre tampons %d s à %d/30, fin à %d s" % [
		evolution, campagne, attente_max, palier, temps])
	print("DÉFIS 11e tampon à %d s, attente maximale après les dix boss %d s à %d/30" % [
		onzieme, attente_defis, palier_defis])
	verifier(attente_max <= 600, "aucun intervalle de plus de dix minutes sur tout le carnet")
	verifier(attente_defis > 0 and attente_defis <= 180, "un nouveau tampon en trois minutes au plus après la campagne")
	verifier(onzieme > campagne and onzieme - campagne <= 180 and onzieme < temps, "premier défi dès le retour")
	verifier(palier >= 0 and palier < 10 and palier_defis >= 10 and palier_defis < 30,
		"attentes maximales situées dans la campagne puis les défis")
	verifier_egal(reprise, avec_reprise, "une partie continue et une reprise pendant les défis")
	verifier(evolution > 3600 and evolution < campagne, "stade 2 après une heure et avant le dernier boss")
	verifier(temps > campagne and p.aventure.niveau == 10, "retour au sommet après les défis")
	_verifier_sac(p)
	verifier_egal([p.aventuriers, _priorites(trio), p.porteurs()], [trio, roles, {}],
		"aucun équipement porté ni changement des préférences du trio")
	verifier_egal([p.aventure.boss_vaincus.size(), p.aventure.carnet.total(), jeu._service.tirages_demandes],
		[10, 30, 0], "trente tampons gagnés sans achat ni intervention")
	return [evolution, campagne, onzieme, attente_max, palier, attente_defis, palier_defis, temps]


func _verifier_carnet_apres_demo(temps: int) -> void:
	var records := jeu.partie.aventure.carnet.vers_dict()
	verifier(jeu.enregistrer(), "sauvegarde du carnet complet")
	bande.free()
	var temoin := _empreintes()
	verifier(temoin.has("partie.json") and temoin.has("partie.json.bak"), "partie et secours présents")
	_monter(true)
	verifier_egal(jeu.partie.aventure.carnet.total(), 0, "la démo ignore le carnet normal")
	for image: int in 30 * 15:
		_avancer(1.0 / 30)
	verifier(not jeu.partie.aventure.boss_vaincus.is_empty() and not jeu.enregistrer()
		and jeu._service.tirages_demandes == 0, "victoire sans écriture ni tirage")
	bande.free()
	verifier_egal(_empreintes(), temoin, "partie, secours et collection intacts après la démo")
	_monter()
	_verifier_sac(jeu.partie)
	print("BUTIN relu après démo ", butin)
	var relue := jeu.partie.aventure
	verifier_egal([relue.carnet.total(), relue.carnet.vers_dict(), relue.niveau], [30, records, 10], "trente tampons relus")
	print("AUTONOME %d s, %d boss, %d/30 après reprise sans clic" % [
		temps, relue.boss_vaincus.size(), relue.carnet.total()])
	bande.free()


func _empreintes() -> Dictionary:
	var dossier := fichier.get_base_dir()
	var empreintes := {}
	for nom: String in DirAccess.get_files_at(dossier):
		empreintes[nom] = FileAccess.get_sha256(dossier.path_join(nom))
		verifier(not empreintes[nom].is_empty(), "empreinte lisible de " + nom)
	verifier(DirAccess.get_directories_at(dossier).is_empty(), "aucun profil parallèle")
	return empreintes


func test_demo_sans_clic_trente_tampons_puis_redemarrage_vierge() -> void:
	fichier = "user://tests/demo-%d/partie.json" % Time.get_ticks_usec()
	_monter(true)
	var p := jeu.partie
	var a := p.aventure
	var trio := p.aventuriers.duplicate()
	var roles := _priorites(trio)
	verifier_egal(trio.map(func(uid: int): return p.trouver(uid).espece),
		["bouloche", "escarwagon", "patatou"], "les trois premiers Mons de la démo")
	verifier_egal(roles, ["recolte", "combat", "combat"], "rôles de départ")
	verifier_egal(jeu.facteur_temps, 60.0, "vitesse de la démo")
	var images := 0
	var lent := false
	var records := {}
	var captures := []
	while images < 600 * 30 and a.carnet.total() < 30:
		if a.repos > 0:
			_avancer(1.0 / 30)
			images += 1
			continue
		var numero := a.niveau
		var prevu := p.prevoir_aventure()
		var debut := images
		var coups := 0
		var brut := 0
		var prises := 0
		while a.repos == 0 and images < 600 * 30:
			var id := a.id_rencontre
			var restant := a.restant
			_avancer(1.0 / 30)
			images += 1
			if id != a.id_rencontre or restant != a.restant:
				coups += 1
				verifier_egal(images - debut, coups * 24, "0,8 s visibles par coup")
			if id != a.id_rencontre and a.dernier_gain.type == "ressource":
				brut += a.dernier_gain.obtenu
				prises += 1
		if a.repos == 0 or a.dernier_gain.defaite:
			continue
		var chrono := coups * 3
		var gain := a.dernier_gain
		if gain.capture:
			captures.append(gain.espece)
			if captures.size() == 10:
				print("DEMO dixième boss à %.1f s, %d/30" % [images / 30.0, a.carnet.total()])
		verifier_egal([gain.type, gain.niveau, prises, gain.temps_parcours, gain.recolte_parcours],
			["boss", numero, 2, chrono, brut], "tour mesuré carte %d" % numero)
		verifier_egal([prevu.duree, prevu.recolte_parcours], [chrono, brut], "prévision carte %d" % numero)
		verifier_egal([prevu.gains.back().seconde, prevu.repos, prevu.cycle],
			[coups * 48, 144, (coups + 3) * 48], "temps du village et du repos carte %d" % numero)
		var f := a.carnet.carte(numero)
		if chrono > f.seuil_secondes and not records.has(numero):
			verifier(not f.vitesse and not gain.nouveaux_tampons.has("vitesse"), "chrono trop lent refusé")
			if not lent:
				print("DEMO carte %d, chrono %d/%d s, vitesse=%s" % [numero, chrono, f.seuil_secondes, f.vitesse])
			lent = true
		var record: Array = records.get(numero, [chrono, brut])
		records[numero] = [mini(record[0], chrono), maxi(record[1], brut)]
		verifier_egal([f.record_secondes, f.record_recolte], records[numero], "seuls les records joués comptent")
		verifier_egal([f.vitesse, f.recolte], [records[numero][0] <= f.seuil_secondes,
			records[numero][1] >= f.seuil_recolte], "aucun tampon prématuré")
	verifier_egal(captures, a.niveaux.map(func(n: Dictionary): return n.boss), "une capture de chaque boss")
	verifier_egal(p.creatures.filter(func(c: Dictionary): return c.get("demo", false)).size(), 10,
		"une seule variante de démonstration par boss")
	for numero: int in range(1, 11):
		var f := a.carnet.carte(numero)
		print("DEMO carte %d : %d/%d s, %d/%d, %d/3" % [numero, f.record_secondes, f.seuil_secondes,
			f.record_recolte, f.seuil_recolte, f.tampons])
		verifier(f.boss and f.record_secondes > 0 and f.record_secondes <= f.seuil_secondes
			and f.record_recolte >= f.seuil_recolte and f.tampons == 3, "trois défis carte %d" % numero)
	verifier(lent, "au moins un tour réellement trop lent")
	verifier_egal([p.aventuriers, _priorites(trio), a.boss_vaincus.size(), a.carnet.total()],
		[trio, roles, 10, 30], "trio et rôles inchangés après les trente tampons")
	verifier(p.sans_ecriture() and not jeu.enregistrer() and jeu.service_inventaire() == null
		and jeu._service.tirages_demandes == 0 and p.steam.compte.is_empty() and p.steam.fiches().is_empty(),
		"ni fichier ni objet Steam")
	print("DEMO %.1f s, %d boss, %d/30 sans clic" % [images / 30.0, a.boss_vaincus.size(), a.carnet.total()])
	bande.free()
	verifier(not DirAccess.dir_exists_absolute(fichier.get_base_dir()), "aucun fichier avant réouverture")
	_monter(true)
	var vierge := jeu.partie.aventure
	verifier_egal([vierge.boss_vaincus.size(), vierge.carnet.total()], [0, 0], "réouverture vierge")
	bande.free()
	verifier(not DirAccess.dir_exists_absolute(fichier.get_base_dir()), "aucun dossier créé en démo")


func _priorites(trio: Array) -> Array:
	return trio.map(func(uid: int): return jeu.partie.trouver(uid).priorite)


func test_retour_du_carnet_respecte_la_carte_et_les_roles_choisis() -> void:
	var p := Partie.new()
	DepartTrio.nouvelle(p)
	for seconde: int in HUIT_HEURES:
		p.avancer(1, true)
		if p.aventure.carnet.carte(10).vitesse and p.aventure.carnet.carte(p.aventure.niveau).objectif == "recolte":
			break
	_verifier_choix(p)


func test_demo_respecte_la_carte_les_roles_et_un_autre_escarwagon() -> void:
	fichier = "user://tests/choix-demo-%d/partie.json" % Time.get_ticks_usec()
	_monter(true)
	var p := jeu.partie
	for coup: int in 750:
		_avancer(0.8)
		if p.aventure.carnet.carte(10).vitesse and p.aventure.carnet.carte(p.aventure.niveau).objectif == "recolte":
			break
	var equipe := p.aventuriers.duplicate()
	var autre := equipe.duplicate()
	autre[1] = p.aventure.boss_vaincus.escarwagon
	verifier(autre != equipe and p.choisir_aventuriers(autre), "Escarwagon capturé à la place du premier")
	verifier_egal(p.prevoir_aventure().forces, p.prevoir_cartes().forces, "le trio choisi garde ses rôles")
	verifier(p.choisir_aventuriers(equipe), "retour au trio initial")
	_verifier_choix(p)
	bande.free()


func _verifier_choix(p: Partie) -> void:
	var a := p.aventure
	verifier(a.carnet.carte(10).vitesse, "chrono du sommet gagné")
	verifier_egal(a.carnet.carte(a.niveau).objectif, "recolte", "défi de récolte sur la carte en cours")
	var automatique := p.prevoir_aventure()
	var priorites := {}
	for uid: int in p.aventuriers:
		priorites[uid] = "recolte"
	verifier_egal(automatique.forces, p.prevoir_aventure(p.aventuriers, priorites).forces,
		"récolte prévue sur la carte libre")
	var premier := p.aventuriers[0]
	verifier(p.choisir_priorite(premier, "combat"), "priorité personnalisée")
	verifier_egal(p.prevoir_aventure().forces, p.prevoir_cartes().forces, "priorité conservée")
	verifier(p.choisir_priorite(premier, "recolte") and a.choisir_carte(10), "boucle manuelle au sommet")
	var manuel := p.prevoir_aventure()
	var cartes := p.prevoir_cartes()
	verifier_egal(manuel.forces, cartes.forces, "priorités normales en boucle manuelle")
	verifier_egal(manuel.duree, cartes.cartes[10].duree, "même chrono prévu dans le carnet")
	var rencontre := a.id_rencontre
	p.avancer(a.repos + manuel.cycle - manuel.repos, true)
	verifier(a.id_rencontre > rencontre and a.repos == manuel.repos, "nouveau tour joué en entier")
	verifier_egal([a.niveau, a.carte_ciblee, a.dernier_gain.recolte_parcours, a.dernier_gain.temps_parcours],
		[10, 10, manuel.recolte_parcours, manuel.duree], "pas de détour automatique en boucle manuelle")


## Deux reprises du même achat, avec les mêmes rôles. Le témoin garde la pièce dans le sac.
func _comparer_brassard(depart: int, id: int) -> Array[int]:
	verifier(jeu.enregistrer(), "enregistrement à la livraison")
	var date := float(Partie.lire_json(fichier).horodatage)
	var temps: Array[int] = []
	for porter: bool in [false, true]:
		var copie := Partie.new()
		copie.charger(fichier, date)
		verifier_egal(copie.vers_dict(), jeu.partie.vers_dict(), "même sauvegarde à la livraison")
		if porter:
			verifier(copie.equiper(3, id), "brassard de la commande équipé")
		var t := depart
		while copie.aventure.boss_vaincus.size() < 10 and t < HUIT_HEURES:
			copie.avancer(1, true)
			t += 1
		verifier_egal([copie.aventure.boss_vaincus.size(), copie.aventuriers, copie.porteur(id)],
			[10, [1, 2, 3], 3 if porter else 0], "dix boss avec le même trio et la même pièce")
		verifier_egal(copie.aventuriers.map(func(uid: int): return copie.trouver(uid).priorite),
			_priorites(copie.aventuriers), "mêmes priorités après les deux reprises")
		temps.append(t)
	verifier(temps[1] < temps[0], "le port du brassard seul accélère la campagne")
	verifier(depart > 0 and depart < 60 and depart < temps[1], "brassard livré dès la première minute")
	print("BRASSARD livré à %d s, dans le sac %d s, porté %d s" % [depart, temps[0], temps[1]])
	return temps


## Chaque pas d'une seconde joue Jeu._suivre_sauvage avant le déplacement de la sauvage.
## Elle marche dès son apparition, puis le suspense démarre au pas qui constate son arrivée.
func _delai_tentative() -> int:
	var regles: Dictionary = jeu.partie.reglages.sauvages
	var distance := Jeu.CreatureJeu.DEMI_LARGEUR + jeu._village() * float(regles.point_rencontre)
	return ceili(distance / float(regles.vitesse_pixels_seconde)) + ceili(regles.suspense_secondes)


func _parcours(v1: bool, optimiser: bool, comparaison: Array[int] = []) -> int:
	_ouvrir(v1)
	var p := jeu.partie
	if optimiser:
		# Même qualité pour la comparaison d'une seule pièce, sans changer les chances de l'atelier.
		p.atelier.hasard.seed = GRAINE
	var brassard := 0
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
	var echeances: Array[int] = []
	var prochaine := 90
	var passages: Array[int] = []
	var tentatives: Array[int] = []
	var sauvages: Array[Dictionary] = []
	var horloge := {"seconde": 0}
	if carnet:
		verifier_egal(p.prochain_sauvage, 90.0, "première sauvage programmée à 90 s")
		p.sauvage_apparue.connect(func(s: Dictionary) -> void:
			verifier(jeu._sauvage != null and is_same(jeu._sauvage_donnees, s), "la sauvage entre sur la bande")
			passages.append(horloge.seconde)
			sauvages.append(s))
		p.sauvage_resolue.connect(func(s: Dictionary, _capturee: bool) -> void:
			var i := tentatives.size()
			verifier(i < sauvages.size() and is_same(sauvages[i], s), "tentative sur la sauvage de ce passage")
			tentatives.append(horloge.seconde))
	var dernier := 0
	var delai_max := 0
	while temps < HUIT_HEURES and a.boss_vaincus.size() < a.niveaux.size():
		var id := a.id_rencontre
		var attaque: bool = a.cible.type == "boss" and a.secondes + 1 == a.secondes_par_coup
		var avant := p.revenus() if attaque else {}
		horloge.seconde = temps + 1
		_avancer()
		temps += 1
		if carnet and temps == prochaine:
			# Partie reprogramme le compteur avant le signal, même si ce dernier manque.
			echeances.append(temps)
			var intervalle := ceili(p.prochain_sauvage)
			verifier(intervalle >= 1200 and intervalle <= 2400, "intervalle sauvage de %d s" % intervalle)
			prochaine = temps + intervalle
		if not v1 and dernier == 0 and not a.boss_vaincus.is_empty():
			_verifier_premier_boss(p, temps)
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
		if recettes.size() < p.atelier.recettes.size():
			for cle: String in p.atelier.recettes:
				if not recettes.has(cle) and p.peut_payer(p.atelier.recettes[cle].cout):
					recettes[cle] = temps
					if optimiser and cle == "brassard":
						verifier(p.fabriquer(cle), "brassard payé avec le butin")
						brassard = p.atelier.file.back().id
		if brassard != 0 and p.atelier.pieces.has(brassard) and p.porteur(brassard) == 0:
			verifier_egal(p.atelier.pieces[brassard], "brassard", "livraison de la commande")
			verifier_egal(p.atelier.rang(brassard), 0, "comparaison avec un brassard commun")
			verifier_egal(temps - recettes.brassard, int(p.atelier.recettes.brassard.secondes),
				"délai de la commande unique selon la recette")
			comparaison.assign(_comparer_brassard(temps, brassard))
			verifier(p.equiper(3, brassard), "brassard équipé")
		if carnet and nurserie == 0 and p.prevoir_reproduction(4, 5).refus == "":
			nurserie = temps
	verifier_egal(a.boss_vaincus.size(), 10, "victoire sur le dernier boss")
	verifier_egal(p.creatures.filter(func(c: Dictionary) -> bool: return c.boss).size(), 10, "dix captures uniques")
	verifier_egal(recettes.size(), p.atelier.recettes.size(), "aucune recette inabordable")
	verifier(p.steam.fiches().is_empty() and jeu._service.tirages_demandes == 0, "victoire sans Steam")
	if not v1:
		verifier_egal([p.aventuriers, _priorites(p.aventuriers)], [[1, 2, 3], ["recolte", "combat", "combat"]], "même trio et mêmes rôles")
	_verifier_sac(p, {brassard: "brassard"} if optimiser else {})
	if optimiser:
		verifier_egal(p.porteur(brassard), 3, "brassard toujours porté au dixième boss")
	if v1:
		verifier_egal(p.trouver(89).espece, "capioche", "l'œuf v1 a éclos au bon identifiant")
		verifier_egal(p.trouver(7).variante, 3, "la variante v1 est toujours locale")
	if carnet:
		var delai := _delai_tentative()
		# Finir un passage à cheval sur le dernier boss sans prolonger le chrono de campagne.
		if not passages.is_empty():
			var fin: int = passages.back() + delai
			while horloge.seconde < fin:
				horloge.seconde += 1
				_avancer()
		print("SAUVAGES passages ", passages, " tentatives ", tentatives, " échéances ", echeances)
		verifier(not passages.is_empty() and passages[0] == 90, "première sauvage à 90 s")
		verifier_egal(passages, echeances, "une apparition à chaque échéance jusqu'au dixième boss")
		verifier_egal(tentatives.size(), passages.size(), "exactement une tentative par passage, première comprise")
		for i: int in mini(passages.size(), tentatives.size()):
			verifier_egal(tentatives[i] - passages[i], delai, "marche et suspense de la sauvage %d" % (i + 1))
		verifier(delai_max <= 600, "aucun palier de plus de dix minutes par défaut")
		verifier(nurserie > 0, "deux parents éligibles et deux plats produits")
		verifier(not jeu.croisement.resultat.is_empty() and jeu.croisement.classement.size() == 4, "duel et classement locaux")
		print("PARCOURS accès (s) ", recettes, " nurserie ", nurserie, " défaites ", defaites, " palier max ", delai_max)
		_depenser_les_gains(p)
	bande.free()
	return temps


## Toutes les dépenses sont cumulées sur la partie qui vient de gagner. Les deux premiers paliers
## et les recettes T1–T2 se paient sur la première campagne ; les paliers 4 à 10 et le T3 sont des
## objectifs longs : refusés sans dette tant que le stock manque.
func _depenser_les_gains(p: Partie) -> void:
	for poste: String in p.village.niveaux:
		for palier: int in 2:
			verifier(p.ameliorer(poste), "%s amélioration %d" % [poste, palier + 1])
	var commandes := {}
	for palier: int in [1, 2, 3]:
		for recette: String in p.atelier.recettes:
			if p.atelier.palier(recette) != palier:
				continue
			var payee := p.fabriquer(recette)
			verifier(payee or palier == 3, "payer " + recette)
			if payee:
				commandes[p.atelier.file.back().id] = recette
				jeu._process(p.atelier.recettes[recette].secondes)
	_verifier_sac(p, commandes)
	verifier(commandes.size() >= 16, "T1 et T2 livrés sur la première campagne")
	for poste: String in p.village.niveaux:
		var offre := p.village.amelioration(poste)
		if not offre.is_empty() and not p.peut_payer(offre.cout):
			verifier(not p.ameliorer(poste), "%s palier long refusé sans dette" % poste)
	# Une équipe de passage arrive au hasard et retient ses adversaires : la nurserie les prend après le duel.
	for seconde: int in 120:
		if "duel" not in [p.refus_parent(4), p.refus_parent(5)]:
			break
		_avancer()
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
	print("BOSS %4d s %s +%d %s +%s XP, %s %.2f -> %.2f/h" % [temps, c.espece, gain.quantite,
		p.ressource_du_poste(gain.poste), gain.xp, metier, avant[metier], apres])


func test_reprise_apres_victoire_equipement_et_huit_heures() -> void:
	_ouvrir()
	var p := jeu.partie
	_verifier_premier_boss(p, jusqu_au_boss(p, 1, _avancer))
	var copie := Partie.new()
	var date := float(Partie.lire_json(fichier).horodatage)
	copie.charger(fichier, date)
	verifier_egal(copie.prochain_sauvage, p.prochain_sauvage, "sauvegarde de victoire après la seconde entière")
	verifier_egal(copie.aventure.vers_dict(), p.aventure.vers_dict(), "aucune seconde victoire à la reprise")
	verifier(p.fabriquer("brassard"), "première recette")
	var brassard: int = p.atelier.file.back().id
	jeu._process(p.atelier.recettes.brassard.secondes)
	verifier(p.equiper(3, brassard), "première pièce attribuée")
	for i: int in 250:
		if p.prevoir_reproduction(4, 5).refus == "":
			break
		_avancer()
	verifier(p.reproduire(4, 5) and p.fabriquer("panier"), "nurserie et atelier payés ensemble")
	var panier: int = p.atelier.file.back().id
	jeu._process(2.5)
	# Horloge de test en avance sur l'heure murale : la réouverture immédiate
	# ne crédite pas le temps que le banc passe à jouer la branche continue.
	date += HUIT_HEURES
	var pause := fichier + ".pause"
	verifier(p.sauvegarder(pause, date), "pause en pleine fabrication")
	var initial := p.aventure.vers_dict()
	var acquis := butin.duplicate(true)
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
	verifier_egal([long.porteur(brassard), long.porteur(panier), long.atelier.file.size()], [3, 0, 0],
		"une seule pièce au bon porteur, commande terminée")
	_verifier_sac(long, {brassard: "brassard", panier: "panier"}, acquis)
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


## La sauvage passe et s'échappe. Ces scénarios dépendent des identifiants des
## parents (leur potentiel) ou du nombre exact de créatures après les rejeux.
func _ouvrir_avec_fuite() -> void:
	_ouvrir()
	jeu.partie.reglages.capture.chance_min = 0.0
	jeu.partie.reglages.capture.chance_max = 0.0


func test_heriter_du_combat_et_du_metier_sans_achat() -> void:
	_ouvrir_avec_fuite()
	var p := jeu.partie
	sans_chance(p)
	jusqu_au_boss(p, 6, _avancer)
	if not p.aventure.boss_vaincus.has_all(["ornisoc", "ratelou"]):
		verifier(false, "Ornisoc et Râtelou capturés avant la nurserie")
		bande.free()
		return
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
			_avancer()
		bebe = p.creatures.back()
		verifier(bebe.has("ascendance") and bebe.espece == a.espece and bebe.variante == 0, "bébé commun local")
		if bebe.potentiel.combat == 100 and bebe.potentiel[poste] == 100 \
				and bebe.ascendance.sources.combat != bebe.ascendance.sources[poste]:
			break
		if bebe.potentiel[poste] > a.potentiel[poste]:
			a = bebe
	if not bebe.is_empty():
		verifier_egal([bebe.potentiel.combat, bebe.potentiel[poste]], [100, 100], "deux maxima hérités")
		verifier(bebe.ascendance.sources.combat != bebe.ascendance.sources[poste], "un point fort de chaque parent")
		jeu.enregistrer()
		var copie := Partie.new()
		sans_chance(copie)
		copie.charger(fichier, float(Partie.lire_json(fichier).horodatage))
		verifier_egal(copie.trouver(bebe.uid).ascendance, bebe.ascendance, "parenté relue")
		print("HERITAGE ", poste, " et combat ", bebe.potentiel, " en ", generations, " naissances, ", bebe.ascendance.sources)
	bande.free()


func test_rejouer_le_meme_niveau_ne_cumule_ni_boss_ni_stocks_sans_fin() -> void:
	_ouvrir_avec_fuite()
	var p := jeu.partie
	sans_chance(p)
	var a := p.aventure
	for i: int in 90:
		_avancer()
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
			_avancer()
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


func test_boucle_redemarrage_et_reprise_du_filon_sans_victoire_en_double() -> void:
	var cas := Marche.new()
	cas._ouvrir()
	cas._vaincre()
	cas.faux.run_callbacks()
	var p := cas.jeu.partie
	sans_chance(p)
	var a := p.aventure
	# Suspendre le deuxième filon à un coup du paiement.
	for i: int in 120:
		if a.etape == 3 and a.restant < a.cible.total and a.secondes == 2:
			break
		cas.jeu._process(1.0)
	var filon := [a.niveau, a.etape, a.restant, a.vie, a.secondes]
	verifier(a.niveau == 2 and a.etape == 3 and a.restant < a.cible.total, "filon de minerai entamé")
	var stock := p.ressources.duplicate()
	var prevu: int = a.butin(a.etape, p.prevoir_aventure().forces.mine)
	verifier(a.choisir_carte(1), "une seule consigne de récolte")
	verifier_egal([a.etape, a.secondes, a.restant, p.ressources], [0, 0, a.cible.total, stock], "aucun transfert")
	var ids: Array[int] = []
	for tour: int in 3:
		cas._vaincre()
		cas.faux.run_callbacks()
		ids.append(a.dernier_gain.id_rencontre)
		verifier_egal([a.niveau, a.carte_ciblee, a.dernier_gain.capture, p.creatures.size()],
			[1, 1, false, 4], "même destination et une seule capture")
		verifier_egal(cas.faux.nombre_appels("triggerItemDrop"), tour + 2, "une demande par victoire")
	verifier(ids[0] < ids[1] and ids[1] < ids[2], "combats distincts")
	cas.jeu._process(a.repos + 4.25)
	var en_cours := p.vers_dict()
	cas._fermer()
	# Relire le fichier produit par la fermeture, avant le rattrapage du village à l'ouverture.
	var temoin := Partie.new()
	sans_chance(temoin)
	temoin.charger(cas.chemin, Partie.lire_json(cas.chemin).horodatage)
	verifier_egal(temoin.vers_dict(), en_cours, "trio, stocks, cible et deux rencontres enregistrés par la scène")
	cas.service = Marche.ServiceObserve.new(Marche.Faux.schema_du_jeu())
	verifier(cas.service.brancher_steam(cas.faux, Marche.Faux.APP_DU_JEU), "nouvelle session simulée")
	cas.faux.run_callbacks()
	cas._ouvrir(false)
	p = cas.jeu.partie
	a = p.aventure
	verifier_egal([a.vers_dict(), p.aventuriers, p.fraction_seconde, p.hasard.state],
		[en_cours.aventure, en_cours.aventuriers, en_cours.fraction_seconde, temoin.hasard.state],
		"même aventure et même prochain tirage après le redémarrage")
	verifier_egal(cas.faux.nombre_appels("triggerItemDrop"), 4, "aucun tirage à la reprise")
	cas._vaincre()
	cas.faux.run_callbacks()
	verifier_egal([a.niveau, a.carte_ciblee, p.creatures.size()], [1, 1, 4], "quatrième tour sans intervention")
	var repos := a.repos
	stock = p.ressources.duplicate()
	a.reprendre_progression()
	verifier_egal([a.niveau, a.etape, a.restant, a.vie, a.secondes], filon, "retour exact au filon suspendu")
	verifier_egal([a.repos, p.ressources, cas.faux.nombre_appels("triggerItemDrop")], [repos, stock, 5],
		"ni repos escamoté ni paiement ni tirage au changement")
	cas.jeu._process(repos)
	verifier_egal([a.niveau, a.etape, a.restant, a.vie, a.secondes], filon, "pas de coup pendant le repos")
	for uid: int in p.aventuriers:
		p.choisir_priorite(uid, "recolte")
	cas.jeu._process(1.0)
	verifier_egal([a.etape, a.dernier_gain.credite, p.ressources.minerai - stock.minerai],
		[4, float(prevu), float(prevu)], "une seule prise au tarif du filon commencé")
	cas._vaincre()
	verifier_egal([a.niveau, a.etape, a.carte_ciblee, a.boss_vaincus.size(), p.creatures.size()],
		[3, 0, 0, 2, 5], "le boss interrompu a sa capture puis ouvre la troisième carte")
	verifier_egal([cas.service.demandes, cas.faux.nombre_appels("triggerItemDrop")],
		[["tricopaga", "capioche"], 6], "quatre rejeux et deux premières victoires")
	print("CIBLAGE 1, trois tours ", ids, ", redémarrage, tour 4, reprise ", filon,
		", niveau ", a.niveau, ", captures ", a.boss_vaincus.size(), ", appels simulés ", cas.faux.nombre_appels("triggerItemDrop"))
	cas._fermer()
	echecs.append_array(cas.echecs)


func test_acheter_des_exemplaires_ne_donne_ni_points_ni_combattant_supplementaire() -> void:
	var cas := Marche.new()
	cas.faux.classements = {Jeu.Service.CLASSEMENT_EQUIPE: 77}
	cas._ouvrir()
	cas._vaincre()
	var p := cas.jeu.partie
	sans_chance(p)
	var score := Jeu.Service.score_equipe(p.creatures)
	var equipe := Fantome.resumer(p.creatures)
	cas.faux.inventaire = [cas._item(101), cas._item(102, Marche.BOSS, 3)]
	cas._lecture()
	var mon := p.trouver(p.aventure.boss_vaincus[Marche.BOSS])
	var shiny := cas._instance(101)
	verifier_egal([p.creatures.size(), p.steam.fiches().size()], [4, 2], "deux apparences et une seule capture")
	verifier(p.steam.porter(p, shiny.uid, mon.uid), "première apparence portée")
	verifier(p.steam.porter(p, cas._instance(102).uid, mon.uid), "remplacement par la seconde")
	verifier_egal(Jeu.Service.score_equipe(p.creatures), score, "aucun point acheté")
	cas.service.envoyer_score_equipe(p.creatures)
	verifier_egal(cas.faux.scores_envoyes, [score], "même score envoyé au classement simulé")
	verifier_egal(Fantome.resumer(p.creatures), equipe, "pas de place de duel achetée")
	p.gagner_xp(shiny, p.xp_pour_niveau(1))
	verifier(not shiny.has("xp") and Jeu.Service.score_equipe(p.creatures) == score, "aucun niveau sur l'objet")
	p.gagner_xp(mon, p.xp_pour_niveau(mon.niveau))
	verifier_egal(Jeu.Service.score_equipe(p.creatures), score + 1, "seul le niveau gagné compte")
	verifier_egal(Fantome.resumer(p.creatures).size(), equipe.size(), "un seul emplacement pour ce boss")
	cas._fermer()
	echecs.append_array(cas.echecs)
