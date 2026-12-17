#include "StationMode.h"
#include "Animation/AnimInstance.h"
#include "Animation/AnimMontage.h"
#include "Animation/AnimSequence.h"
#include "Engine/SkeletalMesh.h"
#include "Engine/World.h"
#include "GameFramework/CharacterMovementComponent.h"

namespace
{
enum EStride { Stand, Run, Walk, Back, Left, Right, NearLeft, NearRight, Careful };
const TCHAR* const Actions[]={TEXT("Idle"),TEXT("Run"),TEXT("Walk"),TEXT("Back"),TEXT("Left"),TEXT("Right"),TEXT("NearLeft"),TEXT("NearRight"),TEXT("Careful")};
// Root travel per second of the retargeted performances, before baking them in place.
constexpr float Speeds[]={1,357.512f,177.754f,119.006f,172.359f,172.359f,61.147f,61.147f,130.599f};

template<class T> T* CastAsset(const FString& Role,const FString& Suffix=FString())
{
    FString Id=Role+Suffix;
    const TCHAR* Folder=Role==TEXT("Bato")?TEXT("Field48"):TEXT("Cast");
    const auto Path=FString::Printf(TEXT("/Game/Station/%s/%s/%s/SkeletalMeshes/%s.%s"),Folder,*Role,*Role,*Id,*Id);
    return LoadObject<T>(nullptr,*Path);
}

// The equipped meshes include the body, carrier, helmet and patches on the original animation rigs.
USkeletalMesh* CastMesh(const FString& Role)
{
    if(Role!=TEXT("Andrey") && Role!=TEXT("Bato"))return CastAsset<USkeletalMesh>(Role);
    const auto Path=FString::Printf(TEXT("/Game/Station/Field48/Equipped/%s/%s/SkeletalMeshes/%s.%s"),*Role,*Role,*Role,*Role);
    return LoadObject<USkeletalMesh>(nullptr,*Path);
}
}

void AStationWalker::InitCast()
{
    auto* Skin=CastMesh(TEXT("Andrey"));
    GetMesh()->SetSkeletalMeshAsset(Skin);
    auto* Graph=LoadClass<UAnimInstance>(nullptr,TEXT("/Game/Station/Cast/Andrey/ABP_Andrey.ABP_Andrey_C"));
    if(Graph){
        GetMesh()->SetAnimInstanceClass(Graph);
        UseGraph=true;
    }
    for(const TCHAR* Suffix:Actions){
        auto* Sequence=CastAsset<UAnimSequence>(TEXT("Andrey"),Suffix);
        checkf(Sequence && Skin && Sequence->GetSkeleton()==Skin->GetSkeleton(),TEXT("Station cast mismatch %s"),Suffix);
        Clips.Add(Sequence);
    }
    UE_LOG(LogTemp,Display,TEXT("CAST Andrey graph=%d bones=%d ankle=%d wrist=%d clips=%d"),UseGraph,GetMesh()->GetNumBones(),
        GetMesh()->GetBoneIndex(TEXT("mixamorig_LeftFoot")),GetMesh()->GetBoneIndex(TEXT("mixamorig_RightHand")),Clips.Num());
    if(auto* Anim=GetMesh()->GetAnimInstance();UseGraph && Anim){
        Motion=Anim->PlaySlotAnimationAsDynamicMontage(Clips[Stand],TEXT("DefaultSlot"),0,.15f,1.f,10000);
        UseGraph=Motion!=nullptr;
    }else UseGraph=false;
    if(!UseGraph)GetMesh()->PlayAnimation(Clips[Stand],true);
    Clip=Stand;
}

void AStationWalker::PlaceCast()
{
    auto Place=[this](const TCHAR* Name,FName Key,FVector Default,double Yaw,float Speed){
        auto* Body=NewObject<UStationBody>(this);
        Body->SetSkeletalMeshAsset(CastMesh(Name));
        Body->SetCollisionEnabled(ECollisionEnabled::NoCollision);
        Body->SetGenerateOverlapEvents(false);
        Body->SetCanEverAffectNavigation(false);
        Body->SetAbsolute(true,true,true);
        Body->SetWorldLocationAndRotation(Anchor(Key,Default),FRotator(0,Yaw,0));
        Body->RegisterComponent();
        Body->AddTickPrerequisiteActor(this);
        Body->VisibilityBasedAnimTickOption=EVisibilityBasedAnimTickOption::OnlyTickPoseWhenRendered;
        Body->PlayAnimation(CastAsset<UAnimSequence>(Name,TEXT("_Anim")),true);
        Body->SetPlayRate(Speed);
        return Body;
    };
    Medic=Place(TEXT("Alexey_Medic"),TEXT("krest"),FVector(1690,2564,100),166,.58f);
    Bato=Place(TEXT("Bato"),TEXT("bato"),FVector(1646,2743,100),14,.72f);
    Watchman=Place(TEXT("Watchman"),TEXT("operator"),FVector(9593,14414,3057),-90,.85f);
    Watchman->AddWorldOffset(FVector(-5,0,0));
}

void AStationWalker::StepAnimation(float Dt,float Speed)
{
    const float Bearing=Speed>12?FRotator::NormalizeAxis(GetVelocity().Rotation().Yaw-GetActorRotation().Yaw):0;
    int Next=Stand;
    float Aim=0;
    if(Speed>(Clip==Stand?14.f:9.f)){
        const bool Side=Clip==Left || Clip==Right || Clip==NearLeft || Clip==NearRight;
        const float Angle=FMath::Abs(Bearing);
        if(Angle>(Clip==Back?128.f:140.f)){
            Next=Back;Aim=180;
        }else if(Angle>(Side?39.f:51.f)){
            const bool Short=Speed<((Clip==NearLeft || Clip==NearRight)?105.f:85.f);
            Next=Bearing>0?(Short?NearRight:Right):(Short?NearLeft:Left);
            Aim=Bearing>0?90.f:-90.f;
        }else if(Speed>(Clip==Run?238.f:260.f))Next=Run;
        else Next=Speed<111.f || (Scan && Speed<193.f)?Careful:Walk;
    }
    const float Error=FRotator::NormalizeAxis(Bearing-Aim);
    LegYaw=FMath::FInterpTo(LegYaw,FMath::Clamp(Error,-53.f,53.f),Dt,13);
    const float Rate=Next==0?1.f:FMath::Clamp(Speed/Speeds[Next],.20f,Next==Back?2.1f:1.82f);
    auto* Anim=GetMesh()->GetAnimInstance();
    if(Next!=Clip || (UseGraph && Anim && Motion && !Anim->Montage_IsActive(Motion))){
        float Cycle=0;
        if(Clip>0 && Next>0 && Anim && Motion)
            Cycle=FMath::Fmod(Anim->Montage_GetPosition(Motion)/Clips[Clip]->GetPlayLength(),1.f);
        if(UseGraph && Anim){
            Motion=Anim->PlaySlotAnimationAsDynamicMontage(Clips[Next],TEXT("DefaultSlot"),Clip<0?0.f:.16f,.16f,Rate,10000,-1.f,Cycle*Clips[Next]->GetPlayLength());
            if(!Motion)UseGraph=false;
        }
        if(!UseGraph)GetMesh()->PlayAnimation(Clips[Next],true);
        Clip=Next;
    }
    if(UseGraph && Anim && Motion)Anim->Montage_SetPlayRate(Motion,Rate);
    else GetMesh()->SetPlayRate(Rate);
    if(Story.Id==TEXT("van") && Story.Line.IsValid()){
        const FString Who=StationData::Str(Story.Line,TEXT("who"));
        Medic->SetPlayRate(FMath::FInterpTo(Medic->GetPlayRate(),Who==TEXT("krest")?.85f:.26f,Dt,4));
        Bato->SetPlayRate(FMath::FInterpTo(Bato->GetPlayRate(),Who==TEXT("bato")?.96f:.31f,Dt,4));
    }
}
