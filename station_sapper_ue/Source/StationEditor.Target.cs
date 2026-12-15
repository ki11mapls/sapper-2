using UnrealBuildTool;
public class StationEditorTarget : TargetRules
{
    public StationEditorTarget(TargetInfo target) : base(target)
    {
        Type = TargetType.Editor;
        DefaultBuildSettings = BuildSettingsVersion.Latest;
        ExtraModuleNames.Add("Station");
    }
}
