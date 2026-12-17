#include "StationMode.h"
#include "Components/StaticMeshComponent.h"
#include "Components/AudioComponent.h"
#include "Engine/World.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "InputKeyEventArgs.h"
#include "Kismet/GameplayStatics.h"
#include "UnrealClient.h"
#include "AudioMixerBlueprintLibrary.h"
#include "Camera/CameraComponent.h"

#if !UE_BUILD_SHIPPING
namespace ParallelTest {
void Stop(AStationWalker* W)
{
    // Test launches own the game process, never the interactive editor.
    if(!GIsEditor && W->GetWorld()->WorldType==EWorldType::Game)
        FPlatformMisc::RequestExit(false);
}
void Shot(const TCHAR* Id)
{
    if(!FParse::Param(FCommandLine::Get(),TEXT("nullrhi")))
        FScreenshotRequest::RequestScreenshot(FString(TEXT("P48_"))+Id+TEXT(".png"),true,false);
}
void Key(AStationWalker* W,FKey K,bool Down)
{
    W->PC->InputKey(FInputKeyEventArgs(nullptr,INPUTDEVICEID_NONE,K,Down?IE_Pressed:IE_Released,FPlatformTime::Cycles64()));
}
bool Passed(AStationWalker* W)
{
    const auto& Events=W->Story.Events;
    return W->Story.Done() && W->Stage==6 && W->Survey.Cleared() && !W->Survey.Busy() && W->Survey.Chips.IsEmpty() &&
        Events.Contains(TEXT("signal_restored")) && Events.Contains(TEXT("yard_reached")) &&
        (Events.Contains(TEXT("service"))==FParse::Param(FCommandLine::Get(),TEXT("ServiceGate"))) && W->Story.Seen.Contains(TEXT("operator")) && W->Ending.Seen.Contains(TEXT("Find")) && W->Ending.Open==0 && !W->Inside && !W->Failed;
}
void Result(AStationWalker* W)
{
    UE_LOG(LogTemp,Display,TEXT("ROUTE done=%d stage=%d step=%d failed=%d position=%s dialogue=%s matched=%d ground=%d service=%d finale=%d examined=%d time=%.2f"),
        int(Passed(W)),W->Stage,W->Playback.Next,int(W->Failed),*W->Foot().ToString(),*W->Story.Id,W->Survey.Matched,int(W->Survey.Mode),
        int(W->Story.Events.Contains(TEXT("service"))),int(W->Ending.State),W->Ending.Examined(),W->Shell.Elapsed);
    Stop(W);
}
}
#endif

// The same traversal is used by -StationRoute and by the menu-to-results smoke test.
// -ParallelTest=Yard isolates the last approach. Both routes walk through the gate normally.
void AStationWalker::RouteTest()
{
#if !UE_BUILD_SHIPPING
    auto& T=Playback;
    const bool ServiceTest=FParse::Param(FCommandLine::Get(),TEXT("ServiceGate"));
    if(T.Points.IsEmpty()){
        T.Variant=FParse::Param(FCommandLine::Get(),TEXT("Alternate"))?1:0;
        int Section=0;
        for(auto S:Config->GetArrayField(TEXT("stages"))){
            const auto& Routes=S->AsObject()->GetArrayField(TEXT("paths"));
            const auto& Track=Section==6 && ServiceTest?Config->GetArrayField(TEXT("servicePath")):
                Routes[FMath::Min(T.Variant,Routes.Num()-1)]->AsArray();
            for(auto V:Track){
                const auto& XY=V->AsArray();
                T.Points.Add(FVector(XY[1]->AsNumber()*100,XY[0]->AsNumber()*100,0));
            }
            ++Section;
        }
        if(T.Test==TEXT("Yard")){
            T.Points.Reset();
            T.Points.Add(ServiceTest?Survey.ServiceGate:Survey.MainGate);
            if(!ServiceTest){
                T.Points.Add(FVector(9100,14350,0));
                T.Points.Add(FVector(9600,14700,0));
            }
        }
        // The authored service path ends at the gate. Continue through it to the same bench.
        if(ServiceTest){
            // Follow the south fence around the tank and the pipes.
            T.Points.Add(FVector(12050,14100,0));
            T.Points.Add(FVector(12050,13200,0));
            T.Points.Add(FVector(10360,13200,0));
            T.Points.Add(FVector(10360,14130,0));
            T.Points.Add(FVector(9300,14130,0));
            T.Points.Add(FVector(9300,14500,0));
            T.Points.Add(FVector(9600,14700,0));
        }
        UE_LOG(LogTemp,Display,TEXT("ROUTE start variant=%d points=%d"),T.Variant,T.Points.Num());
    }
    if(Failed || Foot().Z < -180 || T.Stuck>240 || Shell.Elapsed>480 || Story.Done()){
        ParallelTest::Result(this);
        return;
    }
    if(Ending.Enabled()){
        if(T.Test==TEXT("Yard") && Ending.Current==TEXT("Door")){
            const bool Passed=Story.Events.Contains(TEXT("yard_reached")) &&
                Story.Events.Contains(TEXT("service"))==ServiceTest &&
                Story.Seen.Contains(TEXT("operator")) && Story.Events.Contains(TEXT("station_incident_reported"));
            UE_LOG(LogTemp,Display,TEXT("ROUTE yard complete=%d service=%d door=1"),int(Passed),int(ServiceTest));
            ParallelTest::Stop(this);
            return;
        }
        Ending.Auto=true;
        return;
    }
    if(Stage<6)Tool=FParse::Param(FCommandLine::Get(),TEXT("NoScan"))?2:1;
    const bool Releasing=T.Sub>0;
    if(Releasing){
        ParallelTest::Key(this,T.Sub==1?EKeys::Enter:Shell.Binding(E48Action::Interact),false);
        T.Sub=0;
    }
    if(Survey.Busy()){
        T.Stuck=0;
        if(!T.Test.IsEmpty() && Survey.Mode==E48Ground::Call && Survey.Age>2 && Survey.Age<2+1.f/15)ParallelTest::Shot(TEXT("Fence"));
        if(!T.Test.IsEmpty() && Survey.Mode==E48Ground::Search && Survey.Matched==5 && Survey.Stroke>.38f && Survey.Stroke<.45f)ParallelTest::Shot(TEXT("Hand"));
        if(Survey.Mode==E48Ground::Search && Survey.Stroke<=0 && Survey.Pause<=0){
            if(Survey.Matched==3 && Survey.First<0 && !T.Test.IsEmpty())ParallelTest::Shot(TEXT("Ground"));
            for(int I=0;I<Survey.Cards.Num();I++){
                if(Survey.IsUp(I))continue;
                if(Survey.First>=0 && Survey.Cards[I]!=Survey.Cards[Survey.First])continue;
                Survey.StartPair(I);
                break;
            }
        }else if(Survey.Mode==E48Ground::Contact && Survey.Age>.81f && !Releasing){
            ParallelTest::Key(this,EKeys::Enter,true);T.Sub=1;
        }
        return;
    }
    const bool HoldForTitle=Shell.TitleAge>=0 && Shell.TitleAge<5.24f && Story.Mode==TEXT("hud");
    if(Story.Line && !HoldForTitle){
        if(FParse::Param(FCommandLine::Get(),TEXT("UIShots")) && (Story.Id==TEXT("van") || Story.Id==TEXT("call"))){
            const FString ID=Story.Id+FString::FromInt(Story.Index);
            if(ID!=T.CaptureLine){T.CaptureLine=ID;T.LineFrame=0;}
            Story.Radio=Story.Mode==TEXT("radio");
            if(FParse::Param(FCommandLine::Get(),TEXT("LargeText")))Shell.Live.TextScale=1.35f;
            if(++T.LineFrame==11)ParallelTest::Shot(*(TEXT("Feed_")+ID));
            if(T.LineFrame==4 && ID==TEXT("van3"))ParallelTest::Shot(TEXT("Scroll"));
            if(T.LineFrame<14)return;
        }
        if(FParse::Param(FCommandLine::Get(),TEXT("HeroFilm")) && Story.Mode==TEXT("hud") && Shell.TitleAge>=0){
            return;
        }
        if(FParse::Param(FCommandLine::Get(),TEXT("CastShots")) && Story.Id==TEXT("operator") && Story.Index<3 && GestureTime<1.38f){
            if(Story.Index==1 && GestureTime>=.82f && GestureTime<.82f+GetWorld()->GetDeltaSeconds())
                ParallelTest::Shot(TEXT("CodaOperator"));
            return;
        }
        Story.Radio=Story.Mode==TEXT("radio");
        if(Story.Puzzle){
            Story.Bands[0]=0;Story.Bands[1]=3;Story.Bands[2]=-2;
        }
        int Choice=-1;
        if(Story.Line->HasField(TEXT("choices")))Choice=FMath::Min(T.Variant,Story.Line->GetArrayField(TEXT("choices")).Num()-1);
        Story.Advance(Choice);
        return;
    }
    if(T.Test==TEXT("Yard") && Stage==0 && Story.Events.Contains(TEXT("mission_received"))){
        const FVector Start=T.Points[0]+FVector(ServiceTest?350:-350,0,110);
        SetActorLocation(Start,false,nullptr,ETeleportType::TeleportPhysics);
        GetCharacterMovement()->StopMovementImmediately();
        Shell.AwaitDeparture=false;
        Stage=5;
        Story.Events.Add(TEXT("passage_resolved"));
        return;
    }
    if(T.Next==T.Points.Num()){
        if(!T.Stuck)UE_LOG(LogTemp,Display,TEXT("ROUTE at bench yard=%d service=%d tool=%d"),
            int(Story.Events.Contains(TEXT("yard_reached"))),int(Story.Events.Contains(TEXT("service"))),Tool);
        ++T.Stuck;
        if(Story.Events.Contains(TEXT("yard_reached")) && T.Stuck%10==1){
            ParallelTest::Key(this,Shell.Binding(E48Action::Interact),true);
            T.Sub=2;
        }
        return;
    }
    FVector Offset=T.Points[T.Next]-Foot();
    if(Offset.Size2D()<12){
        if(!T.Test.IsEmpty() && T.Stuck==0 && !FParse::Param(FCommandLine::Get(),TEXT("HeroFilm"))){
            if(T.Next==1)ParallelTest::Shot(TEXT("LowerRoad"));
            if(T.Next==12)ParallelTest::Shot(TEXT("Bend"));
            if(T.Next==22)ParallelTest::Shot(TEXT("Ridge"));
            if(T.Next==34)ParallelTest::Shot(TEXT("Yard"));
            if(FParse::Param(FCommandLine::Get(),TEXT("HeroShots")) && (T.Next==36 || T.Next==37 || T.Next==7 || T.Next==6)){
                T.CleanNext=FString::Printf(TEXT("View%d"),T.Next);ParallelTest::Shot(*T.CleanNext);
            }
        }
        UE_LOG(LogTemp,Display,TEXT("ROUTE point=%d stage=%d scan=%d"),T.Next,Stage,int(Scan));
        ++T.Next; T.Stuck=0;
        return;
    }
    T.Stuck=GetVelocity().Size2D()<1?T.Stuck+1:0;
    AddMovementInput(Offset.GetSafeNormal2D());
#endif
}

void F48Test::Run(AStationWalker* W,float Dt)
{
#if !UE_BUILD_SHIPPING
    using Screen=E48Page;
    auto& Menu=W->Shell;
    auto Fail=[&](const TCHAR* Where){
        UE_LOG(LogTemp,Error,TEXT("P48 smoke blocked at %s page=%d step=%d"),Where,int(Menu.Screen),Step);
        ParallelTest::Stop(W);
    };
    const bool Exercise=Test.Equals(TEXT("Exercise"),ESearchCase::IgnoreCase);
    const bool Ignore=Test.Equals(TEXT("Ignore"),ESearchCase::IgnoreCase);
    if(++Frame>48000 || (Menu.Screen==Screen::Failure && !Ignore)){Fail(TEXT("timeout or failure"));return;}
    if(Menu.InTransit && !Test.Equals(TEXT("UIFilm"),ESearchCase::IgnoreCase))return;

    if(Test==TEXT("Guide")){
        if(Frame>1300){Fail(TEXT("guide timeout"));return;}
        if(W->Stage==0){
            if(W->Failed){Fail(TEXT("opening"));return;}
            W->RouteTest();
            return;
        }
        if(W->Failed){
            if(Step==2)return;
            if(Step!=1){Fail(TEXT("unexpected reset"));return;}
            Step=2;return;
        }
        if(Step==2){
            if(!W->Active() || !W->Field.Contact.IsNone() || W->Stage!=1){Fail(TEXT("restore after duplicate"));return;}
            UE_LOG(LogTemp,Display,TEXT("Guide test OK points=%d stage=%d restored=1"),W->Field.PointCount,W->Stage);
            ParallelTest::Stop(W);return;
        }
        if(W->Story.HasChoices()){W->Story.Advance(0);return;}
        if(W->Saved48.Stage<1 && W->Active()){
            W->AddMovementInput(FVector(1,-1,0).GetSafeNormal());return;
        }
        if(!W->Active() || (Menu.TitleAge>=0 && Menu.TitleAge<5.24f))return;
        ++LineFrame;
        auto Press=[&](int At,FKey Key){
            if(LineFrame==At || LineFrame==At+1)ParallelTest::Key(W,Key,LineFrame==At);
        };
        Press(3,Menu.Binding(E48Action::Scanner));
        Press(24,EKeys::Three);
        Press(33,EKeys::LeftMouseButton);
        Press(58,EKeys::X);
        Press(65,Menu.Binding(E48Action::Scanner));
        if(LineFrame==21){
            if(!W->Scan || W->Survey.GuideLeft<=0 || W->Survey.Goal()!=TEXT("Добраться до насосной")){Fail(TEXT("guide or goal"));return;}
            ParallelTest::Shot(TEXT("Guide"));
        }
        if(LineFrame==55){
            if(W->Tool!=3 || !W->Survey.GuideMarked || !W->MarkTypes.Contains(3)){Fail(TEXT("red flag"));return;}
            ParallelTest::Shot(TEXT("GuideFlag"));
        }
        if(LineFrame>=70){
            if(!W->Scan || W->MarkTypes.Contains(3)){Fail(TEXT("remove flag"));return;}
            const FVector2D Pos(W->Foot());
            double D=1.e9;
            FVector2D Nearest=Pos;
            for(const auto& P:W->Field.Sources){
                if(P.Site.IsNone() || P.Site.ToString().StartsWith(TEXT("Site_")))continue;
                if((P.A-Pos).SizeSquared()<D){D=(P.A-Pos).SizeSquared();Nearest=P.A;}
            }
            if(D>=1.e9){Fail(TEXT("missing duplicate"));return;}
            if(W->Field.Mix.Point>0 && Step==0){
                Step=1;
                UE_LOG(LogTemp,Display,TEXT("Guide test feedback=1 mark=1 remove=1"));
            }
            W->AddMovementInput(FVector((Nearest-Pos).GetSafeNormal(),0));
        }
        return;
    }
    static bool RestartPending=false;
    if(RestartPending){
        if(Frame<25)return;
        if(Menu.Screen!=Screen::Play || W->Story.Id!=TEXT("van") || W->Stage!=0 || W->Ending.Open!=0 ||
            W->Ending.Coda>=0 || W->Ending.Busy() || W->Story.Done()){Fail(TEXT("chapter restart"));return;}
        UE_LOG(LogTemp,Display,TEXT("FTEST restarted at van, stage=0"));
        ParallelTest::Stop(W);return;
    }
    const bool Preview=Test==TEXT("Coda");
    const bool ReplayDoor=Preview && FParse::Param(FCommandLine::Get(),TEXT("DoorReplay"));
    const bool Record=FParse::Param(FCommandLine::Get(),TEXT("CodaFilm"));
    const bool PreviewAudio=Preview && !Record && !FParse::Param(FCommandLine::Get(),TEXT("NoSound")) && W->GetWorld()->AllowAudioPlayback();
    if(PreviewAudio && Frame==1)
        UAudioMixerBlueprintLibrary::StartRecordingOutput(W,82.f);
    if(Record && (Film>=0 || W->Ending.Step>=2)){
        if(Film<0){
            Film=0;
            UAudioMixerBlueprintLibrary::StartRecordingOutput(W,82.f);
        }
        if(!Menu.InFront || StationFrames<18){
            FScreenshotRequest::RequestScreenshot(FString::Printf(TEXT("F6Film%04d.png"),Film++),true,false);
        }else if(StationFrames==18){
            UAudioMixerBlueprintLibrary::StopRecordingOutput(W,EAudioRecordingExportType::WavFile,TEXT("F6End"),TEXT("Parallel48"));
            UE_LOG(LogTemp,Display,TEXT("FTEST exported %d frames"),Film);
        }
    }
    if(Menu.InFront && W->Story.Done()){
        if(Menu.Screen!=Screen::Main || W->Ending.Open!=0 || W->Inside || W->Ending.Busy() ||
            W->Ending.Coda<FStationFinale::MenuAt || !W->Ending.Seen.Contains(TEXT("Find"))){Fail(TEXT("chapter end"));return;}
        if(!Preview && !ParallelTest::Passed(W)){Fail(TEXT("chapter coverage"));return;}
        if(Exercise && Checks!=(1|2|4|32|64|128)){Fail(TEXT("exercise coverage"));return;}
        ++StationFrames;
        if(StationFrames==1 && PreviewAudio)
            UAudioMixerBlueprintLibrary::StopRecordingOutput(W,EAudioRecordingExportType::WavFile,TEXT("F6Preview"),TEXT("Parallel48"));
        if(StationFrames==12 && !Record)ParallelTest::Shot(TEXT("CodaMenu"));
        if(StationFrames<(Record?70:25))return;
        UE_LOG(LogTemp,Display,TEXT("FTEST main menu verified, closed=1 checks=%u ROUTE done=1"),Checks);
        if(Preview){
            if(ReplayDoor && W->Ending.Step<20){
                if(!Menu.HasSave){Fail(TEXT("missing door checkpoint"));return;}
                Menu.Perform(TEXT("resume"));return;
            }
            ParallelTest::Stop(W);return;
        }
        RestartPending=true;Menu.Perform(TEXT("new"));if(Menu.Screen==Screen::Confirm)Menu.Perform(TEXT("yes"));
        if(!Menu.InTransit)Fail(TEXT("chapter replay"));
        return;
    }
    if(Preview){
        Menu.PlayTest=!ReplayDoor;Menu.AwaitDeparture=false;
        W->Ending.Auto=true;W->Ending.Test(Dt);return;
    }
    if(Test==TEXT("SignalDemo")){
        if(Frame==1){
            Menu.PlayTest=true;Menu.AwaitDeparture=false;
            auto& Story=W->Story;
            for(int I=0;I<70 && Story.Line;I++){
                Story.Radio=Story.Mode==TEXT("radio");Story.Bands[0]=0;Story.Bands[1]=3;Story.Bands[2]=-2;
                Story.Advance(Story.HasChoices()?0:-1);
            }
            if(!Story.Events.Contains(TEXT("mission_received"))){Fail(TEXT("intro"));return;}
        }
        const int F=Frame-50;
        const bool FilmReset=FParse::Param(FCommandLine::Get(),TEXT("ResetFilm"));
        const int Count=FilmReset?236:420;
        const FString Id=FilmReset?TEXT("PointReturn"):TEXT("PointVoice");
        if(F==0)UAudioMixerBlueprintLibrary::StartRecordingOutput(W,Count/30.f+1);
        if(F>=Count){
            if(F==Count)UAudioMixerBlueprintLibrary::StopRecordingOutput(W,EAudioRecordingExportType::WavFile,Id,TEXT("Parallel48"));
            if(F>Count+70)ParallelTest::Stop(W);
            return;
        }
        if(FilmReset){
            if(F==-25){
                W->SetActorLocation(FVector(2890,3475,269),false,nullptr,ETeleportType::TeleportPhysics);
                W->CameraTick(0);
            }
            const FVector Point=W->Anchor(TEXT("Site_01"),FVector(3600,3400,203));
            W->Pointer=Point;W->HasPointer=true;
            if(F==-5){W->Spawn=W->GetActorLocation();W->Checkpoint();}
            if(F>=12 && W->Active()){
                if(W->Recovery==0)W->AddMovementInput((Point-W->Foot()).GetSafeNormal2D());
                else if(W->Recovery>1.9f && F<224){
                    W->Pointer=W->Foot()+FVector(115,-110,0);
                    W->AddMovementInput(FVector(.71,-.7,0));
                }
            }
            if(F>=0)FScreenshotRequest::RequestScreenshot(FString::Printf(TEXT("PointReturn%04d.png"),F),true,false);
        }else{
            // Listen at fixed camera marks on the actual map. No injection of layer values.
            auto Mark=[&](int Stage,FVector P,FVector Direction){
                for(int I=0;I<40 && W->Story.Line;++I){
                    W->Story.Radio=W->Story.Mode==TEXT("radio");
                    W->Story.Advance(W->Story.HasChoices()?0:-1);
                }
                W->Panel->Feed=F48Feed{};
                W->Stage=Stage;W->Scan=false;
                W->GetCharacterMovement()->StopMovementImmediately();
                W->SetActorLocation(P,false,nullptr,ETeleportType::TeleportPhysics);
                W->Pointer=P+Direction;W->HasPointer=true;W->SetActorRotation(Direction.Rotation());W->CameraTick(0);
            };
            if(F==-25)Mark(0,{1680,3160,205},{-14,150,0});
            if(F==60)Mark(6,{9985,16012,3105},{160,-7,0});
            if(F==120)Mark(6,{9360,14562,3105},{156,4,0});
            if(F==150)W->Zoom=.89f;
            if(F==180)Mark(1,{3430,3400,297},{150,0,0});
            if(F==213){W->Debug=W->Shapes=true;ParallelTest::Shot(TEXT("Point_Debug"));}
            if(F==214)W->Debug=W->Shapes=false;
            if(F==250){
                W->Zoom=1.28f;Mark(3,{6058,8470,1210},{-161,0,0});
                W->Spawn=FVector(5510,9400,1064);
            }
            if(F==284)ParallelTest::Shot(TEXT("Point_Walk"));
            if((F==35 && W->Field.Mix.Peak()>.03f) || (F==95 && W->Field.Mix.Scrap<.65f) ||
               (F==155 && W->Field.Mix.Structure<.65f) || (F==215 && W->Field.Mix.Point<.65f) ||
               (F==285 && (W->Field.Mix.Point<.3f || W->Field.Mix.Structure<.12f)) ||
               (F==405 && IsValid(W->Tone) && W->Tone->IsPlaying())){Fail(TEXT("point mix"));return;}
            if(F==320)Mark(6,{10136,15730,3104},{161,0,0});
            if(F==384)W->Tool=2;
        }
        if(F>=0 && F%15==0){
            auto& L=W->Field.Mix;
            UE_LOG(LogTemp,Display,TEXT("PointTest %d pos=%s contact=%s level=%.2f/%.2f/%.2f scan=%d playing=%d reset=%.2f"),
                F,*W->Foot().ToString(),*W->Field.Contact.ToString(),L.Scrap,L.Structure,L.Point,int(W->Scan),int(IsValid(W->Tone)&&W->Tone->IsPlaying()),W->Recovery);
        }
        return;
    }
    auto Click=[&](const TCHAR* Id){
        for(const auto& Row:Menu.Rows)if(Row.Id==Id){
            const FVector2D At(Row.X+Row.W*.5f,Row.Y+Row.H*.5f);
            Menu.Mouse(At,true,false);Menu.Mouse(At,false,true);
            return;
        }
        Fail(Id);
    };
    if(Test.Equals(TEXT("UIProbe"),ESearchCase::IgnoreCase)){
        if(Menu.InFront){
            if(Frame==42){Click(TEXT("new"));if(Menu.Screen==Screen::Confirm)Click(TEXT("yes"));}
            return;
        }
        if(Frame==45){
            for(int I=0;I<70 && W->Story.Line;++I){
                W->Story.Radio=W->Story.Mode==TEXT("radio");
                W->Story.Bands[0]=0;W->Story.Bands[1]=3;W->Story.Bands[2]=-2;
                W->Story.Advance(W->Story.Line->HasField(TEXT("choices"))?0:-1);
            }
            Menu.Live.Keys[int(E48Action::Forward)]=EKeys::B;
            Menu.Live.Keys[int(E48Action::Map)]=EKeys::P; W->Remap();
        }
        if(Frame==80){W->Tool=2;W->Zoom=.85f;}
        if(Frame==103)ParallelTest::Shot(TEXT("Cloth"));
        if(Frame==105){W->Tool=3;Menu.Live.ShowKeys=false;}
        if(Frame==122)ParallelTest::Shot(TEXT("NoKeys"));
        if(Frame==124){W->Tool=1;Menu.Live.ShowKeys=true;W->Story.Start(TEXT("tea"));}
        if(Frame==145)ParallelTest::Shot(TEXT("Wide"));
        if(Frame==147){W->Tool=1;W->Zoom=2.4f;}
        if(Frame==175)ParallelTest::Shot(TEXT("Close"));
        if(Frame==179)Menu.ScreenTo(Screen::Pause);
        if(Frame==187)Menu.Key(EKeys::Escape);
        if(Frame==197){W->Story.Radio=true;}
        if(Frame==207)ParallelTest::Shot(TEXT("Archive"));
        if(Frame==215){
            if(!W->Story.Radio || Menu.TitleAge>=0 || Menu.Live.Keys[0]!=EKeys::B){Fail(TEXT("UI probe"));return;}
            UE_LOG(LogTemp,Display,TEXT("P48 UI probe complete=1"));ParallelTest::Stop(W);
        }
        return;
    }
    if(Test.Equals(TEXT("UIFilm"),ESearchCase::IgnoreCase)){
        // Dev capture only. Record synchronous game output at 30 Hz, with cuts between excerpts.
        auto Reel=[&](const TCHAR* Name,int First,int Count){
            int I=Frame-First;
            if(I==0)UAudioMixerBlueprintLibrary::StartRecordingOutput(W,Count/30.f+.5f);
            if(I>=0 && I<Count)
                FScreenshotRequest::RequestScreenshot(FString::Printf(TEXT("%s%04d.png"),Name,I),true,false);
            if(I==Count){
                UAudioMixerBlueprintLibrary::StopRecordingOutput(W,EAudioRecordingExportType::WavFile,Name,TEXT("Parallel48"));
                UE_LOG(LogTemp,Display,TEXT("P48 recorded %s frames=%d"),Name,Count);
            }
        };
        if(Menu.InFront){
            Reel(TEXT("Front48"),1,90);
            if(Frame==41 && Menu.HasSave)Menu.Key(EKeys::Down);
            if(Frame==62 && Menu.HasSave)Click(TEXT("new"));
            if(Frame==84 && Menu.Screen==Screen::Confirm)Click(TEXT("yes"));
            else if(Frame==84)Click(TEXT("new"));
            if(Frame==84)Menu.TravelDelay=.87f;
            return;
        }
        auto& Story=W->Story;
        Reel(TEXT("Van48"),1,175);
        if(Frame==46 || Frame==76 || Frame==116 || Frame==149){
            Story.Advance();Menu.Cue(TEXT("Select"));
        }
        if(Frame>182 && Frame<213 && Story.Id==TEXT("van") && Story.Index<18)
            Story.Advance(Story.Line->HasField(TEXT("choices"))?0:-1);
        Reel(TEXT("Air48"),216,411);
        if(Frame==274)Story.Advance();
        if(Frame==316 && Story.Id==TEXT("call") && Story.Index==0){
            Story.Radio=true;Story.Advance();
        }
        if(Frame>328 && Frame<371){
            const float K=FMath::SmoothStep(328.f,370.f,float(Frame));
            Story.Bands[0]=1.4f*(1-K);Story.Bands[1]=1.2f+1.8f*K;Story.Bands[2]=-.5f-1.5f*K;
        }
        if(Frame==382 || Frame==435 || Frame==480 || Frame==557){
            Story.Advance(Frame==557?0:-1);Menu.Cue(TEXT("Select"));
        }
        if(Frame>652){
            if(Story.Id!=TEXT("call") || Story.Index!=5){Fail(TEXT("radio reel"));return;}
            UE_LOG(LogTemp,Display,TEXT("P48 reel complete=1"));ParallelTest::Stop(W);
        }
        return;
    }
    if(Test.Equals(TEXT("Preferences"),ESearchCase::IgnoreCase) || Test.Equals(TEXT("ReadPrefs"),ESearchCase::IgnoreCase)){
        if(Frame<48)return;
        FString Scratch;
        if(!FParse::Param(FCommandLine::Get(),TEXT("P48Isolated")) ||
           !FParse::Value(FCommandLine::Get(),TEXT("GAMEUSERSETTINGSINI="),Scratch) ||
           !Scratch.Contains(TEXT("P48SettingsTest")) || !FPaths::ProjectSavedDir().Contains(TEXT("P48SettingsTest"))){
            Fail(TEXT("isolated prefs"));return;
        }
        if(Test.Equals(TEXT("Preferences"),ESearchCase::IgnoreCase)){
            Click(TEXT("options"));Menu.Key(EKeys::Tab);
            Menu.Pending.Volume[0]=.85f;
            Menu.Focus=4;Menu.Key(EKeys::Left);
            Menu.Key(EKeys::Tab);Menu.Focus=4;Menu.Key(EKeys::Enter);Menu.Key(EKeys::B);
            Menu.Key(EKeys::Tab);Menu.Pending.TextScale=1.35f;
            Menu.Pending.Solid=true;Menu.Pending.Invert=true;Menu.Pending.ShowKeys=false;Menu.Pending.Volume[5]=.45f;
            Click(TEXT("apply"));
        }
        F48Preferences Saved;Saved.Load();
        if(Saved.Keys[0]!=EKeys::B || Saved.ShowKeys || !FMath::IsNearlyEqual(Saved.Volume[5],.45f,.01f) || !Saved.Invert || !Saved.Solid ||
          !FMath::IsNearlyEqual(Saved.TextScale,1.35f,.01f) || !FMath::IsNearlyEqual(Saved.Volume[0],.80f,.01f)){
            Fail(TEXT("read prefs"));return;
        }
        UE_LOG(LogTemp,Display,TEXT("P48 preferences verified %s"),*Test);
        ParallelTest::Stop(W);return;
    }
    if(Test.Equals(TEXT("Restart"),ESearchCase::IgnoreCase)){
        static int Trips=0;
        if(Frame<48)return;
        if((Trips==0 || Trips==2)!=Menu.InFront){Fail(TEXT("menu return"));return;}
        if(Trips==0 || Trips==2){
            Click(TEXT("new"));if(Menu.Screen==Screen::Confirm)Click(TEXT("yes"));
        }else if(Trips==1){
            Menu.ScreenTo(Screen::Pause);Click(TEXT("main"));Click(TEXT("yes"));
        }else if(Trips==3){
            Menu.ScreenTo(Screen::Pause);Click(TEXT("new"));Click(TEXT("yes"));
        }else{
            if(Menu.Screen!=Screen::Play || W->Story.Id!=TEXT("van") || W->Stage!=0){Fail(TEXT("reset play"));return;}
            UE_LOG(LogTemp,Display,TEXT("P48 restart complete=1 trips=%d"),Trips);
            ParallelTest::Stop(W);return;
        }
        if(!Menu.InTransit){Fail(TEXT("restart travel"));return;}
        ++Trips;return;
    }
    if(Test.Equals(TEXT("Resume"),ESearchCase::IgnoreCase)){
        if(Frame<48)return;
        if(Menu.InFront){
            if(!Menu.HasSave){Fail(TEXT("resume slot"));return;}
            Click(TEXT("resume"));return;
        }
        if(Menu.Screen!=Screen::Play || W->Stage!=6 || W->Tool<1 || W->Tool>3 || !W->Survey.Cleared() ||
            W->Ending.State!=EStationPhase::Approach || W->Ending.Open!=0 ||
            W->Story.Done() || W->Failed){Fail(TEXT("resume checkpoint"));return;}
        UE_LOG(LogTemp,Display,TEXT("P48 resume complete=1 stage=%d open=%.1f tool=%d"),W->Stage,W->Ending.Open,W->Tool);
        ParallelTest::Stop(W);return;
    }
    if(Menu.InFront){
        if(FPlatformTime::Seconds()-Menu.Born<.9 && Step==0 && !FParse::Param(FCommandLine::Get(),TEXT("nullrhi")))return;
        if(Frame%12)return;
        switch(Step++){
            case 0:{
                if(Menu.Rows.Num()!=(Menu.HasSave?4:3) || Menu.Rows.Last().Id!=TEXT("quit") ||
                   Menu.Rows[0].Id!=(Menu.HasSave?TEXT("resume"):TEXT("new")) ||
                   Menu.Rows.Last(1).Id!=TEXT("options") || Menu.Rows.Last(2).Id!=TEXT("new")){
                    Fail(TEXT("main menu entries"));return;
                }
                const int Index=Menu.Focus;
                Menu.Key(EKeys::Right);
                if(Menu.Focus!=(Index+1)%Menu.Rows.Num()){Fail(TEXT("right"));return;}
                Menu.Key(EKeys::Left);
                if(Menu.Focus!=Index){Fail(TEXT("left"));return;}
                ParallelTest::Shot(TEXT("Main"));break;
            }
            case 1:Click(TEXT("options"));break;
            case 2:ParallelTest::Shot(TEXT("Video"));break;
            case 3:Menu.Key(EKeys::Tab);break;
            case 4:
                ParallelTest::Shot(TEXT("Audio"));
                if(Exercise){
                    Menu.Focus=4;Menu.Key(EKeys::Left);
                    if(Menu.Pending.Volume[0]==Menu.Live.Volume[0]){Fail(TEXT("volume preview"));return;}
                }
                break;
            case 5:Menu.Key(EKeys::Tab);break;
            case 6:
                ParallelTest::Shot(TEXT("Bindings"));
                if(Exercise){
                    Menu.Focus=4;Menu.Key(EKeys::Enter);Menu.Key(Menu.Live.Keys[1]);
                    if(Menu.Rebind!=0){Fail(TEXT("duplicate binding"));return;}
                    Menu.Key(EKeys::B);
                    if(Menu.Pending.Keys[0]!=EKeys::B){Fail(TEXT("binding"));return;}
                }
                break;
            case 7:Menu.Key(EKeys::Tab);break;
            case 8:ParallelTest::Shot(TEXT("Access"));break;
            case 9:
                Menu.Key(EKeys::Escape);
                if(Exercise && (Menu.Pending.Keys[0]!=Menu.Live.Keys[0] || Menu.Pending.Volume[0]!=Menu.Live.Volume[0])){
                    Fail(TEXT("cancel preferences"));return;
                }
                break;
            case 10:Click(TEXT("quit"));break;
            case 11:ParallelTest::Shot(TEXT("Confirm"));break;
            case 12:Menu.Key(EKeys::Escape);break;
            case 13:
                Click(TEXT("new"));
                if(Menu.Screen==Screen::Confirm)Click(TEXT("yes"));
                if(!Menu.InTransit){Fail(TEXT("new"));return;}
                ParallelTest::Shot(TEXT("Loading"));break;
            default:Fail(TEXT("travel"));break;
        }
        return;
    }
    // Start either from a fresh game or a v3 checkpoint on the approach.
    if(Test==TEXT("Yard") && Step==0 && W->Stage==6){
        if(!W->Survey.Cleared() || W->Story.Events.Contains(TEXT("yard_reached")) || W->Tool<1 || W->Tool>3){
            Fail(TEXT("yard checkpoint"));return;
        }
        UE_LOG(LogTemp,Display,TEXT("ROUTE restored gate tool=%d"),W->Tool);
        Step=4;
    }
    // A real OpenLevel call creates this second test instance.
    if(Step==0){
        if(Frame<60)return;
        if(Menu.Screen!=Screen::Play || W->Story.Id!=TEXT("van")){Fail(TEXT("intro"));return;}
        ParallelTest::Shot(TEXT("Intro"));Step=1;return;
    }
    if(Step==1){
        if(Frame<72)return;
        Menu.ScreenTo(Screen::Pause);PausedAt=W->GetWorld()->GetTimeSeconds();Step=2;return;
    }
    if(Step==2){
        if(Frame<85)return;
        if(!UGameplayStatics::IsGamePaused(W) || !FMath::IsNearlyEqual(PausedAt,float(W->GetWorld()->GetTimeSeconds()),.01f)){
            Fail(TEXT("pause"));return;
        }
        ParallelTest::Shot(TEXT("Pause"));
        Click(TEXT("controls"));
        if(Menu.Screen!=Screen::Controls){Fail(TEXT("pause controls"));return;}
        Menu.Key(EKeys::Escape);
        if(Menu.Screen!=Screen::Pause){Fail(TEXT("back to pause"));return;}
        Step=3;return;
    }
    if(Step==3){
        if(Frame<99)return;
        Menu.Key(EKeys::Escape);
        if(Menu.Screen!=Screen::Play || UGameplayStatics::IsGamePaused(W)){Fail(TEXT("resume"));return;}
        UE_LOG(LogTemp,Display,TEXT("P48 UI complete=1 paused=1 resumed=1 save=%d"),int(W->Load48(false)));
        Step=4;
        if(Test.Equals(TEXT("UI"),ESearchCase::IgnoreCase)){ParallelTest::Stop(W);return;}
    }
    if(FParse::Param(FCommandLine::Get(),TEXT("UIShots")) && !FParse::Param(FCommandLine::Get(),TEXT("HeroFilm"))){
        if(Menu.TitleAge>2.12f && Menu.TitleAge<2.51f && Sub==0 && Step==4 && CaptureLine!=TEXT("titlepaused")){
            Step=6;CaptureLine=TEXT("titlepaused");Menu.ScreenTo(Screen::Pause);PausedAt=Menu.TitleAge;LineFrame=0;return;
        }
        if(Step==6){
            if(!W->Paused || Menu.TitleAge!=PausedAt){Fail(TEXT("title pause"));return;}
            if(++LineFrame==6){Menu.Key(EKeys::Escape);Step=7;UE_LOG(LogTemp,Display,TEXT("P48 title pause verified"));}
            return;
        }
        if(Step==7 && Menu.TitleAge>2.6f)Step=4;
    }
    if(Ignore && W->Story.Events.Contains(TEXT("mission_received"))){
        if((Time+=Dt)>65){Fail(TEXT("point checks timeout"));return;}
        if(W->Failed){
            if(Menu.Consumes() || W->Active() || UGameplayStatics::IsGamePaused(W)){Fail(TEXT("recovery lock"));return;}
            if((Checks&1)==0){
                if(Next<3 || W->Field.Contact!=FName(TEXT("Site_01")) || !RouteCaptured || (Checks==2 && !LineFrame)){
                    Fail(TEXT("unexpected point or missing feedback"));return;
                }
                ++Checks;
            }
            return;
        }
        if(Checks&1){
            if(!W->Active() || W->Stage!=1 || W->Tool!=W->Saved48.Tool || !W->Field.Contact.IsNone() ||
                FVector::Dist2D(W->GetActorLocation(),W->Spawn)>5 || Menu.AwaitDeparture ||
                !W->Field.CanSave(FVector2D(W->Foot()))){Fail(TEXT("invalid return"));return;}
            ++Checks;Next=1;
        }
        if(Checks==4){
            UE_LOG(LogTemp,Display,TEXT("P48 ignore complete=1 carAndSignsClear=1 sprint=%d resets=2 warningFrames=%d"),int(RouteCaptured),LineFrame);
            ParallelTest::Stop(W);return;
        }
        if(W->Active()){
            const FVector Marks[]={{2220,3410,0},{2650,3650,0},{2970,3500,0},{3600,3400,0}};
            Menu.Live.ToggleRun=true;Menu.Running=Checks==0;
            W->Tool=Checks==0?2:1;
            RouteCaptured|=W->Sprinting && !W->Scan;
            if(Checks==2 && W->Scan && W->Field.Mix.Point>.35f)++LineFrame;
            if(Next<3 && FVector::Dist2D(W->Foot(),Marks[Next])<36)++Next;
            W->AddMovementInput((Marks[Next]-W->Foot()).GetSafeNormal2D());return;
        }
    }
    if(Exercise && !W->Story.Done()){
        auto& Q=W->Survey;
        auto& End=W->Ending;
        if(PauseFrames){
            if(!UGameplayStatics::IsGamePaused(W) || End.Open!=FrozenDoor || Q.Age+End.Age!=FrozenAge){
                Fail(TEXT("frozen sequence"));return;
            }
            if(--PauseFrames==0){
                Menu.Key(EKeys::Escape);
                if(Menu.Screen!=Screen::Play){Fail(TEXT("resume sequence"));return;}
                UE_LOG(LogTemp,Display,TEXT("P48 pause verified checks=%u"),Checks);
            }
            return;
        }
        if(!(Checks&1) && W->Stage==1 && W->Active()){
            // Return from an actual saved checkpoint. Check cancel before confirming.
            Menu.ScreenTo(Screen::Pause);Menu.Perform(TEXT("retry"));Menu.Perform(TEXT("no"));
            if(Menu.Screen!=Screen::Pause){Fail(TEXT("cancel checkpoint"));return;}
            Menu.Perform(TEXT("retry"));Menu.Perform(TEXT("yes"));
            if(!W->Load48(true) || W->Stage!=1 || !W->Story.Events.Contains(TEXT("mission_received"))){Fail(TEXT("load checkpoint"));return;}
            Checks|=1;return;
        }
        if(Q.Busy() || Q.Patch || Q.Token || !Q.Chips.IsEmpty()){Fail(TEXT("ceramic props or interaction active"));return;}
        if(!(Checks&2) && W->Stage==2 && W->Active()){
            if(!W->Load48(true) || W->Stage!=2 || Q.Cleared()){Fail(TEXT("before passage checkpoint"));return;}
            Checks|=2;return;
        }
        if(!(Checks&4) && W->Stage==3 && W->Active()){
            if(!W->Load48(true) || W->Stage!=3 || !Q.Cleared()){Fail(TEXT("after passage checkpoint"));return;}
            Checks|=4;return;
        }
        uint32 Bit=End.Current==TEXT("Lock")?32:
            End.Coda>12?128:End.Current==TEXT("Mirror")?64:0;
        if(Bit && !(Checks&Bit)){
            Checks|=Bit;
            FrozenDoor=End.Open;FrozenAge=Q.Age+End.Age;
            Menu.ScreenTo(Screen::Pause);PauseFrames=8;return;
        }
    }
    if(W->Story.Done()){Fail(TEXT("unexpected finish screen"));return;}
    const bool FilmMode=FParse::Param(FCommandLine::Get(),TEXT("HeroFilm"));
    if(FilmMode && (Film>=0 || (W->Story.Events.Contains(TEXT("mission_received")) && !W->Story.Line))){
        if(Film<0){
            Film=0;
            UAudioMixerBlueprintLibrary::StartRecordingOutput(W,10.f);
        }
        if(Film<237){
            FScreenshotRequest::RequestScreenshot(FString::Printf(TEXT("Departure%04d.png"),Film),true,false);
        }else if(Film==237){
            UAudioMixerBlueprintLibrary::StopRecordingOutput(W,EAudioRecordingExportType::WavFile,TEXT("ValleyDeparture"),TEXT("Parallel48"));
            UE_LOG(LogTemp,Display,TEXT("P48 film 237 frames audio exported"));
        }else if(Film>260){ParallelTest::Stop(W);return;}
        ++Film;
    }else if(FParse::Param(FCommandLine::Get(),TEXT("HeroShots"))){
        auto Take=[&](const TCHAR* Id){
            ParallelTest::Shot(Id);
            CleanNext=Id;
            UE_LOG(LogTemp,Display,TEXT("P48 camera %s eye=%s rot=%s width=%.0f"),Id,*W->View->GetComponentLocation().ToString(),*W->View->GetComponentRotation().ToString(),W->View->OrthoWidth);
        };
        if(FParse::Param(FCommandLine::Get(),TEXT("HeroWide")) && W->Stage==6)W->Zoom=.85f;
        if(!CleanNext.IsEmpty()){
            FScreenshotRequest::RequestScreenshot(TEXT("P48_Clean_")+CleanNext+TEXT(".png"),false,false);
            CleanNext.Empty();
        }else if(Menu.TitleAge>=0 && Menu.TitleAge<5.55f){
            for(auto& S:TArray<TPair<float,FString>>{{.12f,TEXT("Start")},{1.32f,TEXT("Title")},{2.91f,TEXT("Track")},{4.8f,TEXT("Path")}})
                if(Menu.TitleAge>=S.Key && Menu.TitleAge<S.Key+Dt)Take(*S.Value);
        }else if(!RouteCaptured && W->Stage==2 && W->Survey.Distance<115){
            RouteCaptured=true;Take(TEXT("Route"));
        }else if(W->Story.Id==TEXT("operator") && W->GestureTime>=.57f && W->GestureTime<.57f+Dt && W->Story.Index<3){
            Take(*FString::Printf(TEXT("Watch%d"),W->Story.Index));
        }else if(W->Ending.Began && W->Ending.Step<5){
            StationFrames++;
            if(StationFrames==3)Take(TEXT("Station"));
            if(StationFrames==25)Take(TEXT("Porch"));
            if(StationFrames==96)Take(TEXT("Facade"));
            if(StationFrames==135)Take(TEXT("Steps"));
        }else if(W->Stage==0 && Menu.TitleAge>=5.55f && Menu.TitleAge<5.6f){
            Take(TEXT("Underway"));Menu.TitleAge=5.61f;
        }
        if(FParse::Param(FCommandLine::Get(),TEXT("HeroShort")) && Menu.TitleAge>=5.6f && CleanNext.IsEmpty()){
            ParallelTest::Stop(W);return;
        }
    }
    W->RouteTest();
    if(W->Ending.Auto && W->Ending.Began && !(Test==TEXT("Yard") && W->Ending.Current==TEXT("Door")))
        W->Ending.Test(Dt);
#endif
}
