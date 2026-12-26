## Même souris locale que les tests de dépôt : aucun appel direct aux actions des boutons.
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Souris := preload("res://tests/interface/test_village.gd")
const Panneau := preload("res://scripts/interface/panneau.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const Langues := preload("res://scripts/interface/langues.gd")

var cas := Souris.new()
var p := cas.p
var vue := cas.panneau
var e: Panneau.Expedition
var langue := TranslationServer.get_locale()


func _debut(neuve := true) -> void:
	Langues.choisir("fr")
	cas._monter()
	if neuve:
		DepartTrio.nouvelle(p)
	cas._cliquer(vue._boutons_onglets[Panneau.Onglet.EXPEDITION])
	e = vue.expedition
	verifier(e.is_visible_in_tree(), "page principale visible")


func _fin() -> void:
	cas._demonter()
	TranslationServer.set_locale(langue)


func _clic(id: String) -> void:
	var b: Button = e._boutons[id]
	verifier(b.is_visible_in_tree() and not b.disabled, "clic possible sur " + id)
	cas._cliquer(b)


## Les rôles se règlent dans Mon équipe. Le brouillon revient avec le joueur dans Expédition.
func _role(role: String, i: int) -> void:
	_clic("modifier")
	cas._cliquer(vue.mon_equipe._boutons["place%d" % i])
	cas._cliquer(vue.mon_equipe._boutons[role])
	cas._cliquer(vue.mon_equipe._boutons.expedition)


func _appliquer() -> void:
	_clic("modifier")
	cas._cliquer(vue.mon_equipe._boutons.appliquer)
	cas._cliquer(vue.mon_equipe._boutons.expedition)


## Choix de Raphaël, 2026-12-25 : Expédition prépare la carte, Mon équipe seule règle et confirme le groupe.
func test_roles_et_appliquer_restent_dans_mon_equipe_et_un_seul_avancer() -> void:
	_debut()
	var t := vue.mon_equipe
	for code: String in Langues.CODES:
		Langues.choisir(code)
		for cle: String in ["EXP_AVANCER", "EXP_RESTER"]:
			_clic("avancer" if cle == "EXP_AVANCER" else "rester")
			vue.rafraichir()
			var mode := Langues.texte(cle, [1] if cle == "EXP_AVANCER" else [])
			var textes := e._preparation.find_children("*", "", true, false).filter(func(c: Node) -> bool:
				return (c is Button or c is Label) and c.is_visible_in_tree())
			verifier_egal(textes.filter(func(c: Control) -> bool: return mode in c.get("text")).size(), 1, code + " une seule fois : " + mode)
			for interdit: String in ["EXP_COMBAT", "EXP_RECOLTE", "EQUIPE_APPLIQUER"]:
				verifier(not textes.any(func(c: Control) -> bool: return c is Button and c.text == Langues.texte(interdit)),
					code + " bouton réservé à Mon équipe : " + interdit)
		_clic("modifier")
		for id: String in ["combat", "recolte", "appliquer"]:
			verifier(t._boutons[id].is_visible_in_tree(), code + " toujours dans Mon équipe : " + id)
		cas._cliquer(t._boutons.expedition)
	_role("recolte", 1)
	var uid: int = p.aventuriers[1]
	_clic("lancer")
	verifier_egal([p.aventure.carte_ciblee, p.trouver(uid).priorite, e.priorites], [1, "combat", {uid: "recolte"}],
		"lancer change la carte, le rôle attend toujours")
	verifier(e._boutons.lancer.disabled and e._textes.etat.text == Langues.texte("EQUIPE_BROUILLON"), "équipe en attente annoncée")
	_appliquer()
	verifier_egal([p.trouver(uid).priorite, e.priorites], ["recolte", {}], "rôle confirmé dans Mon équipe")
	_fin()


func test_prix_long_ne_recouvre_pas_les_commandes() -> void:
	_debut()
	vue._basculer_guide()
	var guide := vue._guide
	p.village.niveaux.mine = 9
	for code: String in Langues.CODES:
		Langues.choisir(code)
		for stock: Array in [[0.01, 0.01], [21000.01, 7200.0], [27000.0, 1000.01], [27000.0, 7200.0]]:
			p.ressources.minerai = stock[0]
			p.ressources.outils = stock[1]
			e.actualiser()
			guide.actualiser(p, "mine")
			var prix: Label = e._textes.stock
			var progres: Label = guide._progres[1]
			verifier(prix.get_minimum_size().x <= 292 and prix.get_rect().end.x <= e._boutons.village.position.x
				and prix.get_rect().end.y <= e._barre.position.y, "prix avant la jauge et le bouton : " + prix.text)
			verifier(progres.get_line_count() <= 2 and progres.get_minimum_size().y <= 48
				and progres.get_rect().end.y < guide.village.position.y, "guide lisible : " + progres.text)
	vue._basculer_guide()
	_fin()


func test_mine_niveau_cinq_dans_expedition_et_le_guide() -> void:
	_debut()
	var guide := Panneau.Guide.new()
	p.village.niveaux.mine = 4
	for code: String in Langues.CODES:
		Langues.choisir(code)
		p.ressources.merge({"minerai": 449.0, "outils": 0.0}, true)
		e.actualiser()
		guide.actualiser(p, "mine")
		verifier_egal(Langues.manques(e._projet.besoins.mine.cout, p.ressources),
			{"minerai": 1.0, "outils": 150.0}, "les deux manques de la projection")
		for texte: String in [e._textes.stock.text, guide._progres[1].text]:
			verifier(texte.contains(Langues.ressource("minerai")) and texte.contains(Langues.ressource("outils"))
				and texte.contains(Langues.texte("EXP_MANQUE", ["150"])) and texte.contains(Langues.texte("EXP_MANQUE", ["1"])),
				"deux manques lisibles : " + texte)
		p.ressources.minerai = 450.0
		for outils: int in [0, 149, 150, 149]:
			p.ressources.outils = float(outils)
			e.actualiser()
			guide.actualiser(p, "mine")
			var pret := outils == 150
			for texte: String in [e._textes.stock.text, guide._progres[1].text]:
				verifier_egal(texte.contains(Langues.texte("EXP_PRET")), pret, "seuil à %d outils : %s" % [outils, texte])
				if not pret:
					verifier(texte.contains(Langues.ressource("outils")) and texte.contains(str(150 - outils)), "outils : " + texte)
			verifier_egal(e._boutons.village.text, Langues.texte("EXP_AMELIORER" if pret else "EXP_VOIR",
				[Panneau.Expedition.Village.nom("mine")]), "accès à la mine")
			verifier_egal(e._conseil, 0 if pret else 2, "aperçu de la première carte à outils")
			if not pret:
				verifier(e._textes.prevision.text.contains(Langues.ressource("outils")), "bonne ressource absente")
				verifier_egal([e._barre.value, e._barre.max_value], [float(outils), 150.0], "jauge des outils")
		p.ressources.outils = 149.0
		e._projet = {"refus": "travail"}
		e._actualiser_besoin()
		verifier(e._textes.stock.text.contains(Langues.ressource("outils")) and e._boutons.conseil.disabled,
			"besoin exact même sans prévision d'équipe")
	for id: String in p.village.niveaux:
		p.village.niveaux[id] = p.village.niveau_max()
	e.actualiser()
	guide.actualiser(p, "mine")
	verifier(not e._barre.visible and e._boutons.conseil.disabled and guide._progres[1].text == Langues.texte("VILLAGE_MAX"),
		"aucun achat au maximum")
	guide.free()
	_fin()


func test_mine_depuis_le_premier_combat_jusqu_au_palier_suivant() -> void:
	_debut()
	verifier_egal(e._textes.stock.text, "Minerai 0 / 12 · Manque 12", "besoin de départ")
	verifier_egal(e._textes.carte.text, "1 · Mine de miel", "destination")
	verifier_egal(e._textes.richesse.text, "Minerai ×1  ·  Récolte ×0,88", "deux richesses")
	var avant := p.vers_dict()
	_clic("suivante")
	verifier(e._boutons.lancer.disabled and e._boutons.rester.disabled, "carte 2 verrouillée")
	verifier_egal(e._textes.carte.text, "2 · Forge aux lucioles", "nom de la carte verrouillée")
	_clic("conseil")
	verifier_egal(e.numero, 1, "retour à la carte proposée")
	for i: int in 3:
		verifier_egal(e._portraits["place%d" % i].uid, p.aventuriers[i], "portrait de la vraie équipe")
		if i > 0:
			_role("recolte", i)
		var attendu := p.prevoir_cartes(p.aventuriers, e.priorites)
		var carte: Dictionary = attendu.cartes[1]
		verifier_egal(e._textes.equipe.text, "Priorités · Combat %d + Récolte %d" % [2 - i, i + 1], "priorités en clair")
		verifier(e._textes.debit.text.contains(Langues.nombre(carte.par_minute.minerai, 1) + "/min"), "minerai par minute")
		verifier(e._textes.issue.text.contains("%d s" % carte.cycle), "tour avec repos")
		verifier(e._textes.issue.text.contains("%d PV" % carte.vie_min), "survie au boss")
		verifier_egal(p.vers_dict(), avant, "comparer ne change rien au jeu")
	_appliquer()
	_clic("lancer")
	verifier_egal(p.aventure.carte_ciblee, 1, "boucle réellement lancée")
	for uid: int in p.aventuriers:
		verifier_egal(p.trouver(uid).priorite, "recolte", "priorité appliquée à effectif complet")
	var relue := Partie.new()
	relue.depuis_dict(p.vers_dict())
	verifier_egal(relue.aventure.carte_ciblee, 1, "boucle conservée")
	verifier_egal(relue.trouver(3).priorite, "recolte", "priorité conservée")
	for seconde: int in 90:
		p.avancer(1, true)
		if p.ressources.minerai >= 12:
			break
	vue._process(1.0)
	var stock: float = p.ressources.minerai
	verifier(stock >= 12 and e._textes.stock.text.contains("Prêt"), "vrai butin visible sans changer de page")
	verifier(e._textes.gain.text.begins_with("Reçu +"), "gain reçu distinct de la prévision")
	_clic("village")
	var village := vue.fiche_mon.village
	verifier(village.is_visible_in_tree() and village.objectif == "mine", "accès au bon bâtiment")
	cas._cliquer(village.lignes.mine.hausse)
	verifier_egal(p.ressources.minerai, stock - 12, "prix exact")
	verifier_egal(p.village.places("mine"), 4, "nouvelle place")
	verifier_egal(p.village.bonus("mine"), 0.2, "production")
	verifier(village._effet.text.contains("3 → 4") and village._effet.text.contains("+20 %"), "bénéfice visible")
	cas._cliquer(vue._boutons_onglets[Panneau.Onglet.EXPEDITION])
	verifier(e._textes.stock.text.contains("/ 45") and e._textes.benefice.text.contains("4 → 5"), "nouveau besoin")
	_fin()


func test_le_manque_secondaire_bloque_la_mine_avec_ou_sans_projection() -> void:
	_debut()
	p.village.niveaux.mine = 4
	var prix: Dictionary = p.village.amelioration("mine").cout
	p.ressources.minerai = prix.minerai
	p.ressources.outils = prix.outils - 2.25
	e.actualiser()
	verifier(e._projet.besoins.has("mine"), "projection disponible")
	verifier(e._boutons.conseil.text.contains(Langues.texte("CARTE_FORGE_LUCIOLES")), "indique où trouver les outils")
	p.aventure.niveau_debloque = 2
	e.actualiser()
	verifier_egal(e._conseil, 2, "Forge conseillée même si l'atelier peut déjà monter")
	var projection := e._projet
	for repli: bool in [false, true]:
		for code: String in Langues.CODES:
			Langues.choisir(code)
			e._projet = {"refus": "travail"} if repli else projection
			p.ressources.outils = prix.outils - 2.25
			p.ressources.minerai = prix.minerai - 0.01
			e._actualiser_besoin()
			verifier(e._textes.stock.text.contains(Langues.texte("EXP_MANQUE", [Langues.nombre(0.01)]))
				and e._textes.stock.text.contains(Langues.texte("EXP_MANQUE", [Langues.nombre(2.25)])), "deux manques distincts " + code)
			p.ressources.minerai = prix.minerai
			e._actualiser_besoin()
			var manque := Langues.texte("EXP_MANQUE", [Langues.nombre(2.25)])
			var lignes: PackedStringArray = e._textes.stock.text.split("\n")
			verifier_egal(lignes.size(), 2, "les deux coûts restent visibles " + code)
			verifier_egal(lignes[-1], "%s %s / %d · %s" % [Langues.ressource("outils"), Langues.nombre(prix.outils - 2.25),
				prix.outils, manque], "manque secondaire " + code)
			verifier(not e._textes.stock.text.contains(Langues.texte("EXP_PRET"))
				and not e._boutons.conseil.text.contains(Langues.texte("EXP_PRET")), "aucun faux prêt " + code)
			verifier_egal(e._boutons.village.text, Langues.texte("EXP_VOIR", [Panneau.Expedition.Village.nom("mine")]), "voir seulement")
			p.ressources.outils = prix.outils
			e._actualiser_besoin()
			verifier(e._textes.stock.text.contains(Langues.texte("EXP_PRET")) and e._boutons.village.text ==
				Langues.texte("EXP_AMELIORER", [Panneau.Expedition.Village.nom("mine")]), "prêt au prix exact " + code)
	_clic("village")
	cas._cliquer(vue.fiche_mon.village.lignes.mine.hausse)
	verifier_egal([p.village.niveaux.mine, p.ressources.minerai, p.ressources.outils], [5, 0.0, 0.0], "deux débits exacts")
	_fin()


func test_outils_manquants_puis_paiement_exact_de_la_mine_depuis_expedition() -> void:
	_debut(false)
	p.village.niveaux.mine = 4
	p.ressources.minerai = 450.0
	p.ressources.outils = 149.75
	_clic("mine")
	var projet := p.prevoir_cartes()
	var besoin: Dictionary = projet.besoins.mine
	verifier_egal([besoin.ressource, besoin.stock, besoin.manque, besoin.carte],
		["outils", 149.75, 0.25, 2], "la mine a besoin de la Forge")
	verifier(besoin.par_minute > 0 and besoin.par_minute == projet.cartes[2].par_minute.outils,
		"débit des outils réellement crédités")
	verifier_egal([e._barre.value, e._barre.max_value], [149.75, 150.0], "jauge des outils")
	for code: String in Langues.CODES:
		Langues.choisir(code)
		vue.rafraichir()
		verifier_egal(e._textes.stock.text.split("\n")[-1], "%s %s / 150 · %s" % [Langues.ressource("outils"),
			Langues.nombre(149.75), Langues.texte("EXP_MANQUE", [Langues.nombre(0.25)])], code + " manque traduit")
		verifier_egal(e._boutons.conseil.text, Langues.texte("EXP_CONSEIL", [Langues.texte("CARTE_FORGE_LUCIOLES")]),
			code + " carte des outils")
	Langues.choisir("fr")
	_clic("conseil")
	verifier_egal(e.numero, 2, "le conseil ouvre la Forge")
	verifier_egal(e._boutons.village.text, "Voir · Mine", "pas de promesse d'achat")
	_clic("village")
	var village := vue.fiche_mon.village
	var hausse: Button = village.lignes.mine.hausse
	verifier(village.is_visible_in_tree() and village.objectif == "mine" and hausse.disabled, "refus au bon bâtiment")
	var avant := p.ressources.duplicate()
	cas._cliquer(hausse)
	verifier_egal([p.village.niveaux.mine, p.ressources], [4, avant], "aucun débit au clic refusé")
	cas._cliquer(vue._boutons_onglets[Panneau.Onglet.EXPEDITION])
	p.crediter("outils", 0.25)
	vue._process(1.0)
	verifier(e._textes.stock.text.split("\n")[0].ends_with("· Prêt") and e._boutons.conseil.disabled, "les deux prix sont couverts")
	verifier_egal(e._boutons.village.text, "Améliorer · Mine", "achat disponible")
	_clic("village")
	cas._cliquer(hausse)
	verifier_egal([p.village.niveaux.mine, p.ressources.minerai, p.ressources.outils],
		[5, 0.0, 0.0], "un seul palier et les deux prix exacts")
	cas._cliquer(vue._boutons_onglets[Panneau.Onglet.EXPEDITION])
	verifier_egal(e._textes.stock.text, "Minerai 0 / 1\u00a0200 · Manque 1\u00a0200\nOutils 0 / 400 · Manque 400", "retour au besoin local du nouveau palier")
	_fin()


func test_seconde_ressource_verrouillee_puis_sans_equipe() -> void:
	_debut()
	p.village.niveaux.mine = 4
	p.ressources.minerai = 450.0
	p.ressources.outils = 150.0 - 1.0 / Partie.PRECISION
	e.actualiser()
	var manque := "Minerai 450 / 450\nOutils 149,99 / 150 · Manque 0,01"
	verifier_egal(e._textes.stock.text, manque, "dernière fraction encore insuffisante")
	verifier_egal(e._boutons.conseil.text, "À débloquer · Forge aux lucioles", "première source d'outils")
	verifier(e._textes.prevision.text.contains("Outils 0/min"), "la carte actuelle ne fournit pas la seconde ressource")
	_clic("conseil")
	verifier(e.numero == 2 and e._boutons.lancer.disabled and e._boutons.rester.disabled, "aperçu sans départ")
	_clic("avancer")
	p.aventuriers.clear()
	e.actualiser()
	verifier(e._projet.refus == "equipe" and e._boutons.conseil.disabled, "sans projection, pas de départ conseillé")
	verifier_egal(e._boutons.conseil.text, "À débloquer · Forge aux lucioles", "accès visible même sans équipe")
	verifier_egal([e._textes.stock.text, e._barre.max_value, e._boutons.village.text],
		[manque, 150.0, "Voir · Mine"], "même besoin sans équipe")
	p.aventure.niveau_debloque = 2
	e.actualiser()
	verifier_egal([e._boutons.conseil.text, e._boutons.conseil.disabled, e._boutons.lancer.disabled],
		["2 · Forge aux lucioles", true, true], "source ouverte indiquée sans promettre de victoire")
	verifier(not p.ameliorer("mine") and p.ressources.minerai == 450.0, "refus sans débit partiel")
	p.crediter("outils", 1.0 / Partie.PRECISION)
	e.actualiser()
	verifier(e._textes.stock.text.split("\n")[0].ends_with("· Prêt") and e._boutons.village.text == "Améliorer · Mine",
		"achat possible sans équipe dès la dernière fraction")
	_fin()


func test_grands_montants_du_dernier_palier_entre_les_postes_et_le_bouton_village() -> void:
	_debut()
	p.village.niveaux.mine = 9
	var texte: Label = e._textes.stock
	for code: String in Langues.CODES:
		Langues.choisir(code)
		p.ressources.minerai = 15200.25
		p.ressources.outils = 6265.75
		for res: String in ["minerai", "outils"]:
			e.actualiser()
			var manque := 11799.75 if res == "minerai" else 934.25
			var ligne := texte.text.split("\n")[0 if res == "minerai" else 1]
			verifier(ligne.begins_with(Langues.ressource(res))
				and ligne.ends_with(Langues.texte("EXP_MANQUE", [Langues.nombre(manque)])),
				code + " stock et manque complets pour " + res)
			verifier(texte.position.x + texte.get_minimum_size().x <= e._boutons.village.position.x
				and texte.position.y + texte.get_minimum_size().y <= e._barre.position.y,
				"%s texte sans chevauchement : %s (%s)" % [code, texte.text, texte.get_minimum_size()])
			p.crediter(res, manque)
		e.actualiser()
		verifier_egal(e._textes.stock.text, "%s 27{m}000 / 27{m}000 · %s\n%s 7{m}200 / 7{m}200".format({"m": "\u00a0" if code == "fr" else ","}) % [
			Langues.ressource("minerai"), Langues.texte("EXP_PRET"), Langues.ressource("outils")],
			code + " payable au seuil exact, les deux stocks et les deux prix restent visibles")
		verifier(p.ameliorer("mine"), code + " achat au seuil")
		verifier_egal([p.village.niveaux.mine, p.ressources.minerai, p.ressources.outils], [10, 0.0, 0.0],
			code + " les deux ressources sont débitées une fois")
		p.village.niveaux.mine = 9
	_fin()


func test_centiemes_exacts_du_stock_au_prix_de_fabrication() -> void:
	_debut()
	p.ressources.minerai = 1.15
	e.actualiser()
	verifier_egal(e._textes.stock.text, "Minerai 1,15 / 12 · Manque 10,85", "stock de la mine")
	verifier_egal(Panneau.Expedition._quantite(1.11, true), "1,11", "manque exact sans centième ajouté")
	cas._cliquer(vue._boutons_onglets[Panneau.Onglet.ATELIER])
	var a := vue.atelier
	cas._cliquer(a.boutons.brassard)
	verifier_egal([a.ingredients[0].compte.text, a.fabriquer.text], ["1/4", "Manque 2,85 Minerai + 3 Récolte"],
		"même manque au centième qu'à l'Expédition, prix entier de la récolte")
	p.ressources.minerai = 4.0 - 1.0 / Partie.PRECISION
	p.ressources.recolte = 3.0
	a.actualiser()
	verifier_egal([a.ingredients[0].compte.text, a.fabriquer.text, a.fabriquer.disabled], ["3/4", "Manque 0,01 Minerai", true],
		"la dernière fraction avant le prix reste insuffisante, sans 0 manquant")
	p.ressources.minerai = 4.0
	a.actualiser()
	verifier(a.ingredients[0].compte.text == "4/4" and not a.fabriquer.disabled and a.fabriquer.text.begins_with(Langues.texte("ATELIER_CREER")),
		"achat possible au prix exact : " + a.fabriquer.text)
	_fin()


func test_depart_automatique_et_choix_a_confirmer_sont_distincts() -> void:
	_debut()
	for code: String in Langues.CODES:
		Langues.choisir(code)
		vue.rafraichir()
		verifier(e._boutons.lancer.disabled and e._boutons.lancer.text.begins_with(Langues.texte("EXP_EN_ROUTE")),
			code + " aucune action nécessaire au départ")
		_role("recolte", 1)
		verifier(e._boutons.lancer.disabled, code + " l'équipe se confirme dans Mon équipe")
		_clic("rester")
		verifier(not e._boutons.lancer.disabled and e._boutons.lancer.text.begins_with(Langues.texte("EXP_LANCER")),
			code + " confirmer le changement")
		_clic("annuler")
		_clic("avancer")
		verifier(e._boutons.lancer.disabled, code + " aucune confirmation inutile")
		_clic("atelier")
		verifier(e._textes.prevision.text.contains(Langues.ressource("outils") + " 0") and
			e._textes.prevision.text.contains(Langues.texte("CARTE_FORGE_LUCIOLES")), code + " source absente et solution")
		_clic("mine")
	Langues.choisir("fr")
	p.ressources.minerai = p.reglages.plafond_stock
	p.avancer(12, true)
	vue._process(1.0)
	var gain := p.aventure.dernier_gain
	verifier_egal(gain.credite, 0.0, "aucun minerai au-delà du plafond")
	verifier_egal(e._textes.gain.text, "Minerai · Stock plein · " + Langues.texte("AVENTURE_XP", [gain.xp]),
		"stock saturé et XP réels sur le même reçu")
	_fin()


func test_repli_au_pic_annonce_puis_explique() -> void:
	_debut()
	var a := p.aventure
	jusqu_au_boss(p, 9)
	p.avancer(a.repos, true)
	verifier_egal([a.niveau, a.etape, a.repos], [10, 0, 0], "départ réel du Pic après le Volcan")
	e.actualiser()
	_role("recolte", 1)
	_role("recolte", 2)
	verifier(e._textes.prevision.text.contains("combat") and e._textes.issue.text.contains("Repli"),
		"le joueur voit le risque et la solution avant de partir")
	_appliquer()
	for seconde: int in 120:
		p.avancer(1, true)
		if a.repos > 0:
			break
	verifier(a.dernier_gain.defaite and a.niveau == 9, "repli réel")
	for code: String in Langues.CODES:
		Langues.choisir(code)
		vue.rafraichir()
		verifier_egal(e._textes.gain.text, Langues.texte("EXP_REVERS", [a.dernier_gain.restant]), code + " vie ennemie")
		verifier(e._textes.gain.size.x <= 309, code + " bilan dans la colonne de la carte")
	_fin()


func test_une_ressource_encore_inaccessible_montre_la_carte_a_debloquer() -> void:
	_debut()
	var avant := p.vers_dict()
	for id: String in ["atelier", "cuisine"]:
		_clic(id)
		var numero := 2 if id == "atelier" else 3
		var nom := Langues.texte(p.aventure.niveaux[numero - 1].nom)
		verifier_egal(e._boutons.conseil.text, "À débloquer · " + nom, "première source pour " + id)
		_clic("conseil")
		verifier_egal(e.numero, numero, "aperçu de la carte verrouillée")
		verifier(e._boutons.lancer.disabled and e._boutons.rester.disabled, "aucun départ interdit")
		_clic("avancer")
		verifier_egal(e.numero, 1, "retour à la progression")
	verifier_egal(p.vers_dict(), avant, "aucune dépense ou partie modifiée")
	_fin()


func test_anglais_renfort_evolue_et_atelier() -> void:
	_debut()
	Langues.choisir("en")
	var c := p.ajouter_creature("tricopaga", p.reglages.niveaux.niveau_max, 0, "capture")
	c.potentiel.combat = 100
	c.potentiel.atelier = 100
	p.atelier.pieces[1] = "brassard"
	verifier(p.equiper(c.uid, 1), "renfort équipé")
	p.ajouter_creature("bricolin", 1, 0, "capture")
	_clic("atelier")
	_clic("conseil")
	_clic("modifier")
	var premier: Button = vue.mon_equipe._boutons.candidat0
	var second: Button = vue.mon_equipe._boutons.candidat1
	verifier(premier.accessibility_name.contains("Llamacrame") and premier.accessibility_name.contains("Workshop"), "nom et spécialité")
	for ligne: Label in premier.find_children("*", "Label", true, false):
		verifier(ligne.get_minimum_size().x <= ligne.size.x, "texte entier du renfort : %s" % ligne.text)
		verifier(ligne.global_position.x + ligne.size.x <= second.global_position.x + second.size.x, "dans la largeur d’une carte : %s" % ligne.text)
	verifier_egal(vue.mon_equipe._boutons.combat.text, "Fight", "action distincte de la statistique d’attaque")
	cas._cliquer(vue.mon_equipe._boutons.expedition)
	verifier_egal(e._textes.equipe.text, "Team focus · Fight: 2 · Gather: 1", "répartition du trio initial")
	_fin()


func test_carte_verrouillee_dans_la_prevision_de_mon_equipe() -> void:
	_debut()
	for i: int in 6:
		_clic("suivante")
	_role("recolte", 1)
	_role("recolte", 2)
	_clic("modifier")
	var carte: Label = vue.mon_equipe._textes.carte
	for code: String in Langues.CODES:
		Langues.choisir(code)
		vue.rafraichir()
		verifier(carte.text.contains(Langues.texte("EXP_VERROU")), code + " carte verrouillée signalée dans Mon équipe")
		verifier(carte.get_minimum_size().x <= 474, code + " titre de la carte dans la colonne centrale")
		verifier(vue.mon_equipe.get_node("issue").get_combined_minimum_size().x <= 474,
			code + " aperçu avec changement d'issue dans la colonne centrale")
	cas._cliquer(vue.mon_equipe._boutons.expedition)
	_clic("annuler")
	_clic("modifier")
	verifier(not carte.text.contains(Langues.texte("EXP_VERROU")), "retour à la carte jouée")
	_fin()


func test_dernier_renfort_par_les_fleches_avec_cent_mons() -> void:
	_debut()
	for i: int in 97:
		p.ajouter_creature("bouloche", 10, 0, "capture")
	e.actualiser()
	_clic("modifier")
	var t := vue.mon_equipe
	cas._cliquer(t._boutons.place1)
	for i: int in 24:
		cas._cliquer(t._boutons.apres)
	verifier(t._boutons.apres.disabled and not t._boutons.candidat1.visible, "dernier choix seul sur la page 25")
	for code: String in Langues.CODES:
		Langues.choisir(code)
		vue.rafraichir()
		verifier(t._textes.pages.text == "25 / 25" and t._textes.candidat0_nom.text.contains("#100"),
			code + " accès au dernier Mon")
		cas._cliquer(t._boutons.avant)
		cas._cliquer(t._boutons.apres)
	cas._cliquer(t._boutons.candidat0)
	cas._cliquer(t._boutons.composer)
	cas._cliquer(t._boutons.expedition)
	verifier_egal([e.equipe, p.aventuriers], [[1, 100, 3], [1, 2, 3]], "choix encore en aperçu")
	_appliquer()
	verifier_egal(p.aventuriers, [1, 100, 3], "le dernier remplace le deuxième")
	verifier_egal(p.trouver(100).poste, "", "le nouveau ne travaille pas deux fois")
	_fin()


func test_remplacement_et_perte_reelle_au_village() -> void:
	_debut(false)
	var entrant: int = p.aventure.boss_vaincus.tricopaga
	var ancien := p.vers_dict()
	var attendu := p.prevoir_cartes([1, entrant, 3])
	var taux: float = (attendu.revenus.atelier - p.revenus().atelier) / 60
	verifier(taux < 0, "résident productif avant échange")
	_clic("place1")
	_clic("modifier")
	var t := vue.mon_equipe
	cas._cliquer(t._boutons.candidat0)
	cas._cliquer(t._boutons.composer)
	verifier_egal(e.equipe, [1, entrant, 3], "le résident remplace uniquement le Mon choisi")
	verifier_egal(t._portraits.place1.uid, entrant, "portrait remplacé")
	verifier(t._textes.candidat0_lieu.text.contains("Aventure"), "le sortant reste en aventure avant validation")
	cas._cliquer(t._boutons.expedition)
	verifier_egal(e._portraits.place1.uid, entrant, "même portrait en préparation")
	verifier(e._textes.residents.text.contains("Outils %s%s" % ["+" if taux > 0.0 else "", Langues.taux(taux)]),
		"outils perdus par minute")
	verifier(e._textes.debit.text.contains(Langues.nombre(attendu.cartes[e.numero].par_minute.outils, 1) + "/min"),
		"gain du trio séparé")
	verifier_egal(p.vers_dict(), ancien, "les postes n’ont pas bougé")
	_clic("annuler")
	verifier_egal(e.equipe, p.aventuriers, "échange annulé")
	_clic("place1")
	_clic("modifier")
	cas._cliquer(t._boutons.candidat0)
	cas._cliquer(t._boutons.composer)
	cas._cliquer(t._boutons.expedition)
	_role("recolte", 1)
	_appliquer()
	verifier_egal(p.aventuriers, [1, entrant, 3], "échange appliqué")
	verifier_egal(p.trouver(entrant).priorite, "recolte", "priorité du remplaçant")
	verifier_egal(p.revenus(), attendu.revenus, "les revenus annoncés sont effectifs")
	_clic("place1")
	_clic("fiche")
	verifier_egal(vue.fiche_mon.uid, entrant, "bonne fiche")
	_fin()


func test_reprendre_le_filon_apres_une_boucle_et_compter_un_seul_gain() -> void:
	_debut(false)
	var a := p.aventure
	p.avancer(a.repos, true)
	for seconde: int in 120:
		if a.niveau == 2 and a.etape == 3:
			break
		p.avancer(1, true)
	p.avancer(a.secondes_par_coup, true)
	var reste := a.restant
	var stock: float = p.ressources.minerai
	verifier(reste > 0 and reste < a.cible.total, "gisement entamé")
	vue._process(1.0)
	_clic("precedente")
	_clic("lancer")
	verifier_egal(a.carte_ciblee, 1, "récolte sur la carte précédente")
	verifier_egal(e._boutons.avancer.text, "Reprendre · 2", "retour à la progression réelle")
	_clic("avancer")
	verifier_egal(a.niveau, 1, "le retour est encore en aperçu")
	_clic("lancer")
	verifier_egal([a.niveau, a.etape, a.restant], [2, 3, reste], "gisement conservé")
	verifier(e._textes.actuel.text.contains("Minerai %d/" % reste) and e._textes.gain.text == "Récolte en cours", "reste visible")
	for seconde: int in 60:
		if a.etape == 4:
			break
		p.avancer(1, true)
	vue._process(1.0)
	verifier_egal(p.ressources.minerai - stock, a.dernier_gain.credite, "un seul crédit")
	verifier(e._textes.actuel.text.contains("Capycarat") and e._textes.gain.text.begins_with("Reçu +%d Minerai" % a.dernier_gain.quantite),
		"nouvelle cible et reçu séparés")
	_fin()


func test_ancienne_partie_choix_manuel_maximum_et_cartes() -> void:
	_debut()
	var ancienne := p.vers_dict()
	ancienne.erase("aventuriers")
	for mon: Dictionary in ancienne.creatures:
		mon.erase("priorite")
	p.depuis_dict(ancienne)
	e.actualiser()
	verifier_egal(e.equipe, [3], "l'ancien départ est conservé")
	_clic("modifier")
	for i: int in [1, 2]:
		cas._cliquer(vue.mon_equipe._boutons["place%d" % i])
		cas._cliquer(vue.mon_equipe._boutons.candidat0)
		cas._cliquer(vue.mon_equipe._boutons.composer)
	cas._cliquer(vue.mon_equipe._boutons.expedition)
	verifier_egal(e.equipe, [3, 1, 2], "compléter les deux places")
	verifier_egal(p.aventuriers, [3], "choix encore en aperçu")
	_appliquer()
	_clic("atelier")
	var chemin := "user://tests/objectif-%d.cfg" % Time.get_ticks_usec()
	verifier(vue.reglages.enregistrer(chemin), "enregistrer le bâtiment")
	var r := Panneau.Reglages.new()
	r.charger(chemin)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(chemin))
	verifier_egal(r.objectif, "atelier", "objectif relu")
	for site: Dictionary in p.postes():
		p.crediter(site.ressource, 100)
		verifier(p.ameliorer(site.id) and p.ameliorer(site.id), "deux améliorations")
		# Les paliers 4 à 10 demandent une ressource secondaire : le bâtiment est porté au maximum.
		p.village.niveaux[site.id] = p.village.niveau_max()
	e.actualiser()
	verifier(e._textes.stock.text.contains("Niveau max") and e._boutons.conseil.disabled, "plus de coût fictif")
	verifier_egal(e.poste, "atelier", "objectif manuel gardé même au maximum")
	for code: String in Langues.CODES:
		Langues.choisir(code)
		vue.rafraichir()
		for i: int in range(1, 11):
			var numero := i if code != "zh_CN" else 11 - i
			if e.numero != numero:
				_clic("suivante" if numero > e.numero else "precedente")
			verifier_egal(e.numero, numero, "carte accessible en aperçu")
			verifier(e._textes.carte.text.ends_with(Langues.texte(p.aventure.niveaux[numero - 1].nom)), "nom traduit")
			verifier_egal(e._boutons.rester.disabled, numero > 1, "respect des verrous")
			verifier_egal(e._boss.espece_id, p.aventure.niveaux[numero - 1].boss, "portrait du boss")
			var cadre := Rect2(Vector2.ZERO, Vector2(Panneau.TAILLE))
			for controle: Control in e.get_children():
				if controle.visible:
					verifier(cadre.encloses(controle.get_global_rect()), "%s %d hors panneau : %s" % [code, numero, controle.name])
	_fin()


## Le même Mon vaut 30 en combat dans Village et 12 ici : la réduction du rôle doit se lire à côté du nombre.
func test_la_reduction_du_role_se_lit_a_cote_de_la_valeur() -> void:
	_debut()
	for code: String in Langues.CODES:
		Langues.choisir(code)
		for role: String in ["recolte", "combat"]:
			for i: int in 3:
				_role(role, i)
				var note: Label = e._textes["forces%d" % i]
				var lignes := note.text.split("\n")
				verifier_egal([lignes[0].ends_with(" (−60%)"), lignes[1].ends_with(" (−75%)")], [role == "recolte", role == "combat"],
					"%s, place %d, %s : %s" % [code, i, role, note.text])
				verifier(note.get_minimum_size().x <= 167, "les forces tiennent sous le portrait : " + note.text)
	_fin()


## Le palier se choisit avec les mêmes brouillon et validation que la carte.
func test_selecteur_de_palier_annonces_et_choix_dans_les_trois_langues() -> void:
	_debut()
	p.avancer(5376.0, true)
	var a := p.aventure
	verifier_egal(a.carnet.total(), 30, "trente tampons gagnés sans clic")
	a.reprendre_progression()
	e.actualiser()
	verifier(e._ascension.visible and e._boutons.palier_moins.disabled and not e._boutons.palier_plus.disabled, "palier 2 proposé")
	verifier_egal(e._textes.meilleur_palier.text, "Meilleur palier : 2", "meilleur palier à part")
	var base: Dictionary = e._projet.cartes[1]
	_clic("palier_plus")
	verifier_egal([e.ascension, e.numero, a.ascension], [2, 1, 1], "regarder un palier ne lance rien")
	var vue_deux: Dictionary = e._projet.cartes[1]
	verifier(vue_deux.richesse.mine > base.richesse.mine and vue_deux.cycle > base.cycle, "prévision du palier regardé")
	for code: String in Langues.CODES:
		Langues.choisir(code)
		e.actualiser()
		verifier(e._textes.palier.text.contains("2"), "palier nommé " + code)
		verifier(e._textes.difficulte.text.contains("×" + Langues.nombre(a.paliers.facteur("vie", 2)))
			and e._textes.avantages.text.contains("×" + Langues.nombre(a.paliers.facteur("recolte", 2))),
			"difficulté et gain chiffrés " + code)
		_ascension_lisible(code)
		verifier(e._boutons.avancer.get_minimum_size().x <= 146, "Avancer tient " + code)
	# L'annonce, plus longue que le titre, prend sa place pendant le repos.
	var recu := a.dernier_gain
	var repos := a.repos
	a.dernier_gain = recu.merged({"palier_debloque": 12}, true)
	a.repos = 9
	for code: String in Langues.CODES:
		Langues.choisir(code)
		e.actualiser()
		verifier_egal(e._textes.ascension.text, Langues.texte("ASCENSION_DEBLOQUE", [12]), "palier fêté " + code)
		_ascension_lisible(code)
	a.dernier_gain = recu
	a.repos = repos
	Langues.choisir("fr")
	e.actualiser()
	_clic("suivante")
	verifier(e._boutons.lancer.disabled and e._textes.boss.text.contains("Battre la carte 1"), "carte 2 du palier 2 fermée")
	_clic("precedente")
	_clic("lancer")
	verifier_egal([a.carte_ciblee, a.ascension_ciblee, a.ascension, a.niveau], [1, 2, 2, 1], "choix appliqué")
	verifier(e._textes.actuel.text.begins_with("P2 · "), "palier joué annoncé : " + e._textes.actuel.text)
	verifier_egal(vue.expedition.groupe.parcours.call().ascension, 2, "Mon équipe compare au même palier")
	e.ouvrir_carnet(1)
	verifier_egal(e.carnet._projet.ascension, 1, "le carnet compare au palier 1")
	verifier(e.carnet._textes.total.text.contains("30/30") and e.carnet._textes.total.text.contains("Meilleur palier : 2"), "meilleur palier dans le carnet")
	e.carnet.retour.emit(0)
	_clic("avancer")
	_clic("lancer")
	verifier_egal([a.carte_ciblee, a.ascension], [0, 1], "progression reprise où elle en était")
	_fin()


func _ascension_lisible(code: String) -> void:
	for id: String in ["ascension", "palier", "difficulte", "avantages", "meilleur_palier"]:
		var l: Label = e._textes[id]
		var taille := l.get_theme_font_size("font_size")
		var mesure := l.get_theme_font("font").get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille)
		verifier(mesure.x <= l.size.x and e._ascension.get_rect().encloses(l.get_rect()) and taille >= 10,
			"%s tient dans son cadre %s : %s à %d px" % [id, code, mesure, taille])


func test_pas_de_selecteur_avant_le_dixieme_boss() -> void:
	_debut()
	verifier(not e._ascension.visible and not e._boutons.palier_plus.visible, "aucun palier à choisir au début")
	_fin()
