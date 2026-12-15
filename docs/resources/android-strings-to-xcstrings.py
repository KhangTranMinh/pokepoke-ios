import json, re, sys, xml.etree.ElementTree as ET
A = sys.argv[1]
def load(p):
    out = {}
    for s in ET.parse(p).getroot().iter('string'):
        if s.get('translatable') == 'false': continue
        v = ''.join(s.itertext())
        v = v.replace("\\'", "'").replace('\\"', '"')
        v = re.sub(r'%(\d+)\$s', r'%\1$@', v)
        v = re.sub(r'%(\d+)\$d', r'%\1$ld', v)
        out[s.get('name')] = v
    return out
en = load(f'{A}/ui/translation/src/main/res/values/strings.xml')
vi = load(f'{A}/ui/translation/src/main/res/values-vi/strings.xml')
drop = {'designsystem_show_password','designsystem_hide_password','push_channel_name','push_channel_description',
        'push_random_pokemon_title','push_random_pokemon_text','auth_no_google_account','home_detail_placeholder','ui_loading',
        'profile_language_system','profile_language_error'}   # iOS: đổi ngôn ngữ ở Settings của iOS
add = {
  'details_value_none': ('—', '—'),
  'designsystem_ok': ('OK', 'OK'),
  'home_select_pokemon': ('Select a Pokémon', 'Chọn một Pokémon'),
  'profile_language_footer': ('To change the app language, open Settings.', 'Để đổi ngôn ngữ của app, mở Cài đặt.'),
  'profile_language_open_settings': ('Open Settings', 'Mở Cài đặt'),
}
strings = {}
for k in en:
    if k in drop: continue
    strings[k] = (en[k], vi[k])
for k, v in add.items(): strings[k] = v
doc = {"sourceLanguage": "en", "strings": {}, "version": "1.0"}
for k in sorted(strings):
    e, v = strings[k]
    doc["strings"][k] = {"extractionState": "manual", "localizations": {
        "en": {"stringUnit": {"state": "translated", "value": e}},
        "vi": {"stringUnit": {"state": "translated", "value": v}}}}
json.dump(doc, open(sys.argv[2], 'w'), ensure_ascii=False, indent=2, sort_keys=True)
print(len(strings), "keys")
