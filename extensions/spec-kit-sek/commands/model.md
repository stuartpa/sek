---
description: Generate a SEK model program and Cord scenarios from the feature spec.
---

# `/speckit.sek.model`

Generate a **SpecExplorerKit (SEK) model program** and **Cord** scenarios from the
current feature's specification, so the behavior described in `spec.md` can be
explored and verified as a finite-state model.

## Prerequisites

- A .NET SDK supporting `net10.0` and the .NET 10 runtime are installed.
- Check `sek version`. If the project pins a local tool, use `dotnet tool run sek --`
  instead of `sek` throughout. Do not install a different global version.
- A Spec Kit feature exists with a `spec.md` (and ideally acceptance criteria).

## Inputs

- The active feature directory (the current `specs/<feature>/` folder).
- `spec.md` — especially the **acceptance criteria** and any state/behavior rules.

## SEK authoring authorities

Before authoring the model or Cord, load the installed SEK skills:

- `.specify/extensions/sek/skills/using-sek-to-generate-tests/SKILL.md`
- `.specify/extensions/sek/skills/sek-cord-authoring/SKILL.md`
- `.specify/extensions/sek/skills/sek-cord-authoring/references/support-and-safety.md`

In the SEK source repository, the Cord authority is
`extensions/spec-kit-sek/skills/sek-cord-authoring/SKILL.md` and the downstream authority is
`extensions/spec-kit-sek/skills/using-sek-to-generate-tests/SKILL.md`. If an authority is
missing, stop; do not reconstruct SEK behavior from a consumer product or legacy Spec Explorer
documentation.

## Steps

1. **Read the spec.** Load `spec.md` for the active feature. Extract the entities,
   the operations/actions the system performs, the preconditions/guards on those
   actions, and the acceptance criteria that define "done".

2. **Design the model state.** Identify the minimal state needed to decide when
   each action is enabled and what it changes. Represent it as public properties
   on a class deriving from `Sek.Modeling.ModelProgram`.

3. **Write rules.** For each action, write a `[Rule("Area.Action")]` method that:
   - guards its preconditions with `Require(condition, "reason")`;
   - mutates state to reflect the action's effect;
   - takes parameters whose domains come from Cord `Condition.In(...)` (value
     params) or from reachable model objects (reference params).

4. **Write accepting conditions.** Add `[AcceptingCondition]` `bool` methods that
   encode the acceptance criteria (the goal states).

5. **Author Cord.** Create a `Config.cord` with a base `config` that declares the
   actions and bounds (`StateBound`, `StepBound`), a derived `config` with the
   parameter domains (`Condition.In`, `Combination.Pairwise`, `Condition.IsTrue`),
   and a `machine` that does `construct model program from <Config>`.
   Keep this direct unsliced machine when adding focused scenario slices so negative
   conformance remains model-derived.

6. **Scaffold the project.** Create a `net10.0` SDK-style `Model.csproj` referencing
   `SpecExplorerKit.Modeling` at the exact tool version. `sek init --project path/to/feature`
   creates the descriptor only. Point it at the built assembly, model type and Cord directory.

7. **Build and validate.** With a `proof` contract run `sek build --project path/to/feature`
   for attestation instead of `dotnet build`. Otherwise build the project directly:
   ```bash
   dotnet build path/to/Model.csproj
   sek validate --project path/to/feature
   ```
   Fix any reported mismatches between Cord actions and model rules.

## Output

- `Model/Model.cs` — the `ModelProgram` with rules and accepting conditions.
- `Model/Config.cord` — configurations and at least one exploration machine.
- `.specexplorerkit/config.json` — the SEK project descriptor.

## Guidance

- Keep the model *minimal*: only the state needed to decide guards and acceptance.
- Prefer structural state (lists/records) so equal states de-duplicate.
- Map every acceptance criterion to either an accepting condition or a reachable
  target state, so `/speckit.sek.explore` can prove it is reachable.
- Do **not** put system-under-test code in the model; the model describes intended
  behavior only. Conformance to the real implementation is checked separately by
  `/speckit.sek.verify`.
