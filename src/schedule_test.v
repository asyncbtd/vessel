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

struct Counter {
mut:
	value int
}

struct Mark {
	step int
}

@[heap]
struct Log {
mut:
	steps []string
}

fn test_schedule_runs_only_when_the_host_asks() {
	mut w := new_world()
	mut log := &Log{}
	mut schedule := new_schedule()
	schedule.add(startup, 'boot', fn [mut log] (mut w World, mut cmd CommandBuffer) {
		log.steps << 'boot'
		_ = w
		_ = cmd
	})
	schedule.add(update, 'tick', fn [mut log] (mut w World, mut cmd CommandBuffer) {
		log.steps << 'tick'
		_ = w
		_ = cmd
	})
	assert log.steps.len == 0
	schedule.run(mut w, startup, 0)
	assert log.steps == ['boot']
	schedule.run(mut w, update, 0.16)
	schedule.run(mut w, update, 0.16)
	assert log.steps == ['boot', 'tick', 'tick']
	schedule.run_system(mut w, 'tick')
	assert log.steps == ['boot', 'tick', 'tick', 'tick']
}

fn test_schedule_respects_order_sets_and_conditions() {
	mut w := new_world()
	mut log := &Log{}
	mut schedule := new_schedule()
	schedule.add(update, 'render', fn [mut log] (mut w World, mut cmd CommandBuffer) {
		log.steps << 'render'
		_ = w
		_ = cmd
	}).after('physics')
	schedule.add(update, 'physics', fn [mut log] (mut w World, mut cmd CommandBuffer) {
		log.steps << 'physics'
		_ = w
		_ = cmd
	})
	schedule.add(update, 'ai', fn [mut log] (mut w World, mut cmd CommandBuffer) {
		log.steps << 'ai'
		_ = w
		_ = cmd
	}).in_set('gameplay').before('render')
	schedule.add(update, 'paused_only', fn [mut log] (mut w World, mut cmd CommandBuffer) {
		log.steps << 'paused'
		_ = w
		_ = cmd
	}).run_if(fn (w &World) bool {
		return w.has_resource[Counter]()
	})
	schedule.run(mut w, update, 0)
	assert log.steps == ['physics', 'ai', 'render']
	log.steps.clear()
	schedule.disable_set('gameplay')
	schedule.run(mut w, update, 0)
	assert log.steps == ['physics', 'render']
	log.steps.clear()
	w.insert_resource(Counter{})
	schedule.enable_set('gameplay')
	schedule.run(mut w, update, 0)
	assert log.steps == ['physics', 'ai', 'render', 'paused']
}

fn test_schedule_keeps_local_state_and_interval() {
	mut w := new_world()
	mut schedule := new_schedule()
	schedule.add_local(update, 'count', Counter{}, fn (mut w World, mut cmd CommandBuffer, mut local Counter) {
		local.value++
		e := cmd.spawn()
		cmd.add(e, Mark{ step: local.value })
		_ = w
	})
	schedule.add(update, 'spawn_wave', fn (mut w World, mut cmd CommandBuffer) {
		e := cmd.spawn()
		cmd.add(e, Mark{ step: 100 })
		_ = w
	}).every(1.0)
	schedule.run(mut w, update, 0.4)
	assert w.query().with[Mark]().count() == 1
	schedule.run(mut w, update, 0.4)
	assert w.query().with[Mark]().count() == 2
	schedule.run(mut w, update, 0.4)
	assert w.query().with[Mark]().count() == 4
	mut steps := []int{}
	for e in w.query().with[Mark]().entities() {
		steps << w.get[Mark](e)?.step
	}
	steps.sort()
	assert steps == [1, 2, 3, 100]
}

fn test_schedule_chain_and_custom_phase() {
	mut w := new_world()
	mut log := &Log{}
	mut schedule := new_schedule()
	schedule.chain('physics_step', ['a', 'b', 'c'], [
		fn [mut log] (mut w World, mut cmd CommandBuffer) {
			log.steps << 'a'
			_ = w
			_ = cmd
		},
		fn [mut log] (mut w World, mut cmd CommandBuffer) {
			log.steps << 'b'
			_ = w
			_ = cmd
		},
		fn [mut log] (mut w World, mut cmd CommandBuffer) {
			log.steps << 'c'
			_ = w
			_ = cmd
		},
	])
	schedule.run(mut w, 'physics_step', 0)
	assert log.steps == ['a', 'b', 'c']
}

struct Clock {
	dt f32
}

fn test_plugin_registers_resources_and_systems() {
	mut w := new_world()
	mut schedule := new_schedule()
	schedule.install(mut w, fn (mut w World, mut s Schedule) {
		w.insert_resource(Clock{ dt: 0.5 })
		s.add(update, 'tick_clock', fn (mut w World, mut cmd CommandBuffer) {
			_ = cmd
			assert w.get_resource[Clock]()?.dt == 0.5
		})
	})
	assert w.has_resource[Clock]()
	schedule.run_system(mut w, 'tick_clock')
}
