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

module report

import logic

fn format_size(entities int) string {
	if entities >= 1_000_000 && entities % 1_000_000 == 0 {
		return '${entities / 1_000_000}m'
	}
	if entities >= 1_000 && entities % 1_000 == 0 {
		return '${entities / 1_000}k'
	}
	return entities.str()
}

fn pad(text string, width int) string {
	if text.len >= width {
		return text
	}
	return text + ' '.repeat(width - text.len)
}

fn pad_left(text string, width int) string {
	if text.len >= width {
		return text
	}
	return ' '.repeat(width - text.len) + text
}

fn median_ms(ns i64) f64 {
	return f64(ns) / 1_000_000.0
}

fn format_median_ms(ns i64) string {
	return '${median_ms(ns):.6f}'
}

fn milliseconds_per_operation(result logic.Result) f64 {
	if result.ops <= 0 {
		return 0.0
	}
	return median_ms(result.median_ns) / f64(result.ops)
}

fn operations_per_second(result logic.Result) f64 {
	if result.median_ns <= 0 {
		return 0.0
	}
	return f64(result.ops) * 1_000_000_000.0 / f64(result.median_ns)
}

fn build_label() string {
	$if prod {
		return 'prod'
	} $else {
		return 'debug'
	}
}

// print_table writes the median timings grouped by world size.
pub fn print_table(samples int, results []logic.Result) {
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
			println('${pad('name', 24)} ${pad_left('operations', 12)} ${pad_left('median_ms', 12)} ${pad_left('median_ns', 12)} ${pad_left('operations_per_second', 22)} ${pad_left('milliseconds_per_operation', 26)}')
		}
		println('${pad(result.name, 24)} ${pad_left(result.ops.str(), 12)} ${pad_left(format_median_ms(result.median_ns), 12)} ${pad_left(result.median_ns.str(), 12)} ${pad_left('${operations_per_second(result):.3f}', 22)} ${pad_left('${milliseconds_per_operation(result):.9f}', 26)}')
	}
}

fn result_key(name string, entities int) string {
	return '${name}@${entities}'
}

// print_compare writes the delta against a previously saved baseline.
pub fn print_compare(results []logic.Result, baseline map[string]i64) {
	println('${pad('name', 24)} ${pad_left('entities', 10)} ${pad_left('baseline_ms', 12)} ${pad_left('current_ms', 12)} ${pad_left('baseline_ns', 12)} ${pad_left('current_ns', 12)} delta')
	for result in results {
		key := result_key(result.name, result.entities)
		if key !in baseline {
			println('${pad(result.name, 24)} ${pad_left(result.entities.str(), 10)} ${pad_left('n/a', 12)} ${pad_left(format_median_ms(result.median_ns), 12)} ${pad_left('n/a', 12)} ${pad_left(result.median_ns.str(), 12)} n/a')
			continue
		}
		before := baseline[key]
		println('${pad(result.name, 24)} ${pad_left(result.entities.str(), 10)} ${pad_left(format_median_ms(before), 12)} ${pad_left(format_median_ms(result.median_ns), 12)} ${pad_left(before.str(), 12)} ${pad_left(result.median_ns.str(), 12)} ${format_delta(result.median_ns, before)}')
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
