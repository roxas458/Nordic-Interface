from pathlib import Path
import xml.etree.ElementTree as ET
p=Path(__file__).resolve().parents[1]
r=ET.parse(p/'mygui/openmw_map_window.layout').getroot()
by={w.get('name'):w for w in r.iter('Widget') if w.get('name')}
expected={'_Main':'Window','LocalMap':'ScrollView','GlobalMap':'ScrollView','GlobalMapImage':'ImageBox','GlobalMapOverlay':'ImageBox','CompassLocal':'ImageBox','CompassGlobal':'ImageBox','EventBoxLocal':'Button','EventBoxGlobal':'Button','WorldButton':'AutoSizedButton'}
assert {n:w.get('type') for n,w in by.items()}==expected
assert by['_Main'].get('skin')=='MW_Window_Pinnable'
for scope in ('Local','Global'):
    assert by[scope+'Map'].get('skin')=='MW_MapView'
    assert by['Compass'+scope] in list(by[scope+'Map'])
    assert by['Compass'+scope].get('skin')=='RotatingSkin'
    assert by['EventBox'+scope] in list(by[scope+'Map'])
assert by['GlobalMapOverlay'] in list(by['GlobalMapImage'])
for prop in r.iter('Property'):
    if prop.get('key')=='ImageTexture': assert (p/prop.get('value')).exists()
print('PASS: native map XML, expected widget types, parent relationships, rotation skin, texture paths (static)')
