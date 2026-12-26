## Les noms de la bible (art/bible-des-mons.md) : anglais, les mêmes dans les trois langues, et qui tiennent à l'écran.
extends "res://tests/cas_de_test.gd"

const Partie := preload("res://scripts/jeu/partie.gd")
const Style := preload("res://scripts/interface/style.gd")
const CarteMon := preload("res://scripts/interface/carte_mon.gd")
const LANGUES: Array[String] = ["en", "fr", "zh"]
## Largeur des textes dans le flash des attaques : le nom au corps 34, l'attaque au moins au corps 64.
const FLASH := 640.0
const ANCIENS := "Algamaki Algumi Alpacardigan Arroki Bakerfin Baobo Bellodillo Blairelle Blairgile Bloomdome Bouloche " \
	+ "Boulodozer Boulot Bricolin Brinip Briochou Budbrew Budglass Capioche Capiqueur Capybarrow Caskade Chirproll " \
	+ "Cornaverse Couturpaga Craboc Crankrab Criblou Cricroûte Cricuit Dripkid Driplet Escargemme Escarwagon Filili " \
	+ "Foldit Fouettine Fuzzdozer Geobob Glowloom Goutyl Géobon Géoroi Harvestail Hériz Infuselle Jiggem Kelpli " \
	+ "Kilnkin Kitesail Ladlebeak Loutis Lumite Luméole Lustrella Macrou Mechamouse Melonroll Meloutre Millchill " \
	+ "Mirelong Mirelou Moissoulou Mottine Moulinou Moussel Nacline Nacréole Noodleaf Octopoêle Ornilabour Ornisoc " \
	+ "Oursel Paddyplume Patatou Pestlepip Pistoupi Pliato Pliavol Plisson Plumail Pompyl Postwing Poulio Poêlpe " \
	+ "Puffip Pumpuddle Pélou Pélouche Raizo Reelio Riziplume Rollore Rootlet Roulodor Râtelou Scopemole Semotte " \
	+ "Serracrabe Serraie Serrarium Serrile Shelloader Siftip Siftkin Siftking Soudolin Sowburrow Sprinkray " \
	+ "Stampjay Steepstar Tamisel Tamisou Tapemole Tentachef Timbray Tisseline Tractater Tractatou Treuilou " \
	+ "Tricopaga Trufftart Trufine Trufondue Viseclaw Volin Vrilli Vrillose Weavlet Whiskulus Wokbao Wokstar Yamjet " \
	+ "Yamloop Édelune 修修鼠 包包 印章蓝鸦 卷卷薯 卷面藻 叠甲犰 台钳蟹 吊斗蟹 喷泉薯 土豆拖拉机 土豆豆 大勺鹈 大鸭嘴犁 奶霜云 宝石矿车蜗 尺尺鼹 平底章 弹晶球 打蛋云 挑秧鹭 捣香栗鼠 " \
	+ "推瓜獭 提灯绒蛾 摇筛跳鼠 播种旱獭 擀面蟋 收割熊 旋陶獾 望远鼹 木钳蟹 松露仔 毛球挖机 毛绒球 水豚钻 水豚镐 汤嘴鹈 泥陶獾 泵泉螈 海带芽 温室鳐 滚球甲 滴尾螈 滴水岩羊 灯芯绒蛾 炒锅包 焊工鼠 " \
	+ "珠贝贝 琢珠贝 瓜獭 盐球球 矿车蜗 碾矿甲 秧鹭 章鱼大厨 筛晶王 筛盐星 筛砂跳鼠 纸翼鼯鼠 线团蛛 织带蛛 织织驼 缝纫驼 耙耙熊 花房甲 花罩虫 芽芽鳐 萝卜旱獭 轮轮蟹 邮差蓝鸦 酥嘴雀 酱心露 雪绒茶壶 " \
	+ "雪绒茶芽 面包海雀 面包蟋 风琴犰 风磨栗鼠 风筝鼯鼠 飞瀑岩羊 鸭嘴犁"


static func _objets_steam() -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string("res://steam/itemdefs.json"))["items"]


static func _phrases_des_mons() -> Dictionary:
	var phrases := {}
	for objet: Dictionary in _objets_steam():
		if objet.get("variante", 0) == 1:
			phrases[objet.espece] = {"en": objet.description, "fr": objet.description_french, "zh": objet.description_schinese}
	return phrases


func test_quarante_especes_deux_noms_anglais_et_deux_attaques() -> void:
	var p := Partie.new()
	var lettres := RegEx.create_from_string("^[A-Z][a-z]+$")
	var mots := RegEx.create_from_string("^[A-Z][a-z]+( [A-Z][a-z]+)?$")
	var vus := {}
	verifier_egal(p.especes.size(), 40, "espèces")
	for espece: String in p.especes:
		for champ: String in ["noms", "noms_stade2"]:
			var noms: Dictionary = p.especes[espece][champ]
			verifier(noms.en == noms.fr and noms.en == noms.zh, "%s : un seul nom, obtenu %s" % [espece, noms])
			verifier(lettres.search(noms.en) != null, "%s : nom en un mot anglais, obtenu %s" % [espece, noms.en])
			verifier(not vus.has(noms.en), "nom en double : " + noms.en)
			vus[noms.en] = true
		for fiche: Dictionary in p.competences.arbre(espece).slice(0, 2):
			var noms: Dictionary = fiche.noms
			verifier(noms.en == noms.fr and noms.en == noms.zh, "%s : un seul nom, obtenu %s" % [fiche.id, noms])
			verifier(mots.search(noms.en) != null, "%s : deux mots au plus, obtenu %s" % [fiche.id, noms.en])
			verifier(not vus.has(noms.en), "nom en double : " + noms.en)
			vus[noms.en] = true
	verifier_egal(vus.size(), 160, "80 noms de Mons et 80 noms d'attaques")


## La petite phrase d'un Mon se lit sur la fiche Steam de ses rares ; celles des attaques, dans son arbre.
func test_descriptions_traduites_et_distinctes() -> void:
	var p := Partie.new()
	var phrases := _phrases_des_mons()
	verifier_egal(phrases.size(), 40, "une phrase par espèce")
	var chinois := RegEx.create_from_string("[\\x{4e00}-\\x{9fff}]")
	var vues := {}
	for espece: String in p.especes:
		var textes: Array[Dictionary] = [phrases.get(espece, {"en": "", "fr": "", "zh": ""})]
		for fiche: Dictionary in p.competences.arbre(espece).slice(0, 2):
			textes.append(fiche.descriptions)
		for d: Dictionary in textes:
			for langue: String in LANGUES:
				verifier(not d[langue].strip_edges().is_empty() and not vues.has(d[langue]), "%s en %s : %s" % [espece, langue, d[langue]])
				vues[d[langue]] = true
				verifier_egal(chinois.search(d[langue]) != null, langue == "zh", "langue de « %s »" % d[langue])
	verifier_egal(vues.size(), 40 * 3 * 3, "descriptions distinctes")


func test_aucun_ancien_nom_affiche() -> void:
	var p := Partie.new()
	var textes: Array[String] = []
	for espece: String in p.especes:
		var e: Dictionary = p.especes[espece]
		for champ: Dictionary in [e.noms, e.noms_stade2]:
			textes.append_array(champ.values())
		for fiche: Dictionary in p.competences.arbre(espece):
			textes.append_array(fiche.noms.values() + fiche.descriptions.values())
	for objet: Dictionary in _objets_steam():
		for cle: String in objet:
			if cle.begins_with("name") or cle.begins_with("description"):
				textes.append(str(objet[cle]))
	var csv := FileAccess.open("res://traductions/interface.csv", FileAccess.READ)
	while not csv.eof_reached():
		textes.append_array(csv.get_csv_line().slice(1))
	var tout := "\n".join(textes)
	for ancien: String in ANCIENS.split(" "):
		# Un nom chinois se cherche tel quel ; les autres en mot entier, majuscule comprise.
		var motif := ancien if ancien.unicode_at(0) > 0x2e80 else "(?<!\\p{L})%s(?!\\p{L})" % ancien
		var trouve := RegEx.create_from_string(motif).search(tout)
		if trouve != null:
			var debut := maxi(0, trouve.get_start() - 30)
			verifier(false, "ancien nom %s : « %s »" % [ancien, tout.substr(debut, 80).replace("\n", " / ")])


func test_les_noms_tiennent_dans_les_cartes_et_le_flash() -> void:
	var p := Partie.new()
	var place := CarteMon.FACE.size.x - 8.0
	for espece: String in p.especes:
		for nom: String in [p.especes[espece].noms.en, p.especes[espece].noms_stade2.en]:
			var carte := Style.fonte(800).get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			verifier(carte <= place, "%s : %d px dans une carte de %d" % [nom, carte, place])
			var flash := Style.fonte(900).get_string_size(nom.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
			verifier(flash <= FLASH, "%s : %d px dans le flash" % [nom, flash])
		for fiche: Dictionary in p.competences.arbre(espece).slice(0, 2):
			var large := Style.fonte(900).get_string_size(fiche.noms.en, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x
			verifier(large <= FLASH, "%s : %d px dans le flash" % [fiche.noms.en, large])
