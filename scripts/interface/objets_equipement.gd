## Une recette désigne le même objet dans le sac, la fabrication et Mon équipe.
extends RefCounted

const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const Village := preload("res://scripts/interface/village.gd")

## Ordre d'affichage et objet qui représente chaque emplacement.
const PLACES := {"tete": "casque", "corps": "plastron", "main": "maillet",
	"cou": "grelot", "dos": "sacoche", "pieds": "bottes"}

## Les couleurs que les joueurs connaissent : beige, vert, bleu, violet, orange.
const COULEURS := [Color("b8906a"), Color("4fb85c"), Color("3592ec"), Color("a957e6"), Color("ff9a1c")]
const DESSINS_EFFETS := {"mine": "minerai", "ferme": "recolte", "atelier": "outils", "cuisine": "plats",
	"recolte": "panier", "combat": "combat"}

static var _textures := {}


static func nom(id: String) -> String:
	return Langues.texte("OBJET_" + id.to_upper())


static func aide_retour(rendu: Dictionary, manque: Dictionary) -> String:
	var montants := rendu if manque.is_empty() else manque
	var lignes: PackedStringArray = []
	for id: String in montants:
		lignes.append("%s%d %s" % ["+" if manque.is_empty() else "", ceili(montants[id]), Langues.ressource(id)])
	var detail := " · ".join(lignes)
	return detail if manque.is_empty() else Langues.texte("ATELIER_LIBERER", [detail])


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


## Ligne du dernier butin de biome (signal butin_obtenu de scripts/jeu/partie.gd) : Essence et pièce de boss.
static func butin(details: Dictionary, qualites: Array) -> String:
	var morceaux: PackedStringArray = []
	if int(details.get("essences", 0)) > 0:
		morceaux.append("+%d %s" % [int(details.essences), Langues.ressource(str(details.essence))])
	if int(details.get("piece", 0)) != 0 and str(details.get("recette", "")) != "":
		var rang := clampi(int(details.get("qualite", 0)), 0, qualites.size() - 1)
		morceaux.append("%s (%s)" % [nom(details.recette), qualite(rang, qualites)])
	var cle := "BUTIN_BOSS" if str(details.get("type", "")) == "boss" else "BUTIN_DERNIER"
	return Langues.texte(cle, [" · ".join(morceaux)])


static func detail(id: String) -> String:
	return Langues.texte("DETAIL_" + id.to_upper())


## Les douze équipements de la première page sont des images de assets/caravane/
## (sources : art/sources/cartoon/objets/).
const PEINTURES := ["brassard", "casque", "panier", "gants", "maillet", "arrosoir",
	"tablier", "plastron", "cuirasse", "toque", "bourgeon", "champignon"]


## Ces images gardent leur texture importée (mipmaps). Les ressources et les objets
## ajoutés en page 2 partagent un rendu vectoriel mis en cache une fois par modèle.
static func illustration(id: String) -> Texture2D:
	if id in PEINTURES:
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


## Dessin cartoon (art/direction-artistique.md) : repère de 512, trait prune, puis un aplat, une ombre, un reflet.
const ENTETE := """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 512 512">
<g stroke="#2b2033" stroke-linecap="round" stroke-linejoin="round">"""

## Matière : aplat, ombre, reflet. Les mêmes que dans art/sources/cartoon/objets/.
const MATIERES := {
	"or": ["#ffc93c", "#e79a1c", "#fff2b0"], "cuir": ["#b96f42", "#8d4a30", "#e3a06e"],
	"bois": ["#cf8a4e", "#a05d36", "#f0bd85"], "rouge": ["#f0484e", "#c02f45", "#ff9a94"],
	"orange": ["#ff9a2e", "#e06f14", "#ffd08a"], "rose": ["#ff86ad", "#dd5486", "#ffc6d8"],
	"vert": ["#4fc46c", "#2f9a58", "#a9ec9f"], "eau": ["#35c9c3", "#1c9596", "#b0f6ee"],
	"violet": ["#a67be0", "#7a51b8", "#d6bbfa"], "creme": ["#fff4dc", "#ecd0ab", "#ffffff"],
	"acier": ["#d9dfee", "#a9b1d0", "#ffffff"], "pierre": ["#a99cc9", "#7d6fa6", "#d3c9ea"],
	"ciel": ["#5cc8ff", "#2f95dd", "#c9f0ff"], "nuit": ["#5a3a4a", "#432a3c", "#80596a"],
}


## Une pièce : l'aplat, l'ombre et le reflet découpés dans la forme, puis le contour par-dessus.
static func _forme(trace: String, matiere: String, ombre := "", reflet := "", contour := 12, epaisseur_reflet := 12,
		motif := "") -> String:
	var tons: Array = MATIERES[matiere]
	var dessin := '<path d="%s" fill="%s" stroke="none"/>' % [trace, tons[0]]
	var dedans := motif
	if not ombre.is_empty():
		dedans = _aplat(ombre, tons[1]) + dedans
	if not reflet.is_empty():
		dedans += _ligne(reflet, epaisseur_reflet, tons[2])
	if not dedans.is_empty():
		var decoupe := "d%x" % trace.hash()
		dessin += '<clipPath id="%s"><path d="%s"/></clipPath><g clip-path="url(#%s)">%s</g>' % [
			decoupe, trace, decoupe, dedans]
	return dessin + _ligne(trace, contour)


## Une corde, une anse ou une tige : le contour, la matière, puis un reflet facultatif.
static func _tube(trace: String, matiere: String, largeur: int, reflet := "", contour := 12) -> String:
	var tons: Array = MATIERES[matiere]
	var dessin := _ligne(trace, largeur + 2 * contour) + _ligne(trace, largeur, tons[0])
	return dessin if reflet.is_empty() else dessin + _ligne(reflet, maxi(5, roundi(largeur * 0.3)), tons[2])


static func _ligne(trace: String, largeur: int, teinte := "#2b2033") -> String:
	return '<path d="%s" fill="none" stroke="%s" stroke-width="%d"/>' % [trace, teinte, largeur]


static func _aplat(trace: String, fond: String) -> String:
	return '<path d="%s" fill="%s" stroke="none"/>' % [trace, fond]


static func _groupe(transformation: String, dessin: String) -> String:
	return '<g transform="%s">%s</g>' % [transformation, dessin]


static func icone_effet(cle: String) -> Texture2D:
	return illustration(DESSINS_EFFETS[cle])


static func _dessin(id: String) -> String:
	match id:
		"minerai":
			return _groupe("rotate(-16 150 260)", _forme("M150 118L212 232L196 400H98L84 232Z", "eau", "M184 180L212 232L196 400H172Z", "M106 232L132 184", 11) \
					+ _ligne("M84 232L150 256L212 232M150 256V390", 6)) \
				+ _groupe("rotate(16 372 260)", _forme("M372 128L434 236L420 400H322L308 236Z", "eau", "M406 186L434 236L420 400H390Z", "", 11) \
					+ _ligne("M308 236L372 258L434 236M372 258V390", 6)) \
				+ _forme("M256 20L346 168L326 400H186L166 168Z", "eau", "M346 168L326 400H256V204Z", "M206 168L240 104", 12, 16) \
				+ _ligne("M166 168L256 204L346 168M256 204V390", 7) \
				+ _forme("M34 420C28 360 76 324 128 336C160 298 222 304 246 334C286 306 338 312 360 340C420 324 484 362 478 422C474 472 420 492 256 492C92 492 40 472 34 420Z", "pierre", "M30 430C200 470 400 460 430 330L490 360V500H30Z", "M82 384C92 372 106 368 120 370", 12, 16) \
				+ _ligne("M246 334C252 352 250 368 240 382M360 340C366 356 364 370 356 380", 7)
		"recolte":
			var epi := _tube("M256 470V130", "or", 12, "", 10) \
				+ _groupe("rotate(-34 216 270)", _forme("M216 220C254 250 254 296 216 318C178 296 178 250 216 220Z", "or", "M216 220C254 250 254 296 216 318C230 290 230 250 216 220Z", "", 10)) \
				+ _groupe("rotate(34 296 270)", _forme("M296 220C334 250 334 296 296 318C258 296 258 250 296 220Z", "or", "M296 220C334 250 334 296 296 318C310 290 310 250 296 220Z", "", 10)) \
				+ _groupe("rotate(-34 216 196)", _forme("M216 146C254 176 254 222 216 244C178 222 178 176 216 146Z", "or", "M216 146C254 176 254 222 216 244C230 216 230 176 216 146Z", "", 10)) \
				+ _groupe("rotate(34 296 196)", _forme("M296 146C334 176 334 222 296 244C258 222 258 176 296 146Z", "or", "M296 146C334 176 334 222 296 244C310 216 310 176 296 146Z", "", 10)) \
				+ _groupe("rotate(-30 216 122)", _forme("M216 72C254 102 254 148 216 170C178 148 178 102 216 72Z", "or", "M216 72C254 102 254 148 216 170C230 142 230 102 216 72Z", "", 10)) \
				+ _groupe("rotate(30 296 122)", _forme("M296 72C334 102 334 148 296 170C258 148 258 102 296 72Z", "or", "M296 72C334 102 334 148 296 170C310 142 310 102 296 72Z", "", 10)) \
				+ _groupe("rotate(0 256 64)", _forme("M256 14C294 44 294 90 256 112C218 90 218 44 256 14Z", "or", "M256 14C294 44 294 90 256 112C270 84 270 44 256 14Z", "", 10))
			return _groupe("rotate(-26 256 440) translate(10 40) scale(.94)", epi) \
				+ _groupe("rotate(26 256 440) translate(20 40) scale(.94)", epi) \
				+ epi \
				+ _forme("M206 384H306L352 492H160Z", "or", "M280 384H306L352 492H270Z") \
				+ _ligne("M232 420L214 486M280 420L298 486", 7) \
				+ _forme("M186 344C230 360 282 360 326 344C340 344 344 396 328 400C282 414 230 414 184 400C168 396 172 344 186 344Z", "rouge", "M170 390C230 400 290 396 300 340H350V420H170Z", "M200 366C212 370 224 372 236 372")
		"outils":
			return _forme("M213 81L219 29L293 29L299 81L353 103L395 71L447 123L415 165L437 219L489 225L489 299L437 305L415 359L447 401L395 453L353 421L299 443L293 495L219 495L213 443L159 421L117 453L65 401L97 359L75 305L23 299L23 225L75 219L97 165L65 123L117 71L159 103Z", "orange", "M90 400C260 470 420 340 380 60L500 100V500H60Z", "M122 214C132 176 154 148 186 130", 12, 18) \
				+ _forme("M182 262A74 74 0 1 1 330 262A74 74 0 1 1 182 262Z", "nuit") \
				+ _groupe("rotate(42 256 256)", _forme("M226 120H286V470C286 500 226 500 226 470Z", "bois", "M262 120H290V500H246C262 470 262 200 262 120Z") \
					+ _forme("M128 44H330C392 44 410 92 416 142C380 126 356 126 330 146H128C110 146 110 44 128 44Z", "acier", "M110 112H420V160H110Z", "M146 70H236")) \
				+ _groupe("rotate(-42 256 256)", _forme("M214 176C166 150 158 84 196 40L222 92H290L316 40C354 84 346 150 298 176V440C298 494 214 494 214 440Z", "eau", "M262 80H360V500H240C264 460 262 200 262 80Z", "M238 210V300") \
					+ _forme("M242 438A14 14 0 1 1 270 438A14 14 0 1 1 242 438Z", "nuit", "", "", 8))
		"plats":
			return _tube("M146 150C100 110 184 76 142 28", "creme", 18, "", 10) \
				+ _tube("M262 150C216 110 300 76 258 28", "creme", 18, "", 10) \
				+ _tube("M378 150C332 110 416 76 374 28", "creme", 18, "", 10) \
				+ _forme("M30 260A226 82 0 1 1 482 260A226 82 0 1 1 30 260Z", "creme", "M30 260A226 82 0 0 0 482 260V350H30Z") \
				+ _forme("M78 262C100 190 412 190 434 262C400 316 112 316 78 262Z", "orange", "", "", 9) \
				+ _forme("M118 264C104 196 218 176 226 252C220 288 140 292 118 264Z", "creme", "M118 262C150 280 200 270 214 214L240 280L130 300Z", "", 10) \
				+ _forme("M232 262C218 190 340 172 346 250C340 290 254 292 232 262Z", "creme", "M232 260C264 280 316 268 332 210L356 280L246 300Z", "", 10) \
				+ _forme("M352 270C344 200 384 164 440 166C450 226 412 270 352 270Z", "vert", "M352 270C390 240 420 210 440 166C450 226 412 270 352 270Z", "", 10) \
				+ _forme("M30 268C100 330 412 330 482 268C482 392 414 470 336 478V492H176V478C98 470 30 392 30 268Z", "rouge", "M50 380C200 450 380 420 420 270L490 250V500H60Z", "M74 340C88 380 112 408 142 424", 12, 18)
		"combat":
			return _forme("M256 22C324 66 400 82 474 78C492 290 412 430 256 492C100 430 20 290 38 78C112 82 188 66 256 22Z", "or", "M256 492C412 430 492 290 474 78L420 82C430 270 380 380 220 476Z") \
				+ _forme("M256 84C310 114 362 128 416 128C424 290 366 378 256 428C146 378 88 290 96 128C150 128 202 114 256 84Z", "rouge", "M256 428C366 378 424 290 416 128L360 124C370 270 320 360 210 404Z", "M128 166C126 206 130 240 140 268", 10, 16) \
				+ _forme("M256 136L289 213L372 220L309 275L328 357L256 314L184 357L203 275L140 220L223 213Z", "creme", "M256 380L340 370L372 200L290 200C300 260 280 300 220 330Z", "", 11)
		"grelot":
			return _groupe("rotate(-8 256 256)", _forme("M70 304A186 186 0 1 1 442 304A186 186 0 1 1 70 304Z", "or", "M90 380C230 450 400 380 390 150L460 200V500H70Z", "M112 262C124 212 152 178 190 160", 12, 20) \
					+ _forme("M74 280C180 322 332 322 438 280C466 276 470 332 444 340C330 380 182 380 68 340C42 332 46 276 74 280Z", "or", "M50 326C180 370 330 370 470 320V390H50Z") \
					+ _tube("M256 408V476", "nuit", 10, "", 6) \
					+ _forme("M224 404A32 32 0 1 1 288 404A32 32 0 1 1 224 404Z", "nuit", "", "", 10) \
					+ _forme("M250 120C190 160 90 142 70 50C150 14 240 40 250 120Z", "rouge", "M250 120C190 160 90 142 70 50C130 100 200 124 250 120Z", "M112 60C134 54 154 56 172 62") \
					+ _forme("M262 120C322 160 422 142 442 50C362 14 272 40 262 120Z", "rouge", "M262 120C322 160 422 142 442 50C390 100 320 124 262 120Z") \
					+ _forme("M224 78H288C310 78 310 150 288 150H224C202 150 202 78 224 78Z", "rouge", "M200 124H320V160H200Z", "M226 98H248"))
		"foulard":
			return _forme("M352 200C410 130 456 124 492 128L468 188L498 232C430 260 380 246 352 200Z", "rouge", "M352 200C410 200 450 196 470 188L498 232C430 260 380 246 352 200Z") \
				+ _forme("M352 216C430 236 470 300 466 376L408 350L372 392C340 330 330 270 352 216Z", "rouge", "M352 216C400 270 420 310 408 350L372 392C340 330 330 270 352 216Z") \
				+ _forme("M24 150C120 70 300 70 392 150C400 200 396 220 384 246C340 360 280 430 214 484C110 420 40 300 24 150Z", "rouge", "M214 484C280 430 400 330 400 170L340 200C330 300 260 380 170 440Z", "", 12, 12, '<path d="M20 262C140 350 262 350 400 266M60 352C150 400 246 402 330 352" fill="none" stroke="#ffc93c" stroke-width="22"/>') \
				+ _forme("M24 150C120 70 300 70 392 150C410 176 396 224 366 226C270 270 140 270 48 226C20 210 14 176 24 150Z", "rouge", "M20 200C140 250 290 250 400 190V280H20Z", "M66 156C104 134 146 124 188 122", 12, 16) \
				+ _forme("M322 160C346 126 404 140 412 182C418 230 372 262 334 238C308 220 306 186 322 160Z", "rouge", "M316 226C360 230 390 200 384 146L430 170V260H320Z", "M342 176C348 170 356 168 362 168")
		"medaille":
			return _forme("M92 24H204L300 220H190Z", "eau", "M150 24H204L300 220H246Z") \
				+ _forme("M420 24H308L212 220H322Z", "rouge", "M420 24H366L266 220H322Z") \
				+ _forme("M178 170H334C352 170 352 224 334 224H178C160 224 160 170 178 170Z", "or", "M160 202H352V230H160Z") \
				+ _forme("M104 340A152 152 0 1 1 408 340A152 152 0 1 1 104 340Z", "or", "M120 410C250 460 370 390 370 230L430 270V500H110Z", "M132 320C138 286 156 258 180 240", 12, 16) \
				+ _forme("M256 240L285 304L355 312L304 359L317 428L256 394L195 428L208 359L157 312L227 304Z", "creme", "M256 450L330 440L354 290L286 300C290 350 260 380 210 400Z", "", 11)
		"collier":
			return _forme("M50 170C50 60 150 24 256 24C362 24 462 60 462 170V240C462 160 362 130 256 130C150 130 50 160 50 240Z", "eau", "M50 110C150 10 360 10 462 110V260C400 110 110 110 50 260Z") \
				+ _forme("M50 170C70 236 160 262 256 262C352 262 442 236 462 170L456 286C430 346 350 374 256 374C162 374 82 346 56 286Z", "eau", "M50 260C180 350 380 330 410 180L470 150V380H50Z", "M88 240L92 288") \
				+ _forme("M108 284A14 14 0 1 1 136 284A14 14 0 1 1 108 284Z", "or", "", "", 8) \
				+ _forme("M376 284A14 14 0 1 1 404 284A14 14 0 1 1 376 284Z", "or", "", "", 8) \
				+ _forme("M231 239L233 200L279 200L281 239L312 252L342 226L374 258L348 288L361 319L400 321L400 367L361 369L348 400L374 430L342 462L312 436L281 449L279 488L233 488L231 449L200 436L170 462L138 430L164 400L151 369L112 367L112 321L151 319L164 288L138 258L170 226L200 252Z", "or", "M150 430C260 470 350 390 340 220L420 260V500H130Z", "M182 330C186 306 200 288 220 278", 12, 14) \
				+ _forme("M208 344A48 48 0 1 1 304 344A48 48 0 1 1 208 344Z", "rouge", "M220 380C270 390 300 350 290 290L320 310V400H220Z", "M236 334Q240 322 250 318", 12, 11)
		"sacoche":
			return _tube("M76 280C60 -20 452 -20 436 280", "cuir", 30, "M96 190C108 114 166 72 220 62") \
				+ _forme("M56 200H456C476 200 484 210 484 230L468 440C464 474 444 488 412 488H100C68 488 48 474 44 440L28 230C28 210 36 200 56 200Z", "bois", "M40 400C200 470 400 440 420 200H500V500H40Z") \
				+ _forme("M56 170H456C486 170 494 190 490 216C478 310 400 364 256 364C112 364 34 310 22 216C18 190 26 170 56 170Z", "cuir", "M20 250C160 350 380 340 430 170H500V380H20Z", "M68 206H170", 12, 16) \
				+ _forme("M212 316H300C312 316 316 324 314 334L304 410C300 430 212 430 208 410L198 334C196 324 200 316 212 316Z", "or", "M200 380C250 396 280 380 284 310H330V440H200Z", "M224 340V362") \
				+ _forme("M242 356H270V386H242Z", "nuit", "", "", 8)
		"cape":
			return _forme("M150 90H362C380 230 420 350 488 440C450 432 424 440 400 464C360 436 330 446 304 484C274 456 238 456 208 484C182 446 152 436 112 464C88 440 62 432 24 440C92 350 132 230 150 90Z", "rouge", "M24 440C160 420 330 400 330 90H400L490 440L480 500H20Z", "M150 230C140 276 124 316 104 350", 12, 16) \
				+ _ligne("M216 200C212 300 196 380 172 432M296 200C300 300 316 380 340 432", 8) \
				+ _forme("M126 62C156 24 214 26 256 54C298 26 356 24 386 62C426 66 434 122 402 142C390 184 340 190 316 172C290 200 222 200 196 172C172 190 122 184 110 142C78 122 86 66 126 62Z", "creme", "M90 120C200 170 330 160 420 80V210H90Z", "M134 88C144 74 160 66 176 66", 12, 14) \
				+ _forme("M256 96L306 150L256 210L206 150Z", "or", "M256 210L306 150L256 96L266 150Z") \
				+ _forme("M238 152A18 18 0 1 1 274 152A18 18 0 1 1 238 152Z", "eau", "", "", 8)
		"hotte":
			return _tube("M92 200C-10 200 10 440 130 420", "cuir", 22) \
				+ _tube("M420 200C522 200 502 440 382 420", "cuir", 22) \
				+ _groupe("translate(150 150) rotate(-22) scale(0.95)", _forme("M0 -110L58 -34L46 110H-46L-58 -34Z", "eau", "M58 -34L46 110H0V-12Z", "M-30 -34L-10 -66", 12, 13) \
					+ _ligne("M-58 -34L0 -12L58 -34M0 -12V110", 7)) \
				+ _groupe("translate(362 150) rotate(22) scale(0.95)", _forme("M0 -110L58 -34L46 110H-46L-58 -34Z", "eau", "M58 -34L46 110H0V-12Z", "M-30 -34L-10 -66", 12, 13) \
					+ _ligne("M-58 -34L0 -12L58 -34M0 -12V110", 7)) \
				+ _groupe("translate(256 132) rotate(0) scale(1.08)", _forme("M0 -110L58 -34L46 110H-46L-58 -34Z", "eau", "M58 -34L46 110H0V-12Z", "M-30 -34L-10 -66", 12, 13) \
					+ _ligne("M-58 -34L0 -12L58 -34M0 -12V110", 7)) \
				+ _forme("M74 200H438L388 454C382 484 350 492 320 492H192C162 492 130 484 124 454Z", "bois", "M60 410C220 470 380 420 410 200H460V500H60Z", "M116 300L130 372") \
				+ _ligne("M94 306H418M110 392H402M178 220L200 484M256 220V486M334 220L312 484", 8) \
				+ _forme("M72 188H440C476 188 476 252 440 252H72C36 252 36 188 72 188Z", "or", "M40 226H480V260H40Z", "M84 208H190")
		"ailes":
			var aile := _forme("M244 350C190 356 130 344 84 318C84 388 150 436 236 420Z", "ciel", "M84 340C120 390 190 400 244 390V430H84Z") \
				+ _forme("M246 312C190 300 110 286 52 236C36 306 96 366 240 372Z", "ciel", "M46 262C100 330 180 340 246 340V380H40Z") \
				+ _forme("M246 296C236 170 110 180 28 60C4 140 22 208 72 248C100 290 180 330 246 330Z", "creme", "M20 100C40 190 130 270 246 290V340C120 320 0 240 10 60Z", "M66 130C90 154 120 172 146 182", 12, 14)
			return aile \
				+ _groupe("translate(512 0) scale(-1 1)", aile) \
				+ _forme("M256 236L322 326L256 470L190 326Z", "or", "M256 470L322 326L256 236L272 326Z", "M222 322L246 288") \
				+ _forme("M232 336A24 24 0 1 1 280 336A24 24 0 1 1 232 336Z", "rouge", "", "", 9)
		"bottes":
			return _forme("M206 60H430V300C470 330 482 380 476 430H60C40 330 90 290 206 270Z", "cuir", "M60 400C240 420 370 350 360 60H500V440H50Z", "M240 160V196", 12, 16) \
				+ _forme("M42 420H480C496 420 496 486 480 486H42C24 486 24 420 42 420Z", "nuit", "M20 456H500V490H20Z") \
				+ _forme("M50 420C34 320 96 280 178 288C222 312 232 364 222 420Z", "acier", "M50 400C140 410 190 370 180 280L240 300V430H40Z", "M86 356C92 334 108 322 126 320", 12, 16) \
				+ _forme("M200 24H436C460 24 460 104 436 104H200C176 104 176 24 200 24Z", "or", "M180 72H456V110H180Z", "M212 46H290") \
				+ _tube("M216 222H422", "rouge", 30, "", 11) \
				+ _forme("M290 188H356V256H290Z", "or", "", "", 11) \
				+ _forme("M312 210H334V234H312Z", "nuit", "", "", 6)
		"sabots":
			var sabot := _forme("M22 176C34 160 58 172 76 190C120 196 160 178 196 146C230 116 262 104 300 104H424C468 104 484 134 482 176L472 372H362L340 344H262L240 372C130 384 30 330 22 176Z", "or", "M22 200C130 330 400 330 420 90L500 110V390H60Z", "M92 232C130 230 162 216 190 194", 12, 20) \
				+ _forme("M276 140A92 38 0 1 1 460 140A92 38 0 1 1 276 140Z", "nuit") \
				+ _forme("M196 146C224 122 250 110 278 106C262 170 300 208 372 214L360 270C262 262 196 220 196 146Z", "rouge", "M196 160C220 220 290 250 366 240L360 270C262 262 196 220 196 146Z")
			return _groupe("translate(118 -20) scale(.76)", sabot) \
				+ _groupe("translate(-6 130) scale(.92)", sabot)
		"patins":
			return _forme("M70 428A62 62 0 1 1 194 428A62 62 0 1 1 70 428Z", "or", "M90 460C140 480 170 440 160 380L200 390V500H90Z") \
				+ _forme("M302 428A62 62 0 1 1 426 428A62 62 0 1 1 302 428Z", "or", "M322 460C372 480 402 440 392 380L432 390V500H322Z") \
				+ _forme("M112 428A20 20 0 1 1 152 428A20 20 0 1 1 112 428Z", "rouge", "", "", 9) \
				+ _forme("M344 428A20 20 0 1 1 384 428A20 20 0 1 1 344 428Z", "rouge", "", "", 9) \
				+ _forme("M88 60H300C304 170 340 206 400 214C470 224 488 270 478 340H60C40 290 74 240 88 200Z", "eau", "M50 300C220 330 280 220 250 60H310L500 230V350H50Z", "M120 140V190", 12, 16) \
				+ _forme("M356 340C360 280 394 238 440 226C484 250 488 296 478 340Z", "rouge", "M356 340C420 330 450 290 440 226L490 240V345Z") \
				+ _forme("M62 326H466C486 326 486 384 466 384H62C42 384 42 326 62 326Z", "acier", "M40 358H490V390H40Z", "M74 344H170") \
				+ _forme("M78 24H308C330 24 330 92 308 92H78C56 92 56 24 78 24Z", "creme", "M56 64H330V100H56Z") \
				+ _tube("M230 142L312 126", "creme", 14, "", 9) \
				+ _tube("M252 194L334 170", "creme", 14, "", 9) \
				+ _forme("M176 148L112 238H158L138 306L226 206H178Z", "or", "", "", 10)
		"chaussons":
			var chausson := _forme("M40 170C40 70 90 30 140 30C190 30 240 70 240 170V400C240 460 200 484 140 484C80 484 40 460 40 400Z", "rose", "M40 440C140 470 200 420 200 60L250 90V490H40Z") \
				+ _forme("M78 160A62 84 0 1 1 202 160A62 84 0 1 1 78 160Z", "nuit", "", "", 10) \
				+ _forme("M74 250C20 120 70 80 100 110C126 136 130 200 128 240Z", "creme", "", "", 11) \
				+ _forme("M206 250C260 120 210 80 180 110C154 136 150 200 152 240Z", "creme", "", "", 11) \
				+ _ligne("M84 146C86 172 92 194 100 214M196 146C194 172 188 194 180 214", 13, "#ff86ad") \
				+ _forme("M24 350C24 250 80 220 140 220C200 220 256 250 256 350C256 440 210 484 140 484C70 484 24 440 24 350Z", "creme", "M30 400C120 460 200 400 210 240L270 280V490H30Z", "M62 316C68 292 82 278 98 270", 12, 16) \
				+ _forme("M83 344A13 17 0 1 1 109 344A13 17 0 1 1 83 344Z", "nuit", "", "", 5) \
				+ _forme("M171 344A13 17 0 1 1 197 344A13 17 0 1 1 171 344Z", "nuit", "", "", 5) \
				+ _aplat("M48 382A18 11 0 1 1 84 382A18 11 0 1 1 48 382Z", "#ff8fb0") \
				+ _aplat("M196 382A18 11 0 1 1 232 382A18 11 0 1 1 196 382Z", "#ff8fb0") \
				+ _forme("M126 370H154L140 388Z", "rose", "", "", 7) \
				+ _ligne("M140 390Q124 410 110 398M140 390Q156 410 170 398", 7)
			return _groupe("rotate(-7 140 256) translate(-6 4) scale(.93)", chausson) \
				+ _groupe("translate(246 18) rotate(7 140 256) scale(.93)", chausson)
		# Essences de biome (donnees/aventure.json, biomes) : liées au compte, jamais sur le marché Steam.
		"essence_souterrains":
			return _forme("M256 20L392 160L340 420H172L120 160Z", "violet", "M256 20L392 160L340 420H256Z", "M172 164L224 104", 12, 18) \
				+ _ligne("M120 160L256 206L392 160M256 206V410", 8) \
				+ _forme("M50 426C50 372 110 356 150 376C190 346 236 356 256 384C286 350 340 350 366 376C420 358 464 384 462 430C456 480 380 492 256 492C130 492 54 480 50 426Z", "pierre", "M50 440C200 470 400 460 420 360L480 380V500H50Z", "M92 406C102 396 114 394 126 396") \
				+ _forme("M436 34Q446 74 486 84Q446 94 436 134Q426 94 386 84Q426 74 436 34Z", "creme", "", "", 9) \
				+ _forme("M76 188Q83.6 218.4 114 226Q83.6 233.6 76 264Q68.4 233.6 38 226Q68.4 218.4 76 188Z", "creme", "", "", 9)
		"essence_rivages":
			return _forme("M256 20C370 150 416 226 416 304A160 160 0 0 1 96 304C96 226 142 150 256 20Z", "ciel", "M110 370C260 420 370 330 320 80L430 220V480H110Z", "M142 300C144 256 166 212 196 170", 12, 22) \
				+ _ligne("M172 330Q214 296 256 330T340 330", 18, "#fff4dc") \
				+ _forme("M26 446C60 400 104 400 140 432C176 400 220 400 256 432C292 400 336 400 372 432C408 400 452 400 486 446C480 492 440 492 400 492H112C72 492 32 492 26 446Z", "eau", "M20 470C160 460 380 470 490 440V500H20Z", "M58 440C72 428 88 426 102 432") \
				+ _forme("M434 46Q444 86 484 96Q444 106 434 146Q424 106 384 96Q424 86 434 46Z", "creme", "", "", 9)
		"essence_hauteurs":
			return _forme("M84 486C110 280 220 90 440 22C482 160 440 290 350 350L362 380C290 420 200 424 130 424C116 444 106 466 100 486Z", "or", "M84 486C200 340 330 170 440 22C482 160 440 290 350 350L362 380C290 420 200 424 130 424Z", "M184 270C214 216 256 168 306 130", 12, 18) \
				+ _ligne("M84 486C180 330 280 200 392 84M258 258C294 270 334 266 372 250M206 326C246 338 292 336 336 322", 8) \
				+ _forme("M330 484C290 484 276 432 314 414C318 368 384 360 404 396C450 382 492 416 484 452C480 480 460 488 440 488Z", "creme", "M290 456C360 480 440 460 460 390L500 420V500H290Z", "", 11) \
				+ _forme("M104 40Q118 96 174 110Q118 124 104 180Q90 124 34 110Q90 96 104 40Z", "ciel", "", "", 9)
	return ""
