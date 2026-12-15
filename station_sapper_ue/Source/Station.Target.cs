using UnrealBuildTool;
public class StationTarget : TargetRules
{
    public StationTarget(TargetInfo target) : base(target)
    {
        Type = TargetType.Game;
        DefaultBuildSettings = BuildSettingsVersion.Latest;
        ExtraModuleNames.Add("Station");
    }
}
