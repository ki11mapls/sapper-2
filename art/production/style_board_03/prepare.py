from pathlib import Path
import json
p=Path(__file__).resolve().parent
style=('BUSHWHACKER Professional Selection, a cohesive playable-looking pixel art screenshot. '
'Orthogonal top-down three-quarter view like ZERO Sievert, never isometric or eye-level. '
'Stylized readable pixel art: large deliberate pixel clusters, selective dark outlines, simplified sturdy forms, '
'large helmet, readable vest pouches and boots. NOT painterly realism, NOT tiny speckled photographic textures. '
'Darkwood atmosphere, Graveyard Keeper organic forms, Eastward purposeful pixel details. '
'Olive gear, ochre reeds, weathered warm browns and cool gray-blue water; coherent hues, no fixed color count. '
'One adult sapper in olive helmet and ochre tactical vest, dark olive trousers and dark boots, about 36-40 pixels tall. '
'Keep a clear silhouette and readable surroundings. No text, captions, UI, collage, frame or logo. ')
specs={
'dugout':('A warm underground timber dugout safe hub.',
'Single whole room, cutaway front wall, square orthogonal floor plan. Cot on left, wardrobe on right, workbench at lower right. Long rear table with analog radio and unfolded paper map, equipment shelves and cables. Amber wall lamp above the table. Sapper stands center facing rear table, boots visible; central walking space clear. Damp worn wood, cloth and tools in large readable pixel clusters.',
'Warm amber practical lamp and soft warm pools on timber, cool dark corners. Clearly readable middle values, no crushed blacks.',
['wooden dugout interior','cot and wardrobe','workbench','radio and paper map','warm lamp','one stylized sapper']),
'pump_station':('A swamp field operation around a derelict pump station.',
'One continuous gameplay screen. Low weathered concrete pump building upper right, visible front and shallow roof, rusty exterior pipe and doorway. Organic muddy path crosses center toward building. Gray-blue shallow swamp water left, ochre reeds and grass islands, gnarled bare trees and bushes at edges. Sapper at center-left holds a metal detector coil toward ground. Red route flags with thin cord lead toward doorway. Keep route readable, no geometric square shoreline.',
'Cool overcast wet dusk with warm muted ochre vegetation. Small warm glow near pump doorway. Dark peripheral foliage, readable midtone path and hero.',
['pump building and rusty pipe','gray-blue swamp water','organic muddy shore','ochre reeds and bushes','one sapper with metal detector','red route flags and cord'])}
for key,(subject,composition,lighting,elements) in specs.items():
    req={'operation':'generate_scene','providerProfileId':'codex-local','projection':'three_quarter','logicalSize':[512,288],
         'brief':style+subject,'composition':composition,'lighting':lighting,'requiredElements':elements,'variants':1,'language':'en'}
    assert len(req['brief'])<=1000 and len(composition)<=500 and len(lighting)<=200
    (p/f'{key}-input.json').write_text(json.dumps(req,indent=2),encoding='utf-8')
