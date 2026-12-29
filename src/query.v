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

import query
import storage

// Query describes a filter over the entities of a world.
pub struct Query {
mut:
	world    &World
	required []int
	excluded []int
	any      [][]int
	added    []int
	changed  []int
	up_pair  int = storage.absent
	up_comp  int = storage.absent
}

// Rows iterates the entities matched by a query.
pub struct Rows {
	query Query
mut:
	cursor  query.Cursor
	started bool
	world   &World
}

// query starts a query that matches every entity.
pub fn (mut w World) query() Query {
	return Query{
		world: w
	}
}

// with keeps only the entities that have the component.
pub fn (q Query) with[T]() Query {
	mut next := q.fork()
	next.required = storage.ids_with(q.required, next.world.component_id[T]())
	return next
}

// without skips the entities that have the component.
pub fn (q Query) without[T]() Query {
	mut next := q.fork()
	next.excluded = storage.ids_with(q.excluded, next.world.component_id[T]())
	return next
}

// with_component keeps only the entities that have the runtime component.
pub fn (q Query) with_component(id int) Query {
	mut next := q.fork()
	next.world.must_have_component(id)
	next.required = storage.ids_with(q.required, id)
	return next
}

// without_component skips the entities that have the runtime component.
pub fn (q Query) without_component(id int) Query {
	mut next := q.fork()
	next.world.must_have_component(id)
	next.excluded = storage.ids_with(q.excluded, id)
	return next
}

// with_pair keeps only the entities that have the pair of T and the target.
pub fn (q Query) with_pair[T](target Entity) Query {
	mut next := q.fork()
	next.required = storage.ids_with(q.required, next.world.pair_id[T](target))
	return next
}

// without_pair skips the entities that have the pair of T and the target.
pub fn (q Query) without_pair[T](target Entity) Query {
	mut next := q.fork()
	next.excluded = storage.ids_with(q.excluded, next.world.pair_id[T](target))
	return next
}

// any_of keeps entities that have A or B.
pub fn (q Query) any_of[A, B]() Query {
	mut next := q.fork()
	next.any << [
		next.world.component_id[A](),
		next.world.component_id[B](),
	]
	return next
}

// with_added keeps entities whose T was added on the current tick.
pub fn (q Query) with_added[T]() Query {
	mut next := q.fork()
	next.added = storage.ids_with(q.added, next.world.component_id[T]())
	next.required = storage.ids_with(q.required, next.world.component_id[T]())
	return next
}

// with_changed keeps entities whose T was added or mutated on the current tick.
pub fn (q Query) with_changed[T]() Query {
	mut next := q.fork()
	next.changed = storage.ids_with(q.changed, next.world.component_id[T]())
	next.required = storage.ids_with(q.required, next.world.component_id[T]())
	return next
}

// with_up keeps entities that have T or inherit T through pair R.
pub fn (q Query) with_up[R, T]() Query {
	mut next := q.fork()
	next.up_pair = type_key[R]()
	next.up_comp = next.world.component_id[T]()
	return next
}

// entities returns a snapshot that is safe to loop over while changing the world.
pub fn (q Query) entities() []Entity {
	mut found := []Entity{}
	mut cursor := q.open([])
	for cursor.next() {
		if q.matches_extra(cursor.entity) {
			found << cursor.entity
		}
	}
	return found
}

// count returns the number of matching entities.
pub fn (q Query) count() int {
	return q.entities().len
}

// single returns the only matching entity.
pub fn (q Query) single() !Entity {
	found := q.entities()
	if found.len != 1 {
		return error('query matched ${found.len} entities, expected exactly one')
	}
	return found[0]
}

// get returns a copy of T when the entity matches the query.
pub fn (q Query) get[T](e Entity) ?T {
	if e !in q.entities() {
		return none
	}
	return q.world.get[T](e)
}

// get_mut returns a reference to T when the entity matches the query.
pub fn (q Query) get_mut[T](e Entity) ?&T {
	reject_immutable[T]()
	if e !in q.entities() {
		return none
	}
	mut world := q.world
	return world.get_mut[T](e)
}

// sorted returns matching entities ordered by less on T.
pub fn (q Query) sorted[T](less fn (a &T, b &T) bool) []Entity {
	world := q.world
	mut found := q.with[T]().entities()
	found.sort_with_compare(fn [world, less] [T](a &Entity, b &Entity) int {
		left := world.get[T](*a) or { T{} }
		right := world.get[T](*b) or { T{} }
		if less(&left, &right) {
			return -1
		}
		if less(&right, &left) {
			return 1
		}
		return 0
	})
	return found
}

// rows starts an iterator over the matching entities.
pub fn (q Query) rows() Rows {
	return Rows{
		query:  q
		cursor: q.open([])
		world:  q.world
	}
}

// next moves to the next matching entity and reports whether there is one.
pub fn (mut r Rows) next() bool {
	for r.cursor.next() {
		if r.query.matches_extra(r.cursor.entity) {
			r.started = true
			return true
		}
	}
	r.started = false
	return false
}

// entity returns the current entity of the iterator.
pub fn (r &Rows) entity() Entity {
	return r.cursor.entity
}

// has reports whether the current entity has T.
pub fn (r &Rows) has[T]() bool {
	return r.world.has[T](r.cursor.entity)
}

// get returns a copy of T from the current entity.
pub fn (r &Rows) get[T]() ?T {
	return r.world.get[T](r.cursor.entity)
}

// get_mut returns a reference to T on the current entity.
pub fn (mut r Rows) get_mut[T]() ?&T {
	return r.world.get_mut[T](r.cursor.entity)
}

// get_up returns T from the current entity or the first ancestor through pair R.
pub fn (r &Rows) get_up[R, T]() ?T {
	mut current := r.cursor.entity
	mut seen := map[u64]bool{}
	for {
		if current.id() in seen {
			return none
		}
		seen[current.id()] = true
		if value := r.world.get[T](current) {
			return value
		}
		current = r.world.pair_target[R](current) or { return none }
		if !r.world.is_alive(current) {
			return none
		}
	}
	return none
}

// each calls f for every matching entity that has A.
pub fn (q Query) each[A](f fn (e Entity, mut a A)) {
	reject_immutable[A]()
	filtered := q.with[A]()
	mut world := q.world
	mut cursor := filtered.open([world.component_id[A]()])
	world.iterating++
	for cursor.next() {
		if !filtered.matches_extra(cursor.entity) {
			continue
		}
		world.mark_changed(cursor.entity, world.component_id[A]())
		mut a := unsafe { &A(cursor.cell(0)) }
		f(cursor.entity, mut a)
	}
	world.iterating--
}

// each2 calls f for every matching entity that has A and B, only A is mutable.
pub fn (q Query) each2[A, B](f fn (e Entity, mut a A, b &B)) {
	reject_immutable[A]()
	filtered := q.with[A]().with[B]()
	mut world := q.world
	mut cursor := filtered.open([world.component_id[A](), world.component_id[B]()])
	world.iterating++
	for cursor.next() {
		if !filtered.matches_extra(cursor.entity) {
			continue
		}
		world.mark_changed(cursor.entity, world.component_id[A]())
		mut a := unsafe { &A(cursor.cell(0)) }
		b := unsafe { &B(cursor.cell(1)) }
		f(cursor.entity, mut a, b)
	}
	world.iterating--
}

// each3 calls f for every matching entity that has A, B and C, only A is mutable.
pub fn (q Query) each3[A, B, C](f fn (e Entity, mut a A, b &B, c &C)) {
	reject_immutable[A]()
	filtered := q.with[A]().with[B]().with[C]()
	mut world := q.world
	mut cursor := filtered.open([world.component_id[A](), world.component_id[B](),
		world.component_id[C]()])
	world.iterating++
	for cursor.next() {
		if !filtered.matches_extra(cursor.entity) {
			continue
		}
		world.mark_changed(cursor.entity, world.component_id[A]())
		mut a := unsafe { &A(cursor.cell(0)) }
		b := unsafe { &B(cursor.cell(1)) }
		c := unsafe { &C(cursor.cell(2)) }
		f(cursor.entity, mut a, b, c)
	}
	world.iterating--
}

// each_slice calls f with contiguous entity and component slices of matching tables.
pub fn (q Query) each_slice[T](f fn (entities []Entity, mut values []T)) {
	reject_immutable[T]()
	filtered := q.with[T]()
	mut world := q.world
	id := world.component_id[T]()
	if world.stores[id].kind == .sparse {
		matched := filtered.entities()
		mut values := []T{cap: matched.len}
		for e in matched {
			values << world.get[T](e) or { T{} }
			world.mark_changed(e, id)
		}
		f(matched, mut values)
		for i, e in matched {
			world.add(e, values[i]) or {}
		}
		return
	}
	filtered.open([])
	disabled := world.component_id[Disabled]()
	resource := world.component_id[Resource]()
	for table in world.tables {
		if !table.has(id) {
			continue
		}
		if table.entities.len == 0 {
			continue
		}
		if !filtered.table_fully_matches(table) {
			continue
		}
		if table.has(disabled) && disabled !in filtered.required {
			continue
		}
		if table.has(resource) && resource !in filtered.required {
			continue
		}
		column := table.columns[table.column_index(id)]
		mut values := column.view[T]()
		for e in table.entities {
			world.mark_changed(e, id)
		}
		f(table.entities, mut values)
	}
}

fn (q Query) fork() Query {
	return Query{
		world:    q.world
		required: q.required
		excluded: q.excluded
		any:      q.any
		added:    q.added
		changed:  q.changed
		up_pair:  q.up_pair
		up_comp:  q.up_comp
	}
}

fn (q Query) matches_extra(e Entity) bool {
	world := q.world
	for group in q.any {
		mut ok := false
		for id in group {
			if world.locate(id, e) != unsafe { nil } {
				ok = true
				break
			}
		}
		if !ok {
			return false
		}
	}
	for id in q.added {
		if !world.was_added(e, id) {
			return false
		}
	}
	for id in q.changed {
		if !world.was_changed(e, id) {
			return false
		}
	}
	if q.up_comp != storage.absent && !world.has_up(e, q.up_pair, q.up_comp) {
		return false
	}
	return true
}

fn (q Query) table_fully_matches(table &storage.Table) bool {
	for id in q.required {
		if q.world.stores[id].kind == .table && !table.has(id) {
			return false
		}
	}
	for id in q.excluded {
		if q.world.stores[id].kind == .table && table.has(id) {
			return false
		}
	}
	if q.any.len > 0 || q.added.len > 0 || q.changed.len > 0 || q.up_comp != storage.absent {
		for e in table.entities {
			if e !in q.entities() {
				return false
			}
		}
	}
	for id in q.required {
		if q.world.stores[id].kind == .sparse {
			return false
		}
	}
	for id in q.excluded {
		if q.world.stores[id].kind == .sparse {
			return false
		}
	}
	return true
}

fn (q Query) open(ids []int) query.Cursor {
	mut world := q.world
	disabled := world.component_id[Disabled]()
	resource := world.component_id[Resource]()
	mut excluded := q.excluded.clone()
	if disabled !in q.required {
		excluded = storage.ids_with(excluded, disabled)
	}
	if resource !in q.required {
		excluded = storage.ids_with(excluded, resource)
	}
	key := '${q.required}!${excluded}'
	mut plan := world.plans[key] or {
		created := query.new_plan(q.required, excluded, world.stores)
		world.plans[key] = created
		created
	}
	plan.extend(world.tables)
	return query.new_cursor(world.tables, &world.pool, world.stores, plan, ids)
}
