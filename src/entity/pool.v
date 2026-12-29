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

module entity

pub struct Slot {
pub mut:
	generation u32
	alive      bool
	table      int
	row        int
}

@[heap]
pub struct Pool {
mut:
	slots []Slot
	free  []u32
pub mut:
	alive int
}

// acquire returns a new alive entity, reusing a released index when possible.
pub fn (mut p Pool) acquire() Entity {
	e := p.reserve()
	p.activate(e)
	return e
}

// reserve returns a new entity that is not alive until it is activated.
pub fn (mut p Pool) reserve() Entity {
	if p.free.len == 0 {
		p.free << u32(p.slots.len)
		p.slots << Slot{}
	}
	index := p.free.pop()
	p.slots[index].generation++
	return Entity{
		index:      index
		generation: p.slots[index].generation
	}
}

// activate makes a reserved entity alive.
pub fn (mut p Pool) activate(e Entity) {
	p.slots[e.index].alive = true
	p.alive++
}

// release marks the entity as dead and makes its index reusable.
pub fn (mut p Pool) release(e Entity) {
	p.slots[e.index].alive = false
	p.alive--
	if e.generation < max_u32 {
		p.free << e.index
	}
}

// clear releases every alive entity and keeps retired indexes out of reuse.
pub fn (mut p Pool) clear() {
	for i in 0 .. p.slots.len {
		if p.slots[i].alive {
			p.release(Entity{
				index:      u32(i)
				generation: p.slots[i].generation
			})
		}
	}
}

// is_alive reports whether the handle refers to a currently alive entity.
pub fn (p &Pool) is_alive(e Entity) bool {
	if e.index >= u32(p.slots.len) {
		return false
	}
	slot := p.slots[e.index]
	return slot.alive && slot.generation == e.generation
}

// place records the table and the row where the entity is stored.
pub fn (mut p Pool) place(e Entity, table int, row int) {
	p.slots[e.index].table = table
	p.slots[e.index].row = row
}

// slot returns the current location of the entity.
@[inline]
pub fn (p &Pool) slot(e Entity) Slot {
	return p.slots[e.index]
}
