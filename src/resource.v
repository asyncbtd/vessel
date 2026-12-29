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

import storage

// insert_resource stores a global value of type T, replacing the previous one.
pub fn (mut w World) insert_resource[T](value T) {
	mut column := storage.new_column[T]()
	column.push(&value)
	w.resources[type_key[T]()] = &column
}

// has_resource reports whether the resource is stored.
pub fn (w &World) has_resource[T]() bool {
	return type_key[T]() in w.resources
}

// get_resource returns a copy of the resource.
pub fn (w &World) get_resource[T]() ?T {
	column := w.resources[type_key[T]()] or { return none }
	return unsafe { *(&T(column.at(0))) }
}

// get_resource_mut returns a reference to the resource.
pub fn (mut w World) get_resource_mut[T]() ?&T {
	column := w.resources[type_key[T]()] or { return none }
	return unsafe { &T(column.at(0)) }
}

// remove_resource deletes the resource and reports whether it was stored.
pub fn (mut w World) remove_resource[T]() bool {
	if !w.has_resource[T]() {
		return false
	}
	w.resources.delete(type_key[T]())
	return true
}
