#include "StationMode.h"
#include "Blueprint/WidgetTree.h"
#include "Components/CanvasPanel.h"
#include "Rendering/DrawElements.h"
#include "Framework/Application/SlateApplication.h"
#include "Fonts/FontMeasure.h"
#include "Fonts/CompositeFont.h"
#include "Styling/CoreStyle.h"
#include "Brushes/SlateRoundedBoxBrush.h"
#include "Engine/World.h"
#include "Engine/Texture2D.h"
#include "Components/SpotLightComponent.h"

namespace ParallelUI {
using C=FLinearColor;
C Ink(const TCHAR* Hex,float A=1.f){auto V=C::FromSRGBColor(FColor::FromHex(Hex));V.A=A;return V;}
const C Charcoal=Ink(TEXT("211D19")),Paper=Ink(TEXT("F5F4F0")),Ochre=Ink(TEXT("E5A76A")),Silk=Ink(TEXT("DFCEB4")),Ash=Ink(TEXT("C4B8A7")),Rust=Ink(TEXT("C28B50")),Dark=Ink(TEXT("171513"));
C Tint(C V,float A){V.A=A;return V;}
struct FFrame {
    FVector2D Size,Origin;
    float Scale;
    explicit FFrame(const FGeometry& G){
        Size=G.GetLocalSize();Scale=FMath::Max(.01f,float(FMath::Min(Size.X/1920.,Size.Y/1080.)));
        Origin=(Size-FVector2D(1920,1080)*Scale)*.5;
    }
    FVector2D To(float X,float Y)const{return Origin+FVector2D(X,Y)*Scale;}
    FVector2D Back(FVector2D Position)const{return (Position-Origin)/Scale;}
};
struct FPlate: FFrame {
    const FGeometry& Geo;
    FSlateWindowElementList& Out;
    int32 Layer;
    AStationWalker& W;
    const F48Shell& S;
    FPlate(const FGeometry& G,FSlateWindowElementList& O,int32 L,AStationWalker& Actor)
        :FFrame(G),Geo(G),Out(O),Layer(L),W(Actor),S(W.Shell){}
    void Box(float X,float Y,float Width,float Height,C Color){
        if(Width<=0||Height<=0||Color.A<=.001f)return;
        FSlateDrawElement::MakeBox(Out,++Layer,Geo.ToPaintGeometry(FVector2f(Width*Scale,Height*Scale),
            FSlateLayoutTransform(FVector2f(To(X,Y)))),FCoreStyle::Get().GetBrush("WhiteBrush"),ESlateDrawEffect::None,Color);
    }
    void Fill(C Color){Box(-4000,-1600,10000,4500,Color);}
    void Line(TArray<FVector2D> V,C Color,float Weight=2.f){
        if(V.Num()<2)return;
        for(auto& P:V)P=To(P.X,P.Y);
        FSlateDrawElement::MakeLines(Out,++Layer,Geo.ToPaintGeometry(),V,ESlateDrawEffect::None,Color,true,Weight*Scale);
    }
    void Circle(float X,float Y,float Radius,C Color,float Width=2,float Portion=1){
        TArray<FVector2D> V;
        for(int I=0;I<=40;I++){float A=2*PI*I/40*Portion;V.Add(FVector2D(X+Radius*FMath::Sin(A),Y-Radius*FMath::Cos(A)));}
        Line(MoveTemp(V),Color,Width);
    }
    void Fade(bool Horizontal,float A,float B,float End=1.f){
        FVector2f P(Size.X,Size.Y);
        TArray<FSlateGradientStop> Stops;
        Stops.Emplace(FVector2f(0,0),Tint(Charcoal,A));
        Stops.Emplace(P*End,Tint(Charcoal,B));
        FSlateDrawElement::MakeGradient(Out,++Layer,Geo.ToPaintGeometry(),MoveTemp(Stops),Horizontal?Orient_Vertical:Orient_Horizontal);
    }
    FSlateFontInfo Font(float Height,bool Bold,bool Black=false)const{
        float Pt=FMath::Max(8.f,FMath::RoundToFloat(Height*Scale*.756f));
        if(Black){
            static TSharedPtr<const FCompositeFont> Face=MakeShared<FCompositeFont>(FName(TEXT("Black")),
                FPaths::ProjectContentDir()/TEXT("Data/Fonts/Oswald-Bold.ttf"),EFontHinting::Default,EFontLoadingPolicy::LazyLoad);
            auto F=FSlateFontInfo(Face,Pt,TEXT("Black"));F.LetterSpacing=18;return F;
        }
        return FCoreStyle::GetDefaultFontStyle(Bold?"Bold":"Regular",int(Pt));
    }
    FVector2D Extent(const FString& Value,const FSlateFontInfo& F)const{
        return FVector2D(FSlateApplication::Get().GetRenderer()->GetFontMeasureService()->Measure(Value,F))/Scale;
    }
    void Text(float X,float Y,const FString& Value,float Height,C Color,bool Bold=false,float MaxWidth=0,float Align=0,bool Mark=false){
        if(Value.IsEmpty())return;
        auto F=Font(Height,Bold,Mark);
        FVector2D Measure=Extent(Value,F);
        float Fit=MaxWidth>0 ? FMath::Min(1.,double(MaxWidth)/FMath::Max(1.,Measure.X)):1;
        if(Mark && MaxWidth<0)Fit=-MaxWidth/float(FMath::Max(1.,Measure.X));
        float Offset=Align*Fit*Measure.X;
        auto Paint=Geo.ToPaintGeometry(FVector2f((Measure.X+12)*Scale,(Measure.Y+10)*Scale),
            FSlateLayoutTransform(FVector2f(To(X-Offset,Y))),FSlateRenderTransform(FScale2D(Fit,1)),FVector2f::ZeroVector);
        FSlateDrawElement::MakeText(Out,++Layer,Paint,Value,F,ESlateDrawEffect::None,Color);
    }
    TArray<FString> Wrap(const FString& Value,float Width,float Height){
        TArray<FString> Lines,Paragraphs;
        Value.ParseIntoArrayLines(Paragraphs,true);
        const auto F=Font(Height,false);
        for(const auto& P:Paragraphs){
            if(Extent(P,F).X<=Width){Lines.Add(P);continue;}
            TArray<FString> Words;P.ParseIntoArrayWS(Words);FString L;
            for(const auto& Word:Words){
                FString Test=L.IsEmpty()?Word:L+TEXT(" ")+Word;
                if(!L.IsEmpty() && Extent(Test,F).X>Width){Lines.Add(L);L=Word;}else L=Test;
            }
            if(!L.IsEmpty())Lines.Add(L);
        }
        return Lines;
    }
    void Brand(float X,float Y,float Size48,C Color){
        Text(X,Y,TEXT("48 ПАРАЛЛЕЛЬ"),170*Size48,Color,true,970*Size48,0,true);
    }
    void Header(const FString& Name){
        Brand(157,27,.152f,Ochre);
        Text(154,58,Name.ToUpper(),69,Paper,true,1380,0,true);
        Box(158,174,1586,1,Tint(Silk,.3f));Box(158,172,78,4,Rust);
    }
    void Art(bool Subpage){
        Fill(Dark);
        if(!W.Poster){Decor();return;}
        FSlateBrush Image;
        Image.SetResourceObject(W.Poster.Get());Image.DrawAs=ESlateBrushDrawType::Image;
        const float Aspect=float(W.Poster->GetSizeX())/W.Poster->GetSizeY();
        const float Width=FMath::Min(1920.f,1080.f*Aspect);
        const float Height=Width/Aspect;
        const float Drift=S.Live.Calm||Subpage?1.f:1.f+.006f*(1.f-FMath::Cos(S.Elapsed*.14f));
        auto P=Geo.ToPaintGeometry(FVector2f(Width*Scale*Drift,Height*Scale*Drift),
            FSlateLayoutTransform(FVector2f(To(960-Width*Drift*.5f,540-Height*Drift*.5f))));
        FSlateDrawElement::MakeBox(Out,++Layer,P,&Image,ESlateDrawEffect::None,C::White);
        if(Subpage){Fill(Ink(TEXT("181410"),.83f));return;}
        if(S.Rows.Num() && S.Rows[0].Y>900){
            TArray<FSlateGradientStop> Base;
            Base.Emplace(FVector2f(0,0),Tint(Dark,0));
            Base.Emplace(FVector2f(0,825*Scale),Tint(Dark,.09f));
            Base.Emplace(FVector2f(0,1020*Scale),Tint(Dark,.85f));
            FSlateDrawElement::MakeGradient(Out,++Layer,P,MoveTemp(Base),Orient_Horizontal);
            return;
        }
        TArray<FSlateGradientStop> Stops;
        Stops.Emplace(FVector2f(0,0),Tint(Dark,.53f));
        Stops.Emplace(FVector2f(296*Scale,0),Tint(Dark,.33f));
        Stops.Emplace(FVector2f(731*Scale,0),Tint(Dark,0));
        FSlateDrawElement::MakeGradient(Out,++Layer,P,MoveTemp(Stops),Orient_Vertical);
    }
    void FrontRow(const F48Entry& R,bool Selected,bool Pressed){
        const bool Across=R.Y>900;
        const double Delay=.073*(&R-S.Rows.GetData());
        const float Show=S.Live.Calm || Pressed?1.f:FMath::SmoothStep(Delay,Delay+.33,FPlatformTime::Seconds()-S.Born);
        const float K=Selected?FMath::SmoothStep(0.,.16,FPlatformTime::Seconds()-S.FocusAt):0.f;
        const float X=R.X+(Across?R.W*.5f:26+K*14);
        const float Y=R.Y+(Pressed?7:4)+8*(1-Show);
        const float Align=Across?.5f:0;
        const float H=Across?32:36;
        C Tone=Pressed?Ochre:Selected?Ink(TEXT("FFE2AA")):Paper;
        if(!Across && Selected){
            Box(R.X,Y+25,14+K*18,3,Tint(Ochre,Show));
        }
        if(Across && Selected){
            const float Span=R.W*(.39f+.32f*K);
            Box(X-Span*.5f,Y+54,Span,3,Ochre);
        }
        FString Label=FText::FromString(R.Label).ToUpper().ToString();
        Text(X+1,Y+2,Label,H,Tint(Dark,.76f*Show),true,R.W-60,Align,true);
        Text(X,Y,Label,H,Tint(Tone,Show),true,R.W-60,Align,true);
    }
    void Decor(){
        Fill(Ink(TEXT("111813"),.12f));
        float Left=-Origin.X/Scale;
        float Span=Origin.X/Scale+1340;
        TArray<FSlateGradientStop> G;
        G.Emplace(FVector2f(0,0),Ink(TEXT("141411"),.985f));
        G.Emplace(FVector2f(Scale*(380-Left),0),Ink(TEXT("181610"),.86f));
        G.Emplace(FVector2f(Scale*(770-Left),0),Ink(TEXT("221F18"),.54f));
        G.Emplace(FVector2f(Scale*Span,0),Ink(TEXT("282621"),0));
        FSlateDrawElement::MakeGradient(Out,++Layer,Geo.ToPaintGeometry(FVector2f(Span*Scale,Size.Y),
            FSlateLayoutTransform(FVector2f::ZeroVector)),MoveTemp(G),Orient_Vertical);
        Fade(false,.01f,.31f);
    }
    void Entries(){
        for(int I=0;I<S.Rows.Num();I++){
            const auto& R=S.Rows[I];
            const bool Selected=S.Focus==I,Pressed=S.HoldRow==I,Tab=R.Id==TEXT("tab");
            float X=R.X,Y=R.Y,H=R.H,Width=R.W;
            if(S.Screen==E48Page::Main){FrontRow(R,Selected,Pressed);continue;}
            bool IsActiveTab=Tab&&S.Tab==R.Index;
            bool Option=S.Screen==E48Page::Options;
            const bool Action=!Tab&&!R.Adjustable && (Option||S.Screen==E48Page::Confirm||S.Screen==E48Page::Video||S.Screen==E48Page::Controls||S.Screen==E48Page::About);
            if(Selected){
                Box(X,Y,Width,H,Tint(Ochre,Pressed?.48f:Action?.24f:.12f));
                if(!Tab)Box(X,Y+2,4,H-4,Ochre);
            }else if(Action||Tab)Box(X,Y,Width,H,Tint(Paper,.046f));
            if(R.Adjustable)Box(X,Y+H,Width,1,Tint(Silk,.16f));
            if(IsActiveTab)Box(X,Y+H-3,Width,3,Ochre);
            C Color=Selected||IsActiveTab?Ochre:Paper;
            if(R.Adjustable){
                Text(X+23,Y+15,R.Label,26,Selected?Paper:Silk,false,Tab?Width-50:380);
                if(S.Tab==1){
                    Box(X+400,Y+30,276,4,Tint(Ash,.24f));
                    Box(X+400,Y+30,276*S.Pending.Volume[R.Index],4,Ochre);
                    Box(X+397+276*S.Pending.Volume[R.Index],Y+20,6,24,Ochre);
                    Text(X+757,Y+17,R.Value,23,Color,true,70,1);
                }else{
                    Text(X+589,Y+15,R.Value,26,Color,true,284,.5f);
                    if(Selected){
                        Line({{X+432,Y+25},{X+425,Y+32},{X+432,Y+39}},Ochre,2.4f);
                        Line({{X+743,Y+25},{X+750,Y+32},{X+743,Y+39}},Ochre,2.4f);
                    }
                }
            }else if(Option||S.Screen==E48Page::Confirm||S.Screen==E48Page::Video||S.Screen==E48Page::Controls||S.Screen==E48Page::About){
                Text(X+Width*.5f,Y+(Tab?9:13)+(Pressed?3:0),Tab?R.Label.ToUpper():R.Label,Tab?30:27,Color,true,Width-42,.5f,Tab);
            }else{
                float Offset=Selected?44:23;
                if(Selected)Line({{X+19,Y+26},{X+26,Y+33},{X+19,Y+40}},Ochre,2.5);
                Text(X+Offset,Y+7,R.Label.ToUpper(),32,Color,true,Width-Offset-18,0,true);
            }
        }
    }
    void Menu(){
        using Page=E48Page;
        const double Now=FPlatformTime::Seconds();
        if(S.Screen==Page::Loading || W.Panel->Starting){
            Fill(Charcoal);Brand(136,363,.82f,Ochre);
            Box(142,610,65,3,Ochre);Text(231,594,TEXT("Загрузка долины…"),27,Paper);return;
        }
        if(S.Screen==Page::Main || S.Screen==Page::Pause || S.Screen==Page::Finish || S.Screen==Page::Failure){
            if(S.Screen==Page::Main)Art(false);
            else{
                Decor();
                Brand(137,90,.22f,Ochre);
                auto Title=S.Screen==Page::Pause?TEXT("Пауза"):S.Screen==Page::Finish?TEXT("Осмотр завершён"):TEXT("Связь прервалась");
                Text(134,148,FString(Title).ToUpper(),83,Paper,true,842,0,true);
                Box(145,290,70,3,Ochre);
                if(S.Screen==Page::Finish){
                    Text(143,376,TEXT("Дозор принял доклад."),36,Paper,true,850);
                    Text(143,458,TEXT("Насосная пуста. Последняя запись в журнале"),30,Silk,false,795);
                    Text(143,505,TEXT("сделана в шесть утра. Подписи сменщика нет."),30,Silk,false,795);
                    Text(143,552,TEXT("Вторая бригада ушла до нашего приезда."),30,Silk,false,795);
                }else if(S.Screen==Page::Failure){
                    Text(143,389,TEXT("Дозор потерял ваш сигнал в тумане."),33,Paper,true,765);
                    Text(143,457,TEXT("Сверяйтесь с картой и следите за откликом."),28,Silk,false,765);
                }
            }
        }else if(S.Screen==Page::Confirm||S.Screen==Page::Video){
            if(S.InFront)Art(true);else Fill(Tint(Charcoal,.72f));
            Box(452,329,1016,413,Ink(TEXT("24231E"),.99f));
            Box(530,393,54,3,Ochre);
            if(S.Screen==Page::Video){
                Text(530,436,TEXT("Сохранить режим экрана?"),42,Paper,true,864);
                const int32 Remaining=FMath::Max(0,FMath::CeilToInt(float(S.Deadline-Now)));
                Text(530,521,FString::Printf(TEXT("Возврат через %d сек."),Remaining),26,Silk);
            }else Text(530,435,S.Question,37,Paper,true,868);
        }else{
            if(S.InFront)Art(true);else Fill(Ink(TEXT("181915"),.95f));
            if(S.Screen==Page::Options){
                Header(TEXT("Настройки"));
                if(S.Tab==1){
                    Text(1004,321,TEXT("Звуки долины"),36,Paper,true);
                    Text(1004,400,TEXT("Общая громкость влияет на все группы."),26,Silk);
                    Text(1004,447,TEXT("Громкость рации и детектора регулируется отдельно."),26,Silk,false,726);
                }
                if(S.Tab==3){
                    Box(987,321,739,234,Tint(Charcoal,S.Pending.Solid?1:.73));
                    Air(1020,365,Ochre);Text(1048,350,TEXT("ДОЗОР"),20,Ochre,true,230,0,true);
                    Text(1020,408,TEXT("Приём. Как слышно?"),W.DialoguePixels*S.Pending.TextScale,Paper,false,657);
                    Text(1020,489,TEXT("Пример субтитров"),22,Ash);
                }
                if(S.Tab==0&&S.Pending.Window==1)
                    Text(184,393,TEXT("Используется разрешение рабочего стола"),23,Ash);
                if(S.Status.IsEmpty()||Now>=S.MessageEnd)
                    Text(163,849,TEXT("Tab    Раздел       Стрелки    Выбор и изменение       Enter    Принять       Esc    Отмена"),21,Ash,false,1500);
            }else if(S.Screen==Page::Controls){
                Header(TEXT("Управление"));
                auto Row=[&](int Id,int Column,FString A,FString B){
                    float X=158+Column*814,Y=222+Id*56;
                    Text(X,Y,A,25,Ochre,true,223);Text(X+246,Y,B,25,Paper,false,526);
                };
                Row(0,0,S.Legend(),TEXT("Движение относительно камеры"));
                Row(1,0,S.KeyName(E48Action::Run),TEXT("Бег"));
                Row(2,0,TEXT("Мышь  /  Колесо"),TEXT("Поворот героя  /  Расстояние камеры"));
                Row(3,0,S.KeyName(E48Action::Interact),TEXT("Взаимодействие, осмотр двери"));
                Row(4,0,S.KeyName(E48Action::Radio),TEXT("Рация и журнал связи"));
                Row(5,0,S.KeyName(E48Action::Map),TEXT("Карта местности"));
                Row(6,0,S.KeyName(E48Action::Lamp),TEXT("Фонарь"));
                Row(7,0,S.KeyName(E48Action::Scanner),TEXT("Выбрать детектор"));
                Row(8,0,TEXT("2  /  3  /  X"),TEXT("Светлая и красная метки, убрать"));
                Row(9,0,TEXT("Esc  /  K"),TEXT("Пауза  /  Настройки"));
                Row(0,1,TEXT("Пробел  /  1–3"),TEXT("Далее  /  Ответить собеседнику"));
                Row(1,1,TEXT("U  I  O"),TEXT("Ответ по связи или настройка волн"));
                Row(2,1,TEXT("Shift  +  U  I  O"),TEXT("Уменьшить амплитуду"));
                Row(3,1,TEXT("Tab"),TEXT("Сменить страницу рации"));
                Row(4,1,TEXT("ЛКМ"),TEXT("Осмотр детали, поворот замка"));
                Row(5,1,TEXT("ПКМ"),TEXT("Выйти из осмотра"));
                Row(6,1,TEXT("Мышь"),TEXT("Повернуть зеркальце"));
                Row(7,1,TEXT("Enter"),TEXT("Осмотреть зеркалом"));
                Row(8,1,TEXT("H"),TEXT("Показать или скрыть отклик"));
            }else{
                Header(TEXT("О проекте"));Brand(154,204,.83f,Ochre);
                Text(162,479,TEXT("Туман затянул дорогу к старой насосной."),37,Paper,true,1530);
                Text(162,550,TEXT("Оператор сообщил о происшествии. Доберитесь до станции,"),32,Silk,false,1480);
                Text(162,600,TEXT("поговорите с оператором и выясните, что случилось у входа."),32,Silk,false,1480);
                Text(162,755,TEXT("Версия 0.4.8       /       Unreal Engine       /       Roboto © Google, 2012. Apache License 2.0"),22,Ash,false,1500);
                Text(162,798,TEXT("Oswald © The Oswald Project Authors, 2016. SIL OFL 1.1     /     Power Pole © Octooooo. CC BY 4.0"),21,Ash,false,1500);
                Text(162,841,TEXT("Все игровые действия условны."),21,Ash);
            }
        }
        Entries();
        if(Now<S.MessageEnd && !S.Status.IsEmpty())Text(163,S.Screen==Page::Options?850:899,S.Status,24,Ochre,true,1500);
        if(S.Screen==Page::Main && !S.Live.Calm)Fill(Tint(Dark,.96f*(1-FMath::SmoothStep(0.,.52,Now-S.Born))));
    }
    FVector2D Project(FVector P)const{
        int X=0,Y=0;W.PC->GetViewportSize(X,Y);
        FVector2D V;
        if(!W.PC->ProjectWorldLocationToScreen(P,V,true) || X<1 || Y<1)return FVector2D(-6000,-6000);
        return Back(FVector2D(V.X*Size.X/X,V.Y*Size.Y/Y));
    }
    void Map(){
        Fill(Ink(TEXT("151710"),.8f));
        Box(192,111,1536,857,Ink(TEXT("D6C7AB")));
        const C Pencil=Ink(TEXT("3E4135")),Clay=Ink(TEXT("9D5133"));
        auto Proj=[](FVector V){return FVector2D(267+V.Y*.0525,918-V.X*.0525);};
        for(int I=0;I<=10;I++)Box(267+105*I,179,1,740,Tint(Pencil,.18f));
        for(int I=0;I<=7;I++)Box(267,183+105*I,1050,1,Tint(Pencil,.18f));
        static auto RoadBook=StationData::Read(TEXT("valley_roads.json"));
        for(const auto& KV:RoadBook->Values){
            TArray<FVector2D> V;
            for(const auto& A:KV.Value->AsArray())V.Add(Proj(StationData::Vector(A)));
            Line(MoveTemp(V),Tint(Pencil,.62f),KV.Key==TEXT("ascent")?5:3);
        }
        Box(956,269,199,179,Tint(Pencil,.16f));
        Box(1036,330,68,43,Tint(Pencil,.59f));
        Text(973,277,TEXT("НАСОСНАЯ"),19,Pencil,true);
        Text(672,562,TEXT("Штакетник"),20,Pencil);
        Text(322,848,TEXT("Машина"),20,Pencil);
        auto At=Proj(W.Foot()),Aim=Proj(W.Stage<6?W.Goals[6]:W.Survey.Target);
        if(W.Story.Events.Contains(TEXT("mission_received"))){
            Circle(Aim.X,Aim.Y,31,Clay,3);Circle(Aim.X,Aim.Y,38,Tint(Clay,.6f),1.4f);
        }
        for(int I=0;I<W.MarkPos.Num();I++){
            auto P=Proj(W.MarkPos[I]);Box(P.X-4,P.Y-4,9,9,W.MarkTypes[I]==3?Clay:Paper);
        }
        Circle(At.X,At.Y,12,Pencil,5);Box(At.X-4,At.Y-4,8,8,Pencil);
        Text(1386,188,TEXT("ДОЛИНА"),32,Pencil,true);
        Box(1388,253,260,2,Pencil);
        Circle(1405,314,10,Pencil,4);Text(1438,298,TEXT("Вы здесь"),24,Pencil);
        Circle(1405,379,15,Clay,3);Text(1438,364,TEXT("Цель"),24,Pencil);
        Box(1388,443,34,4,Pencil);Text(1438,427,TEXT("Дороги"),24,Pencil);
        Text(1390,733,TEXT("Верх карты"),23,Pencil);
        Text(1390,771,TEXT("повёрнут к склону."),23,Pencil);
        Text(1390,858,S.KeyName(E48Action::Map)+TEXT("    Свернуть"),25,Clay,true);
    }
    void Glyph(int I,FVector2D At,bool Complete){
        C Gold=Complete?Paper:Ochre;
        const double X=At.X,Y=At.Y;
        Circle(X,Y,23,Tint(Dark,.94f),22);
        if(I==0||I==4)Circle(X,Y,13,Gold,3);
        if(I==1||I==5)Line({{X,Y-15},{X-15,Y+12},{X+15,Y+12},{X,Y-15}},Gold,3);
        if(I==2||I==6)Line({{X,Y-16},{X+15,Y},{X,Y+16},{X-15,Y},{X,Y-16}},Gold,3);
        if(I==3||I==7)Line({{X-13,Y-12},{X+13,Y-12},{X+13,Y+12},{X-13,Y+12},{X-13,Y-12}},Gold,3);
        if(I>=4)Box(X-2,Y-21,4,42,Gold);
    }
    void Puzzle(){
        auto& Q=W.Survey;
        for(int I=0;I<Q.Locations.Num();I++){
            auto At=Project(Q.Locations[I]+FVector(0,0,5));
            bool Hot=Q.Hover==I,Marked=Q.Pairs.Contains(I);
            if(Q.IsUp(I) && (Q.LastTouch!=I||Q.Stroke<.43f))Glyph(Q.Cards[I],At,Marked);
            else{
                Circle(At.X,At.Y,8,Tint(Charcoal,.88f),7);
                Circle(At.X,At.Y,7,Hot?Ochre:Paper,3);
            }
            if(Hot||I==Q.FocusId)Circle(At.X,At.Y,38,Hot?Ochre:Tint(Silk,.55f),Hot?3.5f:1.75f);
            if(Marked)Line({At+FVector2D(14,24),At+FVector2D(21,30),At+FVector2D(35,15)},Ochre,4);
        }
    }
    void Location(){
        const float T=S.TitleAge;
        float Opacity=FMath::SmoothStep(.14f,.5f,T)*(1-FMath::SmoothStep(3.43f,5.24f,T));
        Fill(Tint(Dark,.18f*Opacity));
        bool Stack=false;
#if !UE_BUILD_SHIPPING
        Stack=FParse::Param(FCommandLine::Get(),TEXT("HeroStack"));
#endif
        float Lift=S.Live.Calm?0.f:8.f*(1-FMath::SmoothStep(0.f,1.f,T));
        auto Title=[&](const FString& Label,float Y,float H,float Width){
            const auto E=Extent(Label,Font(H,true,true));
            Text(960,Y-E.Y*.5f+Lift,Label,H,Tint(Paper,Opacity),true,-Width,.5f,true);
        };
        if(Stack){Title(TEXT("СТАРАЯ"),391,285,1120);Title(TEXT("НАСОСНАЯ"),664,285,1520);}
        else Title(TEXT("СТАРАЯ НАСОСНАЯ"),523,211,1570);
    }
#include "StationHUD.inl"
};
}
int F48Dialogue::Hit(FVector2D Position,float Scale)const
{
    if(Position.X<Left+24 || Position.X>=Left+Width-24)return INDEX_NONE;
    const int Row=FMath::FloorToInt((Position.Y-ReplyTop(Scale))/Step(Scale));
    return Replies.IsValidIndex(Row)?Row:INDEX_NONE;
}
void F48Dialogue::Input(AStationWalker& Actor)
{
    auto& Story=Actor.Story;
    auto& Shell=Actor.Shell;
    auto* PC=Actor.PC.Get();
    auto Key=[PC](FKey K){return PC->WasInputKeyJustPressed(K);};
    const bool Confirm=Key(EKeys::Enter)||Key(EKeys::SpaceBar);
    const bool Click=Key(EKeys::LeftMouseButton);
    if(!Story.HasChoices()){
        const bool Answer=Story.Id==TEXT("call") && Story.Index==0;
        if(!Confirm && !Click && !(Answer && Key(Shell.Binding(E48Action::Radio))))return;
        if(Answer){Story.Radio=true;Actor.Page=1;Actor.OpenLast=false;}
        Story.Advance();
        Shell.Cue(TEXT("Select"));
        return;
    }
    const int Count=Replies.Num();
    if(!Count)return;
    int Hover=INDEX_NONE;
    int X=0,Y=0;PC->GetViewportSize(X,Y);
    float MX=0,MY=0;
    const double Factor=FMath::Min(X/1920.,Y/1080.);
    if(Factor>0 && PC->GetMousePosition(MX,MY)){
        const FVector2D At=(FVector2D(MX,MY)-FVector2D(X,Y)*.5)/Factor+FVector2D(960,540);
        const float Shift=Shell.Live.Calm?0.f:14*(1-FMath::SmoothStep(0.f,1.f,Fade));
        Hover=Hit(At-FVector2D(0,Shift),Shell.Live.TextScale);
        if(Hover!=INDEX_NONE && At!=Pointer)Focus=Hover;
        Pointer=At;
    }
    if(Key(EKeys::Up))Focus=(Focus+Count-1)%Count;
    if(Key(EKeys::Down)||Key(EKeys::Tab))Focus=(Focus+1)%Count;
    int Selected=Click?Hover:Confirm?Focus:INDEX_NONE;
    const FKey Numbers[]={EKeys::One,EKeys::Two,EKeys::Three,EKeys::Four};
    for(int I=0;I<UE_ARRAY_COUNT(Numbers);I++)if(Key(Numbers[I]))Selected=I;
    if(!Replies.IsValidIndex(Selected))return;
    Focus=Selected;
    Story.Advance(Selected);
    Shell.Cue(TEXT("Confirm"));
}
void F48Feed::Update(AStationWalker& Actor,float Dt)
{
    auto& Panel=*Actor.Panel;
    auto& Story=Actor.Story;
    Age+=Dt;GoalAge+=Dt;
    if(Panel.Top!=Objective){Objective=Panel.Top;GoalAge=0;}
    // Design units, independent of OS scale and resolution. Filter the root, never the animated skull.
    int X=0,Y=0;Actor.PC->GetViewportSize(X,Y);
    const double Factor=FMath::Min(X/1920.,Y/1080.);
    FVector2D V;
    if(Factor>0 && Actor.PC->ProjectWorldLocationToScreen(Actor.Foot()+FVector(0,0,188),V,true)){
        V=(V-FVector2D(X,Y)*.5)/Factor+FVector2D(960,540);
        Head=(Head.X<0 || (V-Head).SizeSquared()>260*260 || Actor.Shell.Live.Calm)?V:
            FMath::Lerp(Head,V,1.-FMath::Exp(-28.*Dt));
    }
    const bool Script=Story.Line && !Actor.Survey.Busy();
    const bool Full=Script?Story.FullDialogue():!Panel.Who.IsEmpty() && (Actor.Survey.Busy() || Actor.Ending.Busy());
    // Keep the last full line for its exit animation. Never mix the two surfaces.
    Dialogue.Fade=FMath::Clamp(Dialogue.Fade+Dt*(Full?5.f:-6.f),0.f,1.f);
    if(!Full && Dialogue.Fade>0)return;
    if(!Full && !Dialogue.Line.Speaker.IsEmpty()){
        // A selected radio answer is already in the journal. Keep it as context
        // above the next incoming line, without copying the list of options.
        if(Script && Story.Mode==TEXT("hud") && Dialogue.Replies.IsValidIndex(Dialogue.Focus) &&
            !Panel.Who.IsEmpty() && Story.History.Num()>=2){
            FString Who,Answer;
            if(Story.History[Story.History.Num()-2].Split(TEXT("    "),&Who,&Answer) && Answer==Dialogue.Replies[Dialogue.Focus])
                Lines.Add({Who.ToUpper(),Answer,false});
        }
        Dialogue=F48Dialogue{};
        Signature.Reset();
    }
    const bool Held=Actor.Shell.TitleAge>=0 && Actor.Shell.TitleAge<5.24f && !Full && !Story.Radio;
    const bool FromAir=Script && !Held && (Story.Mode==TEXT("radio") || Story.Mode==TEXT("hud")) &&
        StationData::Str(Story.Line,TEXT("who"))!=TEXT("hero");
    const bool Remote=FromAir || (!Script && Panel.Who==TEXT("ДОЗОР"));
    const FString Id=Script?Story.Id+TEXT("/")+FString::FromInt(Story.Index):Panel.Who+Panel.Body;
    if(Remote && Id!=LastRadio && (Story.Mode!=TEXT("radio") || Story.Radio)){
        LastRadio=Id;
        const int Pick=(Burst++*3)%4;
        Actor.Shell.Cue(FString::Printf(TEXT("Receive%d"),Pick),true);
#if !UE_BUILD_SHIPPING
        UE_LOG(LogTemp,Display,TEXT("P48 incoming=%s cue=%d frame=%d"),*Id,Pick,Actor.Playback.Frame);
#endif
    }
    if(!Remote)LastRadio.Reset();
    if(Full){
        Lines.Reset();Out=0;
        if(Signature!=Id || Dialogue.Line.Speaker.IsEmpty()){
            Dialogue.Line={Panel.Who,Panel.Body,Remote};
            Dialogue.Focus=0;
            Dialogue.Pointer=FVector2D(-1,-1);
            Dialogue.Replies.Reset();
            if(Script && Story.HasChoices()){
                for(auto& Value:Story.Line->GetArrayField(TEXT("choices")))
                    Dialogue.Replies.Add(StationData::Str(Value->AsObject(),TEXT("text")));
            }
        }
        Signature=Id;
        return;
    }
    if(Panel.Who.IsEmpty() || Panel.Body.IsEmpty()){
        Out=FMath::Max(0.f,Out-Dt);
        if(Out<=0){Lines.Reset();Signature.Reset();}
        return;
    }
    Out=.53f;
    if(Signature==Id)return;
    Signature=Id;
    Lines.Add({Panel.Who,Panel.Body,Remote});
    if(Lines.Num()>4)Lines.RemoveAt(0,Lines.Num()-4);
    Age=0;
}
void UStationPanel::NativeOnInitialized()
{
    Super::NativeOnInitialized();
    auto* Canvas=WidgetTree->ConstructWidget<UCanvasPanel>();
    Canvas->SetVisibility(ESlateVisibility::SelfHitTestInvisible);
    WidgetTree->RootWidget=Canvas;
    SetIsFocusable(true);
}
FReply UStationPanel::NativeOnKeyDown(const FGeometry& G,const FKeyEvent& E)
{
    if(auto* W=Cast<AStationWalker>(GetOwningPlayerPawn())){
        if(E.IsRepeat() && (E.GetKey()==EKeys::Enter || E.GetKey()==EKeys::SpaceBar || E.GetKey()==EKeys::Escape))return FReply::Handled();
        if(W->Shell.Key(E.GetKey()))return FReply::Handled();
    }
    return Super::NativeOnKeyDown(G,E);
}
bool UStationPanel::Pointer(const FGeometry& G,const FPointerEvent& E,bool Down,bool Up)
{
    auto* W=Cast<AStationWalker>(GetOwningPlayerPawn());
    if(!W)return false;
    if(Down && E.GetEffectingButton()==EKeys::RightMouseButton)return W->Shell.Key(EKeys::Escape);
    if((Down||Up) && E.GetEffectingButton()!=EKeys::LeftMouseButton)return false;
    auto Pos=ParallelUI::FFrame(G).Back(G.AbsoluteToLocal(E.GetScreenSpacePosition()));
    return W->Shell.Mouse(Pos,Down,Up);
}
FReply UStationPanel::NativeOnMouseButtonDown(const FGeometry& G,const FPointerEvent& E){
    return Pointer(G,E,true,false)?FReply::Handled():FReply::Unhandled();
}
FReply UStationPanel::NativeOnMouseMove(const FGeometry& G,const FPointerEvent& E){
    return Pointer(G,E,false,false)?FReply::Handled():FReply::Unhandled();
}
FReply UStationPanel::NativeOnMouseButtonUp(const FGeometry& G,const FPointerEvent& E){
    return Pointer(G,E,false,true)?FReply::Handled():FReply::Unhandled();
}
FReply UStationPanel::NativeOnMouseWheel(const FGeometry& G,const FPointerEvent& E){
    if(auto* W=Cast<AStationWalker>(GetOwningPlayerPawn()))if(W->Shell.Screen==E48Page::Options){
        W->Shell.Adjust(E.GetWheelDelta()>0?1:-1);return FReply::Handled();
    }
    return FReply::Unhandled();
}
int32 UStationPanel::NativePaint(const FPaintArgs& Args,const FGeometry& G,const FSlateRect& Rect,FSlateWindowElementList& Out,int32 Layer,const FWidgetStyle& Style,bool Enabled)const
{
    Layer=Super::NativePaint(Args,G,Rect,Out,Layer,Style,Enabled);
    auto* W=Cast<AStationWalker>(GetOwningPlayerPawn());
    if(!W||!W->PC||!W->Shell.W)return Layer;
    ParallelUI::FPlate P(G,Out,Layer,*W);
    if(W->Shell.Open() || Starting)P.Menu();
    else P.Gameplay(*this);
    return P.Layer;
}
void AStationWalker::HUDTick()
{
    if(!Panel||!Shell.W)return;
    FString& Title=Panel->Top;
    FString& Body=Panel->Body;
    FString& Who=Panel->Who;
    Title=Survey.Goal();Body.Empty();Who.Empty();
    if(Story.Done())return;
    if(Survey.Busy()){
        Body=Survey.Hint();
        if(Survey.Mode==E48Ground::Call)Who=Survey.Age>=2.8f&&Survey.Age<5.4f?TEXT("ДОЗОР"):TEXT("АНДРЕЙ");
        if(Survey.Mode==E48Ground::Contact){Body=TEXT("Есть контакт.");Who=TEXT("АНДРЕЙ");}
        if(Survey.Mode==E48Ground::Rise || Survey.Mode==E48Ground::Reveal || Survey.Mode==E48Ground::Withdraw)Who=TEXT("АНДРЕЙ");
        return;
    }
    const bool Full=Story.FullDialogue();
    if(!Full && Shell.TitleAge>=0 && Shell.TitleAge<5.24f && Story.Mode==TEXT("hud") && !Story.Radio)return;
    if(Story.Line && (Full || Shell.Live.Subtitles)){
        Story.Caption.Split(TEXT("    "),&Who,&Body);Who.ToUpperInline();
        return;
    }
    if(Ending.Began){
        Ending.Draw(Title,Body);
        if(Ending.Pulse>=0 && Ending.Pulse<2.6f && Ending.Current.IsEmpty())Who=TEXT("АНДРЕЙ");
        if(Ending.LineTime>0 && Ending.Current!=TEXT("Open"))Who=Ending.Line.StartsWith(TEXT("Дозор на связи"))?TEXT("ДОЗОР"):TEXT("АНДРЕЙ");
        return;
    }
    Body=Survey.Hint();
}
