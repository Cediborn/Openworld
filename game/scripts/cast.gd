class_name Cast
extends RefCounted
## The main cast's looks, matched to the user's turnaround sheets
## (production/qa/reference/characters). Faces are the photo faces made from the
## head sheets (tools/creatures/refmodel/heads.py), clothes the costumes cut from
## the full-length sheets (tools/creatures/refmodel/costumes.py).

const ROWAN := {
	"model": "male", "costume": "rowan", "kit": "peasant", "hair_style": "parted", "skin": 1, "face": 0, "photo_face": "rowan",
	"jacket": Color(0.6, 0.53, 0.42), "sleeves": Color(0.6, 0.53, 0.42), "pants": Color(0.52, 0.45, 0.35),
	"boots": Color(0.27, 0.18, 0.12), "hair": Color(0.5, 0.36, 0.24),
	"accessories": [],
}

const ELARA := {
	"model": "female", "costume": "elara", "kit": "peasant", "hair_style": "long", "skin": 0, "face": 0, "photo_face": "elara",
	"jacket": Color(0.68, 0.61, 0.5), "sleeves": Color(0.68, 0.61, 0.5), "pants": Color(0.24, 0.18, 0.13),
	"boots": Color(0.33, 0.19, 0.12), "hair": Color(0.58, 0.26, 0.12),
	"accessories": [],
}

## A travelling scholar with a staff, who knows what the mark on your hand is.
const ALDRIC := {
	"model": "male", "costume": "aldric", "kit": "peasant", "hair_style": "parted", "skin": 1, "face": 0, "photo_face": "aldric",
	"jacket": Color(0.22, 0.17, 0.14), "pants": Color(0.16, 0.14, 0.12), "boots": Color(0.24, 0.17, 0.12), "hair": Color(0.5, 0.42, 0.37),
	"accessories": [],
}

## The old king's granddaughter, brought up by his falconer.
const MAELIS := {
	"model": "female", "costume": "maelis_caldor", "kit": "peasant", "hair_style": "long", "skin": 0, "face": 0, "photo_face": "maelis_caldor",
	"jacket": Color(0.28, 0.29, 0.16), "pants": Color(0.2, 0.16, 0.13), "boots": Color(0.24, 0.17, 0.12), "hair": Color(0.32, 0.16, 0.11),
	"accessories": [],
}

## Lord of Valcourt, once the old king's marshal, in the iron crown he had made for himself.
const ODRAN := {
	"model": "male", "costume": "odran_valcourt", "kit": "ranger", "hair_style": "buzzed", "skin": 1, "face": 0, "photo_face": "odran_valcourt",
	"jacket": Color(0.3, 0.06, 0.06), "pants": Color(0.16, 0.16, 0.17), "boots": Color(0.2, 0.15, 0.12), "hair": Color(0.4, 0.4, 0.4),
	"accessories": [],
}

## A ronin with a straw hat on his back and his family's mark still on his jacket. The second to travel with you.
const KAIZEN := {
	"model": "male", "costume": "kaizen", "kit": "peasant", "hair_style": "parted", "skin": 1, "face": 0, "photo_face": "kaizen", "lids": 0.10,
	"jacket": Color(0.15, 0.20, 0.30), "pants": Color(0.16, 0.15, 0.13), "boots": Color(0.35, 0.28, 0.18), "hair": Color(0.08, 0.08, 0.08),
	"accessories": [],
}

## The man who cut his own name out of the book: holes where the crests were, a white mask at his belt. When he
## fights he wears it (KAGE_MASKED).
const KAGE := {
	"model": "male", "costume": "kage", "kit": "peasant", "hair_style": "parted", "skin": 1, "face": 0, "photo_face": "kage", "lids": 0.20,
	"jacket": Color(0.10, 0.10, 0.11), "pants": Color(0.10, 0.10, 0.11), "boots": Color(0.12, 0.11, 0.10), "hair": Color(0.20, 0.20, 0.21),
	"accessories": [], "without": ["facemask"],
}

## The lord of Hanakawa, who has not slept in the dark for a month.
const HISATO := {
	"model": "male", "costume": "hisato", "kit": "peasant", "hair_style": "parted", "skin": 1, "face": 0, "photo_face": "hisato", "lids": 0.28,
	"jacket": Color(0.09, 0.22, 0.14), "pants": Color(0.17, 0.17, 0.16), "boots": Color(0.6, 0.58, 0.52), "hair": Color(0.45, 0.45, 0.44),
	"accessories": [],
}

## Elara's grandmother, in the tea house's apron, without her name.
const ISOLDE := {
	"model": "female", "costume": "isolde", "kit": "peasant", "hair_style": "long", "skin": 0, "face": 0, "photo_face": "isolde", "stance": "Stand_Kimono",
	"jacket": Color(0.17, 0.27, 0.40), "pants": Color(0.17, 0.27, 0.40), "boots": Color(0.45, 0.44, 0.40), "hair": Color(0.70, 0.69, 0.66),
	"accessories": [],
}

## Lord Hisato's granddaughter, who found the hole in the book: a plum kimono with white blossoms, a comb in her hair.
const SHIORI := {
	"model": "female", "costume": "shiori", "kit": "peasant", "hair_style": "buns", "skin": 1, "face": 0, "photo_face": "shiori", "stance": "Stand_Kimono", "lids": 0.12,
	"jacket": Color(0.40, 0.24, 0.30), "pants": Color(0.40, 0.24, 0.30), "boots": Color(0.82, 0.80, 0.78), "hair": Color(0.05, 0.05, 0.06),
	"accessories": [],
}

## A soldier of Valcourt's guard: the same red and charcoal, no gold. (Armour puts the kettle hat on.)
const GUARD := {
	"model": "male", "costume": "valcourt_guard", "kit": "ranger", "hair_style": "buzzed", "jacket": Color(0.3, 0.06, 0.06),
	"pants": Color(0.16, 0.16, 0.17), "boots": Color(0.2, 0.15, 0.12), "hair": Color(0.25, 0.18, 0.12), "accessories": [],
}

## What nests round the lake where Tsukimi was. (Nobody of the cast; CrowMan wears it.)
const CROW := {
	"model": "male", "costume": "crow_man", "kit": "peasant", "headless": true, "hair_style": "none", "skin": 1, "face": 0, "photo_face": "",
	"jacket": Color(0.1, 0.1, 0.12), "pants": Color(0.1, 0.1, 0.12), "boots": Color(0.1, 0.1, 0.1), "hair": Color(0, 0, 0), "accessories": [],
}

## The royal treasurer of Kesargarh, who can tell you what you are worth, and keeps in his sash the paper that
## says what he was: eleven silver.
const SONERI := {
	"model": "male", "costume": "soneri", "kit": "peasant", "hair_style": "buzzed", "skin": 2, "face": 0, "photo_face": "soneri",
	"jacket": Color(0.78, 0.70, 0.52), "pants": Color(0.80, 0.77, 0.70), "boots": Color(0.46, 0.30, 0.14), "hair": Color(0.85, 0.48, 0.18),
	"accessories": [],
}

## The same man when his pride has turned him to gold: plate from crown to toe, and fire in the cracks of it.
const SONERI_GOLD := {
	"model": "male", "costume": "soneri_gold", "kit": "ranger", "hair_style": "buzzed", "skin": 2, "face": 0, "photo_face": "soneri",
	"jacket": Color(0.62, 0.46, 0.20), "pants": Color(0.18, 0.12, 0.09), "boots": Color(0.62, 0.46, 0.20), "hair": Color(0.85, 0.48, 0.18),
	"accessories": [],
}

## Osei of Kwaeso, who shoots first. (His rifle is a piece of its own: ExplorerBody.costume_part("rifle").)
const OSEI := {
	"model": "male", "costume": "osei", "kit": "ranger", "hair_style": "buzzed", "skin": 3, "face": 0, "photo_face": "osei",
	"jacket": Color(0.42, 0.28, 0.20), "pants": Color(0.38, 0.30, 0.20), "boots": Color(0.24, 0.18, 0.14), "hair": Color(0.05, 0.04, 0.04),
	"accessories": [], "gun": "oathpiercer",
}
## And from the well at Jharna on (act 3).
const OSEI_SCAR := {
	"marked": "osei_scar", "blind": "right",
	"model": "male", "costume": "osei", "kit": "ranger", "hair_style": "buzzed", "skin": 3, "face": 0, "photo_face": "osei",
	"jacket": Color(0.42, 0.28, 0.20), "pants": Color(0.38, 0.30, 0.20), "boots": Color(0.24, 0.18, 0.14), "hair": Color(0.05, 0.04, 0.04),
	"accessories": [], "gun": "oathpiercer",
}

## His twin Asare, who asks first. Barefoot: the wolf in him wants to feel the ground.
const ASARE := {
	"model": "male", "costume": "asare", "kit": "peasant", "hair_style": "buzzed", "skin": 3, "face": 0, "photo_face": "asare",
	"jacket": Color(0.46, 0.36, 0.25), "pants": Color(0.30, 0.22, 0.17), "boots": Color(0.30, 0.18, 0.12), "hair": Color(0.05, 0.04, 0.04),
	"accessories": [],
}

## Boadu, keeper of the Golden Stool at Kwaeso (act 4): the big mourning cloth, one shoulder bare.
const BOADU := {
	"model": "male", "costume": "boadu", "kit": "peasant", "hair_style": "buzzed", "skin": 3, "face": 0, "photo_face": "boadu",
	"jacket": Color(0.36, 0.12, 0.10), "pants": Color(0.36, 0.12, 0.10), "boots": Color(0.30, 0.22, 0.15), "hair": Color(0.55, 0.53, 0.50),
	"accessories": [],
}

## His wife Serwaa, who died in the rains and knows it: a white headcloth and pale blue.
const SERWAA := {
	"model": "female", "costume": "serwaa", "kit": "peasant", "hair_style": "buns", "skin": 3, "face": 0, "photo_face": "kwaeso_oldwoman",
	"jacket": Color(0.70, 0.78, 0.85), "pants": Color(0.70, 0.78, 0.85), "boots": Color(0.30, 0.22, 0.15), "hair": Color(0.60, 0.58, 0.55),
	"accessories": ["headwrap_white"], "stance": "Stand_Clasp",
}

## Nana Asare, the twins' grandfather, the best hunter Kwaeso ever had: a brown smock full of charms.
const NANA_ASARE := {
	"model": "male", "costume": "nana_asare", "kit": "peasant", "hair_style": "buzzed", "skin": 3, "face": 0, "photo_face": "nana_asare",
	"jacket": Color(0.36, 0.25, 0.15), "pants": Color(0.32, 0.24, 0.16), "boots": Color(0.32, 0.18, 0.10), "hair": Color(0.55, 0.53, 0.50),
	"accessories": [],
}

## One nobody called: grey burial cloth and a cracked mask with no eyes.
const UNINVITED := {
	"model": "female", "costume": "uninvited", "kit": "peasant", "hair_style": "bald", "skin": 3, "face": 0, "headless": true,
	"jacket": Color(0.36, 0.34, 0.31), "pants": Color(0.36, 0.34, 0.31), "boots": Color(0.40, 0.34, 0.31), "hair": Color(0.2, 0.2, 0.2),
	"accessories": [],
}

## A boy of eight in a velvet coat, barefoot. Whoever puts him in a scene makes him 0.68 as tall as a man ("scale").
const BOY := {
	"model": "male", "costume": "vaelith_child", "kit": "peasant", "hair_style": "parted", "skin": 0, "face": 0, "photo_face": "vaelith_child", "big_head": 1.27,
	"jacket": Color(0.10, 0.12, 0.20), "pants": Color(0.12, 0.13, 0.18), "boots": Color(0.72, 0.52, 0.44), "hair": Color(0.10, 0.07, 0.05),
	"accessories": [],
}

## The man at the supper table (act 4): forty-odd, a black coat, and the boy's eyes.
const MAN := {
	"model": "male", "costume": "vaelith_man", "kit": "noble", "hair_style": "parted", "skin": 0, "face": 0, "photo_face": "vaelith_man",
	"jacket": Color(0.10, 0.10, 0.11), "pants": Color(0.09, 0.09, 0.10), "boots": Color(0.10, 0.09, 0.08), "hair": Color(0.13, 0.12, 0.12),
	"accessories": [],
}

const ALL := {"rowan": ROWAN, "elara": ELARA, "aldric": ALDRIC, "maelis_caldor": MAELIS, "odran_valcourt": ODRAN, "kaizen": KAIZEN, "kage": KAGE, "hisato": HISATO, "isolde": ISOLDE, "shiori": SHIORI, "crow": CROW, "soneri": SONERI, "soneri_gold": SONERI_GOLD, "osei": OSEI, "osei_scar": OSEI_SCAR, "asare": ASARE, "boy": BOY, "man": MAN, "boadu": BOADU, "serwaa": SERWAA, "nana_asare": NANA_ASARE, "uninvited": UNINVITED}
