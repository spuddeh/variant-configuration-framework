module VariantConfigFramework

import RedData.Json.*
import RedscriptConfigFramework.*

// One variant binding parsed from a *.variants.json row.
//   toggle   -> a single variant name shown/hidden by a Bool
//   dropdown -> one variant name per option index; the selected index is shown, the rest hidden
public class VCF_Binding {
  public let key: String;
  public let isToggle: Bool;
  public let isNif: Bool;              // true = Native Interactions project toggle (no world variant)
  public let nodeRef: String;          // ArchiveXL prefab node ref, e.g. "$/#H10_..._Variants"
  public let variant: String;          // toggle: the variant name
  public let variants: array<String>;  // dropdown: variant name per option index
  public let nifProject: String;       // NIF: the project name passed to NativeInteractions.ToggleProject
}

// A DVRCF provider whose bindings drive ArchiveXL prefab variants live through Codeware's
// WorldStateSystem. Built entirely from a shipped <modId>.variants.json - the mod author writes
// no Redscript. Mirrors DVRCF_JsonProvider's parsing, then adds the world-apply half RCF lacks.
public class VCF_Provider extends DVRCF_Provider {
  public let modId: String;
  public let displayName: String;
  public let description: String;

  private let m_schema: ref<DVRCF_Schema>;
  private let m_values: ref<JsonObject>;
  private let m_defaults: ref<JsonObject>;
  private let m_style: DVRCF_TabStyle;
  private let m_bindings: array<ref<VCF_Binding>>;

  public func Init(root: ref<JsonObject>) -> Void {
    this.m_schema = new DVRCF_Schema();
    this.m_values = new JsonObject();
    this.m_defaults = new JsonObject();
    this.m_style = DVRCF_TabStyle.Classic;
    if !IsDefined(root) {
      return;
    }

    this.modId = root.HasKey("modId") ? root.GetKeyString("modId") : "";
    this.displayName = root.HasKey("displayName") ? root.GetKeyString("displayName") : this.modId;
    this.description = root.HasKey("description") ? root.GetKeyString("description") : "";
    if root.HasKey("tabStyle") && Equals(root.GetKeyString("tabStyle"), "Buttons") {
      this.m_style = DVRCF_TabStyle.Buttons;
    }
    this.m_schema.title = this.displayName;

    if root.HasKey("tabs") {
      let tabs: ref<JsonArray> = root.GetKey("tabs") as JsonArray;
      if IsDefined(tabs) {
        let ti: Uint32 = 0u;
        while ti < tabs.GetSize() {
          let tabObj: ref<JsonObject> = tabs.GetItem(ti) as JsonObject;
          if IsDefined(tabObj) {
            this.ParseTab(tabObj);
          }
          ti += 1u;
        }
      }
    }
    this.CopyDefaultsIntoValues();
  }

  private func ParseTab(tabObj: ref<JsonObject>) -> Void {
    let tab: ref<DVRCF_Tab> = new DVRCF_Tab();
    tab.name = tabObj.HasKey("name") ? tabObj.GetKeyString("name") : "";
    if tabObj.HasKey("sections") {
      let secs: ref<JsonArray> = tabObj.GetKey("sections") as JsonArray;
      if IsDefined(secs) {
        let si: Uint32 = 0u;
        while si < secs.GetSize() {
          let secObj: ref<JsonObject> = secs.GetItem(si) as JsonObject;
          if IsDefined(secObj) {
            this.ParseSection(tab, secObj);
          }
          si += 1u;
        }
      }
    }
    ArrayPush(this.m_schema.tabs, tab);
  }

  private func ParseSection(tab: ref<DVRCF_Tab>, secObj: ref<JsonObject>) -> Void {
    let sec: ref<DVRCF_Section> = new DVRCF_Section();
    sec.name = secObj.HasKey("name") ? secObj.GetKeyString("name") : "";
    if secObj.HasKey("rows") {
      let rows: ref<JsonArray> = secObj.GetKey("rows") as JsonArray;
      if IsDefined(rows) {
        let ri: Uint32 = 0u;
        while ri < rows.GetSize() {
          let rowObj: ref<JsonObject> = rows.GetItem(ri) as JsonObject;
          if IsDefined(rowObj) {
            this.ParseRow(sec, rowObj);
          }
          ri += 1u;
        }
      }
    }
    ArrayPush(tab.sections, sec);
  }

  private func ParseRow(sec: ref<DVRCF_Section>, rowObj: ref<JsonObject>) -> Void {
    let kind: String = rowObj.HasKey("kind") ? rowObj.GetKeyString("kind") : "";
    let r: ref<DVRCF_Row> = new DVRCF_Row();
    r.key = rowObj.HasKey("key") ? rowObj.GetKeyString("key") : "";
    r.label = rowObj.HasKey("label") ? rowObj.GetKeyString("label") : "";
    r.tooltip = rowObj.HasKey("tooltip") ? rowObj.GetKeyString("tooltip") : "";

    if Equals(kind, "toggle") {
      r.kind = DVRCF_RowKind.Toggle;
      this.m_defaults.SetKeyBool(r.key, rowObj.HasKey("default") && rowObj.GetKeyBool("default"));
      if rowObj.HasKey("nifProject") {
        this.AddNifBinding(r.key, rowObj);
      } else {
        this.AddToggleBinding(r.key, rowObj);
      }
    }
    if Equals(kind, "dropdown") {
      r.kind = DVRCF_RowKind.Dropdown;
      if rowObj.HasKey("options") {
        let opts: ref<JsonArray> = rowObj.GetKey("options") as JsonArray;
        if IsDefined(opts) {
          let oi: Uint32 = 0u;
          while oi < opts.GetSize() {
            ArrayPush(r.options, opts.GetItemString(oi));
            oi += 1u;
          }
        }
      }
      this.m_defaults.SetKeyInt64(r.key, rowObj.HasKey("default") ? rowObj.GetKeyInt64("default") : 0l);
      this.AddDropdownBinding(r.key, rowObj);
    }
    if Equals(kind, "header") || Equals(kind, "group") {
      r.kind = DVRCF_RowKind.Header;
    }
    if Equals(kind, "button") {
      r.kind = DVRCF_RowKind.Button;
    }
    // "label" and unknown kinds fall through to DVRCF_RowKind.Label (enum value 0), display only.

    ArrayPush(sec.rows, r);
  }

  private func AddToggleBinding(key: String, rowObj: ref<JsonObject>) -> Void {
    let nodeRef: String = rowObj.HasKey("nodeRef") ? rowObj.GetKeyString("nodeRef") : "";
    if StrLen(nodeRef) == 0 {
      return;
    }
    let b: ref<VCF_Binding> = new VCF_Binding();
    b.key = key;
    b.isToggle = true;
    b.nodeRef = nodeRef;
    b.variant = rowObj.HasKey("variant") ? rowObj.GetKeyString("variant") : "";
    ArrayPush(this.m_bindings, b);
  }

  private func AddNifBinding(key: String, rowObj: ref<JsonObject>) -> Void {
    let project: String = rowObj.HasKey("nifProject") ? rowObj.GetKeyString("nifProject") : "";
    if StrLen(project) == 0 {
      return;
    }
    let b: ref<VCF_Binding> = new VCF_Binding();
    b.key = key;
    b.isNif = true;
    b.nifProject = project;
    ArrayPush(this.m_bindings, b);
  }

  private func AddDropdownBinding(key: String, rowObj: ref<JsonObject>) -> Void {
    let nodeRef: String = rowObj.HasKey("nodeRef") ? rowObj.GetKeyString("nodeRef") : "";
    if StrLen(nodeRef) == 0 {
      return;
    }
    let b: ref<VCF_Binding> = new VCF_Binding();
    b.key = key;
    b.isToggle = false;
    b.nodeRef = nodeRef;
    if rowObj.HasKey("variants") {
      let vs: ref<JsonArray> = rowObj.GetKey("variants") as JsonArray;
      if IsDefined(vs) {
        let vi: Uint32 = 0u;
        while vi < vs.GetSize() {
          ArrayPush(b.variants, vs.GetItemString(vi));
          vi += 1u;
        }
      }
    }
    ArrayPush(this.m_bindings, b);
  }

  private func CopyDefaultsIntoValues() -> Void {
    let keys: array<String> = this.m_defaults.GetKeys();
    let i: Int32 = 0;
    while i < ArraySize(keys) {
      this.m_values.SetKey(keys[i], this.m_defaults.GetKey(keys[i]));
      i += 1;
    }
  }

  // --- world apply -------------------------------------------------------

  private func FindBinding(key: String) -> ref<VCF_Binding> {
    let i: Int32 = 0;
    while i < ArraySize(this.m_bindings) {
      if Equals(this.m_bindings[i].key, key) {
        return this.m_bindings[i];
      }
      i += 1;
    }
    return null;
  }

  private func ApplyBinding(b: ref<VCF_Binding>) -> Void {
    if !IsDefined(b) {
      return;
    }
    if b.isNif {
      this.ApplyNif(b.nifProject, this.GetBool(b.key));
      return;
    }
    let wss: ref<WorldStateSystem> = GameInstance.GetWorldStateSystem();
    if !IsDefined(wss) {
      return;
    }
    let nr: NodeRef = CreateNodeRef(b.nodeRef);
    if b.isToggle {
      wss.TogglePrefabVariant(nr, StringToName(b.variant), this.GetBool(b.key));
    } else {
      let sel: Int32 = this.GetInt(b.key);
      let i: Int32 = 0;
      while i < ArraySize(b.variants) {
        wss.TogglePrefabVariant(nr, StringToName(b.variants[i]), i == sel);
        i += 1;
      }
    }
  }

  private func ApplyKey(key: String) -> Void {
    this.ApplyBinding(this.FindBinding(key));
  }

  // Optional NIF (Native Interactions Framework) support, done by reflection so the base engine never
  // references NIF's types and therefore still compiles when NIF is not installed. If NIF is absent the
  // service is null and this is a harmless no-op; if present, invoking ToggleProject via RTTI triggers
  // NIF's CET-side Observe callback, which enables/disables the interaction project.
  public func ApplyNif(project: String, state: Bool) -> Void {
    let svc = GameInstance.GetScriptableServiceContainer().GetService(n"NativeInteractions");
    if !IsDefined(svc) {
      return;
    }
    let args: array<Variant>;
    ArrayPush(args, ToVariant(project));
    ArrayPush(args, ToVariant(state));
    Reflection.Call(svc, n"ToggleProject", args);
  }

  // Push every current value to the world. Called once after register so first-run defaults apply
  // (RCF only calls Set* on restore, not on the initial default seed).
  public func ApplyAll() -> Void {
    let i: Int32 = 0;
    while i < ArraySize(this.m_bindings) {
      this.ApplyBinding(this.m_bindings[i]);
      i += 1;
    }
  }

  // --- DVRCF_Provider contract -------------------------------------------

  public func BuildSchema() -> ref<DVRCF_Schema> {
    return this.m_schema;
  }

  public func GetTabStyle() -> DVRCF_TabStyle {
    return this.m_style;
  }

  public func GetBool(key: String) -> Bool {
    if this.m_values.HasKey(key) {
      return this.m_values.GetKeyBool(key);
    }
    return false;
  }
  public func SetBool(key: String, value: Bool) -> Void {
    this.m_values.SetKeyBool(key, value);
    this.ApplyKey(key);
  }

  public func GetInt(key: String) -> Int32 {
    if this.m_values.HasKey(key) {
      return Cast<Int32>(this.m_values.GetKeyInt64(key));
    }
    return 0;
  }
  public func SetInt(key: String, value: Int32) -> Void {
    this.m_values.SetKeyInt64(key, Cast<Int64>(value));
    this.ApplyKey(key);
  }

  public func GetFloat(key: String) -> Float {
    if this.m_values.HasKey(key) {
      return Cast<Float>(this.m_values.GetKeyDouble(key));
    }
    return 0.0;
  }
  public func SetFloat(key: String, value: Float) -> Void {
    this.m_values.SetKeyDouble(key, Cast<Double>(value));
  }

  // The one script-less button action: restore shipped defaults, then re-apply to the world.
  public func OnButton(key: String) -> Void {
    this.CopyDefaultsIntoValues();
    this.ApplyAll();
  }
}
