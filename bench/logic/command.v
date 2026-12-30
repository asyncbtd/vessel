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

// run_command_benches measures deferred spawn, despawn, add and parent changes.
pub fn run_command_benches(mut ctx Ctx, filter string) []Result {
	mut results := []Result{}
	if wanted(filter, 'commands_flush') {
		results << bench_commands_flush(mut ctx)
	}
	if wanted(filter, 'commands_despawn') {
		results << bench_commands_despawn(mut ctx)
	}
	if wanted(filter, 'commands_add_remove') {
		results << bench_commands_add_remove(mut ctx)
	}
	if wanted(filter, 'commands_set_parent') {
		results << bench_commands_set_parent(mut ctx)
	}
	return results
}

fn bench_commands_flush(mut ctx Ctx) Result {
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut world := vessel.new_world()
		mut watch := time.new_stopwatch()
		mut commands := world.commands()
		for i in 0 .. ctx.entities {
			entity := commands.spawn()
			commands.add(entity, Body{
				Position: Position{
					x: f32(i)
				}
				Velocity: Velocity{
					dx: 1
					dy: 1
				}
			})
		}
		commands.flush()
		ctx.sink += i64(world.len())
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'commands_flush', ctx.entities, mut samples)
}

fn bench_commands_despawn(mut ctx Ctx) Result {
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut world := vessel.new_world()
		entities := spawn_bodies(mut world, ctx.entities)
		mut watch := time.new_stopwatch()
		mut commands := world.commands()
		for entity in entities {
			commands.despawn(entity)
		}
		commands.flush()
		ctx.sink += i64(world.len())
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'commands_despawn', ctx.entities, mut samples)
}

fn bench_commands_add_remove(mut ctx Ctx) Result {
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut world := vessel.new_world()
		entities := spawn_positions(mut world, ctx.entities)
		mut watch := time.new_stopwatch()
		mut commands := world.commands()
		for entity in entities {
			commands.add(entity, Velocity{ dx: 1, dy: 0 })
		}
		commands.flush()
		mut remove := world.commands()
		for entity in entities {
			remove.remove[Velocity](entity)
		}
		remove.flush()
		ctx.sink += i64(world.len())
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'commands_add_remove', ctx.entities, mut samples)
}

fn bench_commands_set_parent(mut ctx Ctx) Result {
	mut samples := []i64{}
	for round in 0 .. ctx.warmup + ctx.samples {
		mut world := vessel.new_world()
		parent := world.spawn()
		entities := spawn_bodies(mut world, ctx.entities)
		mut watch := time.new_stopwatch()
		mut commands := world.commands()
		for entity in entities {
			commands.set_parent(entity, parent)
		}
		commands.flush()
		ctx.sink += i64(world.children(parent).len)
		collect(ctx, mut samples, round, watch.elapsed().nanoseconds())
	}
	return finish(ctx, 'commands_set_parent', ctx.entities, mut samples)
}
