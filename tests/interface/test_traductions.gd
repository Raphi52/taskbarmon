## Langues du jeu (AGENTS.md : anglais, chinois simplifié, français dès la sortie) : aucune clé de traduction ne
## manque dans aucune des trois langues, le moteur les rend toutes, les noms des espèces existent dans les trois, et la
## police de l'interface a chaque caractère affiché (sinon le joueur verrait des carrés vides).
extends "res://tests/cas_de_test.gd"

const Langues := preload("res://scripts/interface/langues.gd")
const Objets := preload("res://scripts/interface/objets_equipement.gd")
const Panneau := preload("res://scripts/interface/panneau.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const Collection := preload("res://scripts/interface/collection.gd")
const Reglages := preload("res://scripts/interface/reglages.gd")
const Infobulle := preload("res://scripts/interface/infobulle.gd")

const CSV := "res://traductions/interface.csv"
const ESPECES := "res://donnees/especes.json"
## Une clé : des majuscules en mots séparés par « _ » (ONGLET_COLLECTION).
const MOTIF_CLE := "\"([A-Z][A-Z0-9]*(?:_[A-Z0-9]+)+)\""
## Textes du code qui ont la forme d'une clé sans en être une (jamais montrés au joueur).
# fix-ok: le motif des clés prenait « REG_SZ » (argument de reg.exe) pour une clé non traduite — mesuré au banc du 2026-12-02.
const PAS_DES_CLES := {"REG_SZ": "type de valeur passé à reg.exe (scripts/interface/demarrage_windows.gd)",
	"COULEURS_RESSOURCES": "nom de constante de jeu.gd lue par scripts/croisement/croisement.gd"}
## Caractères que le code écrit lui-même, hors traductions (bouton fermer, séparateur de l'infobulle).
const CARACTERES_DU_CODE := "×·0123456789+-/%: "


## {clé: {code: texte}} lu dans traductions/interface.csv ; la première ligne nomme les colonnes.
func _table() -> Dictionary:
	var table: Dictionary = {}
	var fichier: FileAccess = FileAccess.open(CSV, FileAccess.READ)
	var entete: PackedStringArray = fichier.get_csv_line()
	while not fichier.eof_reached():
		var ligne: PackedStringArray = fichier.get_csv_line()
		if ligne.size() < 2 or ligne[0] == "":
			continue
		var textes: Dictionary = {}
		for i: int in range(1, entete.size()):
			textes[entete[i]] = ligne[i] if i < ligne.size() else ""
		verifier(not table.has(ligne[0]), "clé en double : %s" % ligne[0])
		table[ligne[0]] = textes
	return table


## L'aventure écrit directement sur la bande.
const DOSSIERS_DU_CODE := ["res://scripts/interface", "res://scripts/croisement", "res://scripts/jeu"]


func _cles_du_code() -> Dictionary:
	var cles: Dictionary = {}
	var motif := RegEx.create_from_string(MOTIF_CLE)
	for dossier: String in DOSSIERS_DU_CODE:
		for fichier: String in DirAccess.get_files_at(dossier):
			if not fichier.ends_with(".gd"):
				continue
			var source: String = FileAccess.get_file_as_string(dossier.path_join(fichier))
			for trouve: RegExMatch in motif.search_all(source):
				if not PAS_DES_CLES.has(trouve.get_string(1)):
					cles[trouve.get_string(1)] = dossier.get_file().path_join(fichier)
	# Les noms des destinations viennent des données, pas de chaînes dupliquées dans l'interface.
	var partie := Partie.new()
	for niveau: Dictionary in partie.aventure.niveaux:
		cles[niveau.nom] = "donnees/aventure.json"
	# Badge du biome de chaque carte (scripts/interface/expedition.gd).
	for biome: String in partie.aventure.biomes:
		cles["BIOME_" + biome.to_upper()] = "donnees/aventure.json"
	for id: String in partie.atelier.recettes:
		for prefixe: String in ["OBJET_", "DETAIL_"]:
			cles[prefixe + id.to_upper()] = "donnees/recettes.json"
	for qualite: Dictionary in partie.atelier.qualites:
		cles["QUALITE_" + str(qualite.id).to_upper()] = "donnees/recettes.json"
	for place: String in Partie.Atelier.TENUE_VIDE:
		cles["EQUIPE_" + place.to_upper()] = "scripts/jeu/atelier.gd"
	return cles


func _especes() -> Array:
	return (JSON.parse_string(FileAccess.get_file_as_string(ESPECES)) as Dictionary).get("especes", [])


func test_chaque_cle_a_ses_trois_langues() -> void:
	var table: Dictionary = _table()
	verifier(table.size() >= 20, "traductions lues (%d clés)" % table.size())
	var entete: PackedStringArray = FileAccess.open(CSV, FileAccess.READ).get_csv_line()
	for code: String in Langues.CODES:
		verifier(entete.has(code), "colonne %s dans traductions/interface.csv" % code)
	for cle: String in table:
		for code: String in Langues.CODES:
			verifier(str((table[cle] as Dictionary).get(code, "")).strip_edges() != "", "%s : texte %s manquant" % [cle, code])


func test_chaque_cle_du_code_est_traduite_et_chaque_traduction_sert() -> void:
	var table: Dictionary = _table()
	var cles: Dictionary = _cles_du_code()
	verifier(cles.size() >= 20, "clés trouvées dans le code (%d)" % cles.size())
	for cle: String in cles:
		verifier(table.has(cle), "%s (scripts/%s) absente de traductions/interface.csv" % [cle, cles[cle]])
	for cle: String in table:
		verifier(cles.has(cle), "%s traduite mais jamais affichée" % cle)


func test_le_moteur_rend_chaque_cle_dans_les_trois_langues() -> void:
	var table: Dictionary = _table()
	Langues.charger_traductions()
	var avant: String = TranslationServer.get_locale()
	for code: String in Langues.CODES:
		Langues.choisir(code)
		verifier_egal(TranslationServer.get_locale(), code, "langue %s choisie" % code)
		for cle: String in table:
			verifier_egal(str(TranslationServer.translate(cle)), str((table[cle] as Dictionary)[code]), "%s en %s" % [cle, code])
	TranslationServer.set_locale(avant)


func test_prix_avec_essence_et_experience_fractionnaire() -> void:
	var avant := TranslationServer.get_locale()
	var prix := {"recolte": 1.25, "minerai": 3, "essence_rivages": 4}
	for cas: Array in [["fr", "2 Récolte + 3 Minerai\n4 Essence des Rivages", "Affûter"],
			["en", "2 Crops + 3 Ore\n4 Shore Essence", "Sharpen"],
			["zh_CN", "2 作物 + 3 矿石\n4 海岸精华", "强化"]]:
		Langues.choisir(cas[0])
		verifier_egal(Langues.quantites(prix, 2), cas[1], "les trois ingrédients en " + cas[0])
		verifier_egal(Langues.texte("INV_AFFUTER"), cas[2], "action en " + cas[0])
		verifier(Langues.texte("AVENTURE_XP", [0.2]).contains("+0,2" if cas[0] == "fr" else "+0.2"), "XP en dixièmes " + cas[0])
	TranslationServer.set_locale(avant)


## Le CSV permet de contrôler les illustrations même avant l'arrivée des recettes dans l'atelier.
func test_les_objets_ont_des_miniatures_et_des_textes_distincts() -> void:
	var table := _table()
	var objets: Array[String] = []
	for cle: String in table:
		if cle.begins_with("OBJET_"):
			objets.append(cle.trim_prefix("OBJET_").to_lower())
	verifier_egal(Objets.PLACES.keys(), ["tete", "corps", "main", "cou", "dos", "pieds"], "ordre des places")
	verifier_egal(Objets.PLACES.values(), ["casque", "plastron", "maillet", "grelot", "sacoche", "bottes"], "icônes des places")
	verifier_egal(objets.size(), 24, "nombre de miniatures d'équipement")
	var dessins := {}
	for id: String in objets:
		var texture := Objets.illustration(id)
		verifier(texture != null, "illustration de " + id)
		if texture == null:
			continue
		# Une copie : sans écran, get_image() rend l'image gardée en mémoire par Objets, commune à tout le banc.
		var image: Image = texture.get_image().duplicate()
		image.convert(Image.FORMAT_RGBA8)
		image.resize(34, 34, Image.INTERPOLATE_LANCZOS)
		verifier(image.get_used_rect().has_area(), "miniature visible de " + id)
		var empreinte := hash(image.get_data())
		verifier(not dessins.has(empreinte), "même miniature pour %s et %s" % [id, dessins.get(empreinte)])
		dessins[empreinte] = id
	var avant := TranslationServer.get_locale()
	for code: String in Langues.CODES:
		Langues.choisir(code)
		var noms := {}
		var details := {}
		for place: String in Objets.PLACES:
			verifier_egal(Objets.emplacement(place), table.get("EQUIPE_" + place.to_upper(), {}).get(code),
				"emplacement %s en %s" % [place, code])
		for id: String in objets:
			var nom := Objets.nom(id)
			var detail := Objets.detail(id)
			verifier_egal(nom, table["OBJET_" + id.to_upper()][code], "nom %s en %s" % [id, code])
			verifier_egal(detail, table.get("DETAIL_" + id.to_upper(), {}).get(code), "détail %s en %s" % [id, code])
			verifier(not noms.has(nom), "nom en double en %s : %s" % [code, nom])
			verifier(not details.has(detail), "détail en double en %s : %s" % [code, detail])
			noms[nom] = id
			details[detail] = id
	TranslationServer.set_locale(avant)


func test_recus_convertis_fractionnaires_et_anciens_dans_les_trois_langues() -> void:
	var avant := TranslationServer.get_locale()
	for cas: Array in [["fr", "Minerai", "Reçu +0,004 Minerai", "+0,996 Maîtrise", "Reçu +1 Outil", "+0,2 XP"],
			["en", "Ore", "Got +0.004 Ore", "+0.996 Mastery", "Got +1 Tool", "+0.2 XP"],
			["zh_CN", "矿石", "已得 +0.004 矿石", "精通 +0.996", "已得 +1 工具", "+0.2经验"]]:
		Langues.choisir(cas[0])
		var recu := {"quantite": 1, "credite": 0.004, "maitrise": 0.996}
		verifier_egal(Langues.recu("minerai", recu), cas[2] + " · " + cas[3], "partage " + cas[0])
		recu.credite = 0.0
		verifier_egal(Langues.recu("minerai", recu), cas[1] + " → " + cas[3], "conversion totale " + cas[0])
		verifier_egal(Langues.recu("outils", {"quantite": 1}), cas[4], "ancien compteur " + cas[0])
		verifier_egal(Langues.recu("minerai", {"quantite": 0, "credite": 0.004}), cas[2], "ancien crédit " + cas[0])
		verifier_egal(Langues.texte("AVENTURE_XP", [0.2]), cas[5], "XP fractionnaire " + cas[0])
	TranslationServer.set_locale(avant)


func test_les_especes_ont_leurs_noms_dans_les_trois_langues() -> void:
	var especes: Array = _especes()
	verifier(especes.size() == 40, "espèces lues (%d)" % especes.size())
	for fiche: Variant in especes:
		var f: Dictionary = fiche
		for champ: String in ["noms", "noms_stade2"]:
			for langue: String in ["en", "fr", "zh"]:
				verifier(str((f.get(champ, {}) as Dictionary).get(langue, "")).strip_edges() != "",
					"%s : %s.%s manquant" % [f.get("id", "?"), champ, langue])
	# La langue du jeu choisit la bonne clé de especes.json.
	var bouloche: Dictionary = especes.filter(func(f: Variant) -> bool: return (f as Dictionary)["id"] == "bouloche")[0]
	var avant: String = TranslationServer.get_locale()
	for paire: Array in [["en", "Amewthyst", "Geolynx"], ["fr", "Amewthyst", "Geolynx"], ["zh_CN", "Amewthyst", "Geolynx"]]:
		Langues.choisir(paire[0])
		verifier_egal(Langues.nom_espece(bouloche), paire[1], "nom en %s" % paire[0])
		verifier_egal(Langues.nom_espece(bouloche, 2), paire[2], "nom du stade 2 en %s" % paire[0])
	TranslationServer.set_locale(avant)


func test_les_noms_anglais_distinguent_chaque_espece_et_evolution() -> void:
	var avant := TranslationServer.get_locale()
	Langues.choisir("en")
	var noms := {}
	for fiche: Dictionary in _especes():
		for stade: int in [1, 2]:
			var nom := Langues.nom_espece(fiche, stade)
			var cle := nom.strip_edges().to_lower()
			verifier(not cle.is_empty() and cle != fiche.id, "nom anglais distinct de l’identifiant %s" % fiche.id)
			verifier(not noms.has(cle), "nom anglais déjà pris : " + nom)
			noms[cle] = true
	TranslationServer.set_locale(avant)


func test_la_police_a_chaque_caractere_affiche() -> void:
	var police: Font = load(Langues.CHEMIN_POLICE) as Font
	verifier(police != null, "police chargée : %s" % Langues.CHEMIN_POLICE)
	if police == null:
		return
	var textes: Array[String] = [CARACTERES_DU_CODE]
	var table: Dictionary = _table()
	for cle: String in table:
		for code: String in Langues.CODES:
			textes.append(str((table[cle] as Dictionary)[code]))
	for code: String in Langues.NOMS_NATIFS:
		textes.append(str(Langues.NOMS_NATIFS[code]))
	for fiche: Variant in _especes():
		for champ: String in ["noms", "noms_stade2"]:
			for nom: Variant in ((fiche as Dictionary).get(champ, {}) as Dictionary).values():
				textes.append(str(nom))
	var manquants: Dictionary = {}
	var vus: int = 0
	for texte: String in textes:
		for i: int in texte.length():
			vus += 1
			if not police.has_char(texte.unicode_at(i)):
				manquants[texte[i]] = texte
	verifier(vus > 300, "caractères vérifiés (%d)" % vus)
	for c: String in manquants:
		verifier(false, "la police n'a pas « %s » (U+%04X), dans « %s »" % [c, c.unicode_at(0), manquants[c]])


## Le panneau monté dans chaque langue : chaque texte montré est traduit (aucune clé brute), aucun n'est vide, et la
## police en a chaque caractère.
## « 13.00 », « +271.02/h », « Stock 0.00 » : un seul format (Langues), sans zéros inutiles et à la virgule en
## français. Le stock reste tronqué et le manque arrondi vers le haut : jamais « 12 » quand 11,996 ne paie pas 12.
func test_les_nombres_sans_zeros_inutiles_et_avec_la_virgule_francaise() -> void:
	var avant := TranslationServer.get_locale()
	for cas: Array in [["fr", ",", "\u00a0"], ["en", ".", ","], ["zh_CN", ".", ","]]:
		Langues.choisir(cas[0])
		var v: String = cas[1]
		var m: String = cas[2]
		verifier_egal([Langues.nombre(9999), Langues.nombre(-11500), Langues.nombre(1234567.5), Langues.nombre(999),
			Langues.nombre(-999), Langues.taux(1000.4)],
			["9%s999" % m, "-11%s500" % m, "1%s234%s567%s5" % [m, m, v], "999", "-999", "1%s000" % m], "milliers en " + cas[0])
		verifier(Langues.texte("RESSOURCES_PLAFOND", [9999]).contains("9%s999" % m), "plafond groupé en " + cas[0])
		var lus := [Langues.stock(13.0), Langues.stock(0.0), Langues.stock(11.996), Langues.stock(0.004, true),
			Langues.stock(2.5), Langues.stock(11799.754), Langues.stock(11799.746, true), Langues.taux(271.02),
			Langues.taux(71.76), Langues.taux(0.25), Langues.taux(-3.5), Langues.quantites({"minerai": 1.15}, 0, true)]
		var attendus := ["13", "0", "11%s99" % v, "0%s01" % v, "2%s5" % v, "11%s799%s75" % [m, v], "11%s799%s75" % [m, v], "271",
			"71%s8" % v, "0%s25" % v, "-3%s5" % v, "1%s15 %s" % [v, Langues.ressource("minerai")]]
		verifier_egal(lus, attendus, "nombres en " + cas[0])
		verifier(Langues.texte("AVENTURE_XP", [8.0]).contains("+8") and not Langues.texte("AVENTURE_XP", [8.0]).contains("8.0"),
			"XP entière sans « .0 » en " + cas[0])
		verifier(Langues.texte("AVENTURE_XP", [0.2]).contains("+0%s2" % v), "XP en dixièmes en " + cas[0])
		verifier_egal(Langues.texte("RESSOURCES_OEUF", [90]), Langues.texte("RESSOURCES_OEUF", [90.0]), "entier et réel en " + cas[0])
	TranslationServer.set_locale(avant)


## Un village avancé porte de grands stocks, plafonds et prix : aucun nombre de 4 chiffres ou plus sans séparateur.
func test_le_panneau_francais_groupe_les_milliers() -> void:
	var colles := RegEx.create_from_string("[0-9]{4,}")
	var avant: String = TranslationServer.get_locale()
	Langues.choisir("fr")
	var partie: Partie = Partie.new()
	partie.nouvelle()
	for poste: Dictionary in partie.postes():
		partie.village.niveaux[poste.id] = 9
		partie.ressources[poste.ressource] = 9999.0
	for essence: String in partie.aventure.essences():
		partie.ressources[essence] = 12345.0
	var reglages: Reglages = Reglages.new()
	reglages.langue = "fr"
	var collection: Collection = Collection.new()
	collection.suivre(partie)
	var panneau: Panneau = Panneau.new()
	panneau.preparer(partie, collection, reglages, null)
	var racine: Window = (Engine.get_main_loop() as SceneTree).root
	racine.add_child(panneau)
	var textes: Array[String] = []
	for onglet: int in Panneau.CLES_ONGLETS.size():
		panneau.montrer_onglet(onglet)
		_textes(panneau, textes)
	verifier("\n".join(textes).contains("9\u00a0999"), "le stock de 9 999 est lu dans le panneau")
	verifier(textes.has("12\u00a0345"), "les Essences de la page Ressources sont lues")
	panneau.montrer_onglet(Panneau.Onglet.RESSOURCES)
	for nombre: Label in panneau.page_ressources.essences.values():
		verifier(nombre.get_minimum_size().x <= Panneau.PageRessources.LARGEUR_ESSENCE, "l'Essence tient dans sa carte : " + nombre.text)
	textes.append(Langues.texte("EXP_REVERS", [1434]))
	textes.append(Langues.texte("EXP_EN_COURS", [10, "Boss", 1434, 1434]))
	textes.append(Panneau.PageRessources.Objets.aide_retour({"minerai": 1234.0}, {}))
	var vus := {}
	for texte: String in textes:
		if colles.search(texte) != null and not vus.has(texte):
			vus[texte] = true
			verifier(false, "milliers collés à l'écran : « %s »" % texte)
	racine.remove_child(panneau)
	panneau.free()
	TranslationServer.set_locale(avant)


## « Œuf : 90 % » et « Couveuse vide » ne s'écrivent qu'à un endroit : Langues.etat_oeuf.
func test_le_texte_de_l_oeuf_vit_a_un_seul_endroit() -> void:
	for nom: String in DirAccess.get_files_at("res://scripts/interface"):
		if nom.get_extension() == "gd" and nom != "langues.gd":
			var code := FileAccess.get_file_as_string("res://scripts/interface/" + nom)
			verifier(not code.contains('"RESSOURCES_OEUF"') and not code.contains('"RESSOURCES_COUVEUSE_VIDE"'),
				nom + " passe par Langues.etat_oeuf")
	var avant := TranslationServer.get_locale()
	Langues.choisir("fr")
	verifier_egal([Langues.etat_oeuf(-1.0), Langues.etat_oeuf(0.0), Langues.etat_oeuf(0.909)],
		["Couveuse vide", "Œuf : 0 %", "Œuf : 90 %"], "état de la couveuse")
	TranslationServer.set_locale(avant)


func test_le_panneau_et_l_infobulle_sont_traduits_dans_les_trois_langues() -> void:
	var police: Font = load(Langues.CHEMIN_POLICE) as Font
	var motif := RegEx.create_from_string("[A-Z][A-Z0-9]*(_[A-Z0-9]+)+")
	# La virgule est décimale en français, elle sépare les milliers (« 1,200 ») en anglais et en chinois.
	var zeros_fr := RegEx.create_from_string("[0-9][.,][0-9]*0(?![0-9])")
	var zeros_ailleurs := RegEx.create_from_string("[0-9]\\.[0-9]*0(?![0-9])")
	var point := RegEx.create_from_string("[0-9]\\.[0-9]")
	var avant: String = TranslationServer.get_locale()
	var partie: Partie = Partie.new()
	partie.nouvelle()
	partie.ajouter_rare("capioche", 2)
	var collection: Collection = Collection.new()
	collection.suivre(partie)
	collection.noter_vue("ornisoc")
	var racine: Window = (Engine.get_main_loop() as SceneTree).root
	for code: String in Langues.CODES:
		Langues.choisir(code)
		var reglages: Reglages = Reglages.new()
		reglages.langue = code
		var panneau: Panneau = Panneau.new()
		panneau.preparer(partie, collection, reglages, null)
		racine.add_child(panneau)
		var textes: Array[String] = []
		for onglet: int in Panneau.CLES_ONGLETS.size():
			panneau.montrer_onglet(onglet)
			_textes(panneau, textes)
		verifier(textes.size() >= 30, "%s : textes du panneau lus (%d)" % [code, textes.size()])
		var infobulle: Infobulle = Infobulle.new()
		infobulle.montrer(partie.especes["bouloche"], 4, 1, 2, false)
		textes.append_array(infobulle.lignes())
		infobulle.montrer(partie.especes["ornisoc"], 2, 2, 0, true)
		textes.append_array(infobulle.lignes())
		infobulle.free()
		var zeros := zeros_fr if code == "fr" else zeros_ailleurs
		for texte: String in textes:
			verifier(motif.search(texte) == null, "%s : clé non traduite à l'écran : « %s »" % [code, texte])
			verifier(zeros.search(texte) == null, "%s : zéros inutiles à l'écran : « %s »" % [code, texte])
			verifier(code != "fr" or point.search(texte) == null, "fr : point décimal à l'écran : « %s »" % texte)
			for i: int in texte.length():
				if texte[i] != "\n" and not police.has_char(texte.unicode_at(i)):
					verifier(false, "%s : « %s » sans glyphe dans « %s »" % [code, texte[i], texte])
		racine.remove_child(panneau)
		panneau.free()
	TranslationServer.set_locale(avant)


func _textes(noeud: Node, textes: Array[String]) -> void:
	if noeud is Control and not noeud.visible:
		return
	if noeud is Label:
		verifier((noeud as Label).text != "", "étiquette vide : %s" % noeud.get_path())
		textes.append((noeud as Label).text)
	elif noeud is Button:
		textes.append((noeud as Button).text)
	if noeud is Control and (noeud as Control).tooltip_text != "":
		textes.append((noeud as Control).tooltip_text)
	for enfant: Node in noeud.get_children():
		_textes(enfant, textes)
