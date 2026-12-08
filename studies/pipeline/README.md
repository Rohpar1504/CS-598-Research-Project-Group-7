# Full companion on forge (RQ1–RQ4)

The companion run end to end with Claude Haiku 5.5 (`claude-haiku-5-5`) on SlopCodeBench
`forge`, checkpoint 8, and its 10 seeded bugs (`studies/feasibility/make_mutants.py`).

- `model/` – the Lean model and adapter written by `companion synthesize` for unmodified forge
  (15.7 min, $0.49; agrees with the program on all 3,245 validation traces). `synthesis.json` has the run's numbers.
- `reworded/` – constraints given as 14 developer messages in our own words.
  `ledger.json` holds each Lean constraint and the message it came from; `<bug>.txt` is the log of `companion check` per bug.
- `spec-text/` – constraints given as 13 messages taken from forge's specification text (19 Lean constraints).
  `tell.txt` is the formalization, `status.txt` the ledger, `reference.txt` the check of unmodified forge,
  `<bug>.txt` the check per bug. `system-scope-allowed-crashed.txt` is the run that hit a since-fixed bug in
  `companion/llm.py` (`describe_event`); `system-scope-allowed.txt` is the rerun.

## Reproducing

    companion() { PYTHONPATH=/path/to/this/repo python3 -m companion "$@"; }
    # in a copy of forge (data/scb-problems/forge, checkpoint 8):
    companion init && companion synthesize
    companion tell "<message>"            # once per message, see provenance in ledger.json
    companion check -v > reference.txt
    # per seeded bug:
    MUT=/path/to/this/repo/data/forge-mutants
    for bug in $(ls $MUT); do
      rm -rf run-$bug && cp -Rc workspace run-$bug
      cp $MUT/$bug/forge.py run-$bug/forge.py
      (cd run-$bug && time companion check -v) 2>&1 | tee $bug.txt
    done

LLM outputs are not deterministic, so a rerun gives different models and repairs.
