"""Reproducible verge work. Only Valley's dedicated FT_H_* types are repopulated."""
import unreal as u,json,math,random
V=u.Vector
R=u.Rotator
def dress(root,world,old,ground):
    a=u.EditorAssetLibrary
    src='/Game/Environment/ValleyArt/FabPass/FT_Fab_'
    dst='/Game/Environment/ValleyArt/Hero/FT_H_'
    rng=random.Random(48616)
    rnd=rng.uniform
    batches={k:[] for k in ('AlderA','AlderB','Seed','Young','Flax','Sedge')}
    def plant(k,x,y,z,s,yaw=None,lean=0):
        v=V(s,s,s*rnd(.85,1.22))
        batches[k].append(u.Transform(location=V(x,y,z),rotation=R(yaw=rnd(0,360) if yaw is None else yaw,pitch=rnd(-lean,lean),roll=rnd(-lean,lean)),scale=v))
    def tuft(x,y,scale,floor=None,small=False):
        if (x-5950)**2+(y-8560)**2<164**2 or (x-3000)**2+(y-4610)**2<96**2:return
        if (x-5340)**2+(y-9400)**2<126**2 or (x-1745)**2+(y-2630)**2<172**2:return
        z=ground(x,y) if floor is None else floor
        if not z:return
        angle=rnd(0,180)
        k=rng.choice(['Flax','Flax','Sedge'])
        for j in range(2 if small else 3):
            plant(k,x+rnd(-4,4),y+rnd(-4,4),z-3.1,scale*rnd(.74,1.12),angle+j*(87 if small else 61),7)
        if not small and rng.random()<.055:plant('Seed',x,y,z-2,rnd(.5,.96))
    # Meadow cut to the verge in scattered swathes, keeping the wheel tracks clear.
    for road in json.loads((root/'TerrainSource/routes.json').read_text()).values():
        for p,q in zip(road,road[1:]):
            dx,dy=q[0]-p[0],q[1]-p[1]
            d=math.hypot(dx,dy)
            if d<5:continue
            for sign in (-1,1):
                for _ in range(math.ceil(d/64)):
                    if rng.random()<.27:continue
                    f=rng.random()
                    w=(rnd(-14,117)+p[3])*sign
                    cx=p[0]+f*dx-dy*w/d;cy=p[1]+f*dy+dx*w/d
                    if not (600<cx<9000 and 1600<cy<16900):continue
                    for j in range(rng.randrange(3,7)):
                        tuft(cx+rnd(-46,46),cy+rnd(-40,40),rnd(.57,1.39),small=True)
    for x,y,r,n in [(1600,1930,126,56),(1930,2230,145,54),(2020,2540,98,36),(2140,2890,113,36),(1680,2990,102,48),(1522,2730,63,12),(2370,3000,164,45),(2650,3490,197,72),(2550,4560,210,47),(3340,4740,160,63),(4810,8860,175,69),(4900,9845,120,51),(6060,8970,245,80),(6240,9830,210,87),(5550,8430,132,34),(8180,13570,280,86),(8420,14990,244,64)]:
        for i in range(n):
            angle=rnd(0,math.tau);d=r*rng.random()**.59
            tuft(x+math.cos(angle)*d,y+math.sin(angle)*d,rnd(.61,1.54)*(1.12-.29*d/r))
    for x,y,z in [(5438,8735,951),(5422,9042,955),(5450,9741,997),(5450,9947,1024),(5466,10127,1046)]:
        for i in range(44):tuft(x+rnd(-55,47),y+rnd(-129,122),rnd(.72,1.44))
    for x,y in [(10191,14657),(10132,15884),(9900,16120),(10405,14469),(10760,16200),(11010,14380),(9211,13858),(9060,14950),(9040,15850),(8816,14804),(10744,16845),(9623,16550)]:
        for i in range(20):tuft(x+rnd(-43,40),y+rnd(-62,73),rnd(.58,1.12),3004)
    for x,y in [(2237,2080),(2176,2422),(2350,2895),(1900,3090),(2740,3060),(3190,4130),(5190,8460),(5500,9102),(5710,10038),(6320,9125),(6210,9590),(6550,9720),(6600,9190),(8450,13345),(8590,15320),(8750,16160),(10640,17180),(11500,13340)]:
        z=ground(x,y)
        if z:plant('Young',x,y,z-5,rnd(.49,.94))
    # Replace the black flat-leaf clumps with the scanned sapling and seedling silhouettes.
    original=json.loads((root/'Content/Data/world.json').read_text())['instances']
    ifa=old['InstancedFoliageActor0']
    ifa.modify()
    for i in [8,11,12]:
        ft=a.load_asset('/Game/Environment/Foliage/FT_Scrub_'+str(i))
        assert ft
        for p,*_ in original['Batch'+str(i)]:
            x,y,z=p
            if (x-5410)**2+(y-9400)**2<165**2:continue
            if (x-1775)**2+(y-2645)**2<231**2:continue
            if 8800<x<12400 and 13100<y<17350:continue
            if rng.random()>.62:continue
            z=ground(x,y)
            if not z:continue
            if i!=12 and rng.random()<.26:plant('Young',x,y,z-5,rnd(.36,.79))
            else:plant('Seed',x,y,z-2,rnd(.6,1.74))
        u.InstancedFoliageActor.remove_all_instances(world,ft)
    for x,y in [(2722,1930),(3060,2860),(2850,3655),(3680,4240),(3925,4910),(6160,8020),(6690,8620),(6582,9389),(6047,10135),(7020,9140),(8090,13080),(8870,12960),(10065,13020),(11520,12920),(11320,17400),(10890,17700),(9920,17240)]:
        z=ground(x,y)
        if z:plant(rng.choice(['AlderA','AlderB']),x,y,z-8,rnd(.7,1.19))
    for i in range(104):
        x=rnd(9850,13800);y=rnd(11780,19850)
        if 12980<y<17220:continue
        z=ground(x,y)
        if z:plant('AlderA' if i%2 else 'AlderB',x,y,z-10,rnd(.82,1.5))
    for k,batch in batches.items():
        ft=a.load_asset(dst+k) if a.does_asset_exist(dst+k) else a.duplicate_asset(src+k,dst+k)
        assert ft
        cull=6600 if k in ('Flax','Sedge') else 6200 if k=='Seed' else 7700 if k=='Young' else 9800
        ft.set_editor_property('cull_distance',u.Int32Interval(min=int(cull*.78),max=cull))
        ft.set_editor_property('cast_shadow',k.startswith('Alder'))
        assert a.save_loaded_asset(ft,False)
        u.InstancedFoliageActor.remove_all_instances(world,ft)
        if batch:u.InstancedFoliageActor.add_instances_and_wait(world,ft,batch)
        u.log('P48 cover '+k+' '+str(len(batch)))
