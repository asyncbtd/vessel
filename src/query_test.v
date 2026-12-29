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

struct Pos {
mut:
	x int
}

struct Vel {
	dx int
}

@[Component(storage: .sparse)]
struct Poison {
	damage int
}

@[Component(storage: .sparse)]
struct Shield {
	power int
}

struct Player {}

@[heap]
struct Tally {
mut:
	calls int
	sum   int
}

fn populated_world() !(&World, []Entity) {
	mut w := new_world()
	mut all := []Entity{}
	for i in 0 .. 12 {
		e := w.spawn()
		w.add(e, Pos{ x: i })!
		if i % 2 == 0 {
			w.add(e, Vel{ dx: 100 })!
		}
		if i % 3 == 0 {
			w.add(e, Poison{ damage: i })!
		}
		if i % 4 == 0 {
			w.add(e, Player{})!
		}
		if i < 2 {
			w.add(e, Shield{ power: i })!
		}
		all << e
	}
	return w, all
}

fn picked(all []Entity, indexes []int) []u64 {
	mut ids := indexes.map(all[it].id())
	ids.sort()
	return ids
}

fn matched_ids(q Query) []u64 {
	mut ids := q.entities().map(it.id())
	ids.sort()
	assert q.count() == ids.len
	return ids
}

fn test_filters_across_storages() {
	mut w, all := populated_world()!
	assert matched_ids(w.query()).len == 12
	assert matched_ids(w.query().with[Vel]()) == picked(all, [0, 2, 4, 6, 8, 10])
	assert matched_ids(w.query().with[Vel]().without[Player]()) == picked(all, [2, 6, 10])
	assert matched_ids(w.query().with[Poison]()) == picked(all, [0, 3, 6, 9])
	assert matched_ids(w.query().with[Vel]().with[Poison]()) == picked(all, [0, 6])
	assert matched_ids(w.query().with[Vel]().without[Poison]()) == picked(all, [2, 4, 8, 10])
	assert matched_ids(w.query().with[Poison]().without[Vel]()) == picked(all, [3, 9])
	assert matched_ids(w.query().with[Poison]().with[Shield]()) == picked(all, [0])
	assert matched_ids(w.query().with[Pos]().without[Pos]()) == []
}

fn test_repeated_query_sees_new_tables_and_changes() {
	mut w := new_world()
	q := w.query().with[Pos]()
	assert q.count() == 0
	a := w.spawn()
	w.add(a, Pos{})!
	assert q.count() == 1
	b := w.spawn()
	w.add(b, Pos{})!
	w.add(b, Vel{})!
	assert q.count() == 2
	w.despawn(a)
	assert q.entities() == [b]
}

fn test_each_updates_components_in_place() {
	mut w, all := populated_world()!
	w.query().each[Pos](fn (e Entity, mut p Pos) {
		p.x += 1000
	})
	w.query().without[Player]().each2[Pos, Vel](fn (e Entity, mut p Pos, v &Vel) {
		p.x += v.dx
	})
	for i, e in all {
		moved := i % 2 == 0 && i % 4 != 0
		assert w.get[Pos](e)?.x == i + 1000 + if moved { 100 } else { 0 }
	}
}

fn test_each_mixes_storages_and_matches_entity() {
	mut w, all := populated_world()!
	mut tally := &Tally{}
	w.query().each3[Pos, Vel, Poison](fn [mut tally] (e Entity, mut p Pos, v &Vel, poison &Poison) {
		assert p.x == poison.damage
		tally.calls++
		tally.sum += v.dx
		p.x = -int(e.index) - 1
	})
	assert tally.calls == 2
	assert tally.sum == 200
	assert w.get[Pos](all[0])?.x == -1
	assert w.get[Pos](all[6])?.x == -7
	assert w.get[Pos](all[3])?.x == 3
}

fn test_each_writes_sparse_component() {
	mut w, all := populated_world()!
	w.query().each2[Poison, Pos](fn (e Entity, mut poison Poison, p &Pos) {
		poison = Poison{
			damage: p.x * 2
		}
	})
	assert w.get[Poison](all[9])?.damage == 18
	assert w.get[Poison](all[3])?.damage == 6
}

fn test_nested_queries() {
	mut w, _ := populated_world()!
	mut tally := &Tally{}
	w.query().with[Player]().each[Pos](fn [mut w, mut tally] (e Entity, mut p Pos) {
		tally.calls += w.query().with[Vel]().count()
	})
	assert tally.calls == 18
	w.spawn()
	assert w.len() == 13
}

fn test_entities_snapshot_allows_structural_changes() {
	mut w, _ := populated_world()!
	for e in w.query().with[Vel]().entities() {
		w.remove[Vel](e)
		w.despawn(e)
	}
	assert w.query().with[Vel]().count() == 0
	assert w.len() == 6
}

fn test_disabled_entities_are_hidden_from_default_queries() {
	mut w, all := populated_world()!
	w.add(all[0], Disabled{})!
	w.add(all[2], Disabled{})!
	assert w.is_alive(all[0]) && w.has[Pos](all[0])
	assert w.query().count() == 10
	assert w.query().with[Vel]().count() == 4
	assert w.query().with[Disabled]().count() == 2
	assert matched_ids(w.query().with[Disabled]().with[Vel]()) == picked(all, [0, 2])
	w.remove[Disabled](all[0])
	assert w.query().count() == 11
	assert w.query().with[Vel]().count() == 5
}
