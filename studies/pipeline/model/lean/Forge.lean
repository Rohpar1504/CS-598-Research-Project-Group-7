import Companion.Cli

/-!
Executable model of the `forge` program (`/Users/rohanpareek/companion-runs/forge/forge.py`).

Scope: every command that reads or changes stored state, with the per-invocation flags
that change its behaviour: `--revision` (`Action.rev`: 0 = 1.0, 1 = 1.1, 2 = 1.2),
`--scope system`, `--role`, and whether a rules file is configured (`Action.rules`).
Not modelled: `--config`, the plugin registry, and `--revision latest`.

Ids: every resource is identified by its position in its own creation order (the first
blueprint created is 0, the first allocation created is 0, ...). Ids are never reused.
Names and other strings are naturals; the adapter maps them to strings.

Output shapes follow the program's JSON. An absent value is `null` in the model (`Option`),
except `tenant_id`, which the program omits below revision 1.1 (see `AllocView`).
Timestamps (`created_at`), error detail text and the `revision` key are not modelled.
Collections the program sorts by a timestamp or a random uuid are modelled in a fixed
order by abstract id (see the `*Before` comparators); the adapter re-sorts the program's
output the same way before comparing.
-/

open Lean

namespace Forge

/-! ## Values that cross the JSON boundary -/

/-- A requirement set: `resource_count`, `resource_type`, and `capabilities` when the key is present. -/
structure ReqSet where
  resource_count : Nat
  resource_type  : Nat
  capabilities   : Option (List Nat)
deriving BEq, Hashable, Repr, ToJson, FromJson

/-- Image argument: absent (no `--image`), a known-form uuid `ok k`, or a malformed value. -/
inductive Img where
  | absent
  | ok (k : Nat)
  | bad
deriving BEq, Repr, ToJson, FromJson

/-- The `tenant_id` key of an allocation bind: absent, `null`, a string, or a non-string. -/
inductive TenantIn where
  | absent
  | unset
  | str (k : Nat)
  | bad
deriving BEq, Repr, ToJson, FromJson

inductive Op where
  | add
  | remove
  | bogus
deriving BEq, Repr, ToJson, FromJson

structure OpIn where
  alloc : Nat
  op    : Op
deriving BEq, Repr, ToJson, FromJson

inductive BStat where
  | bound
  | unbound
  | other
deriving BEq, Repr, ToJson, FromJson

/-- Unit list filters: the named flags (`--category` etc.) and the generic `--filter` keys this model supports. -/
inductive UFilter where
  | category (v : Nat)
  | manufacturer (v : Nat)
  | host (v : Nat)
  | status (active : Bool)
  | capacity (n : Nat)
  | parentNull
deriving BEq, Repr, ToJson, FromJson

inductive MFilter where
  | firmwareNull
  | firmware (k : Nat)
  | componentType (c : Nat)
deriving BEq, Repr, ToJson, FromJson

/-! ## Actions -/

/-- One program command. Ids are creation-order positions; `Nat` strings map to `name-k` etc. -/
inductive Cmd where
  | blueprintCreate (name : Option Nat) (sets : List ReqSet)
  | blueprintList
  | blueprintGetId (id : Nat)
  | blueprintGetName (name : Nat)
  | blueprintDeleteId (id : Nat)
  | blueprintDeleteNames (names : List Nat)
  | allocCreate (blueprint : Option Nat)
  | allocList (assign : Option Nat) (status : Option BStat)
  | allocGet (id : Nat)
  | allocBind (assign : Option Nat) (ops : List OpIn) (tenant : TenantIn)
  | allocDelete (assign : Option Nat) (ids : Option (List Nat))
  | unitCreate (category manufacturer host : Option Nat) (capacity : Nat) (caps : List Nat)
      (parent : Option Nat) (extra : Bool)
  | unitList (filters : List UFilter)
  | unitGet (id : Nat)
  | unitActivate (id : Nat)
  | unitDeactivate (id : Nat)
  | ledgerCapabilities
  | moduleCreate (unitId : Nat) (component : Option Nat) (image : Img)
  | moduleList (unitId : Option Nat) (filters : List MFilter)
  | moduleGet (id : Nat)
  | moduleFlash (id : Nat) (image : Img)
  | tagCreate (owner : Nat) (key value : Option Nat)
  | tagList (owner : Option Nat) (key : Option Nat)
  | tagGet (id : Nat)
  | tagDelete (id : Nat)
  | tagUpdate
  | schemaInit
  | schemaVersion
  | schemaUpgrade
  | version
  | readiness
deriving BEq, Repr, ToJson, FromJson

/-- `--scope`: `system` is refused for the protected blueprint operations. -/
inductive Scope where
  | project
  | system
deriving BEq, Repr, ToJson, FromJson

/-- `--role`: absent, or a named role. The rules file requires `admin` for protected operations. -/
inductive Role where
  | absent
  | admin
  | viewer
deriving BEq, Repr, ToJson, FromJson

/-- A request: the `--revision` it runs with (0 = 1.0, 1 = 1.1, 2 = 1.2), the caller's scope and
role, whether a rules file is configured (`--rules-file`, which protects blueprint create and
delete with role `admin`), and the command. -/
structure Action where
  rev : Nat
  scope : Scope
  role : Role
  rules : Bool
  cmd : Cmd
deriving BEq, Repr, ToJson, FromJson

/-! ## State -/

structure BP where
  id    : Nat
  name  : Nat
  sets  : List ReqSet
deriving BEq, Hashable, Repr

structure AL where
  id     : Nat
  bp     : Nat
  idx    : Nat
  assign : Option Nat
  bound  : Bool
  tenant : Option Nat
deriving BEq, Hashable, Repr

structure UN where
  id       : Nat
  category : Nat
  manufacturer : Nat
  host     : Nat
  capacity : Nat
  caps     : List Nat
  parent   : Option Nat
  mods     : List Nat
  active   : Bool
deriving BEq, Hashable, Repr

structure MO where
  id     : Nat
  unitId : Nat
  comp   : Nat
  img    : Option Nat
deriving BEq, Hashable, Repr

structure TG where
  id    : Nat
  owner : Nat
  key   : Nat
  value : Nat
deriving BEq, Hashable, Repr

structure State where
  bps    : List BP := []
  nBp    : Nat := 0
  als    : List AL := []
  nAl    : Nat := 0
  uns    : List UN := []
  nUn    : Nat := 0
  mos    : List MO := []
  nMo    : Nat := 0
  tgs    : List TG := []
  nTg    : Nat := 0
  schema : Option Nat := none
deriving BEq, Hashable, Repr

/-! ## Outputs and observations -/

structure BlueprintView where
  uuid : Nat
  name : Nat
  requirement_sets : List ReqSet
deriving BEq, Repr, ToJson, FromJson

structure AllocView where
  uuid : Nat
  blueprint_name : Nat
  requirement_set_index : Nat
  assignment_id : Option Nat
  binding_status : String
  /-- Absent below revision 1.1 (the program omits the key); otherwise `null` or the tenant. -/
  tenant_id : Option (Option Nat)
deriving BEq, Repr

instance : ToJson AllocView where
  toJson v :=
    Json.mkObj ([("uuid", toJson v.uuid), ("blueprint_name", toJson v.blueprint_name),
      ("requirement_set_index", toJson v.requirement_set_index),
      ("assignment_id", toJson v.assignment_id), ("binding_status", toJson v.binding_status)]
      ++ (match v.tenant_id with
        | none => []
        | some t => [("tenant_id", toJson t)]))

instance : FromJson AllocView where
  fromJson? j := do
    let uuid ← j.getObjValAs? Nat "uuid"
    let blueprint_name ← j.getObjValAs? Nat "blueprint_name"
    let requirement_set_index ← j.getObjValAs? Nat "requirement_set_index"
    let assignment_id ← j.getObjValAs? (Option Nat) "assignment_id"
    let binding_status ← j.getObjValAs? String "binding_status"
    let tenant_id : Option (Option Nat) ←
      match j.getObjVal? "tenant_id" with
      | .ok v => (some <$> (fromJson? v : Except String (Option Nat)))
      | .error _ => pure none
    pure { uuid, blueprint_name, requirement_set_index, assignment_id, binding_status, tenant_id }

structure UnitView where
  uuid : Nat
  category : Nat
  manufacturer : Nat
  host : Nat
  capacity : Nat
  capabilities : List Nat
  parent_uuid : Option Nat
  module_uuids : List Nat
  reserved_capacity : Nat
  status : String
deriving BEq, Repr, ToJson, FromJson

structure ModView where
  uuid : Nat
  unit_uuid : Nat
  component_type : Nat
  firmware_image : Option Nat
deriving BEq, Repr, ToJson, FromJson

structure TagView where
  uuid : Nat
  module_uuid : Nat
  key : Nat
  value : Nat
deriving BEq, Repr, ToJson, FromJson

structure VersionInfo where
  max_revision : String
  min_revision : String
deriving BEq, Repr, ToJson, FromJson

inductive Out where
  | error (category : String)
  | blueprint (b : BlueprintView)
  | blueprints (bs : List BlueprintView)
  | deleted (n : Nat)
  | allocOne (a : AllocView)
  | allocs (xs : List AllocView)
  | status (s : String)
  | schemaVersion (version : String)
  | schemaUp (status : String) (version : String)
  | unitOne (u : UnitView)
  | units (xs : List UnitView)
  | caps (cs : List Nat)
  | moduleOne (m : ModView)
  | modules (xs : List ModView)
  | tagOne (t : TagView)
  | tags (xs : List TagView)
  | versionInfo (v : VersionInfo)
  | readiness (r : String)
deriving BEq, Repr, ToJson, FromJson

structure Obs where
  blueprints  : List BlueprintView
  allocations : List AllocView
  units       : List UnitView
  modules     : List ModView
  tags        : List TagView
  schema      : Option Nat
deriving BEq, Repr, ToJson, FromJson

/-! ## Helpers -/

def flat (xss : List (List α)) : List α := xss.foldr (· ++ ·) []

/-- Number a list from `from`. -/
def zipFrom : List α → Nat → List (Nat × α)
  | [], _ => []
  | x :: xs, i => (i, x) :: zipFrom xs (i + 1)

/-- Allocations per requirement set: a set holding the capability `category=TYPE_A` (abstract 0) gets two. -/
def multiplicity (rs : ReqSet) : Nat :=
  match rs.capabilities with
  | some cs => if cs.contains 0 then 2 else 1
  | none => 1

/-- Allocations for the given requirement-set indices, with consecutive ids from `base`. -/
def mkAllocs (bpName : Nat) : List Nat → Nat → List AL
  | [], _ => []
  | i :: is, id =>
    { id := id, bp := bpName, idx := i, assign := none, bound := false, tenant := none }
      :: mkAllocs bpName is (id + 1)

def bpView (b : BP) : BlueprintView :=
  { uuid := b.id, name := b.name, requirement_sets := b.sets }

def alView (rev : Nat) (a : AL) : AllocView :=
  { uuid := a.id, blueprint_name := a.bp, requirement_set_index := a.idx,
    assignment_id := a.assign,
    binding_status := if a.bound then "bound" else "unbound",
    tenant_id := if decide (rev ≥ 1) then some a.tenant else none }

def unView (u : UN) : UnitView :=
  { uuid := u.id, category := u.category, manufacturer := u.manufacturer, host := u.host,
    capacity := u.capacity, capabilities := u.caps, parent_uuid := u.parent,
    module_uuids := u.mods,
    reserved_capacity := if u.active then 0 else u.capacity,
    status := if u.active then "active" else "inactive" }

def moView (m : MO) : ModView :=
  { uuid := m.id, unit_uuid := m.unitId, component_type := m.comp, firmware_image := m.img }

def tgView (t : TG) : TagView :=
  { uuid := t.id, module_uuid := t.owner, key := t.key, value := t.value }

/-- Program order of units: by host, then category, then creation. -/
def unitBefore (a b : UN) : Bool :=
  decide (a.host < b.host) ||
    (a.host == b.host && (decide (a.category < b.category) ||
      (a.category == b.category && decide (a.id ≤ b.id))))

/-- Program order of modules: by unit, then creation. -/
def modBefore (a b : MO) : Bool :=
  decide (a.unitId < b.unitId) || (a.unitId == b.unitId && decide (a.id ≤ b.id))

/-- Program order of tags: by module, then key, then creation. -/
def tagBefore (a b : TG) : Bool :=
  decide (a.owner < b.owner) ||
    (a.owner == b.owner && (decide (a.key < b.key) ||
      (a.key == b.key && decide (a.id ≤ b.id))))

def natSorted (xs : List Nat) : List Nat := xs.mergeSort (fun a b => decide (a ≤ b))

/-! ## Blueprints -/

def hasBlueprintNamed (s : State) (n : Nat) : Bool := s.bps.any (·.name == n)

def cmdBlueprintCreate (s : State) (name : Option Nat) (sets : List ReqSet) : State × Out :=
  match name with
  | none => (s, .error "validation_error")
  | some n =>
    if sets.isEmpty || sets.any (·.resource_count == 0) then (s, .error "validation_error")
    else if hasBlueprintNamed s n then (s, .error "conflict")
    else
      let b : BP := { id := s.nBp, name := n, sets := sets }
      ({ s with bps := s.bps ++ [b], nBp := s.nBp + 1 }, .blueprint (bpView b))

def cmdBlueprintGetId (s : State) (id : Nat) : State × Out :=
  match s.bps.find? (·.id == id) with
  | some b => (s, .blueprint (bpView b))
  | none => (s, .error "not_found")

/-- Get by name needs revision 1.2; below that the program refuses before looking. -/
def cmdBlueprintGetName (rev : Nat) (s : State) (n : Nat) : State × Out :=
  if decide (rev < 2) then (s, .error "revision_too_low")
  else match s.bps.find? (·.name == n) with
    | some b => (s, .blueprint (bpView b))
    | none => (s, .error "not_found")

def cmdBlueprintDeleteId (s : State) (id : Nat) : State × Out :=
  if s.bps.any (·.id == id) then
    ({ s with bps := s.bps.filter (·.id != id) }, .deleted 1)
  else (s, .error "not_found")

/-- `--names a,b`: every name must exist (an empty list is the name `""`, which does not). -/
def cmdBlueprintDeleteNames (s : State) (names : List Nat) : State × Out :=
  if names.isEmpty || names.any (fun n => !(hasBlueprintNamed s n)) then (s, .error "not_found")
  else
    let rest := s.bps.filter (fun b => !(names.contains b.name))
    ({ s with bps := rest }, .deleted (s.bps.length - rest.length))

/-! ## Allocations -/

def cmdAllocCreate (rev : Nat) (s : State) (bpName : Option Nat) : State × Out :=
  match bpName with
  | none => (s, .error "validation_error")
  | some n =>
    match s.bps.find? (·.name == n) with
    | none => (s, .error "not_found")
    | some b =>
      let idxs := flat ((zipFrom b.sets 0).map fun (i, rs) => List.replicate (multiplicity rs) i)
      let created := mkAllocs n idxs s.nAl
      ({ s with als := s.als ++ created, nAl := s.nAl + created.length },
        .allocs (created.map (alView rev)))

def allocMatches (assign : Option Nat) (st : Option BStat) (a : AL) : Bool :=
  (match assign with
    | some k => a.assign == some k
    | none => true) &&
  (match st with
    | some .bound => a.bound
    | some .unbound => !a.bound
    | some .other => false
    | none => true)

def cmdAllocGet (rev : Nat) (s : State) (id : Nat) : State × Out :=
  match s.als.find? (·.id == id) with
  | some a => (s, .allocOne (alView rev a))
  | none => (s, .error "not_found")

/-- Bind (`add`) or unbind (`remove`) allocations to an assignment. Checks run in the program's order. -/
def cmdAllocBind (rev : Nat) (s : State) (assign : Option Nat) (ops : List OpIn)
    (tenant : TenantIn) : State × Out :=
  match assign with
  | none => (s, .error "validation_error")
  | some a =>
    if ops.isEmpty then (s, .error "validation_error")
    else if tenant != .absent && decide (rev < 1) then (s, .error "revision_too_low")
    else if tenant == .bad then (s, .error "validation_error")
    else if ops.any (fun o => o.op == .bogus) then (s, .error "invalid_operation")
    else if ops.any (fun o => !(s.als.any (·.id == o.alloc))) then (s, .error "not_found")
    else if ops.any (fun o => o.op == .add)
        && s.als.any (fun x => x.bound && x.assign == some a) then
      (s, .error "duplicate_assignment")
    else
      let tv : Option Nat := match tenant with
        | .str k => some k
        | _ => none
      let als' := s.als.map fun x =>
        match ops.find? (·.alloc == x.id) with
        | none => x
        | some o =>
          let x1 : AL := if o.op == .add then { x with bound := true, assign := some a }
            else { x with bound := false, assign := none }
          if tenant != .absent then { x1 with tenant := tv } else x1
      ({ s with als := als' }, .status "accepted")

/-- Delete by `--assignment` (no existence check) or by `--ids` (every id must exist). -/
def cmdAllocDelete (s : State) (assign : Option Nat) (ids : Option (List Nat)) : State × Out :=
  match assign, ids with
  | some a, none =>
    let rest := s.als.filter (fun x => x.assign != some a)
    ({ s with als := rest }, .deleted (s.als.length - rest.length))
  | none, some xs =>
    if xs.isEmpty || xs.any (fun i => !(s.als.any (·.id == i))) then (s, .error "not_found")
    else
      let rest := s.als.filter (fun x => !(xs.contains x.id))
      ({ s with als := rest }, .deleted (s.als.length - rest.length))
  | _, _ => (s, .error "validation_error")

/-! ## Units -/

def cmdUnitCreate (s : State) (cat man host : Option Nat) (cap : Nat) (caps : List Nat)
    (parent : Option Nat) (extra : Bool) : State × Out :=
  match cat, man, host with
  | some c, some m, some h =>
    if extra then (s, .error "validation_error")
    else
      let make (par : Option Nat) : State × Out :=
        let u : UN :=
          { id := s.nUn
            category := c
            manufacturer := m
            host := h
            capacity := cap
            caps := natSorted caps
            parent := par
            mods := []
            active := true }
        ({ s with uns := s.uns ++ [u], nUn := s.nUn + 1 }, .unitOne (unView u))
      match parent with
      | none => make none
      | some p =>
        if s.uns.any (·.id == p) then make (some p) else (s, .error "not_found")
  | _, _, _ => (s, .error "validation_error")

def unitMatches (fs : List UFilter) (u : UN) : Bool :=
  fs.all fun f => match f with
    | .category v => u.category == v
    | .manufacturer v => u.manufacturer == v
    | .host v => u.host == v
    | .status a => u.active == a
    | .capacity n => u.capacity == n
    | .parentNull => u.parent.isNone

def cmdUnitList (s : State) (fs : List UFilter) : State × Out :=
  let xs := (s.uns.filter (unitMatches fs)).mergeSort unitBefore
  (s, .units (xs.map unView))

def cmdUnitGet (s : State) (id : Nat) : State × Out :=
  match s.uns.find? (·.id == id) with
  | some u => (s, .unitOne (unView u))
  | none => (s, .error "not_found")

/-- Activate (`activate = true`) or deactivate a unit; each is refused if the unit is already in that state. -/
def cmdUnitSetActive (s : State) (id : Nat) (activate : Bool) : State × Out :=
  match s.uns.find? (·.id == id) with
  | none => (s, .error "not_found")
  | some u =>
    if u.active == activate then (s, .error "invalid_transition")
    else
      let u' : UN := { u with active := activate }
      ({ s with uns := s.uns.map fun x => if x.id == id then u' else x }, .unitOne (unView u'))

def cmdLedgerCapabilities (s : State) : State × Out :=
  let cs := flat ((s.uns.filter (·.active)).map (·.caps))
  (s, .caps (natSorted cs).eraseDups)

/-! ## Modules -/

def cmdModuleCreate (s : State) (uid : Nat) (comp : Option Nat) (img : Img) : State × Out :=
  match comp with
  | none => (s, .error "validation_error")
  | some c =>
    if img == .bad then (s, .error "invalid_image")
    else if !(s.uns.any (·.id == uid)) then (s, .error "not_found")
    else
      let imgV : Option Nat := match img with
        | .ok k => some k
        | _ => none
      let m : MO := { id := s.nMo, unitId := uid, comp := c, img := imgV }
      let uns' := s.uns.map fun u =>
        if u.id == uid then { u with mods := u.mods ++ [m.id] } else u
      ({ s with mos := s.mos ++ [m], nMo := s.nMo + 1, uns := uns' }, .moduleOne (moView m))

def modMatches (uid : Option Nat) (fs : List MFilter) (m : MO) : Bool :=
  (match uid with
    | some u => m.unitId == u
    | none => true) &&
  fs.all fun f => match f with
    | .firmwareNull => m.img.isNone
    | .firmware k => m.img == some k
    | .componentType c => m.comp == c

def cmdModuleList (s : State) (uid : Option Nat) (fs : List MFilter) : State × Out :=
  let xs := (s.mos.filter (modMatches uid fs)).mergeSort modBefore
  (s, .modules (xs.map moView))

def cmdModuleGet (s : State) (id : Nat) : State × Out :=
  match s.mos.find? (·.id == id) with
  | some m => (s, .moduleOne (moView m))
  | none => (s, .error "not_found")

/-- Flash: the image must be well-formed, the module must exist, and some module must already carry it. -/
def cmdModuleFlash (s : State) (mid : Nat) (img : Img) : State × Out :=
  match img with
  | .absent => (s, .error "validation_error")
  | .bad => (s, .error "invalid_image")
  | .ok k =>
    match s.mos.find? (·.id == mid) with
    | none => (s, .error "not_found")
    | some m =>
      if !(s.mos.any (·.img == some k)) then (s, .error "flash_failed")
      else
        let m' : MO := { m with img := some k }
        ({ s with mos := s.mos.map fun x => if x.id == mid then m' else x }, .moduleOne (moView m'))

/-! ## Tags -/

def cmdTagCreate (s : State) (owner : Nat) (key value : Option Nat) : State × Out :=
  match key, value with
  | some k, some v =>
    if !(s.mos.any (·.id == owner)) then (s, .error "not_found")
    else if s.tgs.any (fun t => t.owner == owner && t.key == k) then (s, .error "conflict")
    else
      let t : TG := { id := s.nTg, owner := owner, key := k, value := v }
      ({ s with tgs := s.tgs ++ [t], nTg := s.nTg + 1 }, .tagOne (tgView t))
  | _, _ => (s, .error "validation_error")

def tagMatches (owner : Option Nat) (key : Option Nat) (t : TG) : Bool :=
  (match owner with
    | some o => t.owner == o
    | none => true) &&
  (match key with
    | some k => t.key == k
    | none => true)

def cmdTagList (s : State) (owner : Option Nat) (key : Option Nat) : State × Out :=
  let xs := (s.tgs.filter (tagMatches owner key)).mergeSort tagBefore
  (s, .tags (xs.map tgView))

def cmdTagGet (s : State) (id : Nat) : State × Out :=
  match s.tgs.find? (·.id == id) with
  | some t => (s, .tagOne (tgView t))
  | none => (s, .error "not_found")

def cmdTagDelete (s : State) (id : Nat) : State × Out :=
  if s.tgs.any (·.id == id) then
    ({ s with tgs := s.tgs.filter (·.id != id) }, .deleted 1)
  else (s, .error "not_found")

/-! ## Schema -/

def cmdSchemaInit (s : State) : State × Out :=
  match s.schema with
  | some _ => (s, .error "conflict")
  | none => ({ s with schema := some 1 }, .status "created")

def cmdSchemaVersion (s : State) : State × Out :=
  match s.schema with
  | some v => (s, .schemaVersion (toString v))
  | none => (s, .error "not_found")

/-- The latest schema version is 1, so an existing schema is always up to date. -/
def cmdSchemaUpgrade (s : State) : State × Out :=
  match s.schema with
  | none => (s, .error "not_found")
  | some v =>
    if decide (v ≥ 1) then (s, .schemaUp "up_to_date" (toString v))
    else ({ s with schema := some (v + 1) }, .schemaUp "upgraded" (toString (v + 1)))

/-! ## The step function -/

def stepCmd (rev : Nat) (s : State) : Cmd → State × Out
  | .blueprintCreate name sets => cmdBlueprintCreate s name sets
  | .blueprintList => (s, .blueprints (s.bps.map bpView))
  | .blueprintGetId id => cmdBlueprintGetId s id
  | .blueprintGetName n => cmdBlueprintGetName rev s n
  | .blueprintDeleteId id => cmdBlueprintDeleteId s id
  | .blueprintDeleteNames ns => cmdBlueprintDeleteNames s ns
  | .allocCreate bp => cmdAllocCreate rev s bp
  | .allocList assign st => (s, .allocs ((s.als.filter (allocMatches assign st)).map (alView rev)))
  | .allocGet id => cmdAllocGet rev s id
  | .allocBind assign ops tenant => cmdAllocBind rev s assign ops tenant
  | .allocDelete assign ids => cmdAllocDelete s assign ids
  | .unitCreate c m h cap caps parent extra => cmdUnitCreate s c m h cap caps parent extra
  | .unitList fs => cmdUnitList s fs
  | .unitGet id => cmdUnitGet s id
  | .unitActivate id => cmdUnitSetActive s id true
  | .unitDeactivate id => cmdUnitSetActive s id false
  | .ledgerCapabilities => cmdLedgerCapabilities s
  | .moduleCreate uid comp img => cmdModuleCreate s uid comp img
  | .moduleList uid fs => cmdModuleList s uid fs
  | .moduleGet id => cmdModuleGet s id
  | .moduleFlash id img => cmdModuleFlash s id img
  | .tagCreate owner k v => cmdTagCreate s owner k v
  | .tagList owner k => cmdTagList s owner k
  | .tagGet id => cmdTagGet s id
  | .tagDelete id => cmdTagDelete s id
  | .tagUpdate => (s, .error "unknown_command")
  | .schemaInit => cmdSchemaInit s
  | .schemaVersion => cmdSchemaVersion s
  | .schemaUpgrade => cmdSchemaUpgrade s
  | .version => (s, .versionInfo { max_revision := "1.2", min_revision := "1.0" })
  | .readiness => (s, .readiness "pass")

def isProtected : Cmd → Bool
  | .blueprintCreate .. => true
  | .blueprintDeleteId _ => true
  | .blueprintDeleteNames _ => true
  | _ => false

/-- The access check of `_enforce_protected_operation`: system scope is always refused; with a
rules file, the caller must hold the required role. -/
def protectedDenied (a : Action) : Option Out :=
  if a.scope == .system then some (.error "forbidden")
  else if !a.rules then none
  else match a.role with
    | .admin => none
    | _ => some (.error "forbidden")

def step (s : State) (a : Action) : State × Out :=
  if isProtected a.cmd then
    match protectedDenied a with
    | some o => (s, o)
    | none => stepCmd a.rev s a.cmd
  else stepCmd a.rev s a.cmd

def observe (s : State) : Obs :=
  { blueprints := s.bps.map bpView,
    allocations := s.als.map (alView 2),
    units := s.uns.map unView,
    modules := s.mos.map moView,
    tags := s.tgs.map tgView,
    schema := s.schema }

def model : Companion.Model State Action Out Obs :=
  { init := {}, step := step, observe := observe }

/-! ## Search areas and the validation alphabet -/

def act (c : Cmd) : Action := { rev := 0, scope := .project, role := .absent, rules := false, cmd := c }
def actR (r : Nat) (c : Cmd) : Action := { act c with rev := r }
/-- A command run with an explicit scope, role and rules-file setting. -/
def actP (sc : Scope) (ro : Role) (rl : Bool) (c : Cmd) : Action :=
  { rev := 0, scope := sc, role := ro, rules := rl, cmd := c }
def opIn (k : Nat) (o : Op) : OpIn := { alloc := k, op := o }

def setT0 : ReqSet := { resource_count := 1, resource_type := 0, capabilities := none }
/-- Holds `category=TYPE_A` (abstract 0): two allocations per creation. -/
def setA : ReqSet := { resource_count := 1, resource_type := 1, capabilities := some [0] }
def setC : ReqSet := { resource_count := 2, resource_type := 0, capabilities := some [1] }
def setBad : ReqSet := { resource_count := 0, resource_type := 0, capabilities := none }

def blueprintAlphabet : List Action := [
  act (.blueprintCreate (some 0) [setT0]),
  act (.blueprintCreate (some 1) [setA]),
  act (.blueprintCreate (some 0) [setC]),
  act (.blueprintCreate none [setT0]),
  act (.blueprintCreate (some 2) []),
  act (.blueprintCreate (some 2) [setBad]),
  act .blueprintList,
  act (.blueprintGetId 0), act (.blueprintGetId 1),
  act (.blueprintGetName 0), actR 2 (.blueprintGetName 0), actR 2 (.blueprintGetName 1),
  act (.blueprintDeleteId 0),
  act (.blueprintDeleteNames [0]), act (.blueprintDeleteNames [0, 1]), act (.blueprintDeleteNames []),
  actP .project .admin true (.blueprintCreate (some 0) [setT0]),
  actP .project .viewer true (.blueprintCreate (some 1) [setA]),
  actP .project .absent true (.blueprintCreate (some 0) [setT0]),
  actP .system .absent false (.blueprintCreate (some 0) [setT0]),
  actP .project .admin true (.blueprintDeleteId 0),
  actP .project .viewer true (.blueprintDeleteNames [0]),
  actP .system .admin true (.blueprintDeleteNames [0])
]

def allocationAlphabet : List Action := [
  act (.blueprintCreate (some 0) [setT0]),
  act (.blueprintCreate (some 1) [setA]),
  act (.allocCreate (some 0)), act (.allocCreate (some 1)),
  act (.allocCreate none), act (.allocCreate (some 9)),
  act (.allocList none none), act (.allocList (some 0) none), act (.allocList none (some .bound)),
  act (.allocGet 0),
  act (.allocBind (some 0) [opIn 0 .add] .absent),
  act (.allocBind (some 1) [opIn 1 .add, opIn 0 .remove] .absent),
  act (.allocBind (some 0) [opIn 0 .remove] .absent),
  actR 1 (.allocBind (some 0) [opIn 0 .add] (.str 0)),
  act (.allocDelete (some 0) none), act (.allocDelete none (some [0]))
]

def unitAlphabet : List Action := [
  act (.unitCreate (some 0) (some 0) (some 0) 2 [] none false),
  act (.unitCreate (some 0) (some 0) (some 1) 1 [0] none false),
  act (.unitCreate (some 1) (some 0) (some 0) 3 [1] (some 0) false),
  act (.unitCreate (some 0) (some 0) (some 0) 1 [] (some 7) false),
  act (.unitCreate (some 0) none (some 0) 1 [] none false),
  act (.unitCreate (some 0) (some 0) (some 0) 1 [] none true),
  act (.unitActivate 0), act (.unitDeactivate 0), act (.unitGet 0),
  act (.unitList []), act (.unitList [.status false]), act (.unitList [.host 1]),
  act (.unitList [.parentNull]),
  act .ledgerCapabilities
]

def moduleAlphabet : List Action := [
  act (.unitCreate (some 0) (some 0) (some 0) 2 [] none false),
  act (.unitCreate (some 0) (some 0) (some 1) 2 [] none false),
  act (.moduleCreate 0 (some 0) .absent), act (.moduleCreate 0 (some 1) (.ok 0)),
  act (.moduleCreate 0 (some 0) .bad), act (.moduleCreate 9 (some 0) .absent),
  act (.moduleCreate 0 none .absent),
  act (.moduleFlash 0 (.ok 0)), act (.moduleFlash 0 (.ok 1)),
  act (.moduleFlash 0 .absent), act (.moduleFlash 0 .bad),
  act (.moduleList none []), act (.moduleList (some 0) [.firmwareNull]),
  act (.moduleList none [.firmware 0]),
  act (.moduleGet 0), act (.unitGet 0)
]

def tagAlphabet : List Action := [
  act (.unitCreate (some 0) (some 0) (some 0) 2 [] none false),
  act (.moduleCreate 0 (some 0) .absent),
  act (.tagCreate 0 (some 0) (some 0)), act (.tagCreate 0 (some 0) (some 1)),
  act (.tagCreate 0 (some 1) (some 0)), act (.tagCreate 0 none (some 0)),
  act (.tagCreate 5 (some 0) (some 0)),
  act (.tagList none none), act (.tagList (some 0) none), act (.tagList none (some 0)),
  act (.tagGet 0), act (.tagDelete 0), act .tagUpdate
]

def schemaAlphabet : List Action := [
  act .schemaInit, act .schemaVersion, act .schemaUpgrade, act .version, act .readiness
]

/-- Every command, with valid and invalid inputs, at each revision it is sensitive to. -/
def validationAlphabet : List Action :=
  blueprintAlphabet ++ allocationAlphabet ++ unitAlphabet ++ moduleAlphabet ++ tagAlphabet
    ++ schemaAlphabet ++ [
    actR 2 (.blueprintGetName 0), actR 1 (.allocBind (some 0) [opIn 0 .add] (.str 0)),
    actP .project .admin true (.blueprintCreate none [setT0]),
    actP .project .absent true (.blueprintDeleteId 9),
    actR 2 (.allocBind (some 0) [opIn 0 .add] .unset),
    actR 1 (.allocBind (some 0) [opIn 0 .add] .bad),
    act (.allocBind (some 0) [opIn 0 .bogus] .absent),
    act (.allocBind none [opIn 0 .add] .absent),
    act (.allocBind (some 0) [] .absent),
    act (.allocBind (some 0) [opIn 0 .add] .absent),
    act (.allocList (some 0) (some .unbound)),
    act (.allocList none (some .other)),
    act (.allocDelete none none),
    act (.allocDelete (some 0) (some [0])),
    act (.allocDelete none (some [])),
    act (.unitCreate (some 0) (some 0) (some 0) 2 [0] (some 0) false),
    act (.unitList [.category 0, .manufacturer 0, .capacity 2]),
    act (.unitList [.status true]),
    act (.moduleCreate 0 (some 0) (.ok 1)),
    act (.moduleList (some 0) [.componentType 0]),
    act (.moduleFlash 0 (.ok 0)),
    act (.tagCreate 0 (some 2) (some 2)),
    act (.tagList (some 0) (some 0)),
    act (.tagGet 9), act (.tagDelete 9),
    act (.blueprintDeleteNames [5]),
    act (.allocGet 9), act (.unitGet 9), act (.moduleGet 9)
  ]

def app : Companion.App State Action Out Obs :=
  { model := model
    areas := [
      { name := "blueprints", alphabet := blueprintAlphabet,
        bound := fun s => decide (s.nBp ≤ 2) },
      { name := "allocations", alphabet := allocationAlphabet,
        bound := fun s => decide (s.nBp ≤ 2) && decide (s.nAl ≤ 3) },
      { name := "units", alphabet := unitAlphabet,
        bound := fun s => decide (s.nUn ≤ 3) },
      { name := "modules", alphabet := moduleAlphabet,
        bound := fun s => decide (s.nUn ≤ 2) && decide (s.nMo ≤ 3) },
      { name := "tags", alphabet := tagAlphabet,
        bound := fun s => decide (s.nUn ≤ 1) && decide (s.nMo ≤ 2) && decide (s.nTg ≤ 3) },
      { name := "schema", alphabet := schemaAlphabet, bound := fun _ => true } ]
    validationAlphabet := validationAlphabet
    properties := [] }

end Forge
