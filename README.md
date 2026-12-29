# Vessel

ECS library for V

- [How It Works](#how-it-works)
- [Coverage](#coverage)
- [Usage](#usage)
- [Getting Started](#getting-started)
- [Compile from source](#compile-from-source)
- [V Version](#v-version)
- [License](#license)
- [Contact Us](#contact-us)

## How It Works

The game imports `asyncbtd.vessel` and keeps game state in a `World`. Each entity is a handle. Components are structs attached to entities. Resources are global values stored on hidden entities marked with `Resource`.

Components live in tables by default: entities with the same component set share an archetype, and queries walk those tables. A component marked `@[vessel.Component(storage: .sparse)]` is stored in a sparse set, which suits values that are added and removed often.

Queries skip entities tagged `Disabled` and resource entities unless the query asks for those tags. `each`, `each2` and `each3` iterate one to three components and give a mutable reference only to the first. `rows` iterates any combination and writes through `get_mut`. Structural changes such as `spawn`, `despawn`, `add` and `remove` are forbidden inside a query callback or a component hook. Record those changes with `commands()` and apply them with `flush`.

`Schedule` stores named systems in phases such as `startup` and `update`. The host calls `run`. After each system the schedule flushes that system's `CommandBuffer`. `advance` starts the next change tick and rotates the message queues used by `with_added`, `with_changed`, `messages` and `removed`.

## Coverage

Feature coverage against Bevy ECS 0.20.1 and Flecs 4.2 is listed in [COVERAGE.md](COVERAGE.md).

## Usage

```v
import asyncbtd.vessel

struct Position {
mut:
	x f32
	y f32
}

struct Velocity {
	dx f32
	dy f32
}

struct Health {
mut:
	hp int
}

@[vessel.Component(storage: .sparse)]
struct Poison {
	damage int
}

struct Player {}

struct Frame {
mut:
	number int
}

fn main() {
	mut w := vessel.new_world()
	w.insert_resource(Frame{})

	hero := w.spawn()
	w.add(hero, Player{})!
	w.add(hero, Position{})!
	w.add(hero, Velocity{ dx: 1, dy: 0.5 })!
	w.add(hero, Health{ hp: 100 })!

	for i in 0 .. 3 {
		slime := w.spawn()
		w.add(slime, Position{ x: f32(i * 10) })!
		w.add(slime, Health{ hp: 10 + i * 10 })!
		w.add(slime, Poison{ damage: 10 })!
	}

	for _ in 0 .. 3 {
		advance_frame(mut w)
		move(mut w)
		apply_poison(mut w)
		bury_dead(mut w)
		report(mut w)
	}

	position := w.get[Position](hero) or { return }
	println('hero finished at (${position.x}, ${position.y})')
}

fn advance_frame(mut w vessel.World) {
	if mut frame := w.get_resource_mut[Frame]() {
		frame.number++
	}
}

fn move(mut w vessel.World) {
	w.query().each2[Position, Velocity](fn (e vessel.Entity, mut p Position, v &Velocity) {
		p.x += v.dx
		p.y += v.dy
	})
}

fn apply_poison(mut w vessel.World) {
	w.query().each2[Health, Poison](fn (e vessel.Entity, mut h Health, poison &Poison) {
		h.hp -= poison.damage
	})
}

fn bury_dead(mut w vessel.World) {
	mut cmd := w.commands()
	w.query().each[Health](fn [mut cmd] (e vessel.Entity, mut h Health) {
		if h.hp <= 0 {
			cmd.despawn(e)
		}
	})
	cmd.flush()
}

fn report(mut w vessel.World) {
	frame := w.get_resource[Frame]() or { return }
	slimes := w.query().with[Health]().without[Player]().count()
	println('frame ${frame.number}: ${w.len()} entities, ${slimes} slimes')
}
```

- `new_world` creates an empty world. `spawn`, `spawn_with` and `spawn_batch` create entities. `despawn` removes an entity and its descendants.
- `add` attaches a component or a `@[vessel.Bundle]` of embedded components. `require[T, R]` adds `R` with a default value when `T` is attached.
- `query().with[T]()`, `without[T]()`, `any_of[A, B]()`, `with_added[T]()` and `with_changed[T]()` filter entities. `rows` iterates the match. `each_slice` walks contiguous table columns.
- `commands()` records `spawn`, `despawn`, `add`, `remove` and `set_parent` for later `flush`. `Schedule` flushes after every system.
- `insert_resource`, `get_resource` and `get_resource_mut` store global values. `advance` starts the next change tick.
- `send` queues a message and notifies `observe` callbacks immediately. `messages` returns values from the current and previous tick.
- `set_parent`, `children` and `instantiate` build a scene tree. `add_pair` stores a relationship from one entity to another.
- `new_schedule` and `add` register systems. `before`, `after`, `chain`, `in_set`, `run_if` and `every` control order and when a system runs. The host calls `run`.
- `stats`, `table_stats`, `dump`, `set_doc` and `get_doc` compile only with `-d inspect`.

## Getting Started

### 1. Install this module

```bash
v install asyncbtd.vessel
```

The game `v.mod` lists the dependency, and sources import `asyncbtd.vessel`.

### 2. Create a world

Create a `World` with `new_world`, spawn entities, attach components and run queries from the game loop. Call `advance` once per frame when the game uses change filters, messages or `removed`.

### 3. Build and run

From the game directory:

```bash
v run .
```

`add` fails when the entity is not alive. A query callback panics if it tries to spawn, despawn, add or remove instead of recording the change on a `CommandBuffer`.

## Compile from source

```bash
git clone https://github.com/asyncbtd/vessel.git
cd vessel
v test src
```

The module sources live in `src/`. A game imports `asyncbtd.vessel` after `v install`, or points `-path` at a checkout of this repository.

## V Version

This module is developed against V 0.5.3 (c53fad0).

## License

See [Apache License, Version 2.0](https://github.com/asyncbtd/vessel/blob/develop/LICENSE).

## Contact Us

Issues and questions: [GitHub Issues](https://github.com/asyncbtd/vessel/issues).
