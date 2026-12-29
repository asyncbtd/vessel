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

module storage

pub struct Column {
	is_tag bool
mut:
	cells []voidptr
}

// new_column creates an empty column for values of type T.
pub fn new_column[T]() Column {
	is_tag := has_no_fields[T]()
	cells := []T{len: int(is_tag)}
	return Column{
		is_tag: is_tag
		cells:  unsafe { *(&[]voidptr(&cells)) }
	}
}

// new_raw_column creates an empty column for values of the given byte size.
pub fn new_raw_column(size int) Column {
	is_tag := size == 0
	mut cells := []u8{len: if is_tag { 1 } else { 0 }}
	unsafe {
		cells.element_size = if is_tag { 1 } else { size }
	}
	return Column{
		is_tag: is_tag
		cells:  unsafe { *(&[]voidptr(&cells)) }
	}
}

// holds_tag reports whether the column stores a zero-sized tag.
pub fn (c &Column) holds_tag() bool {
	return c.is_tag
}

// view returns the stored cells as an array of T that shares the column memory.
pub fn (c &Column) view[T]() []T {
	return unsafe { *(&[]T(&c.cells)) }
}

fn has_no_fields[T]() bool {
	mut count := 0
	$for field in T.fields {
		_ = field
		count++
	}
	return count == 0
}

// at returns the address of the value in the given row.
@[inline]
pub fn (c &Column) at(row int) voidptr {
	offset := if c.is_tag { u64(0) } else { u64(row) * u64(c.cells.element_size) }
	return unsafe { voidptr(&u8(c.cells.data) + offset) }
}

// len returns the number of stored cells.
pub fn (c &Column) len() int {
	return c.cells.len
}

// overwrite replaces the value in the cell returned by at.
pub fn (c &Column) overwrite(cell voidptr, value voidptr) {
	unsafe { vmemcpy(cell, value, c.cells.element_size) }
}

// push copies the value to the end of the column.
pub fn (mut c Column) push(value voidptr) {
	if c.is_tag {
		return
	}
	c.cells.ensure_cap(c.cells.len + 1)
	unsafe {
		vmemcpy(c.at(c.cells.len), value, c.cells.element_size)
		c.cells.len++
	}
}

// clear drops every stored value.
pub fn (mut c Column) clear() {
	if c.is_tag {
		return
	}
	unsafe {
		if c.cells.len > 0 {
			vmemset(c.cells.data, 0, c.cells.len * c.cells.element_size)
		}
		c.cells.len = 0
	}
}

// swap_remove removes the row by moving the last value into its place.
pub fn (mut c Column) swap_remove(row int) {
	if c.is_tag {
		return
	}
	last := c.cells.len - 1
	unsafe {
		if row != last {
			vmemcpy(c.at(row), c.at(last), c.cells.element_size)
		}
		vmemset(c.at(last), 0, c.cells.element_size)
		c.cells.len = last
	}
}
