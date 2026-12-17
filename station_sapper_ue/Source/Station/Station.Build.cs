using UnrealBuildTool;
public class Station : ModuleRules
{
    public Station(ReadOnlyTargetRules target) : base(target)
    {
        PCHUsage = PCHUsageMode.UseExplicitOrSharedPCHs;
        PublicDependencyModuleNames.AddRange(new[] { "Core", "CoreUObject", "Engine", "InputCore", "EnhancedInput", "Json", "PhysicsCore", "UMG", "Slate", "SlateCore", "AudioMixer", "AudioExtensions", "DeveloperSettings" });
        // The optional brush regression test uses UE 5.9 editor implementation headers.
        bool brushes = target.bBuildEditor && System.IO.File.Exists(System.IO.Path.Combine(ModuleDirectory, "../../Saved/TestBrushes.flag"));
        PrivateDefinitions.Add("STATION_BRUSH_TEST=" + (brushes ? "1" : "0"));
        if (brushes)
        {
            PrivateDependencyModuleNames.AddRange(new[] { "LandscapeEditor", "FoliageEdit", "EditorFramework", "RenderCore" });
            foreach (string module in new[] { "LandscapeEditor", "FoliageEdit" })
                PrivateIncludePaths.Add(System.IO.Path.Combine(EngineDirectory, "Source", "Editor", module, "Private"));
        }
        if (target.bBuildEditor)
            PrivateDependencyModuleNames.AddRange(new[] { "UnrealEd", "Landscape", "Foliage", "AssetRegistry", "AnimGraph", "AnimGraphRuntime", "BlueprintGraph" });
    }
}
