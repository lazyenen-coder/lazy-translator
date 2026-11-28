from pathlib import Path
import json
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1] / 'Sources/Visual/LiveAssets.xcassets'
ROOT.mkdir(parents=True, exist_ok=True)
(ROOT/'Contents.json').write_text(json.dumps({'info': {'author': 'xcode', 'version': 1}}))
PALETTES = {'AppIcon': ((10, 23, 47), (26, 87, 113), (107, 244, 222)),
            'AppIconMint': ((4, 62, 60), (20, 139, 112), (209, 255, 220)),
            'AppIconSunset': ((73, 24, 65), (203, 83, 75), (255, 224, 166))}
specs = [('iphone', '20x20', '2x',40), ('iphone','20x20','3x',60),
 ('iphone','29x29','2x',58),('iphone','29x29','3x',87),('iphone','40x40','2x',80),
 ('iphone','40x40','3x',120),('iphone','60x60','2x',120),('iphone','60x60','3x',180),
 ('ipad','20x20','1x',20),('ipad','20x20','2x',40),('ipad','29x29','1x',29),('ipad','29x29','2x',58),
 ('ipad','40x40','1x',40),('ipad','40x40','2x',80),('ipad','76x76','1x',76),('ipad','76x76','2x',152),
 ('ipad','83.5x83.5','2x',167),('ios-marketing','1024x1024','1x',1024)]
for name,(start,end,accent) in PALETTES.items():
 image=Image.new('RGB',(1024,1024)); pixels=image.load()
 for y in range(1024):
  for x in range(1024):
   t=(x+y)/2046
   pixels[x,y]=tuple(round(a*(1-t)+b*t) for a,b in zip(start,end))
 draw=ImageDraw.Draw(image)
 # A floating caption card, with a second offset card suggesting PiP.
 draw.rounded_rectangle((196,210,754,654),radius=96,outline=tuple(int(v*.58) for v in accent),width=26)
 draw.rounded_rectangle((300,380,844,790),radius=82,fill=accent)
 draw.rounded_rectangle((375,468,751,513),radius=22,fill=start)
 draw.rounded_rectangle((375,555,685,600),radius=22,fill=start)
 draw.rounded_rectangle((375,642,603,687),radius=22,fill=start)
 folder=ROOT/(name+'.appiconset');folder.mkdir(exist_ok=True)
 entries=[]
 for idiom,size,scale,px in specs:
  filename=f'icon-{px}.png'
  image.resize((px,px),Image.Resampling.LANCZOS).save(folder/filename)
  entries.append(dict(idiom=idiom,size=size,scale=scale,filename=filename))
 (folder/'Contents.json').write_text(json.dumps({'images':entries,'info':{'author':'xcode','version':1}},indent=2))
 preview=ROOT/('Preview'+name+'.imageset');preview.mkdir(exist_ok=True)
 image.resize((256,256),Image.Resampling.LANCZOS).save(preview/'preview.png')
 (preview/'Contents.json').write_text(json.dumps({'images':[{'idiom':'universal','filename':'preview.png'}],'info':{'author':'xcode','version':1}},indent=2))
print('Generated three opaque icon sets and settings previews.')
