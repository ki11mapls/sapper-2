#include "StationMode.h"
#include "Blueprint/WidgetTree.h"
#include "Components/TextBlock.h"
#include "Components/CanvasPanel.h"
#include "Components/CanvasPanelSlot.h"
#include "Components/Border.h"
#include "Components/VerticalBox.h"
#include "Components/SizeBox.h"
#include "Blueprint/WidgetLayoutLibrary.h"
#include "Rendering/DrawElements.h"
#include "Styling/CoreStyle.h"

void UStationPanel::NativeOnInitialized()
{
    Super::NativeOnInitialized();
    auto* Canvas=WidgetTree->ConstructWidget<UCanvasPanel>();
    WidgetTree->RootWidget=Canvas;
    auto Block=[&](bool Bottom){
        auto* Back=WidgetTree->ConstructWidget<UBorder>();
        Back->SetBrushColor(FLinearColor(.017f,.029f,.034f,.9f));
        Back->SetPadding(FMargin(23,14));
        auto* Text=WidgetTree->ConstructWidget<UTextBlock>();
        Text->SetFont(FCoreStyle::GetDefaultFontStyle(Bottom?"Regular":"Bold",Bottom?17:14));
        Text->SetColorAndOpacity(FSlateColor(Bottom?FLinearColor(.92f,.9f,.8f):FLinearColor(.66f,.82f,.75f)));
        Text->SetWrapTextAt(830);
        if(Bottom){
            auto* Body=WidgetTree->ConstructWidget<UVerticalBox>();
            auto* Box=WidgetTree->ConstructWidget<USizeBox>();
            Box->SetWidthOverride(848);
            Box->SetContent(Body);
            Back->SetContent(Box);
            Speaker=WidgetTree->ConstructWidget<UTextBlock>();
            Speaker->SetFont(FCoreStyle::GetDefaultFontStyle("Bold",15));
            Speaker->SetColorAndOpacity(FSlateColor(FLinearColor(.9f,.61f,.28f)));
            Body->AddChild(Speaker);
            Body->AddChild(Text);
            Prompt=WidgetTree->ConstructWidget<UTextBlock>();
            Prompt->SetFont(FCoreStyle::GetDefaultFontStyle("Regular",13));
            Prompt->SetColorAndOpacity(FSlateColor(FLinearColor(.48f,.65f,.61f)));
            Body->AddChild(Prompt);
        }else Back->SetContent(Text);
        auto* Place=Canvas->AddChildToCanvas(Back);
        Place->SetAutoSize(true);
        Place->SetAnchors(Bottom?FAnchors(.5f,1):FAnchors(0,0));
        Place->SetAlignment(Bottom?FVector2D(.5,1):FVector2D(0,0));
        Place->SetPosition(Bottom?FVector2D(0,-38):FVector2D(34,30));
        return Text;
    };
    Header=Block(false);
    Message=Block(true);
    Transcript=WidgetTree->ConstructWidget<UBorder>();
    Transcript->SetBrushColor(FLinearColor(.012f,.026f,.031f,.96f));
    Transcript->SetPadding(FMargin(32,26));
    Journal=WidgetTree->ConstructWidget<UTextBlock>();
    Journal->SetWrapTextAt(780);
    Journal->SetFont(FCoreStyle::GetDefaultFontStyle("Regular",16));
    Journal->SetColorAndOpacity(FSlateColor(FLinearColor(.66f,.82f,.75f)));
    Transcript->SetContent(Journal);
    auto* Place=Canvas->AddChildToCanvas(Transcript);
    Place->SetAnchors(FAnchors(.5f,.4f));
    Place->SetAlignment(FVector2D(.5,.5));
    Place->SetAutoSize(true);
    Transcript->SetVisibility(ESlateVisibility::Collapsed);
    for(int I=0;I<3;I++){
        auto* Label=WidgetTree->ConstructWidget<UTextBlock>();
        Label->SetText(FText::FromString(I==1?TEXT("ОСТОРОЖНО!\nМИНЫ"):TEXT("МИНЫ")));
        Label->SetFont(FCoreStyle::GetDefaultFontStyle("Bold",I==1?11:14));
        Label->SetJustification(ETextJustify::Center);
        Label->SetColorAndOpacity(FSlateColor(FLinearColor(.94f,.82f,.53f)));
        Label->SetShadowOffset(FVector2D(1,1));
        Label->SetShadowColorAndOpacity(FLinearColor::Black);
        auto* Anchor=Canvas->AddChildToCanvas(Label);
        Anchor->SetAlignment(FVector2D(.5,.5));
        Anchor->SetAutoSize(true);
        Labels.Add(Label);
    }
}
int32 UStationPanel::NativePaint(const FPaintArgs& Args,const FGeometry& G,const FSlateRect& Rect,FSlateWindowElementList& Out,int32 Layer,const FWidgetStyle& Style,bool Enabled) const
{
    Layer=Super::NativePaint(Args,G,Rect,Out,Layer,Style,Enabled);
    auto* P=Cast<AStationWalker>(GetOwningPlayerPawn());
    if(!P || !(P->Map || (P->Story.Radio && P->Story.Puzzle))) return Layer;
    FVector2D Size=G.GetLocalSize(),Mid=Size*.5;
    float W=FMath::Min(Size.X*.66,Size.Y*.77);
    FVector2D Extent(W,W*.7);
    FVector2D Corner=Mid-Extent*.5;
    Layer++;
    FSlateDrawElement::MakeBox(Out,Layer,G.ToPaintGeometry(FVector2f(Extent),FSlateLayoutTransform(FVector2f(Corner))),FCoreStyle::Get().GetBrush("WhiteBrush"),ESlateDrawEffect::None,FLinearColor(.015f,.033f,.038f,.96f));
    auto Line=[&](TArray<FVector2D> Points,FLinearColor Color,float Width){
        FSlateDrawElement::MakeLines(Out,Layer+1,G.ToPaintGeometry(),Points,ESlateDrawEffect::None,Color,true,Width);
    };
    if(P->Map){
        auto Project=[&](double X,double Y){return Corner+FVector2D(Y,140-X)*W/200;};
        auto Dot=[&](FVector Pos,FLinearColor C){
            auto V=Project(Pos.X/100,Pos.Y/100);
            Line({V-FVector2D(4,0),V+FVector2D(4,0)},C,8);
        };
        auto Path=[&](StationData::Value V){
            TArray<FVector2D> Points;
            for(auto A:V->AsArray()) Points.Add(Project(A->AsArray()[1]->AsNumber(),A->AsArray()[0]->AsNumber()));
            Line(Points,FLinearColor(.48f,.58f,.49f),3);
        };
        int N=0;
        for(auto S:P->Config->GetArrayField(TEXT("stages"))){
            if(N++>P->Stage) break;
            for(auto V:S->AsObject()->GetArrayField(TEXT("paths"))) Path(V);
        }
        for(auto B:P->Config->GetArrayField(TEXT("branches"))) if(B->AsObject()->GetNumberField(TEXT("unlock"))<=P->Stage) Path(B->AsObject()->TryGetField(TEXT("points")));
        for(int I=0;I<P->MarkPos.Num();I++) Dot(P->MarkPos[I],P->MarkTypes[I]==3?FLinearColor::Red:FLinearColor::White);
        Dot(P->Foot(),FLinearColor::Yellow);
    }else{
        TArray<FVector2D> Target,Result;
        for(int I=0;I<=320;I++){
            float T=I/320.f,A=T*2*PI;
            float V=0;
            for(int J=0;J<3;J++) V+=P->Story.Bands[J]*FMath::Sin(A*(J+1));
            Target.Add(Mid+FVector2D((T-.5)*W,(3*FMath::Sin(A*2)-2*FMath::Sin(A*3))*W/36));
            Result.Add(Mid+FVector2D((T-.5)*W,V*W/36));
        }
        Line(Target,FLinearColor::White,2);
        Line(Result,FLinearColor(.29f,.83f,.65f),3);
    }
    return Layer+1;
}
void AStationWalker::HUDTick()
{
    FString Title=Config->GetArrayField(TEXT("stages"))[Stage]->AsObject()->GetStringField(TEXT("name"));
    const TCHAR* Tools[]={TEXT(""),TEXT("Детектор"),TEXT("Белый флаг"),TEXT("Красный флаг"),TEXT("Кошка")};
    FString Info=FString::Printf(TEXT("%02d    /    %s      •      %s"),Stage+1,*Title,Tools[Tool]);
    if(ShowSignal) Info+=FString::Printf(TEXT("    %d%%"),int(Strength*100));
    if(Debug) Info+=Immune?TEXT("   F1 +"):TEXT("   F1 −");
    FString S=Story.Caption;
    if(Story.Done()) S=TEXT("Задание выполнено     •     Enter  Начать заново");
    else if(Failed) S=TEXT("Возврат к контрольной точке     •     R");
    else if(Settings) S=TEXT("Камера     1   Орто     2   Перспектива     Колесо   Масштаб     K   Закрыть");
    else if(Paused) S=TEXT("Пауза     Esc   Продолжить     K   Камера\nF6   Низкое     F7   Среднее     F8   Высокое");
    else if(Map) S=TEXT("Насосная станция     •     M   Свернуть схему");
    else if(Story.Puzzle && Story.Radio) S=FString::Printf(TEXT("Совпадение   %.0f%%     U   I   O     Shift   Постепенно уменьшить     Enter   Принять"),Story.Score());
    else if(Story.Mode==TEXT("radio")&&!Story.Radio) S=TEXT("R    Открыть рацию");
    else if(Story.Radio && S.IsEmpty()) S=TEXT("R    Закрыть рацию");
    else if(Story.Locked()) S+=TEXT("\nПробел    Далее");
    else if(S.IsEmpty()){
        if(Story.Events.Contains(TEXT("yard_reached")) && FVector::Dist(Foot(),FVector(9593,14414,3057))<330) S=TEXT("E    Поговорить с оператором насосной");
        else if(Phase==EThrow::Charge) S=FString::Printf(TEXT("Дальность    %.1f м    /    %.1f м"),FVector::Dist2D(Foot(),Landing)/100,ThrowRange/100);
        else if(Phase==EThrow::Pull) S=FString::Printf(TEXT("ЛКМ или колесо вниз    %d / %d    ·    %.1f"),Pulls,PullCount,3.2-Clock);
        else if(Phase==EThrow::Flight) S=TEXT("Кошка в полёте");
        else if(Phase==EThrow::Return) S=TEXT("Возврат");
        else S=Tool==4?TEXT("Удерживайте ЛКМ для броска      •      ПКМ   Отмена      M   Схема"):TEXT("1–4   Снаряжение      X   Убрать флаг      M   Схема      H   Сигнал");
    }
    bool Talking=Story.Line && !Failed && !Map && !Settings && !Paused && !(Story.Mode==TEXT("radio")&&!Story.Radio) && !Story.Puzzle;
    Panel->Speaker->SetVisibility(Talking?ESlateVisibility::HitTestInvisible:ESlateVisibility::Collapsed);
    Panel->Prompt->SetVisibility(Talking?ESlateVisibility::HitTestInvisible:ESlateVisibility::Collapsed);
    if(Talking){
        FString SpeakerName,Body;
        if(Story.Caption.Split(TEXT("    "),&SpeakerName,&Body)){
            S=Body;
            Panel->Speaker->SetText(FText::FromString(SpeakerName.ToUpper()));
        }
        bool Choice=Story.Line->HasField(TEXT("choices"));
        FString Help=Choice?(Story.Mode==TEXT("hud")?TEXT("U   I   O     /     Ответить"):TEXT("1   2   3     /     Выбрать ответ")):
            Story.Mode==TEXT("hud")||Story.Mode==TEXT("bark")?TEXT("R     /     Журнал связи"):TEXT("Пробел     /     Далее");
        Panel->Prompt->SetText(FText::FromString(Help));
    }
    bool Open=Story.Radio && !Story.Puzzle;
    Panel->Transcript->SetVisibility(Open?ESlateVisibility::HitTestInvisible:ESlateVisibility::Collapsed);
    if(Open){
        FString Log=TEXT("РАДИОСВЯЗЬ                 •                 R   Закрыть\n");
        for(int I=FMath::Max(0,Story.History.Num()-5);I<Story.History.Num();I++) Log+=TEXT("\n")+Story.History[I];
        Panel->Journal->SetText(FText::FromString(Log));
    }
    if(Story.Radio && Story.Puzzle)
        Info=FString::Printf(TEXT("РАДИОСВЯЗЬ      U   %+.1f      I   %+.1f      O   %+.1f"),Story.Bands[0],Story.Bands[1],Story.Bands[2]);
    for(int I=0;I<Panel->Labels.Num();I++){
        auto* Label=Panel->Labels[I];
        FVector2D At=FVector2D::ZeroVector;
        bool Visible=Signs.IsValidIndex(I) && Active() && FVector::Dist2D(Foot(),Signs[I])<880 &&
            UWidgetLayoutLibrary::ProjectWorldLocationToWidgetPosition(PC,Signs[I]+FVector(0,0,124),At,true);
        Label->SetVisibility(Visible?ESlateVisibility::HitTestInvisible:ESlateVisibility::Collapsed);
        if(Visible) CastChecked<UCanvasPanelSlot>(Label->Slot)->SetPosition(At);
    }
    Panel->Header->SetText(FText::FromString(Info));
    Panel->Message->SetText(FText::FromString(S));
}
