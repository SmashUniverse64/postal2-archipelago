"""Weekend chapter order, including intermediate maps with no separate mission."""
CHAPTERS = (
    ("Hospital",), ("LowerParadise",), ("CowPasture",), ("LowerParadise2",),
    ("Gayfish",), ("VincesHouse",), ("ElephantPreserve",),
    ("TrainingCamp-part1", "TrainingCamp-part2", "TrainingCamp-part3",
     "TrainingCamp2", "TrainingCamp3", "TrainingCamp4"),
    ("MilitaryBase", "MilitaryBase2", "MilitaryBase3", "MilitaryBase4"),
    ("LowerParadise3",), ("Gayfish2",), ("DogPound",), ("Bridge",),
)
MAP_NAMES = (
    "Hospital", "Lower Paradise", "Cow Pasture", "Lower Paradise II",
    "Publisher Offices", "Vince's House", "Elephant Preserve",
    "Training Camp 1A", "Training Camp 1B", "Training Camp 1C",
    "Training Camp 2", "Training Camp 3", "Training Camp 4",
    "Military Base", "Military Base II", "Military Base III", "Military Base IV",
    "Lower Paradise III", "Publisher Offices II", "Dog Pound", "Bridge",
)
MAP_CHAPTER = {m.upper(): i for i, chapter in enumerate(CHAPTERS) for m in chapter}
MAP_LABEL = dict(zip(MAP_CHAPTER, MAP_NAMES, strict=True))
MOVIES = ("MovieIntro", "MoviePigeons", "MovieOutro")
EXCLUDED = {"AWNukePickup": "mission item", "AWCatPickup": "cat",
            "CatPickup": "cat", "CrackColaPickup": "unused can"}


def catalog(include_excluded=False):
    from .aw_catalog import ACTORS
    for index, (key, cls, actor, label, x, y, z) in enumerate(ACTORS):
        if cls in EXCLUDED and not include_excluded:
            continue
        chapter = MAP_CHAPTER[key]
        day = 5 if chapter < 5 else 6
        weekday = "Saturday" if day == 5 else "Sunday"
        yield dict(unique=f"SC_AW_{key}_{actor}", map=key, cls=cls, actor=actor,
                   x=x, y=y, z=z, chapter=chapter, day=day, kind="scrounge",
                   name=f"{MAP_LABEL[key]} ({weekday}) - {label}", id=260000+index)

BASE, WEEKEND, BOTH = range(3)
MISSION_TITLES = (
    "Get Out of the Hospital", "Cross Lower Paradise", "Clear the Cow Pasture",
    "Back Through Paradise", "Publisher Offices", "Vince's House", "Elephant Preserve",
    "Training Camp", "Military Base", "Return to Paradise", "Return to the Offices",
    "Rescue Champ", "Cross the Bridge",
)
MISSIONS = tuple(
    dict(unique="AW_" + entry[0].upper(), name=f"{'Saturday' if i < 5 else 'Sunday'} - {MISSION_TITLES[i]}",
         chapter=i, day=5 if i < 5 else 6, kind="mission", id=259000+i)
    for i, entry in enumerate(CHAPTERS)
)
UNLOCKS = tuple("Mission - " + m["name"] for m in MISSIONS)
PILES = tuple(catalog())
LOCATIONS = MISSIONS + PILES
BY_NAME = {e["name"]: e for e in LOCATIONS}


def choose_loot(rng, max_tokens, lootsanity):
    from .data import TOKEN_CAP_MIN, TOKEN_CAP_MAX
    from math import dist
    from operator import itemgetter
    from .aw_review import BLOCKED
    xyz = itemgetter("x", "y", "z")
    cap = max(TOKEN_CAP_MIN, min(max_tokens, TOKEN_CAP_MAX))
    selected = []
    for key in MAP_CHAPTER:
        spots = [p for p in PILES if p["map"] == key and p["unique"] not in BLOCKED]
        if lootsanity:
            selected.extend(spots)
            continue
        rng.shuffle(spots)
        taken = []
        for p in spots:
            if all(dist(xyz(p), xyz(q)) >= 320 for q in taken):
                taken.append(p)
                if len(taken) >= cap:
                    break
        selected.extend(taken[:rng.randint(min(TOKEN_CAP_MIN, len(taken)), len(taken))])
    return selected
