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

import time
import vessel

// run_component_benches measures add, remove, get and component hooks.
pub fn run_component_benches(mut ctx Ctx, filter string) []Result {
	mut results := []Result{}
	if wanted(filter, 'add_table') {
		results << bench_add_table(mut ctx)
	}
	if wanted(filter, 'add_sparse') {
		results << bench_add_sparse(mut ctx)
	}
	if wanted(filter, 'add_bundle') {
		results << bench_add_bundle(mut ctx)
	}
	if wanted(filter, 'remove_table') {
		results << bench_remove_table(mut ctx)
	}
	if wanted(filter, 'remove_sparse') {
		results << bench_remove_sparse(mut ctx)
	}
	if wanted(filter, 'has') {
		results << bench_has(mut ctx)
	}
	if wanted(filter, 'get_mut') {
		results << bench_get_mut(mut ctx)
	}
	if wanted(filter, 'get') {
		results << bench_get(mut ctx)
	}
	if wanted(filter, 'require') {
		results << bench_require(mut ctx)
	}
	if wanted(filter, 'hook_add') {
		results << bench_hook_add(mut ctx)
	}
	if wanted(filter, 'runtime_component') {
		results << bench_runtime_component(mut ctx)
	}
	return results
}

fn bench_add_table(mut ctx Ctx) Result {
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut world := vessel.new_world()
		entities := spawn_positions(mut world, ctx.entities)
		mut watch := time.new_stopwatch()
		for entity in entities {
			world.add(entity, Velocity{ dx: 1, dy: 0 }) or { panic(err) }
			ctx.sink++
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'add_table', ctx.entities, mut samples)
}

fn bench_add_sparse(mut ctx Ctx) Result {
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut world := vessel.new_world()
		entities := spawn_positions(mut world, ctx.entities)
		mut watch := time.new_stopwatch()
		for entity in entities {
			world.add(entity, Poison{ damage: 1 }) or { panic(err) }
			ctx.sink++
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'add_sparse', ctx.entities, mut samples)
}

fn bench_add_bundle(mut ctx Ctx) Result {
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut world := vessel.new_world()
		mut entities := []vessel.Entity{cap: ctx.entities}
		for _ in 0 .. ctx.entities {
			entities << world.spawn()
		}
		mut watch := time.new_stopwatch()
		for i, entity in entities {
			world.add(entity, Body{
				Position: Position{
					x: f32(i)
				}
				Velocity: Velocity{
					dx: 1
					dy: 1
				}
			}) or { panic(err) }
			ctx.sink++
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'add_bundle', ctx.entities, mut samples)
}

fn bench_remove_table(mut ctx Ctx) Result {
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut world := vessel.new_world()
		entities := spawn_bodies(mut world, ctx.entities)
		mut watch := time.new_stopwatch()
		for entity in entities {
			if world.remove[Velocity](entity) {
				ctx.sink++
			}
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'remove_table', ctx.entities, mut samples)
}

fn bench_remove_sparse(mut ctx Ctx) Result {
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut world := vessel.new_world()
		entities := spawn_positions(mut world, ctx.entities)
		for entity in entities {
			world.add(entity, Poison{ damage: 1 }) or { panic(err) }
		}
		mut watch := time.new_stopwatch()
		for entity in entities {
			if world.remove[Poison](entity) {
				ctx.sink++
			}
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'remove_sparse', ctx.entities, mut samples)
}

fn bench_has(mut ctx Ctx) Result {
	mut world := vessel.new_world()
	entities := spawn_bodies(mut world, ctx.entities)
	ops := ctx.entities * ctx.query_iters
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut watch := time.new_stopwatch()
		for _ in 0 .. ctx.query_iters {
			for entity in entities {
				if world.has[Position](entity) {
					ctx.sink++
				}
			}
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'has', ops, mut samples)
}

fn bench_get(mut ctx Ctx) Result {
	mut world := vessel.new_world()
	entities := spawn_bodies(mut world, ctx.entities)
	ops := ctx.entities * ctx.query_iters
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut watch := time.new_stopwatch()
		for _ in 0 .. ctx.query_iters {
			for entity in entities {
				position := world.get[Position](entity) or { Position{} }
				ctx.sink += i64(position.x)
			}
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'get', ops, mut samples)
}

fn bench_get_mut(mut ctx Ctx) Result {
	mut world := vessel.new_world()
	entities := spawn_bodies(mut world, ctx.entities)
	ops := ctx.entities * ctx.query_iters
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut watch := time.new_stopwatch()
		for _ in 0 .. ctx.query_iters {
			for entity in entities {
				mut position := world.get_mut[Position](entity) or { continue }
				position.x += 1
				ctx.sink += i64(position.x)
			}
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'get_mut', ops, mut samples)
}

fn bench_require(mut ctx Ctx) Result {
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut world := vessel.new_world()
		world.require[Sprite, Transform]()
		entities := spawn_positions(mut world, ctx.entities)
		mut watch := time.new_stopwatch()
		for i, entity in entities {
			world.add(entity, Sprite{ id: i }) or { panic(err) }
			ctx.sink++
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'require', ctx.entities, mut samples)
}

fn bench_hook_add(mut ctx Ctx) Result {
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut world := vessel.new_world()
		world.on_add[Velocity](fn [mut ctx] (mut w vessel.World, e vessel.Entity, v &Velocity) {
			ctx.sink += i64(v.dx) + i64(e.index)
			_ = w
		})
		entities := spawn_positions(mut world, ctx.entities)
		mut watch := time.new_stopwatch()
		for entity in entities {
			world.add(entity, Velocity{ dx: 1, dy: 0 }) or { panic(err) }
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'hook_add', ctx.entities, mut samples)
}

fn bench_runtime_component(mut ctx Ctx) Result {
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut world := vessel.new_world()
		id := world.register_component('Mass', int(sizeof(Mass))) or { panic(err) }
		entities := spawn_positions(mut world, ctx.entities)
		mut watch := time.new_stopwatch()
		for entity in entities {
			mass := Mass{
				value: 1
			}
			world.add_component(entity, id, voidptr(&mass)) or { panic(err) }
			ctx.sink++
		}
		ctx.sink += i64(world.query().with_component(id).count())
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'runtime_component', ctx.entities, mut samples)
}
