#pragma once
#include "Data.h"

struct FStationStory
{
    StationData::Object Script, Line;
    TSet<FString> Events, Seen;
    TArray<FString> History;
    FString Id, Mode, Caption;
    int Index=0;
    float Time=0;
    bool Radio=false, Puzzle=false;
    float Bands[3]={1.4f,1.2f,-.5f};
    float Score() const;
    bool Start(FString Key);
    void Enter(int N);
    void Advance(int Choice=-1);
    void Update(float Delta,FVector Foot,int Stage,bool AtYard,bool EastOpen);
    bool Locked() const { return Radio || Mode==TEXT("talk") || Id==TEXT("report") || Done(); }
    bool Done() const { return Events.Contains(TEXT("station_incident_reported")) && Events.Contains(TEXT("door_learned")) && Events.Contains(TEXT("yard_reached")); }
};
