from pathlib import Path
import json

root=Path(__file__).resolve().parent
folder=root/'environment';folder.mkdir(exist_ok=True)
common=('BUSHWHACKER Art Sandbox 02. Orthogonal top-down three-quarter view, never isometric. '
        'ZERO Sievert perspective and scale, Darkwood damp ominous atmosphere, Graveyard Keeper organic forms, Eastward purposeful pixel detail. '
        'Isolated swamp in a prolonged conflict. Worn damp materials, muted olive, peat and weathered bark, readable silhouettes. '
        'No fixed color-count limit: prioritize coherent tonal groups, material identity and readability, no dithering or random micro-noise. '
        'Soft overcast light from upper left; no baked cast shadow, no text or border. ')
surface_common=('Orthogonal top-down swamp ground for BUSHWHACKER. Darkwood mood, Graveyard Keeper organic detail, Eastward deliberate pixel clusters. '
                'Seamless both axes, no large landmarks, no directional cast shadows. Muted coherent colors, no fixed color count, no dither/noise. '
                '64px image covers one 32-world-unit tile; hero height is 46.5 world units. ')
specs=[
 ('mud','Грязная земля',[64,64],[32,32],'surface','Wet peat soil, trampled mud, subtle shallow footprints and scattered grit. Dark moist recesses, readable midtone route. Fully opaque.'),
 ('grass','Трава',[64,64],[32,32],'surface','Sparse wet bog grass over dark soil, irregular small clumps and patches, no neat lawn. Keep quieter ground between blades. Fully opaque.'),
 ('water','Болотная вода',[64,64],[32,32],'surface','Shallow stagnant swamp water, muted green brown reflections, restrained tiny ripples and submerged silt. No shore or land edges. Fully opaque.'),
 ('edge_grass_mud','Органический переход трава/грязь',[128,128],[64,64],'transition','One irregular crescent fringe of bog grass fading into mud, isolated on transparent background. Ragged broken lobes, rootlets and scattered blades, soft organic contour represented with crisp pixel clusters. Not a square tile and not an autotile atlas.'),
 ('edge_water_mud','Органический переход вода/грязь',[128,128],[64,64],'transition','One irregular crescent muddy shoreline fringe, isolated on transparent background. Peat tongues, wet silt, small puddle pockets, moss and short rootlets. No geometric straight edge, no opaque water rectangle, not an autotile atlas.'),
 ('pine','Хвойное дерево',[256,384],[128,192],'prop','One mature irregular swamp pine or spruce, visible trunk foot, layered asymmetrical wet dark needles, sparse damaged limbs. Crown silhouette broken organically. Occupied tree height about 160-180 world units, 3.5 times the hero. Entire tree isolated on transparent background.'),
 ('broadleaf','Лиственное дерево',[320,384],[160,192],'prop','One swamp alder or birch, gnarled damp trunk, irregular sparse leafy canopy and readable large foliage clusters; some thin dead branches. Occupied height about 155-180 world units. Entire tree on transparent background.'),
 ('bush','Кустарник',[128,96],[64,48],'prop','One low tangled swamp shrub, irregular branches, damp olive leaves and a few bare twigs. Occupied height 26-38 world units, below the hero shoulders. Transparent background, readable ground contact.'),
 ('reeds','Камыши',[96,160],[48,80],'prop','One irregular stand of reeds with a few cattail heads, bent damp stems of different heights and sparse dead straw. Occupied height 50-65 world units. Transparent background; clustered base, no rectangular wall of stalks.'),
 ('fallen_log','Декор: упавший ствол',[160,96],[80,48],'prop','One half-rotted fallen log with stripped wet bark, splintered end and restrained moss. Lie obliquely on orthogonal ground, not isometric terrain. Occupied length 55-70 world units. Transparent background.'),
 ('small_debris','Декор: малая деталь',[64,64],[32,32],'prop','One small abandoned rusty military utility canister, dented and muddy with a frayed strap, no insignia or text. Occupied height 10-18 world units, small relative to 46.5-unit hero. Transparent background.'),
]
manifest={'status':'preview_only_not_authorized_to_run','character_scale':1.5,'hero_visible_height_world':46.5,
          'provisional_environment_pixels_per_world_unit':2,'tile_world_units':32,'asset_resolution_not_approved':True,'assets':[]}
for key,title,pixels,world,kind,subject in specs:
    if kind=='surface':
        brief=surface_common+subject
        assert len(brief)<=500
        request={'operation':'generate_texture','providerProfileId':'codex-local','materialBrief':brief,'logicalSize':pixels,
                 'repeatAxes':{'x':True,'y':True},'variants':1,'language':'en'}
    else:
        brief=common+f'Canvas {pixels[0]}x{pixels[1]} pixels represents {world[0]}x{world[1]} world units at provisional density 2. Hero height 46.5 world units. '+subject
        assert len(brief)<=1000,(key,len(brief))
        request={'operation':'generate_map_object','providerProfileId':'codex-local','brief':brief,'projection':'three_quarter',
                 'logicalSize':pixels,'variants':1,'language':'en'}
    (folder/f'{key}-input.json').write_text(json.dumps(request,indent=2,ensure_ascii=False),encoding='utf-8')
    (folder/f'{key}-brief.txt').write_text(brief,encoding='utf-8')
    manifest['assets'].append({'key':key,'title':title,'pixels':pixels,'world_units':world,'type':kind,'input':f'{key}-input.json','planned_images':1})
concept={'operation':'generate_scene','providerProfileId':'codex-local','projection':'three_quarter','logicalSize':[512,288],
 'brief':common+'Single cohesive swamp screen study, not a sprite sheet. No protagonist: this is a composition reference only.',
 'composition':'Orthogonal map, traversable muddy path through a small clearing. A shallow pool at upper left, reeds along a ragged shore, dark conifers framing sides, one broadleaf tree behind the clearing, low shrubs and small debris. Keep central hero-sized area and route readable. Avoid square terrain patches.',
 'lighting':'Overcast wet dusk. Dark peripheral foliage, readable midtone path, restrained localized illumination around the empty hero area. No blown highlights.',
 'requiredElements':['wet mud and grass','shallow swamp pool','organic ground transitions','conifer and broadleaf trees','shrubs and reeds','small rotten log and debris'],
 'variants':1,'language':'en'}
assert len(concept['brief'])<=1000
(folder/'optional_composition-input.json').write_text(json.dumps(concept,indent=2),encoding='utf-8')
manifest['optional_composition']={'input':'optional_composition-input.json','purpose':'composition_reference_not_final_game_screen','planned_images':1}
(folder/'manifest.json').write_text(json.dumps(manifest,indent=2,ensure_ascii=False),encoding='utf-8')
print('Prepared 11 asset briefs and 1 optional composition preview input. No generations.')
