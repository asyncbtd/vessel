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

// run_resource_benches measures resource reads, writes and inserts.
pub fn run_resource_benches(mut ctx Ctx, filter string) []Result {
	mut results := []Result{}
	if wanted(filter, 'resource_get') {
		results << bench_resource_get(mut ctx)
	}
	if wanted(filter, 'resource_mut') {
		results << bench_resource_mut(mut ctx)
	}
	if wanted(filter, 'resource_insert') {
		results << bench_resource_insert(mut ctx)
	}
	return results
}

fn bench_resource_get(mut ctx Ctx) Result {
	mut world := vessel.new_world()
	world.insert_resource(Tick{})
	ops := ctx.entities * ctx.query_iters
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut watch := time.new_stopwatch()
		for _ in 0 .. ops {
			tick := world.get_resource[Tick]() or { Tick{} }
			ctx.sink += i64(tick.n)
			if world.has_resource[Tick]() {
				ctx.sink++
			}
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'resource_get', ops, mut samples)
}

fn bench_resource_mut(mut ctx Ctx) Result {
	mut world := vessel.new_world()
	world.insert_resource(Tick{})
	ops := ctx.entities * ctx.query_iters
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut watch := time.new_stopwatch()
		for _ in 0 .. ops {
			mut tick := world.get_resource_mut[Tick]() or { panic('missing resource') }
			tick.n++
			ctx.sink += i64(tick.n)
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'resource_mut', ops, mut samples)
}

fn bench_resource_insert(mut ctx Ctx) Result {
	ops := ctx.query_iters * 1000
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut world := vessel.new_world()
		mut watch := time.new_stopwatch()
		for i in 0 .. ops {
			world.insert_resource(Tick{ n: i })
			_ = world.resource_changed[Tick]()
			ctx.sink++
		}
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'resource_insert', ops, mut samples)
}
