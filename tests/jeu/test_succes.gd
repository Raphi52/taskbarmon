## Les succès (scripts/jeu/succes.gd) : gagnés par le jeu lui-même, jamais perdus, annoncés une fois, et la liste à
## recopier sur Steamworks (steam/A-FAIRE-PAR-RAPHAEL.md) identique à celle du jeu.
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Jeu := preload("res://scripts/jeu/jeu.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const Succes := preload("res://scripts/jeu/succes.gd")
const PageSucces := preload("res://scripts/interface/succes.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Duel := preload("res://scripts/croisement/duel.gd")
const EquipeFantome := preload("res://scripts/croisement/equipe_fantome.gd")
const Service := preload("res://scripts/en_ligne/service_en_ligne.gd")
const Faux := preload("res://tests/steam/faux_steam.gd")
const LISTE_STEAM := "res://steam/A-FAIRE-PAR-RAPHAEL.md"
const JOUEUR := [{"espece": "baobo", "variante": 0, "niveau": 1}]

var bande: Node
var jeu: Jeu
var service: Service


func _neuve() -> Partie:
	var p := Partie.new()
	p.hasard.seed = 13
	p.hasard_butin.seed = 13
	DepartTrio.nouvelle(p)
	return p


func _gagne(p: Partie, id: String) -> void:
	verifier(p.succes.acquis.has(id), id + " gagné")


## Un vrai duel de scripts/croisement/duel.gd, inscrit au journal comme à la fin d'un passage.
func _duel(p: Partie, nom: String, equipe: Array) -> String:
	var regles: Dictionary = Partie.lire_json(Succes.CHEMIN_CROISEMENT)
	var mienne := EquipeFantome.resumer(p.creatures)
	var resultat := Duel.jouer(mienne, equipe, regles.duel, 10)
	p.duels.enregistrer(nom, mienne, equipe, 10, resultat, {})
	return resultat.vainqueur


func _fabriquer(p: Partie, qualite: String, nombre := 1) -> Array:
	for q: Dictionary in p.atelier.qualites:
		q.chances = [100 if q.id == qualite else 0]
	for nom: String in p.ressources:
		p.ressources[nom] = maxf(p.ressources[nom], 900.0)
	var avant := p.atelier.pieces.keys()
	verifier(p.fabriquer("brassard", nombre), "commande " + qualite)
	p.avancer(12.0 * nombre, true)
	return p.atelier.pieces.keys().filter(func(id: int) -> bool: return not avant.has(id) and p.atelier.pieces[id] == "brassard")


func test_chaque_succes_gagne_par_son_vrai_declencheur_puis_relu() -> void:
	var p := _neuve()
	var annonces := [0]
	p.succes_gagnes.connect(func() -> void: annonces[0] += 1)
	verifier(p.succes.acquis.is_empty(), "une partie neuve n'a rien gagné")
	jusqu_au_boss(p, 1)
	verifier_egal(p.succes.acquis.keys(), ["SUCCES_PREMIER_BOSS"], "le premier boss, et lui seul")
	verifier_egal(p.succes.avancement(p, "SUCCES_DIX_BOSS"), 1, "avancement visible")
	# Atelier : chaque qualité sort de la file, comme en jeu.
	var communes := _fabriquer(p, "commun", 3)
	verifier_egal(p.succes.acquis.size(), 1, "une pièce commune ne compte pas")
	verifier(p.fusionner(communes[0]), "fusion payée")
	_gagne(p, "SUCCES_FUSION")
	for cas: Array in [["rare", "SUCCES_PIECE_RARE"], ["epique", "SUCCES_PIECE_EPIQUE"], ["legendaire", "SUCCES_PIECE_LEGENDAIRE"]]:
		verifier(not p.succes.acquis.has(cas[1]), cas[1] + " pas encore gagné")
		_fabriquer(p, cas[0])
		_gagne(p, cas[1])
	# Village : sauvage, nurserie, combinateur.
	p.reglages.capture.chance_min = 0.0
	p.reglages.capture.chance_max = 0.0
	p.tenter_capture({"espece": "baobo", "niveau": 1})
	verifier(not p.succes.acquis.has("SUCCES_SAUVAGE"), "une sauvage qui repart ne compte pas")
	p.reglages.capture.chance_min = 1.0
	p.reglages.capture.chance_max = 1.0
	for i: int in 5:
		p.tenter_capture({"espece": "baobo", "niveau": 1})
	_gagne(p, "SUCCES_SAUVAGE")
	var libres: Array[int] = []
	for c: Dictionary in p.creatures:
		if c.espece == "baobo":
			libres.append(c.uid)
	p.ressources.plats = 50.0
	verifier(p.reproduire(libres[0], libres[1]), "deux parents")
	p.avancer(float(p.reglages.nurserie.duree_secondes), true)
	_gagne(p, "SUCCES_NAISSANCE")
	verifier(not p.combiner(p.plus_faibles("baobo")).is_empty(), "trois Mons combinés")
	_gagne(p, "SUCCES_COMBINAISON")
	# Duels : une équipe d'exemple du mode local n'est pas un joueur.
	var exemple: Dictionary = Partie.lire_json(Succes.CHEMIN_CROISEMENT).exemples[0]
	for c: Dictionary in p.creatures:
		p.gagner_xp(c, p.xp_pour_niveau(1) + p.xp_pour_niveau(2) + p.xp_pour_niveau(3) + p.xp_pour_niveau(4) + p.xp_pour_niveau(5))
	verifier_egal(_duel(p, exemple.nom, EquipeFantome.depuis_octets(EquipeFantome.vers_octets(exemple.equipe),
		PackedStringArray(p.especes.keys()), 30)), Duel.VAINQUEUR_JOUEUR, "exemple battu")
	verifier(not p.succes.acquis.has("SUCCES_DUEL"), "battre un exemple ne donne rien")
	verifier_egal(_duel(p, "Titan", [{"espece": "baobo", "variante": 0, "niveau": 30}]), Duel.VAINQUEUR_FANTOME, "défaite")
	verifier(not p.succes.acquis.has("SUCCES_DUEL"), "une défaite ne donne rien")
	verifier_egal(_duel(p, "Nadia", JOUEUR), Duel.VAINQUEUR_JOUEUR, "un joueur battu")
	_gagne(p, "SUCCES_DUEL")
	# Rare : un objet que l'inventaire Steam confirme.
	var faux := Faux.new()
	service = Service.new(Faux.schema_du_jeu())
	faux.inventaire = [{"item_id": 1, "item_definition": service.rare_vers_objet("baobo", 1), "flags": 0, "quantity": 1}]
	service.brancher_steam(faux, Faux.APP_DU_JEU)
	p.steam.synchroniser(p, service)
	verifier(not p.succes.acquis.has("SUCCES_RARE"), "rien avant la lecture de l'inventaire")
	faux.run_callbacks()
	p.steam.synchroniser(p, service)
	_gagne(p, "SUCCES_RARE")
	service.free()
	# Aventure : évolution, niveau 30, dix boss, carnet, puis les paliers, toujours en jouant.
	for uid: int in p.aventuriers:
		var c := p.trouver(uid)
		while c.niveau < 30:
			p.gagner_xp(c, p.xp_pour_niveau(c.niveau))
			if c.niveau == 9:
				verifier(not p.succes.acquis.has("SUCCES_EVOLUTION") or uid != p.aventuriers[0], "pas avant l'évolution")
	_gagne(p, "SUCCES_EVOLUTION")
	_gagne(p, "SUCCES_NIVEAU_30")
	jusqu_au_boss(p, 10)
	_gagne(p, "SUCCES_DIX_BOSS")
	var secondes := 0
	while secondes < 40000 and p.aventure.ascension_max < 10:
		p.avancer(1.0, true)
		secondes += 1
		if p.aventure.ascension_max == 4:
			verifier(not p.succes.acquis.has("SUCCES_ASCENSION_5"), "palier 5 pas encore ouvert")
	print("SUCCES : palier %d en %d s, carnet %d/30" % [p.aventure.ascension_max, secondes, p.aventure.carnet.total()])
	for id: String in ["SUCCES_TAMPONS", "SUCCES_ASCENSION_2", "SUCCES_ASCENSION_5", "SUCCES_ASCENSION_10"]:
		_gagne(p, id)
	verifier(not p.succes.acquis.has("SUCCES_COLLECTION"), "des espèces manquent")
	for espece: String in p.especes:
		p.ajouter_creature(espece, 1, 0, "eclosion")
	_gagne(p, "SUCCES_COLLECTION")
	verifier(Succes.LISTE.size() >= 16, "au moins seize succès")
	verifier_egal(p.succes.acquis.size(), Succes.LISTE.size(), "tous gagnés en jouant")
	verifier(annonces[0] >= 16, "chaque gain est signalé (%d)" % annonces[0])
	# Relecture, y compris quand l'état qui les a mérités a disparu.
	var chemin := "user://tests/succes-%d.json" % Time.get_ticks_usec()
	verifier(p.sauvegarder(chemin, 0.0), "partie écrite")
	var relue := Partie.new()
	relue.charger(chemin, 0.0)
	verifier_egal(relue.succes.acquis, p.succes.acquis, "tous relus")
	verifier(relue.succes.a_annoncer.is_empty(), "aucune annonce rejouée")
	var videe := p.vers_dict()
	videe.atelier = {}
	videe.duels = []
	videe.fondus = {}
	videe.creatures = videe.creatures.slice(0, 3)
	relue.depuis_dict(videe)
	relue.relever_succes()
	verifier_egal(relue.succes.acquis.size(), Succes.LISTE.size(), "un succès gagné ne se perd pas")
	for fichier: String in [chemin, chemin + ".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(fichier))


func test_fusionner_tout_compte_aussi_et_un_etat_abime_est_ignore() -> void:
	var p := _neuve()
	_fabriquer(p, "commun", 3)
	verifier_egal(p.fusionner_tout(), 1, "un lot fondu")
	_gagne(p, "SUCCES_FUSION")
	for abime: Variant in [null, 3, "SUCCES_DUEL", {"SUCCES_DUEL": true}, [7, null, "SUCCES_INCONNU"]]:
		p.succes.depuis_dict(abime)
		verifier(p.succes.acquis.is_empty(), "valeur ignorée : %s" % [abime])


func test_la_demo_ne_donne_rien() -> void:
	var p := Partie.new()
	p.demonstration = true
	DepartTrio.nouvelle(p)
	jusqu_au_boss(p, 1)
	_fabriquer(p, "legendaire")
	p.reglages.capture.chance_min = 1.0
	p.reglages.capture.chance_max = 1.0
	p.tenter_capture({"espece": "baobo", "niveau": 12})
	verifier(p.succes.acquis.is_empty() and p.succes.a_annoncer.is_empty(), "aucun succès en démo")


# --- Sur la bande ----------------------------------------------------------------------------------------------------

func _monter(chemin: String) -> void:
	var ancien: String = ProjectSettings.get_setting(Jeu.REGLAGE_SAUVEGARDE)
	ProjectSettings.set_setting(Jeu.REGLAGE_SAUVEGARDE, chemin)
	bande = (load("res://scenes/bande.tscn") as PackedScene).instantiate()
	jeu = bande.get_node("Jeu")
	jeu._service = service
	jeu.facteur_temps = 0.0
	(Engine.get_main_loop() as SceneTree).root.add_child(bande)
	DepartTrio.completer(bande.get_node("Jeu").partie)
	ProjectSettings.set_setting(Jeu.REGLAGE_SAUVEGARDE, ancien)


## Joue la bande jusqu'au prochain repos compris, et rend chaque annonce de succès vue, avec ce qu'elle contient.
func _repos_suivant() -> Array:
	var p := jeu.partie
	var vues := []
	p.avancer(float(p.aventure.repos), true)
	jeu._process(0.05)
	while p.aventure.repos == 0:
		p.avancer(1.0, true)
	for i: int in 180:
		jeu._process(0.05)
		var annonce := jeu.affichage._succes_annonces.duplicate() if jeu.affichage._annonce_visible() == "succes" else []
		if not annonce.is_empty() and (vues.is_empty() or vues[-1] != annonce):
			vues.append(annonce)
	return vues


func test_ancienne_sauvegarde_creditee_en_une_seule_annonce() -> void:
	# Une partie avancée, écrite par une version qui ne connaissait pas les succès.
	var p := _neuve()
	jusqu_au_boss(p, 3)
	_fabriquer(p, "epique")
	var c := p.trouver(1)
	while c.niveau < 10:
		p.gagner_xp(c, p.xp_pour_niveau(c.niveau))
	var ancienne := p.vers_dict()
	ancienne.erase("succes")
	ancienne.erase("sauvage_deja_venue")
	ancienne.horodatage = Time.get_unix_time_from_system()
	var dossier := "user://tests/succes-%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(dossier)
	var chemin := dossier.path_join("partie.json")
	Partie.ecrire_json(chemin, ancienne, true)
	# L'étoile d'une rare déjà vendue ne reste que dans la collection du profil.
	Partie.ecrire_json(dossier.path_join("collection.json"), {"vues": [], "obtenues": ["baobo"], "rares": ["baobo:1"]}, true)
	_monter(chemin)
	var merites: Array[String] = ["SUCCES_PREMIER_BOSS", "SUCCES_EVOLUTION", "SUCCES_PIECE_RARE", "SUCCES_PIECE_EPIQUE", "SUCCES_RARE"]
	var recus: Array = jeu.partie.succes.acquis.keys()
	recus.sort()
	merites.sort()
	verifier_egal(recus, merites, "exactement ce que la partie prouve")
	verifier_egal(jeu.partie.succes.a_lire.size(), 5, "coupe allumée sur la patte")
	var fenetre := bande.get_window()
	var avant := fenetre.gui_get_focus_owner()
	var vues := _repos_suivant()
	verifier_egal(vues.size(), 1, "une seule annonce")
	if vues.size() == 1:
		verifier_egal(vues[0].size(), 5, "elle réunit les cinq")
	verifier(fenetre.gui_get_focus_owner() == avant and not bande.get_node("Interface").panneau_ouvert(), "aucun focus pris, rien d'ouvert")
	verifier_egal(_repos_suivant(), [], "jamais répétée")
	jeu.enregistrer()
	bande.free()
	_monter(chemin)
	verifier_egal([jeu.partie.succes.acquis.size() >= 5, jeu.partie.succes.a_annoncer], [true, []], "relus sans nouvelle annonce")
	bande.free()
	for fichier: String in DirAccess.get_files_at(dossier):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(dossier.path_join(fichier)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(dossier))


func test_une_annonce_interrompue_revient_au_repos_suivant() -> void:
	effacer_partie_de_test()
	_monter(ProjectSettings.get_setting(Jeu.REGLAGE_SAUVEGARDE))
	jeu.partie.succes.a_annoncer.assign(["SUCCES_DUEL"])
	jeu.affichage.reveler("baobo", 1, true)
	jeu.affichage._duree_revelation = 60.0
	verifier_egal(_repos_suivant(), [], "une révélation garde la bande pour elle")
	verifier(jeu.partie.succes.a_annoncer.has("SUCCES_DUEL"), "l'annonce attend")
	jeu.affichage.effacer_revelation()
	var vues := _repos_suivant()
	verifier(vues.size() == 1 and vues[0].has("SUCCES_DUEL"), "montrée au repos suivant")
	bande.free()
	effacer_partie_de_test()


func test_le_jeu_envoie_a_steam_les_succes_du_bon_profil() -> void:
	var faux := Faux.new()
	faux.succes_declares = Succes.LISTE.keys()
	service = Service.new(Faux.schema_du_jeu())
	service.brancher_steam(faux, Faux.APP_DU_JEU)
	var dossier := "user://tests/succes-steam-%d" % Time.get_ticks_usec()
	_monter(dossier.path_join("partie.json"))
	faux.run_callbacks()
	jusqu_au_boss(jeu.partie, 1)
	faux.run_callbacks()
	var premier := faux.mon_id
	verifier_egal(faux.succes_par_compte, {premier: {"SUCCES_PREMIER_BOSS": true}}, "envoyé dès qu'il est gagné")
	faux.mon_id = premier + 1
	service._process(2.0)
	verifier(jeu.partie.succes.acquis.is_empty(), "le second compte a sa propre partie")
	jeu._envoyer_succes()
	faux.run_callbacks()
	verifier(not faux.succes_par_compte.has(premier + 1), "il ne reçoit rien du premier")
	faux.mon_id = premier
	service._process(2.0)
	_gagne(jeu.partie, "SUCCES_PREMIER_BOSS")
	bande.free()
	service.free()


# --- La page et la liste Steamworks ----------------------------------------------------------------------------------

func test_la_page_montre_gagne_a_gagner_et_avancement_dans_les_trois_langues() -> void:
	var avant := TranslationServer.get_locale()
	var p := _neuve()
	jusqu_au_boss(p, 2)
	var page := PageSucces.new(p)
	page.theme = PageSucces.Style.theme()
	page.hide()
	(Engine.get_main_loop() as SceneTree).root.add_child(page)
	for code: String in Langues.CODES:
		Langues.choisir(code)
		p.succes.a_lire.assign(["SUCCES_PREMIER_BOSS"])
		page.show()
		verifier(p.succes.a_lire.is_empty(), "la lecture éteint la coupe")
		verifier_egal(page._cases.size(), Succes.LISTE.size(), "tous les succès")
		verifier(page._total.text.contains("1/%d" % Succes.LISTE.size()), "total " + page._total.text)
		verifier_egal([page._cases.SUCCES_PREMIER_BOSS.etat.text, page._cases.SUCCES_DUEL.etat.text, page._cases.SUCCES_DIX_BOSS.etat.text],
			[Langues.texte("SUCCES_NOUVEAU"), Langues.texte("SUCCES_A_GAGNER"), "2/10"], "les trois états " + code)
		for id: String in page._cases:
			var pose: Dictionary = page._cases[id]
			verifier(Rect2(Vector2.ZERO, page.size).encloses(pose.case.get_rect()), id + " dans la page")
			for l: Label in [pose.nom, pose.etat, pose.aide]:
				var taille := l.get_theme_font_size("font_size")
				var large := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
				verifier(taille >= 11 and large <= l.size.x + 1, "%s lisible : %s (%d px)" % [code, l.text, taille])
		page.hide()
	page.free()
	TranslationServer.set_locale(avant)


func test_la_liste_steamworks_est_celle_du_jeu() -> void:
	var avant := TranslationServer.get_locale()
	var lignes := {}
	for ligne: String in FileAccess.get_file_as_string(LISTE_STEAM).split("\n"):
		if ligne.begins_with("| `"):
			var cases := Array(ligne.strip_edges().trim_prefix("|").trim_suffix("|").split("|")).map(
				func(c: String) -> String: return c.strip_edges())
			var id: String = cases[0].trim_prefix("`").trim_suffix("`")
			verifier(not lignes.has(id), "identifiant en double : " + id)
			lignes[id] = cases.slice(1)
	for id: String in Succes.LISTE:
		verifier(lignes.has(id), "%s est dans le jeu et absent de %s" % [id, LISTE_STEAM])
		var attendu := []
		for code: String in ["en", "fr", "zh_CN"]:
			Langues.choisir(code)
			attendu.append_array([Langues.texte(id), Langues.texte(Succes.LISTE[id].aide)])
		verifier_egal(lignes.get(id), attendu, "noms et descriptions de " + id)
	for id: String in lignes:
		verifier(Succes.LISTE.has(id), "%s est dans la liste et n'existe plus dans le jeu" % id)
	TranslationServer.set_locale(avant)
