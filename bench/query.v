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

module main

import time
import vessel

fn run_query_benches(mut ctx Ctx, filter string) []Result {
	mut results := []Result{}
	if wanted(filter, 'query_each') {
		results << bench_query_each(mut ctx)
	}
	if wanted(filter, 'query_each2') {
		results << bench_query_each2(mut ctx)
	}
	if wanted(filter, 'query_each3') {
		results << bench_query_each3(mut ctx)
	}
	if wanted(filter, 'query_each_slice') {
		results << bench_query_each_slice(mut ctx)
	}
	if wanted(filter, 'query_rows') {
		results << bench_query_rows(mut ctx)
	}
	if wanted(filter, 'query_sparse') {
		results << bench_query_sparse(mut ctx)
	}
	if wanted(filter, 'query_fragmented') {
		results << bench_query_fragmented(mut ctx)
	}
	if wanted(filter, 'query_filter') {
		results << bench_query_filter(mut ctx)
	}
	if wanted(filter, 'query_any_of') {
		results << bench_query_any_of(mut ctx)
	}
	if wanted(filter, 'query_count') {
		results << bench_query_count(mut ctx)
	}
	if wanted(filter, 'query_entities') {
		results << bench_query_entities(mut ctx)
	}
	if wanted(filter, 'query_changed') {
		results << bench_query_changed(mut ctx)
	}
	if wanted(filter, 'query_added') {
		results << bench_query_added(mut ctx)
	}
	if wanted(filter, 'query_sorted') {
		results << bench_query_sorted(mut ctx)
	}
	if wanted(filter, 'query_disabled') {
		results << bench_query_disabled(mut ctx)
	}
	return results
}

fn bench_query_each(mut ctx Ctx) Result {
	mut world := vessel.new_world()
	spawn_bodies(mut world, ctx.entities)
	ops := ctx.entities * ctx.query_iters
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut watch := time.new_stopwatch()
		for _ in 0 .. ctx.query_iters {
			world.query().each[Position](fn [mut ctx] (e vessel.Entity, mut p Position) {
				p.x += 1
				ctx.sink += i64(e.index)
			})
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'query_each', ops, mut samples)
}

fn bench_query_each2(mut ctx Ctx) Result {
	mut world := vessel.new_world()
	spawn_bodies(mut world, ctx.entities)
	ops := ctx.entities * ctx.query_iters
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut watch := time.new_stopwatch()
		for _ in 0 .. ctx.query_iters {
			world.query().each2[Position, Velocity](fn [mut ctx] (e vessel.Entity, mut p Position, v &Velocity) {
				p.x += v.dx
				p.y += v.dy
				ctx.sink += i64(e.index)
			})
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'query_each2', ops, mut samples)
}

fn bench_query_each3(mut ctx Ctx) Result {
	mut world := vessel.new_world()
	spawn_mixed(mut world, ctx.entities)
	ops := ctx.entities * ctx.query_iters
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut watch := time.new_stopwatch()
		for _ in 0 .. ctx.query_iters {
			world.query().each3[Position, Velocity, Health](fn [mut ctx] (e vessel.Entity, mut p Position, v &Velocity, h &Health) {
				p.x += v.dx
				p.y += v.dy
				ctx.sink += i64(e.index) + i64(h.hp)
			})
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'query_each3', ops, mut samples)
}

fn bench_query_each_slice(mut ctx Ctx) Result {
	mut world := vessel.new_world()
	spawn_bodies(mut world, ctx.entities)
	ops := ctx.entities * ctx.query_iters
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut watch := time.new_stopwatch()
		for _ in 0 .. ctx.query_iters {
			world.query().each_slice[Position](fn [mut ctx] (entities []vessel.Entity, mut values []Position) {
				for mut value in values {
					value.x += 1
				}
				ctx.sink += i64(entities.len)
			})
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'query_each_slice', ops, mut samples)
}

fn bench_query_rows(mut ctx Ctx) Result {
	mut world := vessel.new_world()
	spawn_bodies(mut world, ctx.entities)
	ops := ctx.entities * ctx.query_iters
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut watch := time.new_stopwatch()
		for _ in 0 .. ctx.query_iters {
			mut rows := world.query().rows()
			for rows.next() {
				mut position := rows.get_mut[Position]() or { continue }
				velocity := rows.get[Velocity]() or { Velocity{} }
				position.x += velocity.dx
				position.y += velocity.dy
				ctx.sink++
			}
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'query_rows', ops, mut samples)
}

fn bench_query_sparse(mut ctx Ctx) Result {
	mut world := vessel.new_world()
	spawn_mixed(mut world, ctx.entities)
	matched := world.query().with[Health]().with[Poison]().count()
	ops := matched * ctx.query_iters
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut watch := time.new_stopwatch()
		for _ in 0 .. ctx.query_iters {
			world.query().each2[Health, Poison](fn [mut ctx] (e vessel.Entity, mut h Health, poison &Poison) {
				h.hp -= poison.damage
				ctx.sink += i64(e.index)
			})
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'query_sparse', ops, mut samples)
}

fn bench_query_fragmented(mut ctx Ctx) Result {
	mut world := vessel.new_world()
	spawn_fragmented(mut world, ctx.entities)
	ops := ctx.entities * ctx.query_iters
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut watch := time.new_stopwatch()
		for _ in 0 .. ctx.query_iters {
			world.query().each2[Position, Velocity](fn [mut ctx] (e vessel.Entity, mut p Position, v &Velocity) {
				p.x += v.dx
				p.y += v.dy
				ctx.sink += i64(e.index)
			})
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'query_fragmented', ops, mut samples)
}

fn bench_query_filter(mut ctx Ctx) Result {
	mut world := vessel.new_world()
	spawn_mixed(mut world, ctx.entities)
	matched := world.query().with[Health]().without[Player]().count()
	ops := matched * ctx.query_iters
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut watch := time.new_stopwatch()
		for _ in 0 .. ctx.query_iters {
			world.query().with[Health]().without[Player]().each[Health](fn [mut ctx] (e vessel.Entity, mut h Health) {
				ctx.sink += i64(e.index) + i64(h.hp)
			})
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'query_filter', ops, mut samples)
}

fn bench_query_any_of(mut ctx Ctx) Result {
	mut world := vessel.new_world()
	spawn_mixed(mut world, ctx.entities)
	matched := world.query().any_of[Player, Poison]().count()
	ops := matched * ctx.query_iters
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut watch := time.new_stopwatch()
		for _ in 0 .. ctx.query_iters {
			world.query().any_of[Player, Poison]().each[Position](fn [mut ctx] (e vessel.Entity, mut p Position) {
				ctx.sink += i64(e.index) + i64(p.x)
			})
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'query_any_of', ops, mut samples)
}

fn bench_query_count(mut ctx Ctx) Result {
	mut world := vessel.new_world()
	spawn_mixed(mut world, ctx.entities)
	ops := ctx.query_iters
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut watch := time.new_stopwatch()
		for _ in 0 .. ctx.query_iters {
			ctx.sink += i64(world.query().with[Health]().without[Player]().count())
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'query_count', ops, mut samples)
}

fn bench_query_entities(mut ctx Ctx) Result {
	mut world := vessel.new_world()
	spawn_bodies(mut world, ctx.entities)
	ops := ctx.query_iters
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut watch := time.new_stopwatch()
		for _ in 0 .. ctx.query_iters {
			found := world.query().with[Position]().entities()
			ctx.sink += i64(found.len)
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'query_entities', ops, mut samples)
}

fn bench_query_changed(mut ctx Ctx) Result {
	mut world := vessel.new_world()
	spawn_bodies(mut world, ctx.entities)
	ops := ctx.entities * ctx.query_iters
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut watch := time.new_stopwatch()
		for _ in 0 .. ctx.query_iters {
			world.advance()
			world.query().each[Position](fn (e vessel.Entity, mut p Position) {
				p.x += 1
				_ = e
			})
			world.query().with_changed[Position]().each[Position](fn [mut ctx] (e vessel.Entity, mut p Position) {
				ctx.sink += i64(p.x) + i64(e.index)
			})
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'query_changed', ops, mut samples)
}

fn bench_query_added(mut ctx Ctx) Result {
	ops := ctx.entities * ctx.query_iters
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut world := vessel.new_world()
		entities := spawn_positions(mut world, ctx.entities)
		mut watch := time.new_stopwatch()
		for _ in 0 .. ctx.query_iters {
			world.advance()
			for entity in entities {
				world.add(entity, Velocity{ dx: 1, dy: 0 }) or { panic(err) }
			}
			world.query().with_added[Velocity]().each[Velocity](fn [mut ctx] (e vessel.Entity, mut v Velocity) {
				ctx.sink += i64(e.index) + i64(v.dx)
			})
			for entity in entities {
				world.remove[Velocity](entity)
			}
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'query_added', ops, mut samples)
}

fn bench_query_sorted(mut ctx Ctx) Result {
	mut world := vessel.new_world()
	spawn_bodies(mut world, ctx.entities)
	ops := ctx.query_iters
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut watch := time.new_stopwatch()
		for _ in 0 .. ctx.query_iters {
			ordered := world.query().sorted[Position](fn (a &Position, b &Position) bool {
				return a.x < b.x
			})
			ctx.sink += i64(ordered.len)
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'query_sorted', ops, mut samples)
}

fn bench_query_disabled(mut ctx Ctx) Result {
	mut world := vessel.new_world()
	entities := spawn_bodies(mut world, ctx.entities)
	for i, entity in entities {
		if i % 2 == 0 {
			world.add(entity, vessel.Disabled{}) or { panic(err) }
		}
	}
	matched := world.query().with[Position]().count()
	ops := matched * ctx.query_iters
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut watch := time.new_stopwatch()
		for _ in 0 .. ctx.query_iters {
			world.query().each[Position](fn [mut ctx] (e vessel.Entity, mut p Position) {
				p.x += 1
				ctx.sink += i64(e.index)
			})
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'query_disabled', ops, mut samples)
}
