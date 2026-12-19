---
paths:
  - "**/*.jl"
---

# Julia

Style rules below follow the official guide: https://docs.julialang.org/en/v1/manual/style-guide/

## Style
- 4 spaces per indentation level. No tabs.
- Follow Julia naming conventions: `snake_case` for functions/variables, `PascalCase` for types/modules/structs (`module SparseArrays`, `struct UnitRange`), `SCREAMING_SNAKE_CASE` for constants (`LOAD_PATH`, `VERSION`).
- Prefer conciseness but avoid abbreviation: `indexin`, not `indxin`. Don't squash words together (`splitpath` is Base legacy — write `split_path` in new code).
- If a function name needs multiple words, ask whether it's really two concepts that should be split.
- A `_` prefix (or suffix) signals "internal, not for public use", but exports are the real boundary.
- Use `!` suffix for functions that mutate their arguments (e.g. `sort!`, `push!`); such functions typically also return the mutated argument. Exception: for IO and RNG functions, `!` marks a mutation *other than* the IO/RNG itself — `rand(x)` advances the RNG, `rand!(x)` also mutates `x`.
- Write docstrings for anything a user calls. Reserve `#` and `#= =#` comments for notes aimed only at readers of the code.
- Don't parenthesize conditions: `if a == b`, not `if (a == b)`.
- Order arguments the way Base does: function, IO stream, mutated input, type, unmutated input, key, value, everything else, varargs, keyword args. (`convert` and `setindex!` are deliberate exceptions.)
- Prefer `nothing` over `null`/`None`; use `missing` for statistical missingness.

### File Names
Not covered by the official style guide — this is ecosystem convention (Base, stdlib, and the General registry).

- A package's entry point must be `src/PackageName.jl`, matching the module name. Pkg requires this; it isn't a style choice.
- Every other source file is lowercase: `src/traits.jl`, `src/iteration.jl`, `src/definitions.jl`. Use `snake_case` if the name needs more than one word.
- Capitalize a file name only when the file exists to define one thing of that name — a submodule (`src/TestUtils.jl` for `module TestUtils`) or a single type (`src/SVector.jl`). Otherwise lowercase.
- Tests: `test/runtests.jl` is the required entry point; helpers are lowercase (`test/utils.jl`, `test/setup.jl`) or `test_*.jl`.

### Module Layout
- A small package is one module with a flat `src/`. Add a submodule when a group of files forms one concept with its own public names, not only to sort files.
- A submodule with one file is `src/Units.jl`. A submodule with several files gets a folder of the same name, with its included files beside the main file. Nested submodules follow the same rule.

  ```
  src/
  ├─ MyPackage.jl        exports, shared abstract types, includes
  ├─ Units.jl            submodule with one file
  └─ Coriolis/
     ├─ Coriolis.jl      module Coriolis: exports, imports, abstract type, hooks, includes
     ├─ f_plane.jl       one implementation: struct, constructor, methods
     └─ beta_plane.jl
  ```

- The main file of a module shows its interface: exports, imports, abstract types, hooks, then the `include` list. Put implementations and helpers in the included files.
- Only the main file of a module has `include`, `using` and `import` lines. Each file is included once.
- Include files in dependency order: a file uses only modules and types from files above it. If two submodules need the same function or abstract type, define it in the parent module before the includes.
- Name what you import from another submodule: `using ..Grids: AbstractGrid, Center`, not `using ..Grids`. The reader then sees where each name comes from.

## Performance
For performance work (optimizing, profiling, allocations, type instability, compile latency, load time), load the `julia-performance` skill.

## Types and Signatures
- Write the most generic code that works. `complex(float(x))`, not `Complex{Float64}(x)`. Accept `Integer`, not `Int32`, unless the narrower type is genuinely required.
- Omit argument types entirely when they aren't needed to disambiguate methods — a `MethodError` is raised anyway if the argument doesn't support the operations. There is *no* performance penalty: Julia specializes at call sites. `addone(x) = x + oneunit(x)` makes the `::Int`/`::Integer`/`::Number` variants redundant.
- Don't add unnecessary static parameters: write `foo(x::Real)`, not `foo(x::T) where {T<:Real}`. If the body needs the type, `typeof(x)` works. (Container types in function calls are the legitimate exception.)
- Handle excess argument diversity in the caller. If `foo` really needs `Int`s, declare `foo(x::Int, y::Int)` and call `foo(Int(x), Int(y))` — don't accept anything and convert inside. It forces the caller to choose how to convert, and leaves room for future methods.
- `Union{Function,AbstractString}` and similar strange unions signal a design problem.
- Don't build elaborate container types. `Vector{Any}(undef, n)` beats `Vector{Union{Int,AbstractString,Tuple,Array}}(undef, n)`; annotate the specific uses instead (see the `julia-performance` skill).
- Constructors must return an instance of their own type. `Foo{Int}(x) = Foo{Float64}(x)` and `Base.Float64(foo::Foo) = Foo(...)` are bugs waiting to happen.
- Decide whether a concept is `MyType` or `MyType()` and stick with it; don't define both `foo(::Type{MyType})` and `foo(::MyType)`. Prefer instances by default. Enumerations should be one immutable struct whose values are instances, not an abstract type with subtypes as "values".
- Access a module's types through its exported methods, not their fields. Fields are implementation details unless documented as API. Methods compose (`map(imag, zs)` vs `[z.im for z in zs]`), can be defined on abstract types, and can express one concept across unrelated types.
- Don't expose unsafe operations at the interface level. `getindex(x::NativeType, i) = unsafe_load(x.p, i)` lets users write `x[i]` into a memory bug. Either check safety or put `unsafe` in the name.
- Don't overload methods of base container types — e.g. `show(io::IO, v::Vector{MyType})`. Users expect `Vector` to behave like `Vector`.
- Avoid type piracy: don't extend or redefine Base/package methods on types you didn't define. Defining `*(x::Symbol, y::Symbol)` in your module changes behavior for every module using `Base.*`. Use a different name or a wrapper type you own.

## Correctness
- Use `isa` and `<:` to test types, not `==`. Exact type equality only makes sense against a known concrete type (`T == Float64`).
- Prefer `===` for identity comparison, `==` for value equality.
- Use `isnothing()` / `ismissing()` rather than `== nothing` or `== missing`.
- Broadcasting with `.` is explicit and intentional — don't add dots unless you mean element-wise.
- Remember Julia is 1-indexed and ranges are inclusive on both ends.

## Idioms
- Write functions, not scripts. Move top-level steps into functions as soon as possible — more reusable, more testable, and much faster (top-level code isn't optimized the same way). Functions take arguments; they don't read globals (constants like `pi` aside).
- Use multiple dispatch as the primary design pattern — avoid OOP-style method dispatch workarounds.
- Prefer composition with abstract types over inheritance hierarchies.
- Use `do` blocks for resource management (e.g. `open(...) do f`).
- Don't overuse try-catch — better to avoid errors than to catch them.
- Don't overuse `...`. Use `[a; b]` instead of `[a..., b...]`, `collect(a)` instead of `[a...]`, and often just leave the iterable alone.
- Don't overuse macros — ask whether it could be a function. `eval` inside a macro is a red flag: it only works at top level, and a function would have the runtime values it needs.
- Avoid `eval` and `@eval` at runtime; they're for macros and code generation only.
- Don't wrap a named function in a trivial anonymous function: `map(f, a)`, not `map(x->f(x), a)`.
- In generic numeric code, use `Int` literals — `2 * x` preserves the argument's type where `2.0 * x` promotes everything to `Float64`. Use `Rational{Int}` (`2//1`) for literal non-integers; it's less disruptive than `Float64` but more than `Int`.

## Packages
- If `julia` is not installed, stop and ask the user to install it with juliaup (https://julialang.org/install/).
- Use `Pkg.add` / `Project.toml` for dependencies — never manually install to the global environment.
- Activate the project environment (`Pkg.activate(".")`) before running scripts.

## Design Principles

### Abstract Types + Multiple Dispatch
Always define abstract types to represent concepts, and concrete structs for implementations. Never dispatch on concrete types when an abstract type works. New behavior must be added by defining new methods or new subtypes — never by modifying existing method bodies with conditionals.

### Hooks and Defaults
A hook is a function that generic code calls on an abstract type, and that subtypes add methods to. Define the hooks beside the abstract type, and list them in its docstring as required or optional.

```julia
"""
    AbstractOutputWriter

Supertype for what writes the results of a run.

# Methods a subtype provides
- `write_output!(writer, model)`: write one record. Required.
- `initialize!(writer, model)`: prepare before the first step. Optional, does nothing by default.
"""
abstract type AbstractOutputWriter end

function write_output! end
initialize!(::AbstractOutputWriter, model) = nothing
```

- Give a default only to an optional hook, where "do nothing" or a neutral value is correct for a subtype that does not define it.
- A required hook gets a declaration without a method. A default such as `zero(grid)` hides a missing or misspelled method: the run continues with wrong results instead of a `MethodError`.
- Type the default on the abstract type: `initialize!(::AbstractOutputWriter, model)`, not `initialize!(writer, model)`, which accepts any object.
- If a part can be switched off, represent that with `nothing` and a `::Nothing` method, not with a flag.

### Holy Traits Pattern
Use the Holy Traits pattern to attach capabilities to types without modifying them:
1. Define trait types (`struct IsThreadSafe end`)
2. Assign traits to types via a trait function
3. Dispatch on the trait in the implementation

Use traits whenever a type "supports" some behavior that can't be inferred from its hierarchy position alone.

### Implement Base Interfaces
When defining a new collection, iterator, or numeric type, implement relevant `Base` interfaces for free ecosystem integration:
- Iteration: `Base.iterate(x)`, `Base.iterate(x, state)`
- Indexing: `Base.getindex`, `Base.setindex!`, `Base.size`
- Equality: `Base.:(==)`, `Base.hash`
- Printing: `Base.show`

Never reimplement what Base already provides if you can unlock it via interface implementation.

### Composition over Inheritance
Julia has no implementation inheritance. Use struct embedding and explicit delegation. Each struct should have a single, focused responsibility.

### Separate Data from Behavior
Structs are plain data containers. Logic lives in methods defined outside the struct. Never put logic inside constructors beyond validation and normalization — no side effects, no external calls.

### Parametric Types for Generic Algorithms
Write algorithms over a type parameter `T` rather than hardcoding concrete types, and constrain `T` only when the algorithm requires it (e.g. `where T <: Real`). Introduce `T` only when you actually need to *name* the type — in a struct field, a return type, or a relation between two arguments. For a single argument, `foo(x::Real)` beats `foo(x::T) where {T<:Real}`.

### Functional Composition and Pipelines
Prefer `map`, `filter`, `reduce`, and `|>` for data transformations. Keep functions pure (no side effects) where possible. Side effects (I/O, mutation, logging) belong at the outermost layer.

### Extend, Don't Modify
- New data type → define a new struct subtyping the relevant abstract type, add methods. Touch no existing code.
- New behavior on existing types → add new methods. Touch no existing code.
- New capability → define a new trait. Touch no existing code.

If you find yourself adding `if isa(x, SomeType)` inside an existing function, use dispatch instead. Many small definitions also let the compiler call or inline the applicable one directly — though don't refactor for that reason alone, since it's quite good at eliminating dead branches.

### Minimal, Precise Type Signatures
Functions should depend on the least specific type that satisfies their needs. Only add type annotations on function arguments when dispatch behavior depends on them, or when they provide meaningful documentation.

### Module Boundaries and Encapsulation
- Use `export` to define the public API explicitly; internal details stay unexported.
- Extend a foreign function on *your own* types by qualifying the name: `Base.show(io::IO, x::MyType)`. Extending a foreign function on a foreign type is type piracy — don't.
- Never use `using ModuleX: internalsymbol` to reach into unexported internals.

### Checklist
Before submitting Julia code, verify:
- [ ] New types subtype an appropriate abstract type
- [ ] Required hooks have no default method; optional hooks have one on the abstract type
- [ ] Dispatch is used instead of `if/elseif` type checks
- [ ] Relevant `Base` interfaces are implemented where applicable
- [ ] Traits are used to express optional capabilities
- [ ] Structs contain data only; logic is in external methods
- [ ] Struct fields are concrete or parameterized, never abstract
- [ ] Functions and local variables are type-stable
- [ ] Hot loops sit in their own functions, not downstream of type-uncertain setup
- [ ] Functions accept the least specific type that works
- [ ] No unnecessary `where {T}` parameters
- [ ] No methods defined on types you don't own (no type piracy)
- [ ] Constructors return their own type
- [ ] Mutating functions end in `!`
- [ ] Pure functions are separated from side-effectful code
- [ ] New features add code without modifying existing method bodies
- [ ] Module exports define a clear public API; no field access across module boundaries
