#include "StationMode.h"
#include "Engine/World.h"
#include "Sound/SoundAttenuation.h"
#include "Components/AudioComponent.h"
#include "Sound/SoundWave.h"
#include "PhysicalMaterials/PhysicalMaterial.h"
#include "Kismet/GameplayStatics.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "Camera/CameraComponent.h"
using namespace StationData;

void AStationWalker::Sound(const FString& Key,FVector At)
{
    FString Id=Key;
    if(Key.EndsWith(TEXT("0"))){
        const FString Group=Key.LeftChop(1);
        int Count=Group==TEXT("gear")||Group==TEXT("flag")?3:2;
        if(Group==TEXT("grass")||Group==TEXT("mud")||Group==TEXT("gravel")||Group==TEXT("water")||Group==TEXT("dirt")||Group==TEXT("concrete")) Count=5;
        int& Prev=LastVariant.FindOrAdd(Group);
        Prev=(Prev+FMath::RandRange(1,Count-1))%Count;
        Id=Group+FString::FromInt(Prev);
    }
    auto& Wave=Sounds.FindOrAdd(Id);
    if(!Wave){
        FString Asset=Path(TEXT("Audio/")+Id,TEXT("SoundWave"));
        if(!Asset.IsEmpty()) Wave=LoadObject<USoundWave>(nullptr,*Asset);
    }
    if(!Wave) return;
    if(Key==TEXT("detector")) UGameplayStatics::PlaySound2D(this,Wave,.65f,.8f+.65f*Strength);
    else if(Key==TEXT("bubble0")||Key==TEXT("static0")||Key==TEXT("click0"))
        UGameplayStatics::PlaySound2D(this,Wave,Key==TEXT("bubble0")?.13f:.26f);
    else {
        auto* Source=UGameplayStatics::SpawnSoundAtLocation(this,Wave,At,FRotator::ZeroRotator,Key==TEXT("gear0")?.15f:.42f,FMath::FRandRange(.966f,1.034f));
        if(Source){
            FSoundAttenuationSettings Falloff;
            Falloff.AttenuationShapeExtents=FVector(500,0,0);
            Falloff.FalloffDistance=3100;
            Source->AdjustAttenuation(Falloff);
        }
    }
}
void AStationWalker::Mix(float Dt,float Speed)
{
    if(!GetWorld()->AllowAudioPlayback()) return;
    PC->SetAudioListenerOverride(nullptr,Foot()+FVector(0,0,135),View->GetComponentRotation());
    if(!Beds.Num()){
        for(const TCHAR* Key:{TEXT("wind"),TEXT("river"),TEXT("reeds"),TEXT("drone")}){
            auto* Wave=LoadObject<USoundWave>(nullptr,*Path(FString(TEXT("Audio/"))+Key,TEXT("SoundWave")));
            Beds.Add(UGameplayStatics::SpawnSound2D(this,Wave,.001f));
        }
    }
    FVector Pos=Foot()/100;
    float Bank=FMath::Abs(Pos.X-(.59*(Pos.Y-122)-3*FMath::Sin(Pos.Y*.12)));
    float River=(1-FMath::SmoothStep(3.f,30.f,Bank))*FMath::SmoothStep(92.f,113.f,float(Pos.Y));
    float Yard=1-FMath::SmoothStep(12.f,37.f,float(FVector::Dist2D(Pos,FVector(108,153,0))));
    float Duck=Story.Locked()||Strength>.03f?7:0;
    float Db[]={-18-(Inside?14:4.2f*Yard),-71+River*56,-22-Yard*22,-24+Yard*5};
    for(int I=0;I<Beds.Num();I++) if(Beds[I]){
        float TargetVolume=FMath::Pow(10.f,(Db[I]-Duck)/20);
        Beds[I]->SetVolumeMultiplier(FMath::FInterpTo(Beds[I]->VolumeMultiplier,TargetVolume,Dt,Duck>0?9:1.45f));
    }
    if((Creak-=Dt)<=0 && Yard>.45f){
        Sound(TEXT("creak0"),FVector(10400,15200,3200)); Creak=FMath::FRandRange(14.f,31.f);
    }
    if(WasRadio!=Story.Radio){Sound(TEXT("click0"),Foot()); WasRadio=Story.Radio;RadioNoise=0;}
    if(Story.Radio && Story.Puzzle && (RadioNoise-=Dt)<=0){
        Sound(TEXT("static0"),Foot());RadioNoise=FMath::FRandRange(.85f,1.9f);
    }
    if(Story.Line && Story.Caption!=LastLine){
        LastLine=Story.Caption;
        auto Action=Str(Story.Line,TEXT("animation"));
        Sound(Story.Radio?TEXT("static0"):TEXT("bubble0"),Foot());
        if(Action==TEXT("laugh")||Action==TEXT("chuckle")) Sound(TEXT("laughter"),Foot());
        if(Action==TEXT("metal")||Action==TEXT("cough")) Sound(Action,Foot());
        if(Action==TEXT("cloth")) Sound(TEXT("gear0"),Foot());
        if(Action==TEXT("click")) Sound(TEXT("click0"),Foot());
    }
    if(!Active() || !GetCharacterMovement()->IsMovingOnGround() || Speed<12) return;
    Step+=Speed*Dt;
    if(Step<(Speed<250?70:131.7f)) return;
    Step=0;
    int Index=FMath::FloorToInt(Pos.X*2)*400+FMath::FloorToInt(Pos.Y*2);
    int Kind=Inside?2:Surfaces.IsValidIndex(Index)?Surfaces[Index]:1;
    if(NativeValley && !Inside){
        FHitResult HitResult;
        FCollisionQueryParams Query(SCENE_QUERY_STAT(StationSteps),false,this);
        Query.bReturnPhysicalMaterial=true;
        if(GetWorld()->LineTraceSingleByChannel(HitResult,Foot()+FVector(0,0,30),Foot()-FVector(0,0,65),ECC_Visibility,Query) && HitResult.PhysMaterial.IsValid()){
            const FName Surface=HitResult.PhysMaterial->GetFName();
            if(Surface==TEXT("PM_Grass")||Surface==TEXT("PM_Moss")) Kind=0;
            if(Surface==TEXT("PM_Dirt")) Kind=1;
            if(Surface==TEXT("PM_Concrete")) Kind=2;
            if(Surface==TEXT("PM_Gravel")) Kind=3;
            if(Surface==TEXT("PM_Mud")) Kind=4;
            if(Pos.Z<=-.52 && Pos.Y>=98 && Pos.X<=63) Kind=5;
        }
    }
    const TCHAR* Keys[]={TEXT("grass0"),TEXT("dirt0"),TEXT("concrete0"),TEXT("gravel0"),TEXT("mud0"),TEXT("water0")};
    Sound(Keys[FMath::Clamp(Kind,0,5)],Foot());
    if(Kind!=1 && Kind!=4) Sound(TEXT("gear0"),Foot()+FVector(0,0,100));
}
