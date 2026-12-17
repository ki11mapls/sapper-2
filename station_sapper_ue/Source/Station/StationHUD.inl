    // Shared controls in local safe-frame units.
    void Card(float X,float Y,float Width,float Height,C Color){
        if(Width<=0||Height<=0||Color.A<=.001f)return;
        static const FSlateRoundedBoxBrush Surface(C::White,5.f);
        FSlateDrawElement::MakeBox(Out,++Layer,Geo.ToPaintGeometry(FVector2f(Width*Scale,Height*Scale),
            FSlateLayoutTransform(FVector2f(To(X,Y)))),&Surface,ESlateDrawEffect::None,Color);
    }
    C Ground(float A=1.f)const{return Tint(W.PanelInk,(S.Live.Solid?.98f:W.PanelInk.A)*A);}
    void Picture(int Id,float X,float Y,float Width){
        auto& ArtSet=W.Panel->Equipment;
        if(!ArtSet.IsValidIndex(Id-1)||!ArtSet[Id-1])return;
        FSlateBrush Brush;
        Brush.SetResourceObject(ArtSet[Id-1].Get());Brush.DrawAs=ESlateBrushDrawType::Image;
        auto Area=Geo.ToPaintGeometry(FVector2f(Width*Scale,Width*Scale*416/576),FSlateLayoutTransform(FVector2f(To(X,Y))));
        FSlateDrawElement::MakeBox(Out,++Layer,Area,&Brush,ESlateDrawEffect::None,C::White);
    }
    float LabelSize(const FString& Value){return FMath::Clamp(float(Extent(Value,Font(17,true)).X)+18,29.f,157.f);}
    float Cap(float X,float Y,const FString& Value,float A=1){
        if(Value.IsEmpty())return X;
        bool Mouse=Value==TEXT("ЛКМ")||Value==TEXT("ПКМ")||Value==TEXT("Мышь");
        if(Mouse){
            Card(X+4,Y,21,29,Tint(Paper,A));Card(X+6,Y+2,17,25,Tint(Charcoal,A));
            Box(X+6,Y+12,17,2,Tint(Paper,A));Box(X+13,Y+2,2,11,Tint(Paper,A));
            if(Value!=TEXT("Мышь"))Box(X+(Value==TEXT("ЛКМ")?6:15),Y+2,7,10,Tint(W.PanelAccent,A));
            return X+36;
        }
        const float Span=LabelSize(Value);
        Card(X,Y,Span,28,Tint(Paper,.85*A));
        Text(X+Span*.5,Y+2,Value,17,Tint(Charcoal,A),true,Span-9,.5);
        return X+Span+10;
    }
    void Air(float X,float Y,C Color){
        for(int I=0;I<5;I++){
            float H=I==2?16.f:I==1||I==3?10.f:5.f;
            Box(X+I*4,Y-H*.5f,2,H,Color);
        }
    }
    void Conversation(const F48Dialogue& D){
        const auto& Story=W.Story;
        const float A=FMath::SmoothStep(0.f,1.f,D.Fade);
        const bool Tuning=Story.Puzzle && Story.Radio;
        const float X=Tuning?66.f:D.Left,Width=Tuning?1220.f:D.Width;
        const float TextHeight=27*S.Live.TextScale,Leading=1.32f*TextHeight;
        const auto Rows=Wrap(D.Line.Sentence,Width-84,TextHeight);
        const float Step=D.Step(S.Live.TextScale);
        const float Shift=S.Live.Calm?0.f:14*(1-A);
        const float RepliesY=D.ReplyTop(S.Live.TextScale)+Shift;
        const float Y=RepliesY-94-Rows.Num()*Leading-(D.Replies.IsEmpty()?4:26);
        const float Right=X+Width-42;
        const auto Accent=Tint(W.PanelAccent,A);
        Card(X,Y,Width,D.Bottom+Shift-Y,Ground(A));
        Box(X,Y+26,4,36,Accent);
        if(D.Line.Remote)Air(X+42,Y+44,Accent);
        Text(X+(D.Line.Remote?72:42),Y+18,D.Line.Speaker,30,Accent,true,Width-540,0,true);
        for(int I=0;I<Rows.Num();I++)
            Text(X+42,Y+80+I*Leading,Rows[I],TextHeight,Tint(Paper,A),false,Width-84);
        if(!D.Replies.IsEmpty()){
            if(S.Live.ShowKeys)Text(Right,Y+32,TEXT("↑  ↓    Выбор        Enter    Ответить"),18,Tint(Silk,A),false,438,1);
            Box(X+42,RepliesY-12,Width-84,1,Tint(Silk,.24f*A));
            for(int I=0;I<D.Replies.Num();I++){
                const float Top=RepliesY+Step*I;
                const bool Selected=I==D.Focus;
                const float H=23*S.Live.TextScale;
                if(Selected){
                    Card(X+24,Top+2,Width-48,Step-4,Tint(W.PanelAccent,.135f*A));
                    Box(X+24,Top+8,3,Step-16,Accent);
                }
                Text(X+56,Top+Step*.5f-18,FString::FromInt(I+1),22,Selected?Accent:Tint(Silk,.74f*A),true,30,.5,true);
                Text(X+90,Top+(Step-H*1.22f)*.5f,D.Replies[I],H,Selected?Accent:Tint(Paper,A),false,Width-138);
            }
        }else if(Story.Line && !Tuning && (Story.Mode==TEXT("talk") || Story.Id==TEXT("call"))){
            const bool Answer=Story.Id==TEXT("call") && Story.Index==0;
            const auto Key=Answer||Story.Puzzle?S.KeyName(E48Action::Radio):FString(TEXT("Пробел"));
            const FString Label=Answer?TEXT("Ответить"):Story.Puzzle?TEXT("Открыть рацию"):TEXT("Далее");
            const float Start=Right-Extent(Label,Font(19,false)).X;
            if(S.Live.ShowKeys || Answer || Story.Puzzle)Cap(Start-LabelSize(Key)-12,Y+30,Key,A);
            Text(Start,Y+31,Label,19,Tint(Silk,A));
        }else if(W.Survey.Mode==E48Ground::Contact){
            Text(Right,Y+31,S.KeyName(E48Action::Interact)+TEXT("    Поднять номерок"),19,Tint(Silk,A),false,440,1);
        }
        if(Tuning)Receiver();
    }
    void FloatingDialogue(const UStationPanel& Panel){
        const auto& Feed=Panel.Feed;
        if(Feed.Out<=0 || Feed.Lines.IsEmpty())return;
        bool Compact=false;
#if !UE_BUILD_SHIPPING
        Compact=FParse::Param(FCommandLine::Get(),TEXT("CompactFeed"));
#endif
        const float Width=(Compact?354.f:W.BubbleWidth)+FMath::Max(0.f,S.Live.TextScale-1.f)*154.f;
        const float H=(Compact?20.f:W.DialoguePixels)*S.Live.TextScale,Step=H*1.29f;
        const float Blend=S.Live.Calm?1.f:FMath::SmoothStep(0.f,W.ScrollSeconds,Feed.Age);
        const float Opacity=FMath::SmoothStep(0.f,.29f,Feed.Out);
        const auto Head=Feed.Head;
        float Bottom=FMath::Clamp(float(Head.Y)-30.f,256.f,782.f);
        float X=FMath::Clamp(float(Head.X)-Width*.5f,52.f,1868.f-Width);
        TArray<FString> Rows[3];
        float Height[3]={},Total=0;
        const int Count=FMath::Min(Compact?2:3,Feed.Lines.Num());
        int Visible=0;
        for(int I=0;I<Count;I++){
            const auto& L=Feed.Lines[Feed.Lines.Num()-1-I];
            Rows[I]=Wrap(L.Sentence,Width-30,H);
            Height[I]=37+Rows[I].Num()*Step;
            if(I && Total+Height[I]+26>Bottom-34)break;
            Total+=Height[I];Visible++;
        }
        if(Total+37>Bottom){
            Bottom=FMath::Min(975.f,Total+37);
            if(Bottom>Head.Y-12)X=Head.X<960?FMath::Min(1860-Width,float(Head.X)+108):FMath::Max(65.f,float(Head.X)-Width-108);
        }
        const float Advance=(1-Blend)*Height[0];
        float Retiring=0;
        if(Visible<Feed.Lines.Num() && Blend<1 && Visible>1){
            auto& Departed=Feed.Lines[Feed.Lines.Num()-1-Visible];
            Retiring=37+Wrap(Departed.Sentence,Width-30,H).Num()*Step;
        }
        float Top=FMath::Max(23.f,Bottom-Total-17+Advance-Retiring*(1-Blend));
        if(Visible==1)Top=Bottom-Total-17+(1-Blend)*8;
        Card(X,Top,Width,Bottom-Top,Ground(Opacity*(Visible==1?.3f+.7f*Blend:1)));
        Out.PushClip(FSlateClippingZone(Geo.GetLayoutBoundingRect(FSlateRect(To(X,Top).X,To(X,Top).Y,To(X+Width,Bottom).X,To(X+Width,Bottom).Y))));
        for(int I=0;I<Visible;I++){
            float A=Opacity*(I==0?.33f+.67f*Blend:I==1?1.f-.26f*Blend:.74f-.18f*Blend);
            const auto& L=Feed.Lines[Feed.Lines.Num()-1-I];
            float Y=Bottom-Height[I]-8+(Visible==1?(1-Blend)*9:Advance);
            if(I)for(int J=0;J<I;J++)Y-=Height[J];
            const C Tone=Tint(I?Silk:W.PanelAccent,A);
            if(L.Remote)Air(X+15,Y+14,Tone);
            Text(X+(L.Remote?42:15),Y,L.Speaker,18,Tone,true,Width-160,0,true);
            Y+=27;
            for(const auto& Row:Rows[I]){Text(X+15,Y,Row,H,Tint(Paper,A),false,Width-30);Y+=Step;}
        }
        Out.PopClip();
        if(Head.X>X+18 && Head.X<X+Width-18 && Bottom<Head.Y)
            Line({{Head.X-7,Bottom+5},{Head.X,Bottom+11},{Head.X+7,Bottom+5}},Tint(Silk,.8f*Opacity),2);
    }
    void Receiver(){
        using R=F48Receiver;
        const float X=R::Left,Y=R::Top;
        const auto& Radio=W.Story;
        auto& Accent=W.PanelAccent;
        Card(X,Y,R::Width,R::Height,Tint(W.PanelInk,.94f));
        Picture(4,X+17,Y+10,54);Text(X+84,Y+8,TEXT("ОРИОН   /   РС-04"),24,Paper,true,245,0,true);
        Text(Cap(X+363,Y+17,S.KeyName(E48Action::Radio)),Y+18,TEXT("Закрыть"),19,Silk);
        const TCHAR* Tabs[]={TEXT("СВЯЗЬ"),TEXT("СИГНАЛ"),TEXT("ЖУРНАЛ")};
        for(int I=0;I<3;I++){
            float U=X+17+158*I;
            Text(U+79,Y+64,Tabs[I],20,W.Page==I?Accent:Ash,true,148,.5,true);
            Box(U,Y+99,158,W.Page==I?2:1,W.Page==I?Accent:Tint(Silk,.19f));
        }
        auto Accept=[&](FString Label,bool Enabled){
            Card(X+18,Y+R::AcceptY,470,49,Tint(Enabled?Accent:Paper,Enabled?.19f:.05f));
            Text(X+253,Y+R::AcceptY+10,Label,21,Enabled?Paper:Ash,true,439,.5);
        };
        if(W.Page==1){
            if(!Radio.Puzzle){
                Text(X+25,Y+143,TEXT("Канал настроен"),24,Paper);
                Text(X+25,Y+192,TEXT("Tab    Перейти к журналу"),20,Silk);return;
            }
            Box(X+17,Y+112,472,92,Tint(Dark,.88f));
            for(int I=0;I<13;I++)Box(X+25+38*I,Y+119,1,79,Tint(Silk,.13f));
            TArray<FVector2D> Result,Target;
            for(int I=0;I<=240;I++){
                float B=I*2*PI/240,V=0;
                for(int J=0;J<3;J++)V+=Radio.Bands[J]*FMath::Sin(B*(J+1));
                Result.Add({X+25+I*1.9f,Y+157-3.65f*V});
                Target.Add({X+25+I*1.9f,Y+157-3.65f*(3*FMath::Sin(B*2)-2*FMath::Sin(B*3))});
                if(I%10==5)Line(Target,Paper,1.9f);
                if(I%10==9)Target.Reset();
            }
            Line(Result,Accent,2.7f);
            for(int I=0;I<3;I++){
                float B=Y+R::Axis+I*R::Stride;
                Cap(X+23,B-14,FString::Chr(TEXT("UIO")[I]));
                Box(X+R::Origin-R::Pitch*4,B-1,R::Pitch*8,2,Tint(Paper,.4f));
                for(int J=-4;J<=4;J++)Box(X+R::Origin+R::Pitch*J,B-7,1,14,Silk);
                Card(X+R::Origin+R::Pitch*Radio.Bands[I]-7,B-13,14,26,W.Drag==I?Paper:Accent);
                Text(X+483,B-13,FString::Printf(TEXT("%+.1f"),Radio.Bands[I]),18,Paper,false,52,1);
            }
            Text(X+25,Y+344,TEXT("Совместите волну с пунктиром мышью или U, I, O."),18,Silk,false,456);
            Text(X+25,Y+369,TEXT("Shift уменьшает уровень."),18,Ash);
            bool Ready=Radio.Score()>=85;
            Accept(Ready?TEXT("Enter    Принять"):FString::Printf(TEXT("Совпадение   %d %%     /     Нужно 85 %%"),int(Radio.Score())),Ready);
        }else if(W.Page==2){
            Text(X+22,Y+115,TEXT("Колесо мыши    Листать"),18,Silk);
            Text(X+379,Y+110,TEXT("↑     ↓"),23,Accent,true);
            float B=Y+439;
            if(Radio.History.IsEmpty())Text(X+23,Y+176,TEXT("Нет сообщений"),21,Silk);
            for(int I=Radio.History.Num()-1-W.Scroll;I>=0;--I){
                FString Who,Body;Radio.History[I].Split(TEXT("    "),&Who,&Body);
                auto Rows=Wrap(Body,457,20);
                B-=Rows.Num()*26+41;
                if(B<Y+148)break;
                Text(X+24,B,Who.ToUpper(),18,Accent,true,310,0,true);
                for(int J=0;J<Rows.Num();J++)Text(X+24,B+28+26*J,Rows[J],20,Paper,false,457);
            }
        }else{
            Text(X+23,Y+122,Radio.Puzzle?TEXT("НА СВЯЗИ"):TEXT("ОЖИДАНИЕ"),22,Accent,true,452,0,true);
            Picture(4,X+138,Y+177,229);
            if(Radio.Puzzle)Accept(TEXT("Настроить сигнал"),true);
            else Text(X+24,Y+395,TEXT("Tab    Сменить раздел"),19,Silk);
        }
    }
    void Objective(const UStationPanel& Panel){
        if(Panel.Top.IsEmpty())return;
        FString Main,Place;
        if(!Panel.Top.Split(TEXT("/"),&Place,&Main) || W.Survey.Busy()){
            Main=Panel.Top;Place.Reset();
        }
        Main.TrimStartAndEndInline();Place.TrimStartAndEndInline();
        if(W.Ending.State==EStationPhase::InteriorInspection && W.Ending.AllExamined() && !W.Ending.Busy())
            Main=TEXT("Передать доклад Дозору");
        const auto Age=Panel.Feed.GoalAge;
        float A=.32f+.68f*FMath::SmoothStep(0.f,.3f,Age);
        float Info=1-FMath::SmoothStep(6.f,7.f,Age);
        float X=55,Y=46+(S.Live.Calm?0.f:7*(1-A));
        const FString Head=TEXT("ЗАДАЧА");
        const float Width=FMath::Clamp(float(Extent(Main,Font(24,true)).X+48),253.f,569.f);
        Card(X,Y,Width,83,Ground(.89f*A));Box(X,Y+13,3,56,Tint(W.PanelAccent,A));
        Text(X+19,Y+6,Head,18,Tint(W.PanelAccent,A),true,117,0,true);
        if(!Place.IsEmpty() && Info>0)Text(X+Width-19,Y+9,Place,17,Tint(Silk,Info*A),false,Width-121,1);
        Text(X+19,Y+36,Main,24,Tint(Paper,A),true,Width-37);
    }
    void FieldGuide(){
        const auto& Q=W.Survey;
        if(Q.GuideLeft<=0 || W.Stage>=3 || W.Story.Radio || W.Ending.Began || Q.Busy() || Q.NoticeTime>0)return;
        const float A=FMath::SmoothStep(0.f,.32f,Q.GuideDuration-Q.GuideLeft)*FMath::SmoothStep(0.f,.46f,Q.GuideLeft);
        if(A<=0)return;
        const float X=55,Y=146+(S.Live.Calm?0.f:8.f*(1-A)),Width=464;
        const C Red=Ink(TEXT("F28772"));
        const bool Flag=W.Tool==3;
        const bool Placed=Q.GuideMarked && W.MarkTypes.Contains(3);
        Card(X,Y,Width,279,Ground(.97f*A));
        Box(X,Y+17,3,32,Tint(W.PanelAccent,A));
        Text(X+20,Y+12,TEXT("ИСКАТЕЛЬ И ФЛАЖКИ"),25,Tint(W.PanelAccent,A),true,Width-46,0,true);
        const float TextSize=21.f*S.Live.TextScale;
        auto Row=[&](float Offset,const FString& Key,const FString& Label,C Color){
            Cap(X+20,Y+Offset,Key,A);
            Text(X+82,Y+Offset+1,Label,TextSize,Tint(Color,A),false,Width-101);
        };
        Row(61,S.KeyName(E48Action::Scanner),W.Scan?TEXT("Искатель включён"):TEXT("Выбрать искатель"),W.Scan?W.PanelAccent:Paper);
        Row(100,TEXT("Мышь"),TEXT("Повернуть искатель"),Paper);
        if(!W.ShowSignal)Row(139,TEXT("H"),TEXT("Показать шкалу отклика"),Paper);
        else if(W.Sprinting)Text(X+20,Y+140,TEXT("На бегу искатель убран"),TextSize,Tint(Silk,A),false,Width-40);
        else{
            for(int I=0;I<12;++I)Box(X+21+I*4.2f,Y+157-I,2.7f,5+I,Tint(I<12*W.Strength?W.PanelAccent:Silk,I<12*W.Strength?A:.38f*A));
            Text(X+82,Y+140,TEXT("Сила отклика справа внизу"),TextSize,Tint(Silk,A),false,Width-101);
        }
        Box(X+20,Y+180,Width-40,1,Tint(Silk,.19f*A));
        Row(193,TEXT("3"),Placed?TEXT("Флажок установлен"):Flag?TEXT("Красный флажок выбран"):TEXT("Красный флажок для опасности"),Red);
        Cap(X+20,Y+233,TEXT("ЛКМ"),A);
        Text(X+82,Y+234,TEXT("Поставить"),TextSize,Tint(Paper,A),false,132);
        Cap(X+249,Y+233,TEXT("X"),A);
        Text(X+294,Y+234,TEXT("Убрать"),TextSize,Tint(Paper,A),false,145);
    }
    void Tool(){
        auto& End=W.Ending;
        bool Mirror=End.Current==TEXT("Mirror"),Lamp=W.Torch && W.Torch->IsVisible();
        if((End.Busy() && !Mirror)||W.Survey.Busy())return;
        const int Id=Mirror?6:End.Began && Lamp?5:W.Tool;
        if(End.Began && Id<5)return;
        const TCHAR* Names[]={TEXT(""),TEXT("Детектор"),TEXT("Светлая метка"),TEXT("Красная метка"),TEXT("Орион"),TEXT("Фонарь"),TEXT("Зеркальце")};
        const FString Key=Id==1?S.KeyName(E48Action::Scanner):Id==5?S.KeyName(E48Action::Lamp):Id==6?TEXT("Мышь"):FString::FromInt(Id);
        const float X=1558,Y=932;
        Card(X,Y,306,96,Ground());Box(X+304,Y+13,2,70,W.PanelAccent);
        Picture(Id,X+9,Y+10,107);
        Text(X+126,Y+10,Names[Id],23,Paper,true,159);
        float B=Cap(X+126,Y+52,Key);
        if(W.Scan && W.ShowSignal && !W.Ending.Began){
            for(int I=0;I<12;I++)Box(B+I*8,Y+70-I,4,5+I,I<12*W.Strength?W.PanelAccent:Tint(Silk,.28f));
        }
    }
    void Legend(const TArray<TPair<FString,FString>>& Items){
        if(!S.Live.ShowKeys || Items.IsEmpty())return;
        float X=72;
        TArray<float> Spans;
        for(auto& K:Items){
            float Span=FMath::Min(357.f,float(Extent(K.Value,Font(19,false)).X));
            float Start=K.Key.IsEmpty()?0:K.Key==TEXT("ЛКМ")||K.Key==TEXT("ПКМ")||K.Key==TEXT("Мышь")?36:LabelSize(K.Key)+10;
            Spans.Add(Start+Span+25);X+=Spans.Last();
        }
        const float Top=973;
        Card(55,Top,FMath::Min(1455.f,X-62),55,Ground(.93f));
        X=72;
        for(int I=0;I<Items.Num() && X+Spans[I]<1535;I++){
            float U=Cap(X,Top+13,Items[I].Key);
            Text(U,Top+14,Items[I].Value,19,Paper,false,Spans[I]-25-(U-X));
            X+=Spans[I];
        }
    }
    void Prompt(FVector2D At,FString Key,FString Value,float Progress=-1,bool Complete=false){
        if(At.X<0 || At.Y<0 || At.X>1920 || At.Y>1080)At=FVector2D(960,805);
        At.X=FMath::Clamp(At.X,78.,1842.);At.Y=FMath::Clamp(At.Y,173.,902.);
        if(S.TitleAge>=0 && S.TitleAge<5.24f && At.Y>355 && At.Y<693)At.Y=752;
        const auto Hero=W.Panel->Feed.Head;
        const bool Hot=Key.Len()>0 || Progress>=0;
        C Tone=Hot?W.PanelAccent:Silk;
        float Width=FMath::Clamp(float(Extent(Value,Font(20,false)).X)+31+(Key.IsEmpty()?0:LabelSize(Key)+10),110.f,486.f);
        bool Right=At.X>=Hero.X;
        if(At.X+Width+68>1920)Right=false;
        if(At.X-Width-68<0)Right=true;
        float X=Right?At.X+20:At.X-Width-20;
        float Y=At.Y-28;
        if(W.Panel->Feed.Out>0 && At.Y<Hero.Y && At.Y>Hero.Y-450 && FMath::Abs(At.X-Hero.X)<354){
            At.Y=FMath::Clamp(Hero.Y+143.,175.,900.);Y=At.Y-28;
        }
        if(FMath::Abs(At.X-Hero.X)<100 && At.Y>=Hero.Y-35 && At.Y<Hero.Y+228)
            X+=Right?74:-74;
        Card(X,Y,Width,55,Ground());
        if(Hot){Circle(At.X,At.Y,7,Tint(Dark,.85f),7);Circle(At.X,At.Y,7,Tone,2.1f);}
        if(Progress>=0)Box(X+6,Y+52,(Width-12)*FMath::Clamp(Progress,0.f,1.f),2,Tone);
        const float U=Cap(X+14,Y+13,Key);
        Text(U,Y+13,Value,20,Complete?Tone:Paper,false,X+Width-U-13);
    }
    void InspectionMark(FVector2D At,const FString& Name,bool Hot,bool Seen,float Alpha){
        const float R=Hot?15.f:12.f;
        const float A=Alpha*(Seen&&!Hot?.58f:1.f);
        Circle(At.X,At.Y,R,Tint(Dark,.82f*A),6);
        Circle(At.X,At.Y,R,Tint(C::White,A),Hot?3.5f:2.4f);
        if(Seen){
            TArray<FVector2D> Check{At+FVector2D(-6,0),At+FVector2D(-2,4),At+FVector2D(6,-5)};
            Line(Check,Tint(Dark,.84f*A),5);
            Line(Check,Tint(Paper,A),2.6f);
        }
        if(!Hot)return;
        const float Width=Extent(Name,Font(21,true)).X+34;
        const float X=At.X<1040?At.X-Width-27:At.X+27;
        Card(X,At.Y-23,Width,46,Ground());
        Text(X+17,At.Y-14,Name,21,Paper,true);
    }
    void Inspection(const UStationPanel& Panel){
        const auto& End=W.Ending;
        const bool Door=End.Current==TEXT("Door"),Lock=End.Current==TEXT("Lock");
        const auto Key=S.KeyName(E48Action::Interact);
        if(Door || Lock){
            const int Count=End.DoorCount();
            const float Beat=1-FMath::SmoothStep(0.f,.44f,End.ProgressAge);
            const float Lift=S.Live.Calm?0.f:Beat*4;
            Card(55,46,264,95,Ground());
            Box(55,62,3,62,W.PanelAccent);
            Text(75,58,TEXT("ОСМОТР ДВЕРИ"),25,Paper,true,157,0,true);
            Text(299,56-Lift,FString::Printf(TEXT("%d/3"),Count),28,FMath::Lerp(Paper,W.PanelAccent,Beat),true,64,1);
            for(int I=0;I<3;++I){
                const float X=76+I*76;
                Box(X,113,70,4,Tint(Silk,.25f));
                if(I<Count)Box(X,113,I==Count-1?70-55*Beat:70,4,W.PanelAccent);
            }
            if(Lock){
                if(End.Blend>=1)Legend({{TEXT("ЛКМ"),TEXT("Тянуть для поворота")},{TEXT("Колесо"),TEXT("Масштаб")},{TEXT("ПКМ"),TEXT("К двери")}});
            }else if(End.Blend>=1){
                const float Alpha=End.DoorComplete()?1-FMath::SmoothStep(.11f,.65f,End.ProgressAge):1;
                if(Alpha>0)for(const auto& Spot:End.Views[TEXT("Door")].Spots){
                    FVector2D At;double Radius;
                    if(!End.DoorPoint(Spot,At,Radius))continue;
                    const auto Id=StationData::Str(Spot,TEXT("id"));
                    InspectionMark(At,StationData::Str(Spot,TEXT("label")),!End.DoorComplete() && End.Hover==Id,End.Seen.Contains(Id),Alpha);
                }
                if(!End.DoorComplete())Legend({{TEXT("ЛКМ"),TEXT("Осмотреть")},{TEXT("ПКМ"),TEXT("Отойти")}});
            }
            if(End.MirrorReady()){
                const auto Area=End.MirrorAction();
                float X=Area.Min.X,Y=Area.Min.Y;
                const bool Hot=End.Hover==TEXT("Mirror");
                Card(X,Y,Area.GetSize().X,Area.GetSize().Y,Ground());
                Box(X,Y+11,4,44,W.PanelAccent);
                if(Hot)Card(X,Y,Area.GetSize().X,Area.GetSize().Y,Tint(W.PanelAccent,.18f));
                const float Start=Cap(X+19,Y+19,Key);
                Text(Start+4,Y+17,TEXT("Осмотреть зеркалом"),23,Hot?W.PanelAccent:Paper,true,Area.Max.X-Start-18);
                if(Door)Legend({{TEXT("ПКМ"),TEXT("Отойти")}});
            }
        }else if(End.Current==TEXT("Mirror") && End.Blend>=1){
            FVector2D At;
            const bool Found=End.ReflectionPoint(At);
            if(Found)InspectionMark(At,TEXT("Нить"),End.Hover==TEXT("Find"),false,1);
            if(Found)Legend({{TEXT("ЛКМ"),TEXT("Нажать на метку")},{TEXT("ПКМ"),TEXT("К двери")}});
            else Legend({{TEXT("ЛКМ"),TEXT("Тянуть для поворота зеркала")},{TEXT("ПКМ"),TEXT("К двери")}});
        }
        const auto& D=Panel.Feed.Dialogue;
        if(D.Fade>0){
            float H=23*S.Live.TextScale;
            const float Width=FMath::Min(1370.,Extent(D.Line.Sentence,Font(H,false)).X+162);
            const float X=960-Width*.5f;
            Card(X,885,Width,65,Ground(D.Fade));
            Text(X+21,900,D.Line.Speaker,22,Tint(W.PanelAccent,D.Fade),true,102,0,true);
            Text(X+138,917-H*.65f,D.Line.Sentence,H,Tint(Paper,D.Fade),false,Width-157);
        }
    }
    void Field(const UStationPanel& Panel){
        using A=E48Action;
        const auto& End=W.Ending;
        const auto& Q=W.Survey;
        const auto& B=Panel.Body;
        const auto Use=S.KeyName(A::Interact);
        auto Hero=Panel.Feed.Head;
        bool Free=Panel.Who.IsEmpty();
        if(W.Story.Radio){
            Receiver();
            Legend({{TEXT("Tab"),TEXT("Раздел рации")}});
            return;
        }
        if(!W.Story.Events.Contains(TEXT("mission_received")))return;
        if(Q.Busy()){
            if(Q.Mode==E48Ground::Search){
                Puzzle();
                Legend({{TEXT("ЛКМ"),TEXT("Открыть метку")},{TEXT("Стрелки"),TEXT("Выбор")},{TEXT("Enter"),TEXT("Открыть")},{TEXT("ПКМ"),TEXT("Отойти")}});
                if(Q.Pause>0 || (Q.NoticeTime>0 && S.Live.Signal)){
                    const auto Width=FMath::Clamp(float(Extent(B,Font(20,false)).X)+34,153.f,456.f);
                    Card(55,143,Width,50,Ground());
                    Text(72,155,B,20,Paper,false,Width-34);
                }
            }else if(Q.Mode==E48Ground::Contact)Prompt({1092,735},Use,TEXT("Поднять номерок"));
            return;
        }
        if(End.Busy())return;
        const bool Selected=W.Tool==2 || W.Tool==3;
        auto Target=Project(Q.Target+FVector(0,0,66));
        if(Free && !B.IsEmpty()){
            FString Key,Value,Extra;
            if(B.Split(TEXT("    "),&Key,&Value) && Key==Use){
                if(Value.Contains(TEXT("    ")))Value=Value.Left(Value.Find(TEXT("    ")));
                if(auto* V=End.Views.Find(End.Nearby))Target=Project(V->Shot.Aim);
                if(End.Began && End.AllExamined() && End.Nearby.IsEmpty())Target=Hero+FVector2D(99,101);
                Prompt(Target,Key,Value.TrimStartAndEnd());
            }else if(Q.NoticeTime>0 || (W.Stage==6 && Q.Distance>535 && !End.Began)){
                const FString Info=Q.NoticeTime>0?Q.Notice:B;
                auto Lines=Wrap(Info,469,20);
                Card(55,142,506,22+Lines.Num()*26,Ground());
                for(int I=0;I<Lines.Num();I++)Text(74,152+I*26,Lines[I],20,Paper,false,469);
            }
        }
        if(!Free)return;
        if(End.Began){
            Legend({{S.Legend(),TEXT("Движение")},{S.KeyName(A::Lamp),TEXT("Фонарь")},{S.KeyName(A::Radio),TEXT("Связь")}});
        }else if(Selected)Legend({{TEXT("ЛКМ"),TEXT("Поставить флажок")},{TEXT("X"),TEXT("Убрать")},{S.KeyName(A::Scanner),TEXT("Детектор")}});
        else Legend({{S.Legend(),TEXT("Движение")},{TEXT("Мышь"),TEXT("Поиск")},{S.KeyName(A::Map),TEXT("Карта")},{S.KeyName(A::Radio),TEXT("Связь")}});
    }
#if !UE_BUILD_SHIPPING
    void SignalMap(){
        const auto& F=W.Field;
        const C Risk=Ink(TEXT("FF8F74")),Wide=Ink(TEXT("77D6FF")),Fine=Ink(TEXT("FFD280"));
        Card(1254,46,610,856,Tint(Dark,.94f));
        Text(1280,62,TEXT("VALLEY    /    ИСТОЧНИКИ"),24,Silk,true,410,0,true);
        Text(1838,68,FString::Printf(TEXT("ЭТАП   %02d"),W.Stage+1),17,Paper,true,130,1);
        const FVector2D FocusXY(W.Foot());
        auto Plot=[&](FVector2D P){return FVector2D(1559+(P.Y-FocusXY.Y)*.285,355-(P.X-FocusXY.X)*.285);};
        auto Visible=[](FVector2D P){return P.X>=1282 && P.X<=1836 && P.Y>=114 && P.Y<=596;};
        Box(1279,110,560,490,Ink(TEXT("272D2A")));
        for(int I=-4;I<=4;++I)Box(1559+I*57,110,1,490,Tint(Paper,.07f));
        for(int I=-4;I<=4;++I)Box(1279,355+I*57,560,1,Tint(Paper,.07f));
        for(const auto& Item:F.Sources){
            FVector2D P=Plot((Item.A+Item.B)*.5);
            if(!Visible(P))continue;
            if(!Item.Site.IsNone()){
                Circle(P.X,P.Y,GetDefault<UValleySignalSettings>()->ContactRadius*.285f,Risk,2);
                Circle(P.X,P.Y,4,Risk,4);
            }else if(Item.Large)Circle(P.X,P.Y,7,Wide,4);
            else Box(P.X-4,P.Y-4,9,9,Fine);
        }
        auto Pin=Plot(FVector2D(W.Spawn));
        if(Visible(Pin)){Circle(Pin.X,Pin.Y,15,Paper,3);Text(Pin.X,Pin.Y-13,TEXT("+"),21,Paper,true,0,.5f);}
        if(W.Scan){
            const auto Tip=Plot(FVector2D(W.TipPoint));
            Line({{1559,355},Tip},Paper,2);Circle(Tip.X,Tip.Y,9,Paper,2);
        }
        Circle(1559,355,6,Paper,6);
        for(int I=0;I<3;I++){
            float X=1280+I*183;
            Box(X,621,13,13,I==0?Wide:I==1?Risk:Paper);
            Text(X+22,615,I==0?TEXT("Металл"):I==1?TEXT("Опасность"):TEXT("Возврат  +"),19,Paper);
        }
        const auto& L=F.Mix;
        const TCHAR* Category=!W.Scan?TEXT("Выключен"):L.Point>.1f?TEXT("Опасность"):L.Peak()<.06f?TEXT("Фон"):
            L.Scrap>L.Structure?TEXT("Мелкий металл"):TEXT("Конструкция");
        Text(1279,663,Category,25,Paper,true);
        Text(1839,667,FString::Printf(TEXT("Точек   %d"),F.PointCount),19,Silk,false,216,1);
        auto Row=[&](int Y,const TCHAR* Caption,float Level,C Color){
            Text(1280,Y,Caption,19,Color,true);
            Box(1514,Y+10,248,5,Tint(Paper,.15f));Box(1514,Y+10,248*Level,5,Color);
            Text(1839,Y,FString::Printf(TEXT("%.2f"),Level),19,Paper,false,72,1);
        };
        Row(714,TEXT("Мелкий металл"),L.Scrap,Fine);
        Row(752,TEXT("Конструкции"),L.Structure,Wide);
        Row(790,TEXT("Опасность"),L.Point,Risk);
        Text(1280,850,FString::Printf(TEXT("Источники   %d      •      F2   Скрыть поле"),F.Sources.Num()),18,Ash);
    }
#endif
    void Gameplay(const UStationPanel& Panel){
        if(W.Failed){
            const float A=FMath::SmoothStep(0.f,.078f,W.Recovery)*(1-FMath::SmoothStep(.72f,1.93f,W.Recovery));
            Fill(C(1,1,1,A));return;
        }
        if(W.Ending.Busy() && W.Ending.Coda<0){
            Inspection(Panel);
            return;
        }
        if(Panel.Feed.Dialogue.Fade>0){Conversation(Panel.Feed.Dialogue);return;}
        if(W.Ending.Coda>=0){
            const float T=W.Ending.Coda-FStationFinale::TitleAt;
            if(T>0){
                const FString Label=TEXT("ПРОДОЛЖЕНИЕ СЛЕДУЕТ");
                const float A=FMath::SmoothStep(0.f,.85f,T)*(1-FMath::SmoothStep(6.6f,8.2f,T));
                Fill(C(0,0,0,FMath::SmoothStep(.67f,3.8f,T)));
                const auto E=Extent(Label,Font(170,true,true));
                Text(960,540-E.Y*.5f,Label,170,Tint(C::White,A),true,-1680,.5f,true);
            }
            return;
        }
        if(W.Map){Map();return;}
        if(W.Story.Done()){
            const double T=S.FinishAge;
            const float Fade48=T<1.46?FMath::SmoothStep(.3,1.42,T):1.-FMath::SmoothStep(1.46,2.85,T);
            Fill(Tint(Charcoal,Fade48));return;
        }
        bool Title=S.TitleAge>=0 && S.TitleAge<5.24f && !W.Story.Radio;
        if(Title)Location();
        if(!Title){
            Objective(Panel);
            FieldGuide();
            if(!W.Story.Locked() && W.Story.Events.Contains(TEXT("mission_received")))Tool();
            Field(Panel);
        }
        if(!Title && !W.Story.Radio)FloatingDialogue(Panel);
#if !UE_BUILD_SHIPPING
        if(W.Debug && W.Shapes)SignalMap();
        else if(W.Debug)Text(64,244,FString::Printf(TEXT("STAGE %d    %s"),W.Stage,*W.Story.Id),22,Ochre,true);
#endif
    }
