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
    if(Key.EndsWith(TEXT("0"))&&!Key.StartsWith(TEXT("FX_"))){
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
    const auto& V=Shell.Live.Volume;
    bool Radio=Key==TEXT("bubble0")||Key==TEXT("static0")||Key==TEXT("click0");
    bool Note=Key.StartsWith(TEXT("FX_Note"))||Key==TEXT("FX_Match");
    if(Radio||Note) UGameplayStatics::PlaySound2D(this,Wave,V[0]*V[Radio?3:1]*(Key==TEXT("bubble0")?.15f:Note?.56f:.29f));
    else {
        auto* Source=UGameplayStatics::SpawnSoundAtLocation(this,Wave,At,FRotator::ZeroRotator,V[0]*V[1]*(Key==TEXT("gear0")?.15f:.42f),FMath::FRandRange(.966f,1.034f));
        if(Source){
            FSoundAttenuationSettings Falloff;
            Falloff.AttenuationShapeExtents=FVector(500,0,0);
            Falloff.FalloffDistance=3100;
            Source->AdjustAttenuation(Falloff);
        }
    }
}
void F48Shell::Departure(float Dt,float Speed)
{
    if(W->Paused || Open())return;
    W->Panel->Feed.Update(*W,Dt);
    if(IsValid(W->TitleAudio))W->TitleAudio->SetPaused(W->Map || W->Story.Radio);
    if(W->Map || W->Story.Radio)return;
    const bool Clear=!W->Story.Line && !W->Story.Locked();
    if(AwaitDeparture && Clear && W->Story.Events.Contains(TEXT("mission_received"))){
        if(Speed>12.f || MoveDelay>0)MoveDelay+=Dt;
        if(MoveDelay>.55f){
            AwaitDeparture=false;
            TitleAge=0;
            if(auto* Cue=W->Sounds.FindRef(TEXT("Steam")).Get(); Cue && W->GetWorld()->AllowAudioPlayback()){
                W->TitleAudio=UGameplayStatics::SpawnSound2D(W,Cue,Live.Volume[0]*Live.Volume[1]*.82f);
                if(W->TitleAudio)W->TitleAudio->bIsUISound=false;
            }
            UE_LOG(LogTemp,Display,TEXT("P48 departure speed=%.1f sound=%d"),Speed,IsValid(W->TitleAudio));
        }
    }
    if(TitleAge>=0 && TitleAge<5.55f){
        TitleAge+=Dt;
        if(W->Ending.Busy() || W->Survey.Busy()){
            TitleAge=5.56f;
            if(IsValid(W->TitleAudio))W->TitleAudio->FadeOut(.32f,0.f);
        }
    }
}
void AStationWalker::StopTone()
{
    if(Voice)Voice->SetLayers({},0,false,0);
    if(IsValid(Tone))Tone->Stop();
    ReleaseTime=0;
}
void AStationWalker::Mix(float Dt,float Speed)
{
    if(!GetWorld()->AllowAudioPlayback()){PopPending=false;return;}
    PC->SetAudioListenerOverride(nullptr,Foot()+FVector(0,0,135),View->GetComponentRotation());
    if(!Beds.Num()){
        for(const TCHAR* Key:{TEXT("wind"),TEXT("river"),TEXT("reeds"),TEXT("drone")}){
            auto* Wave=LoadObject<USoundWave>(nullptr,*Path(FString(TEXT("Audio/"))+Key,TEXT("SoundWave")));
            Beds.Add(UGameplayStatics::SpawnSound2D(this,Wave,.001f));
        }
    }
    const auto& V=Shell.Live.Volume;
    const bool Singing=Scan && Active() && !Ending.Began && V[0]*V[4]>0;
    if((Singing || PopPending) && !IsValid(Tone)){
        Voice=NewObject<UValleyVoice>(this);
        Tone=UGameplayStatics::CreateSound2D(this,Voice,1.f,1.f,0.f,nullptr,false,false);
        if(Tone){
            Tone->bIsUISound=false;
            Tone->bAllowSpatialization=false;
            Tone->bAutoDestroy=false;
        }
    }
    if(IsValid(Tone)){
        Voice->SetLayers(Field.Mix,Singing?V[0]*V[4]:0,PopPending,V[0]*V[1]);
        if(Singing || PopPending){
            ReleaseTime=PopPending?.55f:.18f;
            if(!Tone->IsPlaying())Tone->Play();
        }else if(Tone->IsPlaying() && (ReleaseTime-=Dt)<=0)Tone->Stop();
    }
    PopPending=false;
    FVector Pos=Foot()/100;
    float Bank=FMath::Abs(Pos.X-(.59*(Pos.Y-122)-3*FMath::Sin(Pos.Y*.12)));
    float River=(1-FMath::SmoothStep(3.f,30.f,Bank))*FMath::SmoothStep(92.f,113.f,float(Pos.Y));
    float Yard=1-FMath::SmoothStep(12.f,37.f,float(FVector::Dist2D(Pos,FVector(108,153,0))));
    float Duck=Failed?34.f*(1-FMath::SmoothStep(.66f,1.94f,Recovery)):
        Story.Locked()?7.f:Singing?2.f+5.f*Strength:0.f;
    if(Ending.Pulse>=0) Duck+=16*(1-FMath::SmoothStep(.2f,4.f,Ending.Pulse));
    if(Ending.Coda>=0){
        Duck+=4.f+26.f*FMath::SmoothStep(FStationFinale::TitleAt-2.f,FStationFinale::TitleAt+4.f,Ending.Coda);
        if(IsValid(FinalScore))FinalScore->SetVolumeMultiplier(V[0]*V[2]);
    }
    float Db[]={-18-(Inside?14:4.2f*Yard),-71+River*56,-22-Yard*22,-24+Yard*5+(Inside?4:0)};
    for(int I=0;I<Beds.Num();I++) if(Beds[I]){
        float TargetVolume=V[0]*V[2]*FMath::Pow(10.f,(Db[I]-Duck)/20);
        // Keep voices picked up by the field recording out of the quiet close-ups.
        if(I==0 && Ending.Began)TargetVolume=0;
        Beds[I]->SetVolumeMultiplier(FMath::FInterpTo(Beds[I]->VolumeMultiplier,TargetVolume,Dt,Duck>0?9:1.45f));
    }
    if(Failed)return;
    if(Ending.Coda<0 && (Creak-=Dt)<=0 && Yard>.45f){
        Sound(TEXT("creak0"),FVector(10400,15200,3200)); Creak=FMath::FRandRange(14.f,31.f);
    }
    if(WasRadio!=Story.Radio){Shell.Cue(TEXT("Select"));WasRadio=Story.Radio;}
    if(Story.Line && Story.Caption!=LastLine){
        LastLine=Story.Caption;
        auto Action=Str(Story.Line,TEXT("animation"));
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
    if(Kind==0 && FMath::RandRange(0,2)!=0)Sound(TEXT("FX_Leaf"),Foot());
    if(Kind!=1 && Kind!=4) Sound(TEXT("gear0"),Foot()+FVector(0,0,100));
}
void F48Shell::Cue(const FString& Name,bool Remote)const
{
    if(!W || !W->GetWorld()->AllowAudioPlayback())return;
    if(auto* Wave=W->Sounds.FindRef(Name).Get()){
        const auto& P=Screen==Page::Options?Pending:Live;
        const float Level=P.Volume[0]*P.Volume[Remote?3:5];
        if(Level>.001f)UGameplayStatics::PlaySound2D(W,Wave,Level*(Remote?.68f:.64f));
    }
}
