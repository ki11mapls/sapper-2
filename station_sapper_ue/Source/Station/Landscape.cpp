#include "StationMode.h"
#include "Camera/CameraComponent.h"
#include "Components/HierarchicalInstancedStaticMeshComponent.h"
#include "Components/BoxComponent.h"
#include "Components/CapsuleComponent.h"
#include "Components/SkeletalMeshComponent.h"
#include "Animation/AnimSequence.h"
#include "Engine/StaticMesh.h"
#include "Engine/SkeletalMesh.h"
#include "Engine/World.h"
#include "Kismet/GameplayStatics.h"
#include "Sound/SoundWave.h"
#include "Engine/DirectionalLight.h"
#include "Engine/SkyLight.h"
#include "Engine/ExponentialHeightFog.h"
#include "Components/DirectionalLightComponent.h"
#include "Components/SkyLightComponent.h"
#include "Components/ExponentialHeightFogComponent.h"
#include "EngineUtils.h"

using namespace StationData;
static FTransform ConvertTransform(Value V)
{
    auto& T=V->AsArray();
    return FTransform(FMatrix(Vector(T[1]),Vector(T[2]),Vector(T[3]),Vector(T[0])));
}
void AStationWalker::Populate()
{
    auto* World=GetWorld();
    for(TActorIterator<AActor> It(World);It;++It){
        if(It->ActorHasTag(TEXT("NativeValley"))) NativeValley=true;
        if(It->ActorHasTag(TEXT("Pole"))||It->ActorHasTag(TEXT("P48_Grid"))) LinePosts.Add(*It);
        if(*It!=this)Field.Index(*It);
        if(It->ActorHasTag(TEXT("StationPoint")) && It->Tags.Num()>1) Anchors.Add(It->Tags[0],It->GetActorLocation());
    }
    UE_LOG(LogTemp,Display,TEXT("VALLEY native=%d posts=%d anchors=%d"),NativeValley,LinePosts.Num(),Anchors.Num());
    if(!NativeValley){
    auto* Fill=World->SpawnActor<ADirectionalLight>();
    Fill->Tags.Add(TEXT("Fill"));
    auto* Bounce=Fill->GetLightComponent();
    Bounce->SetMobility(EComponentMobility::Movable);
    Bounce->SetCastShadows(false);
    CastChecked<UDirectionalLightComponent>(Bounce)->SetForwardShadingPriority(-1);
    Bounce->SetLightColor(FLinearColor(.68f,.82f,1));
    Fill->SetActorRotation(FRotator(-38,-40,0));
    }
    auto* Base=World->SpawnActor<AActor>();
    auto* Root=NewObject<USceneComponent>(Base);
    Base->SetRootComponent(Root);
    Root->SetMobility(EComponentMobility::Static);
    Root->RegisterComponent();
    if(!NativeValley) for(auto& Pair:Scene->GetObjectField(TEXT("instances"))->Values)
    {
        if(Pair.Key==TEXT("Batch0") || Pair.Key==TEXT("Batch1") || Pair.Key==TEXT("Batch2") || Pair.Key==TEXT("Batch3"))continue;
        auto* Model=LoadObject<UStaticMesh>(nullptr,*Path(FString(Pair.Key)));
        if(!Model) continue;
        auto* Group=NewObject<UHierarchicalInstancedStaticMeshComponent>(Base);
        if(Pair.Key==TEXT("Batch18")) Poles=Group;
        Group->SetupAttachment(Root);
        Group->SetMobility(EComponentMobility::Static);
        Group->SetStaticMesh(Model);
        Group->SetCollisionEnabled(ECollisionEnabled::NoCollision);
        Group->SetCullDistances(6500,9000);
        Group->RegisterComponent();
        TArray<FTransform> Transforms;
        for(auto& V:Pair.Value->AsArray()){
            auto T=FTransform(FRotator(0,90,0))*ConvertTransform(V);
            if(Pair.Key==TEXT("Batch4") && T.GetScale3D().GetAbsMax()>1.5)continue;
            Transforms.Add(T);
        }
        Group->AddInstances(Transforms,false,true,false);
    }
    if(!NativeValley) for(auto& V:Scene->GetArrayField(TEXT("boxes")))
    {
        auto& A=V->AsArray();
        auto T=ConvertTransform(A[0]);
        auto Size=Vector(A[1])*50;
        UShapeComponent* Shape;
        if(A[2]->AsBool()){
            auto* Tree=NewObject<UCapsuleComponent>(Base);
            Tree->InitCapsuleSize(Size.X,Size.Z);
            Shape=Tree;
        }else{
            auto* Box=NewObject<UBoxComponent>(Base);
            Box->InitBoxExtent(Size);
            Shape=Box;
        }
        Shape->SetupAttachment(Root);
        Shape->SetMobility(EComponentMobility::Static);
        Shape->SetRelativeTransform(T);
        Shape->SetCollisionProfileName(TEXT("BlockAll"));
        Shape->RegisterComponent();
    }
}
void AStationWalker::Light(int Index)
{
    Look=Index%3;
    const float Sun[]={2.65f,2.95f,2.7f}, Sky[]={2.65f,2.6f,1.9f}, Fog[]={.225f,.15f,.065f}, Pitch[]={-18,-24,-14};
    for(TActorIterator<ADirectionalLight> I(GetWorld());I;++I){
        if(I->ActorHasTag(TEXT("Fill"))){
            I->GetLightComponent()->SetIntensity(Look==2?1.85f:1.55f);
            continue;
        }
        I->SetActorRotation(FRotator(Pitch[Look],125,0));
        CastChecked<UDirectionalLightComponent>(I->GetLightComponent())->SetForwardShadingPriority(2);
        I->GetLightComponent()->SetIntensity(Sun[Look]);
        I->GetLightComponent()->SetShadowBias(.14f);
        I->GetLightComponent()->SetShadowSlopeBias(.24f);
        I->GetLightComponent()->SetLightColor(Look==2?FLinearColor(1,.71f,.46f):FLinearColor(1,.90f,.77f));
    }
    for(TActorIterator<ASkyLight> I(GetWorld());I;++I) I->GetLightComponent()->SetIntensity(Sky[Look]);
    for(TActorIterator<AExponentialHeightFog> I(GetWorld());I;++I){
        auto* Mist=I->GetComponent();
        ValleyMist=Mist;
        Mist->SetFogDensity(Fog[Look]);
        Mist->SetFogHeightFalloff(.034f);
        Mist->SetFogInscatteringColor(FLinearColor(.25f,.31f,.345f));
        Mist->SetStartDistance(430);
        Mist->SetVolumetricFog(true);
        Mist->SetVolumetricFogDistance(10500);
        Mist->SetVolumetricFogStartDistance(380);
        Mist->SetVolumetricFogNearFadeInDistance(420);
        Mist->SetVolumetricFogExtinctionScale(1.35f);
        Mist->SetVolumetricFogScatteringDistribution(.18f);
    }
}

void AStationWalker::UpdateMist(bool Vista)
{
    auto* Mist=ValleyMist.Get();
    if(!Mist || Look!=0)return;
    const bool Indoors=Inside && !Vista;
    // The ortho rig backs away by 50 metres. Leave that empty space out of the optical path.
    float DistanceToSubject=Vista?0.f:float(FVector::Dist(View->GetComponentLocation(),GetActorLocation()));
    const float Near=FMath::Max(420.f,DistanceToSubject-1440.f);
    Mist->SetStartDistance(Near);
    Mist->SetVolumetricFogStartDistance(Near);
    Mist->SetFogDensity(Indoors?.001f:Vista?.225f:.17f);
    Mist->SetVolumetricFogExtinctionScale(Indoors?.01f:Vista?1.35f:.89f);
}

