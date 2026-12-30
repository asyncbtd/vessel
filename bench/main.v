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

import logic
import os
import report

struct Options {
mut:
	quick    bool
	help     bool
	filter   string
	compare  string
	csv_path string
	sizes    []int
}

fn main() {
	opt := parse_options(os.args[1..])
	if opt.help {
		print_help()
		return
	}
	sizes := selected_sizes(opt)
	mut results := []logic.Result{}
	mut sink := i64(0)
	mut samples := 0
	for size in sizes {
		mut ctx := logic.new_ctx(size, opt.quick)
		samples = ctx.samples
		results << logic.run_world_benches(mut ctx, opt.filter)
		results << logic.run_component_benches(mut ctx, opt.filter)
		results << logic.run_query_benches(mut ctx, opt.filter)
		results << logic.run_command_benches(mut ctx, opt.filter)
		results << logic.run_resource_benches(mut ctx, opt.filter)
		results << logic.run_event_benches(mut ctx, opt.filter)
		results << logic.run_hierarchy_benches(mut ctx, opt.filter)
		results << logic.run_schedule_benches(mut ctx, opt.filter)
		sink += ctx.sink
	}
	if results.len == 0 {
		eprintln('no bench matched filter `${opt.filter}`')
		exit(1)
	}
	if opt.compare != '' {
		report.print_compare(results, report.load_baseline(opt.compare))
	} else {
		report.print_table(samples, results)
	}
	if opt.csv_path != '' {
		report.write_csv(opt.csv_path, results)
		eprintln('wrote ${opt.csv_path}')
	}
	eprintln('checksum ${sink}')
}

fn selected_sizes(opt Options) []int {
	if opt.sizes.len > 0 {
		return opt.sizes
	}
	if opt.quick {
		return [10_000]
	}
	return logic.default_sizes()
}

fn parse_options(args []string) Options {
	mut opt := Options{}
	mut i := 0
	for i < args.len {
		arg := args[i]
		if arg == '--' {
			i++
			continue
		}
		match arg {
			'--csv' {
				if i + 1 < args.len && !args[i + 1].starts_with('-') {
					i++
					opt.csv_path = args[i]
				} else {
					opt.csv_path = 'baseline.csv'
				}
			}
			'--quick' {
				opt.quick = true
			}
			'-h', '--help' {
				opt.help = true
			}
			'--filter' {
				i++
				if i >= args.len {
					eprintln('--filter needs a name fragment')
					exit(1)
				}
				opt.filter = args[i]
			}
			'--compare' {
				i++
				if i >= args.len {
					eprintln('--compare needs a baseline csv path')
					exit(1)
				}
				opt.compare = args[i]
			}
			'--sizes' {
				i++
				if i >= args.len {
					eprintln('--sizes needs a list such as 500k,1m')
					exit(1)
				}
				opt.sizes << parse_sizes(args[i])
			}
			else {
				eprintln('unknown argument `${arg}`')
				print_help()
				exit(1)
			}
		}
		i++
	}
	return opt
}

fn parse_sizes(text string) []int {
	mut sizes := []int{}
	for part in text.split(',') {
		size := parse_size(part)
		if size !in logic.default_sizes() {
			eprintln('unknown size `${part}`, use 10k, 100k, 250k, 500k, 1m')
			exit(1)
		}
		if size !in sizes {
			sizes << size
		}
	}
	if sizes.len == 0 {
		eprintln('--sizes needs a list such as 500k,1m')
		exit(1)
	}
	return sizes
}

fn parse_size(text string) int {
	raw := text.trim_space().to_lower()
	if raw.ends_with('m') {
		return int(raw[..raw.len - 1].f64() * 1_000_000)
	}
	if raw.ends_with('k') {
		return int(raw[..raw.len - 1].f64() * 1_000)
	}
	return raw.int()
}

fn print_help() {
	println('Vessel bench')
	println('')
	println('  v -prod run bench')
	println('  v -prod run bench -- --sizes 500k,1m')
	println('  v -prod run bench -- --csv baseline.csv')
	println('  v -prod run bench -- --compare baseline.csv')
	println('  v -prod run bench -- --quick')
	println('  v -prod run bench -- --filter query --sizes 1m')
	println('')
	println('sizes: 10k, 100k, 250k, 500k, 1m')
}
