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

import rand

struct Position {
mut:
	x int
	y int
}

struct Name {
	value string
}

@[Component(storage: .sparse)]
struct Burning {
mut:
	ticks int
}

struct Frozen {}

@[Component(storage: .sparse)]
struct Marked {}

fn test_spawned_entities_are_distinct_and_alive() {
	mut w := new_world()
	a := w.spawn()
	b := w.spawn()
	assert a != b
	assert a.id() != b.id()
	assert w.is_alive(a) && w.is_alive(b)
	assert w.len() == 2
}

fn test_default_entity_is_never_alive() {
	mut w := new_world()
	w.spawn()
	assert !w.is_alive(Entity{})
}

fn test_stale_entity_does_not_reach_reused_slot() {
	mut w := new_world()
	old := w.spawn()
	w.add(old, Position{ x: 1 })!
	assert w.despawn(old)
	fresh := w.spawn()
	w.add(fresh, Position{ x: 2 })!

	assert fresh.index == old.index
	assert !w.is_alive(old)
	assert !w.has[Position](old)
	assert !w.despawn(old)
	assert !w.remove[Position](old)
	if _ := w.get[Position](old) {
		assert false
	}
	w.add(old, Position{ x: 3 }) or {
		assert err.msg().contains('not alive')
		assert w.get[Position](fresh)?.x == 2
		assert w.len() == 1
		return
	}
	assert false
}

fn test_component_lifecycle_in_both_storages() {
	mut w := new_world()
	e := w.spawn()
	assert !w.has[Position](e)
	assert !w.remove[Position](e)

	w.add(e, Position{ x: 1, y: 2 })!
	w.add(e, Burning{ ticks: 3 })!
	assert w.get[Position](e)? == Position{1, 2}
	assert w.get[Burning](e)? == Burning{3}

	w.add(e, Position{ x: 10, y: 20 })!
	w.add(e, Burning{ ticks: 30 })!
	assert w.get[Position](e)? == Position{10, 20}
	assert w.get[Burning](e)? == Burning{30}

	mut p := w.get_mut[Position](e)?
	p.x = 11
	mut b := w.get_mut[Burning](e)?
	b.ticks = 31
	assert w.get[Position](e)? == Position{11, 20}
	assert w.get[Burning](e)? == Burning{31}

	assert w.remove[Position](e)
	assert !w.remove[Position](e)
	assert w.has[Burning](e)
	assert w.remove[Burning](e)
	assert !w.remove[Burning](e)
	assert !w.has[Position](e) && !w.has[Burning](e)
}

fn test_attribute_selects_storage() {
	mut w := new_world()
	e := w.spawn()
	w.add(e, Position{})!
	w.add(e, Burning{})!
	w.add(e, Frozen{})!
	w.add(e, Marked{})!
	assert w.stores[w.component_id[Position]()].kind == .table
	assert w.stores[w.component_id[Burning]()].kind == .sparse
	assert w.stores[w.component_id[Frozen]()].kind == .table
	assert w.stores[w.component_id[Marked]()].kind == .sparse
}

fn test_tags_in_both_storages() {
	mut w := new_world()
	mut all := []Entity{}
	for i in 0 .. 10 {
		e := w.spawn()
		w.add(e, Position{ x: i })!
		if i % 2 == 0 {
			w.add(e, Frozen{})!
		}
		if i % 3 == 0 {
			w.add(e, Marked{})!
		}
		all << e
	}
	assert w.remove[Frozen](all[0])
	assert w.remove[Marked](all[0])
	for i, e in all {
		assert w.has[Frozen](e) == (i != 0 && i % 2 == 0)
		assert w.has[Marked](e) == (i != 0 && i % 3 == 0)
		assert w.get[Position](e)?.x == i
	}
}

fn test_sparse_set_covers_distant_indexes() {
	mut w := new_world()
	mut all := []Entity{}
	for _ in 0 .. 5000 {
		all << w.spawn()
	}
	w.add(all[4999], Burning{ ticks: 1 })!
	w.add(all[0], Burning{ ticks: 2 })!
	assert w.get[Burning](all[4999])?.ticks == 1
	assert w.get[Burning](all[0])?.ticks == 2
	assert !w.has[Burning](all[2500])
	assert w.query().with[Burning]().count() == 2
}

fn test_strings_survive_garbage_collection() {
	mut w := new_world()
	mut all := []Entity{}
	for i in 0 .. 2000 {
		e := w.spawn()
		w.add(e, Name{ value: 'name-' + i.str() })!
		w.add(e, Position{ x: i })!
		all << e
	}
	w.insert_resource(Name{ value: 'resource-' + 7.str() })
	for round in 0 .. 5 {
		gc_collect()
		mut garbage := []string{}
		for i in 0 .. 5000 {
			garbage << 'junk-' + (i + round).str()
		}
		assert garbage.len == 5000
	}
	for i, e in all {
		assert w.get[Name](e)?.value == 'name-' + i.str()
	}
	assert w.get_resource[Name]()?.value == 'resource-7'
}

fn test_resources() {
	mut w := new_world()
	assert !w.has_resource[Position]()
	assert !w.remove_resource[Position]()
	w.insert_resource(Position{ x: 1 })
	w.insert_resource(Position{ x: 2 })
	mut p := w.get_resource_mut[Position]()?
	p.y = 5
	assert w.get_resource[Position]()? == Position{2, 5}
	assert w.remove_resource[Position]()
	assert !w.has_resource[Position]()
	if _ := w.get_resource[Position]() {
		assert false
	}
}

struct Expected {
mut:
	position ?int
	burning  ?int
	frozen   bool
}

fn test_random_operations_match_plain_model() {
	rand.seed([u32(7), 11])
	mut w := new_world()
	mut entities := []Entity{}
	mut model := []Expected{}
	for step in 0 .. 20000 {
		if entities.len == 0 || rand.intn(6)! == 0 {
			entities << w.spawn()
			model << Expected{}
			continue
		}
		i := rand.intn(entities.len)!
		e := entities[i]
		match rand.intn(7)! {
			0 {
				w.add(e, Position{ x: step, y: -step })!
				model[i].position = step
			}
			1 {
				w.add(e, Burning{ ticks: step })!
				model[i].burning = step
			}
			2 {
				w.add(e, Frozen{})!
				model[i].frozen = true
			}
			3 {
				assert w.remove[Position](e) == (model[i].position != none)
				model[i].position = none
			}
			4 {
				assert w.remove[Burning](e) == (model[i].burning != none)
				model[i].burning = none
			}
			5 {
				assert w.remove[Frozen](e) == model[i].frozen
				model[i].frozen = false
			}
			else {
				assert w.despawn(e)
				entities.delete(i)
				model.delete(i)
			}
		}
	}
	assert entities.len > 50
	assert w.len() == entities.len
	mut thawed_burning := 0
	for i, e in entities {
		assert w.has[Frozen](e) == model[i].frozen
		assert w.has[Position](e) == (model[i].position != none)
		assert w.has[Burning](e) == (model[i].burning != none)
		if x := model[i].position {
			assert w.get[Position](e)? == Position{x, -x}
		}
		if ticks := model[i].burning {
			assert w.get[Burning](e)?.ticks == ticks
			if model[i].position != none && !model[i].frozen {
				thawed_burning++
			}
		}
	}
	assert thawed_burning > 0
	assert w.query().with[Position]().with[Burning]().without[Frozen]().count() == thawed_burning
}

@[Bundle]
struct Hero {
	Position
	Name
}

@[Bundle]
struct Mixed {
	Position
	Burning
	Frozen
}

@[Bundle]
struct Full {
	Position
	Name
	Burning
	Marked
}

@[Bundle]
struct NamedFrozen {
	Name
	Frozen
}

@[Bundle]
struct Status {
	Burning
	Marked
	Name
}

@[Bundle]
struct Loadout {
	Name
	Frozen
	Burning
	Marked
}

struct Rgb {
	r int
}

struct Color {
	rgb Rgb
}

fn test_spawn_with_places_components_in_one_step() {
	mut w := new_world()
	alone := w.spawn_with(Position{ x: 1, y: 2 })
	pair := w.spawn_with(Hero{
		Position: Position{ x: 3, y: 4 }
		Name:     Name{ value: 'hero' }
	})
	mixed := w.spawn_with(Mixed{
		Position: Position{ x: 5 }
		Burning:  Burning{ ticks: 6 }
		Frozen:   Frozen{}
	})
	full := w.spawn_with(Full{
		Position: Position{ x: 7 }
		Name:     Name{ value: 'full' }
		Burning:  Burning{ ticks: 8 }
		Marked:   Marked{}
	})

	assert w.get[Position](alone)? == Position{1, 2}
	assert w.get[Position](pair)? == Position{3, 4}
	assert w.get[Name](pair)?.value == 'hero'
	assert w.get[Position](mixed)?.x == 5
	assert w.get[Burning](mixed)?.ticks == 6
	assert w.has[Frozen](mixed)
	assert w.get[Name](full)?.value == 'full'
	assert w.get[Burning](full)?.ticks == 8
	assert w.has[Marked](full)
	assert w.query().with[Position]().count() == 4
	assert w.query().with[Name]().count() == 2
	assert w.query().with[Burning]().count() == 2
}

fn test_nested_struct_component_is_not_unpacked() {
	mut w := new_world()
	e := w.spawn_with(Color{
		rgb: Rgb{ r: 9 }
	})
	assert w.get[Color](e)?.rgb.r == 9
	assert !w.has[Rgb](e)
}

fn test_spawn_with_skips_intermediate_tables() {
	mut w := new_world()
	w.spawn_with(Hero{
		Position: Position{ x: 1 }
		Name:     Name{ value: 'a' }
	})
	assert w.tables.len == 2
	assert w.tables[0].entities.len == 0

	stepwise := w.spawn()
	w.add(stepwise, Position{ x: 2 })!
	w.add(stepwise, Name{ value: 'b' })!
	assert w.tables.len == 3
}

fn test_spawn_with_sparse_only_stays_in_root() {
	mut w := new_world()
	e := w.spawn_with(Burning{ ticks: 4 })
	assert w.pool.slot(e).table == 0
	assert w.get[Burning](e)?.ticks == 4
	assert w.tables.len == 1
}

fn test_add_bundle_moves_table_once() {
	mut w := new_world()
	e := w.spawn()
	w.add(e, Position{ x: 1 })!
	before := w.tables.len
	w.add(e, NamedFrozen{
		Name:   Name{ value: 'n' }
		Frozen: Frozen{}
	})!
	assert w.get[Position](e)?.x == 1
	assert w.get[Name](e)?.value == 'n'
	assert w.has[Frozen](e)
	assert w.tables.len == before + 1

	w.add(e, Status{
		Burning: Burning{ ticks: 2 }
		Marked:  Marked{}
		Name:    Name{ value: 'renamed' }
	})!
	assert w.get[Burning](e)?.ticks == 2
	assert w.has[Marked](e)
	assert w.get[Name](e)?.value == 'renamed'

	other := w.spawn_with(Position{ x: 9 })
	w.add(other, Loadout{
		Name:    Name{ value: 'o' }
		Frozen:  Frozen{}
		Burning: Burning{ ticks: 3 }
		Marked:  Marked{}
	})!
	assert w.get[Name](other)?.value == 'o'
	assert w.has[Frozen](other)
	assert w.get[Burning](other)?.ticks == 3
	assert w.has[Marked](other)
}

fn test_add_bundle_rejects_dead_entity() {
	mut w := new_world()
	e := w.spawn()
	assert w.despawn(e)
	w.add(e, NamedFrozen{
		Name:   Name{ value: 'n' }
		Frozen: Frozen{}
	}) or {
		assert err.msg().contains('not alive')
		assert w.len() == 0
		return
	}
	assert false
}

fn test_clear_removes_entities_and_keeps_resources() {
	mut w := new_world()
	old := w.spawn_with(Mixed{
		Position: Position{ x: 1 }
		Burning:  Burning{ ticks: 2 }
	})
	w.insert_resource(Name{ value: 'keep' })
	w.clear()
	assert w.len() == 0
	assert !w.is_alive(old)
	assert w.query().count() == 0
	assert w.query().with[Burning]().count() == 0
	assert w.get_resource[Name]()?.value == 'keep'

	fresh := w.spawn_with(Position{ x: 3 })
	assert fresh.index == old.index
	assert !w.has[Burning](fresh)
	assert w.get[Position](fresh)?.x == 3
}

fn test_despawn_all_removes_matching_entities() {
	mut w := new_world()
	keep := w.spawn_with(NamedFrozen{
		Name:   Name{ value: 'keep' }
		Frozen: Frozen{}
	})
	gone_a := w.spawn_with(Mixed{
		Position: Position{ x: 2 }
		Burning:  Burning{ ticks: 1 }
	})
	gone_b := w.spawn_with(Burning{ ticks: 2 })
	assert w.despawn_all(w.query().with[Burning]()) == 2
	assert w.is_alive(keep)
	assert !w.is_alive(gone_a) && !w.is_alive(gone_b)
	assert w.len() == 1
	assert w.query().with[Burning]().count() == 0
	assert w.despawn_all(w.query().with[Burning]()) == 0
}

fn test_spawn_batch_creates_one_entity_per_value() {
	mut w := new_world()
	spawned := w.spawn_batch([
		Hero{
			Position: Position{ x: 1 }
			Name:     Name{ value: 'a' }
		},
		Hero{
			Position: Position{ x: 2 }
			Name:     Name{ value: 'b' }
		},
		Hero{
			Position: Position{ x: 3 }
			Name:     Name{ value: 'c' }
		},
	])
	assert spawned.len == 3
	assert w.len() == 3
	assert w.tables.len == 2
	assert w.tables[0].entities.len == 0
	for i, e in spawned {
		assert w.get[Position](e)?.x == i + 1
		assert w.get[Name](e)?.value == ['a', 'b', 'c'][i]
	}
	assert w.query().with[Position]().count() == 3
	assert w.spawn_batch([]Position{}).len == 0
}

fn test_names_are_unique_and_follow_the_entity() {
	mut w := new_world()
	hero := w.spawn()
	slime := w.spawn()
	w.set_name(hero, 'level/hero')!
	w.set_name(slime, 'level/slime')!
	assert w.lookup('level/hero')? == hero
	assert w.get_name(slime)? == 'level/slime'
	w.set_name(hero, 'level/hero')!
	w.set_name(slime, 'level/hero') or {
		assert err.msg().contains('already used')
		assert w.despawn(hero)
		if _ := w.lookup('level/hero') {
			assert false
		}
		w.set_name(slime, 'level/hero')!
		assert w.lookup('level/hero')? == slime
		w.clear()
		if _ := w.lookup('level/hero') {
			assert false
		}
		return
	}
	assert false
}
