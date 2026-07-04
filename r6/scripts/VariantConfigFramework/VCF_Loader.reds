module VariantConfigFramework

import RedData.Json.*
import RedFileSystem.*
import RedscriptConfigFramework.*

// Discovers every shipped <modId>.variants.json at session start, registers it with RCF, and
// applies its default/saved variant state to the world. This is the whole "engine" - one system,
// then mod authors only ever ship a JSON file. (mirrors DVRCF_JsonLoader's lifecycle)
public class VCF_Loader extends ScriptableSystem {
  private func OnAttach() -> Void {
    GameInstance.GetCallbackSystem()
      .RegisterCallback(n"Session/Ready", this, n"OnSessionReady")
      .SetLifetime(CallbackLifetime.Forever);
  }

  protected cb func OnSessionReady(event: ref<GameSessionEvent>) -> Void {
    let reqs = GameInstance.GetSystemRequestsHandler();
    if IsDefined(reqs) && reqs.IsPreGame() {
      return;
    }

    let gi: GameInstance = this.GetGameInstance();
    let svc: ref<VCF_StoreService> = VCF_StoreService.Get();
    if !IsDefined(svc) {
      return;
    }
    let storage: ref<FileSystemStorage> = svc.GetStorage();
    if !IsDefined(storage) {
      return;
    }

    let files: array<ref<File>> = storage.GetFiles();
    let i: Int32 = 0;
    while i < ArraySize(files) {
      let f: ref<File> = files[i];
      if IsDefined(f) && StrEndsWith(f.GetFilename(), ".variants.json") {
        let obj: ref<JsonObject> = f.ReadAsJson() as JsonObject;
        if IsDefined(obj) {
          let p: ref<VCF_Provider> = new VCF_Provider();
          p.Init(obj);
          if StrLen(p.modId) > 0 {
            DVRCF.Register(gi, p.modId, p.displayName, p.description, p);
            p.ApplyAll();
          }
        }
      }
      i += 1;
    }
  }
}
