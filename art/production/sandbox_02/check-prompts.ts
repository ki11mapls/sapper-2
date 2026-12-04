import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { compileTexturePrompt } from "C:/Users/Admin/pixel-studio/src/server/world/core.ts";
import { compileMapObjectPrompt, compileScenePrompt } from "C:/Users/Admin/pixel-studio/src/server/scenes/core.ts";

const snapshot = JSON.parse(readFileSync("C:/Users/Admin/sapper/art/production/sandbox_02/project-before.json", "utf8").replace(/^\uFEFF/, ""));
let count = 0;
for (const policy of ["guided", "strict"] as const) {
  for (const language of ["en", "pt-BR"] as const) {
    const style = structuredClone(snapshot.style.payload);
    style.palette.policy = policy;
    const common = {language, brief:"A wet swamp material", size:[64,64] as [number,number], style};
    const prompts = [
      compileTexturePrompt({...common, axes:{x:true,y:true}, references:0}),
      compileMapObjectPrompt({...common, projection:"three_quarter", backgroundKey:null, alpha:true}),
      compileScenePrompt({...common, projection:"three_quarter", backgroundKey:null, alpha:false, references:0, composition:"", lighting:"", requiredElements:[]}),
    ];
    for (const prompt of prompts) {
      assert(!prompt.includes("few colors") && !prompt.includes("poucas cores"));
      if (policy === "guided") assert(prompt.includes(language === "en" ? "no fixed color count" : "sem limite fixo"));
      else assert(prompt.includes(language === "en" ? "strict project palette" : "paleta estrita"));
      count++;
    }
  }
}
console.log(`PROMPT_POLICY_OK: ${count} texture/object/scene checks, guided and strict, EN/PT`);
