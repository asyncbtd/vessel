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

struct Damage {
	amount int
}

struct Health {
mut:
	hp int
}

struct Ping {}

@[heap]
struct Heard {
mut:
	amounts []int
}

fn test_messages_reach_readers_and_observers() {
	mut w := new_world()
	mut heard := &Heard{}
	w.observe[Damage](fn [mut heard] (mut w World, damage Damage) {
		heard.amounts << damage.amount
		_ = w
	})
	w.send(Damage{ amount: 3 })
	w.send(Damage{ amount: 5 })
	assert heard.amounts == [3, 5]
	assert w.messages[Damage]() == [Damage{3}, Damage{5}]
	w.advance()
	assert w.messages[Damage]() == [Damage{3}, Damage{5}]
	w.send(Damage{ amount: 1 })
	assert w.messages[Damage]() == [Damage{3}, Damage{5}, Damage{1}]
	w.advance()
	assert w.messages[Damage]() == [Damage{1}]
	w.advance()
	assert w.messages[Damage]().len == 0
	w.send(Ping{})
	assert w.messages[Ping]().len == 1
	w.advance()
	assert w.messages[Ping]().len == 1
	w.advance()
	assert w.messages[Ping]().len == 0
}

fn test_removed_components_and_column_summary() {
	mut w := new_world()
	a := w.spawn()
	b := w.spawn()
	w.add(a, Health{ hp: 4 })!
	w.add(b, Health{ hp: 2 })!
	assert w.column_added[Health]()
	assert w.column_changed[Health]()
	w.advance()
	assert !w.column_added[Health]()
	assert !w.column_changed[Health]()
	mut hp := w.get_mut[Health](a)?
	hp.hp = 1
	assert !w.column_added[Health]()
	assert w.column_changed[Health]()
	assert w.remove[Health](b)
	assert w.removed[Health]() == [b]
	assert w.despawn(a)
	assert w.removed[Health]() == [b, a]
	w.advance()
	assert w.removed[Health]().len == 0
	assert !w.column_changed[Health]()
}
