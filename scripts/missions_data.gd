# RAKIB OPEN WORLD — generated missions data (v0.9.0 Update 2)
# DATA-DRIVEN: 94 missions (ids 6-99) from 6 TEMPLATES (see
# build_generated) + 200 NEW missions (ids 100-299) from 5 NEW
# templates (night / beach / chain / help2 / collect2, see
# build_new). Total generated: 294; with the 6 originals: 300.
# (talk / deliver / collect / reach / visit2 / help) x the 10 existing
# NPCs x the 5 zones (City / Village / Jungle / Mountain / Coast).
# Nothing here is hand-written story: every mission is assembled from
# a template + an NPC + a zone landmark, deterministically (same ids,
# same titles, every run — no randf, so saves and the board stay
# stable). The 6 original missions (ids 0-5) live in missions.gd
# DEFS and are NOT touched by this file.
#
# Each generated mission has: unique id + idx, Bengali+English title
# and description, template type, target NPC (and npc2 for deliver),
# target position(s), zone, reward in gold, and completion condition
# (count + radius). All targets resolve through the SAME runtime
# systems as the original 6: NPC positions via NPCBuilder, XZ
# distance checks, the gold beacon + minimap marker, mission_effects.
class_name MissionsData
extends RefCounted

const GENERATED_COUNT := 94
const FIRST_GEN_IDX := 6

# v0.9.0 Update 2: 200 NEW missions (ids 100-299) from 5 NEW
# templates — night / beach / chain / help2 / collect2 — built by
# build_new() below. Total: 6 original + 94 generated + 200 new = 300.
# Same rules as build_generated(): deterministic (index math only, no
# randf), BN+EN text, gold rewards, sequential unlock. The new
# templates reuse the existing runtime mechanics in missions.gd:
# night = reach, beach/collect2 = collect (orbs), chain = deliver
# with 3 stops, help2 = help with 2 landmarks.
const NEW_COUNT := 200
const FIRST_NEW_IDX := 100

const NEW_TEMPLATES := ["night", "beach", "chain", "help2", "collect2"]

const TEMPLATES := ["talk", "deliver", "collect", "reach", "visit2", "help"]

const ZONES := ["City", "Village", "Jungle", "Mountain", "Coast"]
const ZONES_BN := {
	"City": "শহর",
	"Village": "গ্রাম",
	"Jungle": "জঙ্গল",
	"Mountain": "পাহাড়",
	"Coast": "উপকূল",
}

# name, role EN, role BN, zone
const NPC_TABLE := [
	["Rahim", "City Guard", "শহরের প্রহরী", "City"],
	["Karim", "Shopkeeper", "দোকানদার", "City"],
	["Amina", "Village Woman", "গ্রামের মহিলা", "Village"],
	["Sakib", "Village Man", "গ্রামের মানুষ", "Village"],
	["Jamal", "Farmer", "কৃষক", "Village"],
	["Rafiq", "Fisherman", "জেলে", "Coast"],
	["Tenzing", "Mountaineer", "পর্বতারোহী", "Mountain"],
	["Arif", "Jungle Explorer", "জঙ্গলের অভিযাত্রী", "Jungle"],
	["Rafi", "Village Child", "গ্রামের ছেলে", "Village"],
	["Dadi", "Village Elder", "গ্রামের বড়ো", "Village"],
]

# Landmarks per zone: name EN, name BN, x, z, radius (m).
# Positions are all on verified dry land (NPC spots, herb spots,
# peak / lighthouse / beach from the v0.6.0 E2E run) so a "reach"
# check (XZ distance) is always walkable to.
const LANDMARKS := {
	"City": [
		["City Plaza", "শহরের চত্বর", 0, 1050, 30.0],
		["Market Street", "বাজারের রাস্তা", 300, 1400, 30.0],
		["City Park", "শহরের পার্ক", -600, 1200, 30.0],
		["North Square", "উত্তরের মোড়", 0, 500, 30.0],
	],
	"Village": [
		["Old Well", "পুরনো কূয়ো", 2900, 1200, 25.0],
		["Village Fields", "গ্রামের মাঠ", 2700, 500, 30.0],
		["Hay Bales", "খড়ের গাদা", 2750, 900, 25.0],
		["Village Pond", "গ্রামের পুকুর", 2600, 800, 25.0],
	],
	"Jungle": [
		["Herb Clearing", "ভেষজের মাঠ", -2700, -1200, 25.0],
		["Bamboo Grove", "বাঁশবন", -2400, -1400, 25.0],
		["Lake Shore", "হ্রদের ধার", -2100, -1100, 25.0],
		["Deep Jungle", "গভীর জঙ্গল", -2900, -1500, 25.0],
	],
	"Mountain": [
		["Mountain Peak", "পাহাড়ের চূড়া", 500, -3400, 30.0],
		["Snow Ridge", "তুষার শৃঙ্গ", 1500, -3000, 40.0],
		["Mountain Base", "পাহাড়ের পাদদেশ", 0, -1750, 30.0],
		["High Pass", "উঁচু গিরিপথ", -1000, -2800, 40.0],
	],
	"Coast": [
		["Lighthouse", "বাতিঘর", -1750, 2950, 40.0],
		["Sandy Beach", "বালির সৈকত", -1800, 2800, 40.0],
		["Fishing Spot", "মাছ ধরার জায়গা", -1750, 2700, 40.0],
		["West Beach", "পশ্চিম সৈকত", -1650, 2950, 40.0],
	],
}

# Collectible per zone: item singular, item plural, item BN, anchor x,
# anchor z, orb colour. (Wheat's plural is Wheat — "3 Wheats" was wrong.)
const COLLECT_ITEMS := {
	"City": ["Coin", "Coins", "মুদ্রা", 0, 1050, Color(1.0, 0.8, 0.15)],
	"Village": ["Wheat", "Wheat", "গম", 2700, 500, Color(1.0, 0.85, 0.3)],
	"Jungle": ["Herb", "Herbs", "ভেষজ", -2500, -1000, Color(0.3, 1.0, 0.4)],
	"Mountain": ["Crystal", "Crystals", "স্ফটিক", 0, -1750, Color(0.7, 0.9, 1.0)],
	"Coast": ["Shell", "Shells", "ঝিনুক", -1800, 2800, Color(1.0, 0.6, 0.75)],
}
# Orb scatter around the anchor (5 orbs; collect uses the first 3,
# beach the first 4, collect2 all 5 — the count cap in
# _build_gen_collectibles keeps the old missions at 3).
const COLLECT_OFFSETS := [Vector3(14, 0, 10), Vector3(-16, 0, 8), Vector3(8, 0, -18), Vector3(-6, 0, 16), Vector3(18, 0, -8)]

# Night flavours: title EN, title BN, desc EN, desc BN.
# {lm} / {lm_bn} are the landmark, filled in at build time.
# NOTE: night missions are reach mechanics with night flavour text —
# there is no time-of-day gate (day/night state lives elsewhere);
# they complete by walking to the landmark, day or night.
const NIGHT_FLAVOURS := [
	["Night Walk to {lm}", "রাতে {lm_bn} হাঁটুন",
		"Walk to {lm} under the stars — the night road is quiet.", "তারার নিচে {lm_bn} পর্যন্ত হেঁটে যান — রাতের রাস্তা শান্ত।"],
	["Moonlight at {lm}", "{lm_bn}-এ চাঁদের আলো",
		"Reach {lm} by moonlight.", "{lm_bn}-এ চাঁদের আলোয় পৌঁছান।"],
	["Night Patrol: {lm}", "রাতের টহল: {lm_bn}",
		"Patrol the night road out to {lm}.", "রাতের রাস্তা ধরে {lm_bn} পর্যন্ত টহল দিন।"],
]

# Beach flavours: title EN, title BN, desc EN, desc BN. {lm} = beach.
const BEACH_FLAVOURS := [
	["Beachcombing at {lm}", "{lm_bn}-এ সৈকতে খোঁজা",
		"Find the 4 glowing shells washed up on {lm}.", "{lm_bn}-এ ভেসে আসা ৪টি জ্বলজ্বলে ঝিনুক খুঁজুন।"],
	["Shell Hunt: {lm}", "ঝিনুক শিকার: {lm_bn}",
		"Collect 4 shells along {lm} before the tide comes in.", "জোয়ার আসার আগে {lm_bn} থেকে ৪টি ঝিনুক সংগ্রহ করুন।"],
]

# Talk flavours: title EN, title BN, desc EN, desc BN.
# {npc} / {role} / {role_bn} are filled in at build time.
const TALK_FLAVOURS := [
	["Say Hello to {npc}", "{npc}-কে সালাম দিন",
		"Say hello to {npc}, the {role}.", "{role_bn} {npc}-কে সালাম দিন।"],
	["Ask {npc} About the Road", "{npc}-কে রাস্তার কথা জিজ্ঞেস করুন",
		"Ask {npc} which road leads where.", "{npc}-কে জিজ্ঞেস করুন কোন রাস্তা কোথায় যায়।"],
	["Hear {npc}'s Story", "{npc}-এর গল্প শুনুন",
		"{npc} has a story to tell — stop and listen.", "{npc}-এর একটি গল্প আছে — থেমে শুনুন।"],
	["Ask {npc} About the Weather", "{npc}-কে আবহাওয়ার কথা জিজ্ঞেস করুন",
		"Ask {npc} what the weather will be like today.", "{npc}-কে জিজ্ঞেস করুন আজ আবহাওয়া কেমন হবে।"],
	["Check In With {npc}", "{npc}-এর খোঁজ নিন",
		"Check in with {npc} and see how they are doing.", "{npc}-এর খোঁজ নিন, কেমন আছেন দেখুন।"],
]

# Help tasks: task EN, task BN. Flow: talk to the NPC, then go to
# the zone landmark (two steps, count 2).
const HELP_TASKS := [
	["fetch fresh water", "টাটকা পানি আনুন"],
	["find the lost basket", "হারানো ঝুড়ি খুঁজুন"],
	["carry the heavy bag", "ভারী ব্যাগটি বহন করুন"],
	["check the old path", "পুরনো পথটি দেখে আসুন"],
]

const REWARDS := {"talk": 10, "reach": 15, "visit2": 25, "collect": 30, "help": 35, "deliver": 40,
	"night": 20, "beach": 35, "chain": 60, "help2": 45, "collect2": 40}

# Board colours: one per template (used by mission_board.gd).
const TYPE_COLORS := {
	"talk": Color(0.55, 0.8, 1.0),
	"deliver": Color(1.0, 0.8, 0.15),
	"collect": Color(0.3, 1.0, 0.45),
	"reach": Color(1.0, 0.55, 0.3),
	"visit2": Color(0.75, 0.55, 1.0),
	"help": Color(1.0, 0.45, 0.65),
	# v0.9.0 Update 2: new templates.
	"night": Color(0.5, 0.55, 1.0),
	"beach": Color(0.3, 0.85, 0.9),
	"chain": Color(1.0, 0.65, 0.15),
	"help2": Color(1.0, 0.6, 0.8),
	"collect2": Color(0.45, 1.0, 0.6),
}
const TYPE_LABELS := {
	"talk": "Talk • কথা",
	"deliver": "Deliver • পার্সেল",
	"collect": "Collect • সংগ্রহ",
	"reach": "Visit • ঘুরুন",
	"visit2": "Tour • ভ্রমণ",
	"help": "Help • সাহায্য",
	# v0.9.0 Update 2: new templates.
	"night": "Night • রাত",
	"beach": "Beach • সৈকত",
	"chain": "Chain • ধারাবাহিক",
	"help2": "Help+ • সাহায্য+",
	"collect2": "Collect+ • সংগ্রহ+",
}

static func zone_npcs(zone: String) -> Array:
	var out: Array = []
	for row in NPC_TABLE:
		if String(row[3]) == zone:
			out.append(row)
	return out

static func npc_row(npc_name: String) -> Array:
	for row in NPC_TABLE:
		if String(row[0]) == npc_name:
			return row
	return []

static func landmark(zone: String, li: int) -> Array:
	var lms: Array = LANDMARKS[zone]
	return lms[li % lms.size()]

static func landmark_pos(zone: String, li: int) -> Vector3:
	var lm := landmark(zone, li)
	return Vector3(float(lm[2]), 0.0, float(lm[3]))

static func _fill(s: String, npc: String, role: String, role_bn: String) -> String:
	return s.replace("{npc}", npc).replace("{role_bn}", role_bn).replace("{role}", role)

# Build all 94 generated missions (idx 6..99). Deterministic:
# template cycles every 6, zone cycles every 6-mission block, NPCs
# and landmarks rotate with coprime steps so neighbours differ.
static func build_generated() -> Array:
	var out: Array = []
	for idx in range(FIRST_GEN_IDX, FIRST_GEN_IDX + GENERATED_COUNT):
		var n := idx - FIRST_GEN_IDX
		var template: String = TEMPLATES[n % TEMPLATES.size()]
		var zone: String = ZONES[(n / TEMPLATES.size()) % ZONES.size()]
		var zone_bn: String = ZONES_BN[zone]
		var d := {
			"id": "gen_%02d" % idx,
			"idx": idx,
			"type": template,
			"zone": zone,
			"zone_bn": zone_bn,
			"npc": "",
			"npc2": "",
			"pos": Vector3.ZERO,
			"pos2": Vector3.ZERO,
			"count": 1,
			"radius": 30.0,
			"reward_gold": int(REWARDS[template]),
			"generated": true,
		}
		match template:
			"talk":
				var znpcs := zone_npcs(zone)
				var row: Array = znpcs[(idx * 3) % znpcs.size()]
				var npc := String(row[0])
				var fl: Array = TALK_FLAVOURS[(idx * 5 + 2) % TALK_FLAVOURS.size()]
				d["npc"] = npc
				d["title"] = _fill(String(fl[0]), npc, String(row[1]), String(row[2]))
				d["title_bn"] = _fill(String(fl[1]), npc, String(row[1]), String(row[2]))
				d["desc"] = _fill(String(fl[2]), npc, String(row[1]), String(row[2]))
				d["desc_bn"] = _fill(String(fl[3]), npc, String(row[1]), String(row[2]))
				d["count"] = 1
				d["target_text"] = "Talk to " + npc + " • " + npc + "-এর সঙ্গে কথা বলুন"
			"deliver":
				var znpcs2 := zone_npcs(zone)
				var row_a: Array = znpcs2[(idx * 3) % znpcs2.size()]
				var zone2: String = ZONES[(ZONES.find(zone) + 1) % ZONES.size()]
				var znpcs_b := zone_npcs(zone2)
				var row_b: Array = znpcs_b[(idx * 5) % znpcs_b.size()]
				var npc_a := String(row_a[0])
				var npc_b := String(row_b[0])
				d["npc"] = npc_a
				d["npc2"] = npc_b
				d["title"] = "Parcel: " + npc_a + " → " + npc_b
				d["title_bn"] = "পার্সেল: " + npc_a + " → " + npc_b
				d["desc"] = "Take the parcel from " + npc_a + " (" + zone + ") to " + npc_b + " (" + zone2 + ")."
				d["desc_bn"] = npc_a + " (" + zone_bn + ")-এর কাছ থেকে পার্সেল নিয়ে " + npc_b + " (" + String(ZONES_BN[zone2]) + ")-কে দিন।"
				d["count"] = 2
				d["target_text"] = npc_a + " → " + npc_b
			"collect":
				var item: Array = COLLECT_ITEMS[zone]
				d["pos"] = Vector3(float(item[3]), 0.0, float(item[4]))
				d["item"] = String(item[0])
				d["item_bn"] = String(item[2])
				d["title"] = "Collect 3 " + String(item[1]) + " in the " + zone
				d["title_bn"] = zone_bn + "-এ ৩টি " + String(item[2]) + " সংগ্রহ করুন"
				d["desc"] = "Find the 3 glowing " + String(item[1]).to_lower() + " near the " + zone + " and walk over them."
				d["desc_bn"] = zone_bn + "-এর আশেপাশে জ্বলজ্বলে ৩টি " + String(item[2]) + " খুঁজে সংগ্রহ করুন।"
				d["count"] = 3
				d["radius"] = 3.0
				d["target_text"] = "3 × " + String(item[0]) + " • " + String(item[1])
			"reach":
				var lm := landmark(zone, idx * 2 + 1)
				d["pos"] = Vector3(float(lm[2]), 0.0, float(lm[3]))
				d["radius"] = float(lm[4])
				d["title"] = "Visit " + String(lm[0])
				d["title_bn"] = String(lm[1]) + " ঘুরে আসুন"
				d["desc"] = "Walk to " + String(lm[0]) + " in the " + zone + "."
				d["desc_bn"] = zone_bn + "-এর " + String(lm[1]) + " পর্যন্ত হেঁটে যান।"
				d["count"] = 1
				d["target_text"] = String(lm[0]) + " • " + String(lm[1])
			"visit2":
				var lm1 := landmark(zone, idx * 2)
				var lm2 := landmark(zone, idx * 2 + 2)
				d["pos"] = Vector3(float(lm1[2]), 0.0, float(lm1[3]))
				d["pos2"] = Vector3(float(lm2[2]), 0.0, float(lm2[3]))
				d["radius"] = 15.0
				d["title"] = "Tour: " + String(lm1[0]) + " & " + String(lm2[0])
				d["title_bn"] = zone_bn + " ভ্রমণ: " + String(lm1[1]) + " ও " + String(lm2[1])
				d["desc"] = "Visit " + String(lm1[0]) + " and then " + String(lm2[0]) + " in the " + zone + "."
				d["desc_bn"] = zone_bn + "-এর " + String(lm1[1]) + " এবং তারপর " + String(lm2[1]) + " ঘুরে আসুন।"
				d["count"] = 2
				d["target_text"] = String(lm1[0]) + " → " + String(lm2[0])
			"help":
				var znpcs3 := zone_npcs(zone)
				var row3: Array = znpcs3[(idx * 3) % znpcs3.size()]
				var npc3 := String(row3[0])
				var task: Array = HELP_TASKS[(idx * 7) % HELP_TASKS.size()]
				var lm3 := landmark(zone, idx * 2)
				d["npc"] = npc3
				d["pos"] = Vector3(float(lm3[2]), 0.0, float(lm3[3]))
				d["radius"] = float(lm3[4])
				d["title"] = "Help " + npc3 + ": " + String(task[0])
				d["title_bn"] = npc3 + "-কে সাহায্য করুন: " + String(task[1])
				d["desc"] = "Talk to " + npc3 + " first, then " + String(task[0]) + " at " + String(lm3[0]) + " (" + zone + ")."
				d["desc_bn"] = "প্রথমে " + npc3 + "-এর সঙ্গে কথা বলুন, তারপর " + String(lm3[1]) + " (" + zone_bn + ")-এ গিয়ে " + String(task[1]) + "।"
				d["count"] = 2
				d["target_text"] = npc3 + " → " + String(lm3[0])
		d["reward_text"] = "+%d gold • সোনা" % int(d["reward_gold"])
		out.append(d)
	return out

# Build the 200 NEW missions (idx 100..299). Deterministic:
# template cycles every 5, zone cycles every 5-mission block;
# beach missions are always Coast. 40 per template, 8 per
# template per zone (beach: 40 Coast). Chain runs across 3 zones
# (zone, zone+1, zone+2) with one NPC per stop.
static func build_new() -> Array:
	var out: Array = []
	for idx in range(FIRST_NEW_IDX, FIRST_NEW_IDX + NEW_COUNT):
		var n := idx - FIRST_NEW_IDX
		var template: String = NEW_TEMPLATES[n % NEW_TEMPLATES.size()]
		var zone: String = ZONES[(n / NEW_TEMPLATES.size()) % ZONES.size()]
		if template == "beach":
			zone = "Coast"
		var zone_bn: String = ZONES_BN[zone]
		var d := {
			"id": "gen_%02d" % idx,
			"idx": idx,
			"type": template,
			"zone": zone,
			"zone_bn": zone_bn,
			"npc": "",
			"npc2": "",
			"npc3": "",
			"pos": Vector3.ZERO,
			"pos2": Vector3.ZERO,
			"count": 1,
			"radius": 30.0,
			"reward_gold": int(REWARDS[template]),
			"generated": true,
		}
		match template:
			"night":
				var lm := landmark(zone, idx * 2 + 1)
				var fl: Array = NIGHT_FLAVOURS[(idx * 3 + 1) % NIGHT_FLAVOURS.size()]
				d["pos"] = Vector3(float(lm[2]), 0.0, float(lm[3]))
				d["radius"] = float(lm[4])
				d["title"] = String(fl[0]).replace("{lm}", String(lm[0]))
				d["title_bn"] = String(fl[1]).replace("{lm_bn}", String(lm[1]))
				d["desc"] = String(fl[2]).replace("{lm}", String(lm[0]))
				d["desc_bn"] = String(fl[3]).replace("{lm_bn}", String(lm[1]))
				d["count"] = 1
				d["target_text"] = String(lm[0]) + " • " + String(lm[1]) + " (night • রাত)"
			"beach":
				var blm := landmark("Coast", idx * 2 + 1)
				var bfl: Array = BEACH_FLAVOURS[(idx * 3) % BEACH_FLAVOURS.size()]
				var item: Array = COLLECT_ITEMS["Coast"]
				d["pos"] = Vector3(float(blm[2]), 0.0, float(blm[3]))
				d["item"] = String(item[0])
				d["item_bn"] = String(item[2])
				d["title"] = String(bfl[0]).replace("{lm}", String(blm[0]))
				d["title_bn"] = String(bfl[1]).replace("{lm_bn}", String(blm[1]))
				d["desc"] = String(bfl[2]).replace("{lm}", String(blm[0]))
				d["desc_bn"] = String(bfl[3]).replace("{lm_bn}", String(blm[1]))
				d["count"] = 4
				d["radius"] = 3.0
				d["target_text"] = "4 × " + String(item[0]) + " • " + String(blm[0])
			"chain":
				var znpcs := zone_npcs(zone)
				var zone2: String = ZONES[(ZONES.find(zone) + 1) % ZONES.size()]
				var zone3: String = ZONES[(ZONES.find(zone) + 2) % ZONES.size()]
				var row_a: Array = znpcs[(idx * 3) % znpcs.size()]
				var row_b: Array = zone_npcs(zone2)[(idx * 5) % zone_npcs(zone2).size()]
				var row_c: Array = zone_npcs(zone3)[(idx * 7) % zone_npcs(zone3).size()]
				var npc_a := String(row_a[0])
				var npc_b := String(row_b[0])
				var npc_c := String(row_c[0])
				d["npc"] = npc_a
				d["npc2"] = npc_b
				d["npc3"] = npc_c
				d["title"] = "Chain: " + npc_a + " → " + npc_b + " → " + npc_c
				d["title_bn"] = "ধারাবাহিক: " + npc_a + " → " + npc_b + " → " + npc_c
				d["desc"] = "Carry the parcel from " + npc_a + " (" + zone + ") to " + npc_b + " (" + zone2 + "), then on to " + npc_c + " (" + zone3 + "). Three stops, one parcel."
				d["desc_bn"] = npc_a + " (" + zone_bn + ")-এর কাছ থেকে পার্সেল নিয়ে " + npc_b + " (" + String(ZONES_BN[zone2]) + ")-কে দিন, তারপর " + npc_c + " (" + String(ZONES_BN[zone3]) + ")-কে দিন। তিনটি ধাপ, একটি পার্সেল।"
				d["count"] = 3
				d["target_text"] = npc_a + " → " + npc_b + " → " + npc_c
			"help2":
				var znpcs3 := zone_npcs(zone)
				var row3: Array = znpcs3[(idx * 3) % znpcs3.size()]
				var npc3 := String(row3[0])
				var task: Array = HELP_TASKS[(idx * 7 + 1) % HELP_TASKS.size()]
				var lm1 := landmark(zone, idx * 2)
				var lm2 := landmark(zone, idx * 2 + 2)
				d["npc"] = npc3
				d["pos"] = Vector3(float(lm1[2]), 0.0, float(lm1[3]))
				d["pos2"] = Vector3(float(lm2[2]), 0.0, float(lm2[3]))
				d["radius"] = float(lm1[4])
				d["title"] = "Help " + npc3 + ": " + String(task[0]) + " (2 stops)"
				d["title_bn"] = npc3 + "-কে সাহায্য করুন: " + String(task[1]) + " (২টি ধাপ)"
				d["desc"] = "Talk to " + npc3 + " first, then " + String(task[0]) + " at " + String(lm1[0]) + " and " + String(lm2[0]) + " (" + zone + ")."
				d["desc_bn"] = "প্রথমে " + npc3 + "-এর সঙ্গে কথা বলুন, তারপর " + String(lm1[1]) + " ও " + String(lm2[1]) + " (" + zone_bn + ")-এ গিয়ে " + String(task[1]) + "।"
				d["count"] = 3
				d["target_text"] = npc3 + " → " + String(lm1[0]) + " → " + String(lm2[0])
			"collect2":
				var item2: Array = COLLECT_ITEMS[zone]
				d["pos"] = Vector3(float(item2[3]), 0.0, float(item2[4]))
				d["item"] = String(item2[0])
				d["item_bn"] = String(item2[2])
				d["title"] = "Collect 5 " + String(item2[1]) + " in the " + zone
				d["title_bn"] = zone_bn + "-এ ৫টি " + String(item2[2]) + " সংগ্রহ করুন"
				d["desc"] = "Find the 5 glowing " + String(item2[1]).to_lower() + " near the " + zone + " and walk over them."
				d["desc_bn"] = zone_bn + "-এর আশেপাশে জ্বলজ্বলে ৫টি " + String(item2[2]) + " খুঁজে সংগ্রহ করুন।"
				d["count"] = 5
				d["radius"] = 3.0
				d["target_text"] = "5 × " + String(item2[0]) + " • " + String(item2[1])
		d["reward_text"] = "+%d gold • সোনা" % int(d["reward_gold"])
		out.append(d)
	return out

# Orb positions for a generated collect mission (anchor + offsets,
# y filled in by missions.gd from terrain height).
static func collect_orb_positions(d: Dictionary) -> Array[Vector3]:
	var anchor: Vector3 = d["pos"]
	var out: Array[Vector3] = []
	for off in COLLECT_OFFSETS:
		out.append(anchor + off)
	return out

static func collect_color(d: Dictionary) -> Color:
	var item: Array = COLLECT_ITEMS[String(d["zone"])]
	return item[5]
