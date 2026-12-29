# Vessel coverage

Vessel `0.0.0` vs `bevy_ecs` 0.20.1 and Flecs 4.2. Cells list the real API. `-` means the library does not ship that capability.

Sources: [bevy_ecs 0.20.1](https://docs.rs/bevy_ecs/0.20.1/bevy_ecs/), [Flecs Queries](https://www.flecs.dev/flecs/Queries.html), [Flecs Systems](https://www.flecs.dev/flecs/Systems.html), [Flecs Relationships](https://www.flecs.dev/flecs/Relationships.html), [Flecs Prefabs](https://www.flecs.dev/flecs/PrefabsManual.html), [Flecs Entities](https://www.flecs.dev/flecs/EntitiesComponents.html).

## Entities and world

| Capability             | Role                                      | Vessel                             | Bevy ECS 0.20.1                             | Flecs 4.2                             |
| ---------------------- | ----------------------------------------- | ---------------------------------- | ------------------------------------------- | ------------------------------------- |
| Empty entity           | Create an entity with no components       | `spawn`                            | `spawn_empty`                               | `ecs_new` / `world.entity()`          |
| Entity with components | Create an entity already holding data     | `spawn_with`                       | `spawn(bundle)`                             | `ecs_insert`                          |
| Spawn at a reserved id | Hand out an id before the entity is alive | `CommandBuffer.spawn`              | `spawn_at` / `spawn_empty_at`               | manual ids                            |
| Batch spawn            | Create many entities of one component set | `spawn_batch`                      | `spawn_batch`                               | `ecs_bulk_init`                       |
| Despawn                | Remove an entity and its components       | `despawn`                          | `despawn`                                   | `ecs_delete`                          |
| Despawn by filter      | Remove every entity that matches a query  | `despawn_all`                      | `despawn_all` / `despawn_all_where`         | `ecs_delete_with`                     |
| Clone entity           | Copy components onto a new entity         | `instantiate`                      | `clone_and_spawn`                           | `ecs_clone`                           |
| Alive check            | Tell a live handle from a stale one       | `is_alive`                         | generation on `Entity`                      | `ecs_is_alive`                        |
| Entity count           | Count living entities                     | `len`                              | `entity_count`                              | world stats                           |
| Clear entities         | Drop entities and keep the world usable   | `clear` keeps resources            | `clear_entities` drops resources            | world reset                           |
| Several worlds         | Keep independent ECS stores               | `new_world`                        | `World::new`                                | `ecs_init`                            |
| Name / lookup          | Find an entity by a unique name           | `set_name` / `get_name` / `lookup` | `Name` component                            | `ecs_set_name` / `ecs_lookup` / paths |
| Disable entity         | Hide an entity from ordinary queries      | `Disabled`                         | `Disabled` / `register_disabling_component` | `ecs_enable` / `Disabled`             |
| Disable one component  | Keep a value and skip it in queries       | -                                  | -                                           | `ecs_enable_id` + `CanToggle`         |
| Inspect one entity     | Print components of a single entity       | `dump` (`-d inspect`)              | `inspect_entity`                            | type / table inspect                  |

## Components

| Capability               | Role                                         | Vessel                                              | Bevy ECS 0.20.1                               | Flecs 4.2                      |
| ------------------------ | -------------------------------------------- | --------------------------------------------------- | --------------------------------------------- | ------------------------------ |
| Add / overwrite          | Attach a component or replace its value      | `add`                                               | `insert`                                      | `ecs_add` / `ecs_set`          |
| Remove                   | Detach a component from an entity            | `remove`                                            | `remove`                                      | `ecs_remove`                   |
| Has                      | Test whether the entity owns the component   | `has`                                               | `contains`                                    | `ecs_has`                      |
| Read / mutate            | Copy a value or edit it in place             | `get` / `get_mut`                                   | `get` / `get_mut`                             | `ecs_get` / `ecs_get_mut`      |
| Table storage            | Pack equal component sets for fast iteration | default                                             | default `StorageType::Table`                  | default tables                 |
| Sparse / non-fragmenting | Keep add/remove cheap for rare components    | `@[Component(storage: .sparse)]`                    | `#[component(storage = "SparseSet")]`         | `Sparse` / `DontFragment`      |
| Tags                     | Mark an entity without storing fields        | empty struct                                        | empty struct                                  | tag ids                        |
| Bundle                   | Attach several components in one step        | `@[Bundle]`                                         | `#[derive(Bundle)]`                           | multi `insert` / `set`         |
| Required components      | Pull in missing companion components         | `require[T, R]`                                     | `#[require]` / `register_required_components` | prefab / `IsA`                 |
| Immutable                | Block in-place mutation of a component       | `@[Immutable]`                                      | `#[component(immutable)]`                     | -                              |
| Runtime component        | Register a component without a V type        | `register_component`                                | `ComponentDescriptor`                         | runtime component entities     |
| Hooks                    | React when a component is added or removed   | `on_add` / `on_insert` / `on_remove` / `on_despawn` | same + `on_discard`                           | `OnAdd` / `OnSet` / `OnRemove` |
| Insert batch             | Write one bundle onto many existing entities | -                                                   | `insert_batch`                                | -                              |

## Resources

| Capability             | Role                                         | Vessel                                                  | Bevy ECS 0.20.1                                     | Flecs 4.2                                |
| ---------------------- | -------------------------------------------- | ------------------------------------------------------- | --------------------------------------------------- | ---------------------------------------- |
| Insert / replace       | Store one global value of a type             | `insert_resource`                                       | `insert_resource`                                   | `ecs_singleton_set`                      |
| Default insert         | Create the resource when it is missing       | `init_resource` / `get_resource_or_insert`              | `init_resource` / `get_resource_or_insert_with`     | `ecs_singleton_ensure`                   |
| Read / mutate / remove | Access or drop the global value              | `get_resource` / `get_resource_mut` / `remove_resource` | `get_resource` / `resource_mut` / `remove_resource` | `ecs_singleton_get` / `_mut` / `_remove` |
| Change flags           | See whether the resource was added or edited | `resource_added` / `resource_changed`                   | `is_resource_added` / `is_resource_changed`         | singleton change ticks                   |
| Resource entity        | Reach the entity that stores the resource    | `resource_entity`                                       | `resource_entity`                                   | singleton entity                         |
| Non-send resource      | Store a value that cannot cross threads      | -                                                       | `insert_non_send`                                   | -                                        |
| Singleton pair         | Store a world-level relationship             | -                                                       | -                                                   | `ecs_singleton_set_pair`                 |

## Queries

| Capability           | Role                                       | Vessel                                 | Bevy ECS 0.20.1               | Flecs 4.2                 |
| -------------------- | ------------------------------------------ | -------------------------------------- | ----------------------------- | ------------------------- |
| With / without       | Keep or skip entities by component         | `with` / `without`                     | `With` / `Without`            | and / `not`               |
| Or                   | Match entities that have either type       | `any_of[A, B]`                         | `Or` / `AnyOf`                | `or`                      |
| Optional             | Read a component that some matches lack    | `rows.get`                             | `Option<&T>`                  | `optional`                |
| Has in match         | Branch on a component inside the loop      | `rows.has`                             | `Has<T>`                      | optional + field          |
| Added / changed      | Visit only recently added or edited values | `with_added` / `with_changed`          | `Added` / `Changed`           | query change detection    |
| Spawned this tick    | Visit entities created on the current tick | -                                      | `Spawned`                     | table add/remove counters |
| Pair filter          | Match a relationship to a specific target  | `with_pair` / `without_pair`           | relationship components       | pair terms / wildcards    |
| Runtime id filter    | Query a component registered at runtime    | `with_component` / `without_component` | `QueryBuilder`                | runtime query terms       |
| Up traversal         | Read a component from self or an ancestor  | `with_up` / `rows.get_up`              | `iter_ancestors` / `related`  | `up` / `cascade`          |
| Cached tables        | Reuse the list of matching archetypes      | query plans                            | `QueryState`                  | cached queries            |
| Iterate              | Walk matching entities and their data      | `each` / `each2` / `each3` / `rows`    | `iter` / `iter_mut`           | `each` / `run`            |
| Parallel iterate     | Split one query across threads             | -                                      | `par_iter` / `par_iter_mut`   | pipeline workers          |
| Contiguous slices    | Process dense column arrays                | `each_slice`                           | `contiguous_iter`             | `ecs_field` arrays        |
| Combinations         | Pair distinct matches of the same query    | -                                      | `iter_combinations`           | -                         |
| Many entities        | Fetch query data for a given entity list   | -                                      | `iter_many` / `get_many`      | -                         |
| Get / single / count | Read one match, demand one match, or count | `query.get` / `single` / `count`       | `get` / `single` / `count`    | query get / count         |
| Sort                 | Order matches by a component value         | `sorted`                               | sorted query iter             | `order_by`                |
| Group                | Bucket matches by a shared id              | -                                      | -                             | `group_by`                |
| Query DSL            | Build a query from a string                | -                                      | -                             | Flecs Query Language      |
| Default skip         | Hide special entities unless asked         | `Disabled`, `Resource`                 | `Disabled` + custom disabling | `Disabled`, `Prefab`      |

Change filters: Vessel uses the world tick from `advance`. Bevy uses last system run. Flecs uses table counters.

## Commands and iteration safety

| Capability        | Role                                        | Vessel                            | Bevy ECS 0.20.1        | Flecs 4.2              |
| ----------------- | ------------------------------------------- | --------------------------------- | ---------------------- | ---------------------- |
| Deferred queue    | Record world edits for later apply          | `commands()`                      | `Commands`             | deferred / stages      |
| Spawn / despawn   | Create or delete entities after the walk    | `CommandBuffer.spawn` / `despawn` | `spawn` / `despawn`    | deferred delete / new  |
| Add / remove      | Attach or detach components after the walk  | `CommandBuffer.add` / `remove`    | `insert` / `remove`    | deferred add / remove  |
| Set parent        | Reparent after the walk                     | `CommandBuffer.set_parent`        | `ChildOf` insert       | deferred `ChildOf`     |
| Insert resource   | Queue a global value from a system          | -                                 | `insert_resource`      | deferred singleton set |
| Spawn with bundle | Queue an entity that already has components | -                                 | `spawn(bundle)`        | deferred insert        |
| Apply             | Write the queued edits into the world       | `flush`                           | `ApplyDeferred`        | `merge` / sync point   |
| Parallel queues   | Collect commands from worker threads        | -                                 | `ParallelCommands`     | stages                 |
| Guard in `each`   | Stop table mutation while iterating         | panic on structural change        | systems use `Commands` | readonly / deferred    |

## Systems and schedules

| Capability        | Role                                    | Vessel                        | Bevy ECS 0.20.1                  | Flecs 4.2                    |
| ----------------- | --------------------------------------- | ----------------------------- | -------------------------------- | ---------------------------- |
| System            | Run a function against the world        | `Schedule.add`                | `add_systems`                    | `ecs_system`                 |
| Phases            | Split startup work from the frame loop  | `startup` / `update` / custom | `Startup` / `Update` / labels    | `EcsOnUpdate` / pipeline     |
| Order             | Run physics before render               | `before` / `after` / `chain`  | `before` / `after` / `chain`     | `depends_on` / phases        |
| Sets              | Enable or order a group of systems      | `in_set`                      | `SystemSet` / `configure_sets`   | modules / queries on systems |
| Run condition     | Skip a system unless a check passes     | `run_if`                      | `run_if`                         | pipeline match               |
| Disable           | Pause a system or a whole set           | `disable` / `disable_set`     | schedule rebuild / conditions    | `ecs_enable(system)`         |
| Local state       | Keep a value between runs of one system | `add_local`                   | `Local`                          | system ctx                   |
| Interval          | Run a system on a timer                 | `every`                       | time resources + `run_if`        | `ecs_set_interval` / rate    |
| Run phase         | Execute the registered systems          | `run` / `run_system`          | `Schedule::run` / `run_schedule` | `ecs_progress`               |
| Parallel executor | Run independent systems together        | -                             | default parallel executor        | multithreaded pipeline       |
| Plugin            | Register resources, hooks and systems   | `Schedule.install`            | `Plugin` on `App`                | `Module`                     |
| App runner        | Own the main loop                       | -                             | `App`                            | `progress` loop              |

## Messages, observers, change detection

| Capability            | Role                                       | Vessel                            | Bevy ECS 0.20.1                                            | Flecs 4.2                      |
| --------------------- | ------------------------------------------ | --------------------------------- | ---------------------------------------------------------- | ------------------------------ |
| Message queue         | Pass events from one system to another     | `send` / `messages`               | `write_message` / `MessageReader`                          | user events                    |
| Immediate observer    | React as soon as an event is sent          | `observe`                         | `add_observer` / `trigger`                                 | observers                      |
| Entity-targeted event | Deliver an event to one entity             | -                                 | `EntityEvent`                                              | observer source entity         |
| Lifecycle observers   | React to add, insert, remove, despawn      | component hooks                   | `On<Add<T>>` / `Insert` / `Discard` / `Remove` / `Despawn` | `OnAdd` / `OnSet` / `OnRemove` |
| Query observers       | Fire only when the event matches a query   | -                                 | observer systems                                           | observers are queries          |
| Removed list          | Collect entities that lost a component     | `removed[T]`                      | `RemovedComponents` / `World::removed`                     | -                              |
| Column summary        | Skip work when a whole column is unchanged | `column_added` / `column_changed` | change ticks                                               | table counters                 |
| Advance tick          | Start the next change and message window   | `advance`                         | `increment_change_tick`                                    | `progress`                     |

## Relationships, hierarchy, prefabs

| Capability                  | Role                                       | Vessel                            | Bevy ECS 0.20.1                             | Flecs 4.2                        |
| --------------------------- | ------------------------------------------ | --------------------------------- | ------------------------------------------- | -------------------------------- |
| Relationship                | Link one entity to another                 | `add_pair`                        | `Relationship`                              | pair `(Rel, Target)`             |
| Reverse index               | List entities that point at a target       | `sources` / `targets`             | `RelationshipTarget`                        | target index                     |
| Several targets of one type | Store many links of the same kind          | `add_pair`                        | one `Relationship` target                   | pairs, unless `Exclusive`        |
| Exclusive parent            | Give a child exactly one parent            | `ChildOf` + `set_parent`          | `ChildOf`                                   | `ChildOf` (`Exclusive`)          |
| Children list               | Read the children of a parent              | `children` / `Children`           | `Children`                                  | children query                   |
| Cycle check                 | Reject a parent loop                       | `set_parent`                      | relationship hooks                          | hierarchy rules                  |
| Recursive despawn           | Delete a whole subtree                     | `despawn`                         | `despawn`                                   | `ChildOf` delete children        |
| Ancestors / descendants     | Walk up or down the tree                   | `parent` / `children` / `with_up` | `iter_ancestors` / `iter_descendants`       | `up` / cascade                   |
| Spawn related               | Create children already linked to a parent | -                                 | `related!` / `children!` / `RelatedSpawner` | instantiate children             |
| Prefab tag                  | Mark a template entity                     | `Prefab`                          | custom disabling `Prefab`                   | `Prefab` skipped by queries      |
| Instantiate                 | Build an instance from a template          | `instantiate` copies              | scenes / templates                          | `IsA` instantiate                |
| Live inheritance            | Read a component from the prefab base      | -                                 | -                                           | `IsA` + `OnInstantiate(Inherit)` |
| Override inherited value    | Give an instance its own copy of a field   | copy is independent               | -                                           | prefab override / auto override  |
| Prefab variants             | Build a prefab from another prefab         | -                                 | -                                           | prefab `IsA` prefab              |

## Tools

| Capability      | Role                                  | Vessel                                 | Bevy ECS 0.20.1       | Flecs 4.2     |
| --------------- | ------------------------------------- | -------------------------------------- | --------------------- | ------------- |
| World stats     | Count entities, tables and archetypes | `stats` / `table_stats` (`-d inspect`) | archetypes / storages | Stats addon   |
| Query stats     | Count matches and touched tables      | `query.stats`                          | query state           | query stats   |
| Text dump       | Print a snapshot of the world         | `dump`                                 | `inspect_entity`      | Explorer      |
| Entity doc      | Attach a description to an entity     | `set_doc` / `get_doc`                  | -                     | Doc addon     |
| Reflection      | Inspect component fields by type      | -                                      | `bevy_reflect`        | Meta          |
| Serialize world | Save or load entities and scenes      | -                                      | reflect / scenes      | JSON / Script |
| REST            | Query the world over HTTP             | -                                      | -                     | REST addon    |
| Query language  | Write queries as text                 | -                                      | -                     | Query DSL     |

## Gaps

| Missing in Vessel                            | Role                                    | Present in           |
| -------------------------------------------- | --------------------------------------- | -------------------- |
| Parallel query / system executor             | Use several CPU cores                   | Bevy, Flecs          |
| `par_iter`, `iter_combinations`, `iter_many` | Extra query iteration modes             | Bevy                 |
| `Commands.insert_resource` / spawn bundle    | Richer deferred edits                   | Bevy, Flecs deferred |
| Entity-targeted events                       | Send an event to one entity             | Bevy `EntityEvent`   |
| Query observers                              | Filter reactive callbacks               | Bevy, Flecs          |
| Live `IsA` inheritance                       | Share prefab data without copying       | Flecs                |
| Query DSL, `group_by`, wildcards             | Richer query language                   | Flecs                |
| Component toggle                             | Disable a component without removing it | Flecs `CanToggle`    |
| Reflection, serialization, REST              | Editor and tooling surface              | Bevy, Flecs          |
