module VariantConfigFramework

import RedFileSystem.*

// Owns the RedFileSystem storage that holds shipped <modId>.variants.json config files.
// Separate from RCF's own storage so its .schema.json auto-loader never double-registers our mods.
public class VCF_StoreService extends ScriptableService {
  private let m_storage: ref<FileSystemStorage>;

  private cb func OnLoad() -> Void {
    // storage name must match [A-Za-z]{3,24}
    this.m_storage = FileSystem.GetStorage("VariantConfigFramework");
  }

  public func GetStorage() -> ref<FileSystemStorage> {
    return this.m_storage;
  }

  public static func Get() -> ref<VCF_StoreService> {
    return GameInstance.GetScriptableServiceContainer().GetService(n"VariantConfigFramework.VCF_StoreService") as VCF_StoreService;
  }
}
