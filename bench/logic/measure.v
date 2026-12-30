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

pub struct Ctx {
pub:
	entities    int
	query_iters int
	samples     int
	warmup      int
pub mut:
	sink i64
}

pub struct Result {
pub:
	name      string
	entities  int
	ops       int
	median_ns i64
}

// default_sizes returns the world sizes used when --sizes is omitted.
pub fn default_sizes() []int {
	return [10_000, 100_000, 250_000, 500_000, 1_000_000]
}

// new_ctx builds sample counts and query iteration limits for one world size.
pub fn new_ctx(entities int, quick bool) Ctx {
	if quick {
		return Ctx{
			entities:    entities
			query_iters: query_iters_for(entities, 80_000)
			samples:     5
			warmup:      1
		}
	}
	return Ctx{
		entities:    entities
		query_iters: query_iters_for(entities, 800_000)
		samples:     9
		warmup:      2
	}
}

fn query_iters_for(entities int, target_ops int) int {
	if entities <= 0 {
		return 1
	}
	iters := target_ops / entities
	if iters < 1 {
		return 1
	}
	return iters
}

fn median_ns(mut samples []i64) i64 {
	samples.sort()
	return samples[samples.len / 2]
}

fn collect(ctx Ctx, mut samples []i64, round int, elapsed i64) {
	if round >= ctx.warmup {
		samples << elapsed
	}
}

fn finish(ctx Ctx, name string, ops int, mut samples []i64) Result {
	eprintln('${ctx.entities} ${name}')
	return Result{
		name:      name
		entities:  ctx.entities
		ops:       ops
		median_ns: median_ns(mut samples)
	}
}
