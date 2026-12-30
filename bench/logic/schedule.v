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

// run_schedule_benches measures a frame tick and schedule system runs.
pub fn run_schedule_benches(mut ctx Ctx, filter string) []Result {
	mut results := []Result{}
	if wanted(filter, 'frame') {
		results << bench_frame(mut ctx)
	}
	if wanted(filter, 'schedule_run') {
		results << bench_schedule_run(mut ctx)
	}
	if wanted(filter, 'schedule_local') {
		results << bench_schedule_local(mut ctx)
	}
	return results
}

fn bench_frame(mut ctx Ctx) Result {
	mut world := vessel.new_world()
	spawn_mixed(mut world, ctx.entities)
	mut schedule := vessel.new_schedule()
	schedule.add(vessel.update, 'move', fn (mut w vessel.World, mut cmd vessel.CommandBuffer) {
		w.query().each2[Position, Velocity](fn (e vessel.Entity, mut p Position, v &Velocity) {
			p.x += v.dx
			p.y += v.dy
			_ = e
		})
		_ = cmd
	})
	schedule.add(vessel.update, 'poison', fn (mut w vessel.World, mut cmd vessel.CommandBuffer) {
		w.query().each2[Health, Poison](fn (e vessel.Entity, mut h Health, poison &Poison) {
			h.hp -= poison.damage
			if h.hp < 0 {
				h.hp = 100
			}
			_ = e
		})
		_ = cmd
	})
	schedule.add(vessel.update, 'count', fn (mut w vessel.World, mut cmd vessel.CommandBuffer) {
		_ = w.query().with[Health]().without[Player]().count()
		_ = cmd
	}).after('poison')
	ops := ctx.query_iters
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut watch := time.new_stopwatch()
		for _ in 0 .. ctx.query_iters {
			world.advance()
			schedule.run(mut world, vessel.update, 0.016)
			ctx.sink += i64(world.len())
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'frame', ops, mut samples)
}

fn bench_schedule_run(mut ctx Ctx) Result {
	mut world := vessel.new_world()
	spawn_bodies(mut world, ctx.entities)
	mut schedule := vessel.new_schedule()
	schedule.add(vessel.update, 'move', fn (mut w vessel.World, mut cmd vessel.CommandBuffer) {
		w.query().each2[Position, Velocity](fn (e vessel.Entity, mut p Position, v &Velocity) {
			p.x += v.dx
			p.y += v.dy
			_ = e
		})
		_ = cmd
	})
	ops := ctx.query_iters
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut watch := time.new_stopwatch()
		for _ in 0 .. ctx.query_iters {
			schedule.run(mut world, vessel.update, 0.016)
			ctx.sink += i64(world.len())
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'schedule_run', ops, mut samples)
}

fn bench_schedule_local(mut ctx Ctx) Result {
	mut world := vessel.new_world()
	spawn_bodies(mut world, ctx.entities)
	mut schedule := vessel.new_schedule()
	schedule.add_local(vessel.update, 'tick', Tick{}, fn (mut w vessel.World, mut cmd vessel.CommandBuffer, mut tick Tick) {
		tick.n++
		w.query().each[Position](fn (e vessel.Entity, mut p Position) {
			p.x += 1
			_ = e
		})
		_ = cmd
	})
	ops := ctx.query_iters
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut watch := time.new_stopwatch()
		for _ in 0 .. ctx.query_iters {
			schedule.run(mut world, vessel.update, 0.016)
			ctx.sink++
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'schedule_local', ops, mut samples)
}
