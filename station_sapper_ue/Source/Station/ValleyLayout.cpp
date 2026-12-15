#include "StationMode.h"
#if WITH_EDITOR
#include "Editor.h"
#include "EngineUtils.h"
#include "Landscape.h"
#include "LandscapeEditLayer.h"
#include "LandscapeEdit.h"
#include "LandscapeSplinesComponent.h"
#include "LandscapeSplineControlPoint.h"
#include "Components/DirectionalLightComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMeshActor.h"
#include "Engine/DirectionalLight.h"
#include "Engine/TargetPoint.h"
#include "Engine/StaticMesh.h"
#include "Engine/SkeletalMesh.h"
#include "Animation/SkeletalMeshActor.h"
#include "Animation/AnimSequence.h"

bool AStationMode::FinishValley(){
    using namespace StationData;
    auto* W=GEditor->GetEditorWorldContext().World();
    if(W->GetPackage()->GetName()!=TEXT("/Game/Station/Valley")) return false;
    TMap<FString,AActor*> Existing;
    for(TActorIterator<AActor> I(W);I;++I){
        if(I->ActorHasTag(TEXT("StationPoint"))) return false;
        Existing.Add(I->GetActorLabel(),*I);
    }
    auto* Land=Cast<ALandscape>(Existing.FindRef(TEXT("Valley Landscape")));
    if(!Land || !Land->GetSplinesComponent()) return false;
    auto* S=Land->GetSplinesComponent();
    S->Modify();
    // Reduce cross-slope cutting at the uphill bend without narrowing the paint.
    for(auto P:S->GetControlPoints()){
        auto V=S->GetComponentTransform().TransformPosition(P->Location);
        if(V.X>9600 && V.X<10400 && V.Y>6900 && V.Y<8600){
            P->Modify();
            P->Width=50;
            P->SideFalloff=118;
            P->LayerWidthRatio=3;
            P->LeftSideLayerFalloffFactor=P->RightSideLayerFalloffFactor=.28f;
        }
    }
    S->RebuildAllSplines();
    Land->RequestSplineLayerUpdate();
    // Soften the short cross-slope on the outer hiking path, independently of the spline.
    {
        auto Guid=Land->GetEditLayer(TEXT("Sculpt_Details"))->GetGuid();
        FLandscapeEditDataInterface Edit(Land->GetLandscapeInfo(),Guid);
        uint16 Patch[31*49];
        for(int Y=-24;Y<=24;Y++) for(int X=-15;X<=15;X++){
            double D=-6.0*X*FMath::Exp(-FMath::Square(X/6.)-FMath::Square(Y/12.));
            Patch[(Y+24)*31+X+15]=32768+FMath::RoundToInt(D*16);
        }
        Edit.SetHeightData(634,463,664,511,Patch,31,false);
    }
    Land->RequestLayersContentUpdateForceAll();
    Land->ForceUpdateLayersContent();
    Land->MarkPackageDirty();
    auto* Fill=W->SpawnActor<ADirectionalLight>();
    Fill->Tags.Add(TEXT("Fill"));
    Fill->SetActorLabel(TEXT("Fill"));
    Fill->SetFolderPath(TEXT("Lighting"));
    auto* Bounce=CastChecked<UDirectionalLightComponent>(Fill->GetLightComponent());
    Bounce->SetMobility(EComponentMobility::Movable);
    Bounce->SetCastShadows(false);
    Bounce->SetForwardShadingPriority(-1);
    Bounce->SetLightColor(FLinearColor(.68f,.82f,1));
    Bounce->SetIntensity(2.4f);
    Fill->SetActorRotation(FRotator(-38,-40,0));
    auto Scene=Read(TEXT("world.json"));
    auto Mark=[&](FString Id,FVector Location,FName Folder){
        auto* A=W->SpawnActor<ATargetPoint>(Location,FRotator::ZeroRotator);
        A->SetActorLabel(Id);
        A->SetFolderPath(Folder);
        A->Tags={FName(*Id),TEXT("StationPoint")};
        A->GetRootComponent()->SetMobility(EComponentMobility::Static);
        return A;
    };
    auto Attach=[](AActor* A,AActor* Parent){
        A->Modify();
        A->AttachToActor(Parent,FAttachmentTransformRules::KeepWorldTransform);
    };
    auto Preview=[&](AActor* Parent,FString Name,float Scale){
        auto* A=W->SpawnActor<AStaticMeshActor>();
        A->SetActorLabel(Name+TEXT(" preview"));
        A->GetStaticMeshComponent()->SetStaticMesh(LoadObject<UStaticMesh>(nullptr,*Path(Name)));
        A->SetActorEnableCollision(false);
        A->SetActorLocationAndRotation(Parent->GetActorLocation(),FRotator(0,90,0));
        A->SetActorScale3D(FVector(Scale));
        A->bIsEditorOnlyActor=true;
        A->SetActorHiddenInGame(true);
        Attach(A,Parent);
    };
    int N=0;
    for(auto V:Scene->GetArrayField(TEXT("goals"))) Mark(FString::Printf(TEXT("Goal_%02d"),N++),Vector(V),TEXT("Gameplay/Goals"));
    N=0;
    for(auto V:Scene->GetArrayField(TEXT("targets"))) Mark(FString::Printf(TEXT("Site_%02d"),N++),Vector(V->AsArray()[0]),TEXT("Gameplay/Sites"));
    N=0;
    for(auto V:Scene->GetArrayField(TEXT("props"))){
        auto* A=Mark(FString::Printf(TEXT("Object_%02d"),N),Vector(V),TEXT("Gameplay/Objects"));
        Preview(A,FString::Printf(TEXT("KitRelic%d"),N<3?0:N<6?1:2),.7f);
        ++N;
    }
    for(auto& KV:Scene->GetObjectField(TEXT("actors"))->Values){
        FString Name=FString(KV.Key);
        if(Name==TEXT("hero")) continue;
        auto* A=Mark(Name,Vector(KV.Value),TEXT("Characters"));
        if(Name==TEXT("operator")){
            auto* P=W->SpawnActor<AStaticMeshActor>();
            P->GetStaticMeshComponent()->SetStaticMesh(LoadObject<UStaticMesh>(nullptr,*Path(TEXT("OperatorSeat"))));
            P->SetActorRotation(FRotator(0,90,0));
            P->SetActorEnableCollision(false);
            P->SetActorLabel(TEXT("Operator preview"));
            P->bIsEditorOnlyActor=true;
            P->SetActorHiddenInGame(true);
            Attach(P,A);
        }else{
            auto* P=W->SpawnActor<ASkeletalMeshActor>(A->GetActorLocation(),FRotator(0,Name==TEXT("krest")?180:0,0));
            P->SetActorLabel(Name+TEXT(" preview"));
            P->SetActorEnableCollision(false);
            P->bIsEditorOnlyActor=true;
            P->SetActorHiddenInGame(true);
            auto* Body=P->GetSkeletalMeshComponent();
            Body->SetSkeletalMeshAsset(LoadObject<USkeletalMesh>(nullptr,*Path(TEXT("Sapper"),TEXT("SkeletalMesh"))));
            Body->PlayAnimation(LoadObject<UAnimSequence>(nullptr,*Path(TEXT("Sapper"),TEXT("AnimSequence"),0)),true);
            Attach(P,A);
        }
    }
    auto* Building=Mark(TEXT("Station complex"),FVector(10600,15100,3000),TEXT("Environment/Buildings"));
    for(auto& KV:Existing){
        auto P=KV.Value->GetActorLocation();
        if(KV.Key==TEXT("Station")||KV.Key==TEXT("StationArt")||KV.Key==TEXT("Cutaway")||
            (KV.Key.StartsWith(TEXT("Block_")) && P.X>=8830 && P.X<=12370 && P.Y>=13050 && P.Y<=17150))
            Attach(KV.Value,Building);
    }
    W->MarkPackageDirty();
    return true;
}
#endif
