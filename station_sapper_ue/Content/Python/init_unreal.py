"""Editor command only. Importing the project never modifies the world."""
import unreal as u

def station_tools():
    menus=u.ToolMenus.get()
    tools=menus.extend_menu("LevelEditor.MainMenu.Tools")
    item=u.ToolMenuEntry(name="StationSnapSelection",type=u.MultiBlockType.MENU_ENTRY)
    item.set_label("Snap Selected Actors to Landscape")
    item.set_tool_tip("Move only the selected actors vertically to Landscape. Use Ctrl+Z to undo.")
    item.set_string_command(u.ToolMenuStringCommandType.PYTHON,"","import unreal; unreal.log('Snapped %d actors' % unreal.StationMode.snap_selection())")
    tools.add_menu_entry("Station",item)
    menus.refresh_all_widgets()

if hasattr(u,"ToolMenus") and "run=" not in u.SystemLibrary.get_command_line().lower() and u.ToolMenus.get():
    station_tools()
