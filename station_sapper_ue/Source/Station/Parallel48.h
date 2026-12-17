#pragma once
#include "CoreMinimal.h"
#include "InputCoreTypes.h"
#include "Finale.h"

class AStationWalker;
class UStationPanel;

// View state and persistent preferences live separately from mission progress.
enum class E48Page : uint8 { Play, Main, Pause, Options, Controls, About, Confirm, Loading, Failure, Finish, Video };
enum class E48Action : uint8 { Forward, Backward, Left, Right, Interact, Radio, Map, Scanner, Lamp, Run, Count };
struct F48Preferences
{
    F48Preferences();
    float Volume[6]={.85f,.85f,.85f,.85f,.65f,.78f};
    float Sensitivity=1, TextScale=1;
    bool Invert=false, Subtitles=true, Solid=false, Signal=true, Calm=false, ToggleRun=false, ShowKeys=true;
    FKey Keys[int(E48Action::Count)];
    FIntPoint Resolution=FIntPoint(1920,1080);
    int Window=1, Limit=60, Quality=2, Shadows=2, Textures=2, Effects=2;
    float Scale=100;
    bool VSync=false;
    void Load();
    void Store() const;
    void ApplyGraphics(bool ResolutionChanged) const;
};
// Presentation-only state. Gameplay owns dialogue, choices, timing and input.
struct F48Utterance
{
    FString Speaker,Sentence;
    bool Remote=false;
};
struct F48Dialogue
{
    static constexpr float Left=300,Width=1320,Bottom=1026;
    F48Utterance Line;
    TArray<FString> Replies;
    float Fade=0;
    int Focus=0;
    FVector2D Pointer=FVector2D(-1,-1);
    float Step(float Scale)const{return 54.f*FMath::Max(1.f,Scale);}
    float ReplyTop(float Scale)const{return Bottom-22-Replies.Num()*Step(Scale);}
    int Hit(FVector2D Position,float Scale)const;
    void Input(AStationWalker& Actor);
};
struct F48Feed
{
    F48Dialogue Dialogue;
    TArray<F48Utterance> Lines;
    FString Signature,LastRadio,Objective;
    float Age=0,Out=0,GoalAge=0;
    int Burst=0;
    FVector2D Head=FVector2D(-1,-1);
    void Update(AStationWalker& Actor,float Dt);
};
struct F48Receiver
{
    static constexpr int Left=1352,Top=556,Width=506,Height=463;
    static constexpr int Origin=277,Pitch=36,Axis=232,Stride=42;
    static constexpr int AcceptY=398;
};
struct F48Entry
{
    FString Id,Label,Value;
    float X=0,Y=0,W=0,H=0;
    int Index=0;
    bool Adjustable=false;
    F48Entry(FString A,FString B,FString C,float InX,float InY,float InW,float InH,int I,bool CanEdit)
        :Id(MoveTemp(A)),Label(MoveTemp(B)),Value(MoveTemp(C)),X(InX),Y(InY),W(InW),H(InH),Index(I),Adjustable(CanEdit){}
};
struct F48Shell
{
    using Page=E48Page;
    AStationWalker* W=nullptr;
    Page Screen=Page::Play,Parent=Page::Main,BeforeConfirm=Page::Main;
    F48Preferences Live,Pending;
    TArray<F48Entry> Rows;
    int Focus=0,Tab=0,Rebind=-1,HoldRow=-1;
    bool HasSave=false,InFront=false,Returning=false,PlayTest=false,Running=false,InTransit=false;
    double Born=0,Deadline=0,MessageEnd=0;
    float Elapsed=0,FinishAge=0,TravelDelay=0;
    float TitleAge=-1,MoveDelay=0;
    bool AwaitDeparture=false;
    void Cue(const FString& Name,bool Remote=false)const;
    void Departure(float Dt,float Speed);
    double FocusAt=0;
    int PreviousFocus=-1;
    FString Decision,Status,Travel,Question;
    FVector2D LastMouse=FVector2D(-50,-50);
    void Setup(AStationWalker* Owner);
    void MainMenu();
    void ScreenTo(Page Next,int Select=0);
    void Build();
    void Ask(const FString& What,const FString& Line);
    void Perform(const FString& Id);
    void Adjust(int Amount);
    void AcceptSettings();
    void RevertVideo();
    bool Key(FKey K);
    bool Mouse(FVector2D At,bool Press,bool Release);
    void Update(float Dt);
    void Frame(float Dt);
    void Message(FString Value);
    bool Open()const{return Screen!=Page::Play;}
    bool Consumes()const{return Open()||InTransit;}
    FKey Binding(E48Action Action)const{return Live.Keys[int(Action)];}
    FString KeyName(E48Action Action) const;
    FString Legend()const;
    void StartTravel(const FString& Mode);
};

enum class E48Ground : uint8 { Road, Call, Search, Contact, Reveal, Rise, Withdraw };
struct F48Survey
{
    AStationWalker* W=nullptr;
    E48Ground Mode=E48Ground::Road;
    float Age=0,Down=0,Stroke=0,Pause=0,NoticeTime=0,Strength=0,PieceTime=0;
    float HintAge=0,Distance=0,RestoreDelay=0;
    static constexpr float GuideDuration=19.f;
    float GuideLeft=0;
    bool GuideMarked=false;
    int Hover=-1,First=-1,Second=-1,Matched=0,LastTouch=-1,FocusId=0;
    bool Ready=false,Remembered=false,Announced=false,Walked=false,UsedMap=false,Spoken=false;
    FVector Spot=FVector::ZeroVector,Stand=FVector::ZeroVector,Target=FVector::ZeroVector;
    FVector PoseStart=FVector::ZeroVector;
    FRotator Facing=FRotator::ZeroRotator;
    FStationShot Far,Close;
    FString Notice;
    TArray<int> Cards;
    TSet<int> Pairs;
    TArray<FVector> Locations;
    FVector MainGate=FVector::ZeroVector,ServiceGate=FVector::ZeroVector;
    TArray<class UStaticMeshComponent*> Chips;
    class UStaticMeshComponent* Patch=nullptr;
    class UStaticMeshComponent* Token=nullptr;
    class UStaticMeshComponent* Glove=nullptr;
    void Init(AStationWalker* Owner);
    void Tick(float Dt);
    void Ground(float Dt);
    void Trigger(bool FirstTime);
    void StartPair(int I);
    void Resolve();
    void Change(E48Ground Next);
    void Reset();
    void WorldState();
    void Camera(float Dt);
    void Note(const FString& S,float Seconds=4);
    FString Goal() const;
    FString Hint() const;
    bool Busy()const{return Mode!=E48Ground::Road;}
    bool IsUp(int I)const{return I==First||I==Second||Pairs.Contains(I);}
    bool Cleared() const;
};
struct F48Snapshot
{
    int Stage=0,Tool=1;
    EStationPhase Phase=EStationPhase::Approach;
    TSet<FString> Examined;
    float Door=0,Cut=-1;
    bool Ready=false;
};
struct F48Test
{
    uint32 Checks=0;
    int PauseFrames=0;
    float FrozenDoor=0, FrozenAge=0;
    int Step=0,Frame=0,Sub=0,Variant=0,Next=0,Stuck=0;
    float Time=0,Wait=0,Previous=0,PausedAt=0;
    double Stamp=0;
    int Film=-1,StationFrames=0,LineFrame=0;
    FString CaptureLine;
    bool RouteCaptured=false;
    FString CleanNext;
    TArray<FVector> Points;
    FString Test;
    void Run(AStationWalker* W,float Dt);
};
