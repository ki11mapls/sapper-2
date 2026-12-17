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
    bool HasChoices() const { return Line && Line->HasField(TEXT("choices")); }
    bool FullDialogue() const {
        return Line && (Mode==TEXT("talk") || Mode==TEXT("radio") || Id==TEXT("call") ||
            Id==TEXT("report") || Id==TEXT("hall_report") || HasChoices());
    }
    bool Locked() const { return Radio || FullDialogue() || Done(); }
    bool Done() const { return Events.Contains(TEXT("chapter_closed")) || Events.Contains(TEXT("hall_reported")); }
};
