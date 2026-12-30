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

// run_event_benches measures messages, observers, removed lists and change ticks.
pub fn run_event_benches(mut ctx Ctx, filter string) []Result {
	mut results := []Result{}
	if wanted(filter, 'event_send') {
		results << bench_event_send(mut ctx)
	}
	if wanted(filter, 'event_observe') {
		results << bench_event_observe(mut ctx)
	}
	if wanted(filter, 'event_removed') {
		results << bench_event_removed(mut ctx)
	}
	if wanted(filter, 'event_column') {
		results << bench_event_column(mut ctx)
	}
	if wanted(filter, 'advance') {
		results << bench_advance(mut ctx)
	}
	return results
}

fn bench_event_send(mut ctx Ctx) Result {
	ops := ctx.entities * ctx.query_iters
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut world := vessel.new_world()
		mut watch := time.new_stopwatch()
		for i in 0 .. ops {
			world.send(Damage{ amount: i })
		}
		got := world.messages[Damage]()
		ctx.sink += i64(got.len)
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'event_send', ops, mut samples)
}

fn bench_event_observe(mut ctx Ctx) Result {
	ops := ctx.entities * ctx.query_iters
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut world := vessel.new_world()
		world.observe[Damage](fn [mut ctx] (mut w vessel.World, damage Damage) {
			ctx.sink += i64(damage.amount)
			_ = w
		})
		mut watch := time.new_stopwatch()
		for i in 0 .. ops {
			world.send(Damage{ amount: i })
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'event_observe', ops, mut samples)
}

fn bench_event_removed(mut ctx Ctx) Result {
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut world := vessel.new_world()
		entities := spawn_bodies(mut world, ctx.entities)
		mut watch := time.new_stopwatch()
		world.advance()
		for entity in entities {
			world.remove[Velocity](entity)
		}
		removed := world.removed[Velocity]()
		ctx.sink += i64(removed.len)
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'event_removed', ctx.entities, mut samples)
}

fn bench_event_column(mut ctx Ctx) Result {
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
			if world.column_changed[Position]() {
				ctx.sink++
			}
			if world.column_added[Position]() {
				ctx.sink++
			}
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'event_column', ops, mut samples)
}

fn bench_advance(mut ctx Ctx) Result {
	mut world := vessel.new_world()
	spawn_bodies(mut world, ctx.entities)
	ops := ctx.entities * ctx.query_iters
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut watch := time.new_stopwatch()
		for _ in 0 .. ops {
			world.advance()
			ctx.sink++
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'advance', ops, mut samples)
}
