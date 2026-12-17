#include "StationMode.h"
#include "UnrealClient.h"
#include "InputKeyEventArgs.h"
#include "Engine/GameViewportClient.h"
#include "Engine/World.h"
#include "Slate/SceneViewport.h"

void FStationFinale::Test(float Dt)
{
#if !UE_BUILD_SHIPPING
    const auto* Args=FCommandLine::Get();
    const bool Preview=W->Playback.Test==TEXT("Coda") || FParse::Param(Args,TEXT("FinaleTest"));
    const bool Replay=Preview && FParse::Param(Args,TEXT("DoorReplay"));
    const bool Alt=Replay || FParse::Param(Args,TEXT("Alternate"));
    const bool Film=FParse::Param(Args,TEXT("CodaFilm"));
    const bool Render=!FParse::Param(Args,TEXT("nullrhi"));
    auto Fail=[&](const TCHAR* Why){
        UE_LOG(LogTemp,Error,TEXT("FTEST blocked %s step=%d current=%s count=%d hover=%s angle=%.1f,%.1f"),
            Why,Step,*Current,DoorCount(),*Hover,Yaw,Pitch);
        FPlatformMisc::RequestExit(false);
    };
    if(++Frames==1 && Preview){
        if(Replay && Began){
            if(!DoorComplete() || Seen.Contains(TEXT("Find")) || Busy()){Fail(TEXT("resume"));return;}
            UE_LOG(LogTemp,Display,TEXT("FTEST loaded 3/3 after menu"));
            Step=22;
        }else Jump(TEXT("Approach"));
    }
    TestTime+=Dt;Wait+=Dt;
    auto Snap=[&](const TCHAR* Name){
        if(!Film && Render)
            FScreenshotRequest::RequestScreenshot(FString(Step<20?TEXT("F6_"):TEXT("F6_Replay"))+Name+TEXT(".png"),true,false);
    };
    auto Advance=[&](){
        UE_LOG(LogTemp,Display,TEXT("FTEST step=%d time=%.1f %s count=%d"),Step,TestTime,*Current,DoorCount());
        Step++;Wait=0;
    };
    auto Walk=[&](double X,double Y){
        const FVector D=Origin+FVector(X,Y,0)-W->Foot();
        if(D.Size2D()<12)Advance();
        else W->AddMovementInput(D.GetSafeNormal2D());
    };
    auto At=[&](float T,float Mark){return T>=Mark && T-Dt<Mark;};
    auto Key=[&](FKey K,float Start,float T){
        if(At(T,Start) || At(T,Start+.22f))
            W->PC->InputKey(FInputKeyEventArgs(nullptr,INPUTDEVICEID_NONE,K,At(T,Start)?IE_Pressed:IE_Released,FPlatformTime::Cycles64()));
    };
    // Drive the actual viewport cache and input dispatch, without moving the system cursor.
    auto Mouse=[&](FVector2D Pos,float T,float Down=-10,float Up=-9){
        auto* Viewport=W->GetWorld()->GetGameViewport()->GetGameViewport();
        if(!Viewport){Fail(TEXT("no viewport"));return;}
        const FGeometry G=Viewport->GetCachedGeometry();
        const FVector2D Size=G.GetLocalSize();
        const FVector2D Screen=G.LocalToAbsolute(Size*.5+(Pos-FVector2D(960,540))*FMath::Min(Size.X/1920.,Size.Y/1080.));
        TSet<FKey> Held;
        if(T>=Down && T<Up)Held.Add(EKeys::LeftMouseButton);
        const FPointerEvent Event(0,Screen,Screen,Held,EKeys::LeftMouseButton,0,FModifierKeysState());
        if(At(T,Down))Viewport->OnMouseButtonDown(G,Event);
        else if(At(T,Up))Viewport->OnMouseButtonUp(G,Event);
        else Viewport->OnMouseMove(G,Event);
    };
    const auto Use=W->Shell.Binding(E48Action::Interact);
    // Steps 20+ repeat the finale via Continue after the first return to the menu.
    const int Part=Step%20;
    if(TestTime>109 || Open!=0 || W->Inside || W->Failed || State>Phase::ThreatDiscovered){
        Fail(TEXT("state or timeout"));return;
    }
    if(Part==0){
        if(!Preview)Walk(-470,-196);
        else if(Wait>1)Advance();
        return;
    }
    if(Part==1){Walk(-215,0);return;}
    if(Part==8){
        Key(EKeys::RightMouseButton,.1f,Wait);
        if(Wait>1.8f){
            if(Busy() || !W->Active() || DoorCount()!=1 || MirrorReady()){Fail(TEXT("leave door"));return;}
            UE_LOG(LogTemp,Display,TEXT("FTEST control restored at 1/3"));
            Step=2;Wait=0;
        }
        return;
    }
    if(Part==9){
        if(At(Wait,.15f))Mouse({960,540},Wait,-1,.15f);
        Key(EKeys::RightMouseButton,2.1f,Wait);
        if(Wait>3.9f){
            if(!MirrorReady() || Current!=TEXT("Door") || Seen.Contains(TEXT("Find"))){Fail(TEXT("mirror back"));return;}
            UE_LOG(LogTemp,Display,TEXT("FTEST lock last, mirror back at 3/3"));
            Step=6;Wait=0;
        }
        return;
    }
    if(Part==2){
        if(Current.IsEmpty() && Nearby!=TEXT("Door"))return;
        if(At(Wait,1.1f))Snap(TEXT("Approach"));
        Key(Use,1.75f,Wait);
        if(Wait>2.1f && Current==TEXT("Door")){
            Advance();
            Step+=DoorCount();
        }
        return;
    }
    if(!W->PC->bShowMouseCursor && Coda<0){Fail(TEXT("cursor"));return;}
    if(Coda<0 && (W->Panel->GetVisibility()!=ESlateVisibility::HitTestInvisible || W->Active())){
        Fail(TEXT("input mode"));return;
    }
    if(Part>=3 && Part<=5){
        const int N=Part-3;
        const FString Id=Alt?(N==0?TEXT("Handle"):N==1?TEXT("Frame"):TEXT("Lock")):
                             (N==0?TEXT("Frame"):N==1?TEXT("Lock"):TEXT("Handle"));
        if(Current==TEXT("Lock")){
            if(Id!=Current || DoorCount()!=N+1){Fail(TEXT("lock"));return;}
            if(At(Age,.16f))Mouse({960,540},Age,-1,.16f);
            if(At(Age,1.48f))Snap(TEXT("Lock"));
            const float Move=FMath::SmoothStep(1.7f,3.35f,Age);
            Mouse({718+391*Move,565-54*Move},Age,1.42f,3.55f);
            if(At(Age,3.77f)){
                if(FMath::Abs(Yaw)<40 || MirrorReady()!=(N==2)){Fail(TEXT("rotation or lock gate"));return;}
                Snap(TEXT("Rotated"));
            }
            if(N==2 && Age>3.95f)Mouse(MirrorAction().GetCenter(),Age,4.55f,4.8f);
            else if(N<2)Key(Use,4.2f,Age);
            return;
        }
        if(N==2 && Id==TEXT("Lock") && Current==TEXT("Mirror") && DoorComplete()){Step=9;Wait=0;return;}
        if(Current!=TEXT("Door")){Fail(TEXT("early mirror"));return;}
        if(Blend<1){
            if(Id==TEXT("Lock") && DoorCount()==N+1)Key(Use,-.06f,Age);
            Wait=0;return;
        }
        if(DoorCount()==N+1 && Id==TEXT("Lock") && Wait<1){Advance();return;}
        if(At(Wait,.12f)){
            if(DoorCount()!=N || MirrorReady()){Fail(TEXT("count"));return;}
            Enter(TEXT("Mirror"));
            Select(TEXT("Threshold"));
            Jump(TEXT("MirrorInspection"));
        }
        Key(Use,.27f,Wait);
        Key(EKeys::Enter,.65f,Wait);
        if(Wait<1.12f){
            Mouse(MirrorAction().GetCenter(),Wait,.67f,.94f);
            if(N==0 && At(Wait,.6f))Snap(TEXT("Door"));
            if(N==2 && At(Wait,.6f))Snap(TEXT("Two"));
            return;
        }
        if(At(Wait,1.13f)){
            if(MirrorReady() || DoorCount()!=N){Fail(TEXT("gate"));return;}
            UE_LOG(LogTemp,Display,TEXT("FTEST blocked mirror at %d/3"),N);
        }
        FVector2D Target=FVector2D::ZeroVector;
        for(const auto& P:Views[TEXT("Door")].Spots)if(StationData::Str(P,TEXT("id"))==Id){
            double R;
            if(!DoorPoint(P,Target,R)){Fail(TEXT("projection"));return;}
        }
        if(At(Wait,1.62f)){
            if(Hover!=Id){Fail(TEXT("hover"));return;}
            Snap(*Id);
        }
        if(Wait<2.35f)Mouse(Target,Wait,1.94f,2.18f);
        else if(N==0)Mouse(Target,Wait,2.53f,2.77f);
        else Mouse({1450,540},Wait);
        if(At(Wait,2.38f) && N==2)Snap(TEXT("Complete"));
        if(At(Wait,2.96f) && N==0)Snap(TEXT("Repeat"));
        if(Wait>3.32f){
            if(DoorCount()!=N+1 || !Seen.Contains(Id) || Id==TEXT("Lock")){Fail(TEXT("point click"));return;}
            if(N==0 && Replay){Step=8;Wait=0;return;}
            if(N==1 && Replay){
                if(!W->Load48(true) || DoorCount()!=2 || Busy()){Fail(TEXT("2/3 checkpoint"));return;}
                UE_LOG(LogTemp,Display,TEXT("FTEST loaded 2/3 before lock"));
                Step=2;Wait=0;return;
            }
            Advance();
        }
        return;
    }
    if(Part==6){
        if(!DoorComplete()){Fail(TEXT("3/3"));return;}
        if(Current==TEXT("Door")){
            if(!MirrorReady()){Wait=0;return;}
            if(At(Wait,.35f))Snap(TEXT("Ready"));
            if(Step>=20)Key(Use,1.84f,Wait);
            else Mouse(MirrorAction().GetCenter(),Wait,1.84f,2.07f);
            if(At(Wait,1.47f))Snap(TEXT("Action"));
        }else if(Current==TEXT("Mirror")){
            if(Step>=20)Key(Use,1.84f,Wait);
            else Mouse(MirrorAction().GetCenter(),Wait,1.84f,2.07f);
            if(Wait>2.23f)Advance();
        }
        return;
    }
    if(Coda<0){
        if(Current!=TEXT("Mirror") || Seen.Contains(TEXT("Find"))){Fail(TEXT("confirmation"));return;}
        FVector2D Target;
        if(At(Age,2.12f)){
            if(ReflectionPoint(Target)){Fail(TEXT("marker at start"));return;}
            Snap(TEXT("Initial"));
        }
        const double K=FMath::SmoothStep(2.84f,5.25f,Age);
        const double Sweep=FMath::Sin(PI*K);
        const double Sens=W->Shell.Live.Sensitivity;
        if(Age<5.85f){
            Mouse({840+(70*K-153*Sweep)/Sens,711-(342*K-40*Sweep)*(W->Shell.Live.Invert?-1:1)/Sens},Age,2.55f,5.53f);
            if(At(Age,4.1f))Snap(TEXT("Sweep"));
            return;
        }
        if(!ReflectionPoint(Target)){Fail(TEXT("marker outside glass"));return;}
        if(At(Age,6.08f))Snap(TEXT("Mirror"));
        Key(Use,6.2f,Age);
        if(Age<7.15f)Mouse({1130,592},Age,6.66f,6.93f);
        else Mouse(Target,Age,8.73f,9.05f);
        if(At(Age,7.99f)){
            if(Hover!=TEXT("Find")){Fail(TEXT("mirror hover"));return;}
            Snap(TEXT("Detail"));
            UE_LOG(LogTemp,Display,TEXT("FTEST aim=%.1f,%.1f hit=%.1f,%.1f miss ignored"),Yaw,Pitch,Target.X,Target.Y);
        }
        if(Age>9.6f)Fail(TEXT("marker click"));
    }else{
        if(Age<8.7f || !Seen.Contains(TEXT("Find")) || W->PC->bShowMouseCursor){Fail(TEXT("auto finish"));return;}
        if(At(Coda,.12f))Mouse({960,540},Coda,-1,.12f);
        if(At(Coda,.7f))Snap(TEXT("Reaction"));
        if(At(Coda,5.9f))Snap(TEXT("Arrival"));
        if(At(Coda,28.6f))Snap(TEXT("People"));
        if(At(Coda,36.6f))Snap(TEXT("Monologue"));
        if(At(Coda,TitleAt+1))Snap(TEXT("Title"));
        if(At(Coda,TitleAt+2.6f))Snap(TEXT("Fade"));
        if(At(Coda,TitleAt+5))Snap(TEXT("Black"));
    }
#endif
}
