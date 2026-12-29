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

module vessel

// startup is the phase intended for one-time setup.
pub const startup = 'startup'

// update is the phase intended for the repeating frame step.
pub const update = 'update'

// SystemFn is a system that reads the world and records deferred changes.
pub type SystemFn = fn (mut World, mut CommandBuffer)

// PluginFn registers resources, hooks and systems when the host installs it.
pub type PluginFn = fn (mut World, mut Schedule)

// RunCond decides whether a system may run on the current world.
pub type RunCond = fn (&World) bool

@[heap]
struct System {
	id    int
	name  string
	phase string
mut:
	set        string
	run        SystemFn = unsafe { nil }
	before     []string
	after      []string
	conditions []RunCond
	interval   f32
	elapsed    f32
	disabled   bool
}

// Schedule stores systems and runs them only when the host asks.
@[heap]
pub struct Schedule {
mut:
	systems       []System
	disabled_sets map[string]bool
}

// SystemId configures a system after it is added to a schedule.
pub struct SystemId {
	schedule &Schedule
	index    int
}

// new_schedule creates an empty schedule.
pub fn new_schedule() &Schedule {
	return &Schedule{}
}

// install runs a plugin that registers world state and systems on this schedule.
pub fn (mut s Schedule) install(mut world World, plugin PluginFn) {
	plugin(mut world, mut s)
}

// add registers a named system in the given phase and returns its handle.
pub fn (mut s Schedule) add(phase string, name string, run SystemFn) SystemId {
	s.must_new_name(name)
	s.systems << System{
		id:    s.systems.len
		name:  name
		phase: phase
		run:   run
	}
	return SystemId{
		schedule: s
		index:    s.systems.len - 1
	}
}

// add_local registers a system that keeps its own state between runs.
pub fn (mut s Schedule) add_local[T](phase string, name string, local T, run fn (mut World, mut CommandBuffer, mut T)) SystemId {
	mut stored := &T{}
	*stored = local
	return s.add(phase, name, wrap_local[T](stored, run))
}

// chain registers systems in order and makes each one run after the previous.
pub fn (mut s Schedule) chain(phase string, names []string, runs []SystemFn) {
	if names.len != runs.len {
		panic('vessel: chain names and systems must have the same length')
	}
	for i, name in names {
		mut id := s.add(phase, name, runs[i])
		if i > 0 {
			id.after(names[i - 1])
		}
	}
}

// run executes every enabled system of the phase in dependency order.
pub fn (mut s Schedule) run(mut world World, phase string, dt f32) {
	for index in s.ordered(phase) {
		s.invoke(mut world, index, dt, true)
	}
}

// run_system executes one named system immediately.
pub fn (mut s Schedule) run_system(mut world World, name string) {
	index := s.index_of(name)
	s.invoke(mut world, index, 0, false)
}

// disable skips the named system until it is enabled again.
pub fn (mut s Schedule) disable(name string) {
	s.systems[s.index_of(name)].disabled = true
}

// enable allows the named system to run again.
pub fn (mut s Schedule) enable(name string) {
	s.systems[s.index_of(name)].disabled = false
}

// disable_set skips every system in the named set.
pub fn (mut s Schedule) disable_set(name string) {
	s.disabled_sets[name] = true
}

// enable_set allows the named set to run again.
pub fn (mut s Schedule) enable_set(name string) {
	s.disabled_sets.delete(name)
}

// before makes this system run before the named system.
pub fn (id SystemId) before(name string) SystemId {
	mut schedule := id.schedule
	schedule.systems[id.index].before << name
	return id
}

// after makes this system run after the named system.
pub fn (id SystemId) after(name string) SystemId {
	mut schedule := id.schedule
	schedule.systems[id.index].after << name
	return id
}

// in_set puts this system into a named set.
pub fn (id SystemId) in_set(name string) SystemId {
	mut schedule := id.schedule
	schedule.systems[id.index].set = name
	return id
}

// run_if adds a condition that must pass before this system runs.
pub fn (id SystemId) run_if(cond RunCond) SystemId {
	mut schedule := id.schedule
	schedule.systems[id.index].conditions << cond
	return id
}

// every makes this system run only after the given interval has accumulated.
pub fn (id SystemId) every(seconds f32) SystemId {
	mut schedule := id.schedule
	schedule.systems[id.index].interval = seconds
	return id
}

fn wrap_local[T](local &T, run fn (mut World, mut CommandBuffer, mut T)) SystemFn {
	return fn [local, run] [T](mut w World, mut cmd CommandBuffer) {
		mut value := local
		run(mut w, mut cmd, mut value)
	}
}

fn (mut s Schedule) invoke(mut world World, index int, dt f32, use_interval bool) {
	mut system := s.systems[index]
	if system.disabled {
		return
	}
	if system.set != '' && system.set in s.disabled_sets {
		return
	}
	for cond in system.conditions {
		if !cond(world) {
			return
		}
	}
	if use_interval && system.interval > 0 {
		system.elapsed += dt
		if system.elapsed < system.interval {
			s.systems[index] = system
			return
		}
		system.elapsed -= system.interval
	}
	mut cmd := world.commands()
	system.run(mut world, mut cmd)
	cmd.flush()
	s.systems[index] = system
}

fn (s &Schedule) ordered(phase string) []int {
	mut indexes := []int{}
	for i, system in s.systems {
		if system.phase == phase {
			indexes << i
		}
	}
	mut incoming := map[int]int{}
	mut edges := map[int][]int{}
	for i in indexes {
		incoming[i] = 0
	}
	for i in indexes {
		system := s.systems[i]
		for name in system.before {
			j := s.index_of(name)
			edges[i] << j
			incoming[j] = incoming[j] + 1
		}
		for name in system.after {
			j := s.index_of(name)
			edges[j] << i
			incoming[i] = incoming[i] + 1
		}
	}
	mut ready := []int{}
	for i in indexes {
		if incoming[i] == 0 {
			ready << i
		}
	}
	mut ordered := []int{}
	for ready.len > 0 {
		mut pick := 0
		for i in 1 .. ready.len {
			if ready[i] < ready[pick] {
				pick = i
			}
		}
		i := ready[pick]
		ready.delete(pick)
		ordered << i
		for j in edges[i] {
			incoming[j] = incoming[j] - 1
			if incoming[j] == 0 {
				ready << j
			}
		}
	}
	if ordered.len != indexes.len {
		panic('vessel: schedule phase ${phase} has a cycle')
	}
	return ordered
}

fn (s &Schedule) index_of(name string) int {
	for i, system in s.systems {
		if system.name == name {
			return i
		}
	}
	panic('vessel: system ${name} is not registered')
}

fn (s &Schedule) must_new_name(name string) {
	if name == '' {
		panic('vessel: system name must not be empty')
	}
	for system in s.systems {
		if system.name == name {
			panic('vessel: system ${name} is already registered')
		}
	}
}
