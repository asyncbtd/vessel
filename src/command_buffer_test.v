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

struct Hp {
mut:
	value int
}

struct Title {
	text string
}

@[Component(storage: .sparse)]
struct Stun {
	turns int
}

struct Enemy {}

@[Bundle]
struct Fighter {
	Hp
	Stun
	Enemy
}

fn test_commands_wait_for_flush() {
	mut w := new_world()
	a := w.spawn()
	w.add(a, Hp{ value: 1 })!
	mut cmd := w.commands()
	b := cmd.spawn()
	cmd.add(b, Fighter{
		Hp:    Hp{ value: 2 }
		Stun:  Stun{ turns: 3 }
		Enemy: Enemy{}
	})
	cmd.remove[Hp](a)
	assert cmd.len() == 5
	assert !w.is_alive(b)
	assert !w.has[Hp](b)
	assert w.has[Hp](a)
	assert w.len() == 1

	cmd.flush()
	assert cmd.len() == 0
	assert w.is_alive(b)
	assert w.get[Hp](b)?.value == 2
	assert w.get[Stun](b)?.turns == 3
	assert w.has[Enemy](b)
	assert w.is_alive(a) && !w.has[Hp](a)
	assert w.len() == 2
}

fn test_changes_recorded_inside_each() {
	mut w := new_world()
	mut all := []Entity{}
	for i in 0 .. 10 {
		e := w.spawn()
		w.add(e, Hp{ value: i })!
		all << e
	}
	mut cmd := w.commands()
	w.query().each[Hp](fn [mut cmd] (e Entity, mut hp Hp) {
		if hp.value < 3 {
			cmd.despawn(e)
		} else if hp.value < 6 {
			cmd.add(e, Stun{ turns: hp.value })
			cmd.add(e, Enemy{})
		} else if hp.value == 9 {
			child := cmd.spawn()
			cmd.add(child, Hp{ value: 100 })
		}
	})
	assert w.len() == 10
	cmd.flush()
	assert w.len() == 8
	for i, e in all {
		assert w.is_alive(e) == (i >= 3)
		assert w.has[Enemy](e) == (i >= 3 && i < 6)
		if stun := w.get[Stun](e) {
			assert stun.turns == i
		}
		if hp := w.get[Hp](e) {
			assert hp.value == i
		}
	}
	assert w.query().with[Stun]().count() == 3
	assert w.query().with[Hp]().count() == 8
}

fn test_commands_apply_in_order() {
	mut w := new_world()
	e := w.spawn()
	mut cmd := w.commands()
	cmd.add(e, Hp{ value: 1 })
	cmd.add(e, Hp{ value: 2 })
	cmd.add(e, Stun{ turns: 1 })
	cmd.remove[Stun](e)
	cmd.flush()
	assert w.get[Hp](e)?.value == 2
	assert !w.has[Stun](e)
}

fn test_commands_for_dead_entities_are_skipped() {
	mut w := new_world()
	e := w.spawn()
	other := w.spawn()
	mut cmd := w.commands()
	cmd.despawn(e)
	cmd.despawn(e)
	cmd.add(e, Hp{ value: 1 })
	cmd.remove[Hp](e)
	short_lived := cmd.spawn()
	cmd.despawn(short_lived)
	cmd.add(other, Hp{ value: 5 })
	cmd.flush()
	assert !w.is_alive(e) && !w.is_alive(short_lived)
	assert w.len() == 1
	assert w.query().with[Hp]().entities() == [other]
	fresh := w.spawn()
	assert fresh != e && fresh != short_lived
	assert !w.has[Hp](fresh)
}

fn test_add_to_dead_entity_does_not_touch_others() {
	mut w := new_world()
	dead := w.spawn()
	other := w.spawn()
	mut cmd := w.commands()
	cmd.despawn(dead)
	cmd.add(dead, Hp{ value: 1 })
	cmd.add(dead, Stun{ turns: 1 })
	cmd.flush()
	assert w.query().with[Hp]().count() == 0
	assert w.query().with[Stun]().count() == 0
	assert w.query().entities() == [other]
	assert !w.has[Hp](other)
}

fn test_reserved_entity_is_not_reused_by_direct_spawn() {
	mut w := new_world()
	w.despawn(w.spawn())
	mut cmd := w.commands()
	reserved := cmd.spawn()
	direct := w.spawn()
	assert reserved.index != direct.index
	cmd.add(direct, Hp{ value: 1 })
	cmd.add(reserved, Hp{ value: 2 })
	cmd.flush()
	assert w.get[Hp](direct)?.value == 1
	assert w.get[Hp](reserved)?.value == 2
}

fn test_buffer_is_reusable_after_flush() {
	mut w := new_world()
	e := w.spawn()
	mut cmd := w.commands()
	for i in 0 .. 3 {
		cmd.add(e, Hp{ value: i })
		cmd.flush()
		assert w.get[Hp](e)?.value == i
	}
	w.remove[Hp](e)
	cmd.flush()
	assert !w.has[Hp](e)
}

fn test_recorded_strings_survive_garbage_collection() {
	mut w := new_world()
	mut cmd := w.commands()
	mut all := []Entity{}
	for i in 0 .. 2000 {
		e := cmd.spawn()
		cmd.add(e, Title{ text: 'title-' + i.str() })
		all << e
	}
	for _ in 0 .. 5 {
		gc_collect()
		mut garbage := []string{}
		for i in 0 .. 5000 {
			garbage << 'junk-' + i.str()
		}
		assert garbage.len == 5000
	}
	cmd.flush()
	for i, e in all {
		assert w.get[Title](e)?.text == 'title-' + i.str()
	}
}
