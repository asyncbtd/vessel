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

// run_world_benches measures spawn, despawn, clear, liveness and name lookup.
pub fn run_world_benches(mut ctx Ctx, filter string) []Result {
	mut results := []Result{}
	if wanted(filter, 'spawn_empty') {
		results << bench_spawn_empty(mut ctx)
	}
	if wanted(filter, 'spawn_with') {
		results << bench_spawn_with(mut ctx)
	}
	if wanted(filter, 'spawn_batch') {
		results << bench_spawn_batch(mut ctx)
	}
	if wanted(filter, 'despawn') {
		results << bench_despawn(mut ctx)
	}
	if wanted(filter, 'despawn_all') {
		results << bench_despawn_all(mut ctx)
	}
	if wanted(filter, 'clear') {
		results << bench_clear(mut ctx)
	}
	if wanted(filter, 'is_alive') {
		results << bench_is_alive(mut ctx)
	}
	if wanted(filter, 'name_lookup') {
		results << bench_name_lookup(mut ctx)
	}
	return results
}

fn bench_spawn_empty(mut ctx Ctx) Result {
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut world := vessel.new_world()
		mut watch := time.new_stopwatch()
		for _ in 0 .. ctx.entities {
			entity := world.spawn()
			ctx.sink += i64(entity.index)
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'spawn_empty', ctx.entities, mut samples)
}

fn bench_spawn_with(mut ctx Ctx) Result {
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut world := vessel.new_world()
		mut watch := time.new_stopwatch()
		for i in 0 .. ctx.entities {
			entity := world.spawn_with(Body{
				Position: Position{
					x: f32(i)
				}
				Velocity: Velocity{
					dx: 1
					dy: 1
				}
			})
			ctx.sink += i64(entity.index)
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'spawn_with', ctx.entities, mut samples)
}

fn bench_spawn_batch(mut ctx Ctx) Result {
	mut values := []Body{cap: ctx.entities}
	for i in 0 .. ctx.entities {
		values << Body{
			Position: Position{
				x: f32(i)
			}
			Velocity: Velocity{
				dx: 1
				dy: 1
			}
		}
	}
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut world := vessel.new_world()
		mut watch := time.new_stopwatch()
		spawned := world.spawn_batch(values)
		ctx.sink += i64(spawned.len)
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'spawn_batch', ctx.entities, mut samples)
}

fn bench_despawn(mut ctx Ctx) Result {
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut world := vessel.new_world()
		entities := spawn_bodies(mut world, ctx.entities)
		mut watch := time.new_stopwatch()
		for entity in entities {
			if world.despawn(entity) {
				ctx.sink++
			}
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'despawn', ctx.entities, mut samples)
}

fn bench_despawn_all(mut ctx Ctx) Result {
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut world := vessel.new_world()
		spawn_bodies(mut world, ctx.entities)
		mut watch := time.new_stopwatch()
		removed := world.despawn_all(world.query().with[Position]())
		ctx.sink += i64(removed)
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'despawn_all', ctx.entities, mut samples)
}

fn bench_clear(mut ctx Ctx) Result {
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut world := vessel.new_world()
		spawn_bodies(mut world, ctx.entities)
		mut watch := time.new_stopwatch()
		world.clear()
		ctx.sink += i64(world.len())
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'clear', ctx.entities, mut samples)
}

fn bench_is_alive(mut ctx Ctx) Result {
	mut world := vessel.new_world()
	entities := spawn_bodies(mut world, ctx.entities)
	ops := ctx.entities * ctx.query_iters
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut watch := time.new_stopwatch()
		for _ in 0 .. ctx.query_iters {
			for entity in entities {
				if world.is_alive(entity) {
					ctx.sink++
				}
			}
			ctx.sink += i64(world.len())
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'is_alive', ops, mut samples)
}

fn bench_name_lookup(mut ctx Ctx) Result {
	mut world := vessel.new_world()
	entities := spawn_bodies(mut world, ctx.entities)
	mut names := []string{cap: ctx.entities}
	for i, entity in entities {
		name := 'e${i}'
		world.set_name(entity, name) or { panic(err) }
		names << name
	}
	ops := ctx.entities * ctx.query_iters
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut watch := time.new_stopwatch()
		for _ in 0 .. ctx.query_iters {
			for name in names {
				entity := world.lookup(name) or { vessel.Entity{} }
				ctx.sink += i64(entity.index)
			}
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'name_lookup', ops, mut samples)
}
