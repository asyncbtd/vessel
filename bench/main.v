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

struct Options {
mut:
	csv     bool
	quick   bool
	help    bool
	filter  string
	compare string
	sizes   []int
}

fn main() {
	opt := parse_options(os.args[1..])
	if opt.help {
		print_help()
		return
	}
	sizes := selected_sizes(opt)
	mut results := []Result{}
	mut sink := i64(0)
	mut samples := 0
	for size in sizes {
		mut ctx := new_ctx(size, opt.quick)
		samples = ctx.samples
		results << run_world_benches(mut ctx, opt.filter)
		results << run_component_benches(mut ctx, opt.filter)
		results << run_query_benches(mut ctx, opt.filter)
		results << run_command_benches(mut ctx, opt.filter)
		results << run_resource_benches(mut ctx, opt.filter)
		results << run_event_benches(mut ctx, opt.filter)
		results << run_hierarchy_benches(mut ctx, opt.filter)
		results << run_schedule_benches(mut ctx, opt.filter)
		sink += ctx.sink
	}
	if results.len == 0 {
		eprintln('no bench matched filter `${opt.filter}`')
		exit(1)
	}
	if opt.csv {
		print_csv(results)
	} else if opt.compare != '' {
		print_compare(results, load_baseline(opt.compare))
	} else {
		print_table(samples, results)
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
	return default_sizes()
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
				opt.csv = true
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
	if opt.csv && opt.compare != '' {
		eprintln('use either --csv or --compare')
		exit(1)
	}
	return opt
}

fn parse_sizes(text string) []int {
	mut sizes := []int{}
	for part in text.split(',') {
		size := parse_size(part)
		if size !in default_sizes() {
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
	println('  v -prod run bench -- --csv > baseline.csv')
	println('  v -prod run bench -- --compare baseline.csv')
	println('  v -prod run bench -- --quick')
	println('  v -prod run bench -- --filter query --sizes 1m')
	println('')
	println('sizes: 10k, 100k, 250k, 500k, 1m')
}
