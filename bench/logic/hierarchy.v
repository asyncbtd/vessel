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

// run_hierarchy_benches measures parenting, pairs, prefabs and tree despawn.
pub fn run_hierarchy_benches(mut ctx Ctx, filter string) []Result {
	mut results := []Result{}
	if wanted(filter, 'set_parent') {
		results << bench_set_parent(mut ctx)
	}
	if wanted(filter, 'children') {
		results << bench_children(mut ctx)
	}
	if wanted(filter, 'parent') {
		results << bench_parent(mut ctx)
	}
	if wanted(filter, 'add_pair') {
		results << bench_add_pair(mut ctx)
	}
	if wanted(filter, 'sources') {
		results << bench_sources(mut ctx)
	}
	if wanted(filter, 'query_pair') {
		results << bench_query_pair(mut ctx)
	}
	if wanted(filter, 'query_up') {
		results << bench_query_up(mut ctx)
	}
	if wanted(filter, 'instantiate') {
		results << bench_instantiate(mut ctx)
	}
	if wanted(filter, 'despawn_tree') {
		results << bench_despawn_tree(mut ctx)
	}
	return results
}

fn bench_set_parent(mut ctx Ctx) Result {
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut world := vessel.new_world()
		parent := world.spawn()
		entities := spawn_bodies(mut world, ctx.entities)
		mut watch := time.new_stopwatch()
		for entity in entities {
			world.set_parent(entity, parent) or { panic(err) }
			ctx.sink++
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'set_parent', ctx.entities, mut samples)
}

fn bench_children(mut ctx Ctx) Result {
	mut world := vessel.new_world()
	parent := world.spawn()
	entities := spawn_bodies(mut world, ctx.entities)
	for entity in entities {
		world.set_parent(entity, parent) or { panic(err) }
	}
	ops := ctx.query_iters
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut watch := time.new_stopwatch()
		for _ in 0 .. ctx.query_iters {
			kids := world.children(parent)
			ctx.sink += i64(kids.len)
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'children', ops, mut samples)
}

fn bench_parent(mut ctx Ctx) Result {
	mut world := vessel.new_world()
	parent := world.spawn()
	entities := spawn_bodies(mut world, ctx.entities)
	for entity in entities {
		world.set_parent(entity, parent) or { panic(err) }
	}
	ops := ctx.entities * ctx.query_iters
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut watch := time.new_stopwatch()
		for _ in 0 .. ctx.query_iters {
			for entity in entities {
				found := world.parent(entity) or { vessel.Entity{} }
				ctx.sink += i64(found.index)
			}
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'parent', ops, mut samples)
}

fn bench_add_pair(mut ctx Ctx) Result {
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut world := vessel.new_world()
		target := world.spawn()
		entities := spawn_bodies(mut world, ctx.entities)
		mut watch := time.new_stopwatch()
		for entity in entities {
			world.add_pair(entity, target, Likes{ weight: 1 }) or { panic(err) }
			ctx.sink++
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'add_pair', ctx.entities, mut samples)
}

fn bench_sources(mut ctx Ctx) Result {
	mut world := vessel.new_world()
	target := world.spawn()
	entities := spawn_bodies(mut world, ctx.entities)
	for entity in entities {
		world.add_pair(entity, target, Likes{ weight: 1 }) or { panic(err) }
	}
	ops := ctx.query_iters
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut watch := time.new_stopwatch()
		for _ in 0 .. ctx.query_iters {
			found := world.sources[Likes](target)
			ctx.sink += i64(found.len)
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'sources', ops, mut samples)
}

fn bench_query_pair(mut ctx Ctx) Result {
	mut world := vessel.new_world()
	target := world.spawn()
	entities := spawn_bodies(mut world, ctx.entities)
	for entity in entities {
		world.add_pair(entity, target, Likes{ weight: 1 }) or { panic(err) }
	}
	ops := ctx.entities * ctx.query_iters
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut watch := time.new_stopwatch()
		for _ in 0 .. ctx.query_iters {
			world.query().with_pair[Likes](target).each[Position](fn [mut ctx] (e vessel.Entity, mut p Position) {
				ctx.sink += i64(e.index) + i64(p.x)
			})
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'query_pair', ops, mut samples)
}

fn bench_query_up(mut ctx Ctx) Result {
	mut world := vessel.new_world()
	parent := world.spawn_with(Position{ x: 7, y: 3 })
	mut entities := []vessel.Entity{cap: ctx.entities}
	for _ in 0 .. ctx.entities {
		entity := world.spawn_with(Velocity{ dx: 1, dy: 0 })
		world.set_parent(entity, parent) or { panic(err) }
		entities << entity
	}
	ops := ctx.entities * ctx.query_iters
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut watch := time.new_stopwatch()
		for _ in 0 .. ctx.query_iters {
			mut rows := world.query().with_up[vessel.ChildOf, Position]().rows()
			for rows.next() {
				position := rows.get_up[vessel.ChildOf, Position]() or { Position{} }
				ctx.sink += i64(position.x)
			}
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'query_up', ops, mut samples)
}

fn bench_instantiate(mut ctx Ctx) Result {
	count := instantiate_count(ctx.entities)
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut world := vessel.new_world()
		prefab := world.spawn_prefab()
		world.add(prefab, Body{
			Position: Position{
				x: 1
				y: 2
			}
			Velocity: Velocity{
				dx: 1
				dy: 0
			}
		}) or { panic(err) }
		child := world.spawn_with(Position{ x: 3 })
		world.set_parent(child, prefab) or { panic(err) }
		mut watch := time.new_stopwatch()
		for _ in 0 .. count {
			instance := world.instantiate(prefab) or { panic(err) }
			ctx.sink += i64(instance.index)
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'instantiate', count, mut samples)
}

fn instantiate_count(entities int) int {
	if entities > 10_000 {
		return 10_000
	}
	return entities
}

fn bench_despawn_tree(mut ctx Ctx) Result {
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut world := vessel.new_world()
		parent := world.spawn()
		entities := spawn_bodies(mut world, ctx.entities)
		for entity in entities {
			world.set_parent(entity, parent) or { panic(err) }
		}
		mut watch := time.new_stopwatch()
		if world.despawn(parent) {
			ctx.sink++
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'despawn_tree', ctx.entities, mut samples)
}
