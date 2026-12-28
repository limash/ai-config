---
paths:
  - "**/*.py"
  - "**/pyproject.toml"
trigger: glob
globs: "**/*.py, **/pyproject.toml"
description: "Python style and conventions, and the use of uv"
---

# Python

Style follows PEP 8 (https://peps.python.org/pep-0008/) and PEP 257 for docstrings (https://peps.python.org/pep-0257/).

## Environments and Packages: uv
Use uv (https://docs.astral.sh/uv/) for Python versions, virtual environments, dependencies, and running code and tools. Never use `pip`, `python -m venv`, `virtualenv`, `conda` or `poetry`, and never install into the system Python.

- If `uv` is not installed, stop and ask the user to install it (https://docs.astral.sh/uv/getting-started/installation/). Don't fall back to pip or venv.
- New project: `uv init <name>` for an application, `uv init --lib <name>` for a library. Both create `pyproject.toml`, `.python-version`, `README.md` and a `src/<package>/` layout with a build system.
- Pin the interpreter with `uv python pin <version>`; keep `requires-python` in `pyproject.toml` consistent with it.
- Change dependencies only with `uv add <pkg>`, `uv add --dev <pkg>` (development tools) and `uv remove <pkg>`; they update `pyproject.toml` and `uv.lock` together.
- Run everything through `uv run` (`uv run python -m pkg`, `uv run pytest`). It syncs the environment with the lockfile first, so never activate `.venv` by hand.
- Commit `uv.lock`; never commit `.venv`.
- Standalone tools outside a project: `uvx <tool>`, or `uv tool install <tool>` for ones used often.
- Single-file scripts declare their dependencies inline: `uv add --script script.py <pkg>`, then `uv run script.py`.

## Project Structure
- Source lives in `src/<package>/`, tests in `tests/` (`tests/test_*.py`).
- All metadata and tool configuration lives in `pyproject.toml` (`[project]`, `[dependency-groups]`, `[tool.ruff]`, `[tool.basedpyright]`, `[tool.pytest...]`). No `setup.py`, `setup.cfg`, `requirements.txt` or separate tool config files.
- Command-line entry points go in `[project.scripts]`.
- Development tools are dev dependencies of the project: `uv add --dev ruff basedpyright pytest`.

## Tooling
- Format: `uv run ruff format`. Let the formatter decide layout; don't hand-format.
- Lint: `uv run ruff check` (`--fix` for safe fixes). Import sorting is part of linting (Ruff's `I` rules).
- Type check: `uv run basedpyright`.
- Test: `uv run pytest`.
- Before reporting work as done, run all four and fix what they report.

## Style (PEP 8)
- 4 spaces per indentation level. No tabs.
- Naming:
  - modules and packages: short, `lowercase`, `snake_case` only if it helps readability (packages preferably without underscores);
  - functions, methods, variables, arguments: `snake_case`;
  - classes and type variables: `CapWords` (`UserAccount`, `T`); exceptions are classes ending in `Error`;
  - module-level constants: `UPPER_SNAKE_CASE`;
  - a single leading underscore (`_helper`) marks internal names; a trailing underscore (`class_`) avoids clashes with keywords;
  - `self` for instance methods, `cls` for class methods;
  - never `l`, `O` or `I` as single-character names.
- Avoid abbreviations in names that a reader has to decode.
- Imports at the top of the file, one module per line, grouped standard library / third party / local. Absolute imports. Never `from x import *`.
- Compare with `None` using `is` / `is not`. Test types with `isinstance`, not `type(x) == T`. Use truthiness for empty sequences (`if not items`), and never compare booleans with `==`.
- Define named functions with `def`; never assign a lambda to a name.
- Catch specific exceptions, never bare `except:`. Keep `try` blocks to the lines that can raise. Chain with `raise NewError(...) from err`.
- Use `with` for anything that must be closed or released.
- Be consistent in returns: if any `return` returns a value, every path returns one explicitly (`return None`).
- Use f-strings for formatting, `pathlib.Path` for paths, and `logging` rather than `print` in library code.
- Docstrings (PEP 257): `"""triple double quotes"""` on every public module, function, class and method. The first line is a one-sentence summary in the imperative ("Return the ..."), ending with a period; details follow after a blank line. Match the docstring convention the project already uses.

## Type Hints
- Annotate every function signature.
- Use built-in generics and union syntax: `list[int]`, `dict[str, float]`, `X | None`.
- Accept the most general type that works (`Iterable`, `Sequence`, `Mapping` from `collections.abc`); return concrete types.
- Avoid `Any`. A `# type: ignore` needs a comment saying why.

## Functional Style
The preferred way to build programs. See https://docs.python.org/3/howto/functional.html

- Write pure functions: the output depends only on the inputs, and arguments, globals and outside state are left unchanged. Local variables are fine.
- Keep side effects (I/O, logging, network, mutation of shared state) at the outer layer of the program; the core logic is pure.
- Build programs from small, single-purpose functions that compose. They are easier to test, debug and reuse.
- Pass data in and return new data; don't mutate arguments. Prefer immutable data: tuples, `frozenset`, `@dataclass(frozen=True)`, `typing.NamedTuple`.
- Prefer comprehensions to accumulation loops. Use a generator expression when the values are consumed once or the data is large (`sum(x.count for x in items)`); use a list comprehension when a list is needed.
- Use generators (`yield`) for streams and pipelines. Iterators are one-shot: create a new one to iterate again.
- Use the built-ins: `enumerate`, `zip` (with `strict=True` when lengths must match), `sorted(key=...)`, `min`/`max(key=...)`, `any`, `all`, `sum`.
- Use `itertools` for lazy building blocks (`chain`, `islice`, `pairwise`, `accumulate`, `groupby` on sorted input), `functools` for `partial` and `cache`, and `operator` (`itemgetter`, `attrgetter`, `add`) instead of trivial lambdas.
- Prefer comprehensions to `map`/`filter` with a lambda. Use `functools.reduce` sparingly: many reductions are clearer as `sum()` or a plain `for` loop.
- Keep lambdas to tiny inline expressions. If a lambda needs a name or a comment, make it a `def`.
- Don't force it: a plain loop is fine when it is clearer than a chain of transformations.

## Object-Oriented Code: SOLID
Use classes only where state and behavior belong together, or where an interface has several implementations. A class with only `__init__` and one method should be a function; a plain data holder should be a `@dataclass`. When writing classes, follow SOLID:

- **Single responsibility:** a class has one reason to change. Split classes that mix concerns, e.g. parsing and storage.
- **Open/closed:** extend behavior by adding new classes or implementations, not by adding `isinstance` branches to existing code.
- **Liskov substitution:** a subclass must work anywhere its base class does: same signatures, no stricter input requirements, no weaker guarantees, no `NotImplementedError` for inherited methods.
- **Interface segregation:** keep interfaces small and focused. Prefer `typing.Protocol` with a few methods to large abstract base classes.
- **Dependency inversion:** depend on abstractions (`Protocol`), and pass dependencies in through constructor or function arguments instead of creating them inside.

Prefer composition to inheritance, and keep inheritance hierarchies shallow.
