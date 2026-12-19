---
name: python-config-as-program
description: "Design pattern for Python programs where one config file defines the whole program: which functions and classes to use, their arguments, and how they connect. Use when creating, extending or reviewing a project whose config files hold callables together with their arguments; when adding a component or a config variant; and when designing a program in any domain where a part can have several implementations, such as a simulation, a data pipeline, an LLM agent, a game or a device controller. Also use when a config override has no effect, or when if/else branches on a name string choose the implementation. Not for plain settings, such as ports, paths or secrets, or for small scripts."
---

# Config as Program

One Python file defines a run. It names every part of the program (a callable) and the arguments of that part. Two pieces of code use it:

- The **launcher** loads the config and starts the main loop. It is the same for every config and knows nothing about the specific parts.
- The **main loop** builds the parts and runs them. The config chooses it, like any other part.

This fits a program in any domain if a part can have several implementations while the main steps stay the same: a simulation, a data pipeline, an LLM agent, a game or a device controller.

```
config file ── parts: callable + arguments ──► launcher ──► main loop ──► run
   ▲                                                           ▲
   └─ variant: base config + a few changes                     └─ runtime values (workdir, shapes)
```

**Main rule:** the config *chooses and connects* logic. It does not *contain* logic. Computation stays in normal functions that a test can call without a config.

| Put it in | What |
|---|---|
| Config | Which parts, their arguments, how they connect, which main loop runs |
| Modules | All computation: losses, schedules, buffers, loops |
| Main loop | Values known only at run time: shapes read from the data, open handles, parameters |
| Command line | Config name, output folder, checkpoint to resume. Nothing that changes the result |

## Settle the design first

For a new program or a redesign, agree on the design with the user before you write code. These choices shape every later file, so they are expensive to change. For a small change, such as one new component or variant, follow the existing design and skip this section.

1. **Analyze.** Read the code, or the request if there is no code yet. If the purpose of the program is not clear enough for a sketch, ask about that first.
2. **Sketch.** Show the user a short draft: the swappable parts, what they share, the main steps of a run, and one example config with one variant. Use the real parts of the program, not general terms. Mark what you assumed.
3. **Ask about what is still open.** Use the points below as a checklist, not as a form. Skip the points that do not apply. Decide a point yourself if the code or the request answers it, and show the decision in the sketch. Ask about the rest, and add questions that this program raises. Refer to the sketch, and give a recommended answer with its reason.
4. **Repeat.** Update the sketch after each round of answers. If a question depends on another open question, keep it for the next round.
5. **Confirm.** Choose the library yourself (see "Which library"). Show the final sketch, with the library and the reason for it. Write code after the user confirms it.

The last column shows where the answer usually comes from. It can be different for your program: the user may know of a shared device that the code does not show.

| Point | Why it matters | Answer from |
|---|---|---|
| Which parts will change between runs? | Only these become components. The rest stays normal code | User |
| For existing code: replace its config format or registry, or keep it? | If the user only adds parts to a design that works, keeping it is often better | User |
| What will the user do most: try new logic, or change numbers? | If only numbers change, a dataclass or a TOML file is enough, and this pattern is too much | User |
| Must old saved configs still load? Which code reads them? | A saved callable is only an import path, which breaks when the code moves | User |
| What does the main loop need from each role, and which parts are optional? | This is the contract for every new part | Code |
| Is there one main loop or several? Where do long loops need hooks? | Decides what `config.run` can be | Code |
| Which values and which objects do several parts share? | Shared values must be linked. Many shared objects can change the choice of library | Code |
| Do parts run in separate processes? | Then components must be picklable | Code |

## The pattern

The examples use `ml_collections`.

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

The main loop is a normal function, here `train`. `config.run` in the base config holds it and its arguments, and the launcher calls it with `build(config.run, workdir=workdir)`. To use a different main loop, change `config.run`, not the launcher.

The main loop receives the other parts as unbuilt nodes. It builds each one and passes the runtime values explicitly in that `build` call:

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

## Which library

| The program | Use |
|---|---|
| Has many linked values, builds its parts step by step, or runs parts in separate processes | `ml_collections` with the helpers above |
| Runs in one process, and many parts share the same objects | Fiddle, in place of the helpers |

Another library or a small implementation of your own is also possible, if it fits the program better. It must be able to link one value to several fields and to reject unknown field names.

Fiddle keeps a callable and its arguments in one node, and one call builds all nested nodes:

```python
import fiddle as fdl

buffer = fdl.Config(Buffer, size=1000)
config = fdl.Config(
    App,
    collector=fdl.Config(Collector, buffer=buffer),
    trainer=fdl.Config(Trainer, buffer=buffer),
)
app = fdl.build(config)  # collector and trainer hold the same Buffer object
```

It differs from the helpers in these points:

- **Shared objects:** a node used in two places gives one object for each `fdl.build` call. For two separate objects, use `copy.copy(buffer)` in one place.
- **Swapping a callable:** use `fdl.update_callable(buffer, OtherBuffer)`. It changes the node itself, so every part that uses the node follows. It raises an error if the new callable does not accept the old arguments.
- **Wrong argument names** raise an error in the config, so `check` is not needed.
- **Linked values:** `rows = num_envs * 2` copies the number. To link it, make both values nodes that hold a function.
- **Values known only at run time:** use `fdl.Partial`. It builds a callable that takes the missing arguments later.
- **Saving a config:** `str(config)` drops the module of a callable. Use `dump_json` from `fiddle.experimental.serialization`, which keeps it.

## Rules

- **Define a shared part or value once, then link it.** A change in one place must reach every part that uses it. In `ml_collections`, pass the component node itself, or use `get_ref` for a single value. Arithmetic on a reference stays linked: `get_ref("num_envs") * 4`.
- **Build a shared object once.** A link shares the description, not the built object: two `build` calls on one node make two objects. If several parts need the same object, such as a device driver or a database connection, the main loop builds it and passes it on: `gpio = build(gpio)`, then `build(valve, gpio=gpio)` and `build(pump, gpio=gpio)`.
- **Change a component through its fields** (`config.buffer.fn = ...`), not by assigning a new component to `config.buffer`. See the first trap below.
- **When you swap a callable, replace its `args` too,** unless the new callable takes the same ones.
- **State what each role must provide,** in a `Protocol` or in the docstring of the main loop: the runtime arguments that a part receives at `build`, the methods that the loop calls, and which of them are optional. Without this contract, the author of a new buffer must read the whole loop.
- **Give no default to an argument that changes the result.** Make it keyword-only and required. Then every config states its choice, and the saved config shows it. A default value in a function signature does not appear in the saved config.
- **Use `None` only for "this part is switched off".** Do not use it for a value that the main loop fills in later, because such a field looks like a setting but is not one. Pass the value at `build`. If the config also sets it, Python raises an error about the duplicate argument.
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
- **Save the config with each run,** plus the git commit, because the config names functions but does not hold their code. The saved text must show the full import path of each callable.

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

To save a config, use `str(config)`: it writes full import paths. `to_json_best_effort()` drops the module of a function.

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
