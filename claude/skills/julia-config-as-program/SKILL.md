---
name: julia-config-as-program
description: "Design pattern for Julia programs where one Julia config file defines the whole program: a setup struct whose components choose behavior by their type (multiple dispatch) and hold their parameters as fields. A generic pipeline runs any setup and knows nothing about the specific parts. Use when creating, extending or reviewing a Julia project whose setup or config files return such a struct, or where a new type adds methods to existing functions to plug in; when adding a component or a setup variant to such a project; and when designing a program that needs swappable parts, such as a simulation, a modelling package, or an application for different devices or user interfaces. Also use when an overloaded method is never called, when a config file fails with 'method too new', or when if/else branches on a Symbol or String choose the implementation. Not for settings that only hold plain values, such as ports, paths, log levels or secrets, or for small scripts with a few parameters."
---

# Config as Program in Julia

One Julia file defines a run. Its last expression is a setup: a struct that holds every part of the program. A generic pipeline runs any setup and knows nothing about the specific parts.

This fits any program that is assembled from swappable parts: a simulation, a data pipeline, or an application that supports several devices and has a GUI or a command-line interface.

A **component** is one struct that does two jobs:

| In the component | Says | Example |
|---|---|---|
| Its type | *which* behavior, through multiple dispatch | `SteadyWind` |
| Its fields | *with what* parameters | `speed = 5.0` |

```
setup file ── components: type + fields ──► pipeline ──► run
   ▲                                          │ calls hooks, dispatch picks the method
   └─ variant: base setup + a few changes     └─ passes runtime values (grid, output folder)
```

A **hook** is a function that the pipeline calls on a component. A new component type adds methods to the hooks. Nobody edits the pipeline.

**Main rule:** the setup *chooses and connects* logic. The logic stays in methods that a test can call without a setup.

## Settle the design first

For a new program or a redesign, agree on the design with the user before you write code. These choices shape every later file, so they are expensive to change. For a small change, such as one new component or variant, follow the existing design and skip this section.

1. **Analyze.** Read the code, or the request if there is no code yet. If the purpose of the program is not clear enough for a sketch, ask about that first.
2. **Sketch.** Show the user a short draft: the swappable parts, what they share, the main steps of a run, and one example setup with one variant. Use the real parts of the program, not general terms. Mark what you assumed.
3. **Ask about what is still open.** Use the points below as a checklist, not as a form. Skip the points that do not apply. Decide a point yourself if the code or the request answers it, and show the decision in the sketch. Ask about the rest, and add questions that this program raises. Refer to the sketch, and give a recommended answer with its reason.
4. **Repeat.** Update the sketch after each round of answers. If a question depends on another open question, keep it for the next round.
5. **Confirm.** Decide yourself which packages the design needs, such as Accessors.jl: without it, a variant must copy every field by hand. Show the final sketch, with these packages and the reason for them. Write code after the user confirms it.

The last column shows where the answer usually comes from. It can be different for your program: the user may know of a shared device that the code does not show.

| Point | Why it matters | Answer from |
|---|---|---|
| Which parts will change between runs? | Each one becomes a role with an abstract type. The rest stays normal code | User |
| For existing code: replace its config format, or keep it? | If the user only adds parts to a design that works, keeping it is often better | User |
| What will the user do most: try new logic, or change numbers? | If only numbers change, one plain struct or a TOML file is enough, and this pattern is too much | User |
| Is there more than one way to run? | Decides if an `AbstractSetup` is needed now | User |
| Which hooks does each role have, and which are required? | This is the contract for every new type. A later change to a hook changes every type | Code |
| Which parts can be switched off? | These need a `::Nothing` method | Code |
| Which values and which objects do several components share? | Shared values become keyword arguments of the setup function. The pipeline builds shared objects | Code |
| Which objects need runtime values, such as the grid? | A hook must build these, not the setup file | Code |

## The pattern

The package defines the roles, some components and the pipeline:

```julia
# src/Toy.jl
module Toy

export Setup, SteadyWind, EdgeDamping, SaveMean, launch, run_setup

"""
    AbstractForcing

Supertype for what drives the model. A subtype holds only parameters.

# Methods a subtype provides
- `tendency(forcing, grid, step)`: the change in one step at every grid point. Required.
- `spin_up_steps(forcing)`: steps to run before output starts. Optional, defaults to 0.
"""
abstract type AbstractForcing end
function tendency end
spin_up_steps(::AbstractForcing) = 0

"""
    AbstractOutput

Supertype for what a run writes.

# Methods a subtype provides
- `write_output(output, state, step, workdir)`: write one record, if it is time to. Required.
"""
abstract type AbstractOutput end
function write_output end

Base.@kwdef struct SteadyWind <: AbstractForcing
    speed::Float64
end
tendency(wind::SteadyWind, grid, step) = 1e-3 * wind.speed .* grid

Base.@kwdef struct EdgeDamping
    width::Int
    rate::Float64
end
damp!(state, ::Nothing) = state
function damp!(state, damping::EdgeDamping)
    state[1:damping.width] .*= 1 - damping.rate
    return state
end

Base.@kwdef struct SaveMean <: AbstractOutput
    every::Int
end
function write_output(output::SaveMean, state, step, workdir)
    step % output.every == 0 || return nothing
    open(io -> println(io, step, " ", sum(state) / length(state)), joinpath(workdir, "mean.txt"), "a")
    return nothing
end

Base.@kwdef struct Setup{F<:AbstractForcing,D,O<:Tuple}
    cells::Int
    steps::Int
    forcing::F
    damping::D    # `nothing` for no damping
    outputs::O
end

fits(::Nothing, cells) = true
fits(damping::EdgeDamping, cells) = damping.width <= cells

function validate(setup::Setup)
    fits(setup.damping, setup.cells) ||
        throw(ArgumentError("$(setup.damping) does not fit in $(setup.cells) cells"))
    return nothing
end

function run_setup(setup::Setup, workdir)
    validate(setup)
    grid = range(0.0, 1.0; length = setup.cells)
    state = zeros(setup.cells)
    for step in 1:setup.steps
        state .+= tendency(setup.forcing, grid, step)
        damp!(state, setup.damping)
        step > spin_up_steps(setup.forcing) || continue
        foreach(output -> write_output(output, state, step, workdir), setup.outputs)
    end
    return state
end

function record_and_run(setup, workdir)
    open(io -> dump(io, setup; maxdepth = 20), joinpath(workdir, "setup.txt"), "w")
    return run_setup(setup, workdir)
end

function launch(path, workdir)
    setup = Base.include(Main, abspath(path))
    setup isa Setup || throw(ArgumentError("the last expression of $path must be a Setup"))
    mkpath(workdir)
    # The file may define new types and methods, which this running function cannot see.
    return Base.invokelatest(record_and_run, setup, workdir)
end

end # module
```

The base setup. Values that several components share are arguments, so that a variant can change them:

```julia
# setups/base.jl
using Toy

base_setup(; cells = 100) = Setup(
    cells = cells,
    steps = 1000,
    forcing = SteadyWind(speed = 5.0),
    damping = EdgeDamping(width = cells ÷ 10, rate = 0.05),  # follows `cells`
    outputs = (SaveMean(every = 100),),
)

base_setup()
```

A variant states only its differences. It can also define a new component, here one that wraps the base component:

```julia
# setups/gusts.jl
using Toy
using Toy: AbstractForcing
using Accessors: @reset

include("base.jl")

"The forcing `source`, multiplied by `factor` on every `period`-th step."
Base.@kwdef struct Gusts{F<:AbstractForcing} <: AbstractForcing
    source::F
    factor::Float64
    period::Int
end

function Toy.tendency(gusts::Gusts, grid, step)
    base = Toy.tendency(gusts.source, grid, step)
    return step % gusts.period == 0 ? gusts.factor .* base : base
end
Toy.spin_up_steps(gusts::Gusts) = Toy.spin_up_steps(gusts.source)

setup = base_setup(cells = 200)
@reset setup.forcing = Gusts(source = setup.forcing, factor = 3.0, period = 10)
@reset setup.outputs = (setup.outputs..., SaveMean(every = 250))
setup
```

`@reset` from Accessors.jl makes a changed copy of an immutable struct and gives it the old name. It also reaches nested fields: `@reset setup.forcing.source.speed = 8.0`.

## Rules

- **Document the hooks of each role in the supertype's docstring,** and mark each hook required or optional. This list is the contract for a new component. Declare a required hook without a default method (`function tendency end`), so that a missing one raises an error. Read this docstring first when you add a component.
- **Let dispatch choose.** No `if` on a type, `Symbol` or name string in the pipeline. A part that is switched off is `nothing`, with a `::Nothing` method that does nothing.
- **Give no default to a setting that changes the result.** `@kwdef` without a default makes the field a required keyword. Then every setup states its choice, and a new field stops old setups with an error instead of changing them silently.
- **Keep components as plain, immutable data.** They describe a part and do not build it. If an object needs the grid or a file, the component holds its parameters and a hook builds it: `build_damping(config, grid)`.
- **Build a shared object once.** If several components need the same object, such as a device driver or a database connection, the pipeline builds it and passes it to their hooks: `gpio = open_gpio(setup.gpio)`, then `open_valve(setup.valve, gpio)` and `run_pump(setup.pump, gpio)`.
- **Stop what you start.** If a hook opens a device, a connection or a background task, the pipeline closes it in a `finally` block, so that it also closes after an error. Close in the reverse order of opening.
- **Keep values that change while the program runs out of the setup.** A program cannot safely write a value back into a Julia file. If a user edits a value in the GUI, or the program updates a counter, store it in a data file such as TOML or JSON. The setup names that file. If such a value changes the result, save a copy of it with the run.
- **Use a plain function in a field** when one function without parameters is enough. Use a type when the behavior has parameters or more than one hook.
- **Wrap to extend.** To change one behavior of a component, hold it in a new type, change one hook and forward the others, as `Gusts` does. Do not copy the component.
- **In a method, type only the argument you dispatch on.** With `work(grid, data::MyData)` and `work(grid::MyGrid, data)`, a call with both types is ambiguous. Keep one main argument for each hook.
- **Check combinations before expensive work.** A component cannot see the others, so `validate(setup)` checks that they fit together: dates, sizes, files that must exist.
- **A different way to run is a new setup type** with its own `run_setup` method, not a flag. Put the functions that all setups need on an `AbstractSetup` when a second type exists.
- **Keep types that only one setup uses beside its setup file,** not in the package. Move them when a second setup needs them.
- **Write the reason for a value in a short comment beside it.**
- **Save the setup with each run:** `dump` writes the names and values of all fields. Also save the git commit, because the setup does not hold the code of its methods.

## Traps

The first four cause no error when the hook is optional. The pipeline uses another method, and the result is wrong.

| Mistake | What happens | Do this |
|---|---|---|
| `spin_up_steps(::Gusts) = 5` in a setup file | Can create a new function in `Main` that nobody calls | Write the module: `Toy.spin_up_steps(...)` |
| A method with the wrong number or type of arguments | Never called | Check with `which`, see below |
| A wrapper that does not forward an *optional* hook | Uses the default, not the method of the wrapped component | Forward every hook in the supertype's docstring |
| A wrapper that changes a small hook but forwards the large function that calls it | The large function now runs on the wrapped component, so it does not see the change | Do not forward the large function |
| Code that includes a setup file and then calls a hook in the same function | Error: "method too new" | `Base.invokelatest`, as in `launch` |
| A `mutable` setup with type parameters, then `setup.damping = nothing` | Conversion error, because the field type is fixed | `@reset`, which builds a new struct |
| Several setup files in one session | All share `Main`, so one file can overwrite names of another | One process for each setup |

A variant that builds a new `Setup(...)` and copies the fields by hand has a similar risk: it loses each field that has a default and that it does not name. `@reset` keeps them.

## Check a setup

After you add a method, confirm that the pipeline finds it:

```julia
which(Toy.spin_up_steps, (typeof(setup.forcing),))  # must show your method, not ::AbstractForcing
```

Keep one test that runs every setup for a few steps, each in its own process:

```julia
# test/runtests.jl
using Test

const SETUPS = filter(endswith(".jl"), readdir(joinpath(@__DIR__, "..", "setups"); join = true))

@testset "$(basename(path)) runs" for path in SETUPS
    script = """
        using Toy, Accessors
        setup = include($(repr(path)))
        mktempdir(workdir -> run_setup(@set(setup.steps = 2), workdir))
        """
    @test success(`$(Base.julia_cmd()) --project=$(Base.active_project()) -e $script`)
end
```
