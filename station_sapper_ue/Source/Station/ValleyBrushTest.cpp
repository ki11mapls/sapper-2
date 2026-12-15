#include "StationMode.h"
#if WITH_EDITOR && STATION_BRUSH_TEST
// UE 5.9 integration test. Only built on request, never used by the game.
#include "Editor.h"
#include "EditorModes.h"
#include "EditorModeManager.h"
#include "LevelEditorViewport.h"
#include "Toolkits/BaseToolkit.h"
#include "Framework/Commands/InputBindingManager.h"
#include "Framework/Commands/UICommandList.h"
#include "Landscape.h"
#include "LandscapeEditLayer.h"
#include "LandscapeEdMode.h"
#include "LandscapeEditorObject.h"
#include "FoliageEdMode.h"
#include "InstancedFoliageActor.h"
#include "FoliageType.h"
#include "Misc/ScopeExit.h"
#include "Framework/Application/SlateApplication.h"
#include "Framework/Docking/TabManager.h"
#include "Widgets/SWindow.h"
#include "ImageUtils.h"
#include "AssetCompilingManager.h"
#include "ShaderCompiler.h"

bool TestValleyBrushes(ALandscape* L,AInstancedFoliageActor* IFA){
    if(!L->GetWorld()->GetPackage()->GetName().StartsWith(TEXT("/Game/ValleyChecks/"))) return false;
    auto& Modes=GLevelEditorModeTools();
    auto* View=GCurrentLevelEditingViewportClient;
    if(!View || !View->Viewport) return false;
    auto Capture=[&](FString Name){
        if(!FParse::Param(FCommandLine::Get(),TEXT("ValleyScreens"))) return;
        auto Window=FGlobalTabmanager::Get()->GetRootWindow();
        if(!Window.IsValid()) return;
        auto& Slate=FSlateApplication::Get();
        FAssetCompilingManager::Get().FinishAllCompilation();
        if(GShaderCompilingManager) GShaderCompilingManager->FinishAllCompilation();
        FlushRenderingCommands();
        for(int I=0;I<3;I++){
            Slate.ForceRedrawWindow(Window.ToSharedRef());
            View->Viewport->Draw();
        }
        TArray<FColor> Pixels;
        FIntVector Size;
        if(!Slate.TakeScreenshot(Window.ToSharedRef(),Pixels,Size) || Pixels.Num()!=Size.X*Size.Y) return;
        for(auto& Pixel:Pixels) Pixel.A=255;
        TArray64<uint8> Png;
        FImageUtils::PNGCompressImageArray(Size.X,Size.Y,Pixels,Png);
        FFileHelper::SaveArrayToFile(Png,*(FPaths::ProjectSavedDir()/Name+TEXT(".png")));
    };
    View->SetViewLocation(FVector(7600,16400,5350));
    View->SetViewRotation(FRotator(-47,-21,0));
    Modes.ActivateMode(FBuiltinEditorModes::EM_Landscape);
    ON_SCOPE_EXIT { Modes.ActivateMode(FBuiltinEditorModes::EM_Default); };
    auto* M=Modes.GetActiveModeTyped<FEdModeLandscape>(FBuiltinEditorModes::EM_Landscape);
    if(!M || !M->GetToolkit() || M->CurrentToolTarget.LandscapeInfo!=L->GetLandscapeInfo()) return false;
    auto Commands=M->GetToolkit()->GetToolkitCommands();
    auto Select=[&](FName Name){
        auto C=FInputBindingManager::Get().FindCommandInContext(TEXT("LandscapeEditor"),Name);
        bool Ok=C && (Commands->GetCheckState(C.ToSharedRef())==ECheckBoxState::Checked || Commands->ExecuteAction(C.ToSharedRef()));
        UE_LOG(LogTemp,Display,TEXT("VALLEY editor %s=%d"),*Name.ToString(),Ok);
        return Ok;
    };
    auto* UI=M->UISettings.Get();
    const float Radius=UI->BrushRadius,PaintRadius=UI->PaintBrushRadius,Strength=UI->ToolStrength,PaintStrength=UI->PaintToolStrength;
    UI->BrushRadius=UI->PaintBrushRadius=150;
    UI->ToolStrength=UI->PaintToolStrength=.7f;
    auto Restore=[&](){
        UI->BrushRadius=Radius; UI->PaintBrushRadius=PaintRadius;
        UI->ToolStrength=Strength; UI->PaintToolStrength=PaintStrength;
    };
    auto Stroke=[&](int X,int Y){
        if(!M->CurrentTool || !M->CurrentBrush) return false;
        UE_LOG(LogTemp,Display,TEXT("VALLEY stroke %s"),M->CurrentTool->GetToolName());
        M->CurrentBrush->MouseMove(X,Y);
        M->CurrentBrush->Tick(View,.033f);
        if(!M->CurrentTool->BeginTool(View,M->CurrentToolTarget,FVector(X,Y,0))) return false;
        M->CurrentTool->EndTool(View);
        L->ForceUpdateLayersContent();
        return true;
    };
    auto Sculpt=[&](){
        if(!Select(TEXT("SculptMode"))) return false;
        L->SetSelectedEditLayerIndex(1);
        auto Read=[&](){
            TArray<uint16> Data;
            Data.SetNumZeroed(41*41);
            FLandscapeEditDataInterface D(L->GetLandscapeInfo(),L->GetEditLayer(1)->GetGuid());
            D.GetHeightDataFast(180,180,220,220,Data.GetData(),41);
            return Data;
        };
        for(FName Tool:{FName("SculptTool"),FName("SmoothTool"),FName("FlattenTool")}){
            if(!Select(Tool)) return false;
            if(Tool==TEXT("SculptTool")) Capture(TEXT("ValleySculpt"));
            auto Before=Read();
            if(!Stroke(200,200)) return false;
            auto After=Read();
            int Changed=0;
            for(int I=0;I<After.Num();I++) Changed+=Before[I]!=After[I];
            UE_LOG(LogTemp,Display,TEXT("VALLEY editor vertices=%d"),Changed);
            if(!Changed) return false;
        }
        return true;
    };
    bool Ok=Sculpt();
    L->SetSelectedEditLayerIndex(4);
    if(Select(TEXT("PaintMode")) && Select(TEXT("PaintTool"))){
        Capture(TEXT("ValleyPaint"));
        int X=200;
        for(FName Name:{FName("Grass"),FName("Dirt"),FName("Mud"),FName("Gravel"),FName("Moss"),FName("Concrete")}){
            auto* LI=L->GetTargetLayers().FindChecked(Name).LayerInfoObj.Get();
            M->CurrentToolTarget.LayerName=Name;
            M->CurrentToolTarget.LayerInfo=LI;
            X+=25;
            if(!Stroke(X,250)){ Ok=false; break; }
            uint8 Value=0;
            FLandscapeEditDataInterface D(L->GetLandscapeInfo(),L->GetEditLayer(4)->GetGuid());
            D.GetWeightDataFast(LI,X,250,X,250,&Value,1);
            UE_LOG(LogTemp,Display,TEXT("VALLEY editor %s=%d"),*Name.ToString(),Value);
            if(!Value) Ok=false;
        }
    }else Ok=false;
    Restore();
    Modes.ActivateMode(FBuiltinEditorModes::EM_Foliage);
    auto* F=Modes.GetActiveModeTyped<FEdModeFoliage>(FBuiltinEditorModes::EM_Foliage);
    if(!F) return false;
    auto Old=F->UISettings;
    auto Visibility=View->VisibilityDelegate;
    View->VisibilityDelegate.BindLambda([]{return true;});
    ON_SCOPE_EXIT { View->VisibilityDelegate=Visibility; };
    ON_SCOPE_EXIT { F->UISettings=Old; };
    F->UISettings.SetPaintToolSelected(true);
    F->UISettings.SetFilterLandscape(true);
    F->UISettings.SetRadius(245);
    F->UISettings.SetPaintDensity(1);
    F->UISettings.SetUnpaintDensity(0);
    TArray<UFoliageType*> Selected;
    for(auto& K:IFA->GetFoliageInfos()){
        if(K.Key->IsSelected) Selected.Add(K.Key);
        K.Key->IsSelected=K.Key->GetName()==TEXT("FT_Meadow_17");
    }
    Capture(TEXT("ValleyFoliage"));
    View->SetViewLocation(FVector(1900,2700,1600));
    View->SetViewRotation(FRotator(-90,0,0));
    auto Count=[&](){
        int N=0;
        for(auto& K:IFA->GetFoliageInfos()) N+=K.Value.Get().Instances.Num();
        return N;
    };
    auto Paint=[&](bool Erase){
        auto Size=View->Viewport->GetSizeXY();
        F->UISettings.SetEraseToolSelected(Erase);
        FEdMode* Mode=F;
        Mode->MouseMove(View,View->Viewport,Size.X/2,Size.Y/2);
        bool Pressed=Mode->InputKey(View,View->Viewport,EKeys::LeftMouseButton,IE_Pressed);
        UE_LOG(LogTemp,Display,TEXT("VALLEY editor viewport %dx%d press=%d visible=%d active=%d moving=%d"),Size.X,Size.Y,Pressed,View->IsVisible(),GEditor->GetActiveViewport()==View->Viewport,View->IsMovingCamera());
        Mode->InputKey(View,View->Viewport,EKeys::LeftMouseButton,IE_Released);
        return Count();
    };
    int Start=Count(),Added=Paint(false),Removed=Paint(true);
    UE_LOG(LogTemp,Display,TEXT("VALLEY editor foliage %d -> %d -> %d"),Start,Added,Removed);
    for(auto& K:IFA->GetFoliageInfos()) K.Key->IsSelected=Selected.Contains(K.Key);
    return Ok && Added>Start && Removed<Added;
}
#endif
