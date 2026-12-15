import unreal as u
import uuid
level=u.get_editor_subsystem(u.LevelEditorSubsystem)
actors=u.get_editor_subsystem(u.EditorActorSubsystem)
editor=u.get_editor_subsystem(u.UnrealEditorSubsystem)
path="/Game/Station/Valley"
assert level.load_level(path)
world=editor.get_editor_world()
all_actors=actors.get_all_level_actors()
labels=[a.get_actor_label() for a in all_actors]
u.log("VALLEY blockers="+str(sum(n.startswith("Block_") for n in labels))+" old="+str([n for n in labels if n in ("Terrain","CollisionWatershed")]))
assert "Terrain" not in labels and "CollisionWatershed" not in labels
assert u.StationMode.check_valley(False)
test="/Game/ValleyChecks/Brush_"+uuid.uuid4().hex[:8]
assert u.EditorLoadingAndSavingUtils.save_map(world,test)
assert level.load_level(test)
u.log("VALLEY test world "+editor.get_editor_world().get_path_name())
point=next(a for a in actors.get_all_level_actors() if a.get_actor_label()=="Goal_01")
start=point.get_actor_location()
point.set_actor_location(start+u.Vector(0,0,500),False,True)
actors.set_selected_level_actors([point])
assert u.StationMode.snap_selection()==1
end=point.get_actor_location()
assert end.x==start.x and end.y==start.y and abs(end.z-start.z)<100
u.log("VALLEY snap "+str(start)+" -> "+str(end))
actors.set_selected_level_actors([])
assert u.StationMode.check_valley(True)
u.log("VALLEY tests passed")
assert level.load_level(path)
u.log("VALLEY discarded test edits")
