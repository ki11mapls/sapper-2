#include "Story.h"
using namespace StationData;

float FStationStory::Score() const
{
    // Orthogonality of the three sine bands reduces the sampled RMS to a norm.
    float Error=Bands[0]*Bands[0]+FMath::Square(Bands[1]-3)+FMath::Square(Bands[2]+2);
    return 100*FMath::Max(0.f,1.f-FMath::Sqrt(Error/13));
}
bool FStationStory::Start(FString Key)
{
    if (!Id.IsEmpty() || Seen.Contains(Key)) return false;
    Id=Key;
    Seen.Add(Id);
    Mode=Script->GetObjectField(TEXT("dialogues"))->GetObjectField(Id)->GetStringField(TEXT("mode"));
    Enter(0);
    return true;
}
void FStationStory::Enter(int N)
{
    Object D=Script->GetObjectField(TEXT("dialogues"))->GetObjectField(Id);
    auto& Lines=D->GetArrayField(TEXT("lines"));
    if(!Lines.IsValidIndex(N))
    {
        Events.Add(Str(D,TEXT("event")));
        FString Old=Id;
        Id.Empty();
        Caption.Empty();
        Mode.Empty();
        Line.Reset();
        Radio=false;
        if(Old==TEXT("van")) Start(TEXT("call"));
        if(Old==TEXT("operator") && Events.Contains(TEXT("door_learned"))) Start(TEXT("report"));
        return;
    }
    Index=N;
    Line=Lines[N]->AsObject();
    Events.Add(Str(Line,TEXT("event")));
    if(Line->HasField(TEXT("mode"))) Mode=Str(Line,TEXT("mode"));
    Puzzle=Line->HasField(TEXT("puzzle"));
    FString Body=Str(Line,TEXT("text"));
    if(Id==TEXT("operator") && Events.Contains(TEXT("service")) && Str(Line,TEXT("animation"))==TEXT("road"))
        Body=Str(Line,TEXT("who"))==TEXT("hero")?TEXT("Тут, оказывается, дорога до самых ворот. А я через холм."):TEXT("Так ты же у дороги был! Я сюда на велосипеде езжу!");
    Caption=Str(Script->GetObjectField(TEXT("characters")),*Str(Line,TEXT("who")))+TEXT("    ")+Body;
    if(Mode==TEXT("radio") || Mode==TEXT("hud")) History.Add(Caption);
    Time=FMath::Max(2.35f,.55f+Body.Len()/14.f);
    if(Line->HasField(TEXT("delay"))) Time+=Line->GetNumberField(TEXT("delay"));
    if(Line->HasField(TEXT("choices")))
    {
        int I=0;
        for(auto C:Line->GetArrayField(TEXT("choices")))
        {
            FString Label=Mode==TEXT("hud")?FString(TEXT("UIO")).Mid(I,1):FString::FromInt(I+1);
            Caption+=FString::Printf(TEXT("\n%s    %s"),*Label,*Str(C->AsObject(),TEXT("text")));
            I++;
        }
    }
}
void FStationStory::Advance(int Choice)
{
    if(!Line || (Mode==TEXT("radio") && !Radio)) return;
    if(Puzzle)
    {
        if(Score()<85) return;
        Events.Add(TEXT("signal_restored"));
    }
    Object Source=Line;
    if(Line->HasField(TEXT("choices")))
    {
        auto& A=Line->GetArrayField(TEXT("choices"));
        if(!A.IsValidIndex(Choice)) return;
        Source=A[Choice]->AsObject();
        if(Mode==TEXT("radio") || Mode==TEXT("hud")) History.Add(TEXT("Герой    ")+Str(Source,TEXT("text")));
        Events.Add(Str(Source,TEXT("event")));
    }
    else if(Choice>=0) return;
    Enter(Source->HasField(TEXT("next"))?int(Source->GetNumberField(TEXT("next"))):Index+1);
}
void FStationStory::Update(float Delta,FVector P,int Stage,bool AtYard,bool EastOpen)
{
    if(Line && !Radio && (Mode==TEXT("hud") || Mode==TEXT("bark")) && (Time-=Delta)<=0) Advance();
    if(!Events.Contains(TEXT("mission_received")) || Done()) return;
    auto Near=[P](double X,double Y,double R){ return FVector2D(P.X-X*100,P.Y-Y*100).Size()<100*R; };
    if(Mode==TEXT("hud") && Id!=TEXT("report")){
        const int Limit=Id==TEXT("mine_warning")?2:Id==TEXT("tea")?3:Id.StartsWith(TEXT("east"))?4:Id==TEXT("middle_ascent_dialogue")?5:Id==TEXT("station_visible")?6:8;
        if(Stage>=Limit){Id.Empty(); Mode.Empty(); Line.Reset(); Caption.Empty();}
    }
    if(AtYard && !Events.Contains(TEXT("yard_reached"))){
        Events.Add(TEXT("yard_reached"));
        if(Mode==TEXT("hud")){Id.Empty(); Mode.Empty(); Line.Reset(); Caption.Empty();}
    }
    if(Events.Contains(TEXT("yard_reached")))
    {
        if(Near(95.93,144.14,6)) Start(TEXT("hello"));
    }
    else if(Near(88.5,143.5,12)||Near(123.5,141,12)) Start(TEXT("yard_approach"));
    else if(Stage<6 && Near(102,94,13)) Start(TEXT("station_visible"));
    else if(Stage<5 && Near(79,79,11)) Start(TEXT("middle_ascent_dialogue"));
    else if(Stage<4 && Near(55,94,12)) Start(EastOpen?TEXT("east_clear"):TEXT("east_bend_dialogue"));
    else if(Stage<3 && Near(42,45,8)) Start(TEXT("tea"));
    else if(Stage<2 && (Near(24,32,4.2)||Near(28.6,37,4.2)||Near(32,31,4.2))) Start(TEXT("mine_warning"));
}
