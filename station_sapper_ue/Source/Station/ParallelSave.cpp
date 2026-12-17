#include "StationMode.h"
#include "Kismet/GameplayStatics.h"
#include "Misc/Crc.h"
#include "Engine/World.h"

namespace ParallelSave {
using namespace StationData;
constexpr int Version=3;
template<class Collection> TArray<Value> Strings(const Collection& Source)
{
    TArray<Value> Out;
    for(const FString& S:Source)Out.Add(MakeShared<FJsonValueString>(S));
    return Out;
}
template<class Collection> bool ReadStrings(Object D,const TCHAR* Key,Collection& To)
{
    const TArray<Value>* A=nullptr;
    if(!D->TryGetArrayField(Key,A) || A->Num()>1024)return false;
    for(auto X:*A){
        FString S;
        if(!X->TryGetString(S)||S.Len()>2000)return false;
        To.Add(S);
    }
    return true;
}
bool ReadNumber(Object D,const TCHAR* Key,int& To,int Lo,int Hi){
    double F=0;
    if(!D->TryGetNumberField(Key,F) || !FMath::IsFinite(F) || F<Lo || F>Hi || F!=int(F))return false;
    To=int(F);return true;
}
bool Good(FVector V){return !V.ContainsNaN() && V.X>=-200 && V.X<14400 && V.Y>=-200 && V.Y<20500 && V.Z>=-500 && V.Z<4100;}
}
FString AStationWalker::Slot48() const
{
#if !UE_BUILD_SHIPPING
    if(Playback.Test==TEXT("Coda"))return TEXT("Parallel48_DoorTest_v3");
#endif
    if(!Playback.Test.IsEmpty() || Shell.PlayTest)return TEXT("Parallel48_Automation_v3");
    if(GetWorld()->WorldType==EWorldType::PIE)return TEXT("Parallel48_Editor_v3");
    return TEXT("Parallel48_Valley_v3");
}
void AStationWalker::Save48()
{
    using namespace ParallelSave;
    if(!Saved48.Ready||Shell.InFront||SavedStory.Done()||Shell.PlayTest)return;
    auto D=MakeShared<FJsonObject>();
    D->SetNumberField(TEXT("version"),Version);D->SetNumberField(TEXT("stage"),Saved48.Stage);
    D->SetNumberField(TEXT("phase"),int(Saved48.Phase));
    D->SetNumberField(TEXT("door"),Saved48.Door>=1?1:0);
    D->SetNumberField(TEXT("kit"),Saved48.Cut>=0?1:0);
    D->SetNumberField(TEXT("tool"),Saved48.Tool);
    D->SetStringField(TEXT("spawn"),Spawn.ToString());
    D->SetArrayField(TEXT("events"),Strings(SavedStory.Events));
    D->SetArrayField(TEXT("seen"),Strings(SavedStory.Seen));
    D->SetArrayField(TEXT("history"),Strings(SavedStory.History));
    D->SetArrayField(TEXT("examined"),Strings(Saved48.Examined));
    D->SetNumberField(TEXT("elapsed"),FMath::Clamp(int(Shell.Elapsed),0,10000000));
    TArray<Value> Flags48;
    for(int I=0;I<FMath::Min(128,SavedTypes.Num());I++)
        Flags48.Add(MakeShared<FJsonValueString>(FString::FromInt(SavedTypes[I])+TEXT(":")+SavedPos[I].ToString()));
    // Preserve the v3 schema for readers that still expect this retired field.
    D->SetArrayField(TEXT("cleared"),TArray<Value>{});
    D->SetArrayField(TEXT("flags"),Flags48);
    FString S;
    if(!FJsonSerializer::Serialize(D,TJsonWriterFactory<>::Create(&S)))return;
    TArray<uint8> Bytes;
    FTCHARToUTF8 Utf8(*S);
    Bytes.Append(reinterpret_cast<const uint8*>(Utf8.Get()),Utf8.Length());
    uint32 Check=FCrc::MemCrc32(Bytes.GetData(),Bytes.Num());
    Bytes.Append(reinterpret_cast<const uint8*>(&Check),sizeof(Check));
    Shell.HasSave=UGameplayStatics::SaveDataToSlot(Bytes,Slot48(),0);
    if(!Shell.HasSave)Shell.Message(TEXT("Не удалось записать контрольную точку на диск."));
    UE_LOG(LogTemp,Display,TEXT("P48 save=%d stage=%d phase=%d bytes=%d"),Shell.HasSave,Stage,int(Saved48.Phase),Bytes.Num());
}
bool AStationWalker::Load48(bool ApplyNow)
{
    using namespace ParallelSave;
    TArray<uint8> Bytes;
    if(Shell.PlayTest||!UGameplayStatics::DoesSaveGameExist(Slot48(),0)||!UGameplayStatics::LoadDataFromSlot(Bytes,Slot48(),0))return false;
    int N=Bytes.Num()-4;
    if(N<30||N>384*1024)return false;
    uint32 Check=0;
    FMemory::Memcpy(&Check,Bytes.GetData()+N,sizeof(Check));
    if(Check!=FCrc::MemCrc32(Bytes.GetData(),N))return false;
    Bytes[N]=0;
    FString S(UTF8_TO_TCHAR(reinterpret_cast<const ANSICHAR*>(Bytes.GetData())));
    Object D;
    if(!FJsonSerializer::Deserialize(TJsonReaderFactory<>::Create(S),D)||!D)return false;
    F48Snapshot Snapshot;
    int V=0,StateIndex=0,Door=0,Kit=0,Elapsed=0;
    if(!ReadNumber(D,TEXT("version"),V,Version,Version)||!ReadNumber(D,TEXT("stage"),Snapshot.Stage,0,6)||
       !ReadNumber(D,TEXT("phase"),StateIndex,0,int(EStationPhase::InteriorInspection))||
       !ReadNumber(D,TEXT("door"),Door,0,1)||!ReadNumber(D,TEXT("kit"),Kit,0,1)||!ReadNumber(D,TEXT("elapsed"),Elapsed,0,10000000))return false;
    // Old checkpoints may have selected the removed fourth tool.
    ReadNumber(D,TEXT("tool"),Snapshot.Tool,1,3);
    Snapshot.Phase=EStationPhase(StateIndex);Snapshot.Door=Door;Snapshot.Cut=Kit?2.f:-1.f;
    FStationStory Next;Next.Script=Story.Script;
    TArray<FString> SavedFlags;
    if(!ReadStrings(D,TEXT("events"),Next.Events)||!ReadStrings(D,TEXT("seen"),Next.Seen)||
       !ReadStrings(D,TEXT("history"),Next.History)||!ReadStrings(D,TEXT("examined"),Snapshot.Examined)||
       !ReadStrings(D,TEXT("flags"),SavedFlags)||Next.Done())return false;
    FVector Here;
    if(!Here.InitFromString(Str(D,TEXT("spawn")))||!Good(Here))return false;
    if(Snapshot.Stage>0 && !Next.Events.Contains(TEXT("mission_received")))return false;
    if(Snapshot.Stage>=3 && !Next.Events.Contains(TEXT("passage_resolved")))return false;
    if(StateIndex>0 && !Next.Events.Contains(TEXT("station_incident_reported")))return false;
    if((Snapshot.Phase==EStationPhase::InteriorInspection)!=(Door==1))return false;
    TArray<FVector> Locations;
    TArray<int> Types;
    for(const FString& F:SavedFlags){
        FString Type,Pos;FVector At;
        if(!F.Split(TEXT(":"),&Type,&Pos)||!At.InitFromString(Pos)||!Good(At)||(Type!=TEXT("2")&&Type!=TEXT("3")))return false;
        Locations.Add(At);Types.Add(FCString::Atoi(*Type));
    }
    if(!ApplyNow)return true;
    if(!Next.Events.Contains(TEXT("mission_received"))){
        Next=FStationStory();Next.Script=Story.Script;Next.Start(TEXT("van"));
    }else{
        Next.Bands[0]=0;Next.Bands[1]=3;Next.Bands[2]=-2;
        if(!Next.Events.Contains(TEXT("yard_reached")))Next.Seen.Remove(TEXT("hello"));
    }
    // Checkpoints from the previous chapter ending may be on the far side of the door.
    if(Snapshot.Phase>=EStationPhase::ThreatDiscovered){
        Here=Ending.Origin+FVector(-205,0,96);
        Snapshot.Phase=EStationPhase::Approach;
        Snapshot.Door=0;Snapshot.Cut=-1;Snapshot.Examined.Reset();
        Next.Events.Remove(TEXT("hall_reported"));Next.Seen.Remove(TEXT("hall_report"));
    }
    Spawn=Here;SavedStory=MoveTemp(Next);
    SavedTypes=MoveTemp(Types);SavedPos=MoveTemp(Locations);Saved48=MoveTemp(Snapshot);Saved48.Ready=true;
    Shell.Elapsed=Elapsed;Retry();return true;
}
