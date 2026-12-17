#include "StationMode.h"
#include "Camera/CameraComponent.h"
#include "Components/StaticMeshComponent.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "DrawDebugHelpers.h"
#include "Engine/World.h"
#include "EngineUtils.h"

using namespace StationData;
namespace ParallelRoad {
// Keep the original puzzle and its assets available outside the current route.
constexpr bool CeramicPairs=false;
FVector Surface(AStationWalker* W,FVector Point){
    FHitResult Hit;
    FCollisionQueryParams Q(SCENE_QUERY_STAT(ParallelGround),false,W);
    if(W->GetWorld()->LineTraceSingleByChannel(Hit,Point+FVector(0,0,95),Point-FVector(0,0,260),ECC_Visibility,Q))return Hit.ImpactPoint;
    return Point;
}
const TCHAR* const Bands[]={TEXT("Два удара"),TEXT("Короткая трель"),TEXT("Гул"),TEXT("Звон"),TEXT("Сухой стук"),TEXT("Всплеск"),TEXT("Перекат"),TEXT("Тихий свист")};

}
bool F48Survey::Cleared()const{return W && W->Story.Events.Contains(TEXT("passage_resolved"));}
void F48Survey::Init(AStationWalker* Owner)
{
    W=Owner;
    // Existing map anchors now only mark the two approaches to the yard.
    const auto& Props=W->Scene->GetArrayField(TEXT("props"));
    MainGate=W->Anchor(TEXT("Object_04"),Vector(Props[4]));
    ServiceGate=W->Anchor(TEXT("Object_06"),Vector(Props[6]));
    const auto Data=Read(TEXT("slice_assets.json"));
    for(auto& KV:Data->Values){
        FString K(KV.Key);
        if(K.StartsWith(TEXT("FX_")) && K!=TEXT("FX_Carrier") && K!=TEXT("FX_Grain") && (ParallelRoad::CeramicPairs || (!K.StartsWith(TEXT("FX_Note")) && K!=TEXT("FX_Soil"))))
            W->Sounds.Add(K,LoadObject<USoundWave>(nullptr,*KV.Value->AsString()));
    }
    if(!ParallelRoad::CeramicPairs){WorldState();return;}
    Spot=ParallelRoad::Surface(W,W->Anchor(TEXT("FieldNotes"),W->Goals[2]+FVector(-56,0,0)))+FVector(0,0,2);
    Stand=ParallelRoad::Surface(W,Spot-FVector(75,0,0));
    Close.Eye=Spot+FVector(-34,0,114);Close.Aim=Spot+FVector(0,0,1.5);Close.Fov=74;
    FRandomStream Stream(48940);
    for(int I=0;I<16;I++)Cards.Add(I%8);
    for(int I=15;I>0;I--)Cards.Swap(I,Stream.RandRange(0,I));
    auto Make=[&](const TCHAR* Key,FVector At)->UStaticMeshComponent*{
        auto Path48=Str(Data,Key);
        if(Path48.IsEmpty())return nullptr;
        auto* M=W->Piece(Path48);
        M->SetWorldLocationAndRotation(At,FRotator(0,90,0));M->SetVisibility(false);return M;
    };
    Patch=Make(TEXT("Patch"),Spot);Token=Make(TEXT("Token"),Spot);Glove=Make(TEXT("Glove"),Spot);
    for(int I=0;I<16;I++){
        FVector P=Spot+FVector((1.5-I/4)*16+Stream.FRandRange(-1,1),(I%4-1.5)*18+Stream.FRandRange(-1.3,1.3),0);
        P=ParallelRoad::Surface(W,P)+FVector(0,0,2.4);
        Locations.Add(P);
        auto* C=Make(I%3==0?TEXT("ChipA"):I%3==1?TEXT("ChipB"):TEXT("ChipC"),P);
        if(C)C->SetWorldRotation(FRotator(0,Stream.FRandRange(0,359),0));
        Chips.Add(C);
    }
    WorldState();
}
void F48Survey::WorldState()
{
    bool Done=!ParallelRoad::CeramicPairs || Cleared();
    for(TActorIterator<AActor> I(W->GetWorld());I;++I){
        if(I->ActorHasTag(TEXT("P48Passage"))){
            I->SetActorHiddenInGame(Done);I->SetActorEnableCollision(!Done);
        }
        if(I->ActorHasTag(TEXT("P48After")))I->SetActorHiddenInGame(!Done);
    }
    if(Token)Token->SetVisibility(false);
    if(Glove)Glove->SetVisibility(false);
    if(Patch)Patch->SetVisibility(true);
    for(auto* M:Chips)if(M)M->SetVisibility(!Done);
}
void F48Survey::Reset()
{
    Down=Stroke=Pause=NoticeTime=Strength=Age=0;
    GuideLeft=0;GuideMarked=false;
    Hover=First=Second=LastTouch=-1;Mode=E48Ground::Road;FocusId=0;
    Matched=0;Pairs.Reset();Announced=ParallelRoad::CeramicPairs && W->Story.Events.Contains(TEXT("fence_heard"));Ready=Announced && !Cleared();
    for(int I=0;I<Chips.Num();I++)if(Chips[I])Chips[I]->SetWorldLocation(Locations[I]);
    W->GetMesh()->SetVisibility(true,true);
    W->Shell.Running=false;W->Story.Radio=false;
    WorldState();
}
void F48Survey::Note(const FString& S,float Seconds){Notice=S;NoticeTime=Seconds;}
void F48Survey::Change(E48Ground Next){
    Mode=Next;Age=0;
    UE_LOG(LogTemp,Display,TEXT("P48 ground=%d matched=%d"),int(Mode),Matched);
}
void F48Survey::Trigger(bool FirstTime)
{
    if(!ParallelRoad::CeramicPairs||Busy()||Cleared())return;
    if(W->Story.Mode==TEXT("hud")){
        W->Story.Id.Empty();W->Story.Caption.Empty();W->Story.Mode.Empty();W->Story.Line.Reset();
    }
    W->GetCharacterMovement()->StopMovementImmediately();W->ConsumeMovementInputVector();
    W->Shell.Running=W->Scan=false;
    Announced=Ready=true;
    W->Story.Events.Add(TEXT("fence_heard"));
    W->Story.Seen.Add(TEXT("east_bend_dialogue"));
    W->Spawn=Stand+FVector(0,0,94);
    Far.Eye=W->View->GetComponentLocation();Far.Aim=W->GetActorLocation();
    Far.Fov=W->Perspective?W->View->FieldOfView:FMath::RadiansToDegrees(2.f*FMath::Atan(W->View->OrthoWidth/10000.f));
    PoseStart=W->GetActorLocation();Facing=W->GetActorRotation();
    Hover=First=Second=-1;Stroke=Pause=0;
    Change(E48Ground::Call);
    if(!FirstTime)Age=5.9f;
    else{
        W->Story.History.Add(TEXT("Андрей    Я у прохода. Дальше не пройти."));
        W->Story.History.Add(TEXT("Дозор    Принял. Что у тебя?"));
        W->Story.History.Add(TEXT("Андрей    Керамические метки. Осмотрю."));
        W->Sound(TEXT("static0"),Stand);
    }
    W->Checkpoint();
    NoticeTime=0;
}
void F48Survey::StartPair(int I)
{
    if(Mode!=E48Ground::Search || Stroke>0 || Pause>0 || !Cards.IsValidIndex(I) || IsUp(I))return;
    Stroke=.78f;LastTouch=I;
    if(First<0)First=I;else Second=I;
    W->Sound(TEXT("FX_Soil"),Locations[I]);
}
void F48Survey::Resolve()
{
    if(Second<0)return;
    if(Cards[First]==Cards[Second]){
        Pairs.Add(First);Pairs.Add(Second);Matched++;
        First=Second=-1;W->Sound(TEXT("FX_Match"),Spot);
        if(Matched==8){Change(E48Ground::Contact);W->Sound(TEXT("static0"),Stand);}
    }else Pause=1.1f;
}
void F48Survey::Ground(float Dt)
{
    Age+=Dt;
    auto Key=[&](FKey K){return W->PC->WasInputKeyJustPressed(K);};
    bool Use=Key(W->Shell.Binding(E48Action::Interact))||Key(EKeys::Enter);
    if(Mode==E48Ground::Call){
        float Alpha=FMath::SmoothStep(0.f,1.35f,Age);
        W->SetActorLocationAndRotation(FMath::Lerp(PoseStart,Stand+FVector(0,0,91.9),Alpha),FMath::Lerp(Facing,FRotator::ZeroRotator,Alpha));
        Down=FMath::SmoothStep(4.5f,6.6f,Age);
        if(Age>=8.25f)Change(E48Ground::Search);
    }else if(Mode==E48Ground::Search){
        Hover=-1;
        float X=0,Y=0;int Width,Height;W->PC->GetViewportSize(Width,Height);
        if(W->PC->GetMousePosition(X,Y)){
            double Best=Height*.087;
            for(int I=0;I<Locations.Num();I++){
                FVector2D At;
                if(!W->PC->ProjectWorldLocationToScreen(Locations[I],At))continue;
                double D=(At-FVector2D(X,Y)).Size();
                if(D<Best){Hover=I;Best=D;}
            }
        }
        if(Pause>0){
            Pause-=Dt;
            if(Pause<=0){First=Second=-1;W->Sound(TEXT("FX_Soil"),Spot);}
        }
        if(Stroke>0){
            float Was=Stroke;
            Stroke=FMath::Max(0.f,Stroke-Dt);
            if(Was>.44f && Stroke<=.44f){
                int N=Cards[LastTouch];
                W->Sound(FString::Printf(TEXT("FX_Note%d"),N),Locations[LastTouch]);
                Note(ParallelRoad::Bands[N],1.f);
            }
            if(Stroke<=0)Resolve();
        }
        if(Key(EKeys::RightMouseButton)){
            Hover=First=Second=-1;Stroke=Pause=0;Change(E48Ground::Withdraw);return;
        }
        if(Key(EKeys::LeftMouseButton))StartPair(Hover);
        if(Key(EKeys::Left))FocusId=(FocusId+15)%16;
        if(Key(EKeys::Right))FocusId=(FocusId+1)%16;
        if(Key(EKeys::Down))FocusId=(FocusId+4)%16;
        if(Key(EKeys::Up))FocusId=(FocusId+12)%16;
        if(Use)StartPair(FocusId);
    }else if(Mode==E48Ground::Contact){
        if(Age>.75f && (Use||Key(EKeys::LeftMouseButton))){
            Change(E48Ground::Reveal);W->Sound(TEXT("FX_Soil"),Spot);
        }
    }else if(Mode==E48Ground::Reveal){
        if(Token){
            Token->SetVisibility(true);
            Token->SetWorldLocation(Spot+FVector(0,0,5+21*FMath::SmoothStep(.2f,1.7f,Age)));
            Token->SetWorldRotation(FRotator(0,90+38*FMath::Sin(Age*.68f),0));
        }
        if(Age>3.1f){
            W->Story.Events.Add(TEXT("passage_resolved"));
            W->Story.History.Add(TEXT("Андрей    Проход свободен. Продолжаю движение."));
            W->Sound(TEXT("static0"),Stand);W->Stage=3;WorldState();Change(E48Ground::Rise);
        }
    }else{
        bool Cancel=Mode==E48Ground::Withdraw;
        Down=1-FMath::SmoothStep(.38f,2.04f,Age);
        if(Age>2.42f){
            Change(E48Ground::Road);W->GetMesh()->SetVisibility(true,true);
            W->CameraPos=W->GetActorLocation()-FRotator(-43,-21,0).Vector()*(W->Perspective?W->Distance:5000);
            W->View->SetWorldRotation(FRotator(-43,-21,0));
            W->CameraTick(0);W->Tool=1;W->HasPointer=false;W->GetCharacterMovement()->StopMovementImmediately();
            if(!Cancel){W->Spawn=W->GetActorLocation();W->Checkpoint();Note(TEXT("Проход свободен. Продолжаю движение."));}
            else Note(TEXT("Метки остались на месте. Осмотр можно продолжить."),2);
        }
    }
    for(int I=0;I<Chips.Num();I++)if(Chips[I]){
        float Lift=IsUp(I)?(I==LastTouch?FMath::SmoothStep(.24f,.52f,.78f-Stroke):1.f):0.f;
        FVector GoalPos=Locations[I]+FVector(0,0,4.2*Lift);
        if(Mode==E48Ground::Reveal)GoalPos+=(Locations[I]-Spot)*FMath::SmoothStep(0.f,1.95f,Age)*.84f;
        Chips[I]->SetWorldLocation(FMath::VInterpTo(Chips[I]->GetComponentLocation(),GoalPos,Dt,13));
    }
    if(Glove){
        bool Visible=Stroke>0 && LastTouch>=0;
        Glove->SetVisibility(Visible);
        if(Visible){
            float A=FMath::Sin(PI*Stroke/.78f);
            Glove->SetWorldLocation(Locations[LastTouch]+FVector(-61*(1-A)-12,45*(1-A)+6,16-8*A));
            Glove->SetWorldRotation(FRotator(-13+10*A,63+9*A,-7));
        }
    }
}
void F48Survey::Camera(float Dt)
{
    if(!Busy())return;
    float T=Mode==E48Ground::Call?FMath::SmoothStep(4.25f,8.2f,Age):
        (Mode==E48Ground::Rise||Mode==E48Ground::Withdraw)?1-FMath::SmoothStep(0.f,2.4f,Age):1;
    auto* C=W->View.Get();
    if(T<.0001f)return;
    auto Aim=FMath::Lerp(Far.Aim,Close.Aim,T);
    float Angle=FMath::Lerp(Far.Fov,Close.Fov,T);
    const double Width=FMath::Lerp(FVector::Distance(Far.Eye,Far.Aim)*FMath::Tan(FMath::DegreesToRadians(.5*Far.Fov)),
        FVector::Distance(Close.Eye,Close.Aim)*FMath::Tan(FMath::DegreesToRadians(.5*Close.Fov)),T);
    auto R=FMath::Lerp((Far.Aim-Far.Eye).Rotation(),(Close.Aim-Close.Eye).Rotation(),T);
    C->SetProjectionMode(ECameraProjectionMode::Perspective);C->SetFieldOfView(Angle);
    C->SetWorldLocationAndRotation(Aim-R.Vector()*Width/FMath::Tan(FMath::DegreesToRadians(.5*Angle)),R);
    W->GetMesh()->SetVisibility(T<.62f,true);
}
void F48Survey::Tick(float Dt)
{
    NoticeTime=FMath::Max(0.f,NoticeTime-Dt);
    if(Busy()){Ground(Dt);return;}
    if(!W->Story.Events.Contains(TEXT("mission_received"))||W->Story.Done())return;
    FVector Pos=W->Foot();
    if(Pos.Z<-240 && !W->Failed){W->Hit();return;}
    if(W->Ending.Began){
        auto& End=W->Ending;
        Target=End.Origin+FVector(-130,0,0);
        if(End.State==EStationPhase::InteriorInspection&&W->Inside){
            float Best=1.e6f;
            for(const auto& KV:End.Views)if(KV.Value.Interior&&!KV.Value.Complete(End.Seen)){
                float D=FVector::Dist2D(Pos,KV.Value.Center);
                if(D<Best){Target=KV.Value.Center;Best=D;}
            }
        }
        Distance=FVector::Dist2D(Pos,Target);
        return;
    }
    if(!W->Active())return;
    HintAge+=Dt;
    // The guide belongs to the HUD only. No input, reading or flag gates progress.
    const bool Opening=W->Stage<2 && (W->Stage==1 || W->Story.Seen.Contains(TEXT("mine_warning")));
    if(Opening && GuideLeft<=0 && !W->Story.Seen.Contains(TEXT("field_guide"))){
        GuideLeft=GuideDuration;
        GuideMarked=false;
    }
    if(GuideLeft>0 && !(W->Shell.TitleAge>=0 && W->Shell.TitleAge<5.24f)){
        GuideLeft=FMath::Max(0.f,GuideLeft-Dt);
        if(GuideLeft<=0){
            W->Story.Seen.Add(TEXT("field_guide"));
            W->SavedStory.Seen.Add(TEXT("field_guide"));
        }
    }
    if(W->Stage>=3)GuideLeft=0;
    Walked|=W->GetVelocity().Size2D()>12;
    W->Field.Sample(*W);
    Strength=W->Strength=W->Field.Mix.Peak();
    if(!W->Immune && !W->Field.Contact.IsNone()){W->Hit();return;}

    // Stages now only advance story cues and autosaves. A player can miss
    // any number of landmarks and still arrive at either gate.
    auto Near=[&](int I,float Range){return FVector::Dist2D(Pos,W->Goals[I])<Range;};
    const bool Front=FVector::Dist2D(Pos,MainGate)<1150;
    const bool Back=FVector::Dist2D(Pos,ServiceGate)<1150;
    const bool InYard=Pos.Y>=13100 && Pos.Y<=17100 && Pos.X>=8850 && Pos.X<=12350;
    int Reached=0;
    if(Front || Back || InYard)Reached=6;
    else if(Near(4,850))Reached=5;
    else if(Near(3,700))Reached=4;
    else if(Pos.X>W->Goals[2].X+60 && Near(2,740))Reached=3;
    else if(Near(1,640))Reached=2;
    else if(Near(0,480))Reached=1;
    if(Reached>W->Stage){
        W->Stage=Reached;
        if(Reached>=3)W->Story.Events.Add(TEXT("passage_resolved"));
    }
    if(W->Saved48.Stage<W->Stage && W->GetCharacterMovement()->IsMovingOnGround() &&
       W->Field.CanSave(FVector2D(Pos))){
        W->Spawn=W->GetActorLocation();
        W->Checkpoint();
    }

    Target=W->Goals[6];
    if(W->Stage==6){
        const bool Yard=W->Story.Events.Contains(TEXT("yard_reached"));
        const bool Service=FVector::DistSquared2D(Pos,ServiceGate)<FVector::DistSquared2D(Pos,MainGate);
        Target=Yard?W->Anchor(TEXT("operator"),W->Goals[6]):(Service?ServiceGate:MainGate);
    }
    Distance=FVector::Dist2D(Pos,Target);
}
FString F48Survey::Goal()const
{
    if(Busy())return Mode==E48Ground::Search?FString::Printf(TEXT("Керамические метки    %d / 8"),Matched):TEXT("Старый штакетник");
    if(W->Story.Id==TEXT("van"))return TEXT("У машины");
    if(!W->Story.Events.Contains(TEXT("mission_received")))return TEXT("Принять вызов Дозора");
    if(W->Stage==6 && W->Story.Events.Contains(TEXT("yard_reached")))return TEXT("Поговорить с оператором");
    return TEXT("Добраться до насосной");
}
FString F48Survey::Hint()const
{
    const auto& S=W->Shell;
    auto Use=S.KeyName(E48Action::Interact);
    if(Mode==E48Ground::Call){
        if(Age<2.8f)return TEXT("Я у прохода. Дальше не пройти.");
        if(Age<5.4f)return TEXT("Принял. Что у тебя?");
        return TEXT("Керамические метки. Осмотрю.");
    }
    if(Mode==E48Ground::Search){
        if(Pause>0)return TEXT("Разные знаки. Запомните их места.");
        if(NoticeTime>0 && S.Live.Signal)return Notice;
        return TEXT("ЛКМ   Найти пары по звуку и знаку      /      ПКМ   Отойти");
    }
    if(Mode==E48Ground::Contact)return TEXT("Есть контакт.     ")+Use+TEXT("   Поднять номерок");
    if(Mode==E48Ground::Reveal)return TEXT("Номер второй бригады. Значит, они здесь были.");
    if(Mode==E48Ground::Rise)return TEXT("Проход свободен. Продолжаю движение.");
    if(Mode==E48Ground::Withdraw)return TEXT("Вернусь чуть позже.");
    if(NoticeTime>0)return Notice;
    if(W->Stage==2 && Announced && Distance<340)return Use+TEXT("    Продолжить осмотр у забора");
    if(W->Stage==6 && !W->Ending.Began){
        if(W->Story.Events.Contains(TEXT("yard_reached")))return Distance<325 ? Use+TEXT("    Поговорить с оператором"):TEXT("Оператор сидит на скамейке у велосипеда.");
    }
    if(!Walked && HintAge<25)return S.Legend()+TEXT("    Движение       Мышь    Поворот       Колесо    Масштаб");
    if(!UsedMap && HintAge<17)return S.KeyName(E48Action::Map)+TEXT("    Схема местности       ")+S.KeyName(E48Action::Radio)+TEXT("    Журнал связи");
    if(W->Tool==2||W->Tool==3)return TEXT("ЛКМ    Поставить флажок       X    Убрать");
    return {};
}
