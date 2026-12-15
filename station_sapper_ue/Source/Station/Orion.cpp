#include "StationMode.h"
#include "Components/SceneCaptureComponent2D.h"
#include "Components/StaticMeshComponent.h"
#include "Components/PointLightComponent.h"
#include "Engine/TextureRenderTarget2D.h"
#include "Engine/World.h"
#include "Rendering/DrawElements.h"
#include "Styling/CoreStyle.h"

namespace {
struct FFaceplate {
    double Scale;
    FVector2D Origin;
    FFaceplate(FVector2D Size,float Lift){
        Scale=FMath::Min(Size.X/1450,Size.Y/780)*(.94+.06*Lift);
        Origin=Size*.5-FVector2D(420,305)*Scale+FVector2D(0,90*(1-Lift));
    }
};
}
void AStationWalker::CaptureRadio()
{
    const FVector Base(0,0,80000);
    if(!RadioCamera){
        RadioCase=Piece(TEXT("Orion"));
        RadioCase->SetWorldLocation(Base);
        RadioCase->SetCastShadow(false);
        RadioTarget=NewObject<UTextureRenderTarget2D>(this);
        RadioTarget->ClearColor=FLinearColor::Black;
        RadioTarget->InitCustomFormat(2160,1140,PF_B8G8R8A8,false);
        RadioTarget->UpdateResourceImmediate(true);
        RadioBrush.SetResourceObject(RadioTarget);
        RadioBrush.DrawAs=ESlateBrushDrawType::Image;
        RadioCamera=NewObject<USceneCaptureComponent2D>(this);
        RadioCamera->TextureTarget=RadioTarget;
        RadioCamera->ProjectionType=ECameraProjectionMode::Orthographic;
        RadioCamera->OrthoWidth=37.44f;
        RadioCamera->CaptureSource=SCS_FinalColorLDR;
        RadioCamera->PrimitiveRenderMode=ESceneCapturePrimitiveRenderMode::PRM_UseShowOnlyList;
        RadioCamera->ShowOnlyComponent(RadioCase);
        RadioCamera->bCaptureEveryFrame=false;
        RadioCamera->bCaptureOnMovement=false;
        RadioCamera->ShowFlags.SetAtmosphere(false);
        RadioCamera->ShowFlags.SetFog(false);
        RadioCamera->ShowFlags.SetEyeAdaptation(false);
        RadioCamera->ShowFlags.SetMotionBlur(false);
        RadioCamera->ShowFlags.SetBloom(false);
        RadioCamera->RegisterComponent();
        auto Lamp=[&](FVector Pos,float Brightness,FLinearColor Color){
            auto* LightSource=NewObject<UPointLightComponent>(this);
            LightSource->SetWorldLocation(Base+Pos);
            LightSource->SetCastShadows(false);
            LightSource->SetLightColor(Color);
            LightSource->SetAttenuationRadius(110);
            LightSource->SetIntensity(Brightness);
            LightSource->RegisterComponent();
        };
        Lamp(FVector(-18,24,32),12,FLinearColor(1,.88f,.71f));
        Lamp(FVector(30,18,8),8,FLinearColor(.61f,.8f,1));
    }
    const FRotator Angle(-21+Lift*11,-90,0);
    RadioCamera->SetWorldLocationAndRotation(Base+FVector(0,.572,-.52)-Angle.Vector()*65,Angle);
    RadioCamera->CaptureScene();
}
void AStationWalker::RadioInput(float Dt)
{
    auto Key=[this](FKey K){return PC->WasInputKeyJustPressed(K);};
    if(!Story.Radio){OpenLast=false; Lift=0; Drag=-1; return;}
    if(!OpenLast || PuzzleLast!=Story.Puzzle){
        Page=Story.Puzzle?1:0; Scroll=0; Drag=-1;
    }
    OpenLast=true; PuzzleLast=Story.Puzzle;
    if(Lift<1 && !FParse::Param(FCommandLine::Get(),TEXT("nullrhi"))){
        Lift=FMath::Min(1.f,Lift+Dt*6.5f);
        CaptureRadio();
    }
    if(Key(EKeys::Escape)){Story.Radio=false;return;}
    if(Key(EKeys::Tab)){ Page=(Page+1)%3; Drag=-1; }
    int X,Y; PC->GetViewportSize(X,Y);
    float MX=0,MY=0;
    FFaceplate Layout(FVector2D(X,Y),Lift);
    if(Layout.Scale<=0) return;
    bool Cursor=PC->GetMousePosition(MX,MY);
    auto P=(FVector2D(MX,MY)-Layout.Origin)/Layout.Scale;
#if !UE_BUILD_SHIPPING
    if(TestFrame>=140 && TestFrame<=146 && FParse::Param(FCommandLine::Get(),TEXT("StationWidgets"))){
        const int Band=FMath::Min(2,(TestFrame-140)/2);
        P=FVector2D(678+26.5*(Band==0?0:Band==1?3:-2),321+38*Band);
        Cursor=true;
    }
#endif
    bool Click=Cursor && Key(EKeys::LeftMouseButton);
    auto Hit=[&](double A,double B,double W,double H){return Click && P.X>=A && P.X<A+W && P.Y>=B && P.Y<B+H;};
    if(Hit(746,53,98,32)){Story.Radio=false; return;}
    for(int I=0;I<3;I++){
        if(Hit(184+222*I,101,216,42)||Hit(13,218+65*I,110,49)){Page=I;Scroll=0;return;}
    }
    for(int I=0;I<2;I++) if(Hit(1022,155+I*67,56,54)){Page=(Page+2+I*2)%3;return;}
    if(Page!=1 || !Story.Puzzle) Drag=-1;
    if(Page==2){
        int ScrollDelta=Key(EKeys::MouseScrollUp)||Hit(736,168,42,30)?1:Key(EKeys::MouseScrollDown)||Hit(790,168,42,30)?-1:0;
        Scroll=FMath::Clamp(Scroll+ScrollDelta,0,FMath::Max(0,Story.History.Num()-1));
        return;
    }
    bool Accept=Key(EKeys::Enter)||Key(EKeys::SpaceBar);
    int Option=Key(EKeys::One)?0:Key(EKeys::Two)?1:Key(EKeys::Three)?2:-1;
    if(Story.Puzzle){
        if(Page==0 && Hit(196,461,636,43)){Page=1;return;}
        if(Page!=1) return;
        const FKey Keys[]={EKeys::U,EKeys::I,EKeys::O};
        if(!PC->IsInputKeyDown(EKeys::LeftMouseButton)) Drag=-1;
        for(int I=0;I<3;I++){
            float& V=Story.Bands[I];
            if(Hit(561,303+I*38,234,36)) Drag=I;
            if(PC->IsInputKeyDown(Keys[I])) V=FMath::Clamp(V+(PC->IsInputKeyDown(EKeys::LeftShift)||PC->IsInputKeyDown(EKeys::RightShift)?-2:2)*Dt,-4.f,4.f);
            if(Drag==I && Cursor) V=FMath::Clamp(float((P.X-678)/26.5),-4.f,4.f);
        }
        Accept|=Hit(516,461,325,38);
    }else if(Page==0 && Story.Line && Story.Line->HasField(TEXT("choices"))){
        int Count=Story.Line->GetArrayField(TEXT("choices")).Num();
        for(int I=0;I<Count;I++) if(Hit(196,500-42*(Count-I),636,38)) Option=I;
    }else if(Page==0) Accept|=Hit(196,461,636,43);
    if(Story.Mode==TEXT("radio") && (Accept||Option>=0)){
        Story.Advance(Option); Sound(TEXT("click0"),Foot());
    }
}

int32 AStationWalker::PaintRadio(const FGeometry& G,FSlateWindowElementList& Out,int32 Layer) const
{
    const FVector2D Size=G.GetLocalSize();
    FFaceplate Face(Size,Lift);
    auto At=[&](double X,double Y){return Face.Origin+FVector2D(X,Y)*Face.Scale;};
    auto Box=[&](double X,double Y,double W,double H,FLinearColor C,const FSlateBrush* Brush=nullptr){
        FSlateDrawElement::MakeBox(Out,++Layer,G.ToPaintGeometry(FVector2f(W*Face.Scale,H*Face.Scale),FSlateLayoutTransform(FVector2f(At(X,Y)))),
            Brush?Brush:FCoreStyle::Get().GetBrush("WhiteBrush"),Brush?ESlateDrawEffect::IgnoreTextureAlpha:ESlateDrawEffect::None,C);
    };
    auto Text=[&](double X,double Y,FString S,double Height,FLinearColor C){
        FSlateDrawElement::MakeText(Out,++Layer,G.ToPaintGeometry(FVector2f(900,70),FSlateLayoutTransform(FVector2f(At(X,Y)))),
            S,FCoreStyle::GetDefaultFontStyle("Regular",FMath::RoundToInt(Height*Face.Scale*.76)),ESlateDrawEffect::None,C);
    };
    auto Color=[](const TCHAR* Hex){return FLinearColor::FromSRGBColor(FColor::FromHex(Hex));};
    const auto Dark=Color(TEXT("102a43")),LCD=Color(TEXT("a7ddf6")),Green=Color(TEXT("79f6dc")),Gold=Color(TEXT("dfb778")),White=Color(TEXT("e5e3dc"));
    Box(-3000,-3000,6000,6000,FLinearColor::Black);
    if(RadioTarget) Box(-300,-75,1440,760,FLinearColor::White,&RadioBrush);
    Box(172,42,684,488,LCD);
    for(int I=0;I<5;I++) Box(192+I*6,80-(8+I*4),3,8+I*4,Dark);
    Text(236,56,TEXT("ОРИОН   /   РС-04"),21,Dark);
    Text(552,60,Story.Puzzle?(Story.Score()>=85?TEXT("СИГНАЛ НАЙДЕН"):TEXT("ПОМЕХИ")):Story.Mode==TEXT("radio")?TEXT("ПРИЁМ"):TEXT("ОЖИДАНИЕ"),16,Dark);
    Box(746,53,98,32,Dark);Text(760,60,TEXT("R   ВЫХОД"),14,LCD);
    const TCHAR* Tabs[]={TEXT("СВЯЗЬ"),TEXT("СИГНАЛ"),TEXT("ЖУРНАЛ")};
    for(int I=0;I<3;I++){
        Box(184+222*I,101,216,42,Page==I?Dark:Color(TEXT("83bbd7")));
        Text(251+222*I,110,Tabs[I],18,Page==I?LCD:Dark);
    }
    Box(20,239+65*Page,6,6,Green);
    Box(184,162,Page==1?315:660,356,Color(TEXT("122f49")));
    int Bottom=505;
    if(Page==1){
        Text(201,176,TEXT("НАСТРОЙКА ПРИЁМА"),16,Gold);
        Box(201,206,280,1,LCD);
        if(Story.Puzzle){
            Text(201,222,TEXT("Совместите зелёную волну"),18,White);
            Text(201,247,TEXT("с пунктирным эталоном."),18,White);
            Text(201,286,TEXT("Перетащите ползунки ЛКМ"),17,LCD);
            Text(201,310,TEXT("или удерживайте U, I, O."),17,LCD);
            Text(201,343,TEXT("Shift уменьшает уровень."),17,LCD);
            Text(201,470,Story.Score()>=85?TEXT("Канал готов"):TEXT("Идёт настройка…"),17,Green);
        }else Text(201,235,TEXT("Связь устойчива"),19,Green);
        Box(512,162,332,134,Color(TEXT("081f35")));
        Text(524,170,TEXT("– –  ЭТАЛОН"),14,White);Text(672,170,TEXT("━━  РЕЗУЛЬТАТ"),14,Green);
        for(int I=0;I<13;I++) Box(522+26*I,193,1,95,Color(TEXT("18384d")));
        for(int I=0;I<5;I++) Box(522,193+23*I,312,1,Color(TEXT("31516b")));
        TArray<FVector2D> Result,Target;
        for(int I=0;I<=240;I++){
            float A=I*2*PI/240,V=0;
            for(int J=0;J<3;J++) V+=Story.Bands[J]*FMath::Sin(A*(J+1));
            Result.Add(At(522+I*1.3,240-4*V));
            Target.Add(At(522+I*1.3,240-4*(3*FMath::Sin(A*2)-2*FMath::Sin(A*3))));
            if(I%10==5) FSlateDrawElement::MakeLines(Out,++Layer,G.ToPaintGeometry(),Target,ESlateDrawEffect::None,White,true,2);
            if(I%10==9) Target.Reset();
        }
        FSlateDrawElement::MakeLines(Out,++Layer,G.ToPaintGeometry(),Result,ESlateDrawEffect::None,Green,true,2.5);
        for(int I=0;I<3;I++){
            int Y=321+I*38;
            Text(529,Y-11,FString::Chr(TEXT("UIO")[I]),17,Dark);
            Box(572,Y-3,212,6,Dark);
            for(int J=0;J<9;J++) Box(572+26.5*J,Y-8,1,16,Dark);
            double X=678+Story.Bands[I]*26.5;
            Box(X-7,Y-12,14,24,Drag==I?Gold:Dark);Box(X-1,Y-7,2,14,LCD);
            Text(796,Y-10,FString::Printf(TEXT("%+.1f"),Story.Bands[I]),16,Dark);
        }
        Text(518,414,FString::Printf(TEXT("Совпадение  %d%%    /    Нужно  85%%"),int(Story.Score())),16,Dark);
        Box(518,440,321,7,Color(TEXT("5587a1")));Box(518,440,Story.Score()*3.21,7,Dark);Box(791,437,2,13,Gold);
        if(Story.Puzzle && Story.Score()>=85){Box(516,461,325,38,Dark);Text(566,469,TEXT("Принять   [Enter]"),18,Green);}
        return Layer;
    }
    if(Page==2){
        Text(200,173,FString::Printf(TEXT("АРХИВ   /   %02d    •    Колесо для прокрутки"),Story.History.Num()),16,LCD);
        Text(750,170,TEXT("↑       ↓"),20,Green);
    }else if(!Story.Puzzle && Story.Mode==TEXT("radio") && Story.Line && Story.Line->HasField(TEXT("choices"))){
        auto& Options=Story.Line->GetArrayField(TEXT("choices"));
        for(int I=Options.Num()-1;I>=0;--I){
            Bottom=500-42*(Options.Num()-I);
            Box(196,Bottom,636,38,LCD);
            auto Caption=FString::FromInt(I+1)+TEXT(".  ")+StationData::Str(Options[I]->AsObject(),TEXT("text"));
            Text(208,Bottom+9,Caption,FMath::Min(18.,990./Caption.Len()),Dark);
        }
    }else if(Story.Mode==TEXT("radio")){
        Bottom=448;Box(196,461,636,43,LCD);
        Text(392,471,Story.Puzzle?TEXT("К настройке сигнала"):TEXT("Далее   [Пробел]"),18,Dark);
    }
    if(Story.History.IsEmpty()) Text(203,257,TEXT("Нет сообщений"),18,LCD);
    for(int I=Story.History.Num()-1-(Page==2?Scroll:0);I>=0;I--){
        FString Who,Body;
        Story.History[I].Split(TEXT("    "),&Who,&Body);
        TArray<FString> Rows;
        while(Body.Len()>55){
            int Break=Body.Left(56).Find(TEXT(" "),ESearchCase::CaseSensitive,ESearchDir::FromEnd);
            if(Break<1) Break=55;
            Rows.Add(Body.Left(Break)); Body=Body.Mid(Break).TrimStart();
        }
        Rows.Add(Body);
        Bottom-=Rows.Num()*23+38;
        if(Bottom<(Page==2?198:159)) break;
        Text(202,Bottom+6,Who.ToUpper(),16,Green);
        if(Page==2) Text(736,Bottom+6,FString::Printf(TEXT("№ %03d"),I+1),15,LCD);
        for(int J=0;J<Rows.Num();J++) Text(202,Bottom+28+23*J,Rows[J],18,White);
    }
    return Layer;
}
