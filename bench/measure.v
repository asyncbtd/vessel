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

import os

struct Ctx {
	entities    int
	query_iters int
	samples     int
	warmup      int
mut:
	sink i64
}

struct Result {
	name      string
	entities  int
	ops       int
	median_ns i64
}

fn default_sizes() []int {
	return [10_000, 100_000, 250_000, 500_000, 1_000_000]
}

fn new_ctx(entities int, quick bool) Ctx {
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

fn format_size(entities int) string {
	if entities >= 1_000_000 && entities % 1_000_000 == 0 {
		return '${entities / 1_000_000}m'
	}
	if entities >= 1_000 && entities % 1_000 == 0 {
		return '${entities / 1_000}k'
	}
	return entities.str()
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
	return Result{
		name:      name
		entities:  ctx.entities
		ops:       ops
		median_ns: median_ns(mut samples)
	}
}

fn pad(text string, width int) string {
	if text.len >= width {
		return text
	}
	return text + ' '.repeat(width - text.len)
}

fn format_ns(ns i64) string {
	if ns >= 1_000_000_000 {
		return '${f64(ns) / 1_000_000_000.0:.3f} s'
	}
	if ns >= 1_000_000 {
		return '${f64(ns) / 1_000_000.0:.3f} ms'
	}
	if ns >= 1_000 {
		return '${f64(ns) / 1_000.0:.3f} us'
	}
	return '${ns} ns'
}

fn format_rate(ops int, ns i64) string {
	if ns <= 0 {
		return 'n/a'
	}
	rate := f64(ops) * 1_000_000_000.0 / f64(ns)
	if rate >= 1_000_000 {
		return '${rate / 1_000_000.0:.2f} M/s'
	}
	if rate >= 1_000 {
		return '${rate / 1_000.0:.2f} K/s'
	}
	return '${rate:.1f} /s'
}

fn build_label() string {
	$if prod {
		return 'prod'
	} $else {
		return 'debug'
	}
}

fn print_table(samples int, results []Result) {
	println('Vessel bench  samples=${samples}  build=${build_label()}')
	if build_label() != 'prod' {
		println('compile with v -prod for numbers that can be compared across releases')
	}
	mut current := -1
	for result in results {
		if result.entities != current {
			current = result.entities
			println('')
			println('== ${format_size(current)} ==')
			println('${pad('name', 24)} ${pad('ops', 10)} ${pad('median', 12)} ${pad('ns/op', 10)} rate')
		}
		ns_per_op := if result.ops > 0 { f64(result.median_ns) / f64(result.ops) } else { 0.0 }
		println('${pad(result.name, 24)} ${pad(result.ops.str(), 10)} ${pad(format_ns(result.median_ns), 12)} ${pad('${ns_per_op:.1f}', 10)} ${format_rate(result.ops, result.median_ns)}')
	}
}

fn print_csv(results []Result) {
	println('name,entities,ops,median_ns')
	for result in results {
		println('${result.name},${result.entities},${result.ops},${result.median_ns}')
	}
}

fn result_key(name string, entities int) string {
	return '${name}@${entities}'
}

fn load_baseline(path string) map[string]i64 {
	lines := os.read_lines(path) or { panic('cannot read baseline ${path}: ${err}') }
	mut baseline := map[string]i64{}
	for i, line in lines {
		if i == 0 || line.trim_space() == '' {
			continue
		}
		parts := line.split(',')
		if parts.len >= 4 {
			baseline[result_key(parts[0], parts[1].int())] = parts[3].i64()
			continue
		}
		if parts.len < 3 {
			panic('invalid baseline line: ${line}')
		}
		baseline[parts[0]] = parts[2].i64()
	}
	return baseline
}

fn print_compare(results []Result, baseline map[string]i64) {
	println('${pad('name', 24)} ${pad('size', 8)} ${pad('baseline', 12)} ${pad('current', 12)} delta')
	for result in results {
		key := result_key(result.name, result.entities)
		label := format_size(result.entities)
		if key !in baseline {
			println('${pad(result.name, 24)} ${pad(label, 8)} ${pad('n/a', 12)} ${pad(format_ns(result.median_ns), 12)} n/a')
			continue
		}
		before := baseline[key]
		println('${pad(result.name, 24)} ${pad(label, 8)} ${pad(format_ns(before), 12)} ${pad(format_ns(result.median_ns), 12)} ${format_delta(result.median_ns, before)}')
	}
}

fn format_delta(current i64, baseline i64) string {
	if baseline == 0 {
		return 'n/a'
	}
	delta := f64(current - baseline) * 100.0 / f64(baseline)
	if delta > 0 {
		return '+${delta:.2f}%'
	}
	return '${delta:.2f}%'
}
