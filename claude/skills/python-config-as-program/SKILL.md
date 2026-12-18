---
name: python-config-as-program
description: "Design pattern for Python programs where one Python config file defines the whole program: which functions and classes to use, their arguments, and how they connect. A generic runner builds the parts and knows nothing about the specific ones. Use when creating, extending or reviewing a project whose Python config files hold callables together with their arguments; when adding a component or a config variant to such a project; and when designing a program that needs swappable parts, such as an experiment, a training or simulation codebase, or an application for different devices or user interfaces. Also use when a config override has no effect, or when if/else branches on a name string choose the implementation. Not for settings that only hold plain values, such as ports, paths, log levels or secrets, or for small scripts with a few parameters."
---

# Config as Program

One Python file defines a run. It names every part of the program (a callable) and the arguments of that part. A generic runner builds the parts and knows nothing about the specific ones.

This fits any program that is assembled from swappable parts: a training run, a simulation, or an application that supports several devices and has a GUI or a command-line interface.

```
config file ── parts: callable + arguments ──► runner ──► run
   ▲                                             ▲
   └─ variant: base config + a few changes       └─ runtime values (workdir, shapes)
```

**Main rule:** the config *chooses and connects* logic. It does not *contain* logic. Computation stays in normal functions that a test can call without a config.

| Put it in | What |
|---|---|
| Config | Which parts, their arguments, how they connect, which main loop runs |
| Modules | All computation: losses, schedules, buffers, loops |
| Runner | Values known only at run time: shapes read from the data, open handles, parameters |
| Command line | Config name, output folder, checkpoint to resume. Nothing that changes the algorithm |

## Decisions to settle first

For a new program or a redesign, interview the user before you write code. These choices shape every later file, so they are expensive to change. For a small change, such as one new component or variant, follow the existing design and skip the interview.

1. Read the code first. Look up facts yourself, and ask the user only for decisions.
2. Ask in rounds. A round holds each open question that does not depend on another open question. Give a recommended answer and its reason for each one. Name real parts of the program, not general terms.
3. Use the answers to choose the questions of the next round. Skip a question that the code or the user has already answered.
4. When no question is open, summarize the decisions in a few lines. Write code after the user confirms them.

| Round | Decision | Why it matters |
|---|---|---|
| 1 | Which parts will change between runs? | Only these become components. The rest stays normal code |
| 1 | For existing code: replace its config format or registry, or keep it? | If the user only adds parts to a design that works, keeping it is often better |
| 1 | What will the user do most: try new logic, or change numbers? | If only numbers change, a dataclass or a TOML file is enough, and this pattern is too much |
| 2 | What does the main loop need from each role, and which parts are optional? | This is the contract for every new part |
| 2 | Is there one main loop or several? Where do long loops need hooks? | Decides what `config.run` can be |
| 2 | Which values do several parts share? | These must be linked |
| 2 | Is `ml_collections` acceptable, or does the project use another library? | The traps below are specific to it |
| 3 | Must old saved configs still load? Which code reads them? | A saved callable is only an import path, which breaks when the code moves |
| 3 | Do parts run in separate processes? | Then components must be picklable |

## The pattern

The examples use `ml_collections`. With another library, keep the rules and check that it can share one value between fields and reject unknown field names.

A **component** is one config node that holds a callable and its arguments:

```python
# components.py
import inspect

from ml_collections import ConfigDict


def component(fn, **args) -> ConfigDict:
    """Describe a part of the program: a callable and its arguments."""
    return ConfigDict({"fn": fn, "args": args})


def build(node: ConfigDict, **runtime):
    """Call the component. `runtime` holds the values that the config cannot know."""
    return node.fn(**node.args, **runtime)


def check(node: ConfigDict) -> None:
    """Raise TypeError if a component under `node` has an argument its callable rejects."""
    if set(node) == {"fn", "args"}:
        inspect.signature(node.fn).bind_partial(**node.args)
    for value in node.values():
        if isinstance(value, ConfigDict):
            check(value)
```

The base config. Each part is defined once, then passed to the parts that use it:

```python
# configs/base.py
from ml_collections import ConfigDict

from components import component
from parts import Checkpoint, Env, UniformBuffer, constant, train


def get_config() -> ConfigDict:
    config = ConfigDict()
    config.env = component(Env, num_envs=32)
    config.buffer = component(
        UniformBuffer,
        capacity=10_000,
        rows=config.env.args.get_ref("num_envs"),  # linked: follows num_envs
    )
    config.learning_rate = component(constant, value=1e-4)
    config.hooks = ConfigDict({"checkpoint": component(Checkpoint, every=1000)})
    config.run = component(
        train,
        env=config.env,
        buffer=config.buffer,
        learning_rate=config.learning_rate,
        hooks=config.hooks,
        steps=5000,
    )
    return config.lock()
```

A variant holds only its differences, so the file shows what is different:

```python
# configs/prioritised.py
from ml_collections import ConfigDict

from components import component
from configs import base
from parts import PrioritisedBuffer, Validate


def get_config() -> ConfigDict:
    config = base.get_config()
    config.env.args.num_envs = 64
    config.buffer.fn = PrioritisedBuffer
    config.buffer.args = {
        "capacity": 10_000,
        "rows": config.env.args.get_ref("num_envs"),
        "exponent": 0.6,
    }
    with config.unlocked():  # needed only to add a field
        config.hooks.validate = component(Validate, every=2000)
    return config.lock()
```

The main loop is also a component. It passes runtime values at the `build` call, where a reader can see them:

```python
# parts.py (the main loop)
def train(*, env, buffer, learning_rate, hooks, steps, workdir):
    env = build(env)
    buffer = build(buffer, obs_shape=env.obs_shape)
    learning_rate = build(learning_rate)
    hooks = [build(hook, workdir=workdir) for hook in hooks.values()]
    state = 0.0
    for step in range(1, steps + 1):
        buffer.add(env.step())
        state += learning_rate(step)
        for hook in hooks:
            hook(step, state)
    return state
```

The launcher is the same for every config:

```python
# launch.py
import importlib
from pathlib import Path

from components import build, check


def launch(config_name: str, workdir: Path):
    config = importlib.import_module(f"configs.{config_name}").get_config()
    check(config)
    workdir.mkdir(parents=True)
    (workdir / "config.yaml").write_text(str(config))
    return build(config.run, workdir=workdir)
```

## Rules

- **Define a shared part or value once, then link it.** A change in one place must reach every part that uses it. In `ml_collections`, pass the component node itself, or use `get_ref` for a single value. Arithmetic on a reference stays linked: `get_ref("num_envs") * 4`.
- **Build a shared object once.** A link shares the description, not the built object: two `build` calls on one node make two objects. If several parts need the same object, such as a device driver or a database connection, the main loop builds it and passes it on: `gpio = build(gpio)`, then `build(valve, gpio=gpio)` and `build(pump, gpio=gpio)`.
- **Change a component through its fields** (`config.buffer.fn = ...`), not by assigning a new component to `config.buffer`. See the first trap below.
- **When you swap a callable, replace its `args` too,** unless the new callable takes the same ones.
- **State what each role must provide,** in a `Protocol` or in the docstring of the main loop: the runtime arguments that a part receives at `build`, the methods that the loop calls, and which of them are optional. Without this contract, the author of a new buffer must read the whole loop.
- **Give no default to an argument that changes the result.** Make it keyword-only and required. Then every config states its choice, and the saved config shows it. A default value in a function signature does not appear in the saved config.
- **Use `None` only for "this part is switched off".** Do not use it for a value that the runner fills in later, because such a field looks like a setting but is not one. Pass the value at `build`. If the config also sets it, Python raises an error about the duplicate argument.
- **Wrap a part to extend it.** To change one behavior, write a class that holds the original part and forwards the rest. Do not copy the part. The section below shows how to do this without losing links.
- **Check combinations before expensive work.** `check` looks at one part at a time. At the start of the main loop, also check that the parts fit together: sizes, dates, files that must exist.
- **Keep parts that only one config uses in a module beside it,** not in the shared package. Move them when a second config needs them.
- **Write the reason for a value in a short comment beside it.**
- **Use named module-level functions, not lambdas or nested functions.** They can be tested, pickled (which worker processes may need) and identified in the saved config. For preset arguments, use a component.
- **Everything that changes the result belongs in the config,** including the choice of main loop. A config that works only with a certain command-line flag is incomplete.
- **Give long loops hooks.** A hook is a component that the loop calls at a fixed point. Without hooks, a project that needs one extra step must copy the whole loop.
- **Stop what you start.** If a part holds a device, a connection or a background task, the main loop stops it at the end, also after an error. Make such a part a context manager and use it in a `with` block. Parts then stop in the reverse order of their start.
- **Keep values that change while the program runs out of the config.** A program cannot safely write a value back into a Python file. If a user edits a value in the GUI, or the program updates a counter, store it in a data file such as YAML or JSON. The config names that file. If such a value changes the result, save a copy of it with the run.
- **Make every config load on any computer.** A config imports the classes that it names. If a class needs a library that some computers do not have, such as a hardware driver, import that library in the constructor, not at the top of the file. Then a test can check the config of a real device without the device. Other imports stay at the top.
- **Separate processes:** send the component to the worker and build it there, because built objects often hold handles that cannot be sent.
- **Save the config with each run,** plus the git commit, because the config names functions but does not hold their code. Use `str(config)`: it writes full import paths. `to_json_best_effort()` drops the module of a function.

Stay with this small set of helpers. A registry of name strings, an inheritance system for configs, or a custom override language only rebuilds what Python imports and functions already do.

## Wrap a part

Move the old callable and arguments into an inner node, then change the fields of the shared node:

```python
inner = ConfigDict({"fn": config.buffer.fn, "args": config.buffer.args})
config.buffer.fn = LoggedBuffer
config.buffer.args = {"inner": inner, "every": 100}
```

`LoggedBuffer` calls `build(inner, ...)` and passes on the runtime values. Do not use `component(config.buffer.fn, **config.buffer.args)` for the inner node: `**` copies the values and breaks the links.

## Traps in `ml_collections`

These cause no error. The run uses the wrong value.

| Code | What happens | Do this |
|---|---|---|
| `config.buffer = component(Other)` | Parts that already hold the old node keep it | `config.buffer.fn = Other` |
| `config.rows = config.num_envs` | Copies the value, no link | `config.get_ref("num_envs")` |
| Assign a number to a linked, computed field | The field no longer follows its source | Change the source |
| `config.buffer.args = {...}` | The new node is not locked, so typos in it pass | Call `lock()` again at the end |
| `config.buffer = None` to switch a part off | Other parts still hold the old node | Switch it off where it is used: `config.run.args.buffer = None` |
| Loop over a `ConfigDict` | The order is alphabetical, not the order of definition | Do not depend on the order |

`required_placeholder` makes `lock()` raise an error while the value is missing, so the two do not work together.

## Check a config

After each change, confirm that the change arrived where it is used, for example `config.run.args.buffer.fn`, not only `config.buffer.fn`. Keep one test that covers every config file:

```python
# test_configs.py
import importlib
import pickle
import pkgutil

import configs
import pytest
from components import check

NAMES = [module.name for module in pkgutil.iter_modules(configs.__path__)]


@pytest.mark.parametrize("name", NAMES)
def test_config_is_valid(name):
    config = importlib.import_module(f"configs.{name}").get_config()
    check(config)
    pickle.dumps(config)
```

`check` finds wrong argument names but not wrong values. Also run the real program for a few steps with small sizes.
