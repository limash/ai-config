---
name: julia-performance
description: "Julia performance guidance: type inference and stability, concretely typed struct fields and containers, function barriers, closures, allocations and memory layout, broadcasting, benchmarking and profiling, compile latency and package load time, micro-optimizations. Use when writing performance-critical Julia code or optimizing, profiling or benchmarking it, or investigating allocations, type instability, or slow compile and load times."
---

# Julia Performance

See https://docs.julialang.org/en/v1/manual/performance-tips/

- Avoid untyped globals. An untyped global's value — and therefore its type — can change at any point, so the compiler can't optimize code that reads it. This includes type-valued globals (top-level type aliases). Prefer locals and function arguments.
  - `const DEFAULT_VAL = 0` for globals that never change. No annotation needed — the type is inferred from the initializer.
  - A non-const global that's always one type should be annotated: `x::Vector{Float64} = rand(1000)`, or `global x::Vector{Float64}` (Julia 1.8+). Otherwise annotate at the point of use: `for i in x::Vector{Float64}`.
  - Everything at REPL top level or module top level *is* global — `x = 1.0` is `global x = 1.0`, with all the same costs.
- Fix deprecation warnings rather than living with them: a deprecated function does a lookup to print its warning only once, and that lookup is slow enough to matter.

## Type Inference
Adding type declarations is *not* the main way to make Julia fast — the compiler already knows the types of arguments, locals, and expressions. Declarations help in a few specific places.

- Never leave a struct field abstractly typed (`a`, `a::Any`, `a::AbstractFloat`). The compiler generates code from types, not values, so an abstract field pushes the decision to run time. Parameterize rather than hardcoding: `struct MyType{T<:AbstractFloat}; a::T; end` — not `a::Float64`, and not `a::AbstractFloat`. The point is that the field's type is then knowable from the wrapper's type and can't change mid-function, which is what lets the compiler emit optimized code. Constructing with an abstract parameter (`MyType{AbstractFloat}(3.2)`) throws that away.
- A partially parameterized type is as bad as an abstract one — `Array` is not concrete, only `Array{Int,1}` is. Write `a::Array{T,N}` or `a::A` with `{T,N}`/`A` as parameters of the struct.
- Same for callable fields: `f::Function` forces a dynamic dispatch on every `wrapper.f` call. Write `struct Wrapper{F}; f::F; end`, and don't constrain `F<:Function` — that also admits callables that aren't `Function` subtypes.
- Container element types must be concrete. `Float64[]` is a contiguous block of 64-bit floats; `Real[]` is an array of pointers to individually allocated objects. If you genuinely can't, `Any` beats a half-abstract parameterization — `IdDict{Any,Any}` outperforms `IdDict{Type,Vector}` by skipping run-time type checks.
- For a field holding a container, parameterize on the container (`struct C{A<:AbstractVector}; a::A; end`), not on the element type (`a::AbstractVector{T}` leaves the field abstract). To vary behavior by element type, wrap the per-element operation in its own dispatched function rather than making the container's type looser.
- Annotate values pulled from untyped locations: `x = a[1]::Int32` when you know the type — it also raises a run-time error early if you're wrong. Use `x = convert(Int32, a[1])::Int32` to accept anything convertible; `convert` still needs the annotation, since the compiler can't infer a return type when argument types are unknown. Annotating an *abstract* or run-time-constructed type doesn't help and can hurt — the check costs time and the compiler can't specialize on it. Use a function barrier there instead.
- Return one type. `pos(x) = x < 0 ? 0 : x` returns `Int` or `typeof(x)` depending on the value; write `zero(x)`. Also `oneunit(x)` and `oftype(x, y)`.
- Don't let a local change type. `x = 1` followed by `x /= rand()` makes the loop hard to optimize. Fix by initializing `x = 1.0`, annotating `x::Float64 = 1`, converting with `oneunit(Float64)`, or peeling the first iteration.
- Use function barriers (kernel functions) when a function does type-uncertain setup and then a hot loop: move the loop into its own function taking the data as an argument, so it gets specialized on the concrete type. `fill_twos!(a)` called from `strange_twos(n)`, not one fused function. Common with data of uncertain type, e.g. parsed input files.
- Julia deliberately does *not* specialize on `Type`, `Function`, or `Vararg` arguments that are only passed through rather than used in the body — this usually costs nothing at run time and helps compile time. If it does cost you, force specialization with a type parameter: `g(t::Type{T}) where T`, `h(f::F) where {F}`, `g(x::Vararg{Int,N}) where {N}`. One parameter is enough. Watch default arguments: `g(f, x=1) = f(...)` lowers to a forwarding method that doesn't use `f`, so write `g(f::F, x=1) where {F}`.
- Watch variables captured by closures (including `do` blocks and generators). A variable shared between an inner function and its enclosing scope gets extracted into a heap-allocated "box", and since boxing happens at parse time — before type inference — the box holds an `Any`, costing run-time dispatch at every use. Two fixes, in order of strength: annotate the variable itself (`r::Int = r0`, not the right-hand side) so the box has a concrete type; or, if the variable isn't reassigned after the closure is created, avoid boxing entirely with a `let` block (`f = let r = r; x -> x * r end`). FastClosures.jl automates the latter. For a recursive closure, refer to itself via `(@__FUNCTION__)` instead of its own name to avoid both boxing and instability.
- Values-as-parameters (`Val`) can eliminate instability where a *value* determines a type: `array3(fillval, ::Val{N}) where N`. But `Val(n)` for a run-time `n` just recreates the problem one level up — `Val` works only when the value is a literal or already in the type domain. Used wrongly it makes things slower.
- Don't abuse dispatch as data storage. `Car{:Honda,:Accord}` pays off only when you need compile-time specialization per make/model *and* the set is small, or when you hold homogeneous arrays of one concrete type. Otherwise the combinatorial type explosion costs run-time method lookup per element and recompiles every function that touches those types — you've reimplemented a dict lookup using the type system and JIT.

## Arrays and Memory
- Pre-allocate outputs. Returning a fresh array from a function called in a loop is often dominated by allocation and GC; pass a buffer and mutate it (`xinc!(ret, x)`). It also lets the caller control the output type (e.g. pass a `SubArray`). Don't push this to the point of ugly code — measure.
- For element-wise work, `x .= f.(y)` gives in-place, fused, temporary-free loops without hand-rolled buffers.
- Slices copy: `array[1:5, :]` allocates, `view`/`@views` doesn't. Use views when you do a few cheap operations on the slice. Prefer the copy when you'll operate on it many times — a smaller contiguous block vectorizes and caches better. For the same reason, copying an irregular or non-contiguous view (`A[inds, inds]` instead of `view(A, inds, inds)`) before repeated heavy use can be several times faster despite the allocation.
- Loop in memory order. Julia arrays are column-major, so the first index varies fastest and the innermost loop index should be the first to appear in a slice expression: `out[:, i] = x` beats `out[i, :] = x`, and `for col in inds, row in inds` with `out[row, col]` beats the reverse. Indexing with `:` is an implicit loop, so extracting columns is cheaper than rows. (C and NumPy are row-major — the opposite.)
- Fuse with dots: `@. 3x^2 + 4x + 7x^3` is one loop with no temporaries; `3x.^2 + 4x + 7x.^3` allocates a temporary per operation and was ~10× slower in the manual's benchmark.
- But *unfuse* the parts that are constant along an axis. `x ./= sqrt.(d)` recomputes `sqrt(d[i])` once per element of row `i`; hoist it — `let s = sqrt.(d); x ./= s end`, `x ./= identity(sqrt.(d))`, or `x ./= map(sqrt, d)`. `Broadcast.combine_axes` on the arguments shows what the broadcast will actually iterate over.
- For many small fixed-size arrays (under ~100 elements, sizes known before execution), StaticArrays.jl avoids heap allocation and lets the compiler specialize on the size — unrolling loops and keeping elements in registers.
- In multithreaded Julia code that also does linear algebra, set `OPENBLAS_NUM_THREADS=1` so BLAS's own thread pool doesn't oversubscribe cores on top of `JULIA_NUM_THREADS`. Adjust at run time with `BLAS.set_num_threads(n)` / `BLAS.get_num_threads()` (from `LinearAlgebra`). MKL.jl and AppleAccelerate.jl are alternative backends with different threading behavior.

## Measuring
- Profile before optimizing. Throw away the first `@time` result — it includes compilation (and, on the first use in a session, compilation of the timing code itself). Use BenchmarkTools' `@benchmark` for anything serious; it takes many samples to cut noise.
- Watch the allocation count, not just the elapsed time. `@time` reports *heap* allocations, which come from mutable objects, growable containers (`Array`, `Dict`, strings), and type-unstable values whose type is only known at runtime. Immutable numbers, tuples, and immutable structs live in stack/register memory and are effectively free.
- Treat unexpected allocation as a defect, not a cost: it almost always means type instability or a pile of small temporary arrays, and implies the generated code is far from optimal too.
- `@time` in global scope bills you for the macro itself. Wrap the call to see the real number: `time_sum(x) = @time sum_arg(x)`.
- When a function genuinely must allocate, split allocation from the algorithm (pre-allocate the output, pass it in) so the hot path stays allocation-free.
- Tools: `@code_warntype` for type uncertainty, `@allocated` and `julia --track-allocation=user` (writes `*.mem` files) to localize allocations, `@profview`/ProfileView.jl for bottlenecks, JET.jl for common performance problems.
- Reading `@code_warntype`: `Body::T` is the inferred return type; non-concrete types are shown in red, and `Union`s containing `nothing` or `missing` in yellow because they're often benign (`findfirst` is type-unstable by design). Ephemeral instability is tolerable if it doesn't propagate — a `Union{Float64,Int64}` intermediate is fine when the function's own return type is still concrete. Fix the callee when you can; annotate or split the function when you can't.
- `--trace-eval=loc` / `--trace-eval=full` (or `Base.TRACE_EVAL`) traces top-level expressions during a script or test run.

## Latency and Load Time
- Measure compile time with `@time @eval f()` — without `@eval`, some compilation happens before timing starts.
- For a package, run a representative workload through PrecompileTools.jl during precompilation so users' first call is already compiled. Workloads can be disabled via Preferences while developing the package.
- Keep load time down: minimize dependencies (use package extensions for optional interop instead of hard deps), avoid `__init__()` unless there's no alternative — especially ones that compile or run slowly — and fix invalidations.
- Diagnose with `@time @time_imports using Pkg`, `--trace-compile=stderr --trace-compile-timing` (or `@trace_compile`), `--startup-file=no` for an isolated measurement, `pkg> why Foo` for indirect deps, and SnoopCompile.jl for recompilation causes. For slow precompilation, set `Base.PRECOMPILE_TRACE_COMPILE[] = "stderr"` and run `pkg> precompile`.

## Micro-optimizations
Tight inner loops only, and only after measuring.

- `x+y+z` over `sum([x,y,z])`; `abs2(z)` over `abs(z)^2` for complex `z`; `div(x,y)`/`fld(x,y)`/`cld(x,y)` over `trunc`/`floor`/`ceil` of `x/y`.
- `@inbounds` removes bounds checks — be certain first; an out-of-bounds index means a crash or silent corruption. Index with `eachindex(x)` or `LinearIndices(x)`, never a hand-built `1:n`, which is unsafe for arrays with unconventional indexing.
- `@simd` on a `for` loop promises iterations are independent and reorderable. Julia often vectorizes without it; it's experimental, and asserting it wrongly gives wrong results (note that `setindex!` on some `AbstractArray` subtypes depends on iteration order). Must sit directly in front of the innermost loop, unlike `@inbounds`/`@fastmath`, which can wrap blocks.
- `@fastmath` permits float rewrites that are valid for reals but not IEEE — results can differ, and it assumes no NaNs, so `@fastmath isnan(NaN)` returns `false`.
- `set_zero_subnormals(true)` can help where subnormals are slow in hardware, but it breaks identities: `x - y == 0` no longer implies `x == y`. Injecting tiny noise into the data is sometimes the better fix.
- Write I/O arguments directly instead of interpolating: `println(file, a, " ", b)`, not `println(file, "$a $b")` — the latter builds an intermediate string.
- Build conditional strings lazily with `lazy"..."` / `LazyString` (Julia 1.8+) so error and deprecation messages are only materialized when displayed.
- With Distributed, `@sync` + `Threads.@spawn responses[i] = remotecall_fetch(...)` is one network round-trip per worker; `@spawnat` followed by a separate `fetch` loop is two, and serializes the fetches.
- For mutable `Number` types (`BigInt`, `BigFloat`), Base's arithmetic favors convenience over allocation; MutableArithmetics.jl exploits their mutability to allocate only as much as needed.

