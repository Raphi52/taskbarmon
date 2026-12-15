## Une recette désigne le même objet dans le sac, la fabrication et Mon équipe.
extends RefCounted

const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const Village := preload("res://scripts/interface/village.gd")

## Les couleurs que les joueurs connaissent : beige, vert, bleu, violet, orange.
const COULEURS := [Color("b8906a"), Color("4fb85c"), Color("3592ec"), Color("a957e6"), Color("ff9a1c")]
const DESSINS_EFFETS := {"mine": "minerai", "ferme": "recolte", "atelier": "outils", "cuisine": "plats",
	"recolte": "panier", "combat": "combat"}

static var _textures := {}


static func nom(id: String) -> String:
	return Langues.texte("OBJET_" + id.to_upper())


static func emplacement(place: String) -> String:
	return Langues.texte("EQUIPE_" + place.to_upper())


static func couleur(rang: int) -> Color:
	return COULEURS[rang]


static func qualite(rang: int, qualites: Array) -> String:
	return Langues.texte("QUALITE_" + str(qualites[rang].id).to_upper())


static func pourcent(valeur: float) -> String:
	return Langues.texte("ATELIER_POURCENT", [roundi(100 * valeur)])


static func effet(cle: String, court := false) -> String:
	if cle == "recolte":
		return Langues.texte("EXP_RECOLTE" if court else "ATELIER_RECOLTE")
	return Village.nom(cle)


static func bonus(recette: Dictionary, valeur: float, court := false) -> String:
	return Langues.texte("ATELIER_BONUS", [effet(recette.effet, court), roundi(100 * valeur)])


static func detail(id: String) -> String:
	return Langues.texte("DETAIL_" + id.to_upper())


## Les deux peintures de départ gardent leur texture. Les dix autres miniatures
## et les ressources partagent une encre, des émaux et un éclairage. Un seul rendu par modèle.
static func illustration(id: String) -> Texture2D:
	if id in ["brassard", "casque"]:
		return Style.illustration(id)
	if not _textures.has(id):
		var image := Image.new()
		var dessin := _dessin(id)
		if dessin.is_empty() or image.load_svg_from_string(ENTETE + dessin + "</g></svg>", 2.0) != OK:
			push_error("Illustration de recette absente ou illisible : " + id)
			return null
		image.generate_mipmaps()
		_textures[id] = ImageTexture.create_from_image(image)
	return _textures[id]


const ENTETE := """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">
<defs>
<linearGradient id="or" x2="0" y2="100%"><stop stop-color="#fffab4"/><stop offset=".44" stop-color="#ffc13e"/><stop offset="1" stop-color="#d06822"/></linearGradient>
<linearGradient id="bois" x2="25%" y2="100%"><stop stop-color="#ffce71"/><stop offset=".5" stop-color="#cb6931"/><stop offset="1" stop-color="#80352b"/></linearGradient>
<linearGradient id="eau" x2="30%" y2="100%"><stop stop-color="#a8fff9"/><stop offset=".52" stop-color="#29d3c8"/><stop offset="1" stop-color="#166193"/></linearGradient>
<linearGradient id="feuille" x2="20%" y2="100%"><stop stop-color="#eeff89"/><stop offset=".45" stop-color="#8ed94d"/><stop offset="1" stop-color="#128270"/></linearGradient>
<linearGradient id="pomme" x2="15%" y2="100%"><stop stop-color="#ffad6c"/><stop offset=".42" stop-color="#fa5b46"/><stop offset="1" stop-color="#af2945"/></linearGradient>
<linearGradient id="pierre" x2="25%" y2="100%"><stop stop-color="#d9d5ea"/><stop offset=".5" stop-color="#9690b4"/><stop offset="1" stop-color="#564f78"/></linearGradient>
<linearGradient id="lin" x2="30%" y2="100%"><stop stop-color="#fff"/><stop offset=".64" stop-color="#fff4d5"/><stop offset="1" stop-color="#cd9b89"/></linearGradient>
</defs>
<g stroke="#45242a" stroke-width="4" stroke-linecap="round" stroke-linejoin="round">"""


static func icone_effet(cle: String) -> Texture2D:
	return illustration(DESSINS_EFFETS[cle])


static func _dessin(id: String) -> String:
	match id:
		"minerai":
			return """<path d="M18 62L38 30L58 60L54 98L26 96Z" fill="url(#eau)" transform="rotate(-14 38 64)"/>
<path d="M76 66L96 36L113 62L106 100L78 98Z" fill="url(#eau)" transform="rotate(14 94 68)"/>
<path d="M40 48L64 8L88 46L82 100H46Z" fill="url(#eau)"/>
<path d="M64 8L60 50L64 100M40 48L60 50L88 46" fill="none" stroke="#166193" stroke-width="3"/>
<path d="M50 48L61 26" stroke="#eafffd" stroke-width="6"/><path d="M30 62L35 52M98 62L101 56" stroke="#eafffd" stroke-width="4"/>
<path d="M10 100Q8 82 26 80L42 74L58 84L76 76L96 82Q118 84 118 102Q112 120 64 119Q14 120 10 100Z" fill="url(#pierre)"/>
<path d="M28 92L40 88M72 90L88 92M52 104L62 100" stroke="#e8e4f5" stroke-width="5"/>"""
		"recolte":
			return """<g fill="none" stroke-width="11"><path d="M64 112L38 34M64 112V26M64 112L90 34"/></g>
<g fill="none" stroke="#f6b338" stroke-width="5"><path d="M64 112L38 34M64 112V26M64 112L90 34"/></g>
<g fill="url(#or)"><ellipse cx="64" cy="18" rx="9" ry="13"/><ellipse cx="52" cy="36" rx="8" ry="13" transform="rotate(-32 52 36)"/><ellipse cx="76" cy="36" rx="8" ry="13" transform="rotate(32 76 36)"/><ellipse cx="54" cy="57" rx="8" ry="13" transform="rotate(-32 54 57)"/><ellipse cx="74" cy="57" rx="8" ry="13" transform="rotate(32 74 57)"/>
<ellipse cx="30" cy="26" rx="9" ry="13" transform="rotate(-20 30 26)"/><ellipse cx="22" cy="46" rx="8" ry="13" transform="rotate(-52 22 46)"/><ellipse cx="30" cy="66" rx="8" ry="13" transform="rotate(-52 30 66)"/>
<ellipse cx="98" cy="26" rx="9" ry="13" transform="rotate(20 98 26)"/><ellipse cx="106" cy="46" rx="8" ry="13" transform="rotate(52 106 46)"/><ellipse cx="98" cy="66" rx="8" ry="13" transform="rotate(52 98 66)"/></g>
<path d="M44 76Q64 86 84 76L86 92Q64 102 42 92Z" fill="url(#pomme)"/><path d="M50 84Q64 89 78 84" stroke="#ffd3a1" fill="none"/>
<path d="M46 96L34 120H94L82 96Q64 103 46 96Z" fill="url(#or)"/><path d="M54 104L50 118M66 106V118M76 104L80 118" stroke="#b8651f" stroke-width="3"/>"""
		"outils":
			return """<circle cx="64" cy="66" r="43" fill="none" stroke-width="24" stroke-dasharray="20 13.8"/>
<circle cx="64" cy="66" r="43" fill="none" stroke="#e8983a" stroke-width="16" stroke-dasharray="16 17.8" stroke-dashoffset="-2"/>
<circle cx="64" cy="66" r="37" fill="url(#or)"/><circle cx="64" cy="66" r="13" fill="#7a3f28"/>
<g transform="rotate(42 64 64)"><rect x="56" y="34" width="17" height="86" rx="8" fill="url(#bois)"/>
<path d="M28 12H84Q100 14 104 30L88 28V42H28Q22 27 28 12Z" fill="url(#pierre)"/><path d="M36 20H76" stroke="#f4f1ff" stroke-width="5"/></g>
<g transform="rotate(-42 64 64)"><path d="M55 48V108Q64 122 73 108V48Q90 38 84 18L74 28H54L44 18Q38 38 55 48Z" fill="url(#eau)"/>
<path d="M62 54V100" stroke="#d3fffb" stroke-width="5"/></g>"""
		"plats":
			return """<path d="M44 40Q34 28 44 18Q52 10 46 3M66 36Q56 24 66 14Q73 7 69 1M88 40Q78 28 88 18Q96 10 90 3" fill="none" stroke-width="11"/>
<path d="M44 40Q34 28 44 18Q52 10 46 3M66 36Q56 24 66 14Q73 7 69 1M88 40Q78 28 88 18Q96 10 90 3" fill="none" stroke="#fff6e0" stroke-width="5"/>
<path d="M10 62Q12 116 64 118Q116 116 118 62Z" fill="url(#pomme)"/>
<ellipse cx="64" cy="62" rx="55" ry="20" fill="url(#lin)"/><ellipse cx="64" cy="62" rx="44" ry="13" fill="url(#or)"/>
<circle cx="46" cy="55" r="14" fill="url(#lin)"/><circle cx="74" cy="52" r="15" fill="url(#lin)"/>
<path d="M40 50Q46 44 52 48M68 46Q75 40 82 46" fill="none" stroke="#cd9b89" stroke-width="3"/>
<path d="M88 66Q88 48 108 46Q110 64 88 66Z" fill="url(#feuille)"/>
<path d="M26 84Q32 102 52 108" fill="none" stroke="#ffd0a0" stroke-width="6"/>
<path d="M46 118H82L86 124H42Z" fill="url(#bois)"/>"""
		"combat":
			return """<path d="M64 8Q88 22 114 20Q120 84 64 120Q8 84 14 20Q40 22 64 8Z" fill="url(#or)"/>
<path d="M64 22Q84 33 102 32Q104 79 64 106Q24 79 26 32Q44 33 64 22Z" fill="url(#pomme)"/>
<path d="M64 34L72 54L94 56L77 70L83 91L64 79L45 91L51 70L34 56L56 54Z" fill="url(#lin)"/>
<path d="M36 40Q34 52 37 62" fill="none" stroke="#ffd0a0" stroke-width="5"/>"""
		"panier":
			return """<path d="M25 67C19 1 101 -12 104 65" fill="none" stroke-width="15"/>
<path d="M25 67C19 1 101 -12 104 65" fill="none" stroke="#f6b854" stroke-width="8"/>
<path d="M12 61Q65 29 116 61L102 102Q65 125 26 103Z" fill="url(#bois)"/>
<path d="M29 79Q65 91 100 79M31 94Q63 106 97 94M43 69L48 105M85 69L80 105" fill="none" stroke="#f9bc51" stroke-width="5"/>
<path d="M69 54Q46 25 80 22Q82 42 69 54M82 55Q94 29 117 36Q109 58 82 55" fill="url(#feuille)"/>
<circle cx="40" cy="50" r="20" fill="url(#pomme)"/><circle cx="79" cy="54" r="18" fill="url(#or)"/>
<path d="M40 34L34 24M29 43L35 40" stroke="#fff5c8"/>
<path d="M15 54Q63 70 112 54Q124 56 117 68Q66 88 11 67Q4 56 15 54Z" fill="url(#or)"/>
<path d="M54 73L65 64L76 73L65 86Z" fill="url(#eau)"/>"""
		"gants":
			return """<g transform="rotate(-24 43 66)">
<path d="M25 88Q12 67 21 29Q24 10 40 17Q59 7 62 30L61 49Q86 26 76 63L58 91Z" fill="url(#pomme)"/>
<path d="M32 29L31 48M45 25L45 41" stroke="#ffc697"/>
<rect x="17" y="81" width="49" height="21" rx="8" fill="url(#lin)"/></g>
<g transform="rotate(19 82 75)">
<path d="M61 94Q32 61 46 53Q55 48 62 62L61 36Q64 17 81 24Q105 13 107 40Q111 71 99 97Z" fill="url(#or)"/>
<path d="M73 33V53M89 30V48" stroke="#fffbd2" stroke-width="6"/>
<path d="M73 76Q66 54 94 55Q96 77 73 76Z" fill="url(#feuille)"/>
<rect x="54" y="89" width="54" height="22" rx="9" fill="url(#pomme)"/>
<path d="M65 98H92" stroke="#ffc48b" stroke-width="3"/></g>"""
		"tablier":
			return """<path d="M44 43C40 -2 88 -2 84 44M37 67Q1 39 15 78L36 74L19 99M91 67Q127 39 113 78L92 74L110 99" fill="none" stroke-width="13"/>
<path d="M44 43C40 -2 88 -2 84 44M37 67Q1 39 15 78L36 74L19 99M91 67Q127 39 113 78L92 74L110 99" fill="none" stroke="#ffa638" stroke-width="6"/>
<path d="M42 30H85Q84 50 99 60L108 108Q65 126 20 108L29 60Q44 48 42 30Z" fill="url(#eau)"/>
<path d="M28 61Q64 68 100 61L102 72Q64 79 26 72Z" fill="url(#or)"/>
<circle cx="50" cy="40" r="5" fill="#ffdf61"/><circle cx="77" cy="40" r="5" fill="#ffdf61"/>
<path d="M43 80Q63 84 85 80L83 96Q64 112 45 96Z" fill="url(#bois)"/>
<path d="M50 88H77M35 81L32 99" stroke="#fff3ba" stroke-width="3"/>"""
		"toque":
			return """<path d="M30 90L26 69C-3 62 7 19 39 27C48 4 82 4 90 29C127 22 128 65 103 71L98 98Z" fill="url(#lin)"/>
<path d="M24 49Q24 36 38 38M53 29Q61 20 70 23M96 42L103 47" fill="none" stroke="#fff" stroke-width="8"/>
<path d="M45 82L39 61M81 82L88 58M64 77V48" stroke="#cea79a" stroke-width="5"/>
<path d="M28 79Q64 70 101 79V105Q65 117 28 105Z" fill="url(#pomme)"/>
<path d="M36 87Q64 80 92 87" stroke="#ffe597" fill="none"/>
<path d="M51 92L64 80L77 92L64 105Z" fill="url(#or)"/>"""
		"maillet":
			return """<g transform="rotate(32 64 64)">
<rect x="54" y="46" width="21" height="73" rx="10" fill="url(#bois)"/>
<path d="M56 77L73 82M56 89L73 94M56 101L73 106" stroke="#f8a642" stroke-width="5"/>
<rect x="49" y="62" width="30" height="15" rx="6" fill="url(#or)"/>
<path d="M22 18Q55 6 91 19Q104 28 103 43Q101 63 89 66Q52 78 22 63Q8 40 22 18Z" fill="url(#or)"/>
<ellipse cx="27" cy="40" rx="16" ry="24" fill="url(#bois)"/>
<ellipse cx="27" cy="40" rx="9" ry="16" fill="url(#or)" stroke-width="2"/>
<path d="M85 17Q109 13 111 33L119 36L119 46L111 48Q106 69 85 66Q69 43 85 17Z" fill="url(#bois)"/>
<path d="M89 25L103 46L90 57M102 27L86 46M48 25L62 23" fill="none" stroke="#ffdf91" stroke-width="4"/>
<path d="M58 31L63 39L72 42L63 47L58 56L54 47L46 42L54 39Z" fill="#fffae6" stroke-width="2"/></g>"""
		"arrosoir":
			return """<path d="M79 54C128 23 125 96 87 90" fill="none" stroke-width="16"/>
<path d="M79 54C128 23 125 96 87 90" fill="none" stroke="#f7ad3a" stroke-width="8"/>
<path d="M53 72L19 47L12 55L39 94L52 95" fill="url(#eau)"/>
<path d="M9 55Q2 41 22 35L30 48Q17 64 9 55Z" fill="url(#or)"/>
<path d="M40 43H93L99 97Q92 117 44 108Q30 105 33 90Z" fill="url(#eau)"/>
<ellipse cx="67" cy="45" rx="30" ry="10" fill="url(#or)"/>
<ellipse cx="67" cy="44" rx="21" ry="5" fill="#6a3b2b" stroke="none"/>
<path d="M66 43V31M65 36Q39 37 40 15Q62 12 65 36M67 31Q69 9 91 12Q90 32 67 31" fill="url(#feuille)"/>
<path d="M46 63L43 79" stroke="#c6fffa" stroke-width="6"/>
<path d="M69 62C44 86 66 99 78 88Q88 78 69 62Z" fill="url(#lin)" stroke-width="3"/>"""
		"plastron":
			return """<path d="M16 65Q5 41 21 24L44 14Q65 39 85 14L108 24Q124 42 110 67L96 57H32Z" fill="url(#or)"/>
<path d="M42 17Q65 51 86 17L103 31Q91 47 108 58L99 97Q81 113 64 118Q42 111 29 97L19 58Q36 47 24 31Z" fill="url(#bois)"/>
<path d="M36 29Q64 56 92 29L89 49L64 63L39 49Z" fill="url(#or)"/>
<path d="M30 62Q63 43 97 62Q98 95 64 107Q30 94 30 62Z" fill="url(#or)"/>
<path d="M38 68Q60 57 89 67Q89 88 64 99Q39 89 38 68Z" fill="url(#bois)" stroke-width="3"/>
<path d="M51 71Q48 81 60 91M77 72L71 88" fill="none" stroke="#ffcb76"/>
<path d="M51 53L64 41L77 53L64 68Z" fill="url(#eau)"/>
<path d="M17 42L22 33M102 32L108 37" stroke="#fffeda"/>"""
		"cuirasse":
			return """<path d="M28 34L43 17Q63 36 85 17L102 34L96 98L64 117L32 98Z" fill="url(#eau)"/>
<path d="M32 29Q17 18 7 55Q30 68 45 45M94 29Q113 20 121 55Q98 68 83 45" fill="url(#feuille)"/>
<path d="M34 70Q63 88 94 70L99 87Q64 114 29 87Z" fill="url(#or)"/>
<path d="M65 44Q31 34 31 53Q22 78 51 94Q75 76 65 44M64 44Q97 34 98 53Q107 78 77 94Q53 76 64 44" fill="url(#feuille)"/>
<path d="M42 56L53 79M87 54L76 79" stroke="#d3f581"/>
<path d="M30 18Q64 21 63 50Q33 67 26 26ZM98 18Q65 21 65 50Q95 67 102 26Z" fill="url(#feuille)"/>
<path d="M35 29L57 47M93 29L71 47" stroke="#ffffbc"/>
<circle cx="64" cy="50" r="13" fill="url(#or)"/><circle cx="64" cy="50" r="7" fill="url(#pomme)" stroke-width="2"/>"""
		"bourgeon":
			return """<path d="M63 47Q28 44 26 16Q57 11 63 47M66 45Q69 8 103 11Q100 43 66 45" fill="url(#feuille)"/>
<path d="M46 35Q46 18 64 5Q83 18 82 35L64 54Z" fill="url(#pomme)"/>
<path d="M14 83Q14 31 64 32Q114 31 114 83L106 104L87 111L82 81H46L41 111L22 104Z" fill="url(#eau)"/>
<path d="M17 70Q28 32 63 31Q47 49 48 68M111 70Q100 32 65 31Q81 49 80 68" fill="url(#feuille)"/>
<path d="M15 68Q64 54 113 68Q124 72 115 85Q64 73 13 85Q4 74 15 68Z" fill="url(#or)"/>
<path d="M49 67L64 50L79 67L64 89Z" fill="url(#or)"/>
<path d="M57 67L64 59L71 67L64 77Z" fill="url(#pomme)" stroke-width="2"/>
<path d="M28 58L36 48M61 18L56 25" stroke="#fffdd5" stroke-width="5"/>"""
		"champignon":
			return """<path d="M35 66L30 101Q64 122 98 101L93 66Z" fill="url(#lin)"/>
<path d="M33 78L31 92Q64 106 97 92L95 78Z" fill="url(#eau)"/>
<ellipse cx="64" cy="69" rx="56" ry="19" fill="url(#or)"/>
<path d="M9 72Q1 65 20 40Q41 10 65 13Q94 11 114 48Q129 69 114 74Q68 58 9 72Z" fill="url(#pomme)"/>
<g fill="#fff4c6" stroke="none"><ellipse cx="44" cy="36" rx="13" ry="9" transform="rotate(-32 44 36)"/>
<ellipse cx="84" cy="31" rx="9" ry="6" transform="rotate(24 84 31)"/>
<circle cx="65" cy="52" r="7"/><circle cx="24" cy="56" r="5"/><circle cx="101" cy="54" r="8"/></g>
<path d="M80 86Q89 65 108 77Q97 96 80 86" fill="url(#feuille)"/>
<circle cx="78" cy="90" r="10" fill="url(#or)"/><path d="M74 87L78 85" stroke="#fffde7" stroke-width="3"/>"""
	return ""
