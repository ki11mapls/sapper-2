#include "StationMode.h"
#if WITH_EDITOR
#include "Animation/AnimBlueprint.h"
#include "AnimGraphNode_Root.h"
#include "AnimGraphNode_Slot.h"
#include "EdGraph/EdGraph.h"
#include "EdGraph/EdGraphSchema.h"
#include "Kismet2/BlueprintEditorUtils.h"
#include "Kismet2/KismetEditorUtilities.h"

bool AStationMode::SetupLocomotion(UAnimBlueprint* Blueprint)
{
    if(!Blueprint) return false;
    TArray<UEdGraph*> Graphs;
    Blueprint->GetAllGraphs(Graphs);
    for(auto* Graph:Graphs){
        TArray<UAnimGraphNode_Root*> Roots;
        Graph->GetNodesOfClass(Roots);
        if(Roots.IsEmpty()) continue;
        auto* Input=Roots[0]->FindPin(TEXT("Result"));
        if(!Input) return false;
        if(!Input->LinkedTo.IsEmpty()) return true;
        FGraphNodeCreator<UAnimGraphNode_Slot> Creator(*Graph);
        auto* Slot=Creator.CreateNode(false);
        Slot->Node.SlotName=TEXT("DefaultSlot");
        Slot->NodePosX=Roots[0]->NodePosX-320;
        Slot->NodePosY=Roots[0]->NodePosY;
        Creator.Finalize();
        for(auto* Pin:Slot->Pins) if(Pin->Direction==EGPD_Output && Graph->GetSchema()->TryCreateConnection(Pin,Input)){
            FBlueprintEditorUtils::MarkBlueprintAsStructurallyModified(Blueprint);
            FKismetEditorUtilities::CompileBlueprint(Blueprint);
            return Blueprint->Status!=BS_Error;
        }
    }
    return false;
}
#endif
