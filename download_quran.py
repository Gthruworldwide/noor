import json
import urllib.request

url = 'https://api.alquran.cloud/v1/quran/quran-uthmani'
data = urllib.request.urlopen(url).read().decode('utf-8')
with open('assets/data/quran/quran_uthmani.json', 'w', encoding='utf-8') as f:
    json.dump(json.loads(data), f, ensure_ascii=False, indent=2)
print('Saved Quran JSON successfully')