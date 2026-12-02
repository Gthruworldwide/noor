import json, os, time, urllib.request, sys

ROOT = r'D:\Noor_App'
OUT = os.path.join(ROOT, 'assets', 'data', 'quran')
os.makedirs(OUT, exist_ok=True)
UA = {'User-Agent': 'Mozilla/5.0 (NoorApp build script)', 'Accept': 'application/json'}

def get(url):
    req = urllib.request.Request(url, headers=UA)
    with urllib.request.urlopen(req, timeout=40) as r:
        return json.loads(r.read().decode('utf-8'))

# --- Tafsir Muyassar (id 16) ---
tafsir_path = os.path.join(OUT, 'tafsir_muyassar.json')
print('Downloading tafsir_muyassar with pagination...')
result = {}
errors = []
for ch in range(1, 115):
    page = 1
    while True:
        url = f'https://api.quran.com/api/v4/tafsirs/16/by_chapter/{ch}?per_page=50&page={page}'
        try:
            d = get(url)
            for t in d.get('tafsirs', []):
                vk = t.get('verse_key', '')
                txt = (t.get('text') or '').strip()
                if vk and txt:
                    result[vk] = txt
            pag = d.get('pagination') or {}
            next_page = pag.get('next_page')
            if not next_page:
                break
            page = next_page
            time.sleep(0.05)
        except Exception as e:
            errors.append((ch, page, str(e)))
            print(f'  ch {ch} page {page}: ERROR {e}', file=sys.stderr)
            break
    if ch % 10 == 0:
        print(f'  ch {ch}/114 entries={len(result)}')
    time.sleep(0.05)

with open(tafsir_path, 'w', encoding='utf-8') as f:
    json.dump({
        'source': 'quran.com api v4 tafsirs/16 (ar-tafsir-muyassar)',
        'tafsir_id': 16,
        'language': 'ar',
        'ayahs': result,
    }, f, ensure_ascii=False, separators=(',', ':'))
print(f'wrote {tafsir_path} entries={len(result)} errors={len(errors)}')
if errors:
    print(errors[:10])

# --- Surah Info (factual from bundled quran; Arabic summary if available) ---
info_path = os.path.join(OUT, 'surah_info_ar.json')
qpath = os.path.join(OUT, 'quran_uthmani.json')
with open(qpath, 'r', encoding='utf-8-sig') as f:
    q = json.load(f)
surahs = (q.get('data') or q).get('surahs') or []
out = {}
for s in surahs:
    n = int(s['number'])
    ayahs = s.get('ayahs', [])
    pages = sorted({int(a.get('page', 0)) for a in ayahs if a.get('page')})
    juzs = sorted({int(a.get('juz', 0)) for a in ayahs if a.get('juz')})
    rev = s.get('revelationType', '')
    rev_ar = 'مكية' if rev == 'Meccan' else ('مدنية' if rev == 'Medinan' else rev)
    summary = ''
    source = ''
    try:
        d = get(f'https://api.quran.com/api/v4/chapters/{n}/info?language=ar')
        info = d.get('chapter_info') or {}
        st = (info.get('short_text') or '').strip()
        if st and any('\u0600' <= c <= '\u06FF' for c in st):
            summary = st
            source = info.get('source', '') or 'quran.com'
    except Exception:
        pass
    out[str(n)] = {
        'number': n,
        'name': s.get('name', ''),
        'englishName': s.get('englishName', ''),
        'revelationType': rev,
        'revelationPlaceAr': rev_ar,
        'ayahCount': len(ayahs),
        'pageStart': pages[0] if pages else 0,
        'pageEnd': pages[-1] if pages else 0,
        'juzStart': juzs[0] if juzs else 0,
        'juzEnd': juzs[-1] if juzs else 0,
        'summary': summary,
        'source': source,
    }
    if n % 20 == 0:
        print(f'  info {n}/114')
    time.sleep(0.03)

with open(info_path, 'w', encoding='utf-8') as f:
    json.dump({
        'source': 'factual metadata derived from bundled quran_uthmani.json; summary from quran.com when Arabic available',
        'surahs': out,
    }, f, ensure_ascii=False, separators=(',', ':'))
print(f'wrote {info_path} surahs={len(out)}')
