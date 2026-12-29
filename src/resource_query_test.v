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

struct Time {
mut:
	frame int
}

struct Score {
mut:
	value int
}

struct Pos {
mut:
	x int
}

struct Vel {
	dx int
}

struct Acc {
	ax int
}

struct Mass {
	kg int
}

struct Player {}

struct Enemy {}

struct Frozen {}

@[heap]
struct Seen {
mut:
	ids []u64
}

fn test_resource_defaults_change_detection_and_entity() {
	mut w := new_world()
	w.init_resource[Time]()
	assert w.get_resource[Time]()? == Time{}
	mut score := w.get_resource_or_insert(Score{ value: 4 })
	assert score.value == 4
	score.value = 5
	again := w.get_resource_or_insert(Score{ value: 9 })
	assert again.value == 5
	assert w.resource_added[Time]()
	assert w.resource_changed[Score]()
	w.advance()
	assert !w.resource_added[Time]()
	assert !w.resource_changed[Score]()
	mut time := w.get_resource_mut[Time]()?
	time.frame = 1
	assert w.resource_changed[Time]()
	assert !w.resource_added[Time]()

	entity := w.resource_entity[Time]()?
	assert w.is_alive(entity)
	assert w.get[Time](entity)?.frame == 1
	assert w.query().count() == 0
	assert w.query().with[Resource]().count() == 2
	assert w.len() == 0
	w.clear()
	assert w.get_resource[Time]()?.frame == 1
	assert w.remove_resource[Time]()
	if _ := w.resource_entity[Time]() {
		assert false
	}
}

fn test_query_iterator_optional_has_get_and_single() {
	mut w := new_world()
	hero := w.spawn()
	w.add(hero, Pos{ x: 1 })!
	w.add(hero, Vel{ dx: 2 })!
	w.add(hero, Acc{ ax: 3 })!
	w.add(hero, Mass{ kg: 4 })!
	w.add(hero, Player{})!
	other := w.spawn()
	w.add(other, Pos{ x: 8 })!

	mut rows := w.query().rows()
	mut seen := 0
	for rows.next() {
		if rows.has[Player]() {
			mut pos := rows.get_mut[Pos]()?
			vel := rows.get[Vel]()?
			acc := rows.get[Acc]()?
			mass := rows.get[Mass]()?
			pos.x += vel.dx + acc.ax + mass.kg
			if _ := rows.get[Frozen]() {
				assert false
			}
			seen++
		}
	}
	assert seen == 1
	assert w.get[Pos](hero)?.x == 10
	assert w.query().get[Pos](hero)?.x == 10
	if _ := w.query().with[Player]().get[Pos](other) {
		assert false
	}
	assert w.query().with[Player]().single()! == hero
	w.query().with[Pos]().single() or {
		assert err.msg().contains('exactly one')
		return
	}
	assert false
}

fn test_or_added_changed_sort_slices_and_up() {
	mut w := new_world()
	player := w.spawn()
	w.add(player, Pos{ x: 3 })!
	w.add(player, Player{})!
	enemy := w.spawn()
	w.add(enemy, Pos{ x: 1 })!
	w.add(enemy, Enemy{})!
	plain := w.spawn()
	w.add(plain, Pos{ x: 2 })!

	assert w.query().any_of[Player, Enemy]().count() == 2
	assert w.query().with_added[Pos]().count() == 3
	w.advance()
	assert w.query().with_added[Pos]().count() == 0
	assert w.query().with_changed[Pos]().count() == 0
	mut pos := w.get_mut[Pos](player)?
	pos.x = 4
	assert w.query().with_changed[Pos]().entities() == [player]
	assert w.query().with_added[Pos]().count() == 0

	sorted := w.query().with[Pos]().sorted[Pos](fn (a &Pos, b &Pos) bool {
		return a.x < b.x
	})
	assert sorted == [enemy, plain, player]

	mut tally := &Seen{}
	w.query().with[Pos]().each_slice[Pos](fn [mut tally] (entities []Entity, mut values []Pos) {
		assert entities.len == values.len
		for mut value in values {
			tally.ids << u64(value.x)
			value.x += 10
		}
	})
	mut slice_sum := 0
	for x in tally.ids {
		slice_sum += int(x)
	}
	assert slice_sum == 7
	assert w.get[Pos](enemy)?.x == 11

	parent := w.spawn()
	w.add(parent, Pos{ x: 50 })!
	child := w.spawn()
	w.add_pair(child, parent, Player{})!
	assert w.query().with_up[Player, Pos]().count() == 5
	mut up_rows := w.query().rows()
	mut found_child := false
	for up_rows.next() {
		if up_rows.entity() == child {
			assert up_rows.get_up[Player, Pos]()?.x == 50
			found_child = true
		}
	}
	assert found_child
}
