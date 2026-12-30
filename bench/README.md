# Vessel bench

Release-to-release performance checks for the public ECS API. Each scenario runs on a fixed world size, keeps the median of several samples, and prints a table that can be compared with a previous CSV baseline.

Inspect helpers such as `stats`, `dump` and `set_doc` are omitted: they compile only with `-d inspect`.

- [Run](#run)
- [Filters](#filters)
  - [World](#world)
  - [Components](#components)
  - [Queries](#queries)
  - [Commands](#commands)
  - [Resources](#resources)
  - [Events](#events)
  - [Hierarchy](#hierarchy)
  - [Schedule](#schedule)

## Run

From the repository root:

```bash
v -prod run bench
v -prod run bench -- --sizes 500k,1m
v -prod run bench -- --filter query --sizes 1m
v -prod run bench -- --quick
```

Use `-prod`. Debug builds are too noisy for release comparison.

| Flag                              | Meaning                                                         |
| --------------------------------- | --------------------------------------------------------------- |
| `--sizes 10k,100k,250k,500k,1m`   | Run only the listed world sizes. Default is all five.           |
| `--filter NAME`                   | Keep scenarios whose name contains `NAME`.                      |
| `--quick`                         | Fewer samples. Without `--sizes`, runs only `10k`.              |
| `--csv [FILE]`                    | Write a CSV report. Default path is `baseline.csv`.             |
| `--compare FILE`                  | Re-run and print the delta against a CSV baseline.              |
| `-h`, `--help`                    | Show the same usage summary.                                    |

Compare two revisions:

```bash
v -prod run bench -- --csv baseline.csv
# change the library, or check out another tag
v -prod run bench -- --compare baseline.csv
```

The CSV keeps one row per scenario and world size. Columns are `name`, `entities`, `operations`, `median_ms`, `median_ns`, `operations_per_second` and `milliseconds_per_operation`. Time is in milliseconds, except `median_ns` which stays in nanoseconds for exact compare. Throughput is operations per second. `--compare` reads `median_ns`.

A positive delta means the current run is slower. Compare the same `--sizes` and the same V `-prod` build.

On large worlds the query loops run fewer iterations so one sample still does a bounded amount of work. Spawn, add, despawn and similar structural benches still touch every entity. `instantiate` creates at most `10000` copies of the prefab.

## Filters

`--filter NAME` keeps every scenario whose name contains `NAME`. An empty filter runs the whole suite. A group prefix such as `query` or `commands` runs that family. An exact name such as `query_each2` runs one scenario.

Useful group prefixes:

| Prefix      | Matches                                                                                 |
| ----------- | --------------------------------------------------------------------------------------- |
| `spawn`     | `spawn_*`, and also `despawn*` / `commands_despawn` because they contain `spawn`        |
| `despawn`   | `despawn`, `despawn_all`, `despawn_tree`, `commands_despawn`                            |
| `query`     | every `query_*` scenario, including `query_pair` and `query_up`                         |
| `commands`  | deferred command benches                                                                |
| `resource`  | resource benches                                                                        |
| `event`     | message, observer, removed and column benches                                           |
| `schedule`  | `schedule_run` and `schedule_local`                                                     |

### World

| Filter         | What it measures                                      |
| -------------- | ----------------------------------------------------- |
| `spawn_empty`  | Create empty entities with `spawn`                    |
| `spawn_with`   | Create entities that already hold a `Body` bundle     |
| `spawn_batch`  | Create the same entities through `spawn_batch`        |
| `despawn`      | Remove entities one by one                            |
| `despawn_all`  | Remove every match of a query                         |
| `clear`        | Drop all entities and keep the world usable           |
| `is_alive`     | Check live handles and read `len`                     |
| `name_lookup`  | Resolve named entities with `lookup`                  |

### Components

| Filter               | What it measures                                           |
| -------------------- | ---------------------------------------------------------- |
| `add_table`          | Attach table `Velocity` and move the entity to a new table |
| `add_sparse`         | Attach sparse `Poison`                                     |
| `add_bundle`         | Attach a `Body` bundle to empty entities                   |
| `remove_table`       | Detach table `Velocity`                                    |
| `remove_sparse`      | Detach sparse `Poison`                                     |
| `has`                | Test component presence                                    |
| `get`                | Copy `Position` by entity                                  |
| `get_mut`            | Mutate `Position` by entity                                |
| `require`            | Attach `Sprite` and pull in required `Transform`           |
| `hook_add`           | Attach `Velocity` with an `on_add` hook                    |
| `runtime_component`  | Register a runtime component, add it, query by id          |

### Queries

| Filter              | What it measures                                              |
| ------------------- | ------------------------------------------------------------- |
| `query_each`        | Iterate `Position` with `each`                                |
| `query_each2`       | Apply `Velocity` to `Position` with `each2`                   |
| `query_each3`       | Iterate `Position`, `Velocity` and `Health` with `each3`      |
| `query_each_slice`  | Walk dense `Position` columns with `each_slice`               |
| `query_rows`        | Walk matches with `rows`, `get_mut` and `get`                 |
| `query_sparse`      | Iterate mixed table `Health` and sparse `Poison`              |
| `query_fragmented`  | Iterate `Position` and `Velocity` across 16 archetypes        |
| `query_filter`      | Iterate `Health` with `without[Player]`                       |
| `query_any_of`      | Iterate entities that have `Player` or `Poison`               |
| `query_count`       | Count filtered matches                                        |
| `query_entities`    | Collect a snapshot of matching entities                       |
| `query_changed`     | Mutate `Position`, then visit `with_changed`                  |
| `query_added`       | Add `Velocity`, then visit `with_added`                       |
| `query_sorted`      | Sort matches by `Position.x`                                  |
| `query_disabled`    | Iterate while half the entities are `Disabled`                |
| `query_pair`        | Iterate entities with a `Likes` pair to one target            |
| `query_up`          | Read parent `Position` through `with_up[ChildOf, Position]`   |

### Commands

| Filter                 | What it measures                                      |
| ---------------------- | ----------------------------------------------------- |
| `commands_flush`       | Queue `spawn` plus `Body` and apply with `flush`      |
| `commands_despawn`     | Queue despawn of every entity and flush               |
| `commands_add_remove`  | Queue `Velocity` add, flush, then queue remove        |
| `commands_set_parent`  | Queue `set_parent` for every child and flush          |

### Resources

| Filter            | What it measures                                      |
| ----------------- | ----------------------------------------------------- |
| `resource_get`    | Read a resource and check `has_resource`              |
| `resource_mut`    | Mutate a resource through `get_resource_mut`          |
| `resource_insert` | Replace a resource and read the change flag           |

### Events

| Filter          | What it measures                                           |
| --------------- | ---------------------------------------------------------- |
| `event_send`    | Queue messages and read them back with `messages`          |
| `event_observe` | Send messages to an immediate observer                     |
| `event_removed` | Remove `Velocity` and read the `removed` list              |
| `event_column`  | Mutate `Position` and read `column_changed`                |
| `advance`       | Start the next change tick                                 |

### Hierarchy

| Filter         | What it measures                                           |
| -------------- | ---------------------------------------------------------- |
| `set_parent`   | Parent every entity to one root                            |
| `children`     | Read the children list of that root                        |
| `parent`       | Read `ChildOf` for every child                             |
| `add_pair`     | Attach a `Likes` pair to one target                        |
| `sources`      | List entities that point at the target                     |
| `instantiate`  | Copy a prefab with one child                               |
| `despawn_tree` | Despawn a root and its children                            |

### Schedule

| Filter           | What it measures                                           |
| ---------------- | ---------------------------------------------------------- |
| `frame`          | One tick: `advance`, move, poison, filtered count          |
| `schedule_run`   | Run a single movement system                               |
| `schedule_local` | Run a system that keeps local state                        |
