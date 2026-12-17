"""Static verification of the OpenMW 0.51 native widget contract and anchor geometry.
Not a MyGUI renderer/runtime test. Run with Python 3 from any directory.
"""
from pathlib import Path
import xml.etree.ElementTree as ET
p=Path(__file__).resolve().parents[1]
layout=ET.parse(p/'mygui/openmw_dialogue_window.layout').getroot()
skins=ET.parse(p/'mygui/openmw_dialogue_window.skin.xml').getroot()
byname={n.get('name'):n for n in layout.iter('Widget') if n.get('name')}
assert len(byname)==sum(1 for n in layout.iter('Widget') if n.get('name'))
contract={'_Main':'Window','History':'BookPage','VScroll':'ScrollBar','TopicsList':'MWList','Disposition':'ProgressBar','DispositionText':'TextBox','ByeButton':'Button'}
assert {n:byname[n].get('type') for n in contract}==contract
root=byname['_Main']; assert root.get('layer')=='Windows'
assert root.find("Property[@key='AutoAlpha']").get('value')=='false'
assert byname['ByeButton'].find("Property[@key='Caption']").get('value')=='#{sGoodbye}'
assert byname['VScroll'].find("Property[@key='Visible']").get('value')=='false'
assert byname['History'] in list(next(n for n in root.findall('Widget') if byname['History'] in list(n)))
assert byname['DispositionText'] in list(byname['Disposition'])
resources={r.get('name'):r for r in skins.findall('Resource')}
for r in resources.values():
 if r.get('texture'): assert (p/r.get('texture')).is_file()
for n in layout.iter('Widget'):
 if n.get('skin','').startswith('Nordic'): assert n.get('skin') in resources
window=resources['NordicDialogueWindow']
assert window.find("Child[@name='Client']").get('offset')=='0 0 720 360'
assert window.find("Child[@name='Caption']").get('type')=='TextBox'
assert resources['NordicDialogueTopics'].find("Property[@key='ListItemSkin']").get('value')=='NordicDialogueTopic'
for b in resources['NordicDialogueTopic'].findall('BasisSkin'):
 assert len(b.findall('State'))==8

def resize(n, dw, dh, key='position'):
 x,y,w,h=map(int,n.get(key).split()); a=n.get('align','')
 if 'HStretch' in a or a=='Stretch': w+=dw
 elif 'Right' in a: x+=dw
 if 'VStretch' in a or a=='Stretch': h+=dh
 elif 'Bottom' in a: y+=dh
 return x,y,w,h
for w,h in [(420,230),(560,270),(896,324),(1344,486),(1792,486),(2688,972),(768,348)]:
 coords={}
 for n in root.findall('Widget'):
  x,y,ww,hh=resize(n,w-720,h-360)
  assert x>=0 and y>=0 and ww>0 and hh>0 and x+ww<=w and y+hh<=h,(w,h,n.attrib,(x,y,ww,hh))
  if n.get('name'):coords[n.get('name')]=(x,y,ww,hh)
  if byname['History'] in list(n): history=x,y,ww,hh
 x,y,ww,hh=resize(window.find("Child[@name='Caption']"),w-720,h-360,'offset'); assert x+ww<coords['TopicsList'][0]
 tx,ty,tw,th=coords['TopicsList']; assert ty+th<history[1]
 bx,by,bw,bh=coords['ByeButton']; assert by>history[1]+history[3]
 # Native disposition hide/show shifts topic list by +/-23, preserving its lower edge.
 assert ty-23>=0 and th>0 and th+23>0
print('PASS: native dialogue widget types/names, resource references, caption/client, eight topic states, anchors at 7 window sizes (static)')
