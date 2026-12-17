#include "StationMode.h"

// All receiver hit testing shares the HUD's 1920 x 1080 safe frame.
void AStationWalker::RadioInput(float Dt)
{
    using R=F48Receiver;
    auto Key=[this](FKey K){return PC->WasInputKeyJustPressed(K);};
    if(!Story.Radio){OpenLast=false;Drag=-1;return;}
    if(!OpenLast || PuzzleLast!=Story.Puzzle){
        Page=Story.Puzzle?1:Story.Mode==TEXT("radio")?0:2;
        Scroll=0;Drag=-1;
    }
    OpenLast=true;PuzzleLast=Story.Puzzle;
    if(Key(EKeys::Tab)){Page=(Page+1)%3;Drag=-1;Scroll=0;}
    int X,Y; PC->GetViewportSize(X,Y);
    float MX=0,MY=0;
    const double Scale=FMath::Min(X/1920.,Y/1080.);
    if(Scale<=0)return;
    bool Cursor=PC->GetMousePosition(MX,MY);
    auto P=(FVector2D(MX,MY)-FVector2D(X,Y)*.5)/Scale+FVector2D(960-R::Left,540-R::Top);
#if !UE_BUILD_SHIPPING
    if(TestFrame>=140 && TestFrame<=146 && FParse::Param(FCommandLine::Get(),TEXT("StationWidgets"))){
        const int Band=FMath::Min(2,(TestFrame-140)/2);
        P=FVector2D(R::Origin+R::Pitch*(Band==0?0:Band==1?3:-2),R::Axis+R::Stride*Band);
        Cursor=true;
    }
#endif
    bool Click=Cursor && Key(EKeys::LeftMouseButton);
    auto Hit=[&](double A,double B,double Width,double H){return Click && P.X>=A && P.X<A+Width && P.Y>=B && P.Y<B+H;};
    if(Hit(365,7,130,48)){Story.Radio=false;OpenLast=false;return;}
    for(int I=0;I<3;I++)if(Hit(17+158*I,60,158,43)){Page=I;Scroll=0;Drag=-1;return;}
    if(Page!=1 || !Story.Puzzle)Drag=-1;
    if(Page==2){
        int Change=Key(EKeys::MouseScrollUp)||Hit(375,107,48,38)?1:Key(EKeys::MouseScrollDown)||Hit(430,107,48,38)?-1:0;
        Scroll=FMath::Clamp(Scroll+Change,0,FMath::Max(0,Story.History.Num()-1));
        return;
    }
    bool Accept=Key(EKeys::Enter)||Key(EKeys::SpaceBar);
    if(Story.Puzzle){
        if(Page==0 && Hit(18,R::AcceptY,470,54)){Page=1;return;}
        if(Page!=1)return;
        const FKey Keys[]={EKeys::U,EKeys::I,EKeys::O};
        if(!PC->IsInputKeyDown(EKeys::LeftMouseButton))Drag=-1;
        for(int I=0;I<3;I++){
            float& V=Story.Bands[I];
            if(Hit(R::Origin-4*R::Pitch-12,R::Axis+I*R::Stride-19,8*R::Pitch+24,38))Drag=I;
            if(PC->IsInputKeyDown(Keys[I]))V=FMath::Clamp(V+(PC->IsInputKeyDown(EKeys::LeftShift)||PC->IsInputKeyDown(EKeys::RightShift)?-2:2)*Dt,-4.f,4.f);
            if(Drag==I && Cursor)V=FMath::Clamp(float((P.X-R::Origin)/R::Pitch),-4.f,4.f);
        }
        Accept|=Hit(18,R::AcceptY,470,54);
        if(Accept){
            Story.Advance();
            Shell.Cue(TEXT("Confirm"));
            if(!Story.Puzzle){OpenLast=false;Drag=-1;}
        }
    }
}
