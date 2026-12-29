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
	required []int
	excluded []int
mut:
	world &World
}

// query starts a query that matches every entity.
pub fn (mut w World) query() Query {
	return Query{
		world: w
	}
}

// with keeps only the entities that have the component.
pub fn (q Query) with[T]() Query {
	mut world := q.world
	return Query{
		world:    world
		required: storage.ids_with(q.required, world.component_id[T]())
		excluded: q.excluded
	}
}

// without skips the entities that have the component.
pub fn (q Query) without[T]() Query {
	mut world := q.world
	return Query{
		world:    world
		required: q.required
		excluded: storage.ids_with(q.excluded, world.component_id[T]())
	}
}

// with_component keeps only the entities that have the runtime component.
pub fn (q Query) with_component(id int) Query {
	mut world := q.world
	world.must_have_component(id)
	return Query{
		world:    world
		required: storage.ids_with(q.required, id)
		excluded: q.excluded
	}
}

// without_component skips the entities that have the runtime component.
pub fn (q Query) without_component(id int) Query {
	mut world := q.world
	world.must_have_component(id)
	return Query{
		world:    world
		required: q.required
		excluded: storage.ids_with(q.excluded, id)
	}
}

// with_pair keeps only the entities that have the pair of T and the target.
pub fn (q Query) with_pair[T](target Entity) Query {
	mut world := q.world
	return Query{
		world:    world
		required: storage.ids_with(q.required, world.pair_id[T](target))
		excluded: q.excluded
	}
}

// without_pair skips the entities that have the pair of T and the target.
pub fn (q Query) without_pair[T](target Entity) Query {
	mut world := q.world
	return Query{
		world:    world
		required: q.required
		excluded: storage.ids_with(q.excluded, world.pair_id[T](target))
	}
}

// entities returns a snapshot that is safe to loop over while changing the world.
pub fn (q Query) entities() []Entity {
	mut found := []Entity{}
	mut cursor := q.open([])
	for cursor.next() {
		found << cursor.entity
	}
	return found
}

// count returns the number of matching entities.
pub fn (q Query) count() int {
	mut total := 0
	mut cursor := q.open([])
	for cursor.next() {
		total++
	}
	return total
}

// each calls f for every matching entity that has A.
pub fn (q Query) each[A](f fn (e Entity, mut a A)) {
	reject_immutable[A]()
	mut world := q.world
	mut cursor := q.with[A]().open([world.component_id[A]()])
	world.iterating++
	for cursor.next() {
		mut a := unsafe { &A(cursor.cell(0)) }
		f(cursor.entity, mut a)
	}
	world.iterating--
}

// each2 calls f for every matching entity that has A and B, only A is mutable.
pub fn (q Query) each2[A, B](f fn (e Entity, mut a A, b &B)) {
	reject_immutable[A]()
	mut world := q.world
	mut cursor := q.with[A]().with[B]().open([world.component_id[A](), world.component_id[B]()])
	world.iterating++
	for cursor.next() {
		mut a := unsafe { &A(cursor.cell(0)) }
		b := unsafe { &B(cursor.cell(1)) }
		f(cursor.entity, mut a, b)
	}
	world.iterating--
}

// each3 calls f for every matching entity that has A, B and C, only A is mutable.
pub fn (q Query) each3[A, B, C](f fn (e Entity, mut a A, b &B, c &C)) {
	reject_immutable[A]()
	mut world := q.world
	mut cursor := q.with[A]().with[B]().with[C]().open([world.component_id[A](),
		world.component_id[B](), world.component_id[C]()])
	world.iterating++
	for cursor.next() {
		mut a := unsafe { &A(cursor.cell(0)) }
		b := unsafe { &B(cursor.cell(1)) }
		c := unsafe { &C(cursor.cell(2)) }
		f(cursor.entity, mut a, b, c)
	}
	world.iterating--
}

fn (q Query) open(ids []int) query.Cursor {
	mut world := q.world
	disabled := world.component_id[Disabled]()
	excluded := if disabled in q.required {
		q.excluded
	} else {
		storage.ids_with(q.excluded, disabled)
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
