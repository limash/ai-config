---
paths:
  - "**/*.jl"
trigger: glob
globs: "**/*.jl"
description: "Julia style and conventions"
---

# Julia

Style rules below follow the official guide: https://docs.julialang.org/en/v1/manual/style-guide/

## Style
- 4 spaces per indentation level. No tabs.
- Follow Julia naming conventions: `snake_case` for functions/variables, `PascalCase` for types/modules/structs (`module SparseArrays`, `struct UnitRange`), `SCREAMING_SNAKE_CASE` for constants (`LOAD_PATH`, `VERSION`).
- Prefer conciseness but avoid abbreviation: `indexin`, not `indxin`. Don't squash words together (`splitpath` is Base legacy — write `split_path` in new code).
- If a function name needs multiple words, ask whether it's really two concepts that should be split.
- A `_` prefix (or suffix) signals "internal, not for public use", but the real boundary is `export` and `public` (see Module Boundaries).
- Use `!` suffix for functions that mutate their arguments (e.g. `sort!`, `push!`); such functions typically also return the mutated argument. Exception: for IO and RNG functions, `!` marks a mutation *other than* the IO/RNG itself — `rand(x)` advances the RNG, `rand!(x)` also mutates `x`.
- Write docstrings for anything a user calls. Reserve `#` and `#= =#` comments for notes aimed only at readers of the code.
- Don't parenthesize conditions: `if a == b`, not `if (a == b)`.
- Order arguments the way Base does: function, IO stream, mutated input, type, unmutated input, key, value, everything else, varargs, keyword args. (`convert` and `setindex!` are deliberate exceptions.)
- Use `nothing` for "no value" and `missing` for a missing data point.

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
  └─ Writers/
     ├─ Writers.jl       module Writers: exports, imports, abstract type, hooks, includes
     ├─ csv.jl           one implementation: struct, constructor, methods
     └─ json.jl
  ```

- The main file of a module shows its interface: exports, imports, abstract types, hooks, then the `include` list. Put implementations and helpers in the included files.
- Only the main file of a module has `include`, `using` and `import` lines. Each file is included once.
- Include files in dependency order: a file uses only modules and types from files above it. If two submodules need the same function or abstract type, define it in the parent module before the includes.
- Name what you import from another submodule: `using ..Writers: AbstractWriter, CSVWriter`, not `using ..Writers`. The reader then sees where each name comes from.

## Performance
For performance work (optimizing, profiling, allocations, type instability, compile latency, load time), load the `julia-performance` skill.

## Types and Signatures
- Write the most generic code that works. `complex(float(x))`, not `Complex{Float64}(x)`. Accept `Integer`, not `Int32`, unless the narrower type is genuinely required.
- Omit argument types entirely when they aren't needed to disambiguate methods and don't help as documentation — a `MethodError` is raised anyway if the argument doesn't support the operations. There is *no* performance penalty: Julia specializes at call sites. `addone(x) = x + oneunit(x)` makes the `::Int`/`::Integer`/`::Number` variants redundant.
- Don't add unnecessary static parameters: write `foo(x::Real)`, not `foo(x::T) where {T<:Real}`. If the body needs the type, `typeof(x)` works. Introduce `T` only to *name* a type: in a struct field, a return type, a container's element type, or a relation between two arguments.
- Handle excess argument diversity in the caller. If `foo` really needs `Int`s, declare `foo(x::Int, y::Int)` and call `foo(Int(x), Int(y))` — don't accept anything and convert inside. It forces the caller to choose how to convert, and leaves room for future methods.
- `Union{Function,AbstractString}` and similar strange unions signal a design problem.
- Don't build elaborate container types. `Vector{Any}(undef, n)` beats `Vector{Union{Int,AbstractString,Tuple,Array}}(undef, n)`; annotate the specific uses instead (see the `julia-performance` skill).
- Constructors must return an instance of their own type. `Foo{Int}(x) = Foo{Float64}(x)` and `Base.Float64(foo::Foo) = Foo(...)` are bugs waiting to happen.
- Decide whether a concept is `MyType` or `MyType()` and stick with it; don't define both `foo(::Type{MyType})` and `foo(::MyType)`. Prefer instances by default. Enumerations should be one immutable struct whose values are instances, not an abstract type with subtypes as "values".
- Access a module's types through its exported methods, not their fields. Fields are implementation details unless documented as API. Methods compose (`map(imag, zs)` vs `[z.im for z in zs]`), can be defined on abstract types, and can express one concept across unrelated types.
- Don't expose unsafe operations at the interface level. `getindex(x::NativeType, i) = unsafe_load(x.p, i)` lets users write `x[i]` into a memory bug. Either check safety or put `unsafe` in the name.
- Don't overload methods of base container types — e.g. `show(io::IO, v::Vector{MyType})`. Users expect `Vector` to behave like `Vector`.
- Avoid type piracy: don't extend or redefine Base/package methods on types you didn't define. Defining `*(x::Symbol, y::Symbol)` in your module changes behavior for every module using `Base.*`. Use a different name or a wrapper type you own.

### Floating-Point Precision
Applies to numeric code that must also work in `Float32`, for example on a GPU. One `Float64` value in an expression turns the result into `Float64`, without an error.

- Let the caller choose the float type. Take it from the input data: `eltype(x)`, or `T` in `x::AbstractVector{T}`. If there is no input to take it from, make it an argument with a default: `Decay(::Type{T} = Float64; rate)`.
- Convert parameters once, in the constructor or before the loop, not at every use.
- Watch for hidden `Float64` values: `0.5`, `1/3`, `2π`, `sqrt(2)`, `zeros(n)`, `rand(n)`. Write `T(0.5)`, `T(1//3)`, `2 * T(π)`, `sqrt(T(2))`, `zeros(T, n)`, `rand(T, n)`.
- If a calculation needs `Float64` for accuracy, such as a long sum, use it on purpose and write the reason in a comment.
- Test with `Float32` and `Float64`, and check the type of the result: `@test eltype(result) == T`.

## Correctness
- Use `isa` and `<:` to test types, not `==`. Exact type equality only makes sense against a known concrete type (`T == Float64`).
- Prefer `===` for identity comparison, `==` for value equality.
- Use `isnothing()` / `ismissing()` rather than `== nothing` or `== missing`.
- Broadcasting with `.` is explicit and intentional — don't add dots unless you mean element-wise.
- Loop over indices with `eachindex(x)` or `axes(x, d)`, not `1:length(x)`, which fails for arrays that do not start at 1.
- Throw a specific exception with a message that names the bad value: `ArgumentError` for an invalid argument, `DimensionMismatch` for sizes that do not fit together. Don't use `error("...")` where a specific type exists, or `@assert` to check user input.

## Idioms
- Write functions, not scripts. Move top-level steps into functions as soon as possible — more reusable, more testable, and much faster (top-level code isn't optimized the same way). Functions take arguments; they don't read globals (constants like `pi` aside).
- Julia has no implementation inheritance: compose structs and delegate explicitly. Give each struct one focused responsibility.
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
- Give each dependency and `julia` itself a version limit in the `[compat]` section of `Project.toml`. `DataFrames = "1.6"` allows 1.6 and later 1.x versions, not 2.0.

## Testing
- Run the tests of a package from its root: `julia --project=. -e 'using Pkg; Pkg.test()'`.
- Group tests by behavior in named `@testset` blocks.
- Test results against known answers: an analytic solution, a conserved quantity, or a small case worked out by hand.
- Compare floating-point results with `≈` and an explicit `atol` or `rtol`. A comparison with zero needs `atol`: the default tolerance is relative, so `1e-20 ≈ 0` is false.
- Test the errors too: `@test_throws DimensionMismatch f(a, b)`.
- For an abstract type with hooks, write one test function that checks the required hooks, and call it for every subtype.

## Design Principles

### Multiple Dispatch
Dispatch is the main way to choose between implementations, but it does not replace every `if`. What decides the behavior?

| Decided by | Use |
|---|---|
| The kind of thing: a file format, a storage backend, a shape | Dispatch on its type, not `if x isa SomeType` |
| A value: `x > 0`, `isempty(items)` | `if` |
| A name known only at run time: `"csv"` from a config file or the command line | One `if` or lookup table where the name enters the program. It creates the object; dispatch does the rest |

- Don't turn a runtime value into a type to dispatch on it, for example with `Val(name)`. It is usually slower and harder to read.
- Define an abstract type when there are at least two implementations, or when users are expected to add their own. Until then, one concrete struct is enough.
- When an abstract type exists, write shared methods on it, and methods on a concrete type only for what differs.
- If a config file chooses the implementations for the whole program, load the `julia-config-as-program` skill.

### Hooks and Defaults
A hook is a function that generic code calls on an abstract type, and that subtypes add methods to. Define the hooks beside the abstract type, and list them in its docstring as required or optional.

```julia
"""
    AbstractWriter

Supertype for what writes records to an output.

# Methods a subtype provides
- `write_record!(writer, record)`: write one record. Required.
- `initialize!(writer)`: prepare before the first record. Optional, does nothing by default.
"""
abstract type AbstractWriter end

function write_record! end
initialize!(::AbstractWriter) = nothing
```

- Give a default only to an optional hook, where "do nothing" or a neutral value is correct for a subtype that does not define it.
- A required hook gets a declaration without a method. A default such as `write_record!(::AbstractWriter, record) = nothing` hides a missing or misspelled method: the program continues and loses the data instead of throwing a `MethodError`.
- Type the default on the abstract type: `initialize!(::AbstractWriter)`, not `initialize!(writer)`, which accepts any object.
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

### Separate Data from Behavior
Structs are plain data containers. Logic lives in methods defined outside the struct. Never put logic inside constructors beyond validation and normalization — no side effects, no external calls.

### Functional Composition and Pipelines
Prefer `map`, `filter`, `reduce`, and `|>` for data transformations. Keep functions pure (no side effects) where possible. Side effects (I/O, mutation, logging) belong at the outermost layer.

### Extend, Don't Modify
Where the design already has an extension point (an abstract type, a hook or a trait), add a feature through a new type or method, not by editing existing method bodies.

### Module Boundaries and Encapsulation
- Mark the public API explicitly: `export` for names that users call directly, `public` (Julia 1.11 and later) for names that they call as `MyPackage.name`. Everything else is internal.
- Extend a foreign function on *your own* types by qualifying the name: `Base.show(io::IO, x::MyType)`.
- Never reach into another package's internals, neither with `using ModuleX: internal_name` nor with `ModuleX.internal_name`.

### Checklist
Before submitting Julia code, verify:
- [ ] Struct fields are concrete or parameterized, never abstract
- [ ] Functions and local variables are type-stable, and hot loops sit in their own functions, not downstream of type-uncertain setup
- [ ] Required hooks have no default method
- [ ] No hidden `Float64` in code that must also work in `Float32`
- [ ] Tests pass, and new behavior has a test
