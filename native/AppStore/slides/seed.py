# A believable Surf: 82 days at sea, ~110 waves, mostly evenings. For App Store captures only.
import json, random, time, sys
random.seed(25)
now = time.time()
day = 86400
urges = ['vape'] * 5 + ['scroll'] * 4 + ['drink'] * 2
entries = []
for d in range(82, -1, -1):
    if random.random() < 0.22 and d not in (0, 82): continue
    for _ in range(random.choice([1, 1, 1, 2, 2, 3])):
        hour = random.choice([8, 13, 17, 19, 20, 21, 21, 22, 22, 23])
        t = now - d * day
        lt = time.localtime(t)
        ts = time.mktime((lt.tm_year, lt.tm_mon, lt.tm_mday, hour, random.randint(0, 59), 0, 0, 0, -1))
        if ts > now - 3600: ts = now - 3600 * random.uniform(2, 6)
        before = random.randint(5, 9)
        wiped = random.random() < 0.16
        entries.append({
            'id': f'seed-{d}-{len(entries)}', 'timestamp': ts * 1000, 'urgeType': random.choice(urges),
            'intensityBefore': before, 'intensityAfter': min(before, random.randint(4, 7) if wiped else random.randint(1, 4)),
            'outcome': 'wiped' if wiped else 'surfed', 'secondsRode': 90, 'viaGuard': random.random() < 0.3,
        })
entries.sort(key=lambda e: e['timestamp'])
state = {
    'entries': entries, 'lastUrge': 'vape', 'hasOnboarded': True, 'guardIntroSeen': True,
    'activeThemeId': sys.argv[1] if len(sys.argv) > 1 else 'night-sea',
    'isSupporter': False, 'soundEnabled': False, 'breathInSec': 4, 'breathOutSec': 6,
    'selectedUrges': ['vape', 'scroll', 'drink'], 'reasons': ['My health', 'Sleep better', 'Feel in control'],
    'whyText': '', 'urgeTiming': {'vape': ['evening', 'late'], 'scroll': ['late'], 'drink': ['evening']},
    'feelings': ['Stressed', 'Bored'],
    'futureNotes': [{'id': 'n1', 'timestamp': entries[0]['timestamp'], 'text': 'It always passes. You always feel better after.', 'origin': 'calm'}],
    'pacesTried': ['4-6'], 'scienceRead': True, 'exported': False, 'checkIns': [1290], 'name': '',
    'diveSeconds': 90, 'deepOffered': True,
}
print(json.dumps(state))
print(len(entries), 'waves', file=sys.stderr)
