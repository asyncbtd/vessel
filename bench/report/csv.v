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
import os

const csv_header = 'name,entities,operations,median_ms,median_ns,operations_per_second,milliseconds_per_operation'

// write_csv saves a readable report with one row per scenario and world size.
pub fn write_csv(path string, results []logic.Result) {
	mut lines := []string{cap: results.len + 1}
	lines << csv_header
	for result in results {
		lines << csv_row(result)
	}
	os.write_file(path, lines.join('\n') + '\n') or { panic('cannot write csv ${path}: ${err}') }
}

fn csv_row(result logic.Result) string {
	return '${result.name},${result.entities},${result.ops},${format_median_ms(result.median_ns)},${result.median_ns},${operations_per_second(result):.3f},${milliseconds_per_operation(result):.9f}'
}

// load_baseline reads median_ns values keyed by scenario name and entity count.
pub fn load_baseline(path string) map[string]i64 {
	lines := os.read_lines(path) or { panic('cannot read baseline ${path}: ${err}') }
	if lines.len == 0 {
		panic('empty baseline ${path}')
	}
	header := split_csv(lines[0])
	name_idx := header.index('name')
	entities_idx := header.index('entities')
	median_idx := header.index('median_ns')
	if name_idx < 0 || entities_idx < 0 || median_idx < 0 {
		panic('baseline ${path} needs name, entities and median_ns columns')
	}
	mut baseline := map[string]i64{}
	for line in lines[1..] {
		if line.trim_space() == '' {
			continue
		}
		parts := split_csv(line)
		if parts.len <= name_idx || parts.len <= entities_idx || parts.len <= median_idx {
			panic('invalid baseline line: ${line}')
		}
		baseline[result_key(parts[name_idx], parts[entities_idx].int())] = parts[median_idx].i64()
	}
	return baseline
}

fn split_csv(line string) []string {
	mut parts := []string{}
	for part in line.split(',') {
		parts << part.trim_space()
	}
	return parts
}
