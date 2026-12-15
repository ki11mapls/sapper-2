extends SceneTree
const OUT="res://station_sapper_ue/Saved/Scene/"
var scene_data={"markers":{}, "actors":{}, "targets":[], "goals":[], "props":[], "boxes":[], "instances":{}, "nodes":{}, "groups":[]}
var batches={}
var ids={}
func _initialize():
    run.call_deferred()

func point(p):
    return [-p.z*100,p.x*100,p.y*100]

func transform(t):
    return [point(t.origin),point(-t.basis.z/100),point(t.basis.x/100),point(t.basis.y/100)]

func write_model(label,model):
    var doc=GLTFDocument.new()
    var state=GLTFState.new()
    assert(doc.append_from_scene(model,state)==OK)
    assert(doc.write_to_filesystem(state,OUT+label+".glb")==OK)
    scene_data.groups.append(label)

func material_for(mat):
    if not mat is ShaderMaterial:return mat
    var m=StandardMaterial3D.new()
    var shader=mat.shader.resource_path
    if shader.ends_with("ground.gdshader"):
        m.vertex_color_use_as_albedo=true
        m.resource_name="Watershed"
    elif shader.ends_with("patina.gdshader"):
        var t=mat.get_shader_parameter("tint")
        m.albedo_color=Color(t.x,t.y,t.z)
    elif shader.ends_with("understory.gdshader"):
        m.albedo_texture=mat.get_shader_parameter("leaves")
        m.cull_mode=BaseMaterial3D.CULL_DISABLED
        m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
        var img=m.albedo_texture.get_image()
        if img.is_compressed():img.decompress()
        img.convert(Image.FORMAT_RGBA8)
        var mask=mat.get_shader_parameter("opacity").get_image()
        if mask.is_compressed():mask.decompress()
        mask.resize(img.get_width(),img.get_height())
        for y in img.get_height():
            for x in img.get_width():
                var c=img.get_pixel(x,y)
                c.a=mask.get_pixel(x,y).r
                img.set_pixel(x,y,c)
        m.albedo_texture=ImageTexture.create_from_image(img)
    return m

func collect(node,label,frame=Transform3D.IDENTITY):
    var vertices=0
    var chunk=0
    for item in node.find_children("*","MeshInstance3D",true,false):
        if not item.mesh:continue
        var group=label
        if item.mesh.resource_path.begins_with("res://station_sapper/megascans/") and not item.material_override:
            if not ids.has(item.mesh):
                var key="Batch"+str(ids.size())
                ids[item.mesh]=key
                var obj=MeshInstance3D.new()
                obj.mesh=item.mesh.duplicate()
                for s in obj.mesh.get_surface_count():obj.set_surface_override_material(s,material_for(obj.mesh.surface_get_material(s)))
                write_model(key,obj)
                obj.free()
                scene_data.instances[key]=[]
            group=ids[item.mesh]
            scene_data.instances[group].append(transform(item.global_transform))
            scene_data.nodes[str(level.get_path_to(item))]=[group,transform(item.global_transform)]
            continue
        if label in ["Vegetation","Background"]:
            if vertices>170000:
                vertices=0
                chunk+=1
            group+=str(chunk)
            for s in item.mesh.get_surface_count():vertices+=item.mesh.surface_get_array_len(s)
        if label=="Station" and (item in level.cutaway or level.station.get_node("Roof").is_ancestor_of(item)):group="Cutaway"
        scene_data.nodes[str(level.get_path_to(item))]=[group,transform(item.global_transform)]
        if not batches.has(group):batches[group]={}
        var batch=batches[group]
        for s in item.mesh.get_surface_count():
            var mat=item.get_active_material(s)
            if not batch.has(mat):batch[mat]=SurfaceTool.new()
            batch[mat].append_from(item.mesh,s,frame*item.global_transform)

var level
func run():
    if DisplayServer.get_name()=="headless":
        push_error("MultiMesh requires a rendering backend. Run Godot without --headless.")
        quit(1)
        return
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
    level=load("res://station_sapper/game.tscn").instantiate()
    root.add_child(level)
    var game=level.get_node("Gameplay/Ascent")
    for i in 12:await physics_frame
    assert(game.ready_to_play)
    if DisplayServer.get_name()!="headless":
        await RenderingServer.frame_post_draw
        root.get_texture().get_image().save_png("res://station_sapper_ue/Reference/Godot.png")
    for m in level.markers.get_children():scene_data.markers[m.name]=point(m.global_position)
    for k in game.dialogue.actors:scene_data.actors[k]=point(game.dialogue.actors[k].global_position)
    for t in game.targets:scene_data.targets.append([point(t.pos),t.stage])
    for s in game.stages:scene_data.goals.append(point(s.goal))
    for o in game.cat.finds.objects:scene_data.props.append(point(o.pos))
    for c in level.get_node("Collisions").get_children():
        var sh=c.shape
        if sh is ConcavePolygonShape3D:
            var mesh=ArrayMesh.new()
            var a=[]
            a.resize(Mesh.ARRAY_MAX)
            a[Mesh.ARRAY_VERTEX]=c.global_transform*sh.get_faces()
            mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
            var obj=MeshInstance3D.new()
            obj.mesh=mesh
            write_model("Collision"+str(c.name),obj)
            obj.free()
        elif sh is BoxShape3D or sh is CylinderShape3D:
            var size=sh.size if sh is BoxShape3D else Vector3(sh.radius*2,sh.height,sh.radius*2)
            scene_data.boxes.append([transform(c.global_transform),[size.z,size.x,size.y],sh is CylinderShape3D])
    var env=level.get_node("Environment")
    for branch in env.get_children():collect(branch,str(branch.name))
    for n in env.find_children("*","MultiMeshInstance3D",true,false):
        var mm=n.multimesh
        if ids.has(mm.mesh):
            for i in mm.instance_count:scene_data.instances[ids[mm.mesh]].append(transform(n.global_transform*mm.get_instance_transform(i)))
            continue
        var id="Batch"+str(scene_data.instances.size())
        ids[mm.mesh]=id
        var obj=MeshInstance3D.new()
        obj.mesh=mm.mesh.duplicate()
        for s in obj.mesh.get_surface_count():obj.set_surface_override_material(s,material_for(obj.mesh.surface_get_material(s)))
        write_model(id,obj)
        obj.free()
        scene_data.instances[id]=[]
        for i in mm.instance_count:scene_data.instances[id].append(transform(n.global_transform*mm.get_instance_transform(i)))
    for group in batches:
        var mesh=ArrayMesh.new()
        for mat in batches[group]:
            var st=batches[group][mat]
            st.set_material(material_for(mat))
            st.commit(mesh)
        var obj=MeshInstance3D.new()
        obj.mesh=mesh
        write_model(group,obj)
        obj.free()
    var body=game.player.animator.get_parent()
    write_model("Sapper",body)
    var kit=load("res://station_sapper/FieldKit.glb").instantiate()
    for item in kit.find_children("*","MeshInstance3D",true,false):
        var prop=MeshInstance3D.new()
        prop.mesh=item.mesh
        write_model("Kit"+str(item.name),prop)
        prop.free()
    kit.free()
    var file=FileAccess.open(OUT+"world.json",FileAccess.WRITE)
    file.store_string(JSON.stringify(scene_data))
    file.close()
    print("BRIDGE_OK ",scene_data.groups," ",scene_data.nodes.size())
    quit()
