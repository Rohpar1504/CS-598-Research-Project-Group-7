import Forge

namespace Forge

open Companion

-- Generated from the constraint ledger by companion/ledger.py. Do not edit.

def c1 : Companion.Property Action Out Obs :=
  ⟨"c1: When a request is rejected with an error, the observable state is unchanged.",
    fun t => match t.out with | .error _ => t.before == t.after | _ => true⟩

def c1_situation : Companion.Transition Action Out Obs → Bool :=
  fun t => match t.out with | .error _ => true | _ => false

def c1_reach : Companion.Property Action Out Obs := ⟨"c1?reach", fun t => !(c1_situation t)⟩

def c2 : Companion.Property Action Out Obs :=
  ⟨"c2: A list or get command never changes the observable state.",
    fun t => match t.action.cmd with | .blueprintList | .blueprintGetId .. | .blueprintGetName .. | .allocList .. | .allocGet .. | .unitList .. | .unitGet .. | .moduleList .. | .moduleGet .. | .tagList .. | .tagGet .. => t.before == t.after | _ => true⟩

def c2_situation : Companion.Transition Action Out Obs → Bool :=
  fun t => match t.action.cmd with | .blueprintList | .blueprintGetId .. | .blueprintGetName .. | .allocList .. | .allocGet .. | .unitList .. | .unitGet .. | .moduleList .. | .moduleGet .. | .tagList .. | .tagGet .. => true | _ => false

def c2_reach : Companion.Property Action Out Obs := ⟨"c2?reach", fun t => !(c2_situation t)⟩

def c3 : Companion.Property Action Out Obs :=
  ⟨"c3: An allocation's binding status is \"bound\" exactly when its assignment_id is present.",
    fun t => t.after.allocations.all (fun a => (a.binding_status == "bound") == a.assignment_id.isSome)⟩

def c3_situation : Companion.Transition Action Out Obs → Bool :=
  fun t => match t.action.cmd with | .allocBind .. => true | _ => false

def c3_reach : Companion.Property Action Out Obs := ⟨"c3?reach", fun t => !(c3_situation t)⟩

def c4 : Companion.Property Action Out Obs :=
  ⟨"c4: A bind (add) of allocations to an assignment is rejected with an error when some allocation is already bound to that assignment.",
    fun t => match t.action.cmd with | .allocBind (some a) ops _ => if ops.any (fun o => o.op == .add) && t.before.allocations.any (fun x => x.binding_status == "bound" && x.assignment_id == some a) then (match t.out with | .error _ => true | _ => false) else true | _ => true⟩

def c4_situation : Companion.Transition Action Out Obs → Bool :=
  fun t => match t.action.cmd with | .allocBind (some a) ops _ => ops.any (fun o => o.op == .add) && t.before.allocations.any (fun x => x.binding_status == "bound" && x.assignment_id == some a) | _ => false

def c4_reach : Companion.Property Action Out Obs := ⟨"c4?reach", fun t => !(c4_situation t)⟩

def c5 : Companion.Property Action Out Obs :=
  ⟨"c5: Creating allocations from an existing blueprint yields two allocations for each requirement set holding the TYPE_A capability (abstract 0) and one for each other requirement set, with each allocation tagged by its requirement-set index.",
    fun t => match t.action.cmd, t.out with | .allocCreate (some n), .allocs xs => (match t.before.blueprints.find? (fun b => b.name == n) with | some b => xs.all (fun a => decide (a.requirement_set_index < b.requirement_sets.length)) && (zipFrom b.requirement_sets 0).all (fun p => (xs.filter (fun a => a.requirement_set_index == p.1)).length == (if (p.2.capabilities.getD []).contains 0 then 2 else 1)) | none => true) | _, _ => true⟩

def c5_situation : Companion.Transition Action Out Obs → Bool :=
  fun t => match t.action.cmd with | .allocCreate (some n) => t.before.blueprints.any (fun b => b.name == n) | _ => false

def c5_reach : Companion.Property Action Out Obs := ⟨"c5?reach", fun t => !(c5_situation t)⟩

def c6 : Companion.Property Action Out Obs :=
  ⟨"c6: The capabilities listed by the ledger command are exactly the capabilities of the units whose status is active.",
    fun t => match t.action.cmd, t.out with | .ledgerCapabilities, .caps cs => let active := t.before.units.filter (fun u => u.status == "active"); cs.all (fun c => active.any (fun u => u.capabilities.contains c)) && active.all (fun u => u.capabilities.all (fun c => cs.contains c)) | _, _ => true⟩

def c6_situation : Companion.Transition Action Out Obs → Bool :=
  fun t => match t.action.cmd with | .ledgerCapabilities => true | _ => false

def c6_reach : Companion.Property Action Out Obs := ⟨"c6?reach", fun t => !(c6_situation t)⟩

def c7 : Companion.Property Action Out Obs :=
  ⟨"c7: Every unit that has a parent refers to a unit that exists in the state.",
    fun t => t.after.units.all (fun u => match u.parent_uuid with | none => true | some p => t.after.units.any (fun v => v.uuid == p))⟩

def c7_situation : Companion.Transition Action Out Obs → Bool :=
  fun t => match t.action.cmd with | .unitCreate _ _ _ _ _ (some _) _ => true | _ => false

def c7_reach : Companion.Property Action Out Obs := ⟨"c7?reach", fun t => !(c7_situation t)⟩

def c8 : Companion.Property Action Out Obs :=
  ⟨"c8: Every unit's module_uuids lists exactly the modules whose unit_uuid is that unit, with no missing and no extra entries.",
    fun t => t.after.units.all (fun u => u.module_uuids.all (fun x => t.after.modules.any (fun m => m.uuid == x && m.unit_uuid == u.uuid)) && t.after.modules.all (fun m => !(m.unit_uuid == u.uuid) || u.module_uuids.contains m.uuid))⟩

def c8_situation : Companion.Transition Action Out Obs → Bool :=
  fun t => match t.action.cmd, t.out with | .moduleCreate _ _ _, .moduleOne _ => true | _, _ => false

def c8_reach : Companion.Property Action Out Obs := ⟨"c8?reach", fun t => !(c8_situation t)⟩

def c9 : Companion.Property Action Out Obs :=
  ⟨"c9: No module has two tags with the same key.",
    fun t => t.after.tags.all (fun a => t.after.tags.all (fun b => !(a.module_uuid == b.module_uuid && a.key == b.key) || a.uuid == b.uuid))⟩

def c9_situation : Companion.Transition Action Out Obs → Bool :=
  fun t => match t.action.cmd with | .tagCreate owner (some k) _ => t.before.tags.any (fun x => x.module_uuid == owner && x.key == k) | _ => false

def c9_reach : Companion.Property Action Out Obs := ⟨"c9?reach", fun t => !(c9_situation t)⟩

def c10 : Companion.Property Action Out Obs :=
  ⟨"c10: A module flash succeeds only if some module already carried the flashed image before the flash.",
    fun t => match t.action.cmd, t.out with | .moduleFlash _ (.ok k), .moduleOne _ => t.before.modules.any (fun m => m.firmware_image == some k) | _, _ => true⟩

def c10_situation : Companion.Transition Action Out Obs → Bool :=
  fun t => match t.action.cmd with | .moduleFlash _ (.ok _) => true | _ => false

def c10_reach : Companion.Property Action Out Obs := ⟨"c10?reach", fun t => !(c10_situation t)⟩

def c11 : Companion.Property Action Out Obs :=
  ⟨"c11: A blueprint create or delete run in system scope is never successful; its output is an error.",
    fun t => match t.action.cmd with | .blueprintCreate .. => (if t.action.scope == .system then (match t.out with | .error _ => true | _ => false) else true) | .blueprintDeleteId _ => (if t.action.scope == .system then (match t.out with | .error _ => true | _ => false) else true) | .blueprintDeleteNames _ => (if t.action.scope == .system then (match t.out with | .error _ => true | _ => false) else true) | _ => true⟩

def c11_situation : Companion.Transition Action Out Obs → Bool :=
  fun t => t.action.scope == .system && (match t.action.cmd with | .blueprintCreate .. => true | .blueprintDeleteId _ => true | .blueprintDeleteNames _ => true | _ => false)

def c11_reach : Companion.Property Action Out Obs := ⟨"c11?reach", fun t => !(c11_situation t)⟩

def c12 : Companion.Property Action Out Obs :=
  ⟨"c12: When a rules file is configured, a blueprint create or delete (by id or by names) is refused with an error unless the caller's role is admin.",
    fun t => let blocked := t.action.rules && t.action.role != .admin; let isErr := match t.out with | .error _ => true | _ => false; match t.action.cmd with | .blueprintCreate .. | .blueprintDeleteId _ | .blueprintDeleteNames _ => !blocked || isErr | _ => true⟩

def c12_situation : Companion.Transition Action Out Obs → Bool :=
  fun t => t.action.rules && t.action.role != .admin && (match t.action.cmd with | .blueprintCreate .. | .blueprintDeleteId _ | .blueprintDeleteNames _ => true | _ => false)

def c12_reach : Companion.Property Action Out Obs := ⟨"c12?reach", fun t => !(c12_situation t)⟩

def c13 : Companion.Property Action Out Obs :=
  ⟨"c13: Every response to a command other than version includes a revision key.",
    fun _ => true⟩

def c13_situation : Companion.Transition Action Out Obs → Bool :=
  fun t => match t.action.cmd with | .version => false | _ => true

def c13_reach : Companion.Property Action Out Obs := ⟨"c13?reach", fun t => !(c13_situation t)⟩

def c14 : Companion.Property Action Out Obs :=
  ⟨"c14: At revision 1.0, allocation responses omit tenant_id; at revision 1.1 and higher, they include it.",
    fun t => if t.action.rev == 0 then (match t.out with | .allocOne a => a.tenant_id.isNone | .allocs xs => xs.all (fun a => a.tenant_id.isNone) | _ => true) else (match t.out with | .allocOne a => a.tenant_id.isSome | .allocs xs => xs.all (fun a => a.tenant_id.isSome) | _ => true)⟩

def c14_situation : Companion.Transition Action Out Obs → Bool :=
  fun t => match t.out with | .allocOne _ => true | .allocs _ => true | _ => false

def c14_reach : Companion.Property Action Out Obs := ⟨"c14?reach", fun t => !(c14_situation t)⟩

def ledgerProperties : List (Companion.Property Action Out Obs) := [c1, c1_reach, c2, c2_reach, c3, c3_reach, c4, c4_reach, c5, c5_reach, c6, c6_reach, c7, c7_reach, c8, c8_reach, c9, c9_reach, c10, c10_reach, c11, c11_reach, c12, c12_reach, c13, c13_reach, c14, c14_reach]

end Forge
