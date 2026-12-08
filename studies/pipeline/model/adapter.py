"""Adapter from the abstract Forge model (lean/Forge.lean) to the real `forge` program.

Every abstract action is one program invocation. The adapter:
  * maps abstract ids (creation-order positions) to the real uuids the program returned;
    an id that was never created maps to a well-formed uuid that does not exist;
  * maps abstract naturals to the strings the program sees (`name-3`, `cat-1`, ...), and
    the capability 0 to the magic `category=TYPE_A`;
  * drops transport metadata (the `revision` key) and timestamps;
  * re-sorts the program's collections into the model's order, which is a function of
    abstract values (creation order, host, category, ...), not of timestamps or uuids.
"""

from __future__ import annotations

import copy
import json
import os
import shutil
import tempfile
from pathlib import Path

from companion import runner
from companion.abstraction import inexpressible

REVISION = {0: "1.0", 1: "1.1", 2: "1.2"}
# Uuids for ids that were never created: well-formed, lowercase, and never produced by uuid4.
MISSING = "00000000-0000-0000-0000-{:012x}"
# Uuids the adapter hands out as firmware images: image k is IMAGE.format(k).
IMAGE = "22222222-2222-2222-2222-{:012x}"
IMAGE_PREFIX = IMAGE.split("{")[0]
TYPE_A = "category=TYPE_A"
KIND_OF_ID = {"blueprint": "bp", "allocation": "al", "unit": "un", "module": "mo", "tag": "tg"}


def _split(node):
    """A derived-JSON constructor: a bare name, or {"name": {args...}}."""
    if isinstance(node, str):
        return node, {}
    (name, args), = node.items()
    return name, args


def _num(text, prefix):
    if not isinstance(text, str) or not text.startswith(prefix):
        return inexpressible(f"string starting with {prefix!r}", text)
    return int(text[len(prefix):])


def _cap_str(k):
    return TYPE_A if k == 0 else f"cap-{k}"


def _cap_num(s):
    if s == TYPE_A:
        return 0
    return _num(s, "cap-")


def _img_str(k):
    return IMAGE.format(k)


def _img_num(s):
    if not isinstance(s, str) or not s.startswith(IMAGE_PREFIX):
        return inexpressible("firmware image uuid", s)
    return int(s[len(IMAGE_PREFIX):], 16)


def _tmp_root():
    """COMPANION_TMP when set (created if missing), else the system temporary directory."""
    root = os.environ.get("COMPANION_TMP")
    if root:
        os.makedirs(root, exist_ok=True)
        return root
    return None


class Adapter:
    def __init__(self, program: Path):
        self.program = Path(program)
        self.dir = Path(tempfile.mkdtemp(dir=_tmp_root()))
        self.rules_file = self.dir / "rules.yaml"
        self.rules_file.write_text("blueprint:create: admin\nblueprint:delete: admin\n", encoding="utf-8")
        self.reset()

    # ----- state -------------------------------------------------------------------

    def reset(self) -> None:
        shutil.rmtree(self.dir / "data", ignore_errors=True)
        self.ids = {"bp": [], "al": [], "un": [], "mo": [], "tg": []}

    def close(self) -> None:
        shutil.rmtree(self.dir, ignore_errors=True)

    def snapshot(self):
        snap = Path(tempfile.mkdtemp(dir=_tmp_root()))
        if (self.dir / "data").exists():
            shutil.copytree(self.dir / "data", snap / "data")
        return {"dir": snap, "ids": copy.deepcopy(self.ids)}

    def restore(self, snap) -> None:
        shutil.rmtree(self.dir / "data", ignore_errors=True)
        if (snap["dir"] / "data").exists():
            shutil.copytree(snap["dir"] / "data", self.dir / "data")
        self.ids = copy.deepcopy(snap["ids"])

    def release(self, snap) -> None:
        shutil.rmtree(snap["dir"], ignore_errors=True)

    # ----- running the program -----------------------------------------------------

    def _call(self, args, payload=None):
        stdin = None if payload is None else json.dumps(payload)
        r = runner.run(self.program, ["--data-dir", str(self.dir / "data"), *args], stdin)
        body = json.loads(r.stdout) if r.stdout.strip() else {}
        body.pop("revision", None)  # transport metadata, not part of the model
        return r.code, body

    def _real(self, kind, k):
        ids = self.ids[KIND_OF_ID[kind]]
        return ids[k] if k < len(ids) else MISSING.format(k)

    def _index(self, kind, uuid):
        ids = self.ids[KIND_OF_ID[kind]]
        if uuid in ids:
            return ids.index(uuid)
        return inexpressible(f"a {kind} uuid the adapter created", uuid)

    def _plan(self, action):
        """The program arguments and stdin for an abstract action."""
        rev = action["rev"]
        name, a = _split(action["cmd"])
        args, payload = None, None

        if name == "blueprintCreate":
            args = ["blueprint", "create"]
            name_s = a.get("name")
            payload = {
                "name": None if name_s is None else f"name-{name_s}",
                "requirement_sets": [self._req_in(s) for s in a["sets"]],
            }
        elif name == "blueprintList":
            args = ["blueprint", "list"]
        elif name == "blueprintGetId":
            args = ["blueprint", "get", self._real("blueprint", a["id"])]
        elif name == "blueprintGetName":
            args = ["blueprint", "get", f"name-{a['name']}"]
        elif name == "blueprintDeleteId":
            args = ["blueprint", "delete", self._real("blueprint", a["id"])]
        elif name == "blueprintDeleteNames":
            args = ["blueprint", "delete", "--names",
                    ",".join(f"name-{n}" for n in a["names"])]
        elif name == "allocCreate":
            bp = a.get("blueprint")
            args = ["allocation", "create"]
            payload = {"blueprint_name": None if bp is None else f"name-{bp}"}
        elif name == "allocList":
            args = ["allocation", "list"]
            if a.get("assign") is not None:
                args += ["--assignment", f"assign-{a['assign']}"]
            if a.get("status") is not None:
                args += ["--status", _split(a["status"])[0]]
        elif name == "allocGet":
            args = ["allocation", "get", self._real("allocation", a["id"])]
        elif name == "allocBind":
            args = ["allocation", "bind"]
            asg = a.get("assign")
            ops = {}
            for o in a["ops"]:
                ops[self._real("allocation", o["alloc"])] = _split(o["op"])[0]
            payload = {
                "assignment_id": None if asg is None else f"assign-{asg}",
                "allocations": ops,
            }
            tenant_name, tenant_args = _split(a["tenant"])
            if tenant_name == "str":
                payload["tenant_id"] = f"tenant-{tenant_args['k']}"
            elif tenant_name == "unset":
                payload["tenant_id"] = None
            elif tenant_name == "bad":
                payload["tenant_id"] = 7
        elif name == "allocDelete":
            args = ["allocation", "delete"]
            if a.get("assign") is not None:
                args += ["--assignment", f"assign-{a['assign']}"]
            if a.get("ids") is not None:
                args += ["--ids", ",".join(self._real("allocation", i) for i in a["ids"])]
        elif name == "unitCreate":
            args = ["unit", "create"]
            payload = {
                "category": None if a.get("category") is None else f"cat-{a['category']}",
                "manufacturer": None if a.get("manufacturer") is None else f"man-{a['manufacturer']}",
                "host": None if a.get("host") is None else f"host-{a['host']}",
                "capacity": a["capacity"],
                "capabilities": [_cap_str(c) for c in a["caps"]],
            }
            if a.get("parent") is not None:
                payload["parent_uuid"] = self._real("unit", a["parent"])
            if a.get("extra"):
                payload["status"] = "active"
        elif name == "unitList":
            args = ["unit", "list"]
            for f in a_list(action["cmd"]):
                fname, fargs = _split(f)
                if fname == "category":
                    args += ["--category", f"cat-{fargs['v']}"]
                elif fname == "manufacturer":
                    args += ["--manufacturer", f"man-{fargs['v']}"]
                elif fname == "host":
                    args += ["--host", f"host-{fargs['v']}"]
                elif fname == "status":
                    args += ["--filter", "status=" + ("active" if fargs["active"] else "inactive")]
                elif fname == "capacity":
                    args += ["--filter", f"capacity={fargs['n']}"]
                elif fname == "parentNull":
                    args += ["--filter", "parent_uuid=null"]
        elif name == "unitGet":
            args = ["unit", "get", self._real("unit", a["id"])]
        elif name == "unitActivate":
            args = ["unit", "activate", self._real("unit", a["id"])]
        elif name == "unitDeactivate":
            args = ["unit", "deactivate", self._real("unit", a["id"])]
        elif name == "ledgerCapabilities":
            args = ["ledger", "capabilities"]
        elif name == "moduleCreate":
            args = ["module", "create"]
            comp = a.get("component")
            payload = {
                "unit_uuid": self._real("unit", a["unitId"]),
                "component_type": None if comp is None else f"comp-{comp}",
            }
            img_name, img_args = _split(a["image"])
            if img_name == "ok":
                payload["firmware_image"] = _img_str(img_args["k"])
            elif img_name == "bad":
                payload["firmware_image"] = "not-a-uuid"
        elif name == "moduleList":
            args = ["module", "list"]
            if a.get("unitId") is not None:
                args += ["--unit", self._real("unit", a["unitId"])]
            for f in a_list(action["cmd"]):
                fname, fargs = _split(f)
                if fname == "firmwareNull":
                    args += ["--filter", "firmware_image=null"]
                elif fname == "firmware":
                    args += ["--filter", f"firmware_image={_img_str(fargs['k'])}"]
                elif fname == "componentType":
                    args += ["--filter", f"component_type=comp-{fargs['c']}"]
        elif name == "moduleGet":
            args = ["module", "get", self._real("module", a["id"])]
        elif name == "moduleFlash":
            args = ["module", "flash", self._real("module", a["id"])]
            img_name, img_args = _split(a["image"])
            if img_name == "ok":
                args += ["--image", _img_str(img_args["k"])]
            elif img_name == "bad":
                args += ["--image", "not-a-uuid"]
        elif name == "tagCreate":
            args = ["tag", "create"]
            key, value = a.get("key"), a.get("value")
            payload = {
                "module_uuid": self._real("module", a["owner"]),
                "key": None if key is None else f"key-{key}",
                "value": None if value is None else f"value-{value}",
            }
        elif name == "tagList":
            args = ["tag", "list"]
            if a.get("owner") is not None:
                args += ["--module", self._real("module", a["owner"])]
            if a.get("key") is not None:
                args += ["--key", f"key-{a['key']}"]
        elif name == "tagGet":
            args = ["tag", "get", self._real("tag", a["id"])]
        elif name == "tagDelete":
            args = ["tag", "delete", self._real("tag", a["id"])]
        elif name == "tagUpdate":
            args = ["tag", "update"]
        elif name == "schemaInit":
            args = ["schema", "init"]
        elif name == "schemaVersion":
            args = ["schema", "version"]
        elif name == "schemaUpgrade":
            args = ["schema", "upgrade"]
        elif name == "version":
            args = ["version"]
        elif name == "readiness":
            args = ["check", "readiness"]
        else:
            raise ValueError(f"unknown abstract command {name}")

        caller = []
        if action["scope"] == "system":
            caller += ["--scope", "system"]
        if action["role"] in ("admin", "viewer"):
            caller += ["--role", action["role"]]
        if action["rules"]:
            caller += ["--rules-file", str(self.rules_file)]
        return ["--revision", REVISION[rev], *caller, *args], payload

    def _req_in(self, s):
        d = {"resource_count": s["resource_count"], "resource_type": f"type-{s['resource_type']}"}
        if s.get("capabilities") is not None:
            d["capabilities"] = [_cap_str(c) for c in s["capabilities"]]
        return d

    # ----- views -------------------------------------------------------------------

    def _bp_view(self, rec):
        sets = []
        for r in rec["requirement_sets"]:
            v = {
                "resource_count": r["resource_count"],
                "resource_type": _num(r["resource_type"], "type-"),
                "capabilities": None,
            }
            if "capabilities" in r:
                v["capabilities"] = [_cap_num(c) for c in r["capabilities"]]
            sets.append(v)
        return {"uuid": self._index("blueprint", rec["uuid"]), "name": _num(rec["name"], "name-"),
                "requirement_sets": sets}

    def _al_view(self, rec, rev):
        view = {
            "uuid": self._index("allocation", rec["uuid"]),
            "blueprint_name": _num(rec["blueprint_name"], "name-"),
            "requirement_set_index": rec["requirement_set_index"],
            "assignment_id": None if rec["assignment_id"] is None
            else _num(rec["assignment_id"], "assign-"),
            "binding_status": rec["binding_status"],
        }
        if "tenant_id" in rec:
            t = rec["tenant_id"]
            view["tenant_id"] = None if t is None else _num(t, "tenant-")
        return view

    def _unit_view(self, rec):
        return {
            "uuid": self._index("unit", rec["uuid"]),
            "category": _num(rec["category"], "cat-"),
            "manufacturer": _num(rec["manufacturer"], "man-"),
            "host": _num(rec["host"], "host-"),
            "capacity": rec["capacity"],
            "capabilities": sorted(_cap_num(c) for c in rec["capabilities"]),
            "parent_uuid": None if rec["parent_uuid"] is None
            else self._index("unit", rec["parent_uuid"]),
            "module_uuids": sorted(self._index("module", m) for m in rec["module_uuids"]),
            "reserved_capacity": rec["reserved_capacity"],
            "status": rec["status"],
        }

    def _mod_view(self, rec):
        return {
            "uuid": self._index("module", rec["uuid"]),
            "unit_uuid": self._index("unit", rec["unit_uuid"]),
            "component_type": _num(rec["component_type"], "comp-"),
            "firmware_image": None if rec.get("firmware_image") is None
            else _img_num(rec["firmware_image"]),
        }

    def _tag_view(self, rec):
        return {
            "uuid": self._index("tag", rec["uuid"]),
            "module_uuid": self._index("module", rec["module_uuid"]),
            "key": _num(rec["key"], "key-"),
            "value": _num(rec["value"], "value-"),
        }

    # ----- the two entry points ----------------------------------------------------

    def run(self, action) -> dict:
        args, payload = self._plan(action)
        code, body = self._call(args, payload)
        if "error" in body:
            return {"error": {"category": body["error"]}}
        rev = action["rev"]
        name, _ = _split(action["cmd"])

        if name == "blueprintCreate":
            self.ids["bp"].append(body["uuid"])
            return {"blueprint": {"b": self._bp_view(body)}}
        if name in ("blueprintList",):
            views = [self._bp_view(r) for r in body["blueprints"]]
            return {"blueprints": {"bs": sorted(views, key=lambda v: v["uuid"])}}
        if name in ("blueprintGetId", "blueprintGetName"):
            return {"blueprint": {"b": self._bp_view(body)}}
        if name in ("blueprintDeleteId", "blueprintDeleteNames", "tagDelete"):
            return {"deleted": {"n": body["deleted"]}}
        if name == "allocCreate":
            recs = body["allocations"]
            for r in recs:
                self.ids["al"].append(r["uuid"])
            return {"allocs": {"xs": [self._al_view(r, rev) for r in recs]}}
        if name == "allocList":
            views = [self._al_view(r, rev) for r in body["allocations"]]
            return {"allocs": {"xs": sorted(views, key=lambda v: v["uuid"])}}
        if name == "allocGet":
            return {"allocOne": {"a": self._al_view(body, rev)}}
        if name == "allocBind":
            return {"status": {"s": body["status"]}}
        if name == "allocDelete":
            return {"deleted": {"n": body["deleted"]}}
        if name == "unitCreate":
            self.ids["un"].append(body["uuid"])
            return {"unitOne": {"u": self._unit_view(body)}}
        if name == "unitList":
            views = [self._unit_view(r) for r in body["units"]]
            views.sort(key=lambda v: (v["host"], v["category"], v["uuid"]))
            return {"units": {"xs": views}}
        if name in ("unitGet", "unitActivate", "unitDeactivate"):
            return {"unitOne": {"u": self._unit_view(body)}}
        if name == "ledgerCapabilities":
            caps = sorted({_cap_num(c) for c in body["capabilities"]})
            return {"caps": {"cs": caps}}
        if name == "moduleCreate":
            self.ids["mo"].append(body["uuid"])
            return {"moduleOne": {"m": self._mod_view(body)}}
        if name == "moduleList":
            views = [self._mod_view(r) for r in body["modules"]]
            views.sort(key=lambda v: (v["unit_uuid"], v["uuid"]))
            return {"modules": {"xs": views}}
        if name in ("moduleGet", "moduleFlash"):
            return {"moduleOne": {"m": self._mod_view(body)}}
        if name == "tagCreate":
            self.ids["tg"].append(body["uuid"])
            return {"tagOne": {"t": self._tag_view(body)}}
        if name == "tagList":
            views = [self._tag_view(r) for r in body["tags"]]
            views.sort(key=lambda v: (v["module_uuid"], v["key"], v["uuid"]))
            return {"tags": {"xs": views}}
        if name == "tagGet":
            return {"tagOne": {"t": self._tag_view(body)}}
        if name == "schemaInit":
            return {"status": {"s": body["status"]}}
        if name == "schemaVersion":
            return {"schemaVersion": {"version": body["version"]}}
        if name == "schemaUpgrade":
            return {"schemaUp": {"status": body["status"], "version": body["version"]}}
        if name == "version":
            return {"versionInfo": {"v": {"max_revision": body["max_revision"],
                                          "min_revision": body["min_revision"]}}}
        if name == "readiness":
            return {"readiness": {"r": body["status"]}}
        if name == "tagUpdate":
            return {"error": {"category": body.get("error", "unknown_command")}}
        raise ValueError(f"no output mapping for {name}")

    def observe(self) -> dict:
        def listing(args, key):
            _, body = self._call(["--revision", "1.2", *args])
            return body[key]

        bps = sorted((self._bp_view(r) for r in listing(["blueprint", "list"], "blueprints")),
                     key=lambda v: v["uuid"])
        als = sorted((self._al_view(r, 2) for r in listing(["allocation", "list"], "allocations")),
                     key=lambda v: v["uuid"])
        uns = sorted((self._unit_view(r) for r in listing(["unit", "list"], "units")),
                     key=lambda v: v["uuid"])
        mos = sorted((self._mod_view(r) for r in listing(["module", "list"], "modules")),
                     key=lambda v: v["uuid"])
        tgs = sorted((self._tag_view(r) for r in listing(["tag", "list"], "tags")),
                     key=lambda v: v["uuid"])
        code, body = self._call(["schema", "version"])
        schema = None if code != 0 else int(body["version"])
        return {"blueprints": bps, "allocations": als, "units": uns, "modules": mos,
                "tags": tgs, "schema": schema}

    def describe(self, action) -> str:
        args, payload = self._plan(action)
        line = "forge " + " ".join(args)
        if payload is not None:
            line += " <<< " + json.dumps(payload, separators=(",", ":"))
        return line


def a_list(cmd):
    """The filter list of a filtered list command (the single argument of the constructor)."""
    _, args = _split(cmd)
    for key in ("filters",):
        if key in args:
            return args[key]
    return []
