import unreal as u
level=u.get_editor_subsystem(u.LevelEditorSubsystem)
level.load_level("/Game/Station/Valley")
for a in u.get_editor_subsystem(u.EditorActorSubsystem).get_all_level_actors():
    name=a.get_actor_label()
    if name not in ("CollisionWatershed","Terrain","Arrival","Vehicles","Station","Background0","Cloudbreak"):continue
    u.log(f"CHECK {name} {a.get_actor_location()} {a.get_actor_rotation()} {a.get_actor_bounds(False)}")
    if isinstance(a,u.StaticMeshActor):
        c=a.static_mesh_component
        u.log(f"CHECK {name} {c.get_collision_enabled()} {c.get_collision_profile_name()} {c.static_mesh.get_editor_property('body_setup').get_editor_property('collision_trace_flag')}")
