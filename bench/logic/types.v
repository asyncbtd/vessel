// Copyright 2026 Timofey Brukhanchik
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

module logic

import vessel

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

struct Tag0 {}

struct Tag1 {}

struct Tag2 {}

struct Tag3 {}

struct Sprite {
	id int
}

struct Transform {
mut:
	x int
	y int
}

struct Mass {
	value int
}

struct Damage {
	amount int
}

struct Tick {
mut:
	n int
}

struct Likes {
	weight int
}

@[vessel.Bundle]
struct Body {
	Position
	Velocity
}

fn wanted(filter string, name string) bool {
	return filter == '' || name.contains(filter)
}

fn spawn_positions(mut world vessel.World, n int) []vessel.Entity {
	mut entities := []vessel.Entity{cap: n}
	for i in 0 .. n {
		entities << world.spawn_with(Position{ x: f32(i) })
	}
	return entities
}

fn spawn_bodies(mut world vessel.World, n int) []vessel.Entity {
	mut entities := []vessel.Entity{cap: n}
	for i in 0 .. n {
		entities << world.spawn_with(Body{
			Position: Position{
				x: f32(i)
			}
			Velocity: Velocity{
				dx: 1
				dy: 0.5
			}
		})
	}
	return entities
}

fn spawn_mixed(mut world vessel.World, n int) []vessel.Entity {
	mut entities := []vessel.Entity{cap: n}
	for i in 0 .. n {
		entity := world.spawn_with(Body{
			Position: Position{
				x: f32(i)
			}
			Velocity: Velocity{
				dx: 1
				dy: 0.5
			}
		})
		world.add(entity, Health{ hp: 100 }) or { panic(err) }
		if i % 2 == 0 {
			world.add(entity, Poison{ damage: 1 }) or { panic(err) }
		}
		if i % 4 == 0 {
			world.add(entity, Player{}) or { panic(err) }
		}
		entities << entity
	}
	return entities
}

fn spawn_fragmented(mut world vessel.World, n int) []vessel.Entity {
	mut entities := []vessel.Entity{cap: n}
	for i in 0 .. n {
		entity := world.spawn_with(Body{
			Position: Position{
				x: f32(i)
			}
			Velocity: Velocity{
				dx: 1
				dy: 0.5
			}
		})
		if i & 1 != 0 {
			world.add(entity, Tag0{}) or { panic(err) }
		}
		if i & 2 != 0 {
			world.add(entity, Tag1{}) or { panic(err) }
		}
		if i & 4 != 0 {
			world.add(entity, Tag2{}) or { panic(err) }
		}
		if i & 8 != 0 {
			world.add(entity, Tag3{}) or { panic(err) }
		}
		entities << entity
	}
	return entities
}
