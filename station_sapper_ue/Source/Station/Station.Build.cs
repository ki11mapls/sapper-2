using UnrealBuildTool;
public class Station : ModuleRules
{
    public Station(ReadOnlyTargetRules target) : base(target)
    {
        PCHUsage = PCHUsageMode.UseExplicitOrSharedPCHs;
        PublicDependencyModuleNames.AddRange(new[] { "Core", "CoreUObject", "Engine", "InputCore", "EnhancedInput", "Json", "UMG", "Slate", "SlateCore", "ProceduralMeshComponent" });
    }
}
